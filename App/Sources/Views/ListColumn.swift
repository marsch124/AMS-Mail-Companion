import SwiftUI
import MailCompanionCore

enum MailTime {
    /// Today: 14:05; this week: Mon; older: the date.
    static func short(_ d: Date, now: Date = Date()) -> String {
        let cal = Calendar.current
        if cal.isDate(d, inSameDayAs: now) { return d.formatted(date: .omitted, time: .shortened) }
        if let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: now)).day, days < 7 { return d.formatted(.dateTime.weekday(.abbreviated)) }
        return d.formatted(date: .abbreviated, time: .omitted)
    }
}

/// Matched words in bold, in the search colour.
func highlightedText(_ text: String, words: [String]) -> AttributedString {
    var a = AttributedString(text)
    for w in words where !w.isEmpty {
        var from = text.startIndex
        while let r = text.range(of: w, options: [.caseInsensitive, .diacriticInsensitive], range: from..<text.endIndex) {
            if let lo = AttributedString.Index(r.lowerBound, within: a), let hi = AttributedString.Index(r.upperBound, within: a) {
                a[lo..<hi].foregroundColor = Theme.search; a[lo..<hi].inlinePresentationIntent = .stronglyEmphasized
            }
            from = r.upperBound
        }
    }
    return a
}

/// The mail list (blue): search on top, one row per conversation, Write at the bottom.
struct ListColumn: View {
    @Environment(AppModel.self) private var model
    @FocusState private var searchFocus: Bool
    @State private var fromOpen = false
    @State private var fromText = ""
    @State private var folderOpen = false

