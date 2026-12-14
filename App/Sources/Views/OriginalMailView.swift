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

    private var dark: Bool { model.darkMail.contains(conversationID) }
    private var allowed: Bool { model.picturesAllowed.contains(conversationID) }
    private var html: String {
        _ = model.bodyStamp
        let b = model.bodies[message.id]
        if let h = b?.html, !h.isEmpty { return h }
        let t = (b?.text ?? "").replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        return "<pre style=\"font-family: -apple-system; white-space: pre-wrap\">\(t)</pre>"
    }
    private var linkTitle: String { link.map { LinkRules.question(for: $0).title } ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(message.subject).font(.headline).lineLimit(1)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).buttonStyle(FilledButtonStyle(color: Theme.conversation))
                    .accessibilityIdentifier("original-done")
            }.padding(8)
            if !allowed {
                HStack {
                    Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.secondary)
                    Text("Pictures from the internet are hidden").font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    ActionButton(action: .loadPictures, tint: Theme.conversation).controlSize(.small)
                }.padding(.horizontal, 8).padding(.bottom, 6)
            }
            Divider()
            MailWebView(html: html, blockRemote: !allowed, dark: dark) { link = $0 }
                .background(dark ? Color(white: 0.11) : Color.white).id(allowed).accessibilityIdentifier("original-web")
        }
        .frame(minWidth: 560, minHeight: 440)
        .alert(linkTitle, isPresented: Binding(get: { link != nil }, set: { if !$0 { link = nil } })) {
            Button("Open") { if let u = link { model.openURL(u) }; link = nil }
            Button("Cancel", role: .cancel) { link = nil }
        } message: { Text(link.map { LinkRules.question(for: $0).detail } ?? "") }
    }
}

/// A web view inside a mail pane that scrolls by itself: it hands the mouse wheel and trackpad to the pane around it,
/// otherwise the page (as tall as its content) would swallow the scrolling and the mail could not be scrolled.
final class PassScrollWebView: WKWebView {
    override func scrollWheel(with event: NSEvent) { nextResponder?.scrollWheel(with: event) }
}

struct MailWebView: NSViewRepresentable {
    let html: String
    let blockRemote: Bool
    var dark: Bool = false
    var onHeight: ((CGFloat) -> Void)? = nil
    let onLink: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLink: onLink, onHeight: onHeight) }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        let web: WKWebView = onHeight != nil ? PassScrollWebView(frame: .zero, configuration: config) : WKWebView(frame: .zero, configuration: config)
        if onHeight != nil { web.setValue(false, forKey: "drawsBackground") }
        web.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)   // 0.18.1: mail's own night styles (dark text on our dark page) never apply: always paper-light
        web.navigationDelegate = context.coordinator
        context.coordinator.shownHTML = html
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
    func updateNSView(_ web: WKWebView, context: Context) {
        let c = context.coordinator
        c.onLink = onLink; c.onHeight = onHeight
        web.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        if c.shownHTML != html { c.shownHTML = html; web.loadHTMLString(html, baseURL: nil) }   // a refetched text shows at once
        else if onHeight != nil { c.measure(web, after: 0.05) }                                  // the width changed: wrapping changes
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var onLink: (URL) -> Void
        var onHeight: ((CGFloat) -> Void)?
        init(onLink: @escaping (URL) -> Void, onHeight: ((CGFloat) -> Void)?) { self.onLink = onLink; self.onHeight = onHeight }
        var shownHTML = ""
        /// Asks how tall the mail's own content is (not the window: that could never shrink). The page's scripts are off; the
        /// app may still ask. Pictures arrive late, so it asks again a few times.
        func measure(_ web: WKWebView, after delay: Double) {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self, weak web] in
                web?.evaluateJavaScript("Math.ceil(Math.max(document.body.getBoundingClientRect().bottom + window.scrollY, 0)) + 8") { v, _ in
                    if let h = (v as? NSNumber)?.doubleValue, h > 0 { self?.onHeight?(CGFloat(h)) }
                }
            }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard onHeight != nil else { return }
            for d in [0.0, 0.4, 1.2, 3.0, 6.0] { measure(webView, after: d) }
        }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if action.navigationType == .linkActivated {
                decisionHandler(.cancel)
                guard let u = action.request.url, ["http", "https", "mailto"].contains(u.scheme?.lowercased() ?? "") else { return }
                // 0.17: a link that is not where it says (or goes to a number, disguised letters, a short link) asks first, with the real address.
                if let w = LinkCheckRules.warning(clicked: u, html: shownHTML) {
                    DispatchQueue.main.async { if LinkGuard.confirm(w, url: u) { NSWorkspace.shared.open(u) } }
                } else { onLink(u) }
                return
            }
            let scheme = action.request.url?.scheme?.lowercased()
            decisionHandler(scheme == "http" || scheme == "https" ? .cancel : .allow)
        }
    }
}
