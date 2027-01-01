import SwiftUI

/// The tab bar, the sheets any screen can open, and the welcome tour on first launch.
struct RootView: View {
    @Environment(LocalStore.self) private var store
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var navigator = navigator
        TabView(selection: $navigator.tab) {
            Tab("Search", systemImage: "magnifyingglass", value: AppTab.home) {
                stack(.home) { HomeScreen() }
            }
            Tab("Favourites", systemImage: "heart", value: AppTab.favourites) {
                stack(.favourites) { FavouritesScreen() }
            }
            Tab("Sell", systemImage: "tag", value: AppTab.sell) {
                stack(.sell) { SellScreen() }
            }
            Tab("Activity", systemImage: "bell", value: AppTab.activity) {
                stack(.activity) { ActivityScreen() }
            }
            .badge(session.waiting)
            Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) {
                stack(.profile) { MoreScreen() }
            }
        }
        .tint(Color.weeleeLink)
        .sheet(item: regularSheet) { sheet in
            Group {
                switch sheet {
                case .login: LoginFlow()
                case .search: SearchScreen()
                case .enquire(let car, let topic, let message): EnquireScreen(carId: car, topic: topic, message: message)
                case .book(let car): BookScreen(carId: car)
                case .editProfile: NavigationStack { EditProfileScreen() }
                case .sellNew: EmptyView()
                }
            }
            .environment(store)
            .environment(session)
            .environment(navigator)
        }
        .fullScreenCover(isPresented: sellNewShown) {
            SellNewScreen()
                .environment(store)
                .environment(session)
                .environment(navigator)
        }
        .fullScreenCover(isPresented: Binding { !store.onboarded } set: { if !$0 { store.onboarded = true } }) {
            WelcomeScreen()
                .environment(store)
                .environment(navigator)
        }
        .task { await session.refresh() }
        .onChange(of: scenePhase) { _, phase in
            // Coming back to the app refreshes anything stale, like new offers.
            if phase == .active { Task { await session.refresh() } }
        }
    }

    private func stack<Content: View>(_ tab: AppTab, @ViewBuilder root: () -> Content) -> some View {
        NavigationStack(path: navigator.path(tab)) {
            root().weeleeDestinations()
        }
    }

    private var regularSheet: Binding<Sheet?> {
        Binding { navigator.sheet == .sellNew ? nil : navigator.sheet } set: { navigator.sheet = $0 }
    }

    private var sellNewShown: Binding<Bool> {
        Binding { navigator.sheet == .sellNew } set: { if !$0 { navigator.sheet = nil } }
    }
}

#Preview {
    RootView()
        .environment(LocalStore.preview())
        .environment(Session.shared)
        .environment(Navigator())
}
