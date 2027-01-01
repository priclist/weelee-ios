import SwiftUI

/// Where a car being sold is up to, with its photos and details.
struct SellDetailScreen: View {
    let id: Int
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator
    @State private var sell: SellRequest?
    @State private var error: Error?
    @State private var uploading: Slot?
    @State private var uploadError: Error?
    @State private var version = Int(Date.now.timeIntervalSince1970)

    var body: some View {
        Group {
            if let sell { content(sell) } else if let error { FailedView(error: error) { Task { await load() } } } else { LoadingView() }
        }
        .navigationTitle(sell.map { "\($0.details.make) \($0.details.model)" } ?? "Your car")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: session.activityVersion) { await load() }
    }

    private func content(_ sell: SellRequest) -> some View {
        let d = sell.details
        let steps = progress(sell)
        let current = steps.firstIndex { !$0.done }
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Progress").font(.headline)
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                        let lit = s.done || i == current
                        HStack(alignment: .top, spacing: 14) {
                            ZStack {
                                Circle().fill(lit ? Color.weeleeAccent : Color(.systemBackground))
                                    .overlay { Circle().stroke(Color.weeleeLine, lineWidth: lit ? 0 : 1) }
                                if s.done { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(Color.weeleeInk) }
                                else if i == current { Circle().fill(Color.weeleeStrong).frame(width: 10, height: 10) }
                            }
                            .frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(s.title).fontWeight(.semibold).foregroundStyle(lit ? .primary : .secondary)
                                Text(s.detail).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(s.title), \(s.done ? "done" : i == current ? "now" : "to come"). \(s.detail)")
                    }
                }
                Text("Photos").font(.headline)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(Slot.allCases) { slot in
                        PhotoSlotView(slot: slot, hasPhoto: sell.photos.contains(slot), busy: uploading == slot) {
                            UploadedPhoto(request: API.shared.sellPhotoRequest(sellId: id, slot: slot, version: version))
                        } onPicked: { image in
                            Task { await upload(image, slot: slot) }
                        }
                        .disabled(uploading != nil)
                    }
                }
                InlineError(uploadError)
                Text("Details").font(.headline)
                VStack(spacing: 0) {
                    KeyValueRow(label: "Vehicle", value: [String(d.year), d.make, d.model, d.variant].filter { !$0.isEmpty }.joined(separator: " "))
                    KeyValueRow(label: "Mileage", value: Format.km(d.mileageKm))
                    KeyValueRow(label: "Condition", value: d.condition)
                    KeyValueRow(label: "Fuel and gearbox", value: "\(d.fuel), \(d.gearbox)")
                    if let settlement = d.settlement, settlement > 0 { KeyValueRow(label: "Settlement", value: Format.rand(settlement)) }
                    KeyValueRow(label: "Car is in", value: d.location)
                }
            }
            .padding(16)
        }
        .refreshable { await load() }
        .safeAreaInset(edge: .bottom) {
            if !sell.offers.isEmpty {
                WeeleeButton("See \(Format.plural(sell.offers.count, "offer"))") { navigator.push(.offers(id)) }
                    .padding(16)
                    .background(.bar)
            }
        }
    }

    private func progress(_ sell: SellRequest) -> [(title: String, detail: String, done: Bool)] {
        let at = sell.status.order
        let open = sell.openOffers.count
        let accepted = sell.offers.first { $0.accepted }
        return [
            ("Car sent to Weelee", Format.dateTime(sell.createdAt.apiDate), true),
            ("Consultant contacts you", "During business hours", at >= 1 || open > 0),
            (accepted == nil ? "Offers" : "Offer accepted", accepted.map { Format.rand($0.amount) } ?? (open > 0 ? "\(Format.plural(open, "offer")) waiting for you" : "We’ll show them here"), at >= 2),
            ("Inspection", "We come to you, free", at >= 3),
            ("Payment", "Usually within 24 hours", at >= 4),
        ]
    }

    private func load() async {
        do {
            sell = try await API.shared.sellRequest(id)
            error = nil
        } catch is CancellationError {
        } catch {
            if sell == nil { self.error = error }
        }
    }

    private func upload(_ image: UIImage, slot: Slot) async {
        guard let jpeg = SellPhotos.jpeg(image) else { return }
        uploading = slot
        uploadError = nil
        defer { uploading = nil }
        do {
            try await API.shared.uploadSellPhoto(sellId: id, slot: slot, jpeg: jpeg)
            version += 1
            await load()
            session.activityChanged()
        } catch {
            uploadError = error
        }
    }
}

