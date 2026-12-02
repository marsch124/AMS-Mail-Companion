import SwiftUI
import MailCompanionCore

/// Settings › Filing: mail that fits a rule goes to a folder by itself. Removing works on a draft (Cancel / Save);
/// 0.9: "New rule" and "Edit" open the rule editor, whose own Save writes the rule straight away.
struct FilingPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: [FilingRule] = []
    @State private var start: [FilingRule] = []          // the list as it was when the draft began
    @State private var editing: RuleEditTarget?
    var showEditor: FilingRule? = nil                      // picture mode only: the editor drawn on its own

    private var changed: Bool { draft != model.settings.filingRules }
    private var keyLabel: String { model.settings.key(for: .fileSenderAlways)?.label ?? "⇧M" }

    var body: some View {
        if let r = showEditor {
            RuleEditor(rule: r, isNew: false) { _ in } cancel: {}
        } else {
            page
        }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Filing").font(.title3.bold()).foregroundStyle(Theme.folders)
                Spacer()
                Button { editing = RuleEditTarget(rule: nil) } label: { Label("New rule", systemImage: "plus") }
                    .buttonStyle(FilledButtonStyle(color: Theme.folders)).accessibilityIdentifier("filing-new")
            }
            Text("Mail that fits a rule goes to its folder by itself each time this app checks for mail. It stays marked as not read.")
                .font(.caption).foregroundStyle(.secondary)
            if draft.isEmpty {
                Text("No filing rules yet. Press New rule, or open a mail and press \(keyLabel).").font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8).accessibilityIdentifier("filing-empty")
            }
            List {
                ForEach(draft) { rule in row(rule) }
            }
            .listStyle(.inset).frame(minHeight: 120).accessibilityIdentifier("filing-list")
            SettingsButtons(changed: changed, tint: Theme.folders, cancel: {
                draft = model.settings.filingRules; start = draft
            }, save: {
                // Only what was removed here is applied, so a rule made meanwhile with the key is kept.
                let now = model.settings.filingRules.filter { r in draft.contains { $0.id == r.id } || !start.contains { $0.id == r.id } }
                model.saveFilingRules(now); draft = now; start = now
            }, idPrefix: "filing")
        }
        .padding(12)
        .onAppear { draft = model.settings.filingRules; start = draft }
        .onChange(of: model.settings.filingRules) { old, new in if draft == old { draft = new; start = new } }
        .sheet(item: $editing) { target in
            RuleEditor(rule: target.rule, isNew: target.rule == nil) { rule in
                model.saveFilingRules(FilingRules.adding(rule, to: model.settings.filingRules))
                draft = FilingRules.adding(rule, to: draft); start = FilingRules.adding(rule, to: start)
                editing = nil
            } cancel: { editing = nil }
            .environment(model)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-filing")
    }

    private func row(_ rule: FilingRule) -> some View {
        let folder = model.folders.first { $0.id == rule.folderID }
        let accountID = folder?.accountID ?? String(rule.folderID.split(separator: "|", maxSplits: 1).first ?? "")
        let account = model.account(accountID)?.name ?? ""
        return HStack(spacing: 8) {
            Image(systemName: RuleEditor.icon(rule.lines.first?.field ?? .from)).foregroundStyle(Theme.folders)
            Text(FilingRules.summary(of: rule)).font(.body).lineLimit(2)
            // The folder stands right beside its rule: the two belong together.
            if let folder {
                Text("→ \(folder.name)").font(.body.weight(.semibold)).foregroundStyle(Theme.folders)
                if !account.isEmpty { Text(account).font(.caption).foregroundStyle(.secondary) }
            } else {
                Text("→ folder is gone").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { editing = RuleEditTarget(rule: rule) } label: { Label("Edit", systemImage: "pencil").frame(width: 70) }
                .controlSize(.small).accessibilityIdentifier("filing-edit-\(rule.id)")
            Button { draft = FilingRules.removing(rule, from: draft) } label: { Label("Remove", systemImage: "minus.circle").frame(width: 70) }
                .controlSize(.small).accessibilityIdentifier("filing-remove-\(rule.id)")
        }
    }
}

struct RuleEditTarget: Identifiable {
    let id = UUID()
    let rule: FilingRule?
}

/// 0.9: the rule editor — "When a mail fits all/any of these lines", lines of From / To or Cc / Subject / Mail text, the folder.
struct RuleEditor: View {
    @Environment(AppModel.self) private var model
    let original: FilingRule?
    let isNew: Bool
    let save: (FilingRule) -> Void
    let cancel: () -> Void
    @State private var match: RuleMatch
    @State private var lines: [RuleCondition]
    @State private var typed = ""
    @State private var picked: MailFolder?

