import SwiftUI
import MailCompanionCore

/// Move to / Go to folder: type letters, see matching folders, Return takes the highlighted one.
struct MoveBox: View {
    enum Purpose { case move, goTo, rule }
    let purpose: Purpose
    @Environment(AppModel.self) private var model
    @State private var typed: String
    /// `startTyped` is for picture mode: the letters already typed when the box opens.
    /// `startTyped` / `startSubject` are for picture mode: letters already typed, the "Subject has the words" choice already made.
    init(purpose: Purpose, startTyped: String = "", startSubject: Bool = false) { self.purpose = purpose; _typed = State(initialValue: startTyped); _bySubject = State(initialValue: startSubject) }
    @State private var highlight = 0
    @State private var everyone = false
    @State private var bySubject = false
    @State private var subjectWords = ""
    @State private var pool: [MailFolder] = []
    @State private var ordered: [FolderMatcher.Hit] = []      // computed once per change of the letters, at most 60
    @State private var suggested: [String] = []
    @FocusState private var focused: Bool

    private static let rowLimit = 60

    private var folders: [MailFolder] {
        switch purpose {
        case .goTo: return model.folders
        case .rule:
            let account = model.filingSource?.accountID
            return model.folders.filter { $0.accountID == account && FilingRules.isFilable($0) }
        case .move:
            let first = model.actionMessages.first
            return model.folders.filter { $0.accountID == first?.accountID && $0.id != first?.folderID }
        }
    }

