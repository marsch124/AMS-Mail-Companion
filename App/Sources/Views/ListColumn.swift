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
                .padding(6).background(RoundedRectangle(cornerRadius: 6).fill(Theme.search.opacity(0.14)))
                // A whole sentence typed: its own line under the field, so the sentence itself stays readable.
                if model.canUnderstandSearch {
                    HStack(spacing: 6) {
                        Button { model.understandSearch() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "text.magnifyingglass"); Text("Understand")
                                Text("↩").font(.caption.monospaced())
                                    .padding(.horizontal, 4).padding(.vertical, 1)
                                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.6)))
                            }
                        }
                        .buttonStyle(.borderedProminent).controlSize(.small).tint(Theme.search)
                        .help("Reads your sentence and turns it into filters — on this Mac only")
                        .accessibilityIdentifier("sentence-understand")
                        Text("turns your sentence into filters, on this Mac only").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                if model.isSearching && model.personFilter == nil { filters }
                if let line = model.sentenceLine { sentenceRow(line) }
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
                Text("That is all for now").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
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

    /// "Understood: …" under the filter buttons, with the way back.
    private func sentenceRow(_ line: String) -> some View {
        HStack(spacing: 6) {
            (Text("Understood:").bold().foregroundStyle(Theme.search) + Text(line.replacingOccurrences(of: "Understood:", with: "")))
                .font(.callout).accessibilityIdentifier("sentence-line")
            if model.sentenceBusy {
                ProgressView().controlSize(.small)
                Text("reading…").font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("sentence-busy")
            }
            Spacer(minLength: 2)
            Button("Back to my words") { model.forgetSentence() }
                .controlSize(.small).tint(Theme.search).accessibilityIdentifier("sentence-back")
        }
    }

    private var resultsLine: String {
        let n = model.conversations.count
        var s = "\(n) result\(n == 1 ? "" : "s")"
        if let d = try? model.store.oldestDate() { s += " · searched back to " + d.formatted(.dateTime.month(.wide).year()) }
        return s
    }

    private var filters: some View {
        HStack(spacing: 4) {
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
            Toggle("This folder", isOn: Binding(get: { model.searchFilters.folderID != nil },
                                                set: { model.searchFilters.folderID = $0 ? model.selectedFolderID : nil; model.reload() }))
                .toggleStyle(.button).accessibilityIdentifier("filter-this-folder")
        }.controlSize(.small).tint(Theme.search)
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
                    Text(c.people.map(\.display).joined(separator: ", ")).font(.callout.weight(c.hasUnread ? .bold : .regular)).lineLimit(1)
                    Spacer(minLength: 2)
                    if c.messages.contains(where: \.hasAttachment) { Image(systemName: "paperclip").foregroundStyle(.secondary).help("Has a file") }
                    if c.messages.contains(where: \.isStarred) { Image(systemName: "star.fill").foregroundStyle(Theme.search).help("Starred") }
                    Text(last.map { MailTime.short($0.date) } ?? "").font(.caption).foregroundStyle(.secondary)
                }
                Text(highlightedText(c.subject, words: words)).font(.callout).lineLimit(1)
                if c.messages.count > 1 { Text(c.summary).font(.caption).foregroundStyle(.secondary) }
                if let p = last?.preview, !p.isEmpty {
                    Text(highlightedText(p, words: words)).font(.caption).foregroundStyle(.secondary).lineLimit(max(1, model.settings.previewLines))
                }
            }
        }.padding(.vertical, 1)
    }
}
