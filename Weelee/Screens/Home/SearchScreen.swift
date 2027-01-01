import SwiftUI

/// Search by make, model or stock number, with suggestions as you type.
struct SearchScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var searching = true
    @State private var suggestions: [Suggestion] = []
    @State private var error: Error?

    private let popular: [(label: String, filters: Filters)] = [
        ("Double cabs", Filters(body: ["Double cab"])),
        ("Hatchbacks", Filters(body: ["Hatchback"])),
        ("Hybrids", Filters(fuel: ["Hybrid"])),
        ("7 seaters", Filters(minSeats: 7)),
        ("Under 50 000 km", Filters(maxKm: 50_000)),
        ("Under R3 000 pm", Filters(maxMonthly: 3_000)),
    ]

    private var query: String { text.trimmed }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    if !store.recentSearches.isEmpty {
                        Section {
                            ForEach(store.recentSearches, id: \.query) { filters in
                                Button { go(filters) } label: {
                                    Label(filters.title, systemImage: "clock.arrow.circlepath").foregroundStyle(.primary)
                                }
                            }
                        } header: {
                            HStack {
                                Text("Recent searches")
                                Spacer()
                                Button("Clear") { store.recentSearches = [] }.font(.footnote.weight(.semibold)).tint(Color.weeleeLink)
                            }
                        }
                    }
                    Section("Popular") {
                        FlowLayout(spacing: 8) {
                            ForEach(popular, id: \.label) { p in Chip(label: p.label) { go(p.filters) } }
                        }
                        .padding(.vertical, 6)
                    }
                } else {
                    Section {
                        Button { go(Filters(q: query)) } label: {
                            Label("Search for “\(query)”", systemImage: "magnifyingglass").foregroundStyle(.primary)
                        }
                        ForEach(suggestions, id: \.label) { s in
                            Button { go(Filters(q: s.query.q, make: [s.query.make])) } label: {
                                HStack {
                                    Label(s.label, systemImage: "car").foregroundStyle(.primary)
                                    Spacer()
                                    Text(Format.plural(s.count, "car")).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    if let error { Section { InlineError(error) } }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $text, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always), prompt: "Make, model or stock number")
            .autocorrectionDisabled()
            .onSubmit(of: .search) { go(query.isEmpty ? Filters() : Filters(q: query)) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .task(id: query) {
                guard !query.isEmpty else { suggestions = []; return }
                // Wait for a pause in typing before asking.
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                do {
                    suggestions = try await API.shared.suggest(query)
                    error = nil
                } catch is CancellationError {
                } catch {
                    self.error = error
                }
            }
        }
    }

    private func go(_ filters: Filters) {
        store.rememberSearch(filters)
        dismiss()
        navigator.openResults(filters)
    }
}

#Preview {
    SearchScreen()
        .environment(LocalStore.preview())
        .environment(Navigator())
}
