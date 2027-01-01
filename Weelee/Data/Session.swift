import Foundation
import Observation
import Security

/// The login token lives in the Keychain; the profile is only a cached copy.
@Observable
final class Session {
    static let shared = Session()

    private(set) var token: String?
    var user: User?
    /// Bumped when something private changes, so screens showing activity reload.
    private(set) var activityVersion = 0
    /// Replies and offers waiting for an answer, for the Activity tab's badge.
    var waiting = 0

    var isLoggedIn: Bool { token != nil }

    private init() {
        token = Keychain.read()
    }

    func signIn(token: String, user: User) {
        Keychain.save(token)
        self.token = token
        self.user = user
        activityChanged()
    }

    /// Forgets the account on this phone, including anything private already loaded.
    func signOutLocally() {
        Keychain.delete()
        token = nil
        user = nil
        waiting = 0
        activityChanged()
    }

    /// Ends the login on the server too. Being offline must not stop someone logging out here.
    func logOut() async {
        await API.shared.logout()
        signOutLocally()
    }

    func activityChanged() { activityVersion += 1 }

    /// Refreshes the profile and the waiting count after launch or a return to the app.
    func refresh() async {
        guard isLoggedIn else { return }
        if let me = try? await API.shared.me() { user = me }
        if let activity = try? await API.shared.activity() { waiting = activity.waiting }
    }

    #if DEBUG
    /// A logged-in session with sample data, for previews.
    static func preview(user: User = .sample) -> Session {
        let session = Session.shared
        session.token = session.token ?? "preview"
        session.user = user
        return session
    }
    #endif
}

private enum Keychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "co.za.weelee",
        kSecAttrAccount as String: "weelee-token",
    ]

    static func read() -> String? {
        var search = query
        search[kSecReturnData as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ token: String) {
        delete()
        var item = query
        item[kSecValueData as String] = Data(token.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    static func delete() { SecItemDelete(query as CFDictionary) }
}
