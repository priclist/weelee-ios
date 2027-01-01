import SwiftUI

/// Finance, insurance and warranties, with a call-back request.
struct ServicesScreen: View {
    @Environment(Session.self) private var session
    @State private var topic = topics[0]
    @State private var sending = false
    @State private var error: Error?
    @State private var sent: Enquiry?
    @State private var showLogin = false

    private static let topics = ["Vehicle finance", "Car insurance", "Warranty or service plan", "Auto top-up"]

    var body: some View {
        Group {
            if let sent {
                SentView(title: "We’ll call you back", detail: "A consultant will call \(session.user?.phone.isEmpty == false ? session.user!.phone : "you") about \(topic.lowercased()) during business hours.", enquiry: sent)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Art.finance.image.resizable().scaledToFit().frame(maxWidth: 240).frame(maxWidth: .infinity)
                        Text("Sort out the money side").font(.title2.bold())
                        InfoRow(icon: "creditcard", title: "Vehicle finance", detail: "ABSA, WesBank, MFC, Investec and more")
                        InfoRow(icon: "checkmark.shield", title: "Car insurance", detail: "Quotes from trusted partners")
                        InfoRow(icon: "wrench.and.screwdriver", title: "Motor warranty and service plan", detail: "Cover for breakdowns and services")
                        InfoRow(icon: "scalemass", title: "Auto top-up", detail: "Covers the shortfall if your car is written off")
                        ChoiceChips("What should we call you about?", options: Self.topics, selection: topic) { topic = $0 }
                        InlineError(error)
                    }
                    .padding(16)
                }
                .safeAreaInset(edge: .bottom) {
                    WeeleeButton(session.isLoggedIn ? "Call me back" : "Log in to get a call", busy: sending) { Task { await send() } }
                        .padding(16)
                        .background(.bar)
                }
            }
        }
        .navigationTitle("Finance and insurance")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showLogin) { LoginFlow() }
    }

    private func send() async {
        guard session.isLoggedIn else { showLogin = true; return }
        sending = true
        defer { sending = false }
        do {
            sent = try await API.shared.sendEnquiry(.init(kind: .callback, topic: topic, message: "Please call me about \(topic.lowercased()).", contactBy: .call))
            session.activityChanged()
        } catch {
            self.error = error
        }
    }
}

/// Every branch, with today's hours and directions.
struct BranchesScreen: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Branch.all) { branch in
                    let status = branch.openStatus()
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(branch.name).font(.headline)
                            Spacer()
                            Badge(label: branch.buys ? "Buy and sell" : "Sell")
                        }
                        Text(branch.address).font(.footnote).foregroundStyle(.secondary).textSelection(.enabled)
                        Text(status.label).font(.footnote.weight(.semibold)).foregroundStyle(status.open ? Color.weeleeSuccess : .secondary)
                        Text(branch.hoursLines.joined(separator: " · ")).font(.footnote)
                        HStack(spacing: 16) {
                            Link(Links.phone, destination: Links.tel)
                            Link(Links.email, destination: Links.mail(subject: branch.name))
                        }
                        .font(.footnote.weight(.semibold))
                        .tint(Color.weeleeLink)
                        WeeleeButton("Get directions", kind: .outline, icon: "location", compact: true) {
                            openURL(Links.directions("\(branch.name), \(branch.address)"))
                        }
                        .padding(.top, 6)
                    }
                    .padding(16)
                    .overlay { RoundedRectangle(cornerRadius: 14).stroke(Color.weeleeLine) }
                }
                Text("Hours can differ on public holidays. Call before you travel.").font(.footnote).foregroundStyle(.secondary)
                FollowUs()
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            WeeleeButton("Call \(Links.phone)", kind: .dark, icon: "phone") { openURL(Links.tel) }
                .padding(16)
                .background(.bar)
        }
        .navigationTitle("Branches and hours")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Common questions, and ways to get in touch.
struct HelpScreen: View {
    @Environment(\.openURL) private var openURL

    private let questions = [
        ("Do I pay a fee to use Weelee?", "No, the service is completely free to you. No fee is payable by you to Weelee."),
        ("How do I sell my car through Weelee?", "Tap Sell, choose what you’re selling, add its details and photos, and tell us how to reach you. It takes under 2 minutes."),
        ("What happens after I send my car?", "A sales consultant contacts you during business hours. Offers from approved dealers and Weelee’s own buyers then show up under Activity."),
        ("What happens after I accept an offer?", "We arrange an inspection where it suits you. Once the car is inspected and the paperwork is done, you’re paid, usually within 24 hours."),
        ("Can the offer change?", "All offers are subject to an inspection, so accurate details and photos help you get a price that holds."),
        ("Can I sell a car that’s still financed?", "Tell us it’s financed and add the settlement amount if you know it. A consultant will take you through the settlement."),
        ("Is the monthly repayment a quote?", "No, it’s an estimate. Your rate depends on your credit profile and the bank’s approval."),
    ]

    var body: some View {
        List {
            Section {
                ForEach(questions, id: \.0) { question, answer in
                    DisclosureGroup {
                        Text(answer).foregroundStyle(.secondary).textSelection(.enabled)
                    } label: {
                        Text(question).fontWeight(.semibold)
                    }
                }
            } header: {
                Text("How can we help?").font(.title2.bold()).foregroundStyle(.primary).textCase(nil)
            }
            Section("Talk to us") {
                Button { openURL(Links.tel) } label: {
                    InfoRow(icon: "phone", title: Links.phone, detail: Branch.showroom.openStatus().label, showsChevron: true)
                }
                Button { openURL(Links.mail()) } label: {
                    InfoRow(icon: "envelope", title: Links.email, detail: "Send us an email", showsChevron: true)
                }
                NavigationLink(value: Route.branches) {
                    InfoRow(icon: "mappin.and.ellipse", title: Branch.showroom.name, detail: "All branches, hours and directions")
                }
            }
            .buttonStyle(.plain)
            Section { FollowUs() }
        }
        .tint(Color.weeleeLink)
        .navigationTitle("Help")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LegalScreen: View {
    var body: some View {
        List(Links.legalPages, id: \.1) { label, url in
            Link(destination: url) {
                HStack {
                    Label(label, systemImage: "doc.text").foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.footnote).foregroundStyle(.tertiary)
                }
            }
        }
        .navigationTitle("Legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Branches") {
    NavigationStack { BranchesScreen() }
}

#Preview("Help") {
    NavigationStack { HelpScreen().weeleeDestinations() }
        .environment(LocalStore.preview())
        .environment(Navigator())
        .environment(Session.shared)
}