    private var shown: [Conversation] { model.shownConversations }
    private var words: [String] { model.searchText.split(separator: " ").map(String.init).filter { !$0.contains(":") } }

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.search)
                    TextField(ListRules.placeholder(field: model.settings.searchField, folderName: model.settings.searchPlace == .thisFolder ? model.shownFolderName : nil), text: $model.searchText).textFieldStyle(.plain).focused($searchFocus)
                        .accessibilityIdentifier("search-field")
                        .onSubmit { model.understandSearch() }
                    if !model.searchText.isEmpty {
                        Button { model.searchText = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).foregroundStyle(.secondary).help("Clear the search")
                            .accessibilityLabel("Clear the search").accessibilityIdentifier("search-clear")
                    }
                    SearchInMenu()
                }
                .padding(6).background(RoundedRectangle(cornerRadius: Theme.searchCorner).fill(Theme.searchFill))
                // A whole sentence typed: its own line under the field, so the sentence itself stays readable.
                if model.canUnderstandSearch {
                    VStack(alignment: .leading, spacing: 3) {
                        Button { model.understandSearch() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "text.magnifyingglass"); Text("Read my sentence")
                                Text("↩").font(.caption.monospaced())
                                    .padding(.horizontal, 4).padding(.vertical, 1)
                                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.6)))
                            }
                        }
                        .buttonStyle(FilledButtonStyle(color: Theme.search)).controlSize(.small)
                        .help("Picks out who, when and which words from your sentence — on this Mac only")
                        .accessibilityIdentifier("sentence-understand")
                        Text("Press ↩ and I pick out who, when and which words from your sentence — like “the invoice from Anna last spring”.")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("sentence-explain")
                    }
                }
                if model.isSearching && model.personFilter == nil { filters }
                if let line = model.sentenceLine {
                    sentenceRow(line)
                    sentenceBack()
                    Text("Searches the sentence word by word, without the filters").font(.caption).foregroundStyle(.secondary)
                }
                if let p = model.personFilter {
                    HStack {
                        Text("Everything with \(p.display)").font(.callout.bold()).foregroundStyle(Theme.list)
                        Spacer()
                        Button("Back") { model.personFilter = nil; model.reload() }.controlSize(.small).accessibilityIdentifier("person-back")
                    }
                }
                if model.isSearching {
                    Text(resultsLine).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("results-line")
                    ServerSearchRow()
                }
            }.padding(8)
            SortBar()
            Divider()
            if let empty = model.emptyListLine {
                VStack(spacing: 6) {
                    Text(empty).foregroundStyle(.secondary).accessibilityIdentifier("list-empty")
                    if model.emptyBecauseUnreadOnly { Button("Show all") { model.settings.unreadOnly = false }.buttonStyle(.borderedProminent).tint(Theme.list).accessibilityIdentifier("list-show-all") }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // 0.8: ⌘-click / ⇧-click / ⌘A choose several; one click is the usual open mail.
                List(selection: Binding(
                    get: { model.choosingSeveral ? model.chosenIDs : Set([model.selectedConversationID].compactMap { $0 }) },
                    set: { ids in
                        if ids.count > 1 { model.chosenIDs = ids }
                        else if let id = ids.first { model.select(conversationID: id) }
                        else { model.chosenIDs = [] }
                    })) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { n, c in
                        ConversationRow(conversation: c, words: words).tag(c.id)
                            .accessibilityIdentifier("conversation-row-\(n)")
                            .draggable(MailDrag(ids: dragIDs(c)))
                            .mailSwipes(c)
                            .contextMenu { rowMenu(c) }
                    }
                }
                .listStyle(.inset).accessibilityIdentifier("conversation-list").trashQuestion()
            }
            Divider()
            HStack {
                Button { model.perform(.newMail) } label: { HStack(spacing: 4) { Image(systemName: MailAction.newMail.symbol); Text("Write"); KeyHint(action: .newMail) } }
                    .buttonStyle(FilledButtonStyle(color: Theme.list)).disabled(!model.canPerform(.newMail)).accessibilityIdentifier("write-button")
                Spacer()
            }.padding(8)
        }
        .onChange(of: model.searchFocused) { _, v in if v { searchFocus = true; model.searchFocused = false } }
        .onChange(of: searchFocus) { _, v in if v { SentenceReader.prewarm() } }
        .onChange(of: model.isSearching) { _, v in
            if !v { model.sentenceTyped = nil; model.sentenceLine = nil; model.sentenceBusy = false }   // search cleared: the sentence goes too
        }
    }

    /// "Looking for: …" under the filter buttons, with the way back.
    private func sentenceRow(_ line: String) -> some View {
        HStack(spacing: 6) {
            (Text("Looking for:").bold().foregroundStyle(Theme.search)
                + Text(line.replacingOccurrences(of: "Looking for:", with: "").replacingOccurrences(of: "Understood:", with: "")))
                .font(.callout).accessibilityIdentifier("sentence-line")
            if model.sentenceBusy {
                ProgressView().controlSize(.small)
                Text("reading…").font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("sentence-busy")
            }
            Spacer(minLength: 0)
        }
    }

    private func sentenceBack() -> some View {
        Button("Search my exact words instead") { model.forgetSentence() }
            .controlSize(.small).tint(Theme.search).help("Searches the sentence word by word, without the filters")
            .accessibilityIdentifier("sentence-back")
    }

    private var resultsLine: String {
        let n = model.conversations.count
        var s = "\(n) result\(n == 1 ? "" : "s")"
        if let d = try? model.store.oldestDate() { s += " · searched back to " + d.formatted(.dateTime.month(.wide).year()) }
        return s
    }

    private var filters: some View {
        FlowLayout(spacing: 4) {
            Button(model.searchFilters.from.map { "From: \($0)" } ?? "From…") { fromText = model.searchFilters.from ?? ""; fromOpen = true }
                .popover(isPresented: $fromOpen) {
                    TextField("Name or address", text: $fromText).textFieldStyle(.roundedBorder).frame(width: 200).padding(8)
                        .onSubmit { model.searchFilters.from = fromText.isEmpty ? nil : fromText; model.reload(); fromOpen = false }
                }.accessibilityIdentifier("filter-from")
            Menu("Date…") {
                dateItem("Any time", nil)
                dateItem("Last week", .day, 7); dateItem("Last month", .month, 1); dateItem("Last year", .year, 1)
            }.fixedSize().accessibilityIdentifier("filter-date")
            Toggle("Has file", isOn: Binding(get: { model.searchFilters.hasAttachment }, set: { model.searchFilters.hasAttachment = $0; model.reload() }))
                .toggleStyle(.button).accessibilityIdentifier("filter-has-file")
            Menu(model.searchFilters.accountID.flatMap { model.account($0)?.name } ?? "All accounts") {
                Button { setAccount(nil) } label: { Text("All accounts") }
                ForEach(model.accounts) { a in Button { setAccount(a.id) } label: { Text(a.name) } }
            }.fixedSize().help("Search one mail service only").accessibilityIdentifier("filter-account")
            Button(folderTitle) { folderOpen = true }
                .popover(isPresented: $folderOpen) { SearchFolderPicker(done: { folderOpen = false }) }
                .help("Search one folder only").accessibilityIdentifier("filter-folder")
        }.controlSize(.small).tint(Theme.search)
    }

    private var folderTitle: String {
        guard let id = model.searchFilters.folderID else { return "In folder…" }
        return "In: " + (model.folders.first { $0.id == id }?.name ?? "folder")
    }

    private func setAccount(_ id: String?) {
        var f = model.searchFilters
        f.accountID = id
        // A folder of the other account no longer fits.
        if let fid = f.folderID, let id, model.folders.first(where: { $0.id == fid })?.accountID != id { f.folderID = nil }
        model.searchFilters = f
        model.reload()      // AppModel.reload() must pass accountID on to the store (see "Needs on main")
    }

    private func dateItem(_ title: String, _ unit: Calendar.Component? = nil, _ n: Int = 0) -> some View {
        Button(title) {
            model.searchFilters.after = unit.flatMap { Calendar.current.date(byAdding: $0, value: -n, to: Date()) }
            model.reload()
        }
    }

    /// The mails of this conversation in the shown folder (what Move acts on); all chosen ones when this row is one of them.
    private func dragIDs(_ c: Conversation) -> [String] {
        if model.choosingSeveral, model.chosenIDs.contains(c.id) { return model.actionMessages.map(\.id) }
        return model.messagesHere(c).map(\.id)
    }

    /// Right-click on a row: the same three as the swipe (on all chosen when the row is one of them).
    @ViewBuilder private func rowMenu(_ c: Conversation) -> some View {
        let several = model.choosingSeveral && model.chosenIDs.contains(c.id)
        let n = several ? model.chosenIDs.count : 1
        Button { several ? model.perform(.putAway) : model.act(.putAway, on: c) } label: { Label(n > 1 ? "Archive \(n) mails" : "Archive", systemImage: MailAction.putAway.symbol) }
        Button { several ? model.perform(.trash) : model.act(.trash, on: c) } label: { Label(n > 1 ? "Move \(n) mails to Trash" : "Move to Trash", systemImage: MailAction.trash.symbol) }
        Divider()
        if !several {   // 0.23: the link of this row's newest mail, without opening it
            Button { model.copyLink(of: c) } label: { Label(MenuWords.line(.copyLink, model.settings), systemImage: MailAction.copyLink.symbol) }
                .accessibilityIdentifier("row-copy-link")
            Button { model.sendToSubscriptions(c) } label: { Label(MenuWords.line(.sendToSubscriptions, model.settings), systemImage: MailAction.sendToSubscriptions.symbol) }
                .accessibilityIdentifier("row-send-to-subscriptions")   // 0.24
        }
        if !several, let p = c.newest?.from {
            Button { SenderPictures.shared.choose(for: p) } label: { Label("Choose own picture for \(p.display)…", systemImage: "person.crop.circle.badge.plus") }
            if SenderPictures.shared.has(p.address) {
                Button { SenderPictures.shared.remove(p.address) } label: { Label("Back to the automatic picture", systemImage: "person.crop.circle.badge.minus") }
            }
            Divider()
        }
        let targets = several ? model.chosenConversations : [c]
        Button { model.setRead(true, conversations: targets) } label: { Label("Mark read", systemImage: "envelope.open") }
        Button { model.setRead(false, conversations: targets) } label: { Label("Mark not read", systemImage: MailAction.markUnread.symbol) }
    }
}

