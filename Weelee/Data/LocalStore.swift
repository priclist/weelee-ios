import Foundation
import Observation

struct Favourite: Codable, Hashable {
    let id: Int
    /// The price when it was saved, so a drop can be shown.
    let price: Int
}

/// `seenId` is the newest car already looked at, so later arrivals count as new.
struct SavedSearch: Codable, Hashable {
    var filters: Filters
    var seenId: Int
}

/// What is kept only on this phone: favourites, searches, what was opened, and the sell draft.
@Observable
final class LocalStore {
    static let shared = LocalStore()

    private let defaults: UserDefaults

    var onboarded: Bool { didSet { save(onboarded, "onboarded") } }
    var favourites: [Favourite] { didSet { save(favourites, "favourites") } }
    var viewedCars: [Int] { didSet { save(viewedCars, "viewed-cars") } }
    var savedSearches: [SavedSearch] { didSet { save(savedSearches, "saved-searches") } }
    var recentSearches: [Filters] { didSet { save(recentSearches, "recent-searches") } }
    var sellDraft: SellDraft { didSet { save(sellDraft, "sell-draft") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func load<T: Decodable>(_ key: String, _ fallback: T) -> T {
            guard let data = defaults.data(forKey: key), let value = try? JSONDecoder().decode(T.self, from: data) else { return fallback }
            return value
        }
        onboarded = load("onboarded", false)
        favourites = load("favourites", [])
        viewedCars = load("viewed-cars", [])
        savedSearches = load("saved-searches", [])
        recentSearches = load("recent-searches", [])
        sellDraft = load("sell-draft", SellDraft())
    }

    private func save(_ value: some Encodable, _ key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    // MARK: Favourites

    func isFavourite(_ id: Int) -> Bool { favourites.contains { $0.id == id } }

    func toggleFavourite(id: Int, price: Int) {
        if isFavourite(id) {
            favourites.removeAll { $0.id == id }
        } else {
            favourites = Array(([Favourite(id: id, price: price)] + favourites).prefix(200))
        }
    }

    // MARK: Recommendations

    /// Cars opened on this phone, newest first. Used for recommendations, and kept only here.
    func rememberView(_ id: Int) {
        guard viewedCars.first != id else { return }
        viewedCars = Array(([id] + viewedCars.filter { $0 != id }).prefix(30))
    }

    var hasTaste: Bool { !viewedCars.isEmpty || !favourites.isEmpty }

    // MARK: Searches

    func rememberSearch(_ filters: Filters) {
        guard !filters.key.isEmpty else { return }
        recentSearches = Array(([filters] + recentSearches.filter { $0.key != filters.key }).prefix(6))
    }

    func isSaved(_ filters: Filters) -> Bool { savedSearches.contains { $0.filters.key == filters.key } }

    func toggleSavedSearch(_ filters: Filters, newestId: Int) {
        if isSaved(filters) {
            savedSearches.removeAll { $0.filters.key == filters.key }
        } else {
            var plain = filters
            plain.sort = nil
            savedSearches = Array(([SavedSearch(filters: plain, seenId: newestId)] + savedSearches).prefix(30))
        }
    }

    func markSeen(_ search: SavedSearch, newestId: Int) {
        savedSearches = savedSearches.map { $0 == search ? SavedSearch(filters: $0.filters, seenId: max($0.seenId, newestId)) : $0 }
    }

    #if DEBUG
    /// A store with sample favourites and searches that never touches the real one.
    static func preview(onboarded: Bool = true) -> LocalStore {
        let store = LocalStore(defaults: UserDefaults(suiteName: "weelee-preview") ?? .standard)
        store.onboarded = onboarded
        store.favourites = CarCard.samples.prefix(3).map { Favourite(id: $0.id, price: $0.price + 5000) }
        store.savedSearches = [SavedSearch(filters: Filters(body: ["SUV"], maxPrice: 350_000), seenId: 0)]
        store.recentSearches = [Filters(q: "Polo"), Filters(make: ["TOYOTA"])]
        return store
    }
    #endif
}
