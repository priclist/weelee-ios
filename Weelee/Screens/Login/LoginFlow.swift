import SwiftUI

/// Email, then a 6-digit code, then a name for new accounts.
struct LoginFlow: View {
    @Environment(\.dismiss) private var dismiss
    @State private var path: [Step] = []

    enum Step: Hashable { case code(email: String, demo: String?), details }

    var body: some View {
        NavigationStack(path: $path) {
            EmailStep { email, demo in path.append(.code(email: email, demo: demo)) }
                .navigationTitle("Log in or sign up")
                .navigationBarTitleDisplayMode(.inline)
                .closeButton()
                .navigationDestination(for: Step.self) { step in
                    switch step {
                    case .code(let email, let demo):
                        CodeStep(email: email, demo: demo) { isNew in if isNew { path.append(.details) } else { dismiss() } }
                            .navigationTitle("Confirm your number")
                            .navigationBarTitleDisplayMode(.inline)
                    case .details:
                        ProfileForm(isNew: true) { dismiss() }
                            .navigationTitle("Your details")
                            .navigationBarTitleDisplayMode(.inline)
                            .navigationBarBackButtonHidden()
                            .interactiveDismissDisabled()
                    }
                }
        }
    }
}

private struct EmailStep: View {
    let next: (_ email: String, _ demo: String?) -> Void
    @State private var email = ""
    @State private var sending = false
    @State private var error: Error?
    @FocusState private var focused: Bool

    private var valid: Bool { email.trimmed.range(of: #"^\S+@\S+\.\S+$"#, options: .regularExpression) != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Welcome to Weelee").font(.largeTitle.bold())
                Text("Enter your email address and we’ll send you a code. New here? This creates your account.").foregroundStyle(.secondary)
                LabeledField(label: "Email address", text: $email, placeholder: "you@example.com", keyboard: .emailAddress, content: .emailAddress, capitalization: .never, maxLength: 100)
                    .focused($focused)
                    .onSubmit { Task { await send() } }
                InlineError(error)
                WeeleeButton("Continue", busy: sending) { Task { await send() } }.disabled(!valid)
                Text("By continuing you agree to Weelee’s [Terms of Use](\(Links.terms.absoluteString)) and [Privacy Policy](\(Links.privacy.absoluteString)).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .tint(Color.weeleeLink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(16)
        }
        .onAppear { focused = true }
    }

    private func send() async {
        guard valid, !sending else { return }
        sending = true
        defer { sending = false }
        do {
            let result = try await API.shared.startLogin(email: email.trimmed)
            error = nil
            next(result.email ?? email.trimmed, result.demoCode)
        } catch {
            self.error = error
        }
    }
}

private struct CodeStep: View {
    let email: String
    let done: (_ isNew: Bool) -> Void
    /// The demo code from the first request. Optional @State can't be set in init, so it's kept separately.
    private let firstDemo: String?
    @State private var resentDemo: String?
    private var demo: String? { resentDemo ?? firstDemo }
    @State private var code = ""
    @State private var wait = 30
    @State private var verifying = false
    @State private var resending = false
    @State private var error: Error?
    @FocusState private var focused: Bool
    @Environment(Session.self) private var session

