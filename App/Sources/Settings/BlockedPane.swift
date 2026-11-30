import SwiftUI
import MailCompanionCore

/// Settings › Blocked: senders whose mail goes straight to Junk. Works on a draft; Save writes it.
struct BlockedPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: [String] = []
    @State private var field = ""
    @State private var wrong = false

    private var changed: Bool { draft != model.settings.blockedSenders }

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
            if wrong { Text("That is not an address or a domain.").font(.caption).foregroundStyle(Theme.conversation) }
            HStack {
                Spacer()
                Button("Cancel") { draft = model.settings.blockedSenders; field = ""; wrong = false }
                    .keyboardShortcut(.cancelAction).disabled(!changed).accessibilityIdentifier("blocked-cancel")
                Button("Save") {
                    model.settings.blockedSenders = draft
                    Task { await model.applyBlocks() }
                }
                .buttonStyle(.borderedProminent).tint(Theme.list).keyboardShortcut(.defaultAction)
                .disabled(!changed).accessibilityIdentifier("blocked-save")
            }
        }
        .padding(12)
        .onAppear { draft = model.settings.blockedSenders }
        .onChange(of: model.settings.blockedSenders) { old, new in if draft == old { draft = new } }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-blocked")
    }

    private func add() {
        let next = BlockRules.adding(field, to: draft)
        if BlockRules.normalise(field) == nil { wrong = true; return }
        wrong = false; draft = next; field = ""
    }
}
