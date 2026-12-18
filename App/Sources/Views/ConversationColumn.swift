import SwiftUI
import AppKit
import MailCompanionCore

/// Remembers which mails were not read when their conversation was opened (the "New" label).
@MainActor @Observable
private final class NewMarks {
    var ids: Set<String> = []
    private var byConversation: [String: Set<String>] = [:]
    func record(_ list: [Conversation]) {
        for c in list { let u = Set(c.messages.filter { !$0.isRead }.map(\.id)); if !u.isEmpty { byConversation[c.id, default: []].formUnion(u); ids.formUnion(u) } }
    }
    func forget(_ conversationID: String?) {
        guard let id = conversationID, let s = byConversation.removeValue(forKey: id) else { return }
        ids.subtract(s)
    }
}

/// The conversation (warm red): the mails as a chat, oldest first.
struct ConversationColumn: View {
    @Environment(AppModel.self) private var model
    @State private var marks = NewMarks()
    @State private var showAllEarlier = false
    @State private var showQuoted: Set<String> = []
    @State private var original: MailMessage?
    @State private var link: URL?
    @State private var askSave: (a: MailAttachment, m: MailMessage)?
    @Environment(\.colorScheme) private var scheme     // the "New" label: dark letters on the light night colours

    private func actionRow(_ actions: [MailAction]) -> some View {
        // 0.21: side by side = one width; the last row ends with the More menu.
        EqualWidthRow(spacing: 6) { ForEach(actions) { ActionButton(action: $0, tint: Theme.conversation, fill: true) } }.fixedSize()
    }

