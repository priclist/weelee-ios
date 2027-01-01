import SwiftUI

/// Enquiries, viewings and cars being sold, newest first.
struct ActivityScreen: View {
    enum Filter: String, CaseIterable { case all = "All", buying = "Buying", selling = "Selling" }

    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator
    @State private var activity: Activity?
    @State private var error: Error?
    @State private var filter: Filter = .all

    var body: some View {
        Group {
            if !session.isLoggedIn {
                ScrollView {
                    MessageView(art: .bell, title: "Log in to see your activity", detail: "Your enquiries, viewings and offers are kept here.") {
                        WeeleeButton("Log in or sign up") { navigator.sheet = .login }
                    }
                }
            } else {
                list
            }
        }
        .navigationTitle("Activity")
        .task(id: "\(session.isLoggedIn)-\(session.activityVersion)") { await load() }
    }

    private var list: some View {
        let enquiries = filter == .selling ? [] : (activity?.enquiries ?? []).map { Item.enquiry($0) }
        let sells = filter == .buying ? [] : (activity?.sells ?? []).map { Item.sell($0) }
        let items = (enquiries + sells).sorted { $0.createdAt > $1.createdAt }
        return List {
            Section {
                Picker("Show", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .listRowSeparator(.hidden)
            }
            if let error, activity == nil {
                InlineError(error)
                WeeleeButton("Try again", kind: .outline) { Task { await load() } }.listRowSeparator(.hidden)
            } else if activity == nil {
                ProgressView().frame(maxWidth: .infinity).padding(40).listRowSeparator(.hidden)
            } else if items.isEmpty {
                MessageView(art: .empty, title: "Nothing here yet", detail: "Your enquiries, viewings and offers will show up here.") {
                    if filter != .selling { WeeleeButton("Find a car") { navigator.show(.home) } }
                    if filter != .buying { WeeleeButton("Sell my car", kind: .outline) { navigator.show(.sell) } }
                }
                .listRowSeparator(.hidden)
            } else {
                ForEach(items) { item in
                    NavigationLink(value: item.route) { row(item) }
                }
            }
        }
        .listStyle(.plain)
        .refreshable { await load() }
    }

    @ViewBuilder
    private func row(_ item: Item) -> some View {
        HStack(spacing: 12) {
            switch item {
            case .enquiry(let e):
                if let car = e.car {
                    CarPhoto(path: car.photo).frame(width: 80, height: 60).clipShape(.rect(cornerRadius: 8))
                } else {
                    tile("phone")
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(e.car?.name ?? e.topic).fontWeight(.semibold).lineLimit(1)
                    Text(e.viewingAt.map { "Requested \(Format.dateTime($0.apiDate))" } ?? "\(e.kind.label) · \(e.topic)")
                        .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    if e.lastSender == .weelee { Badge(label: "Weelee replied", tone: .info) } else { Badge(label: "Waiting for reply", tone: .muted) }
                }
            case .sell(let s):
                tile("car.side")
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(s.details.make) \(s.details.model)").fontWeight(.semibold).lineLimit(1)
                    Text("Selling · \(s.deciding && !s.openOffers.isEmpty ? Format.plural(s.openOffers.count, "offer") : s.status.label)")
                        .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    if s.deciding, let best = s.openOffers.first { Badge(label: "Best offer \(Format.rand(best.amount))") } else { Badge(label: s.status.label, tone: .muted) }
                }
            }
            Spacer(minLength: 0)
            Text(Format.ago(item.createdAt)).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func tile(_ icon: String) -> some View {
        Image(systemName: icon)
            .foregroundStyle(Color.weeleeLink)
            .frame(width: 80, height: 60)
            .background(Color.weeleeTint, in: .rect(cornerRadius: 8))
    }

    private func load() async {
        guard session.isLoggedIn else { activity = nil; return }
        do {
            let loaded = try await API.shared.activity()
            activity = loaded
            session.waiting = loaded.waiting
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error
        }
    }

    private enum Item: Identifiable {
        case enquiry(Enquiry), sell(SellRequest)
        var id: String {
            switch self {
            case .enquiry(let e): "e\(e.id)"
            case .sell(let s): "s\(s.id)"
            }
        }
        var createdAt: Date {
            switch self {
            case .enquiry(let e): e.createdAt.apiDate
            case .sell(let s): s.createdAt.apiDate
            }
        }
        var route: Route {
            switch self {
            case .enquiry(let e): .enquiry(e.id)
            case .sell(let s): .sell(s.id)
            }
        }
    }
}

#Preview {
    NavigationStack { ActivityScreen().weeleeDestinations() }
        .environment(Session.shared)
        .environment(Navigator())
        .environment(LocalStore.preview())
}
