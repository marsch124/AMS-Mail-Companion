import SwiftUI
import MailCompanionCore

/// Look: seven colour looks and a few list settings. Works on a draft: nothing changes until Save.
struct LookPane: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    private struct Draft: Equatable { var look: AppLook; var previewLines: Int; var foldersHidden: Bool; var undoSeconds: Int; var perAccount: Bool; var accountLooks: [String: AppLook]; var designed: Bool; var photos: Bool }
    @State private var draft: Draft?

    private var saved: Draft {
        let s = model.settings
        return Draft(look: s.look, previewLines: s.previewLines, foldersHidden: s.foldersHidden, undoSeconds: s.undoSeconds, perAccount: s.lookPerAccount, accountLooks: s.accountLooks, designed: s.designedMail, photos: s.contactPhotos)
    }

    var body: some View {
        let d = Binding<Draft>(get: { draft ?? saved }, set: { draft = $0 })
        let current = d.wrappedValue
        VStack(spacing: 0) {
            Form {
                Section {
                    Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(0..<4, id: \.self) { row in
                            GridRow {
                                ForEach(0..<3, id: \.self) { col in
                                    let i = row * 3 + col
                                    if i < AppLook.allCases.count {
                                        let look = AppLook.allCases[i]
                                        tile(look, chosen: current.look == look) { d.wrappedValue.look = look }
                                    } else { Color.clear.frame(height: 1) }
                                }
                            }
                        }
                    }
                    Text("Changes the colours, cards and letters of the whole app. The signs keep their colour in every look: red Trash and danger, orange “check this”, green done, gold star, blue dot = not read.")
                        .font(.caption).foregroundStyle(.secondary)
                    Toggle("Each account its own look", isOn: d.perAccount).accessibilityIdentifier("look-per-account")
                    if current.perAccount {
                        ForEach(model.accounts) { a in
                            Picker(a.name, selection: Binding(
                                get: { d.wrappedValue.accountLooks[a.id] ?? LookRules.defaultLook(for: a.kind, otherwise: d.wrappedValue.look) },
                                set: { v in   // the look it would have anyway is not written down (Save stays as it was)
                                    let fallback = LookRules.defaultLook(for: a.kind, otherwise: d.wrappedValue.look)
                                    if v == fallback && saved.accountLooks[a.id] == nil { d.wrappedValue.accountLooks[a.id] = nil } else { d.wrappedValue.accountLooks[a.id] = v } })) {
                                ForEach(AppLook.allCases) { Text($0.title).tag($0) }
                            }
                            .accessibilityIdentifier("look-account-\(a.name)")
                        }
                    }
                    Text(current.perAccount ? "The window changes look when you look at another account's mail. The tile above is used when this is off."
                                            : "Off: the look above is used for every account.")
                        .font(.caption).foregroundStyle(.secondary)
                } header: { Text("Look").font(.headline).foregroundStyle(Theme.color(LookRules.palette(for: current.look).list)) }
                // 0.21: the list's own settings in their own part.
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
                } header: { Text("List").font(.headline).foregroundStyle(Theme.list) }
                Section {
                    Toggle("Show mail as designed", isOn: d.designed).accessibilityIdentifier("look-designed-mail")
                    Text("On: the mail looks as its sender made it, with pictures hidden until you press Load pictures. Off: plain words.")
                        .font(.caption).foregroundStyle(.secondary)
                    Toggle("Use photos from Contacts", isOn: d.photos).accessibilityIdentifier("look-contact-photos")
                    Text("On: the round picture is the sender's photo from your Contacts app when there is one. The app asks once. Nothing leaves this Mac.")
                        .font(.caption).foregroundStyle(.secondary)
                } header: { Text("Mail").font(.headline).foregroundStyle(Theme.conversation) }
            }
            .formStyle(.grouped)
            Divider()
            SettingsButtons(changed: current != saved, tint: Theme.color(LookRules.palette(for: current.look).list), cancel: { draft = nil }, save: {
                model.settings.look = current.look; model.settings.previewLines = current.previewLines
                model.settings.foldersHidden = current.foldersHidden; model.settings.undoSeconds = current.undoSeconds
                model.settings.designedMail = current.designed; model.settings.contactPhotos = current.photos; model.settings.lookPerAccount = current.perAccount; model.settings.accountLooks = current.accountLooks
                draft = nil
            }, idPrefix: "look")
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .onChange(of: saved) { old, new in if draft == nil || draft == old { draft = nil } }   // another device changed it
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-look")
    }

    /// One look as a tiny window: its three column colours as the background, its five colours as dots, its name in its own
    /// letters. All tiles are the same size.
    private func tile(_ look: AppLook, chosen: Bool, pick: @escaping () -> Void) -> some View {
        let p = LookRules.palette(for: look), dark = scheme == .dark
        let ring = Theme.color(p.list), page = LookRules.page(for: look)
        let design: Font.Design = { switch LookRules.letters(for: look) { case .standard: .default; case .rounded: .rounded; case .serif: .serif } }()
        return Button(action: pick) {
            VStack(spacing: 6) {
                HStack(spacing: 3) {
                    ForEach(Array(p.parts.enumerated()), id: \.offset) { _, c in Circle().fill(Color(hex: c.hex(dark: dark))).frame(width: 11, height: 11) }
                }
                Text(look.title).font(.callout).fontDesign(design).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 52, maxHeight: 52)
            .background {
                if let page {
                    HStack(spacing: 0) {
                        Color(hex: page.folders.hex(dark: dark)).frame(maxWidth: .infinity)
                        Color(hex: page.list.hex(dark: dark)).frame(maxWidth: .infinity)
                        Color(hex: page.conversation.hex(dark: dark)).frame(maxWidth: .infinity)
                    }.clipShape(RoundedRectangle(cornerRadius: LookRules.corner(for: look)))
                } else { RoundedRectangle(cornerRadius: LookRules.corner(for: look)).fill(.quaternary.opacity(0.5)) }
            }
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
