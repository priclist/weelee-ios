import SwiftUI

/// How selling works, and where to start or continue.
struct SellScreen: View {
    @Environment(LocalStore.self) private var store
    @Environment(Navigator.self) private var navigator

    private let steps = [
        ("Upload your car", "Fill in the details and add photos from your phone."),
        ("Get multiple offers", "Thousands of approved dealers and Weelee’s own buyers make offers."),
        ("Choose the best one", "We come to you for a free inspection, at home or work."),
        ("Get paid", "Usually within 24 hours, with no hidden costs."),
    ]

    var body: some View {
        let draft = store.sellDraft
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sell your car").font(.largeTitle.bold())
                    Text("Get the best value and the highest cash price, paid directly into your account.")
                    Art.sell.image.resizable().scaledToFit().frame(maxWidth: 300).frame(maxWidth: .infinity)
                    WeeleeButton(draft.started ? "Continue with your \(draft.make.isEmpty ? (draft.category?.rawValue ?? "car").lowercased() : draft.make)" : "Start now", kind: .dark) {
                        navigator.sheet = .sellNew
                    }
                    if draft.started {
                        WeeleeButton("Start over", kind: .outline, compact: true) {
                            store.sellDraft = SellDraft()
                            SellPhotos.removeAll()
                            navigator.sheet = .sellNew
                        }
                    } else {
                        Text("4 easy steps, under 2 minutes").font(.footnote).frame(maxWidth: .infinity)
                    }
                }
                .foregroundStyle(Color.weeleeInk)
                .padding(16)
                .padding(.bottom, 8)
                .background(Color.weeleeAccent)
                PageSection(title: "How it works") {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                        HStack(alignment: .top, spacing: 14) {
                            Text("\(i + 1)").fontWeight(.semibold).foregroundStyle(Color.weeleeInk).frame(width: 32, height: 32).background(Color.weeleeAccent, in: .circle)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(step.0).fontWeight(.semibold)
                                Text(step.1).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                ThickDivider()
                PageSection {
                    InfoRow(icon: "checkmark.shield", title: "No fees, no obligation", detail: "The service is completely free to you")
                    Button { navigator.push(.branches) } label: {
                        InfoRow(icon: "mappin.and.ellipse", title: "Prefer to come in?", detail: "Visit Weelee Centurion or a Buying Pod near you", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .background(alignment: .top) { Color.weeleeAccent.frame(height: 400).ignoresSafeArea() }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

#Preview {
    NavigationStack { SellScreen() }
        .environment(LocalStore.preview())
        .environment(Navigator())
}
