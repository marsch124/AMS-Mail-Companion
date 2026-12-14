import SwiftUI
import MailCompanionCore

// 0.17 — Snooze, "Remind me if no reply", the list "Waiting for a reply" and the list of all files.

extension AppModel {
    var ownAddressList: [String] { accounts.flatMap { [$0.address, $0.username] } }
    /// True when the newest mail of the open conversation is mine (Remind needs a mail of mine that waits for an answer).
    var iWroteLast: Bool {
        guard let m = selectedConversation?.newest else { return false }
        return ownAddressList.contains { $0.caseInsensitiveCompare(m.from.address) == .orderedSame }
    }

    func snoozeSelected(until: Date) {
        guard let c = selectedConversation else { return }
        let list = shownConversations
        let next = list.firstIndex { $0.id == c.id }.flatMap { i in list.indices.contains(i + 1) ? list[i + 1].id : (i > 0 ? list[i - 1].id : nil) }
        settings.snoozed = SnoozeRules.adding(SnoozeEntry(threadKey: c.id, until: until, setAt: Date(), seen: SnoozeRules.seen(c)), to: settings.snoozed)
        tell("Snoozed until " + WhenRules.words(until, now: Date()) + ". A reply wakes it earlier.", .success)
        selectedConversationID = next; reload()
    }

    func remindSelected(due: Date) {
        guard let c = selectedConversation, let mine = c.newest, iWroteLast else { return }
        settings.reminders = ReminderRules.adding(ReplyReminder(threadKey: c.id, due: due, sentDate: mine.date, subject: c.subject), to: settings.reminders)
        tell("I will remind you " + WhenRules.words(due, now: Date()) + " if nobody has answered.", .success)
    }

    /// Brings snoozed conversations back and asks again about mail nobody answered. Runs every minute and after a check.
    func processDue(now: Date = Date()) {
        var s = settings; var back: [Conversation] = []; var note: [String] = []
        let due = SnoozeRules.due(s.snoozed, now: now)
        for e in due.back { if let c = try? store.conversation(threadID: e.threadKey) { back.append(c); note.append(c.subject) } }
        // 0.21: a reply from someone else wakes a snoozed conversation before its time.
        var keep: [SnoozeEntry] = []; var woken = false
        for e in due.keep {
            let c = try? store.conversation(threadID: e.threadKey)
            if let c, SnoozeRules.replyCame(e, in: c, own: ownAddressList) { note.append("A reply came: " + (c.subject.isEmpty ? "(no subject)" : c.subject)); woken = true }
            else { keep.append(e) }
        }
        s.snoozed = keep
        var keepReminders: [ReplyReminder] = []
        for var r in s.reminders {
            let c = try? store.conversation(threadID: r.threadKey)
            let state = ReminderRules.state(r, in: c, own: ownAddressList, now: now)
            if state == .answered { continue }                       // an answer came: the reminder is done
            if state == .overdue, !r.fired, c != nil { r.fired = true; note.append("No reply yet: " + (c?.subject ?? r.subject)) }   // my own sent mail is never marked unread
            keepReminders.append(r)
        }
        s.reminders = keepReminders
        if s != settings { settings = s }
        guard !back.isEmpty || !note.isEmpty else { if !due.back.isEmpty || woken { reload() }; return }
        // Snoozed mail comes back as waiting (not read), also on the server. Safe mode changes nothing but the hiding.
        if !settings.safeMode {
            let newest = back.compactMap(\.newest).filter(\.isRead)
            try? store.save(messages: newest.map { var x = $0; x.isRead = false; return x })
            changeOnServer(.read, false, newest)
        }
        reload()
        tell(note.count == 1 ? (note[0].hasPrefix("A reply came") ? note[0] : "Back: \(note[0])") : "\(note.count) things are back", .info)
    }

    func reminderClock() async {
        while !Task.isCancelled { processDue(); remindAboutBackupIfDue(); try? await Task.sleep(for: .seconds(60)) }
    }

