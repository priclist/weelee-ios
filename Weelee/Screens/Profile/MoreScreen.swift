import SwiftUI

/// The Profile tab: the account, selling, and everything about Weelee.
struct MoreScreen: View {
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator
    @State private var confirmLogOut = false

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    var body: some View {
        List {
            Section {
                Button {
                    if session.isLoggedIn { navigator.push(.profile) } else { navigator.sheet = .login }
                } label: {
                    HStack(spacing: 14) {
                        Avatar(user: session.isLoggedIn ? session.user : nil, size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(session.isLoggedIn ? (session.user?.fullName.isEmpty == false ? session.user!.fullName : "Your profile") : "Welcome")
                                .font(.headline).foregroundStyle(.primary)
                            Text(session.isLoggedIn ? "View and edit profile" : "Log in or sign up").fontWeight(.semibold).foregroundStyle(Color.weeleeLink)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            Section {
                SellBanner(title: "Sell or trade in").padding(.horizontal, -16)
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            Section {
                if session.isLoggedIn {
                    NavigationLink(value: Route.account) { Label("Account settings", systemImage: "person") }
                }
                NavigationLink(value: Route.services) { Label("Finance and insurance", systemImage: "creditcard") }
                NavigationLink(value: Route.branches) { Label("Branches and hours", systemImage: "mappin.and.ellipse") }
                NavigationLink(value: Route.help) { Label("Help and contact", systemImage: "questionmark.circle") }
                NavigationLink(value: Route.legal) { Label("Legal", systemImage: "doc.text") }
            }
            if session.isLoggedIn {
                Section {
                    Button("Log out", role: .destructive) { confirmLogOut = true }
                }
            }
            Section {
                FollowUs()
            } footer: {
                Text("Version \(version)")
            }
        }
        .navigationTitle("Profile")
        .logOutDialog(isPresented: $confirmLogOut)
    }
}

extension View {
    /// Asks before logging out.
    func logOutDialog(isPresented: Binding<Bool>, after: @escaping () -> Void = {}) -> some View {
        modifier(LogOutDialog(isPresented: isPresented, after: after))
    }
}

private struct LogOutDialog: ViewModifier {
    @Binding var isPresented: Bool
    let after: () -> Void
    @Environment(Session.self) private var session

    func body(content: Content) -> some View {
        content.confirmationDialog("Log out?", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Log out", role: .destructive) { Task { await session.logOut(); after() } }
            Button("Stay logged in", role: .cancel) {}
        } message: {
            Text("You can still browse cars. Log in again to see your enquiries and offers.")
        }
    }
}

/// The account's details at a glance.
struct ProfileScreen: View {
    @Environment(Session.self) private var session
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @State private var activity: Activity?

    var body: some View {
        Group {
            if let user = session.user {
                List {
                    Section {
                        VStack(spacing: 6) {
                            Avatar(user: user, size: 92)
                            Text(user.fullName.isEmpty ? "Add your name" : user.fullName).font(.title2.bold()).padding(.top, 6)
                            Text("Member since \(Format.monthYear(user.createdAt.apiDate))").font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                    }
                    Section {
                        HStack {
                            stat(store.favourites.count, "Saved cars")
                            stat(activity?.enquiries.count ?? 0, "Enquiries")
                            stat(activity?.sells.count ?? 0, "For sale")
                        }
                    }
                    Section("Your details") {
                        LabeledContent("Cellphone", value: user.phone.isEmpty ? "Not added" : user.phone)
                        LabeledContent("Email", value: user.email)
                        LabeledContent("Area", value: user.area.isEmpty ? "Not added" : user.area)
                        LabeledContent("Contact me by", value: user.contactBy.rawValue)
                        LabeledContent("Arrivals and specials", value: user.marketing ? "Yes, send me" : "No")
                    }
                }
            } else {
                LoadingView()
            }
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Edit") { navigator.sheet = .editProfile } }
        .task { activity = try? await API.shared.activity() }
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack {
            Text("\(value)").font(.title2.bold())
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct EditProfileScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session

    var body: some View {
        Group {
            // Wait for the saved details, so an empty form can never overwrite them.
            if session.user != nil { ProfileForm { dismiss() } } else { LoadingView() }
        }
        .navigationTitle("Edit profile")
        .navigationBarTitleDisplayMode(.inline)
        .closeButton()
    }
}

struct AccountScreen: View {
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var confirmLogOut = false

    var body: some View {
        List {
            Section {
                LabeledContent("Logged in as", value: session.user?.email ?? "")
                Button { navigator.sheet = .editProfile } label: {
                    LabeledContent { Text(session.user?.contactBy.rawValue ?? "") } label: { Label("Contact preferences", systemImage: "message") }
                }
                .foregroundStyle(.primary)
                Button { openURL(Links.dataRequest) } label: { Label("Request my data", systemImage: "lock") }
                    .foregroundStyle(.primary)
            }
            Section {
                Button("Log out") { confirmLogOut = true }
                NavigationLink(value: Route.deleteAccount) { Text("Delete my account").foregroundStyle(Color.weeleeDanger) }
            }
        }
        .navigationTitle("Account settings")
        .navigationBarTitleDisplayMode(.inline)
        .logOutDialog(isPresented: $confirmLogOut) { dismiss() }
    }
}

struct DeleteAccountScreen: View {
    @Environment(Session.self) private var session
    @Environment(Navigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss
    @State private var deleting = false
    @State private var error: Error?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Delete your account?").font(.largeTitle.bold())
                Text("This can’t be undone. If you go ahead:").foregroundStyle(.secondary)
                InfoRow(icon: "person", title: "Your profile is deleted", detail: "Your name, number and email are removed")
                InfoRow(icon: "message", title: "Your enquiries are deleted", detail: "Including messages and viewing requests")
                InfoRow(icon: "tag", title: "Cars you’re selling are taken off", detail: "Their photos and any open offers are deleted")
                InlineError(error)
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                WeeleeButton("Delete my account", kind: .danger, busy: deleting) { Task { await delete() } }
                WeeleeButton("Keep my account", kind: .text) { dismiss() }.disabled(deleting)
            }
            .padding(16)
            .background(.bar)
        }
        .navigationTitle("Delete account")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func delete() async {
        deleting = true
        defer { deleting = false }
        do {
            try await API.shared.deleteAccount()
            session.signOutLocally()
            navigator.paths[.profile] = NavigationPath()
        } catch {
            self.error = error
        }
    }
}

#Preview("Profile tab") {
    NavigationStack { MoreScreen().weeleeDestinations() }
        .environment(Session.shared)
        .environment(Navigator())
        .environment(LocalStore.preview())
}
