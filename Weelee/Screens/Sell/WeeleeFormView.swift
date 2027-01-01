import SwiftUI
import WebKit

/// Weelee's own sell page with the customer's answers filled in. The customer submits it.
struct WeeleeFormView: View {
    let draft: SellDraft
    let onClose: () -> Void
    let onSent: () -> Void

    @State private var busy = true
    @State private var status = "Filling in your details…"
    @State private var failed = false
    @State private var reloadToken = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    if busy { ProgressView() }
                    Text(status).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.weeleeTint)
                .accessibilityElement(children: .combine)
                ZStack {
                    WeeleeWebView(draft: draft, reloadToken: reloadToken, onMessage: handle, onSent: onSent, onFailed: { failed = true })
                    if failed {
                        MessageView(art: .offline, title: "Weelee’s form didn’t open", detail: "Check your connection and try again.") {
                            WeeleeButton("Try again") { failed = false; reloadToken += 1 }
                        }
                        .background(Color(.systemBackground))
                    }
                }
            }
            .navigationTitle("Send to Weelee")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", action: onClose) }
            }
        }
    }

    private func handle(_ message: WeeleeFormScript.Message) {
        busy = false
        switch message {
        case .ask(let what): status = "Choose the \(what) below. We’ll fill in the rest."
        case .done: status = "Filled in. Check each step, then tap Submit My Enquiry."
        case .stuck: status = "We couldn’t fill this in for you. Please complete the form yourself."
        case .photos: break
        }
    }
}

private struct WeeleeWebView: UIViewRepresentable {
    let draft: SellDraft
    let reloadToken: Int
    let onMessage: (WeeleeFormScript.Message) -> Void
    let onSent: () -> Void
    let onFailed: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        // Fixed for the life of the page, so a redraw never fills the form twice.
        controller.addUserScript(WKUserScript(source: WeeleeFormScript.bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: WeeleeFormScript.fill(draft), injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        controller.add(context.coordinator, name: "weelee")
        let config = WKWebViewConfiguration()
        config.userContentController = controller
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        context.coordinator.web = web
        web.load(URLRequest(url: Links.sellSite))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.loadedToken != reloadToken {
            context.coordinator.loadedToken = reloadToken
            web.load(URLRequest(url: Links.sellSite))
        }
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "weelee")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: WeeleeWebView
        weak var web: WKWebView?
        var loadedToken = 0
        private var sent = false

        init(_ parent: WeeleeWebView) { self.parent = parent }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let url = message.frameInfo.request.url, WeeleeFormScript.isWeelee(url),
                  let parsed = WeeleeFormScript.parse(message.body) else { return }
            if parsed == .photos { addPhotos() } else { parent.onMessage(parsed) }
        }

        private func addPhotos() {
            let photos = Slot.allCases.compactMap { slot -> (String, String)? in
                guard let name = parent.draft.photos[slot], let data = SellPhotos.data(name) else { return nil }
                return ("\(slot.rawValue).jpg", data.base64EncodedString())
            }
            for (name, base64) in photos {
                web?.evaluateJavaScript(WeeleeFormScript.photo(name: name, base64: base64, total: photos.count))
            }
        }

        private func checkSent(_ url: URL?) {
            guard let url, !sent, WeeleeFormScript.isThankYou(url) else { return }
            sent = true
            parent.onSent()
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .allow }
            checkSent(url)
            // Embedded frames load as normal. Links that leave Weelee open outside the app.
            if action.targetFrame?.isMainFrame == false || WeeleeFormScript.isWeelee(url) || url.absoluteString == "about:blank" { return .allow }
            await UIApplication.shared.open(url)
            return .cancel
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { checkSent(webView.url) }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            parent.onFailed()
        }
    }
}
