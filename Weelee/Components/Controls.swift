import SwiftUI

/// Weelee's buttons: green for the main action, dark, outlined, plain text, or red.
struct WeeleeButton: View {
    enum Kind { case primary, dark, outline, text, danger }

    let label: String
    var kind: Kind = .primary
    var icon: String?
    var busy = false
    var compact = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(_ label: String, kind: Kind = .primary, icon: String? = nil, busy: Bool = false, compact: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.kind = kind
        self.icon = icon
        self.busy = busy
        self.compact = compact
        self.action = action
    }

    private var colors: (background: Color, foreground: Color) {
        if !isEnabled && !busy { return (kind == .text ? .clear : .weeleeSurface, .weeleeMuted) }
        switch kind {
        case .primary: return (.weeleeAccent, .weeleeInk)
        case .dark: return (.weeleeStrong, .weeleeOnStrong)
        case .outline: return (Color(.systemBackground), .primary)
        case .text: return (.clear, .weeleeLink)
        case .danger: return (.weeleeDanger, .white)
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                if busy {
                    ProgressView().tint(colors.foreground)
                } else {
                    Label {
                        Text(label).fontWeight(.semibold).multilineTextAlignment(.center)
                    } icon: {
                        if let icon { Image(systemName: icon) }
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: compact ? 44 : 50)
            .padding(.horizontal, 18)
            .foregroundStyle(colors.foreground)
            .background(colors.background, in: .rect(cornerRadius: 12))
            .overlay {
                if kind == .outline { RoundedRectangle(cornerRadius: 12).stroke(Color.weeleeLine) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .accessibilityLabel(label)
    }
}

/// A small rounded toggle, used for filters and quick answers.
struct Chip: View {
    let label: String
    var selected = false
    var icon: String?
    var trailing: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).imageScale(.small) }
                Text(label).font(.subheadline.weight(.semibold))
                if let trailing { Image(systemName: trailing).imageScale(.small) }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .foregroundStyle(selected ? Color.weeleeOnStrong : Color.primary)
            .background(selected ? Color.weeleeStrong : Color(.systemBackground), in: .capsule)
            .overlay { Capsule().stroke(selected ? Color.weeleeStrong : Color.weeleeLine) }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A labelled question answered by tapping one chip.
struct ChoiceChips<Value: Hashable>: View {
    var label: String?
    let options: [Value]
    let selection: Value?
    var title: (Value) -> String
    let onChange: (Value) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let label { Text(label).font(.subheadline.weight(.semibold)) }
            FlowLayout(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    Chip(label: title(option), selected: option == selection) { onChange(option) }
                }
            }
        }
    }
}

extension ChoiceChips where Value == String {
    init(_ label: String? = nil, options: [String], selection: String?, onChange: @escaping (String) -> Void) {
        self.init(label: label, options: options, selection: selection, title: { $0 }, onChange: onChange)
    }
}

struct YesNoChips: View {
    let label: String
    let value: Bool?
    let onChange: (Bool) -> Void

    var body: some View {
        ChoiceChips(label, options: ["Yes", "No"], selection: value.map { $0 ? "Yes" : "No" }) { onChange($0 == "Yes") }
    }
}

/// Lays children out in rows, wrapping onto the next line when they don't fit.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width && !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}

struct Badge: View {
    enum Tone { case success, info, muted, accent }
    let label: String
    var tone: Tone = .success

    var body: some View {
        let (background, foreground): (Color, Color) = switch tone {
        case .success: (.weeleeSuccessBg, .weeleeSuccess)
        case .info: (.weeleeInfoBg, .weeleeInfo)
        case .muted: (.weeleeSurface, .weeleeMuted)
        case .accent: (.weeleeAccent, .weeleeInk)
        }
        Text(label)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(background, in: .rect(cornerRadius: 5))
    }
}

/// A label on the left and a value on the right, for details.
struct KeyValueRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(value).fontWeight(.semibold).multilineTextAlignment(.trailing).textSelection(.enabled)
        }
        .padding(.vertical, 11)
        .overlay(alignment: .bottom) { Divider() }
    }
}

/// Icon, title and a line of explanation.
struct InfoRow<Extra: View>: View {
    let icon: String
    let title: String
    let detail: String
    var showsChevron = false
    @ViewBuilder var extra: Extra

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.weeleeLink)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.semibold)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
                extra
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
    }
}