private struct ConversationRow: View {
    @Environment(AppModel.self) private var model
    let conversation: Conversation
    let words: [String]
    /// The grey line: the preview the server gave, else the first new words of the fetched text, on one line.
    private func previewText(_ m: MailMessage?) -> String? {
        guard let m else { return nil }
        if !m.preview.isEmpty { return PreviewRules.line(m.preview) }   // 0.8.1: without web addresses
        guard let b = model.bodies[m.id] else { return nil }
        return PreviewRules.line(QuoteFolder.split(b.text).fresh)
    }
    var body: some View {
        let c = conversation, last = c.newest
        // 0.21: the dot means "not read" only (one blue, none when read); the account is a small tag with its name.
        let account = last.flatMap { model.account($0.accountID) }
        let showAccount = model.accounts.count > 1 && (model.showsAllInboxes || model.isSearching)
        HStack(alignment: .top, spacing: 6) {
            ZStack(alignment: .topLeading) {
                SenderCircle(person: last?.from ?? Person(name: "", address: ""), size: 30)
                if c.hasUnread {
                    UnreadDot(size: 10).background(Circle().fill(Color(nsColor: .windowBackgroundColor)).padding(-1.5)).offset(x: -4, y: -3)
                        .help("Blue dot: something in this conversation is not read yet")
                }
            }.padding(.top, 2).padding(.leading, 4)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(c.people.map(\.display).joined(separator: ", ")).font(.body).lineLimit(1)
                    Spacer(minLength: 2)
                    if showAccount, let account { AccountTag(account: account) }
                    if c.messages.contains(where: \.hasAttachment) { Image(systemName: "paperclip").foregroundStyle(.secondary).help("Has a file") }
                    if c.messages.contains(where: \.isStarred) { Image(systemName: "star.fill").foregroundStyle(Theme.star).help("Starred").accessibilityLabel("Starred") }
                    Text(last.map { MailTime.short($0.date) } ?? "").font(.caption).foregroundStyle(.secondary)
                    if let n = last?.size, let words = MailSize.words(n) { Text(words).font(.caption).foregroundStyle(.tertiary).accessibilityIdentifier("row-size") }
                }
                Text(highlightedText(c.subject, words: words)).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                if c.messages.count > 1 { Text(c.summary).font(.caption).foregroundStyle(.secondary) }
                if let p = previewText(last), !p.isEmpty {
                    Text(highlightedText(p, words: words)).font(.caption).foregroundStyle(.tertiary).lineLimit(max(1, model.settings.previewLines))
                        .accessibilityIdentifier("row-preview")
                }
            }
        }.padding(.vertical, 5)
        // 0.6.1: real mail comes without a preview; fetch the newest text quietly so the grey line can show.
        .onAppear { if let m = last, m.preview.isEmpty, model.bodies[m.id] == nil { BodyLoader.shared.want([m], first: false, model: model) } }
    }
}