    var body: some View {
        let _ = model.bodyStamp          // redraw when a text of this conversation arrives
        Group {
            if model.choosingSeveral { ChosenPanel() }
            else if let c = model.selectedConversation {
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(c.subject).font(.title3.bold()).foregroundStyle(Theme.conversation).lineLimit(2).accessibilityIdentifier("conversation-subject")
                            Text(c.summary).font(.callout).foregroundStyle(.secondary).accessibilityIdentifier("conversation-summary")
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 6) {
                            if model.settings.designedMail { DarkMailButton(conversationID: c.id) }
                            if hasPictures(c) { PicturesButton(conversationID: c.id) }
                            TopBar()
                        }
                    }.padding(8)
                    Divider()
                    SenderBanners(conversation: c, inset: true)
                    ScrollView { mails(c).padding(8) }
                    Divider()
                    // One row when the window is wide enough, else two — never cut off, never scrolled away.
                    HStack(alignment: .bottom, spacing: 6) {
                    ViewThatFits(in: .horizontal) {
                        actionRow(ConversationActions.all(model))
                        VStack(alignment: .leading, spacing: 4) {
                            actionRow([.reply, .replyAll, .move, .putAway]); actionRow(Array(ConversationActions.all(model).dropFirst(4)))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            actionRow([.reply, .replyAll, .move, .putAway]); actionRow([.paragonTask, .addToCalendar, .star, .trash]); actionRow(Array(ConversationActions.all(model).dropFirst(8)))
                        }
                        // The smallest window: three buttons a row.
                        VStack(alignment: .leading, spacing: 4) {
                            let all = ConversationActions.all(model)
                            ForEach(Array(stride(from: 0, to: all.count, by: 3)), id: \.self) { i in actionRow(Array(all[i..<min(i + 3, all.count)])) }
                        }
                    }
                    MoreActionsMenu()
                    }.controlSize(.small).padding(8).frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("No conversation selected").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: model.conversations, initial: true) { marks.record(model.conversations) }
        .onChange(of: model.selectedConversationID) { old, _ in marks.forget(old); showAllEarlier = false; showQuoted = [] }
        .environment(\.openURL, OpenURLAction { url in model.handleDetail(url) ? .handled : LinkGuard.action(for: url) })   // dates/amounts first, then the link check
        .confirmationDialog("Save anyway?", isPresented: Binding(get: { askSave != nil }, set: { if !$0 { askSave = nil } }), titleVisibility: .visible) {
            Button("Save anyway", role: .destructive) { if let s = askSave { save(s.a, of: s.m) }; askSave = nil }
            Button("Cancel", role: .cancel) { askSave = nil }
        } message: { Text("\(askSave?.a.filename ?? "This file") is a program file. Do not open it unless you expected it.") }
        .sheet(item: $original) { m in OriginalMailView(message: m, conversationID: m.threadID) }
        .alert(linkTitle, isPresented: Binding(get: { link != nil }, set: { if !$0 { link = nil } })) {
            Button("Open") { if let u = link { model.openURL(LinkRules.safeToOpen(u)) }; link = nil }
            Button("Cancel", role: .cancel) { link = nil }
        } message: { Text(link.map { LinkRules.question(for: $0).detail } ?? "") }
    }

    /// 0.15.1: designed mail is on and one of this conversation's mails has pictures from the internet (hidden or shown).
    private func hasPictures(_ c: Conversation) -> Bool {
        guard model.settings.designedMail else { return false }
        return c.messages.contains { m in
            let h = (model.bodies[m.id]?.html ?? "").lowercased()
            return ["src=\"http", "src='http", "src=http", "url(http", "url('http", "url(\"http", "background=\"http"].contains { h.contains($0) }
        }
    }
    private var linkTitle: String { link.map { LinkRules.question(for: $0).title } ?? "" }

    @ViewBuilder private func mails(_ c: Conversation) -> some View {
        let all = Array(c.messages.reversed())   // 0.18: newest on top
        let collapse = all.count > 4 && !showAllEarlier
        let older = collapse ? Array(all.dropFirst(2)) : []
        let open = collapse ? Array(all.prefix(2)) : all
        VStack(spacing: 8) {
            ForEach(open) { m in card(m, in: c) }
            if collapse {
                ForEach(older) { m in
                    Text("\(m.from.display) · \(first(m))").font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button("Open the \(older.count) older messages") { showAllEarlier = true }.buttonStyle(.link).accessibilityIdentifier("show-earlier-messages")
            }
        }
    }

    private func first(_ m: MailMessage) -> String {
        let t = model.bodies[m.id].map { QuoteFolder.split($0.text).fresh } ?? m.preview
        return t.replacingOccurrences(of: "\n", with: " ")
    }
    private func isOwn(_ m: MailMessage) -> Bool { model.accounts.contains { $0.address.lowercased() == m.from.address.lowercased() } }

    private func card(_ m: MailMessage, in c: Conversation) -> some View {
        let own = isOwn(m), colour = Theme.person(m.from, in: c)
        let body = model.bodies[m.id]
        let parts = body.map { QuoteFolder.split($0.text) }
        let fullHTML = model.settings.designedMail ? (body?.html ?? "") : ""
        let htmlParts = QuoteFolder.splitHTML(fullHTML, key: m.id)       // 0.21: remembered per mail, not worked out at every redraw
        let html = (htmlParts.quoted != nil && !showQuoted.contains(m.id)) ? htmlParts.fresh : fullHTML
        let designed = !fullHTML.isEmpty
        return HStack {
            if own && !designed { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    SenderCircle(person: m.from, size: 26)
                    Text("\(m.from.display) · \(stamp(m.date))").font(.callout.bold()).foregroundStyle(colour)
                    if marks.ids.contains(m.id) {   // 0.21: blue, not red (red = danger only); "New" = arrived since you last looked
                        Text("New").font(.caption.bold()).foregroundStyle(scheme == .dark ? Color.black : Color.white).padding(.horizontal, 5).background(Capsule().fill(Theme.list))
                            .accessibilityLabel("New since you last looked")
                    }
                    Spacer(minLength: 0)
                    Button("Show original") { original = m }.buttonStyle(.link).font(.caption).accessibilityIdentifier("show-original")
                }
                if designed {
                    DesignedMailBody(html: html, blockRemote: !model.picturesAllowed.contains(c.id), dark: model.darkMail.contains(c.id)) { link = $0 }
                } else {
                    Text(parts.map { readable($0.fresh) } ?? AttributedString("Loading…")).font(model.settings.readingView ? .title3 : .body).lineSpacing(model.settings.readingView ? 4 : 0).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                if designed, htmlParts.quoted != nil {
                    let on = showQuoted.contains(m.id)
                    Button(on ? "Hide earlier text" : "Show earlier text") { if on { showQuoted.remove(m.id) } else { showQuoted.insert(m.id) } }
                        .buttonStyle(.link).font(.caption).accessibilityIdentifier("show-earlier-text")
                }
                if !designed, let q = parts?.quoted {
                    let on = showQuoted.contains(m.id)
                    Button(on ? "Hide earlier text" : "Show earlier text") { if on { showQuoted.remove(m.id) } else { showQuoted.insert(m.id) } }
                        .buttonStyle(.link).font(.caption)
                    if on { Text(readable(q)).font(.callout).foregroundStyle(.secondary).textSelection(.enabled) }
                }
                ForEach(body?.attachments ?? []) { a in
                    let risk = RiskyFileRules.check(a.filename)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Image(systemName: "paperclip").foregroundStyle(.secondary)
                            Text(a.filename).font(.callout)
                            Text(ByteCountFormatter.string(fromByteCount: Int64(a.size), countStyle: .file)).font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Button("Save…") { if risk.risk == .danger { askSave = (a, m) } else { save(a, of: m) } }.controlSize(.small)
                                .accessibilityIdentifier("attachment-save")
                        }
                        FileRiskLine(finding: risk)
                    }
                }
            }
            .padding(8)
            .background(MailCard(colour: colour))
            .frame(maxWidth: designed ? .infinity : (model.settings.readingView ? 720 : 560), alignment: own ? .trailing : .leading)
            if !own && !designed { Spacer(minLength: 40) }
        }
    }

    private func stamp(_ d: Date) -> String {
        let cal = Calendar.current
        if let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: Date())).day, days < 7 {
            return cal.isDateInToday(d) ? d.formatted(date: .omitted, time: .shortened) : d.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        }
        return d.formatted(date: .abbreviated, time: .shortened)
    }

    private func save(_ a: MailAttachment, of m: MailMessage) {
        let panel = NSSavePanel(); panel.nameFieldStringValue = AttachmentRules.safe(a.filename)   // 0.21: the one name cleaner
        guard panel.runModal() == .OK, let url = panel.url, let t = model.transport(for: m.accountID) else { return }
        Task {
            do {
                try await t.attachmentData(a, of: m).write(to: url)
                FileQuarantine.mark(url)
            }
            catch { model.tellProblem("Could not save the file.", error, service: model.account(m.accountID)?.name) }
        }
    }
}


