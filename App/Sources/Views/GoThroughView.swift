import SwiftUI
import AppKit
import MailCompanionCore

/// Go through (blue heading): one conversation at a time, centred, calm.
struct GoThroughView: View {
    @Environment(AppModel.self) private var model
    @State private var rules = GoThroughRules(ids: [])
    @State private var monitor = EscapeCatcher()

    private struct Snapshot: Equatable { var ids: [String]; var selected: String? }
    private var snapshot: Snapshot { Snapshot(ids: model.shownConversations.map(\.id), selected: model.selectedConversationID) }

    var body: some View {
        VStack(spacing: 0) {
            if rules.isDone { endScreen } else { reading }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain).accessibilityIdentifier("go-through")
        .onAppear {
            rules = GoThroughRules(ids: model.shownConversations.map(\.id), startID: model.selectedConversationID)
            if let id = rules.current, id != model.selectedConversationID { model.select(conversationID: id) }
            model.goThroughDone = 0
            monitor.start(model: model, rules: { rules }, skip: { rules.skip() })
        }
        .onDisappear { monitor.stop() }
        .onChange(of: snapshot) { old, new in
            if new.ids != rules.ids {
                rules.advance(afterListChangedTo: new.ids)
                model.goThroughDone = rules.handled
                if let id = rules.current, id != model.selectedConversationID { model.select(conversationID: id) }
            } else if let id = new.selected { rules.moved(to: id) }
        }
    }

    private var reading: some View {
        VStack(spacing: 8) {
            VStack(spacing: 4) {
                Text(rules.progressWords(folder: model.selectedFolder.map { $0.role == .inbox ? "Inbox" : $0.name } ?? "Mail")).font(.callout.bold()).foregroundStyle(Theme.list)
                    .accessibilityIdentifier("go-through-progress-words")
                ProgressView(value: rules.fraction).tint(Theme.list).accessibilityIdentifier("go-through-progress-bar")
            }
            ConversationColumn()
                .background(RoundedRectangle(cornerRadius: 10).stroke(.secondary.opacity(0.25)))
            HStack(spacing: 6) {
                EqualWidthRow(spacing: 6) {
                stepButton("Skip", symbol: "forward", action: .nextConversation, id: "go-through-skip") {
                    if rules.isAtLast { rules.skip() } else { model.perform(.nextConversation) }
                }
                stepButton("Back one", symbol: "backward", action: .previousConversation, id: "go-through-back") { model.perform(.previousConversation) }
                }.fixedSize()
                Spacer()
                Button { model.perform(.goThrough) } label: {
                    HStack(spacing: 4) { Image(systemName: "xmark.circle"); Text("Stop"); EscKey(); KeyHint(action: .goThrough) }.fixedSize()
                }.buttonStyle(.bordered).tint(Theme.list).accessibilityIdentifier("go-through-stop")
            }.controlSize(.small)
        }
        .padding(8).frame(maxWidth: 760)
    }

    private func stepButton(_ title: String, symbol: String, action: MailAction, id: String, run: @escaping () -> Void) -> some View {
        Button(action: run) { HStack(spacing: 4) { Image(systemName: symbol); Text(title); KeyHint(action: action) }.fillsSlot() }
            .buttonStyle(.bordered).tint(Theme.list).accessibilityIdentifier(id)
    }

    private var endScreen: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.seal").font(.largeTitle).foregroundStyle(Theme.list)   // 0.21: "all done" (the ring tick = chosen)
            Text("That is all for now").font(.title2.bold()).foregroundStyle(Theme.list).accessibilityIdentifier("go-through-end-title")
            Text(rules.summaryWords).font(.body).foregroundStyle(.secondary).accessibilityIdentifier("go-through-end-summary")
            Button { model.perform(.goThrough) } label: {
                HStack(spacing: 4) { Image(systemName: "list.bullet"); Text("Back to the mail list"); EscKey() }
            }.buttonStyle(FilledButtonStyle(color: Theme.list)).controlSize(.large).padding(.top, 4)
                .accessibilityIdentifier("go-through-back-to-list")
        }
    }
}

private struct EscKey: View {
    var body: some View {
        Text("Esc").font(.caption.monospaced()).foregroundStyle(.secondary)
            .padding(.horizontal, 4).padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.5)))
            .accessibilityLabel("Key Esc")
    }
}

/// While Go through is on screen: Esc leaves it (when no sheet is open and nobody is typing), Return leaves the end screen,
/// and J on the last conversation skips past it. Installed after the app's own key catcher so it sees the key first.
@MainActor final class EscapeCatcher {
    private var token: Any?
    func start(model: AppModel, rules: @escaping () -> GoThroughRules, skip: @escaping () -> Void) {
        stop()
        token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated {
                guard model.goingThrough, model.sheet == nil, !KeyCatcher.isCapturing,
                      let w = event.window, w.sheetParent == nil, w.identifier?.rawValue.hasPrefix("main") == true || w.title == "AMS Mail Companion"
                else { return event }
                let r = w.firstResponder
                if r is NSTextView || r is NSTextField || r is NSText { return event }
                let stroke = event.mailStroke
                if stroke == KeyStroke("escape") || (stroke == KeyStroke("return") && rules().isDone) { model.perform(.goThrough); return nil }
                if KeyRules.action(for: stroke, in: model.settings) == .nextConversation, rules().isAtLast { skip(); return nil }
                return event
            }
        }
    }
    func stop() { if let t = token { NSEvent.removeMonitor(t); token = nil } }
    deinit { if let t = token { NSEvent.removeMonitor(t) } }
}
