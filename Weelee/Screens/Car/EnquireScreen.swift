import SwiftUI

/// Ask about a car. The message is written for you and can be changed.
struct EnquireScreen: View {
    let carId: Int
    let initialTopic: String?
    let initialMessage: String?

    init(carId: Int, topic: String? = nil, message: String? = nil) {
        self.carId = carId
        self.initialTopic = topic
        self.initialMessage = message
    }

    var body: some View {
        NavigationStack {
            Loaded(id: carId, load: { try await API.shared.car(carId) }) { page, _ in
                EnquireForm(car: page.car.card, topic: initialTopic, message: initialMessage)
            }
            .navigationTitle("Enquire")
            .navigationBarTitleDisplayMode(.inline)
            .closeButton()
        }
    }
}

private struct EnquireForm: View {
    let car: CarCard
    @Environment(Session.self) private var session

    private static let topics = ["Is it available?", "Finance", "Trade-in", "More photos"]
    private static let asks = [
        "Is it available?": "Is it still available?",
        "Finance": "Can you help me with finance?",
        "Trade-in": "I’d like to trade in my car. What do you need from me?",
        "More photos": "Can you send me more photos?",
    ]

    @State private var topic: String
    /// What the customer typed. Optional @State can't be set in init, so a starting message is kept separately.
    private let startMessage: String?
    @State private var edited: String?
    @State private var topicChanged = false
    private var typed: String? { edited ?? (topicChanged ? nil : startMessage) }
    @State private var contactBy: ContactBy?
    @State private var sending = false
    @State private var error: Error?
    @State private var sent: Enquiry?
    @State private var showLogin = false

    init(car: CarCard, topic: String?, message: String?) {
        self.car = car
        self.startMessage = message
        self.topic = topic.flatMap { Self.topics.contains($0) ? $0 : nil } ?? Self.topics[0]
    }

    private var chosenContact: ContactBy { contactBy ?? session.user?.contactBy ?? .whatsApp }
    private var message: String { typed ?? "Hi, I’m interested in the \(car.name) (\(car.stockNumber)). \(Self.asks[topic] ?? "")" }

    var body: some View {
        if let sent {
            SentView(title: "Enquiry sent", detail: "We’ll reply here in the app and by \(chosenContact == .call ? "phone" : chosenContact.rawValue) about the \(car.name).", enquiry: sent, car: car)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CarLine(car: car)
                    Divider()
                    ChoiceChips("How can we help?", options: Self.topics, selection: topic) { topic = $0; edited = nil; topicChanged = true }
                    LabeledField(label: "Message", text: Binding { message } set: { edited = $0 }, multiline: true, maxLength: 2000)
                    ChoiceChips(label: "Contact me by", options: ContactBy.allCases, selection: chosenContact, title: \.rawValue) { contactBy = $0 }
                    InlineError(error)
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                WeeleeButton(session.isLoggedIn ? "Send enquiry" : "Log in to send", busy: sending) { Task { await send() } }
                    .disabled(message.trimmed.isEmpty)
                    .padding(16)
                    .background(.bar)
            }
            .sheet(isPresented: $showLogin) { LoginFlow() }
        }
    }

    private func send() async {
        guard session.isLoggedIn else { showLogin = true; return }
        sending = true
        defer { sending = false }
        do {
            sent = try await API.shared.sendEnquiry(.init(kind: topic == "Finance" ? .finance : .question, topic: topic, message: message, contactBy: chosenContact, vehicleId: car.id))
            session.activityChanged()
        } catch {
            self.error = error
        }
    }
}

/// Pick an hour at the showroom to come and see a car.
struct BookScreen: View {
    let carId: Int

    var body: some View {
        NavigationStack {
            Loaded(id: carId, load: { try await API.shared.car(carId) }) { page, _ in
                BookForm(car: page.car.card)
            }
            .navigationTitle("Request a viewing")
            .navigationBarTitleDisplayMode(.inline)
            .closeButton()
        }
    }
}

private struct BookForm: View {
    let car: CarCard
    @Environment(Session.self) private var session
    @State private var days = Branch.showroom.viewingDays(count: 10)
    @State private var dayId: String?
    @State private var at: Date?
    @State private var sending = false
    @State private var error: Error?
    @State private var sent: Enquiry?
    @State private var showLogin = false

