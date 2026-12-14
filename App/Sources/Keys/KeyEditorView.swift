import SwiftUI
import AppKit
import MailCompanionCore

/// Change the keys: one row per action. 0.21: works on a draft like every other Settings page — nothing changes until Save.
struct KeyEditorView: View {
    @Environment(AppModel.self) private var model
    /// The keys being changed; nil = nothing changed yet (the saved keys are shown).
    @State private var draft: AppSettings?
    private var keys: AppSettings { draft ?? model.settings }
    private func change(_ edit: (inout AppSettings) -> Void) { var s = keys; edit(&s); draft = s.keys == model.settings.keys ? nil : s }

    @State private var waiting: MailAction?
    @State private var message: String?
    @State private var conflict: (stroke: KeyStroke, action: MailAction, other: MailAction)?
    @State private var monitor: Any?
    @State private var askResetAll = false
    @State private var askPreset: KeyPreset?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Ready sets").font(.headline)
                Picker("Ready sets", selection: Binding<KeyPreset?>(
                    get: { KeyRules.currentPreset(in: keys) },
                    set: { if let p = $0, p != KeyRules.currentPreset(in: keys) { askPreset = p } })) {
                    ForEach(KeyPreset.allCases) { Text($0.title).tag(Optional($0)) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 300).accessibilityIdentifier("key-presets")
                Spacer()
                Button("Reset all keys") { askResetAll = true }
                    .disabled(keys.keys.isEmpty).accessibilityIdentifier("key-reset-all")
            }
            if let message { Text(message).font(.callout).foregroundStyle(Theme.warning).accessibilityIdentifier("key-message") }
            if let c = conflict {
                HStack {
                    Text("Already used by \(c.other.title). Use it here instead?").font(.callout)
                    Button("Use here") { useHere(c) }.buttonStyle(FilledButtonStyle(color: Theme.keys)).accessibilityIdentifier("key-use-here")
                    Button("Cancel") { stopWaiting() }.accessibilityIdentifier("key-conflict-cancel")
                }
            }
            ScrollView {
                // One grid for every group, so the key and Change columns line up from top to bottom.
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 2) {
                    ForEach(KeyRules.groups, id: \.title) { g in
                        GridRow { Text(g.title).font(.headline).foregroundStyle(Theme.keys).gridCellColumns(5).padding(.top, 8) }
                        ForEach(g.actions) { row($0) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "pencil.circle.fill").foregroundStyle(Theme.keys).font(.caption)
                    Text("This sign means you changed this key. Reset brings the standard key back.").font(.caption).foregroundStyle(.secondary)
                }
                // U-M36: say why some keys cannot be given.
                Text("Escape, Tab and ⌘Q, ⌘W, ⌘H, ⌘M, ⌘C, ⌘V, ⌘X, ⌘A, ⌘Z, ⌘P, ⌘S, ⌘O belong to the Mac (⌘N is only for Write, ⌘F only for Search; Escape cancels, Tab moves between fields), so they cannot be given to an action.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("key-reserved-line")
            }
            Divider()
            SettingsButtons(changed: draft != nil, tint: Theme.keys, cancel: { stopWaiting(); draft = nil }, save: {
                stopWaiting(); if let d = draft { model.settings.keys = d.keys }; draft = nil
            }, idPrefix: "keys")
        }
        .padding(14)
        .confirmationDialog("Replace all your keys?", isPresented: Binding(get: { askResetAll }, set: { askResetAll = $0 })) {
            Button("Reset all keys", role: .destructive) { change { KeyRules.reset(in: &$0) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Every key goes back to the standard one.") }
        .confirmationDialog(askPreset.map { "Replace your keys with the \($0.title) set?" } ?? "",
                            isPresented: Binding(get: { askPreset != nil }, set: { if !$0 { askPreset = nil } })) {
            if let p = askPreset { Button("Use the \(p.title) set") { change { KeyRules.apply(p, in: &$0) }; askPreset = nil } }
            Button("Cancel", role: .cancel) { askPreset = nil }
        } message: { Text("Keys you changed are replaced when you press Save.") }
        .onDisappear { stopWaiting() }
        .accessibilityIdentifier("key-editor")
    }

    private func row(_ a: MailAction) -> some View {
        let changed = KeyRules.isChanged(a, in: keys)
        return GridRow {
            Image(systemName: a.symbol).frame(width: 18).foregroundStyle(.secondary)
            HStack(spacing: 5) {
                Text(a.title).font(.callout)
                if changed { Image(systemName: "pencil.circle.fill").font(.caption).foregroundStyle(Theme.keys).accessibilityLabel("Changed") }
            }
            if waiting == a { Text("Press the new key… (Escape cancels)").font(.callout).foregroundStyle(Theme.keys) }
            else { KeyBox(action: a, settings: keys) }
            Button("Change") { startWaiting(a) }.disabled(waiting != nil && waiting != a).accessibilityIdentifier("key-change-\(a.rawValue)")
            if changed { Button("Reset") { change { KeyRules.reset(a, in: &$0) } }.accessibilityIdentifier("key-reset-\(a.rawValue)") }
            else { Color.clear.frame(width: 1, height: 1) }
        }
        .accessibilityIdentifier("key-row-\(a.rawValue)")
    }

    private func startWaiting(_ a: MailAction) {
        stopWaiting(); waiting = a; KeyCatcher.isCapturing = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let stroke = event.mailStroke
            DispatchQueue.main.async { take(stroke, for: a) }
            return nil
        }
    }

    private func stopWaiting() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil; waiting = nil; conflict = nil; KeyCatcher.isCapturing = false
    }

    private func take(_ stroke: KeyStroke, for a: MailAction) {
        guard waiting == a else { return }
        if stroke == KeyStroke("escape") { message = nil; stopWaiting(); return }
        if let why = KeyRules.refusal(stroke, for: a) { message = why; return }
        if let other = KeyRules.action(for: stroke, in: keys), other != a {
            message = nil; conflict = (stroke, a, other)
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }   // wait for the buttons
            return
        }
        message = nil; change { KeyRules.setKey(stroke, for: a, in: &$0) }; stopWaiting()
    }

    private func useHere(_ c: (stroke: KeyStroke, action: MailAction, other: MailAction)) {
        change { KeyRules.unbind(c.other, in: &$0); KeyRules.setKey(c.stroke, for: c.action, in: &$0) }
        stopWaiting()
    }
}