    init(rule: FilingRule?, isNew: Bool, save: @escaping (FilingRule) -> Void, cancel: @escaping () -> Void) {
        original = rule; self.isNew = isNew; self.save = save; self.cancel = cancel
        _match = State(initialValue: rule?.effectiveMatch ?? .all)
        let l = rule?.lines ?? []
        _lines = State(initialValue: l.isEmpty ? [RuleCondition(field: .from, words: "")] : l.map { RuleCondition(field: $0.field, words: $0.words) })
    }

    static func icon(_ f: RuleField) -> String {
        switch f { case .from: "person.crop.circle"; case .to: "person.2"; case .subject: "text.bubble"; case .body: "doc.text" }
    }
    private func placeholder(_ f: RuleField) -> String {
        switch f {
        case .from: "anna@example.com, @shop.example or a name"
        case .to: "an address, @domain or a name"
        case .subject: "words in the subject"
        case .body: "words in the mail text"
        }
    }
    private var own: [String] { model.accounts.flatMap { [$0.address, $0.username] } }
    private var hits: [FolderMatcher.Hit] {
        guard picked == nil, !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        return Array(FolderMatcher.hits(for: typed, in: model.folders.filter(FilingRules.isFilable), recent: model.settings.recentFolderIDs).prefix(5))
    }
    private var kept: [RuleCondition] { lines.filter { !$0.choices.isEmpty } }
    private var refusal: String? { FilingRules.ruleRefusal(FilingRule(match: match, conditions: kept, folderID: ""), own: own) }
    private var rule: FilingRule? {
        guard let f = picked, refusal == nil else { return nil }
        return FilingRule(id: original?.id ?? UUID().uuidString, match: match, conditions: kept, folderID: f.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(isNew ? "New rule" : "Edit rule").font(.title3.bold()).foregroundStyle(Theme.folders)
            HStack(spacing: 6) {
                Text("When a mail fits")
                Picker("", selection: $match) {
                    Text("all").tag(RuleMatch.all); Text("any").tag(RuleMatch.any)
                }.labelsHidden().fixedSize().accessibilityIdentifier("rule-match")
                Text(match == .all ? "of these lines (and):" : "of these lines (or):")
            }
            ForEach($lines) { $line in
                HStack(spacing: 6) {
                    Picker("", selection: $line.field) {
                        ForEach(RuleField.allCases) { f in Label(f.title, systemImage: Self.icon(f)).tag(f) }
                    }.labelsHidden().frame(width: 130).accessibilityIdentifier("rule-field-\(line.id)")
                    Text("has").foregroundStyle(.secondary)
                    TextField(placeholder(line.field), text: $line.words).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("rule-words-\(line.id)")
                    Button { lines.removeAll { $0.id == line.id } } label: { Label("Remove line", systemImage: "minus.circle") }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).help("Remove this line")
                        .disabled(lines.count < 2).accessibilityIdentifier("rule-remove-\(line.id)")
                }
            }
            HStack(spacing: 8) {
                Button { lines.append(RuleCondition(field: .subject, words: "")) } label: { Label("Add line", systemImage: "plus") }
                    .accessibilityIdentifier("rule-add-line")
                Text("Several choices in one line? Separate them with commas — any one is enough.").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(spacing: 6) {
                Text("Move to").foregroundStyle(Theme.folders)
                TextField("Type letters of a folder", text: $typed).textFieldStyle(.roundedBorder).accessibilityIdentifier("rule-folder-field")
                    .onChange(of: typed) { if let p = picked, p.name != typed { picked = nil } }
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
                        }.buttonStyle(.plain).accessibilityIdentifier("rule-hit-\(h.folder.name)")
                    }
                }
            }
            if let p = picked {
                Text("Goes to \(p.name) · \(model.account(p.accountID)?.name ?? "")").font(.caption).foregroundStyle(Theme.folders)
                    .accessibilityIdentifier("rule-picked")
            }
            if lines.contains(where: { $0.field == .body }) {
                Text("Mail text lines: the app first fetches the text of Inbox mail, so older mail may follow one check later.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let no = refusal, !kept.isEmpty {
                Text(no).font(.caption).foregroundStyle(Theme.folders).accessibilityIdentifier("rule-refused")
            }
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel", action: cancel).keyboardShortcut(.cancelAction).accessibilityIdentifier("rule-cancel")
                Button("Save") { if let r = rule { save(r) } }
                    .buttonStyle(FilledButtonStyle(color: Theme.folders)).keyboardShortcut(.defaultAction)
                    .disabled(rule == nil).accessibilityIdentifier("rule-save")
            }
        }
        .padding(14).frame(width: 600)
        .onAppear {
            if let o = original, picked == nil, let f = model.folders.first(where: { $0.id == o.folderID }) { picked = f; typed = f.name }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("rule-editor")
    }
}