/// 0.21: a file saved from a mail carries the Mac's "came from a mail" mark, so the Mac checks it (and asks) before it
/// opens it, as it does for files from Mail and the web. The sandbox already marks the files the app writes; this says so
/// plainly and names the mail as the source.
enum FileQuarantine {
    static func mark(_ url: URL) {
        var v = URLResourceValues()
        v.quarantineProperties = [kLSQuarantineAgentNameKey as String: "AMS Mail Companion",
                                  kLSQuarantineTypeKey as String: kLSQuarantineTypeEmailAttachment as String]
        var u = url
        try? u.setResourceValues(v)
    }
}

/// The buttons under a conversation (also used by Go through). Unsubscribe shows only on mail that offers it.
@MainActor enum ConversationActions {
    static func all(_ model: AppModel) -> [MailAction] {
        [.reply, .replyAll, .move, .putAway, .paragonTask, .addToCalendar, .star, .trash, .fileSenderAlways, .blockSender] + (model.canUnsubscribe ? [.unsubscribe] : [])
    }
    /// 0.13: what the icon bar over the mail does not have.
    static func extras(_ model: AppModel) -> [MailAction] {
        [.paragonTask, .addToCalendar, .fileSenderAlways, .blockSender] + (model.canUnsubscribe ? [.unsubscribe] : [])
    }
}


