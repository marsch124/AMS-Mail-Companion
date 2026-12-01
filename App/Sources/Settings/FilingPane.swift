import SwiftUI
import MailCompanionCore

/// Settings › Filing: mail from a sender goes to a folder by itself. Works on a draft; Save writes it.
struct FilingPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: [FilingRule] = []
    @State private var start: [FilingRule] = []          // the list as it was when the draft began
    @State private var sender = ""
    @State private var subject = ""
    @State private var typed = ""
    @State private var picked: MailFolder?
    @State private var why = ""

    /// Half-typed words count too: Done (and Return / Escape) must never throw them away unasked.
    private var changed: Bool { draft != model.settings.filingRules || !sender.isEmpty || !subject.isEmpty || !typed.isEmpty }
    private var own: [String] { model.accounts.flatMap { [$0.address, $0.username] } }
    private var hits: [FolderMatcher.Hit] {
        guard picked == nil, !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        return Array(FolderMatcher.hits(for: typed, in: model.folders.filter(FilingRules.isFilable), recent: model.settings.recentFolderIDs).prefix(5))
    }
    private var keyLabel: String { model.settings.key(for: .fileSenderAlways)?.label ?? "⇧M" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Filing").font(.title3.bold()).foregroundStyle(Theme.folders)
            Text("Mail from these senders goes to its folder by itself each time this app checks for mail. It stays marked as not read.")
                .font(.caption).foregroundStyle(.secondary)
            if draft.isEmpty {
                Text("No filing rules yet. Open a mail and press \(keyLabel), or add one here.").font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8).accessibilityIdentifier("filing-empty")
            }
            List {
                ForEach(draft) { rule in row(rule) }
            }
            .listStyle(.inset).frame(minHeight: 120).accessibilityIdentifier("filing-list")
            HStack(spacing: 8) {
                TextField("Address or @domain (empty: anyone)", text: $sender).textFieldStyle(.roundedBorder).accessibilityIdentifier("filing-sender")
                TextField("Subject has (optional)", text: $subject).textFieldStyle(.roundedBorder).accessibilityIdentifier("filing-subject")
            }
            HStack(spacing: 8) {
                TextField("Type letters of a folder", text: $typed).textFieldStyle(.roundedBorder).accessibilityIdentifier("filing-folder-field")
                    .onChange(of: typed) { if let p = picked, p.name != typed { picked = nil } }
                Button { add() } label: { Label("Add", systemImage: "plus") }
                    .buttonStyle(.borderedProminent).tint(Theme.folders)
                    .disabled((sender.trimmingCharacters(in: .whitespaces).isEmpty && subject.trimmingCharacters(in: .whitespaces).isEmpty) || picked == nil)
                    .accessibilityIdentifier("filing-add")
            }
            if !hits.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(hits) { h in
                        Button { picked = h.folder; typed = h.folder.name } label: {
                            HStack(spacing: 6) {
                                Text(h.folder.name).font(.body)
                                Text(FolderMatcher.pathLabel(h.folder, accountName: model.account(h.folder.accountID)?.name ?? ""))
                                    .font(.caption).foregroundStyle(.secondary)
                                Spacer()
                            }.padding(.vertical, 2).padding(.horizontal, 6).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("filing-hit-\(h.folder.name)")
                    }
                }
            }
            if let p = picked {
                Text("Goes to \(p.name) · \(model.account(p.accountID)?.name ?? "")").font(.caption).foregroundStyle(Theme.folders)
                    .accessibilityIdentifier("filing-picked")
            }
            if !why.isEmpty { Text(why).font(.caption).foregroundStyle(Theme.folders).accessibilityIdentifier("filing-refused") }
            SettingsButtons(changed: changed, tint: Theme.folders, cancel: {
                draft = model.settings.filingRules; start = draft; clearFields()
            }, save: {
                // Only what was added or removed here is applied, so a rule made meanwhile with the key is kept.
                var now = model.settings.filingRules.filter { r in draft.contains { $0.id == r.id } || !start.contains { $0.id == r.id } }
                for r in draft where !now.contains(where: { $0.id == r.id }) { now.append(r) }
                model.settings.filingRules = now; draft = now; start = now
                Task { if let l = await model.applyFiling() { model.status = l } }
            }, idPrefix: "filing")
        }
        .padding(12)
        .onAppear { draft = model.settings.filingRules; start = draft }
        .onChange(of: model.settings.filingRules) { old, new in if draft == old { draft = new; start = new } }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-filing")
    }

    private func row(_ rule: FilingRule) -> some View {
        let folder = model.folders.first { $0.id == rule.folderID }
        let accountID = folder?.accountID ?? String(rule.folderID.split(separator: "|", maxSplits: 1).first ?? "")
        let account = model.account(accountID)?.name ?? ""
        return HStack(spacing: 8) {
            Image(systemName: rule.sender.isEmpty ? "text.bubble" : rule.sender.hasPrefix("@") ? "building.2" : "person.crop.circle").foregroundStyle(Theme.folders)
            VStack(alignment: .leading, spacing: 0) {
                let s = rule.subjectContains?.trimmingCharacters(in: .whitespaces) ?? ""
                if rule.sender.isEmpty {
                    Text("Any sender · subject has “\(s)”").font(.body)
                } else {
                    Text(FilingRules.title(of: rule)).font(.body)
                    if !s.isEmpty { Text("subject has “\(s)”").font(.caption).foregroundStyle(.secondary) }
                }
            }
            // The folder stands right beside its sender: the two belong together.
            if let folder {
                Text("→ \(folder.name)").font(.body.weight(.semibold)).foregroundStyle(Theme.folders)
                if !account.isEmpty { Text(account).font(.caption).foregroundStyle(.secondary) }
            } else {
                Text("→ folder is gone").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Remove") { draft = FilingRules.removing(rule, from: draft) }
                .controlSize(.small).accessibilityIdentifier("filing-remove-\(rule.id)")
        }
    }

    private func add() {
        let words = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        var entry = ""
        if sender.trimmingCharacters(in: .whitespaces).isEmpty {
            if let no = FilingRules.subjectRefusal(words) { why = no; return }          // anyone: the subject words must say enough
        } else {
            guard let e = BlockRules.normalise(sender) else { why = "That is not an address or a domain."; return }
            if let no = FilingRules.refusal(of: e, own: own) { why = no; return }
            entry = e
        }
        guard let f = picked else { return }
        draft = FilingRules.adding(FilingRule(sender: entry, subjectContains: words.isEmpty ? nil : words, folderID: f.id), to: draft)
        clearFields()
    }

    private func clearFields() { sender = ""; subject = ""; typed = ""; picked = nil; why = "" }
}
