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

/// Matched words in bold amber.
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

    private var words: [String] { model.searchText.split(separator: " ").map(String.init).filter { !$0.contains(":") } }

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.search)
                    TextField("Search all mail", text: $model.searchText).textFieldStyle(.plain).focused($searchFocus)
                        .accessibilityIdentifier("search-field")
                        .onSubmit { model.understandSearch() }
                    if !model.searchText.isEmpty {
                        Button { model.searchText = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).foregroundStyle(.secondary).help("Clear the search")
                    }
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
                        .buttonStyle(.borderedProminent).controlSize(.small).tint(Theme.search)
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
                }
            }.padding(8)
            Divider()
            if model.conversations.isEmpty {
                Text(model.isSearching ? "No mail matches this search" : "That is all for now").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: Binding(get: { model.selectedConversationID }, set: { if let id = $0 { model.select(conversationID: id) } })) {
                    ForEach(Array(model.conversations.enumerated()), id: \.element.id) { n, c in
                        ConversationRow(conversation: c, words: words).tag(c.id)
                            .accessibilityIdentifier("conversation-row-\(n)")
                            .draggable(MailDrag(ids: dragIDs(c)))
                    }
                }
                .listStyle(.inset).accessibilityIdentifier("conversation-list")
            }
            Divider()
            HStack {
                Button { model.perform(.newMail) } label: { HStack(spacing: 4) { Image(systemName: MailAction.newMail.symbol); Text("Write"); KeyHint(action: .newMail) } }
                    .buttonStyle(.borderedProminent).tint(Theme.list).disabled(!model.canPerform(.newMail)).accessibilityIdentifier("write-button")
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

    /// The mails of this conversation in the shown folder (what Move acts on).
    private func dragIDs(_ c: Conversation) -> [String] {
        let here = c.messages.filter { $0.folderID == model.selectedFolderID }
        return (here.isEmpty ? Array(c.messages.suffix(1)) : here).map(\.id)
    }
}

private struct ConversationRow: View {
    @Environment(AppModel.self) private var model
    let conversation: Conversation
    let words: [String]
    /// The grey line: the preview the server gave, else the first new words of the fetched text, on one line.
    private func previewText(_ m: MailMessage?) -> String? {
        guard let m else { return nil }
        if !m.preview.isEmpty { return m.preview }
        guard let b = model.bodies[m.id] else { return nil }
        return PreviewRules.line(QuoteFolder.split(b.text).fresh)
    }
    var body: some View {
        let c = conversation, last = c.newest
        let colour = last.flatMap { model.account($0.accountID) }.map { Color(hex: $0.colourHex) } ?? .secondary
        HStack(alignment: .top, spacing: 6) {
            Group {
                if c.hasUnread { Circle().fill(colour) } else { Circle().strokeBorder(colour, lineWidth: 1.5) }
            }.frame(width: 9, height: 9).padding(.top, 5)
             .help("Filled dot: something not read yet. Ring: all read.")
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(c.people.map(\.display).joined(separator: ", ")).font(.body).lineLimit(1)
                    Spacer(minLength: 2)
                    if c.messages.contains(where: \.hasAttachment) { Image(systemName: "paperclip").foregroundStyle(.secondary).help("Has a file") }
                    if c.messages.contains(where: \.isStarred) { Image(systemName: "star.fill").foregroundStyle(Theme.search).help("Starred") }
                    Text(last.map { MailTime.short($0.date) } ?? "").font(.caption).foregroundStyle(.secondary)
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
