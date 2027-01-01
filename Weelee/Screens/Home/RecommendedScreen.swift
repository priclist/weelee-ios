import SwiftUI

/// More cars like the ones this person opens and saves.
struct RecommendedScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator

    @State private var cars: [CarCard]?
    @State private var error: Error?
    @State private var confirmForget = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if let cars, !cars.isEmpty {
                    Text("Similar to the cars you open and save. What you’ve opened is remembered only on this phone.")
                        .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(cars) { CarLargeCard(car: $0) }
                } else if let error, store.hasTaste {
                    FailedView(error: error) { Task { await load() } }
                } else if store.hasTaste && cars == nil {
                    CarListSkeleton()
                } else {
                    MessageView(art: .heart, title: "Nothing to go on yet", detail: "Open or save a few cars you like, and we’ll find more like them.") {
                        WeeleeButton("Find a car") { navigator.show(.home) }
                    }
                }
            }
            .padding(16)
        }
        .navigationTitle("Recommended for you")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !store.viewedCars.isEmpty {
                Button("Reset") { confirmForget = true }
            }
        }
        .confirmationDialog("Forget the cars you’ve opened?", isPresented: $confirmForget, titleVisibility: .visible) {
            Button("Forget them", role: .destructive) { store.viewedCars = [] }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("Recommendations start again from your saved cars and what you open next.")
        }
        .task(id: store.viewedCars.count + store.favourites.count) { await load() }
    }

    private func load() async {
        guard store.hasTaste else { cars = []; return }
        do {
            cars = try await API.shared.recommended(viewed: store.viewedCars, saved: Array(store.favourites.prefix(30).map(\.id)), limit: 40)
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error
        }
    }
}
