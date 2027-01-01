import SwiftUI

/// Saved cars, with price drops, and saved searches, with new arrivals.
struct FavouritesScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @State private var tab = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Show", selection: $tab) {
                    Text(store.favourites.isEmpty ? "Cars" : "Cars · \(store.favourites.count)").tag(0)
                    Text(store.savedSearches.isEmpty ? "Saved searches" : "Searches · \(store.savedSearches.count)").tag(1)
                }
                .pickerStyle(.segmented)
                if tab == 0 { SavedCars() } else { SavedSearches() }
            }
            .padding(16)
        }
        .navigationTitle("Favourites")
        .toolbar {
            if tab == 0 && store.favourites.count > 1 {
                Button("Compare") { navigator.push(.compare) }
            }
        }
    }
}

private struct SavedCars: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @State private var cars: [CarCard]?
    @State private var error: Error?

    private var ids: [Int] { store.favourites.map(\.id).sorted() }

    var body: some View {
        Group {
            if store.favourites.isEmpty {
                MessageView(art: .heart, title: "Save the cars you like", detail: "Tap the heart on any car to keep it here. We’ll show you if the price drops.") {
                    WeeleeButton("Find a car") { navigator.show(.home) }
                }
            } else if let cars {
                let byId = Dictionary(uniqueKeysWithValues: cars.map { ($0.id, $0) })
                let gone = store.favourites.filter { byId[$0.id] == nil }
                ForEach(store.favourites, id: \.id) { favourite in
                    if let car = byId[favourite.id] {
                        CarLargeCard(car: car, badge: car.price < favourite.price ? "\(Format.rand(favourite.price - car.price)) less than when you saved it" : nil)
                    }
                }
                if !gone.isEmpty {
                    HStack(spacing: 12) {
                        Text("\(Format.plural(gone.count, "saved car")) \(gone.count == 1 ? "is" : "are") no longer for sale.").font(.footnote)
                        Spacer()
                        Button("Remove") { store.favourites.removeAll { byId[$0.id] == nil } }.fontWeight(.semibold).tint(Color.weeleeLink)
                    }
                    .padding(14)
                    .background(Color.weeleeSurface, in: .rect(cornerRadius: 12))
                }
            } else if let error {
                InlineError(error)
                WeeleeButton("Try again", kind: .outline) { Task { await load() } }
            } else {
                CarListSkeleton()
            }
        }
        .task(id: ids) { await load() }
    }

    private func load() async {
        guard !ids.isEmpty else { return }
        do {
            cars = try await API.shared.cars(ids: ids)
            error = nil
        } catch is CancellationError {
        } catch {
            if cars == nil { self.error = error }
        }
    }
}

private struct SavedSearches: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @State private var newest: [String: CarList] = [:]

    var body: some View {
        if store.savedSearches.isEmpty {
            MessageView(art: .find, title: "Save a search", detail: "Search for the kind of car you want, then tap Save. New arrivals are counted here.") {
                WeeleeButton("Start a search") { navigator.sheet = .search }
            }
        } else {
            VStack(spacing: 0) {
                ForEach(store.savedSearches, id: \.filters.key) { search in
                    row(search)
                }
            }
            .task(id: store.savedSearches.map(\.filters.key)) {
                for search in store.savedSearches where newest[search.filters.key] == nil {
                    if let list = try? await API.shared.newest(search.filters) { newest[search.filters.key] = list }
                }
            }
        }
    }

    private func row(_ search: SavedSearch) -> some View {
        let data = newest[search.filters.key]
        let fresh = data?.cars.filter { $0.id > search.seenId }.count ?? 0
        return HStack {
            Button {
                if let first = data?.cars.first { store.markSeen(search, newestId: first.id) }
                navigator.openResults(search.filters)
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(search.filters.title).fontWeight(.semibold).foregroundStyle(.primary)
                        Text([search.filters.subtitle, data.map { Format.plural($0.total, "car") }].compactMap { $0 }.joined(separator: " · "))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if fresh > 0 { Badge(label: fresh >= 50 ? "50+ new" : "\(fresh) new", tone: .accent) }
                }
                .padding(.vertical, 14)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Button { store.savedSearches.removeAll { $0 == search } } label: {
                Image(systemName: "trash").foregroundStyle(.secondary).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove saved search \(search.filters.title)")
        }
        .overlay(alignment: .bottom) { Divider() }
    }
}

/// Two saved cars side by side.
struct CompareScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @State private var picked: [Int] = []

    private let rows: [(String, (CarCard) -> String)] = [
        ("Price", { Format.rand($0.price) }), ("Per month", { $0.monthly.map { "Est. \(Format.rand($0))" } ?? "–" }),
        ("Year", { $0.year.map(String.init) ?? "–" }), ("Mileage", { Format.km($0.mileageKm) }), ("Gearbox", \.gearbox),
        ("Fuel", \.fuel), ("Body", \.body), ("Colour", { $0.colour ?? "–" }),
    ]

    var body: some View {
        let ids = store.favourites.map(\.id).sorted()
        Loaded(id: ids, load: { try await API.shared.cars(ids: ids) }) { cars, _ in
            let shown = picked.count == 2 ? picked : cars.prefix(2).map(\.id)
            let pair = shown.compactMap { id in cars.first { $0.id == id } }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if cars.count > 2 {
                        Text("Tap a car to compare it").font(.footnote).foregroundStyle(.secondary)
                        FlowLayout(spacing: 8) {
                            ForEach(cars) { car in
                                Chip(label: "\(car.name) \(car.year.map(String.init) ?? "")", selected: shown.contains(car.id)) {
                                    if !shown.contains(car.id) { picked = [shown[1], car.id] }
                                }
                            }
                        }
                    }
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(pair) { car in
                            VStack(alignment: .leading, spacing: 8) {
                                CarPhoto(path: car.photo).aspectRatio(4 / 3, contentMode: .fit).clipShape(.rect(cornerRadius: 10))
                                Text(car.name).fontWeight(.semibold).lineLimit(1)
                                WeeleeButton("View", compact: true) { navigator.push(.car(car.id)) }
                            }
                        }
                    }
                    VStack(spacing: 0) {
                        ForEach(rows, id: \.0) { label, value in
                            HStack(alignment: .top, spacing: 10) {
                                Text(label).font(.footnote).foregroundStyle(.secondary).frame(minWidth: 78, alignment: .leading)
                                ForEach(pair) { Text(value($0)).font(.footnote.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading) }
                            }
                            .padding(.vertical, 12)
                            .overlay(alignment: .top) { Divider() }
                        }
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { FavouritesScreen().weeleeDestinations() }
        .environment(LocalStore.preview())
        .environment(Navigator())
}
