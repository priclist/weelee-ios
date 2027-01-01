import SwiftUI

enum Art: String {
    case find, sell, finance, bell, heart, success, empty, offline
    var image: Image { Image("illustration-\(rawValue)") }
}

/// An illustration with a title, explanation and optional buttons, for empty and finished states.
struct MessageView<Actions: View>: View {
    let art: Art
    let title: String
    let detail: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 10) {
            art.image
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 260)
                .padding(.bottom, 12)
                .accessibilityHidden(true)
            Text(title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(detail)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 10) { actions }
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 32)
        .frame(maxWidth: .infinity)
    }
}

extension MessageView where Actions == EmptyView {
    init(art: Art, title: String, detail: String) {
        self.init(art: art, title: title, detail: detail) { EmptyView() }
    }
}

struct LoadingView: View {
    var body: some View {
        ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 240)
            .accessibilityLabel("Loading")
    }
}

struct FailedView: View {
    let error: Error
    let retry: () -> Void

    var body: some View {
        ScrollView {
            MessageView(art: .offline, title: error.isOffline ? "We can’t connect" : "That didn’t load", detail: error.displayText) {
                WeeleeButton("Try again", action: retry)
            }
        }
        .defaultScrollAnchor(.center)
    }
}

struct InlineError: View {
    let text: String?

    init(_ error: Error?) { text = error?.displayText }
    init(text: String?) { self.text = text }

    var body: some View {
        if let text {
            Text(text)
                .font(.footnote)
                .foregroundStyle(Color.weeleeDanger)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.weeleeDangerBg, in: .rect(cornerRadius: 8))
                .textSelection(.enabled)
        }
    }
}

/// Loads something from the API, showing a spinner, then the content or a way to try again.
struct Loaded<Value, Content: View>: View {
    let id: AnyHashable
    let load: () async throws -> Value
    @ViewBuilder var content: (Value, _ reload: @escaping () async -> Void) -> Content

    @State private var value: Value?
    @State private var error: Error?

    init(id: AnyHashable = 0, load: @escaping () async throws -> Value, @ViewBuilder content: @escaping (Value, _ reload: @escaping () async -> Void) -> Content) {
        self.id = id
        self.load = load
        self.content = content
    }

    var body: some View {
        Group {
            if let value {
                content(value, reload)
            } else if let error {
                FailedView(error: error) { Task { await reload() } }
            } else {
                LoadingView()
            }
        }
        .task(id: id) { await reload() }
    }

    private func reload() async {
        do {
            value = try await load()
            error = nil
        } catch is CancellationError {
        } catch {
            // Keep what is already on screen; only show the error when there is nothing.
            if value == nil { self.error = error }
        }
    }
}

/// Grey blocks shown while cars load.
struct CarListSkeleton: View {
    var body: some View {
        VStack(spacing: 16) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    Rectangle().fill(Color.weeleeSurface).frame(height: 220)
                    VStack(alignment: .leading, spacing: 10) {
                        RoundedRectangle(cornerRadius: 6).fill(Color.weeleeSurface).frame(width: 160, height: 18)
                        RoundedRectangle(cornerRadius: 6).fill(Color.weeleeSurface).frame(width: 220, height: 13)
                    }
                    .padding(14)
                }
                .clipShape(.rect(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).stroke(Color.weeleeLine) }
            }
        }
        .accessibilityLabel("Loading cars")
    }
}

#Preview("Message") {
    MessageView(art: .heart, title: "Save the cars you like", detail: "Tap the heart on any car to keep it here.") {
        WeeleeButton("Find a car") {}
    }
}

#Preview("Failed") {
    FailedView(error: APIError.offline) {}
}
