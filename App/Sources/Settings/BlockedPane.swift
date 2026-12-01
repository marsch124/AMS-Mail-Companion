import SwiftUI
import MailCompanionCore

/// Settings › Blocked: senders whose mail goes straight to Junk. Works on a draft; Save writes it.
struct BlockedPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: [String] = []
    @State private var field = ""
    @State private var wrong = false
    @State private var why = ""
    @State private var start: [String] = []          // the list as it was when the draft began
    @State private var seeded = false

    /// Half-typed words count too: Done (and Return / Escape) must never throw them away unasked.
    private var changed: Bool { draft != model.settings.blockedSenders || !field.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Mail from a blocked sender goes to Junk, never to the Inbox, and nothing is deleted.")
                .font(.caption).foregroundStyle(.secondary)
            if draft.isEmpty {
                Text("Nobody is blocked. Press B on a mail to block its sender.").font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8).accessibilityIdentifier("blocked-empty")
            }
            List {
                ForEach(draft, id: \.self) { entry in
                    HStack(spacing: 8) {
                        Image(systemName: entry.hasPrefix("@") ? "building.2" : "person.crop.circle.badge.xmark").foregroundStyle(Theme.conversation)
                        Text(BlockRules.title(of: entry)).font(.body)
                        Spacer()
                        Button("Remove") { draft = BlockRules.removing(entry, from: draft) }
                            .controlSize(.small).accessibilityIdentifier("blocked-remove-\(entry)")
                    }
                }
            }
            .listStyle(.inset).frame(minHeight: 120).accessibilityIdentifier("blocked-list")
            HStack(spacing: 8) {
                TextField("name@example.com or @example.com", text: $field).textFieldStyle(.roundedBorder)
                    .onSubmit(add).accessibilityIdentifier("blocked-field")
                Button { add() } label: { Label("Block an address or @domain", systemImage: "plus") }
                    .buttonStyle(.borderedProminent).tint(Theme.conversation).disabled(field.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("blocked-add")
            }
            if !why.isEmpty { Text(why).font(.caption).foregroundStyle(Theme.conversation).accessibilityIdentifier("blocked-refused") }
            if wrong { Text("That is not an address or a domain.").font(.caption).foregroundStyle(Theme.conversation) }
            HStack {
                Spacer()
                SettingsButtons(changed: changed, cancel: { draft = model.settings.blockedSenders; start = draft; field = ""; wrong = false; why = "" }, save: {
                    // Only what was added or removed here is applied, so a block made meanwhile with the key B is kept.
                    var now = model.settings.blockedSenders.filter { draft.contains($0) || !start.contains($0) }
                    for e in draft where !now.contains(e) { now.append(e) }
                    model.settings.blockedSenders = now; draft = now; start = now
                    Task { await model.applyBlocks() }
                }, idPrefix: "blocked").fixedSize()
            }
        }
        .padding(12)
        .onAppear { if !seeded { draft = model.settings.blockedSenders; start = draft; seeded = true } }   // a visit to another tab keeps unsaved changes
        .onChange(of: model.settings.blockedSenders) { old, new in if draft == old { draft = new; start = new } }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-blocked")
    }

    private func add() {
        let next = BlockRules.adding(field, to: draft)
        guard let entry = BlockRules.normalise(field) else { wrong = true; why = ""; return }
        if let no = BlockRules.refusal(of: entry, own: model.accounts.flatMap({ [$0.address, $0.username] })) { wrong = false; why = no; return }
        why = ""
        wrong = false; draft = next; field = ""
    }
}
