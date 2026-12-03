import SwiftUI
import AppKit
import MailCompanionCore

/// Change the keys: one row per action. Writes straight to `model.settings`, so there is no Save.
struct KeyEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// True when shown as a sheet: then it has a Done button.
    var showsDone = false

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
                    get: { KeyRules.currentPreset(in: model.settings) },
                    set: { if let p = $0, p != KeyRules.currentPreset(in: model.settings) { askPreset = p } })) {
                    ForEach(KeyPreset.allCases) { Text($0.title).tag(Optional($0)) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 300).accessibilityIdentifier("key-presets")
                Spacer()
                Button("Reset all keys") { askResetAll = true }
                    .disabled(model.settings.keys.isEmpty).accessibilityIdentifier("key-reset-all")
            }
            if let message { Text(message).font(.callout).foregroundStyle(Theme.conversation).accessibilityIdentifier("key-message") }
            if let c = conflict {
                HStack {
                    Text("Already used by \(c.other.title). Use it here instead?").font(.callout)
                    Button("Use here") { useHere(c) }.buttonStyle(.borderedProminent).tint(Theme.keys).accessibilityIdentifier("key-use-here")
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
            HStack(spacing: 4) {
                Circle().fill(.orange).frame(width: 6, height: 6)
                Text("A dot means you changed this key. Reset brings the standard key back.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if showsDone { Button("Done") { stopWaiting(); dismiss() }.buttonStyle(.borderedProminent).tint(Theme.keys)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("key-editor-done") }
            }
        }
        .padding(showsDone ? 12 : 14)
        .confirmationDialog("Replace all your keys?", isPresented: Binding(get: { askResetAll }, set: { askResetAll = $0 })) {
            Button("Reset all keys", role: .destructive) { KeyRules.reset(in: &model.settings) }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Every key goes back to the standard one.") }
        .confirmationDialog(askPreset.map { "Replace your keys with the \($0.title) set?" } ?? "",
                            isPresented: Binding(get: { askPreset != nil }, set: { if !$0 { askPreset = nil } })) {
            if let p = askPreset { Button("Use the \(p.title) set") { KeyRules.apply(p, in: &model.settings); askPreset = nil } }
            Button("Cancel", role: .cancel) { askPreset = nil }
        } message: { Text("Keys you changed are replaced.") }
        .onDisappear { stopWaiting() }
        .accessibilityIdentifier("key-editor")
    }

    private func row(_ a: MailAction) -> some View {
        let changed = KeyRules.isChanged(a, in: model.settings)
        return GridRow {
            Image(systemName: a.symbol).frame(width: 18).foregroundStyle(.secondary)
            HStack(spacing: 5) {
                Text(a.title).font(.callout)
                if changed { Circle().fill(.orange).frame(width: 6, height: 6).accessibilityLabel("Changed") }
            }
            if waiting == a { Text("Press the new key… (Escape cancels)").font(.callout).foregroundStyle(Theme.keys) }
            else { KeyBox(action: a) }
            Button("Change") { startWaiting(a) }.disabled(waiting != nil && waiting != a).accessibilityIdentifier("key-change-\(a.rawValue)")
            if changed { Button("Reset") { KeyRules.reset(a, in: &model.settings) }.accessibilityIdentifier("key-reset-\(a.rawValue)") }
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
        if let other = KeyRules.action(for: stroke, in: model.settings), other != a {
            message = nil; conflict = (stroke, a, other)
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }   // wait for the buttons
            return
        }
        message = nil; KeyRules.setKey(stroke, for: a, in: &model.settings); stopWaiting()
    }

    private func useHere(_ c: (stroke: KeyStroke, action: MailAction, other: MailAction)) {
        KeyRules.unbind(c.other, in: &model.settings)
        KeyRules.setKey(c.stroke, for: c.action, in: &model.settings)
        stopWaiting()
    }
}
