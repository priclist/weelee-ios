import SwiftUI

/// The conversation about one enquiry. New replies are checked every 15 seconds.
struct EnquiryScreen: View {
    let id: Int
    @Environment(Session.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var enquiry: Enquiry?
    @State private var error: Error?
    @State private var text = ""
    @State private var sending = false
    @State private var sendError: Error?
    @FocusState private var typing: Bool

    var body: some View {
        Group {
            if let enquiry { conversation(enquiry) } else if let error { FailedView(error: error) { Task { await load() } } } else { LoadingView() }
        }
        .navigationTitle(enquiry.map { $0.car?.name ?? $0.topic } ?? "Enquiry")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Call", systemImage: "phone") { openURL(Links.tel) }
        }
        .task {
            // Keep checking for replies while the conversation is open.
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    private func conversation(_ enquiry: Enquiry) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                if let car = enquiry.car {
                    NavigationLink(value: Route.car(car.id)) {
                        CarLine(car: car).padding(12).overlay { RoundedRectangle(cornerRadius: 12).stroke(Color.weeleeLine) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open \(car.name)")
                }
                if let viewingAt = enquiry.viewingAt {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Viewing requested").fontWeight(.semibold).foregroundStyle(Color.weeleeInfo)
                        Text("\(Format.dateTime(viewingAt.apiDate)) · Weelee Centurion").font(.footnote)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Color.weeleeInfoBg, in: .rect(cornerRadius: 12))
                }
                ForEach(enquiry.messages ?? []) { message in
                    let mine = message.sender == .customer
                    VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                        Text(message.body)
                            .textSelection(.enabled)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(mine ? Color.weeleeTint : Color.weeleeSurface, in: .rect(cornerRadius: 18))
                            .frame(maxWidth: 300, alignment: mine ? .trailing : .leading)
                        Text("\(mine ? "" : "Weelee · ")\(Format.dateTime(message.createdAt.apiDate))").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
                    .id(message.id)
                }
            }
            .padding(16)
        }
        .defaultScrollAnchor(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { composer }
    }

    private var composer: some View {
        let canSend = !text.trimmed.isEmpty && !sending
        return VStack(spacing: 8) {
            InlineError(sendError)
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Write a message", text: $text, axis: .vertical)
                    .lineLimit(1...6)
                    .focused($typing)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 13)
                    .background(Color.weeleeSurface, in: .rect(cornerRadius: 24))
                Button { Task { await send() } } label: {
                    Group {
                        if sending { ProgressView() } else { Image(systemName: "arrow.up").font(.headline) }
                    }
                    .frame(width: 48, height: 48)
                    .foregroundStyle(canSend ? Color.weeleeInk : Color.weeleeMuted)
                    .background(canSend || sending ? Color.weeleeAccent : Color.weeleeSurface, in: .circle)
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .accessibilityLabel("Send message")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func load() async {
        do {
            enquiry = try await API.shared.enquiry(id)
            error = nil
        } catch is CancellationError {
        } catch {
            if enquiry == nil { self.error = error }
        }
    }

    private func send() async {
        let message = text.trimmed
        guard !message.isEmpty else { return }
        sending = true
        defer { sending = false }
        do {
            enquiry = try await API.shared.reply(to: id, message: String(message.prefix(2000)))
            text = ""
            sendError = nil
            session.activityChanged()
        } catch {
            sendError = error
        }
    }
}
