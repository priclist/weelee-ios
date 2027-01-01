import SwiftUI

/// Browse by section, with a search field and quick shortcuts.
struct HomeScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator

    @State private var sections: [API.HomeSection]?
    @State private var recommended: [CarCard] = []
    @State private var error: Error?

    private let shortcuts: [(label: String, icon: String, filters: Filters)] = [
        ("All", "car", Filters()),
        ("SUVs", "car.side", Filters(body: ["SUV"])),
        ("Bakkies", "truck.pickup.side", Filters(body: ["Double cab", "Single cab", "Club cab"])),
        ("Under R100k", "tag", Filters(maxPrice: 100_000)),
        ("Automatic", "gearshape", Filters(gearbox: "Automatic")),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(shortcuts, id: \.label) { s in
                            Chip(label: s.label, selected: s.label == "All", icon: s.icon) { navigator.openResults(s.filters) }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .scrollIndicators(.hidden)
                Divider()
                if let sections {
                    content(sections)
                } else if let error {
                    FailedView(error: error) { Task { await load() } }.frame(minHeight: 400)
                } else {
                    skeleton
                }
            }
            .padding(.bottom, 24)
        }
        .background {
            VStack(spacing: 0) {
                Color.weeleeAccent.frame(height: 150)
                Color(.systemBackground)
            }
            .ignoresSafeArea()
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .refreshable { await load() }
        .task { if sections == nil { await load() } }
        .task(id: store.viewedCars.count + store.favourites.count) { await loadRecommended() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                WeeleeLogo(tone: .white, width: 155).padding(.leading, 4)
                Spacer()
                Button { navigator.show(.activity) } label: {
                    Image(systemName: "bell").font(.title3).foregroundStyle(.white)
                }
                .accessibilityLabel("Activity")
            }
            .frame(height: 44)
            Button { navigator.sheet = .search } label: {
                HStack(spacing: 10) {
                    Text("Search make, model or stock number").foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color.weeleeInk, in: .rect(cornerRadius: 10))
                }
                .padding(.leading, 16)
                .padding(.trailing, 7)
                .padding(.vertical, 7)
                .frame(minHeight: 54)
                .background(Color(.systemBackground), in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search make, model or stock number")
            .accessibilityAddTraits(.isSearchField)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 18)
        .background(Color.weeleeAccent)
    }

    @ViewBuilder
    private func content(_ sections: [API.HomeSection]) -> some View {
        // The first row becomes personal once there is something to go on.
        let rows: [(title: String, filters: Filters?, cars: [CarCard])] =
            (recommended.isEmpty ? [] : [("Recommended for you", nil, recommended)])
            + sections.dropFirst(recommended.isEmpty ? 0 : 1).map { ($0.title, Filters(api: $0.filters), $0.cars) }
        ForEach(Array(rows.enumerated()), id: \.element.title) { index, row in
            if index == 1 { SellBanner().padding(.top, 26) }
            if !row.cars.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(row.title).font(.headline)
                            if row.filters == nil {
                                Text("Based on the cars you open and save").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button("See all") {
                            if let filters = row.filters { navigator.openResults(filters) } else { navigator.push(.recommended) }
                        }
                        .font(.subheadline.weight(.semibold))
                        .tint(Color.weeleeLink)
                    }
                    .padding(.horizontal, 16)
                    CarRow(cars: row.cars)
                }
                .padding(.top, index == 0 ? 20 : 26)
            }
        }
    }

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: 28) {
            ForEach(0..<3, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 6).fill(Color.weeleeSurface).frame(width: 140, height: 20)
                    HStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 10).fill(Color.weeleeSurface).frame(width: 168, height: 112)
                        }
                    }
                }
            }
        }
        .padding(16)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
        .accessibilityLabel("Loading cars")
    }

    private func load() async {
        do {
            sections = try await API.shared.home()
            error = nil
        } catch is CancellationError {
        } catch {
            if sections == nil { self.error = error }
        }
    }

    private func loadRecommended() async {
        guard store.hasTaste else { recommended = []; return }
        let saved = store.favourites.prefix(30).map(\.id)
        if let cars = try? await API.shared.recommended(viewed: store.viewedCars, saved: Array(saved)) { recommended = cars }
    }
}

/// The whole banner is the button, so the green label is only drawn.
struct SellBanner: View {
    @Environment(Navigator.self) private var navigator
    var title = "Sell your car"

    var body: some View {
        Button { navigator.show(.sell) } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text("Get multiple offers, for free").font(.footnote)
                    Text("Sell my car")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.weeleeInk)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Color.weeleeAccent, in: .rect(cornerRadius: 8))
                        .padding(.top, 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Art.sell.image.resizable().scaledToFit().frame(width: 126)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .background(Color.weeleePanel, in: .rect(cornerRadius: 16))
            .padding(.horizontal, 16)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sell my car. Get multiple offers, for free")
    }
}

#Preview {
    NavigationStack { HomeScreen().weeleeDestinations() }
        .environment(LocalStore.preview())
        .environment(Session.shared)
        .environment(Navigator())
}
