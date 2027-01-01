import SwiftUI

/// Every filter on one page. Nothing changes until "Show cars" is tapped.
struct FiltersScreen: View {
    let apply: (Filters) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Filters
    @State private var options: FilterOptions?
    @State private var optionsError: Error?
    @State private var total: Int?
    @State private var counting = false

    private let monthlyRange = 1000...15_000

    init(filters: Filters, apply: @escaping (Filters) -> Void) {
        _draft = State(initialValue: filters)
        self.apply = apply
    }

    var body: some View {
        NavigationStack {
            Group {
                if let options {
                    form(options)
                } else if let optionsError {
                    FailedView(error: optionsError) { Task { await loadOptions() } }
                } else {
                    LoadingView()
                }
            }
            .navigationTitle(draft.count > 0 ? "Filters · \(draft.count)" : "Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { Button("Reset") { draft = draft.cleared } }
            }
            .task { await loadOptions() }
            .task(id: draft.query) {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                counting = true
                total = try? await API.shared.count(draft)
                counting = false
            }
        }
    }

    private func form(_ o: FilterOptions) -> some View {
        let monthly = draft.minMonthly != nil || draft.maxMonthly != nil
        let years = (0..<6).map { o.maxYear - 1 - $0 * 2 }
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Price range").font(.headline)
                    Picker("Price", selection: Binding { monthly } set: { useMonthly in
                        if useMonthly { draft.minPrice = nil; draft.maxPrice = nil; draft.maxMonthly = 5000 }
                        else { draft.minMonthly = nil; draft.maxMonthly = nil }
                    }) {
                        Text("Cash price").tag(false)
                        Text("Monthly repayment").tag(true)
                    }
                    .pickerStyle(.segmented)
                    if monthly {
                        RangeSlider(bounds: monthlyRange, step: 500, low: draft.minMonthly ?? monthlyRange.lowerBound, high: draft.maxMonthly ?? monthlyRange.upperBound) { low, high in
                            // Keep one end set so the screen stays on monthly.
                            draft.minMonthly = low > monthlyRange.lowerBound ? low : (high < monthlyRange.upperBound ? nil : 0)
                            draft.maxMonthly = high < monthlyRange.upperBound ? high : nil
                        }
                        ends(low: Format.rand(draft.minMonthly.flatMap { $0 > 0 ? $0 : nil } ?? monthlyRange.lowerBound),
                             high: draft.maxMonthly.map { Format.rand($0) } ?? "\(Format.rand(monthlyRange.upperBound))+")
                    } else {
                        RangeSlider(bounds: o.price.min...max(o.price.min + 10_000, o.price.max), step: 10_000,
                                    low: draft.minPrice ?? o.price.min, high: draft.maxPrice ?? o.price.max, histogram: o.price.histogram) { low, high in
                            draft.minPrice = low > o.price.min ? low : nil
                            draft.maxPrice = high < o.price.max ? high : nil
                        }
                        ends(low: draft.minPrice.map { Format.rand($0) } ?? "Any",
                             high: draft.maxPrice.map { Format.rand($0) } ?? "\(Format.rand(o.price.max))+")
                    }
                }
                Divider()
                NavigationLink {
                    MakesScreen(makes: o.makes, selected: Binding { draft.make ?? [] } set: { draft.make = $0.isEmpty ? nil : $0 })
                } label: {
                    HStack {
                        Text("Make").foregroundStyle(.primary)
                        Spacer()
                        Text(draft.make.flatMap { $0.isEmpty ? nil : Filters(make: $0).title } ?? "Any").foregroundStyle(.secondary).lineLimit(1)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .frame(minHeight: 44)
                }
                many("Body type", o.bodies.map { ($0.name, $0.count) }, \.body)
                Divider()
                ChoiceChips("Gearbox", options: ["Any", "Automatic", "Manual"], selection: draft.gearbox ?? "Any") { draft.gearbox = $0 == "Any" ? nil : $0 }
                many("Fuel", [("Petrol", nil), ("Diesel", nil), ("Hybrid", nil)], \.fuel)
                Divider()
                pick("Year", years, \.minYear) { "\($0) or newer" }
                pick("Mileage", [30_000, 50_000, 100_000, 150_000], \.maxKm) { "Under \(Format.km($0))" }
                pick("Seats", [4, 5, 7], \.minSeats) { "\($0) or more" }
                many("Colour", o.colours.map { ($0.name, $0.count) }, \.colour)
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            WeeleeButton(draft.count > 0 || !(draft.q ?? "").isEmpty ? Filters.showCars(total) : Filters.showCars(o.total), busy: counting && total == nil) {
                apply(draft)
                dismiss()
            }
            .disabled(total == 0)
            .padding(16)
            .background(.bar)
        }
    }

    private func ends(low: String, high: String) -> some View {
        HStack {
            VStack(alignment: .leading) { Text("Minimum").font(.footnote).foregroundStyle(.secondary); Text(low).fontWeight(.semibold) }
            Spacer()
            VStack(alignment: .trailing) { Text("Maximum").font(.footnote).foregroundStyle(.secondary); Text(high).fontWeight(.semibold) }
        }
    }

    private func many(_ label: String, _ values: [(name: String, count: Int?)], _ key: WritableKeyPath<Filters, [String]?>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(label).font(.headline)
            FlowLayout(spacing: 8) {
                ForEach(values, id: \.name) { v in
                    let on = draft[keyPath: key]?.contains(v.name) ?? false
                    Chip(label: v.count.map { "\(v.name) · \($0)" } ?? v.name, selected: on) {
                        var list = draft[keyPath: key] ?? []
                        if on { list.removeAll { $0 == v.name } } else { list.append(v.name) }
                        draft[keyPath: key] = list.isEmpty ? nil : list
                    }
                }
            }
        }
    }

    private func pick(_ label: String, _ values: [Int], _ key: WritableKeyPath<Filters, Int?>, name: @escaping (Int) -> String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(label).font(.headline)
            FlowLayout(spacing: 8) {
                ForEach(values, id: \.self) { v in
                    Chip(label: name(v), selected: draft[keyPath: key] == v) {
                        draft[keyPath: key] = draft[keyPath: key] == v ? nil : v
                    }
                }
            }
        }
    }

    private func loadOptions() async {
        do {
            options = try await API.shared.filterOptions()
            optionsError = nil
        } catch is CancellationError {
        } catch {
            optionsError = error
        }
    }
}

/// Choose one or more makes, with a search field.
struct MakesScreen: View {
    let makes: [FilterOptions.Make]
    @Binding var selected: [String]
    @State private var text = ""

    private var shown: [FilterOptions.Make] {
        let q = text.trimmed.lowercased()
        return q.isEmpty ? makes : makes.filter { $0.name.lowercased().contains(q) }
    }

    var body: some View {
        List {
            ForEach(shown, id: \.value) { make in
                CheckRow(label: make.name, detail: String(make.count), checked: selected.contains(make.value)) {
                    if selected.contains(make.value) { selected.removeAll { $0 == make.value } } else { selected.append(make.value) }
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if shown.isEmpty { ContentUnavailableView.search(text: text) }
        }
        .searchable(text: $text, prompt: "Find a make")
        .navigationTitle(selected.isEmpty ? "Make" : "Make · \(selected.count)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    FiltersScreen(filters: Filters(body: ["SUV"])) { _ in }
}