/// 0.21: "More" at the end of the buttons under a conversation: what has no button of its own, each with its key.
struct MoreActionsMenu: View {
    @Environment(AppModel.self) private var model
    static let actions: [MailAction] = [.copyLink, .sendToSubscriptions, .snooze, .remindIfNoReply, .markUnread, .everythingWithPerson, .filesList,
                                        .waitingList, .goThrough, .statistics, .readingView, .showKeys]
    var body: some View {
        Menu {
            ForEach(Self.actions) { a in
                Button { model.perform(a) } label: { Label(MenuWords.line(a, model.settings), systemImage: a.symbol) }
                    .disabled(!model.canPerform(a)).accessibilityIdentifier("more-\(a.rawValue)")
            }
        } label: { Label("More", systemImage: "ellipsis.circle") }
        .menuStyle(.button).fixedSize().tint(Theme.conversation)
        .help("Copy link, Snooze, Remind me, Go through, Statistics and more — each with its key")
        .accessibilityIdentifier("more-actions")
    }
}

/// 0.8: two or more mails chosen in the list — what can be done to all of them at once.
private struct ChosenPanel: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let n = model.chosenIDs.count
        VStack(alignment: .leading, spacing: 8) {
            Text("\(n) chosen").font(.title3.bold()).foregroundStyle(Theme.conversation).accessibilityIdentifier("chosen-title")
            Text("⌘-click adds or takes away one · ⇧-click picks a run · ⌘A picks all").font(.callout).foregroundStyle(.secondary)
                .accessibilityIdentifier("chosen-how")
            EqualWidthRow(spacing: 6) {
                ActionButton(action: .putAway, tint: Theme.conversation, main: true, fill: true)
                ActionButton(action: .move, tint: Theme.conversation, fill: true)
                ActionButton(action: .trash, tint: Theme.conversation, fill: true)
            }.fixedSize()
            EqualWidthRow(spacing: 6) {
                Button { model.setRead(true, conversations: model.chosenConversations) } label: { Label("Mark read", systemImage: "envelope.open").fillsSlot() }
                    .accessibilityIdentifier("chosen-read")
                Button { model.setRead(false, conversations: model.chosenConversations) } label: { Label("Mark not read", systemImage: MailAction.markUnread.symbol).fillsSlot() }
                    .accessibilityIdentifier("chosen-unread")
                Button { model.chosenIDs = [] } label: { Label("Choose none", systemImage: "xmark").fillsSlot() }
                    .accessibilityIdentifier("chosen-none")
            }.buttonStyle(.bordered).tint(Theme.conversation).disabled(model.settings.safeMode).fixedSize()
            if Set(model.actionMessages.map(\.accountID)).count > 1 {
                Text("Move works on one account at a time — Archive works on both").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }.controlSize(.small).padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}


/// 0.8.1: the mail's text with long web addresses shown as short clickable links ("example.so ↗").
func readable(_ text: String) -> AttributedString {
    var out = AttributedString()
    for part in LinkRules.parts(text) {
        switch part {
        case let .text(t):
            // 0.17: dates and amounts carry a dotted underline; a tap adds the date to the calendar or copies the amount.
            var at = t.startIndex
            for h in DetailRules.hits(in: t) where h.range.lowerBound >= at {
                out += AttributedString(String(t[at..<h.range.lowerBound]))
                var a = AttributedString(String(t[h.range]))
                a.link = DetailRules.url(for: h.kind); a.foregroundColor = .primary
                a.underlineStyle = Text.LineStyle(pattern: .dot, color: .secondary)
                out += a; at = h.range.upperBound
            }
            out += AttributedString(String(t[at...]))
        case let .link(label, url):
            var a = AttributedString(label)
            a.link = url
            a.foregroundColor = .accentColor
            out += a
        }
    }
    return out
}
