import Foundation
import Testing
import UIKit
@testable import Weelee

@Suite struct LocalStoreTests {
    /// A store on its own empty defaults, so tests never touch the app's real favourites.
    private func freshStore(_ name: String = UUID().uuidString) -> (LocalStore, UserDefaults) {
        let defaults = UserDefaults(suiteName: "weelee-tests-\(name)")!
        defaults.removePersistentDomain(forName: "weelee-tests-\(name)")
        return (LocalStore(defaults: defaults), defaults)
    }

    @Test func favouritesToggleAndSurviveARestart() {
        let (store, defaults) = freshStore()
        store.toggleFavourite(id: 5, price: 100_000)
        #expect(store.isFavourite(5))
        #expect(LocalStore(defaults: defaults).isFavourite(5))
        store.toggleFavourite(id: 5, price: 100_000)
        #expect(!store.isFavourite(5))
    }

    @Test func viewedCarsAreNewestFirstWithoutRepeats() {
        let (store, _) = freshStore()
        for id in 1...40 { store.rememberView(id) }
        store.rememberView(20)
        #expect(store.viewedCars.count == 30)
        #expect(store.viewedCars.first == 20)
        #expect(store.viewedCars.filter { $0 == 20 }.count == 1)
    }

    @Test func savedSearchesIgnoreTheSortOrder() {
        let (store, _) = freshStore()
        store.toggleSavedSearch(Filters(make: ["AUDI"], sort: .priceLow), newestId: 9)
        #expect(store.isSaved(Filters(make: ["AUDI"], sort: .newest)))
        #expect(store.savedSearches.first?.filters.sort == nil)
        store.rememberSearch(Filters())
        #expect(store.recentSearches.isEmpty) // an empty search isn't worth remembering
    }
}

@Suite struct ThemeTests {
    @Test func coloursFollowDarkMode() {
        let light = UITraitCollection(userInterfaceStyle: .light), dark = UITraitCollection(userInterfaceStyle: .dark)
        let surface = UIColor(light: 0xF4F4F6, dark: 0x1C1C1E)
        #expect(surface.resolvedColor(with: light) == UIColor(hex: 0xF4F4F6))
        #expect(surface.resolvedColor(with: dark) == UIColor(hex: 0x1C1C1E))
    }

    /// UIKit can resolve colours off the main thread. With MainActor as the default isolation, a
    /// main-actor closure there would crash the app, as Pocket's PIN animation did on iOS 27.2.
    @Test func coloursResolveOffTheMainThread() async {
        let resolved = await Task.detached {
            UIColor(light: 0x000000, dark: 0xFFFFFF).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        }.value
        #expect(resolved == UIColor(hex: 0xFFFFFF))
    }
}
