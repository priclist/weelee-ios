import SwiftUI

/// Sell a car in four steps, then review. Every answer is saved on the phone as it's typed.
struct SellNewScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss

    @State private var problem: String?
    @State private var atForm = false
    @State private var sending = false
    @State private var sendError: Error?
    @State private var sent: (id: Int, failedPhotos: Int)?
    @State private var showLogin = false
    @State private var makes: [FilterOptions.Make] = []

    private var draft: SellDraft { store.sellDraft }
    private var step: Int { draft.step }

    var body: some View {
        if let sent {
            SentCarView(id: sent.id, failedPhotos: sent.failedPhotos)
        } else if atForm {
            WeeleeFormView(draft: draft, onClose: { atForm = false }) {
                store.sellDraft.atWeelee = true
                atForm = false
                Task { await send() }
            }
        } else {
            NavigationStack {
                VStack(spacing: 0) {
                    if step < SellDraft.reviewStep { progress }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) { content }
                            .padding(16)
                            .id(step)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
                .safeAreaInset(edge: .bottom) { footer }
                .navigationTitle(step == SellDraft.reviewStep ? "Check your details" : "Sell your car")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if step > 0 {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Previous step", systemImage: "chevron.left") { go(step - 1) }.disabled(sending)
                        }
                    }
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { dismiss() }
                    }
                }
                .sheet(isPresented: $showLogin) { LoginFlow() }
                .task { if let o = try? await API.shared.filterOptions() { makes = o.makes } }
                .onAppear(perform: prefill)
            }
        }
    }

    // MARK: Header and footer

    private var progress: some View {
        // SwiftUI can re-evaluate this header while it animates away on the way to the review step,
        // so the index is clamped rather than trusting the `step < reviewStep` check around it.
        let shown = min(step, SellDraft.stepLabels.count - 1)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                ForEach(1...4, id: \.self) { i in
                    Capsule().fill(i <= SellDraft.filledBars[shown] ? Color.weeleeAccent : Color.weeleeLine).frame(height: 5)
                }
            }
            Text("\(SellDraft.stepLabels[shown]). Saved on this phone.").font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .accessibilityElement()
        .accessibilityLabel(SellDraft.stepLabels[shown])
        .animation(.snappy, value: step)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if step == SellDraft.reviewStep {
                WeeleeButton(!session.isLoggedIn ? "Log in to send" : draft.atWeelee == true ? "Save to my account" : "Continue to Weelee", busy: sending) {
                    if !session.isLoggedIn { showLogin = true } else if draft.atWeelee == true { Task { await send() } } else { atForm = true }
                }
            } else {
                InlineError(text: problem)
                WeeleeButton(step == 4 ? "Review" : step == 3 && draft.photos.isEmpty ? "Add photos later" : "Next") {
                    if let issue = draft.missing(on: step) { problem = issue } else { go(step + 1) }
                }
            }
        }
        .padding(16)
        .background(.bar)
        .sensoryFeedback(.error, trigger: problem)
    }

    private func go(_ next: Int) {
        problem = nil
        withAnimation(.snappy) { store.sellDraft.step = next }
    }

    /// Fill in what the account already knows, without overwriting anything typed.
    private func prefill() {
        guard let user = session.user else { return }
        var d = store.sellDraft
        if d.name.isEmpty { d.name = user.fullName }
        if d.email.isEmpty { d.email = user.email }
        if d.phone.isEmpty { d.phone = user.phone }
        if d.location.isEmpty { d.location = user.area }
        if d != store.sellDraft { store.sellDraft = d }
    }

    /// A binding into the saved draft that clears the last problem when changed.
    private func field<T>(_ key: WritableKeyPath<SellDraft, T>) -> Binding<T> {
        Binding { store.sellDraft[keyPath: key] } set: { store.sellDraft[keyPath: key] = $0; problem = nil }
    }

    // MARK: Steps

    @ViewBuilder
    private var content: some View {
        switch step {
        case 0: category
        case 1: makeAndModel
        case 2: details
        case 3: photos
        case 4: aboutYou
        default: review
        }
    }

    private var category: some View {
        Group {
            Text("What are you selling?").font(.title2.bold())
            ForEach(SellCategory.allCases) { value in
                let on = draft.category == value
                Button { field(\.category).wrappedValue = value } label: {
                    HStack(spacing: 18) {
                        Image(systemName: value.symbol).font(.title).foregroundStyle(on ? Color.weeleeLink : .primary).frame(width: 44)
                        Text(value.rawValue).font(.headline)
                        Spacer()
                        if on { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Color.weeleeLink) }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .frame(minHeight: 90)
                    .background(on ? Color.weeleeTint : Color(.systemBackground), in: .rect(cornerRadius: 16))
                    .overlay { RoundedRectangle(cornerRadius: 16).stroke(on ? Color.weeleeAccent : Color.weeleeLine, lineWidth: on ? 2 : 1) }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
    }

    private var makeAndModel: some View {
        let typed = draft.make.trimmed.lowercased()
        let matches = draft.category == .car && !typed.isEmpty
            ? Array(makes.filter { $0.name.lowercased().hasPrefix(typed) && $0.name.lowercased() != typed }.prefix(6)) : []
        return Group {
            Text("Tell us what it is").font(.title2.bold())
            LabeledField(label: "Year", text: field(\.year), placeholder: "2022", keyboard: .numberPad, maxLength: 4)
            LabeledField(label: "Make", text: field(\.make), placeholder: draft.category == .bike ? "Honda" : "Hyundai", capitalization: .words, maxLength: 60)
            if !matches.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(matches, id: \.value) { m in Chip(label: m.name) { field(\.make).wrappedValue = m.name } }
                }
            }
            LabeledField(label: "Model", text: field(\.model), capitalization: .words, maxLength: 60)
            LabeledField(label: "Variant (optional)", text: field(\.variant), placeholder: "1.2 Motion", maxLength: 100)
        }
    }

    private var details: some View {
        Group {
            Text("A few more details").font(.title2.bold())
            Text("The more accurate you are, the more accurate your offers will be.").foregroundStyle(.secondary)
            LabeledField(label: "Mileage in km", text: field(\.mileage), placeholder: "50 000", keyboard: .numberPad, maxLength: 9)
            LabeledField(label: "Colour", text: field(\.colour), placeholder: "White", capitalization: .words, maxLength: 40)
            ChoiceChips("Fuel", options: ["Petrol", "Diesel", "Hybrid", "Electric"], selection: draft.fuel) { field(\.fuel).wrappedValue = $0 }
            ChoiceChips("Gearbox", options: ["Manual", "Automatic"], selection: draft.gearbox) { field(\.gearbox).wrappedValue = $0 }
            ChoiceChips("Condition", options: ["Great", "Good", "Fair", "Poor"], selection: draft.condition) { field(\.condition).wrappedValue = $0 }
            ChoiceChips("Service history", options: SellDraft.histories.map(\.label), selection: draft.serviceHistory) { field(\.serviceHistory).wrappedValue = $0 }
            ChoiceChips("How long have you owned it?", options: SellDraft.ownedOptions, selection: draft.ownedFor) { field(\.ownedFor).wrappedValue = $0 }
            LabeledField(label: "Number plate, if you know it", text: field(\.plate), placeholder: "WEELEEGP", capitalization: .characters, maxLength: 12)
            LabeledField(label: "Damage or past repairs (optional)", text: field(\.damage), multiline: true, maxLength: 500)
            YesNoChips(label: "Do you have the registration papers?", value: draft.hasPapers) { field(\.hasPapers).wrappedValue = $0 }
            YesNoChips(label: "Is it still under warranty?", value: draft.warranty) { field(\.warranty).wrappedValue = $0 }
            YesNoChips(label: "Is it financed?", value: draft.financed) { field(\.financed).wrappedValue = $0 }
            if draft.financed == true {
                LabeledField(label: "Settlement amount, if you know it", text: field(\.settlement), prefix: "R", keyboard: .numberPad, maxLength: 11)
            }
            YesNoChips(label: "Are you the owner?", value: draft.isOwner) { field(\.isOwner).wrappedValue = $0 }
        }
    }

    private var photos: some View {
        Group {
            Text("Add photos of your \((draft.category ?? .car).rawValue.lowercased())").font(.title2.bold())
            Text("Clear outside photos get you offers faster.").foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Slot.allCases) { slot in
                    let name = draft.photos[slot]
                    PhotoSlotView(slot: slot, hasPhoto: name != nil) {
                        if let name, let image = UIImage(contentsOfFile: SellPhotos.url(name).path()) {
                            Image(uiImage: image).resizable().scaledToFill()
                        }
                    } onPicked: { image in
                        if let saved = SellPhotos.save(image, slot: slot) { store.sellDraft.photos[slot] = saved }
                    }
                }
            }
            HStack(spacing: 12) {
                Image(systemName: "sparkles").foregroundStyle(Color.weeleeLink)
                Text("Park in daylight, away from other cars, and fit the whole car in.").font(.footnote)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.weeleeTint, in: .rect(cornerRadius: 12))
        }
    }

    private var aboutYou: some View {
        Group {
            Text("How do we reach you?").font(.title2.bold())
            LabeledField(label: "Name and surname", text: field(\.name), content: .name, capitalization: .words, maxLength: 100)
            LabeledField(label: "Email", text: field(\.email), keyboard: .emailAddress, content: .emailAddress, capitalization: .never, maxLength: 100)
            LabeledField(label: "Cellphone number", text: field(\.phone), placeholder: "082 000 0000", keyboard: .phonePad, content: .telephoneNumber, maxLength: 16)
            LabeledField(label: "WhatsApp number, if it’s different", text: field(\.whatsapp), keyboard: .phonePad, maxLength: 16)
            LabeledField(label: "Where is the car?", text: field(\.location), placeholder: "Centurion, Gauteng", maxLength: 100)
            LabeledField(label: "Price you’d like (optional)", text: field(\.price), prefix: "R", keyboard: .numberPad, maxLength: 11)
            ChoiceChips("When do you want to sell?", options: ["Now", "This week", "This month", "Next month"], selection: draft.when) { field(\.when).wrappedValue = $0 }
            CheckRow(label: "I also want to buy a car", checked: draft.alsoBuying) { field(\.alsoBuying).wrappedValue.toggle() }
        }
    }

    private var review: some View {
        let settlement = Format.number(draft.settlement)
        let price = Format.number(draft.price)
        return Group {
            Text("\(draft.year) \(draft.make) \(draft.model)").font(.title2.bold())
            VStack(spacing: 0) {
                if !draft.variant.trimmed.isEmpty { KeyValueRow(label: "Variant", value: draft.variant) }
                KeyValueRow(label: "Mileage", value: Format.km(Format.number(draft.mileage) ?? 0))
                KeyValueRow(label: "Colour", value: draft.colour)
                KeyValueRow(label: "Fuel and gearbox", value: "\(draft.fuel ?? ""), \(draft.gearbox ?? "")")
                KeyValueRow(label: "Condition", value: draft.condition ?? "")
                KeyValueRow(label: "Service history", value: draft.serviceHistory ?? "")
                KeyValueRow(label: "Owned for", value: draft.ownedFor ?? "")
                if !draft.plate.trimmed.isEmpty { KeyValueRow(label: "Number plate", value: draft.plate) }
                KeyValueRow(label: "Financed", value: draft.financed != true ? "No" : settlement.map { "Yes, \(Format.rand($0)) to settle" } ?? "Yes")
                KeyValueRow(label: "Photos", value: "\(draft.photos.count) of 4")
                KeyValueRow(label: "Selling", value: draft.when ?? "")
                if let price { KeyValueRow(label: "Price you’d like", value: Format.rand(price)) }
                KeyValueRow(label: "Contact", value: draft.name)
                KeyValueRow(label: "Cellphone", value: draft.phone)
                KeyValueRow(label: "Car is in", value: draft.location)
            }
            if draft.atWeelee != true {
                WeeleeButton("Edit details", kind: .outline) { go(1) }.disabled(sending)
            }
            InlineError(sendError)
            Text(draft.atWeelee == true
                 ? "Weelee has your car. Save it to your account to track it here."
                 : "Next, we open Weelee’s own form and fill in these details\(draft.photos.isEmpty ? "" : " and photos") for you. Check them there, then tap Submit.")
            Text("All offers are subject to an inspection. By sending, you agree to Weelee’s selling terms, which are under Profile, Legal.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func send() async {
        sending = true
        defer { sending = false }
        do {
            let result = try await submitSell(store.sellDraft)
            store.sellDraft = SellDraft()
            SellPhotos.removeAll()
            sent = (result.sell.id, result.failedPhotos)
        } catch {
            sendError = error
        }
    }
}

/// Shown once the car has been sent.
private struct SentCarView: View {
    let id: Int
    let failedPhotos: Int
    @Environment(Navigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Art.success.image.resizable().scaledToFit().frame(maxWidth: 280).frame(maxWidth: .infinity).padding(.top, 24)
                    Text("We’ve got your car").font(.largeTitle.bold())
                    Text("A sales consultant will be in touch during business hours. Offers show up under Activity.").foregroundStyle(.secondary)
                    if failedPhotos > 0 {
                        InlineError(text: "\(Format.plural(failedPhotos, "photo")) didn’t upload. Open your car to add \(failedPhotos == 1 ? "it" : "them") again.")
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Business hours").fontWeight(.semibold)
                        Text(Branch.showroom.hoursLines.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.weeleeSurface, in: .rect(cornerRadius: 12))
                }
                .padding(16)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    WeeleeButton("Track my car") {
                        dismiss()
                        navigator.show(.activity)
                        navigator.push(.sell(id))
                    }
                    WeeleeButton("Done", kind: .outline) { dismiss() }
                }
                .padding(16)
                .background(.bar)
            }
            .sensoryFeedback(.success, trigger: id)
        }
    }
}

#Preview {
    let store = LocalStore.preview()
    store.sellDraft.step = 2
    return SellNewScreen()
        .environment(store)
        .environment(Session.shared)
        .environment(Navigator())
}