    init(email: String, demo: String?, done: @escaping (_ isNew: Bool) -> Void) {
        self.email = email
        self.done = done
        self.firstDemo = demo.flatMap { $0.isEmpty ? nil : $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Enter the 6-digit code").font(.largeTitle.bold())
                Text(demo.map { "Demo: no email was sent. Your code is \($0)." } ?? "We emailed it to \(email). If you can’t see it, check your spam folder.")
                    .foregroundStyle(.secondary)
                ZStack {
                    HStack(spacing: 8) {
                        ForEach(0..<6, id: \.self) { i in
                            let chars = Array(code)
                            Text(i < chars.count ? String(chars[i]) : "")
                                .font(.title2.bold())
                                .frame(maxWidth: .infinity, minHeight: 58)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(i == code.count && focused ? Color.weeleeAccent : Color.weeleeLine, lineWidth: i == code.count && focused ? 2 : 1)
                                }
                        }
                    }
                    .accessibilityHidden(true)
                    TextField("", text: $code)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .focused($focused)
                        .foregroundStyle(.clear)
                        .tint(.clear)
                        .accessibilityLabel("6-digit code")
                        .disabled(verifying)
                }
                .contentShape(.rect)
                .onTapGesture { focused = true }
                InlineError(error)
                WeeleeButton("Confirm", busy: verifying) { Task { await verify() } }.disabled(code.count < 6)
                WeeleeButton(wait > 0 ? "Resend code in 0:\(String(format: "%02d", wait))" : "Resend code", kind: .text, busy: resending) {
                    Task { await resend() }
                }
                .disabled(wait > 0)
            }
            .padding(16)
        }
        .onAppear { focused = true }
        .onChange(of: code) { _, value in
            let digits = String(value.filter(\.isNumber).prefix(6))
            if digits != value { code = digits }
            if digits.count == 6 { Task { await verify() } }
        }
        .task(id: wait) {
            guard wait > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { wait -= 1 }
        }
    }

    private func verify() async {
        guard code.count == 6, !verifying else { return }
        verifying = true
        defer { verifying = false }
        do {
            let result = try await API.shared.verifyLogin(email: email, code: code)
            session.signIn(token: result.token, user: result.user)
            done(result.user.firstName.isEmpty)
        } catch {
            self.error = error
            code = ""
            focused = true
        }
    }

    private func resend() async {
        resending = true
        defer { resending = false }
        do {
            resentDemo = try await API.shared.startLogin(email: email).demoCode.flatMap { $0.isEmpty ? nil : $0 }
            code = ""
            wait = 30
            error = nil
        } catch {
            self.error = error
        }
    }
}

/// Used once after signing up and again from the profile.
struct ProfileForm: View {
    var isNew = false
    let onSaved: () -> Void

    @Environment(Session.self) private var session
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var phone = ""
    @State private var area = ""
    @State private var contactBy: ContactBy = .whatsApp
    @State private var marketing = false
    @State private var loaded = false
    @State private var saving = false
    @State private var error: Error?

    private var valid: Bool { !firstName.trimmed.isEmpty && !lastName.trimmed.isEmpty && phone.filter(\.isNumber).count >= 10 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if isNew {
                    Text("Nice to meet you").font(.largeTitle.bold())
                    Text("We use this for enquiries and to set up your viewings.").foregroundStyle(.secondary)
                }
                LabeledField(label: "First name", text: $firstName, content: .givenName, capitalization: .words, maxLength: 100)
                LabeledField(label: "Last name", text: $lastName, content: .familyName, capitalization: .words, maxLength: 100)
                LabeledField(label: "Cellphone number", text: $phone, placeholder: "082 000 0000", keyboard: .phonePad, content: .telephoneNumber, maxLength: 16)
                LabeledField(label: "Area (optional)", text: $area, placeholder: "Centurion, Gauteng", maxLength: 100)
                ChoiceChips(label: "Contact me by", options: ContactBy.allCases, selection: contactBy, title: \.rawValue) { contactBy = $0 }
                Toggle("Send me new arrivals and specials", isOn: $marketing).tint(Color.weeleeAccent)
                InlineError(error)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            WeeleeButton(isNew ? "Create account" : "Save changes", busy: saving) { Task { await save() } }
                .disabled(!valid)
                .padding(16)
                .background(.bar)
        }
        .onAppear {
            // Fill in once, so a refresh never overwrites what is being typed.
            guard !loaded, let user = session.user else { return }
            loaded = true
            firstName = user.firstName; lastName = user.lastName; phone = user.phone
            area = user.area; contactBy = user.contactBy; marketing = user.marketing
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        do {
            session.user = try await API.shared.saveProfile(.init(firstName: firstName.trimmed, lastName: lastName.trimmed, phone: phone.trimmed, area: area.trimmed, contactBy: contactBy, marketing: marketing))
            onSaved()
        } catch {
            self.error = error
        }
    }
}

#Preview("Login") {
    LoginFlow().environment(Session.shared)
}
