import SwiftUI
import MailCompanionCore

/// Move to / Go to folder: type letters, see matching folders, Return takes the highlighted one.
struct MoveBox: View {
    enum Purpose { case move, goTo, rule }
    let purpose: Purpose
    @Environment(AppModel.self) private var model
    @State private var typed: String
    /// `startTyped` is for picture mode: the letters already typed when the box opens.
    init(purpose: Purpose, startTyped: String = "") { self.purpose = purpose; _typed = State(initialValue: startTyped) }
    @State private var highlight = 0
    @State private var everyone = false
    @FocusState private var focused: Bool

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
    private var hits: [FolderMatcher.Hit] {
        // Moving: the folders where this sender's mail usually goes come first, as "Suggested".
        let sender = purpose == .move ? model.selectedConversation?.messages.last(where: { m in !model.accounts.contains { $0.address.caseInsensitiveCompare(m.from.address) == .orderedSame } })?.from : nil
        let suggested = sender.map { SenderSuggestions.folderIDs(for: $0, in: model.store) } ?? []
        return FolderMatcher.hits(for: typed, in: folders, recent: model.settings.recentFolderIDs, suggested: suggested)
    }
    private var ordered: [FolderMatcher.Hit] { hits.filter(\.isSuggested) + hits.filter { !$0.isSuggested } }
    private var chosen: FolderMatcher.Hit? { ordered.indices.contains(highlight) ? ordered[highlight] : nil }
    private var verb: String { purpose == .move ? "Move to" : purpose == .rule ? "Always file in" : "Go to" }
    private var title: String {
        switch purpose {
        case .move: "Move to"
        case .goTo: "Go to folder"
        case .rule: "Always file \(model.filingSource?.from.display ?? "this sender") in"
        }
    }
    /// The domain checkbox: hidden when a rule for a whole domain is refused (shared mail providers, your own).
    private var domain: String? {
        guard purpose == .rule, let a = model.filingSource?.from.address.lowercased(), let at = a.lastIndex(of: "@") else { return nil }
        let d = String(a[a.index(after: at)...])
        return FilingRules.refusal(of: "@" + d, own: model.accounts.flatMap { [$0.address, $0.username] }) == nil ? d : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.bold()).foregroundStyle(Theme.folders).accessibilityIdentifier("move-title")
            if purpose == .rule, let a = model.filingSource?.from.address {
                Text("From now on, mail from \(a) goes there by itself each time this app checks for mail. It stays marked as not read.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("file-always-note")
            }
            TextField("Type letters of a folder", text: $typed)
                .textFieldStyle(.roundedBorder).focused($focused).accessibilityIdentifier("move-field")
                .onSubmit(take)
                .onKeyPress(.downArrow) { highlight = min(highlight + 1, max(0, ordered.count - 1)); return .handled }
                .onKeyPress(.upArrow) { highlight = max(highlight - 1, 0); return .handled }
                .onChange(of: typed) { highlight = 0 }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        let suggested = hits.filter(\.isSuggested), rest = hits.filter { !$0.isSuggested }
                        if !suggested.isEmpty { section("Suggested", suggested, offset: 0) }
                        if !rest.isEmpty { section("Matching", rest, offset: suggested.count) }
                        if hits.isEmpty { Text("No folder matches").font(.callout).foregroundStyle(.secondary).padding(4) }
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
                    .buttonStyle(.borderedProminent).tint(Theme.folders).keyboardShortcut(.defaultAction)
                    .disabled(chosen == nil).accessibilityIdentifier("move-confirm")
            }
        }
        .padding(12).frame(width: 380)
        .onAppear { focused = true }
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
    // A tiny local helper; main may swap it for FolderMatcher.pathLabel.
    private func path(_ f: MailFolder) -> String {
        ([model.account(f.accountID)?.name ?? ""] + f.parents).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func take() {
        guard let h = chosen else { return }
        switch purpose {
        case .move: model.move(model.actionMessages, to: h.folder)
        case .goTo: model.select(folderID: h.folder.id)
        case .rule: if let m = model.filingSource { model.makeFilingRule(for: m, in: h.folder, wholeDomain: everyone && domain != nil) }
        }
        model.sheet = nil
    }
}