extension InfoRow where Extra == EmptyView {
    init(icon: String, title: String, detail: String, showsChevron: Bool = false) {
        self.init(icon: icon, title: title, detail: detail, showsChevron: showsChevron) { EmptyView() }
    }
}

/// A heading with padding, used to break long pages into parts.
struct PageSection<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title { Text(title).font(.headline) }
            content
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ThickDivider: View {
    var body: some View { Rectangle().fill(Color.weeleeSurface).frame(height: 8) }
}

/// A field with its label above, as in the React Native app's forms.
struct LabeledField: View {
    let label: String
    @Binding var text: String
    var placeholder = ""
    var prefix: String?
    var keyboard: UIKeyboardType = .default
    var content: UITextContentType?
    var capitalization: TextInputAutocapitalization = .sentences
    var multiline = false
    var maxLength = 200

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label).font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                if let prefix { Text(prefix).foregroundStyle(.secondary) }
                Group {
                    if multiline {
                        TextField(placeholder, text: $text, axis: .vertical).lineLimit(3...8)
                    } else {
                        TextField(placeholder, text: $text)
                    }
                }
                .keyboardType(keyboard)
                .textContentType(content)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled(keyboard != .default)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Color(.systemBackground), in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).stroke(Color.weeleeLine) }
        }
        .onChange(of: text) { _, value in
            if value.count > maxLength { text = String(value.prefix(maxLength)) }
        }
    }
}

/// A tick box with a label, as a full-width row.
struct CheckRow: View {
    let label: String
    var detail: String?
    let checked: Bool
    var round = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(label).foregroundStyle(.primary)
                Spacer()
                if let detail { Text(detail).font(.footnote).foregroundStyle(.secondary) }
                Image(systemName: checked ? (round ? "checkmark.circle.fill" : "checkmark.square.fill") : (round ? "circle" : "square"))
                    .font(.title3)
                    .foregroundStyle(checked ? Color.weeleeLink : Color.weeleeLine)
            }
            .frame(minHeight: 50)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(checked ? .isSelected : [])
    }
}

/// Weelee's social pages.
struct FollowUs: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Follow Weelee").font(.headline)
            HStack(spacing: 8) {
                ForEach(Links.socials) { social in
                    Button { openURL(social.url) } label: {
                        VStack(spacing: 5) {
                            Image(social.image).renderingMode(.template).resizable().frame(width: 22, height: 22)
                            Text(social.name).font(.caption2.weight(.medium)).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .overlay { RoundedRectangle(cornerRadius: 12).stroke(Color.weeleeLine) }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Weelee on \(social.name)")
                }
            }
        }
    }
}

struct Avatar: View {
    let user: User?
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(user == nil ? Color.weeleeSurface : Color.weeleeAccent)
            if let initials = user?.initials, !initials.isEmpty {
                Text(initials).font(.system(size: size * 0.38, weight: .bold)).foregroundStyle(Color.weeleeInk)
            } else {
                Image(systemName: "person.fill").font(.system(size: size * 0.42)).foregroundStyle(user == nil ? Color.weeleeMuted : Color.weeleeInk)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct WeeleeLogo: View {
    enum Tone: String { case green, white }
    var tone: Tone = .green
    var width: CGFloat = 150

    var body: some View {
        Image("logo-\(tone.rawValue)")
            .resizable()
            .scaledToFit()
            .frame(width: width)
            .accessibilityLabel("Weelee")
    }
}

#Preview("Controls") {
    ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            WeeleeLogo()
            WeeleeButton("Enquire") {}
            WeeleeButton("Request a viewing", kind: .dark) {}
            WeeleeButton("Work out my repayment", kind: .outline) {}
            ChoiceChips("Fuel", options: ["Petrol", "Diesel", "Hybrid"], selection: "Diesel") { _ in }
            HStack { Badge(label: "Low mileage"); Badge(label: "Weelee replied", tone: .info) }
            KeyValueRow(label: "Mileage", value: "50 000 km")
            InfoRow(icon: "mappin.and.ellipse", title: "Weelee Centurion", detail: "Open today until 18:00", showsChevron: true)
            FollowUs()
        }
        .padding()
    }
}
