import SwiftUI
import WebKit
import MailCompanionCore

/// The mail as its sender made it. JavaScript off; every remote load blocked until the conversation may load pictures.
struct OriginalMailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let message: MailMessage
    let conversationID: String
    @State private var link: URL?

    private var allowed: Bool { model.picturesAllowed.contains(conversationID) }
    private var html: String {
        _ = model.bodyStamp
        let b = model.bodies[message.id]
        if let h = b?.html, !h.isEmpty { return h }
        let t = (b?.text ?? "").replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        return "<pre style=\"font-family: -apple-system; white-space: pre-wrap\">\(t)</pre>"
    }
    private var linkTitle: String {
        guard let u = link else { return "" }
        let s = (u.host ?? u.absoluteString) + u.path + (u.query.map { "?" + $0 } ?? "")
        return "Open " + (s.count > 60 ? String(s.prefix(60)) + "…" : s) + "?"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(message.subject).font(.headline).lineLimit(1)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).buttonStyle(.borderedProminent).tint(Theme.conversation)
                    .accessibilityIdentifier("original-done")
            }.padding(8)
            if !allowed {
                HStack {
                    Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.secondary)
                    Text("Pictures are blocked").font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    ActionButton(action: .loadPictures, tint: Theme.conversation).controlSize(.small)
                }.padding(.horizontal, 8).padding(.bottom, 6)
            }
            Divider()
            MailWebView(html: html, blockRemote: !allowed) { link = $0 }
                .id(allowed).accessibilityIdentifier("original-web")
        }
        .frame(minWidth: 560, minHeight: 440)
        .alert(linkTitle, isPresented: Binding(get: { link != nil }, set: { if !$0 { link = nil } })) {
            Button("Open") { if let u = link { model.openURL(u) }; link = nil }
            Button("Cancel", role: .cancel) { link = nil }
        } message: { Text(link?.absoluteString ?? "") }
    }
}

private struct MailWebView: NSViewRepresentable {
    let html: String
    let blockRemote: Bool
    let onLink: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLink: onLink) }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        let load = { web.loadHTMLString(html, baseURL: nil) }
        if blockRemote {
            let rules = #"[{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}}]"#
            WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "block-remote", encodedContentRuleList: rules) { list, _ in
                if let list { config.userContentController.add(list) }
                load()
            }
        } else { load() }
        return web
    }
    func updateNSView(_ web: WKWebView, context: Context) { context.coordinator.onLink = onLink }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var onLink: (URL) -> Void
        init(onLink: @escaping (URL) -> Void) { self.onLink = onLink }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if action.navigationType == .linkActivated {
                if let u = action.request.url, ["http", "https", "mailto"].contains(u.scheme?.lowercased() ?? "") { onLink(u) }
                decisionHandler(.cancel); return
            }
            let scheme = action.request.url?.scheme?.lowercased()
            decisionHandler(scheme == "http" || scheme == "https" ? .cancel : .allow)
        }
    }
}