/// Small popover: type letters of a folder, the best 8 come up, one click picks it. Never lists all folders.
struct SearchFolderPicker: View {
    @Environment(AppModel.self) private var model
    let done: () -> Void
    @State private var typed = ""
    @State private var hits: [FolderMatcher.Hit] = []
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField("Type letters of a folder", text: $typed).textFieldStyle(.roundedBorder).focused($focused)
                .accessibilityIdentifier("filter-folder-field")
                .onSubmit { if let h = hits.first { pick(h.folder.id) } }
            Button { pick(nil) } label: {
                HStack { Image(systemName: model.searchFilters.folderID == nil ? "checkmark" : "circle.dashed").frame(width: 14); Text("Any folder"); Spacer() }
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("filter-folder-any")
            ForEach(hits) { h in
                Button { pick(h.folder.id) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(h.folder.name).font(.body)
                        Text(FolderMatcher.fullPathLabel(h.folder, accountName: model.account(h.folder.accountID)?.name ?? ""))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("filter-folder-hit-\(h.folder.name)")
            }
            if hits.isEmpty && !typed.isEmpty { Text("No folder matches").font(.caption).foregroundStyle(.secondary) }
            if typed.isEmpty { Text("Showing your recent folders — type letters to find any other").font(.caption).foregroundStyle(.secondary) }
        }
        .padding(8).frame(width: 280)
        .onAppear { focused = true; refresh() }
        .onChange(of: typed) { refresh() }
    }

