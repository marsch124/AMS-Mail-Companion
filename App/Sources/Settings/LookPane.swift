import SwiftUI
import MailCompanionCore

/// Look: seven colour looks and a few list settings. Works on a draft: nothing changes until Save.
struct LookPane: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    private struct Draft: Equatable { var look: AppLook; var previewLines: Int; var foldersHidden: Bool; var undoSeconds: Int }
    @State private var draft: Draft?

    private var saved: Draft {
        let s = model.settings
        return Draft(look: s.look, previewLines: s.previewLines, foldersHidden: s.foldersHidden, undoSeconds: s.undoSeconds)
    }

    var body: some View {
        let d = Binding<Draft>(get: { draft ?? saved }, set: { draft = $0 })
        let current = d.wrappedValue
        VStack(spacing: 0) {
            Form {
                Section {
                    Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(0..<2, id: \.self) { row in
                            GridRow {
                                ForEach(0..<4, id: \.self) { col in
                                    let i = row * 4 + col
                                    if i < AppLook.allCases.count {
                                        let look = AppLook.allCases[i]
                                        tile(look, chosen: current.look == look) { d.wrappedValue.look = look }
                                    } else { Color.clear.frame(height: 1) }
                                }
                            }
                        }
                    }
                    Text("Changes the colours of the whole app. The meaning of each colour stays the same.")
                        .font(.caption).foregroundStyle(.secondary)
                } header: { Text("Look").font(.headline).foregroundStyle(Theme.color(LookRules.palette(for: current.look).list)) }
                Section {
                    Picker("Lines of preview in the list", selection: d.previewLines) {
                        ForEach([0, 1, 2], id: \.self) { Text($0 == 0 ? "None" : "\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented).accessibilityIdentifier("look-preview-lines")
                    Toggle("Hide the folder column", isOn: d.foldersHidden).accessibilityIdentifier("look-hide-folders")
                    Picker("Seconds to undo", selection: d.undoSeconds) {
                        ForEach([5, 10, 20, 30], id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented).accessibilityIdentifier("look-undo-seconds")
                    Text("Undo is offered after a move, and while a mail waits to be sent.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            Divider()
            SettingsButtons(changed: current != saved, tint: Theme.color(LookRules.palette(for: current.look).list), cancel: { draft = nil }, save: {
                model.settings.look = current.look; model.settings.previewLines = current.previewLines
                model.settings.foldersHidden = current.foldersHidden; model.settings.undoSeconds = current.undoSeconds
                draft = nil
            }, idPrefix: "look")
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .onChange(of: saved) { old, new in if draft == nil || draft == old { draft = nil } }   // another device changed it
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-look")
    }

    /// One look: its five colours as dots, its name under it. All tiles are the same size.
    private func tile(_ look: AppLook, chosen: Bool, pick: @escaping () -> Void) -> some View {
        let p = LookRules.palette(for: look), dark = scheme == .dark
        let ring = Theme.color(p.list)
        return Button(action: pick) {
            VStack(spacing: 6) {
                HStack(spacing: 3) {
                    ForEach(Array(p.parts.enumerated()), id: \.offset) { _, c in Circle().fill(Color(hex: c.hex(dark: dark))).frame(width: 11, height: 11) }
                }
                Text(look.title).font(.callout).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52, maxHeight: 52)
            .background(RoundedRectangle(cornerRadius: LookRules.corner(for: look)).fill(.quaternary.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: LookRules.corner(for: look)).stroke(chosen ? ring : Color.secondary.opacity(0.25), lineWidth: chosen ? 3 : 1))
            .overlay(alignment: .topTrailing) {
                if chosen { Image(systemName: "checkmark.circle.fill").foregroundStyle(ring).padding(4) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(look.title).accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("look-choice-\(look.rawValue)")
    }
}