    /// Once per change of the typed letters (and once on appear): never inside body.
    private func refresh() {
        let recent = model.settings.recentFolderIDs
        let all = FolderMatcher.hits(for: typed, in: pool, recent: recent, suggested: suggested)
        // Nothing typed: only the recent folders (and, for a move, the suggested ones) — never all of them.
        let shown = typed.trimmingCharacters(in: .whitespaces).isEmpty ? all.filter { $0.isSuggested || recent.contains($0.folder.id) } : all
        ordered = Array(shown.prefix(Self.rowLimit))
        highlight = 0
    }
    private func start() {
        pool = folders
        // Moving: the folders where this sender's mail usually goes come first, as "Suggested" (one database question, once).
        let sender = purpose == .move ? model.selectedConversation?.messages.last(where: { m in !model.accounts.contains { $0.address.caseInsensitiveCompare(m.from.address) == .orderedSame } })?.from : nil
        suggested = sender.map { model.foldersWhereSenderWent($0, among: pool) } ?? []
        if purpose == .rule, subjectWords.isEmpty { subjectWords = FilingRules.cleanSubject(model.filingSource?.subject ?? "") }
        refresh()
    }
    private var chosen: FolderMatcher.Hit? { ordered.indices.contains(highlight) ? ordered[highlight] : nil }
    private var subjectRefused: String? { purpose == .rule && bySubject ? FilingRules.subjectRefusal(subjectWords) : nil }
    private var verb: String { purpose == .move ? "Move to" : purpose == .rule ? "Always file in" : "Go to" }
    private var title: String {
        switch purpose {
        case .move: "Move to"
        case .goTo: "Go to folder"
        case .rule: bySubject ? "Always file mail with this subject in" : "Always file \(model.filingSource?.from.display ?? "this sender") in"
        }
    }
    /// The domain checkbox: hidden when a rule for a whole domain is refused (shared mail providers, your own).
    private var domain: String? {
        guard purpose == .rule, !bySubject, let a = model.filingSource?.from.address.lowercased(), let at = a.lastIndex(of: "@") else { return nil }
        let d = String(a[a.index(after: at)...])
        return FilingRules.refusal(of: "@" + d, own: model.accounts.flatMap { [$0.address, $0.username] }) == nil ? d : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.bold()).foregroundStyle(Theme.folders).accessibilityIdentifier("move-title")
            if purpose == .rule {
                Picker("", selection: $bySubject) {
                    Text("From \(model.filingSource?.from.display ?? "this sender")").tag(false)
                    Text("Subject has the words:").tag(true)
                }.pickerStyle(.radioGroup).labelsHidden().accessibilityIdentifier("file-kind")
                if bySubject {
                    TextField("Words of the subject", text: $subjectWords).textFieldStyle(.roundedBorder).accessibilityIdentifier("file-subject-words")
                    if let no = subjectRefused { Text(no).font(.caption).foregroundStyle(Theme.folders).accessibilityIdentifier("file-subject-refused") }
                }
                Text(bySubject ? "From now on, mail from anyone with these words in the subject goes there by itself each time this app checks for mail. It stays marked as not read."
                               : "From now on, mail from \(model.filingSource?.from.address ?? "this sender") goes there by itself each time this app checks for mail. It stays marked as not read.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("file-always-note")
            }
            TextField("Type letters of a folder", text: $typed)
                .textFieldStyle(.roundedBorder).focused($focused).accessibilityIdentifier("move-field")
                .onSubmit(take)
                .onKeyPress(.downArrow) { highlight = min(highlight + 1, max(0, ordered.count - 1)); return .handled }
                .onKeyPress(.upArrow) { highlight = max(highlight - 1, 0); return .handled }
                .onChange(of: typed) { refresh() }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        let sug = ordered.filter(\.isSuggested), rest = ordered.filter { !$0.isSuggested }
                        if !sug.isEmpty { section(typed.trimmingCharacters(in: .whitespaces).isEmpty ? "Where this sender's mail went before" : "Suggested", sug, offset: 0) }
                        if !rest.isEmpty { section(typed.trimmingCharacters(in: .whitespaces).isEmpty ? "Recent" : "Matching", rest, offset: sug.count) }
                        if ordered.isEmpty && !typed.isEmpty { Text("No folder matches").font(.callout).foregroundStyle(.secondary).padding(4) }
                        if typed.trimmingCharacters(in: .whitespaces).isEmpty {
                            Text("Type letters to find any of your \(pool.count.formatted()) folders").font(.callout).foregroundStyle(.secondary).padding(4)
                                .accessibilityIdentifier("move-type-hint")
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: highlight) { proxy.scrollTo(highlight) }
            }.frame(height: 220)
            if let d = domain {
                Toggle("Everyone at \(d)", isOn: $everyone).toggleStyle(.checkbox).controlSize(.small)
                    .accessibilityIdentifier("file-everyone")
            }
            HStack {
                Button("Cancel") { model.sheet = nil }.keyboardShortcut(.cancelAction).accessibilityIdentifier("move-cancel")
                Spacer()
                Button { take() } label: { Text(chosen.map { "\(verb) \($0.folder.name)" } ?? verb) }
                    .buttonStyle(FilledButtonStyle(color: Theme.folders)).keyboardShortcut(.defaultAction)
                    .disabled(chosen == nil || subjectRefused != nil || (purpose == .rule && bySubject && subjectWords.trimmingCharacters(in: .whitespaces).isEmpty))
                    .accessibilityIdentifier("move-confirm")
            }
        }
        .padding(12).frame(width: 380)
        .onAppear { focused = true; start() }
    }

    private func section(_ title: String, _ list: [FolderMatcher.Hit], offset: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption.bold()).foregroundStyle(.secondary).padding(.vertical, 2)
            ForEach(Array(list.enumerated()), id: \.element.id) { i, h in
                let n = offset + i
                Button { highlight = n; take() } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(styled(h)).font(.body)
                        Text(path(h.folder)).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 2).padding(.horizontal, 6)
                    .background(RoundedRectangle(cornerRadius: 5).fill(n == highlight ? Theme.folders.opacity(0.2) : .clear))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).id(n).accessibilityIdentifier("move-row-\(h.folder.name)")
            }
        }
    }

    private func styled(_ h: FolderMatcher.Hit) -> AttributedString {
        var a = AttributedString(h.folder.name)
        for r in h.matched {
            if let lo = AttributedString.Index(r.lowerBound, within: a), let hi = AttributedString.Index(r.upperBound, within: a) {
                a[lo..<hi].foregroundColor = Theme.folders; a[lo..<hi].inlinePresentationIntent = .stronglyEmphasized
            }
        }
        return a
    }
    /// The whole path, the folder itself last: "iCloud · 03 Home · 02 IT · SW".
    private func path(_ f: MailFolder) -> String { FolderMatcher.fullPathLabel(f, accountName: model.account(f.accountID)?.name ?? "") }

    private func take() {
        guard let h = chosen else { return }
        switch purpose {
        case .move: model.move(model.actionMessages, to: h.folder)
        case .goTo: model.select(folderID: h.folder.id)
        case .rule:
            if bySubject { model.makeSubjectRule(words: subjectWords, in: h.folder) }
            else if let m = model.filingSource { model.makeFilingRule(for: m, in: h.folder, wholeDomain: everyone && domain != nil) }
        }
        model.sheet = nil
    }
}
