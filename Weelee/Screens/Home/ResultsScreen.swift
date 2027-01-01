import SwiftUI

/// Cars matching a search, loaded 20 at a time, with filters, sorting and saving.
struct ResultsScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator

    @State private var filters: Filters
    @State private var cars: [CarCard] = []
    @State private var total: Int?
    @State private var hasMore = true
    @State private var loadingMore = false
    @State private var error: Error?
    @State private var showFilters = false

    private let page = 20

    init(initial: Filters) {
        _filters = State(initialValue: initial)
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if let total, total > 0 {
                    HStack {
                        Text("\(Format.plural(total, "car")) available").fontWeight(.semibold)
                        Spacer()
                        sortMenu
                    }
                }
                if total == nil && error == nil {
                    CarListSkeleton()
                } else if let error, cars.isEmpty {
                    FailedView(error: error) { Task { await reload() } }.frame(minHeight: 400)
                } else if cars.isEmpty {
                    MessageView(art: .empty, title: "No cars match that yet", detail: "Try a higher price or remove a filter. Save the search to check for new arrivals later.") {
                        if filters.count > 0 { WeeleeButton("Clear filters") { filters = filters.cleared } }
                        WeeleeButton(store.isSaved(filters) ? "Search saved" : "Save this search", kind: .outline, action: toggleSaved)
                    }
                }
                ForEach(cars) { car in
                    CarLargeCard(car: car)
                        .onAppear { if car.id == cars.last?.id { Task { await loadMore() } } }
                }
                footer
            }
            .padding(16)
        }
        .safeAreaInset(edge: .top, spacing: 0) { chips }
        .navigationTitle(filters.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button { navigator.sheet = .search } label: {
                    VStack(spacing: 0) {
                        Text(filters.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(filters.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Change search. \(filters.title), \(filters.subtitle)")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(store.isSaved(filters) ? "Saved" : "Save", systemImage: store.isSaved(filters) ? "star.fill" : "star", action: toggleSaved)
            }
        }
        .refreshable { await reload() }
        .task(id: filters.query) { await reload() }
        .sheet(isPresented: $showFilters) {
            FiltersScreen(filters: filters) { filters = $0 }
        }
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Chip(label: filters.count > 0 ? "Filters · \(filters.count)" : "Filters", selected: filters.count > 0, icon: "slider.horizontal.3") { showFilters = true }
                ForEach(activeChips, id: \.label) { chip in
                    Chip(label: chip.label, trailing: "xmark") { filters = chip.off(filters) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .scrollIndicators(.hidden)
        .background(.bar)
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort by", selection: Binding { filters.sort ?? .newest } set: { filters.sort = $0 == .newest ? nil : $0 }) {
                ForEach(Sort.allCases) { Text($0.label).tag($0) }
            }
        } label: {
            Label((filters.sort ?? .newest).label, systemImage: "arrow.up.arrow.down")
                .font(.footnote.weight(.semibold))
                .tint(Color.weeleeLink)
        }
        .accessibilityLabel("Change sort order")
    }

    @ViewBuilder
    private var footer: some View {
        if loadingMore {
            ProgressView().padding()
        } else if let error, !cars.isEmpty {
            VStack(spacing: 10) {
                InlineError(error)
                WeeleeButton("Load more", kind: .outline) { Task { await loadMore() } }
            }
        } else if !cars.isEmpty && !hasMore {
            HStack(spacing: 12) {
                Image(systemName: "star").foregroundStyle(Color.weeleeLink)
                VStack(alignment: .leading) {
                    Text(store.isSaved(filters) ? "Search saved" : "Save this search").fontWeight(.semibold)
                    Text("See new matches under Favourites").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Button(store.isSaved(filters) ? "Remove" : "Save", action: toggleSaved).fontWeight(.semibold).tint(Color.weeleeLink)
            }
            .padding(16)
            .background(Color.weeleeTint, in: .rect(cornerRadius: 12))
        }
    }

    /// One chip per active filter; tapping it takes that filter off.
    private var activeChips: [(label: String, off: (Filters) -> Filters)] {
        var chips: [(String, (Filters) -> Filters)] = []
        let f = filters
        if f.minPrice != nil || f.maxPrice != nil {
            let price = Filters(minPrice: f.minPrice, maxPrice: f.maxPrice).title.replacingOccurrences(of: "All cars ", with: "")
            chips.append((price.prefix(1).uppercased() + price.dropFirst(), { var n = $0; n.minPrice = nil; n.maxPrice = nil; return n }))
        }
        if f.minMonthly != nil || f.maxMonthly != nil {
            let label = f.maxMonthly.map { "Under \(Format.rand($0)) pm" } ?? "Over \(Format.rand(f.minMonthly ?? 0)) pm"
            chips.append((label, { var n = $0; n.minMonthly = nil; n.maxMonthly = nil; return n }))
        }
        if let make = f.make, !make.isEmpty { chips.append((Filters(make: make).title, { var n = $0; n.make = nil; return n })) }
        if let body = f.body, !body.isEmpty { chips.append((body.joined(separator: ", "), { var n = $0; n.body = nil; return n })) }
        if let gearbox = f.gearbox { chips.append((gearbox, { var n = $0; n.gearbox = nil; return n })) }
        if let fuel = f.fuel, !fuel.isEmpty { chips.append((fuel.joined(separator: ", "), { var n = $0; n.fuel = nil; return n })) }
        if let year = f.minYear { chips.append(("\(year) or newer", { var n = $0; n.minYear = nil; return n })) }
        if let km = f.maxKm { chips.append(("Under \(Format.km(km))", { var n = $0; n.maxKm = nil; return n })) }
        if let colour = f.colour, !colour.isEmpty { chips.append((colour.joined(separator: ", "), { var n = $0; n.colour = nil; return n })) }
        if let seats = f.minSeats { chips.append(("\(seats)+ seats", { var n = $0; n.minSeats = nil; return n })) }
        return chips.map { (label: $0.0, off: $0.1) }
    }

    private func toggleSaved() {
        store.toggleSavedSearch(filters, newestId: cars.map(\.id).max() ?? 0)
    }

    private func reload() async {
        do {
            let list = try await API.shared.cars(filters, limit: page)
            cars = list.cars
            total = list.total
            hasMore = list.cars.count == page
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error
            if total == nil { total = nil }
        }
    }

    private func loadMore() async {
        guard hasMore, !loadingMore, total != nil else { return }
        loadingMore = true
        defer { loadingMore = false }
        do {
            let list = try await API.shared.cars(filters, limit: page, offset: cars.count)
            // A car added while paging can shift onto the next page, so drop repeats.
            let known = Set(cars.map(\.id))
            cars += list.cars.filter { !known.contains($0.id) }
            hasMore = list.cars.count == page
            error = nil
        } catch {
            self.error = error
        }
    }
}

#Preview {
    NavigationStack { ResultsScreen(initial: Filters(body: ["SUV"], maxPrice: 350_000)).weeleeDestinations() }
        .environment(LocalStore.preview())
        .environment(Navigator())
}
