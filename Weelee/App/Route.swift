import SwiftUI

/// Every screen that can be pushed onto a tab's navigation stack.
enum Route: Hashable {
    case car(Int)
    case carPhotos(Int)
    case carSpecs(Int)
    case carFinance(Int)
    case results(Filters)
    case recommended
    case compare
    case sell(Int)
    case offers(Int)
    case enquiry(Int)
    case profile
    case account
    case deleteAccount
    case services
    case branches
    case help
    case legal
}

/// The sheets any screen can open.
enum Sheet: Identifiable, Hashable {
    case login
    case search
    case sellNew
    case enquire(car: Int, topic: String? = nil, message: String? = nil)
    case book(car: Int)
    case editProfile

    var id: Self { self }
}

/// The five tabs along the bottom.
enum AppTab: Hashable { case home, favourites, sell, activity, profile }

/// Shared navigation state: the selected tab, each tab's stack, and the sheet on top.
@Observable
final class Navigator {
    var tab: AppTab = .home
    var paths: [AppTab: NavigationPath] = [:]
    var sheet: Sheet?

    func path(_ tab: AppTab) -> Binding<NavigationPath> {
        Binding { self.paths[tab] ?? NavigationPath() } set: { self.paths[tab] = $0 }
    }

    /// Pushes a screen onto the current tab.
    func push(_ route: Route) { paths[tab, default: NavigationPath()].append(route) }

    /// Shows a search's results on the home tab.
    func openResults(_ filters: Filters) {
        tab = .home
        paths[.home, default: NavigationPath()].append(Route.results(filters))
    }

    func show(_ tab: AppTab) { self.tab = tab }
}

extension View {
    /// Registers every pushed screen, once per navigation stack.
    func weeleeDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .car(let id): CarScreen(id: id)
            case .carPhotos(let id): CarPhotosScreen(id: id)
            case .carSpecs(let id): CarSpecsScreen(id: id)
            case .carFinance(let id): FinanceScreen(id: id)
            case .results(let filters): ResultsScreen(initial: filters)
            case .recommended: RecommendedScreen()
            case .compare: CompareScreen()
            case .sell(let id): SellDetailScreen(id: id)
            case .offers(let id): OffersScreen(id: id)
            case .enquiry(let id): EnquiryScreen(id: id)
            case .profile: ProfileScreen()
            case .account: AccountScreen()
            case .deleteAccount: DeleteAccountScreen()
            case .services: ServicesScreen()
            case .branches: BranchesScreen()
            case .help: HelpScreen()
            case .legal: LegalScreen()
            }
        }
    }
}