/// A photo the customer already sent, which needs their login to load.
private struct UploadedPhoto: View {
    let request: URLRequest?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() } else { Color.weeleeSurface }
        }
        .task(id: request?.url) {
            guard let request, let (data, _) = try? await URLSession.shared.data(for: request) else { return }
            image = UIImage(data: data)
        }
    }
}

/// Offers on a car, best first, with a way to accept one.
struct OffersScreen: View {
    let id: Int
    @Environment(Session.self) private var session
    @State private var sell: SellRequest?
    @State private var error: Error?
    @State private var accepting: Offer?
    @State private var confirming: Offer?
    @State private var acceptError: Error?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if let sell { content(sell) } else if let error { FailedView(error: error) { Task { await load() } } } else { LoadingView() }
        }
        .navigationTitle("Your offers")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert(confirming.map { "Accept \(Format.rand($0.amount))?" } ?? "", isPresented: Binding { confirming != nil } set: { if !$0 { confirming = nil } }, presenting: confirming) { offer in
            Button("Accept offer") { Task { await accept(offer) } }
            Button("Not yet", role: .cancel) {}
        } message: { _ in
            Text("We’ll share your details with this buyer and arrange a free inspection. The final amount is confirmed after the inspection.")
        }
    }

    private func content(_ sell: SellRequest) -> some View {
        let best = sell.openOffers.first
        let accepted = sell.offers.first { $0.accepted }
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(sell.offers) { o in
                    let top = sell.deciding ? o == best : o.accepted
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(Format.rand(o.amount)).font(.title2.bold()).foregroundStyle(o.expired ? .secondary : .primary)
                            Spacer()
                            if o.accepted { Badge(label: "Accepted", tone: .accent) }
                            else if o.expired { Badge(label: "Expired", tone: .muted) }
                            else if top && sell.offers.count > 1 { Badge(label: "Best offer", tone: .accent) }
                        }
                        Text("\(o.buyer) · \(o.expired ? "Ended" : "Valid until") \(Format.dateTime(o.validUntil.apiDate))").font(.footnote).foregroundStyle(.secondary)
                        if sell.deciding && !o.expired {
                            WeeleeButton("Accept this offer", kind: top ? .primary : .outline, busy: accepting == o) { confirming = o }
                                .disabled(accepting != nil)
                        }
                    }
                    .padding(16)
                    .background(top ? Color.weeleeTint : Color(.systemBackground), in: .rect(cornerRadius: 14))
                    .overlay { RoundedRectangle(cornerRadius: 14).stroke(top ? Color.weeleeAccent : Color.weeleeLine, lineWidth: top ? 2 : 1) }
                }
                InlineError(acceptError)
                if let settlement = sell.details.settlement, let chosen = accepted ?? best, chosen.amount > settlement {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "info.circle")
                        Text("After your \(Format.rand(settlement)) settlement, \(Format.rand(chosen.amount)) leaves you about \(Format.rand(chosen.amount - settlement)).").font(.footnote)
                    }
                    .padding(14)
                    .background(Color.weeleeSurface, in: .rect(cornerRadius: 12))
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            if !sell.deciding {
                WeeleeButton("Track my car") { dismiss() }.padding(16).background(.bar)
            }
        }
    }

    private func load() async {
        do {
            sell = try await API.shared.sellRequest(id)
            error = nil
        } catch is CancellationError {
        } catch {
            if sell == nil { self.error = error }
        }
    }

    private func accept(_ offer: Offer) async {
        accepting = offer
        defer { accepting = nil }
        do {
            sell = try await API.shared.acceptOffer(sellId: id, offerId: offer.id)
            acceptError = nil
            session.activityChanged()
        } catch {
            acceptError = error
            await load()
        }
    }
}