    private var day: Branch.ViewingDay? { days.first { $0.id == (dayId ?? days.first?.id) } }

    var body: some View {
        if let sent {
            SentView(title: "Viewing requested", detail: "You asked for \(sent.viewingAt.map { Format.dateTime($0.apiDate) } ?? "a viewing") at \(Branch.showroom.name). We’ll confirm the time with you.", enquiry: sent, car: car)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CarLine(car: car)
                    Divider()
                    Text("Pick a day").font(.headline)
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(days) { d in
                                let on = d.id == day?.id
                                Button { dayId = d.id; at = nil } label: {
                                    VStack(spacing: 2) {
                                        Text(d.dayName).font(.caption2.weight(.medium)).foregroundStyle(on ? Color.weeleeOnStrong : Color.secondary)
                                        Text(String(d.day)).font(.headline)
                                    }
                                    .frame(minWidth: 60)
                                    .padding(.vertical, 10)
                                    .foregroundStyle(on ? Color.weeleeOnStrong : Color.primary)
                                    .background(on ? Color.weeleeStrong : Color(.systemBackground), in: .rect(cornerRadius: 10))
                                    .overlay { RoundedRectangle(cornerRadius: 10).stroke(on ? Color.weeleeStrong : Color.weeleeLine) }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(d.dayName) \(d.day)")
                                .accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollIndicators(.hidden)
                    .padding(.horizontal, -16)
                    Text("Pick a time").font(.headline)
                    FlowLayout(spacing: 8) {
                        ForEach(day?.times ?? [], id: \.self) { time in
                            Chip(label: Format.clock(time), selected: at == time) { at = time }
                        }
                    }
                    InfoRow(icon: "mappin.and.ellipse", title: Branch.showroom.name, detail: Branch.showroom.address)
                        .padding(14)
                        .background(Color.weeleeSurface, in: .rect(cornerRadius: 12))
                    InlineError(error)
                }
                .padding(16)
            }
            .safeAreaInset(edge: .bottom) {
                WeeleeButton(at.map { session.isLoggedIn ? "Request \(Format.dateTime($0))" : "Log in to request" } ?? "Pick a time", busy: sending) {
                    Task { await send() }
                }
                .disabled(at == nil)
                .padding(16)
                .background(.bar)
            }
            .sheet(isPresented: $showLogin) { LoginFlow() }
        }
    }

    private func send() async {
        guard session.isLoggedIn else { showLogin = true; return }
        guard let at else { return }
        sending = true
        defer { sending = false }
        do {
            sent = try await API.shared.sendEnquiry(.init(
                kind: .viewing, topic: "Viewing",
                message: "Hi, I’d like to view the \(car.name) (\(car.stockNumber)) on \(Format.dateTime(at)).",
                contactBy: session.user?.contactBy ?? .whatsApp, vehicleId: car.id, viewingAt: Format.isoString(at)))
            session.activityChanged()
        } catch {
            self.error = error
        }
    }
}

/// Shown in place of a form once it has been sent.
struct SentView: View {
    let title: String
    let detail: String
    let enquiry: Enquiry
    var car: CarCard?

    @Environment(Navigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Art.success.image.resizable().scaledToFit().frame(maxWidth: 280).frame(maxWidth: .infinity)
                Text(title).font(.largeTitle.bold())
                Text(detail).foregroundStyle(.secondary)
                if let car {
                    CarLine(car: car).padding(12).overlay { RoundedRectangle(cornerRadius: 12).stroke(Color.weeleeLine) }
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                WeeleeButton("View my enquiry") {
                    dismiss()
                    navigator.push(.enquiry(enquiry.id))
                }
                WeeleeButton("Keep browsing", kind: .outline) { dismiss() }
            }
            .padding(16)
            .background(.bar)
        }
        .sensoryFeedback(.success, trigger: enquiry.id)
    }
}

extension View {
    /// A close button for screens shown as a sheet.
    func closeButton() -> some View { modifier(CloseButton()) }
}

private struct CloseButton: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close", systemImage: "xmark") { dismiss() }
            }
        }
    }
}

#Preview("Enquire") {
    NavigationStack { EnquireForm(car: .sample, topic: nil, message: nil) }
        .environment(Session.shared)
        .environment(Navigator())
}

#Preview("Book") {
    NavigationStack { BookForm(car: .sample) }
        .environment(Session.shared)
        .environment(Navigator())
}
