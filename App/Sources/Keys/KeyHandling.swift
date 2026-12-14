import SwiftUI
import AppKit
import WebKit
import MailCompanionCore

/// Turns a real key press into a `KeyStroke` (the typed character, so symbols work on every keyboard layout).
extension NSEvent {
    var mailStroke: KeyStroke {
        let mods = modifierFlags.intersection(.deviceIndependentFlagsMask)
        let named: [UInt16: String] = [36: "return", 76: "return", 53: "escape", 51: "delete", 117: "delete", 126: "up", 125: "down",
                                       123: "left", 124: "right", 49: "space", 48: "tab"]
        let key = named[keyCode] ?? charactersIgnoringModifiers ?? ""
        return KeyRules.stroke(key: key, shift: mods.contains(.shift), command: mods.contains(.command),
                               option: mods.contains(.option), control: mods.contains(.control))
    }
}

/// One local key monitor for the whole app, started once. A handled key is swallowed (nil); everything else passes on.
@MainActor final class KeyCatcher {
    static let shared = KeyCatcher()
    /// True while the key editor waits for a new key: the catcher then lets every key through to it.
    static var isCapturing = false
    private var monitor: Any?
    private weak var model: AppModel?

    func start(model: AppModel) {
        self.model = model
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) ?? event }
        }
    }

    /// The main window is found by its SwiftUI identifier ("main-AppWindow-…", from `WindowGroup(id: "main")`), with the
    /// window title as a second way. A sheet (the Move box, Command-K) is its own window: we look at its parent.
    /// Settings ("com_apple_SwiftUI_Settings_window") and the Write windows ("compose-…") are never main.
    private func mainWindow(of event: NSEvent) -> NSWindow? {
        guard var w = event.window else { return nil }
        while let parent = w.sheetParent { w = parent }
        let id = w.identifier?.rawValue ?? ""
        if id.hasPrefix("main") || w.title == "AMS Mail Companion" { return w }
        return nil
    }

    /// 0.21: only a field that takes typing counts. A designed mail (a web page that cannot be edited) and selectable mail text
    /// do not — before, a click into a designed mail made R, A, J and Delete do nothing until the list was clicked again.
    private func isTyping(_ r: NSResponder?) -> Bool {
        if let v = r as? NSView, Self.insideWebView(v) { return false }
        if let t = r as? NSTextView { return t.isEditable }
        if let t = r as? NSTextField { return t.isEditable }
        return r is NSText
    }
    private static func insideWebView(_ v: NSView) -> Bool {
        var n: NSView? = v
        while let x = n { if x is WKWebView { return true }; n = x.superview }
        return false
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let model, !KeyCatcher.isCapturing, let window = mainWindow(of: event) else { return event }
        // 0.21 review: while locked no key acts on the mail — the lock screen gets the key as it is (Return = Unlock).
        if AppLock.shared.covers(enabled: model.settings.appLock) { return event }
        let stroke = event.mailStroke
        // The up and down arrows always walk the mail list and show that mail on the right, whatever has the focus
        // (not while typing, not under a sheet, and not if the user gave the arrow to another action).
        if KeyRules.action(for: stroke, in: model.settings) == nil, let walk = KeyRules.arrowAction(for: stroke),
           model.sheet == nil, !isTyping((event.window ?? window).firstResponder), model.canPerform(walk) {
            model.perform(walk); return nil
        }
        guard let action = KeyRules.action(for: stroke, in: model.settings) else {
            // A letter with no job must not reach the mail list: a table jumps to the row that starts with that letter
            // ("type to select") and the open mail changes by itself.
            if model.sheet == nil, !stroke.command, !stroke.control, !isTyping((event.window ?? window).firstResponder),
               (event.window ?? window).firstResponder is NSTableView || (event.window ?? window).firstResponder is NSOutlineView,
               let c = event.charactersIgnoringModifiers, c.count == 1, c.rangeOfCharacter(from: .letters.union(.decimalDigits)) != nil {
                return nil
            }
            return event
        }
        let isEscape = stroke == KeyStroke("escape")
        if model.sheet != nil, !isEscape, !stroke.command { return event }          // a sheet handles its own keys
        // The first responder of the sheet's parent is still the field behind the sheet, so look at the key window.
        let typing = isTyping((event.window ?? window).firstResponder)
        if typing, !stroke.command, !(isEscape && action == .back) { return event }  // the user is typing
        // 0.21 review: a key that cannot act now says why (once, in the notice line) instead of only a beep.
        guard model.canPerform(action) else {
            if let why = model.reasonCannot(action) { model.tell(why); return nil }
            return event
        }
        model.perform(action)
        if action == .showKeys {
            // 0.15.3: the Mac also opens its Help menu for ⇧⌘?; close it again so it does not take the window's keys.
            for delay in [0.0, 0.05, 0.2, 0.5, 1.0] { DispatchQueue.main.asyncAfter(deadline: .now() + delay) { NSApp.helpMenu?.cancelTracking(); NSApp.mainMenu?.cancelTracking() } }
        }
        return nil
    }
}

private struct CatchesKeys: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View { content.onAppear { KeyCatcher.shared.start(model: model) } }
}

extension View {
    /// Main adds this once to RootView: the keys of every action then work in the main window.
    func catchesKeys() -> some View { modifier(CatchesKeys()) }
}

/// The key beside an action (a small rounded box); nothing when the action has no key.
struct KeyBox: View {
    @Environment(AppModel.self) private var model
    let action: MailAction
    /// The keys to show (the key editor passes its unsaved draft); nil = the saved keys.
    var settings: AppSettings? = nil
    var body: some View {
        if let key = KeyRules.key(for: action, in: settings ?? model.settings) {
            Text(key.label).font(.caption.monospaced()).foregroundStyle(.secondary)
                .padding(.horizontal, 4).padding(.vertical, 1)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.5)))
                .accessibilityLabel("Key \(key.label)")
        } else {
            Text("no key").font(.caption).foregroundStyle(.tertiary)
        }
    }
}
