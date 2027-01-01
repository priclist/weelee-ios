import SwiftUI

/// The cover photo on first launch, then a three-page tour.
struct WelcomeScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator
    @State private var touring = false

    var body: some View {
        if touring {
            Tour(finish: finish)
        } else {
            cover
        }
    }

    private func finish(login: Bool) {
        store.onboarded = true
        if login {
            // Wait for the cover to close before showing the login sheet.
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                navigator.sheet = .login
            }
        }
    }

    /// One full-screen picture. It is plain ink at the top and bottom, so the logo and buttons stay readable.
    private var cover: some View {
        VStack(spacing: 12) {
            HStack {
                Button { finish(login: false) } label: {
                    Image(systemName: "xmark").font(.headline)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .accessibilityLabel("Close and browse cars")
                Spacer()
            }
            WeeleeLogo(tone: .white, width: 230).padding(.top, 40)
            Spacer()
            Text("Buy and sell cars the easy way")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.bottom, 8)
            WeeleeButton("Get started") { withAnimation { touring = true } }
            WeeleeButton("Log in", kind: .outline) { finish(login: true) }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .background {
            // In the background, so the wide photo never changes the layout.
            Image("welcome-car")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
                .accessibilityLabel("A white car with Weelee number plates")
        }
        .background(Color.weeleeInk.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

private struct Tour: View {
    let finish: (_ login: Bool) -> Void
    @State private var page = 0

    private let pages: [(art: Art, title: String, detail: String)] = [
        (.find, "Find the car that fits your life", "Search every car on our Centurion floor by price, make, body type or monthly repayment. Real photos of every angle."),
        (.sell, "Sell your car in 4 easy steps", "Upload your car in under 2 minutes. Get multiple offers, choose the best one and get paid. No fees."),
        (.finance, "Know what you’ll pay each month", "See an estimated repayment on every car, change the deposit and term, then ask us to arrange finance."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { finish(false) }.fontWeight(.semibold).tint(Color.weeleeLink)
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 48)
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 14) {
                        pages[i].art.image.resizable().scaledToFit().frame(maxWidth: 330).frame(maxWidth: .infinity).padding(.bottom, 24)
                        Text(pages[i].title).font(.largeTitle.bold())
                        Text(pages[i].detail).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 20)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            VStack(spacing: 14) {
                HStack(spacing: 6) {
                    ForEach(pages.indices, id: \.self) { i in
                        Capsule().fill(i == page ? Color.weeleeAccent : Color.weeleeLine).frame(width: i == page ? 22 : 7, height: 7)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Page \(page + 1) of \(pages.count)")
                WeeleeButton(page == pages.count - 1 ? "Let’s go" : "Next") {
                    if page == pages.count - 1 { finish(false) } else { withAnimation { page += 1 } }
                }
            }
            .padding(16)
            .animation(.snappy, value: page)
        }
    }
}

#Preview {
    WelcomeScreen()
        .environment(LocalStore.preview(onboarded: false))
        .environment(Navigator())
}