    // MARK: Send later was removed in 0.17.1. A mail still waiting from 0.17 goes back to the drafts.

    static var scheduledURL: URL { ComposeState.fileURL.deletingLastPathComponent().appendingPathComponent("scheduled.json") }
    func returnScheduledToDrafts() {
        guard let data = try? Data(contentsOf: Self.scheduledURL), let saved = try? JSONDecoder().decode([ScheduledSend].self, from: data) else { return }
        for s in saved where !drafts.contains(where: { $0.id == s.mail.id }) { drafts.append(s.mail) }
        try? FileManager.default.removeItem(at: Self.scheduledURL); saveDraftsSoon()
    }

    /// A tap on a dotted date or amount in a mail's text (0.17). A date opens "Add to calendar"; an amount is copied.
    func handleDetail(_ url: URL) -> Bool {
        guard let kind = DetailRules.kind(of: url) else { return false }
        switch kind {
        case .date(let d):
            calendarStartHint = d; sheet = .addToCalendar
        case .amount(let text):
            #if os(macOS)
            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
            #else
            UIPasteboard.general.string = text
            #endif
            tell("Copied \(text)", .success)
        }
        return true
    }

    /// Shows one conversation wherever it lives: its own folder opens and the conversation is chosen.
    func open(threadKey: String) {
        guard let c = try? store.conversation(threadID: threadKey), let m = c.newest else { return }
        sheet = nil; select(folderID: m.folderID); selectedConversationID = c.id; select(conversationID: c.id)
    }
}

struct ScheduledSend: Codable, Hashable, Identifiable {
    var mail: OutgoingMail
    var at: Date
    var id: String { mail.id }
}

/// "Snooze" and "Remind me if no reply": a short list of times. 1–5 pick one, Esc cancels.
struct WhenBox: View {
    enum Kind { case snooze, remind }
    let kind: Kind
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    private var choices: [WhenRules.Choice] { kind == .snooze ? WhenRules.snoozeChoices(now: Date()) : WhenRules.replyChoices(now: Date()) }
    private var tint: Color { kind == .snooze ? Theme.folders : Theme.search }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(kind == .snooze ? "Snooze until …" : "Remind me if nobody answers …", systemImage: kind == .snooze ? "moon.zzz" : "bell.badge")
                .font(.headline).foregroundStyle(tint)
            Text(kind == .snooze ? "The conversation leaves the list and comes back as not read."
                                 : "It comes back as not read if nobody but you has written by then.")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(Array(choices.enumerated()), id: \.element.id) { i, c in
                Button {
                    if kind == .snooze { model.snoozeSelected(until: c.date) } else { model.remindSelected(due: c.date) }
                    dismiss()
                } label: {
                    HStack { Text("\(i + 1)").font(.caption.monospaced()).foregroundStyle(.secondary).frame(width: 14)
                        Text(c.title); Spacer(); Text(WhenRules.words(c.date, now: Date())).foregroundStyle(.secondary) }
                }
                .buttonStyle(.bordered).tint(tint).keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
                .accessibilityIdentifier("when-\(i + 1)")
            }
            HStack { Spacer(); Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("when-cancel") }
        }
        .padding(12).frame(minWidth: 320)
    }
}

