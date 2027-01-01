import SwiftUI

/// Work out a monthly repayment by changing the deposit, term and rate.
struct FinanceScreen: View {
    let id: Int

    var body: some View {
        Loaded(id: id, load: { try await API.shared.car(id) }) { page, _ in
            FinanceCalculator(car: page.car.card)
        }
        .navigationTitle("Repayment calculator")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FinanceCalculator: View {
    let car: CarCard
    @Environment(Navigator.self) private var navigator
    @State private var percent = 10.0
    @State private var months = 72.0
    @State private var rate = 11.75

    var body: some View {
        let deposit = (Double(car.price) * percent / 100).rounded()
        let principal = Double(car.price) - deposit
        let monthly = Format.instalment(principal: principal, yearlyRate: rate, months: Int(months))
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Estimated repayment").font(.footnote)
                    Text("\(Format.rand(monthly)) per month").font(.largeTitle.bold()).contentTransition(.numericText())
                    Text("\(car.name) · \(Format.rand(car.price))").font(.footnote)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color.weeleePanel, in: .rect(cornerRadius: 16))
                control("Deposit", "\(Format.rand(deposit)) (\(Int(percent))%)", $percent, 0...50, 1)
                control("Term", "\(Int(months)) months", $months, 12...72, 12)
                control("Interest rate", String(format: "%.2f%%", rate), $rate, 7...22, 0.25)
                VStack(spacing: 0) {
                    KeyValueRow(label: "Amount financed", value: Format.rand(principal))
                    KeyValueRow(label: "Total interest", value: Format.rand(monthly * months - principal))
                    KeyValueRow(label: "Total repaid", value: Format.rand(monthly * months))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .background(Color.weeleeSurface, in: .rect(cornerRadius: 12))
                Text("An example, not an offer. Your rate depends on your credit profile, and bank fees and a balloon payment are not included.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(16)
            .animation(.snappy, value: monthly)
        }
        .safeAreaInset(edge: .bottom) {
            WeeleeButton("Ask us to arrange finance") {
                let message = "Hi, I’d like finance on the \(car.name) (\(car.stockNumber)). Deposit \(Format.rand(deposit)), over \(Int(months)) months."
                navigator.sheet = .enquire(car: car.id, topic: "Finance", message: message)
            }
            .padding(16)
            .background(.bar)
        }
    }

    private func control(_ label: String, _ value: String, _ binding: Binding<Double>, _ range: ClosedRange<Double>, _ step: Double) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(label).fontWeight(.semibold)
                Spacer()
                Text(value).fontWeight(.semibold).foregroundStyle(Color.weeleeLink)
            }
            Slider(value: binding, in: range, step: step).tint(Color.weeleeAccent).accessibilityValue(value)
        }
    }
}

#Preview {
    NavigationStack { FinanceCalculator(car: .sample) }
        .environment(Navigator())
}