    private func refresh() {
        let pool = model.folders.filter { f in model.searchFilters.accountID.map { f.accountID == $0 } ?? true }
        let recent = model.settings.recentFolderIDs
        let all = FolderMatcher.hits(for: typed, in: pool, recent: recent)
        hits = Array((typed.isEmpty ? all.filter { recent.contains($0.folder.id) } : all).prefix(8))
    }

    private func pick(_ id: String?) {
        model.searchFilters.folderID = id
        model.reload()
        done()
    }
}

/// Lays the filter buttons in a row and wraps onto the next line when the column is too narrow.
struct FlowLayout: Layout {
    var spacing: CGFloat = 4
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? .infinity, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let r = arrange(bounds.width, subviews)
        for (i, p) in r.points.enumerated() { subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified) }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxW: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            points.append(CGPoint(x: x, y: y)); x += s.width + spacing; rowH = max(rowH, s.height); maxW = max(maxW, x - spacing)
        }
        return (points, CGSize(width: maxW, height: y + rowH))
    }
}


/// 0.8 "Sort by": a small menu above the list. Remembered.
private struct SortBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 4) {
            Menu {
                ForEach(ListSort.allCases) { o in
                    Button { model.settings.listSort = o; model.reload() } label: {
                        if model.settings.listSort == o { Label(o.title, systemImage: "checkmark") } else { Text(o.title) }
                    }
                }
            } label: { Label("Sort: \(model.settings.listSort.title)", systemImage: "arrow.up.arrow.down") }
            .menuStyle(.borderlessButton).controlSize(.small).fixedSize().foregroundStyle(Theme.list)
            .help("Sort by — the order of the mail list").accessibilityIdentifier("sort-menu")
            Spacer()
            Toggle(isOn: Binding(get: { model.settings.unreadOnly }, set: { model.settings.unreadOnly = $0 })) {
                // 0.21: its own sign (a filter), with its word — the envelope with a dot is "Mark not read".
                Label("Unread only", systemImage: "line.3.horizontal.decrease.circle").labelStyle(.titleAndIcon)
            }
            .toggleStyle(.button).controlSize(.small).tint(Theme.list).focusEffectDisabled()
            .help("Show only mail you have not read. The mail that is open stays until you pick another.")
            .accessibilityIdentifier("unread-only")
            if model.choosingSeveral {
                Text("\(model.chosenIDs.count) chosen").font(.caption.bold()).foregroundStyle(Theme.list).accessibilityIdentifier("chosen-count")
            }
        }.font(.caption).padding(.horizontal, 8).padding(.bottom, 4)
    }
}

/// 0.8 "Search in": where (all folders / this folder) and which part (everything / subject / from / to). Remembered.
private struct SearchInMenu: View {
    @Environment(AppModel.self) private var model
    private var title: String {
        let s = model.settings
        let part = s.searchField == .all ? "" : s.searchField.title
        let place = s.searchPlace == .thisFolder ? "This folder" : ""
        let t = [place, part].filter { !$0.isEmpty }.joined(separator: " · ")
        return t.isEmpty ? "All" : t
    }
    var body: some View {
        Menu {
            Section("Where") {
                ForEach(SearchPlace.allCases) { p in
                    Button { model.settings.searchPlace = p; model.reload() } label: {
                        let t = p == .thisFolder ? "This folder (\(model.shownFolderName ?? "the one on show"))" : p.title
                        if model.settings.searchPlace == p { Label(t, systemImage: "checkmark") } else { Text(t) }
                    }
                }
            }
            Section("Look in") {
                ForEach(SearchField.allCases) { f in
                    Button { model.settings.searchField = f; model.reload() } label: {
                        if model.settings.searchField == f { Label(f.title, systemImage: "checkmark") } else { Text(f.title) }
                    }
                }
            }
        } label: { Text("In: \(title)").font(.caption) }
        .menuStyle(.borderlessButton).fixedSize().tint(Theme.search)
        .help("Search in — all folders or this one; everything, the subject, the sender or who it went to")
        .accessibilityIdentifier("search-in-menu")
    }
}

