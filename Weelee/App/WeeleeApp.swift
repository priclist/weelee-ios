import SwiftUI

@main
struct WeeleeApp: App {
    @State private var store = LocalStore.shared
    @State private var session = Session.shared
    @State private var navigator = Navigator()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(session)
                .environment(navigator)
        }
    }
}
