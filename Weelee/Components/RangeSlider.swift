import SwiftUI

/// Two handles on one track, with an optional bar chart of how many cars sit at each price.
struct RangeSlider: View {
    let bounds: ClosedRange<Int>
    let step: Int
    let low: Int
    let high: Int
    var histogram: [Int]?
    var format: (Int) -> String = { Format.rand($0) }
    let onChange: (Int, Int) -> Void

    private let thumb: CGFloat = 28
    @State private var dragStart: Int?

    var body: some View {
        VStack(spacing: 0) {
            if let histogram, !histogram.isEmpty {
                let tallest = max(1, histogram.max() ?? 1)
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(histogram.indices, id: \.self) { i in
                        let from = Double(bounds.lowerBound) + Double(i) / Double(histogram.count) * Double(bounds.upperBound - bounds.lowerBound)
                        let inside = from >= Double(low - 1) && from < Double(high)
                        UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                            .fill(inside ? Color.weeleeAccent : Color.weeleeLine)
                            .frame(height: max(2, CGFloat(histogram[i]) / CGFloat(tallest) * 74))
                    }
                }
                .frame(height: 76, alignment: .bottom)
                .padding(.horizontal, thumb / 2)
                .accessibilityHidden(true)
            }
            GeometryReader { geometry in
                let track = max(1, geometry.size.width - thumb)
                let span = Double(bounds.upperBound - bounds.lowerBound)
                let x = { (value: Int) in CGFloat(Double(value - bounds.lowerBound) / span) * track }
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.weeleeLine).frame(height: 4).padding(.horizontal, thumb / 2)
                    Capsule().fill(Color.weeleeAccent)
                        .frame(width: max(0, x(high) - x(low)), height: 4)
                        .offset(x: x(low) + thumb / 2)
                    handle(value: low, isLow: true, track: track, span: span).offset(x: x(low))
                    handle(value: high, isLow: false, track: track, span: span).offset(x: x(high))
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: thumb)
        }
    }

    private func handle(value: Int, isLow: Bool, track: CGFloat, span: Double) -> some View {
        Circle()
            .fill(.white)
            .overlay { Circle().stroke(Color.weeleeLine) }
            .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
            .frame(width: thumb, height: thumb)
            .contentShape(.circle.inset(by: -10))
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { drag in
                        let start = dragStart ?? value
                        if dragStart == nil { dragStart = value }
                        move(isLow: isLow, to: Double(start) + Double(drag.translation.width / track) * span)
                    }
                    .onEnded { _ in dragStart = nil }
            )
            .accessibilityElement()
            .accessibilityLabel(isLow ? "Lowest price" : "Highest price")
            .accessibilityValue(format(value))
            .accessibilityAdjustableAction { direction in
                move(isLow: isLow, to: Double(value + (direction == .increment ? step : -step)))
            }
    }

    private func move(isLow: Bool, to raw: Double) {
        let snapped = Int((raw / Double(step)).rounded()) * step
        if isLow {
            onChange(max(bounds.lowerBound, min(snapped, high - step)), high)
        } else {
            onChange(low, min(bounds.upperBound, max(snapped, low + step)))
        }
    }
}

#Preview {
    @Previewable @State var range = (50_000, 400_000)
    RangeSlider(bounds: 30_000...900_000, step: 10_000, low: range.0, high: range.1, histogram: [2, 5, 9, 14, 20, 18, 12, 8, 5, 3, 2, 1]) {
        range = ($0, $1)
    }
    .padding()
}
