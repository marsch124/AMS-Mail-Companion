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
        settings.snoozed = SnoozeRules.adding(SnoozeEntry(threadKey: c.id, until: until), to: settings.snoozed)
        status = "Snoozed until " + WhenRules.words(until, now: Date())
        selectedConversationID = next; reload()
    }

    func remindSelected(due: Date) {
        guard let c = selectedConversation, let mine = c.newest, iWroteLast else { return }
        settings.reminders = ReminderRules.adding(ReplyReminder(threadKey: c.id, due: due, sentDate: mine.date, subject: c.subject), to: settings.reminders)
        status = "I will remind you " + WhenRules.words(due, now: Date()) + " if nobody has answered"
    }

    /// Brings snoozed conversations back and asks again about mail nobody answered. Runs every minute and after a check.
    func processDue(now: Date = Date()) {
        var s = settings; var back: [Conversation] = []; var note: [String] = []
        let due = SnoozeRules.due(s.snoozed, now: now)
        for e in due.back { if let c = try? store.conversation(threadID: e.threadKey) { back.append(c); note.append(c.subject) } }
        s.snoozed = due.keep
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
        guard !back.isEmpty || !note.isEmpty else { if !due.back.isEmpty { reload() }; return }
        // Snoozed mail comes back as waiting (not read), also on the server. Safe mode changes nothing but the hiding.
        if !settings.safeMode {
            for c in back {
                guard let newest = c.newest else { continue }
                try? store.save(messages: [{ var x = newest; x.isRead = false; return x }()])
                if let t = transport(for: newest.accountID) { Task { try? await t.setRead(false, [newest]) } }
            }
        }
        reload()
        status = note.count == 1 ? "Back: \(note[0])" : "\(note.count) things are back"
    }

    func reminderClock() async {
        loadScheduled()
        while !Task.isCancelled { processDue(); await sendDueScheduled(); try? await Task.sleep(for: .seconds(60)) }
    }

    // MARK: Send later (0.17) — the mail waits on this device and goes out at its time while the app is open.

    static var scheduledURL: URL { ComposeState.fileURL.deletingLastPathComponent().appendingPathComponent("scheduled.json") }

    func loadScheduled() {
        guard scheduledSends.isEmpty, let data = try? Data(contentsOf: Self.scheduledURL),
              let saved = try? JSONDecoder().decode([ScheduledSend].self, from: data) else { return }
        scheduledSends = saved
    }
    func saveScheduled() {
        let url = Self.scheduledURL
        if scheduledSends.isEmpty { try? FileManager.default.removeItem(at: url); return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(scheduledSends).write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    /// Takes the mail out of the Write window and keeps it until `at`. The caller has checked it like a normal send.
    @discardableResult
    func sendLater(draftID: String, at: Date) -> Bool {
        guard !settings.safeMode, let mail = draft(id: draftID) else { return false }
        drafts.removeAll { $0.id == draftID }
        scheduledSends.append(ScheduledSend(mail: mail, at: at)); saveScheduled(); saveDraftsSoon()
        status = "Will be sent " + WhenRules.words(at, now: Date()) + " — this app must be open then"
        return true
    }
    func sendDueScheduled(now: Date = Date()) async {
        guard !settings.safeMode else { return }
        let due = scheduledSends.filter { $0.at <= now }
        guard !due.isEmpty else { return }
        scheduledSends.removeAll { s in due.contains { $0.mail.id == s.mail.id } }; saveScheduled()
        for s in due { pendingSends.append(s.mail) }; writeDraftsNow()      // a quit during the send keeps the mail
        for s in due { await deliver(s.mail, step: UUID()) }
    }
    func sendScheduledNow(_ id: String) {
        guard let s = scheduledSends.first(where: { $0.mail.id == id }) else { return }
        scheduledSends.removeAll { $0.mail.id == id }; saveScheduled()
        pendingSends.append(s.mail); writeDraftsNow()
        Task { await deliver(s.mail, step: UUID()) }
    }
    func scheduledBackToDrafts(_ id: String) {
        guard let s = scheduledSends.first(where: { $0.mail.id == id }) else { return }
        scheduledSends.removeAll { $0.mail.id == id }; saveScheduled(); drafts.append(s.mail); saveDraftsSoon()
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
            status = "Copied \(text)"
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
            Text(kind == .snooze ? "The conversation leaves the list and comes back as waiting."
                                 : "It comes back as waiting if nobody but you has written by then.")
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
                        Text(r.subject.isEmpty ? "(no subject)" : r.subject).lineLimit(1)
                        Text(ReminderRules.line(r, state: st, now: now)).font(.caption).foregroundStyle(st == .overdue ? Theme.conversation : .secondary)
                    }
                    Spacer()
                    Button("Open") { model.open(threadKey: r.threadKey) }.buttonStyle(.bordered).tint(Theme.list)
                    Button("Remove") { model.settings.reminders = ReminderRules.removing(r.threadKey, from: model.settings.reminders) }.buttonStyle(.bordered)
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
            Divider()
            Label("Scheduled to send", systemImage: "paperplane").font(.headline).foregroundStyle(Theme.list)
            if model.scheduledSends.isEmpty { Text("Nothing. Use “Send later” in a Write window.").font(.caption).foregroundStyle(.secondary) }
            ForEach(model.scheduledSends.sorted { $0.at < $1.at }) { sc in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(sc.mail.subject.isEmpty ? "(no subject)" : sc.mail.subject).lineLimit(1)
                        Text("To \(sc.mail.to.first?.display ?? "…") · goes " + WhenRules.words(sc.at, now: now)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Send now") { model.sendScheduledNow(sc.id) }.buttonStyle(.bordered).tint(Theme.list)
                    Button("Back to drafts") { model.scheduledBackToDrafts(sc.id) }.buttonStyle(.bordered)
                }
            }
            Text("A mail goes out at its time only while this app is open; if it is closed, it goes when you open it again.").font(.caption2).foregroundStyle(.secondary)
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