/// ⇧W: what waits for an answer and what sleeps — one list, one tap to open.
struct WaitingListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let now = Date(); let s = model.settings
        VStack(alignment: .leading, spacing: 6) {
            Label("Waiting for a reply", systemImage: "hourglass").font(.headline).foregroundStyle(Theme.search)
            if s.reminders.isEmpty { Text("Nothing. Press \(model.settings.key(for: .remindIfNoReply)?.label ?? "W") on a conversation where you wrote last.").font(.caption).foregroundStyle(.secondary) }
            ForEach(s.reminders.sorted { $0.due < $1.due }) { r in
                let c = try? model.store.conversation(threadID: r.threadKey)
                let st = ReminderRules.state(r, in: c, own: model.ownAddressList, now: now)
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text((c?.subject).flatMap { $0.isEmpty ? nil : $0 } ?? (r.subject.isEmpty ? "(no subject)" : r.subject)).lineLimit(1)   // 0.21: subjects no longer travel
                        Text(ReminderRules.line(r, state: st, now: now)).font(.caption).foregroundStyle(st == .overdue ? Theme.warning : .secondary)
                    }
                    Spacer()
                    EqualWidthRow(spacing: 6) {
                        Button { model.open(threadKey: r.threadKey) } label: { Text("Open").fillsSlot() }.buttonStyle(.bordered).tint(Theme.list)
                        Button { model.settings.reminders = ReminderRules.removing(r.threadKey, from: model.settings.reminders) } label: { Text("Remove").fillsSlot() }.buttonStyle(.bordered)
                    }.fixedSize()
                }
            }
            Divider()
            Label("Snoozed", systemImage: "moon.zzz").font(.headline).foregroundStyle(Theme.folders)
            if s.snoozed.isEmpty { Text("Nothing is asleep.").font(.caption).foregroundStyle(.secondary) }
            ForEach(s.snoozed.sorted { $0.until < $1.until }) { e in
                let c = try? model.store.conversation(threadID: e.threadKey)
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text((c?.subject).flatMap { $0.isEmpty ? nil : $0 } ?? "(no subject)").lineLimit(1)
                        Text("Back " + WhenRules.words(e.until, now: now)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Bring back now") { model.settings.snoozed = SnoozeRules.removing(e.threadKey, from: model.settings.snoozed); model.reload() }
                        .buttonStyle(.bordered).tint(Theme.folders)
                }
            }
            HStack { Spacer(); Button("Done") { dismiss() }.buttonStyle(FilledButtonStyle(color: Theme.search)).keyboardShortcut(.cancelAction).accessibilityIdentifier("waiting-done") }
        }
        .padding(12).frame(minWidth: 420)
        .accessibilityElement(children: .contain).accessibilityIdentifier("waiting-list")
    }
}

/// ⇧F: every mail that has files, newest first, with a search over subject, sender and file names.
struct FilesListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var rows: [MailMessage] = []
    private func names(_ m: MailMessage) -> [String] { ((try? model.store.body(for: m.id))?.attachments.map(\.filename)) ?? [] }
    var body: some View {
        let shown = rows.filter { m in
            let q = text.trimmingCharacters(in: .whitespaces).lowercased()
            return q.isEmpty || ([m.subject, m.from.display, m.from.address] + names(m)).contains { $0.lowercased().contains(q) }
        }
        VStack(alignment: .leading, spacing: 6) {
            Label("All files", systemImage: "paperclip").font(.headline).foregroundStyle(Theme.list)
            TextField("Search subject, sender or file name", text: $text).textFieldStyle(.roundedBorder).accessibilityIdentifier("files-search")
            Text("\(shown.count) mail\(shown.count == 1 ? "" : "s") with files. File names show once the mail was opened.").font(.caption).foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(shown.prefix(200)) { m in
                        Button { model.open(threadKey: m.threadID) } label: {
                            HStack {
                                Image(systemName: "paperclip").foregroundStyle(Theme.list)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(m.subject.isEmpty ? "(no subject)" : m.subject).lineLimit(1)
                                    let n = names(m)
                                    Text(([m.from.display] + (n.isEmpty ? [] : [n.joined(separator: ", ")])).joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Text(m.date, format: .dateTime.day().month(.abbreviated).year()).font(.caption).foregroundStyle(.secondary)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }.frame(maxHeight: 360)
            HStack { Spacer(); Button("Done") { dismiss() }.buttonStyle(FilledButtonStyle(color: Theme.list)).keyboardShortcut(.cancelAction).accessibilityIdentifier("files-done") }
        }
        .padding(12).frame(minWidth: 460)
        .onAppear { var q = SearchQuery(); q.hasAttachment = true; rows = (try? model.store.search(q, limit: 1000)) ?? [] }
        .accessibilityElement(children: .contain).accessibilityIdentifier("files-list")
    }
}
