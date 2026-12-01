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
    @Environment(\.colorScheme) private var scheme     // the "New" label: dark letters on the light night colours

    private func actionRow(_ actions: [MailAction]) -> some View {
        HStack(spacing: 6) { ForEach(actions) { ActionButton(action: $0, tint: Theme.conversation) } }.fixedSize()
    }

    var body: some View {
        let _ = model.bodyStamp          // redraw when a text of this conversation arrives
        Group {
            if let c = model.selectedConversation {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c.subject).font(.title3.bold()).foregroundStyle(Theme.conversation).accessibilityIdentifier("conversation-subject")
                        Text(c.summary).font(.callout).foregroundStyle(.secondary).accessibilityIdentifier("conversation-summary")
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
                    Divider()
                    ScrollView { mails(c).padding(8) }
                    Divider()
                    // One row when the window is wide enough, else two — never cut off, never scrolled away.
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
                    }.controlSize(.small).padding(8).frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("No conversation selected").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: model.conversations, initial: true) { marks.record(model.conversations) }
        .onChange(of: model.selectedConversationID) { old, _ in marks.forget(old); showAllEarlier = false; showQuoted = [] }
        .sheet(item: $original) { m in OriginalMailView(message: m, conversationID: m.threadID) }
    }

    @ViewBuilder private func mails(_ c: Conversation) -> some View {
        let all = c.messages
        let collapse = all.count > 4 && !showAllEarlier
        let older = collapse ? Array(all.dropLast(2)) : []
        let open = collapse ? Array(all.suffix(2)) : all
        VStack(spacing: 8) {
            if collapse {
                ForEach(older) { m in
                    Text("\(m.from.display) · \(first(m))").font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button("Show \(older.count) earlier messages") { showAllEarlier = true }.buttonStyle(.link).accessibilityIdentifier("show-earlier-messages")
            }
            ForEach(open) { m in card(m, in: c) }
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
        return HStack {
            if own { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("\(m.from.display) · \(stamp(m.date))").font(.callout.bold()).foregroundStyle(colour)
                    if marks.ids.contains(m.id) { Text("New").font(.caption.bold()).foregroundStyle(scheme == .dark ? Color.black : Color.white).padding(.horizontal, 5).background(Capsule().fill(Theme.conversation)) }
                    Spacer(minLength: 0)
                    Button("Show original") { original = m }.buttonStyle(.link).font(.caption).accessibilityIdentifier("show-original")
                }
                Text(parts?.fresh ?? "Loading…").font(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                if let q = parts?.quoted {
                    let on = showQuoted.contains(m.id)
                    Button(on ? "Hide earlier text" : "Show earlier text") { if on { showQuoted.remove(m.id) } else { showQuoted.insert(m.id) } }
                        .buttonStyle(.link).font(.caption)
                    if on { Text(q).font(.callout).foregroundStyle(.secondary).textSelection(.enabled) }
                }
                ForEach(body?.attachments ?? []) { a in
                    HStack(spacing: 6) {
                        Image(systemName: "paperclip").foregroundStyle(.secondary)
                        Text(a.filename).font(.callout)
                        Text(ByteCountFormatter.string(fromByteCount: Int64(a.size), countStyle: .file)).font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("Save…") { save(a, of: m) }.controlSize(.small)
                    }
                }
            }
            .padding(8)
            .background(MailCard(colour: colour))
            .frame(maxWidth: 560, alignment: own ? .trailing : .leading)
            if !own { Spacer(minLength: 40) }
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
        let panel = NSSavePanel(); panel.nameFieldStringValue = a.filename
        guard panel.runModal() == .OK, let url = panel.url, let t = model.transport(for: m.accountID) else { return }
        Task {
            do { try await t.attachmentData(a, of: m).write(to: url) }
            catch { model.status = "Could not save the file: \(error.localizedDescription)" }
        }
    }
}


/// The buttons under a conversation (also used by Go through). Unsubscribe shows only on mail that offers it.
@MainActor enum ConversationActions {
    static func all(_ model: AppModel) -> [MailAction] {
        [.reply, .replyAll, .move, .putAway, .paragonTask, .addToCalendar, .star, .trash, .fileSenderAlways, .blockSender] + (model.canUnsubscribe ? [.unsubscribe] : [])
    }
}
