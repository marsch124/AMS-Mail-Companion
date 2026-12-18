import SwiftUI
import MailCompanionCore

/// 0.21: what happened, in one place that is always on screen. Problems (red) and warnings (orange) stay until they are
/// dismissed or fixed; info (neutral) and success (green) go by themselves after about 6 seconds.
/// The quiet grey line ("Up to date · checked 14:02") stays `model.status`.
struct Notice: Identifiable, Equatable {
    enum Kind: Equatable { case problem, warning, info, success }
    enum Action: Equatable {
        case checkAgain, showAll, turnOffSafeMode
        case saveBackup                 // 0.22: the weekly backup reminder
        /// 0.21 review: the account whose password was refused (nil = not known: the first one that needs it).
        case signIn(String?)
        var title: String {
            switch self {
            case .checkAgain: return "Check again"
            case .signIn:
                #if os(macOS)
                return "Settings"
                #else
                return "Sign in"
                #endif
            case .showAll: return "Show all"
            case .turnOffSafeMode: return "Turn off"
            case .saveBackup: return "Save now"
            }
        }
    }
    var id = UUID()
    var kind: Kind
    var text: String
    var action: Action?
    var fromCheck = false            // said by a check for mail: the next good check takes it away
    var stays: Bool { kind == .problem || kind == .warning }
    var symbol: String {
        switch kind {
        case .problem: return "exclamationmark.octagon.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        }
    }
    var colour: Color {
        switch kind {
        case .problem: return .red
        case .warning: return .orange
        case .info: return .secondary
        case .success: return .green
        }
    }
}

/// Things the notices must remember that are not shown (an extension cannot hold stored values).
@MainActor enum NoticeMemory {
    static var held: Notice?                 // a problem that an info covers for a moment comes back after it
    static var dismissedCheck: String?       // a check problem the user closed is not shown again until a good check
    static var fade: Task<Void, Never>?
}

extension AppModel {
    /// Says something to the user (and to VoiceOver). `kind` decides the colour and whether it stays.
    func tell(_ text: String, _ kind: Notice.Kind = .info, action: Notice.Action? = nil, fromCheck: Bool = false) {
        guard !text.isEmpty else { return }
        if fromCheck, NoticeMemory.dismissedCheck == text { return }
        if let n = notice, n.text == text, n.kind == kind, n.stays { return }      // the same problem again (every check): said once
        if let n = notice, n.stays, !(kind == .problem || kind == .warning) { NoticeMemory.held = n }
        else { NoticeMemory.held = nil }
        let n = Notice(kind: kind, text: text, action: action, fromCheck: fromCheck)
        notice = n
        AccessibilityNotification.Announcement(text).post()
        NoticeMemory.fade?.cancel()
        guard !n.stays else { return }
        NoticeMemory.fade = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled, let self, self.notice?.id == n.id else { return }
            self.notice = NoticeMemory.held; NoticeMemory.held = nil
        }
    }

    /// A problem in plain words from any error ("Could not move the mail." + the plain reason).
    func tellProblem(_ lead: String?, _ error: Error, service: String? = nil) {
        let why = PlainErrors.sentence(error, service: service)
        tell([lead, why].compactMap { $0 }.joined(separator: " "), .problem, action: PlainErrors.needsSignIn(error) ? .signIn(nil) : nil)
    }

    func dismissNotice() {
        if let n = notice, n.fromCheck { NoticeMemory.dismissedCheck = n.text }
        // 0.22 review: the backup reminder counts as asked only when it was closed or used (not when another notice covered it).
        if notice?.action == .saveBackup { var s = settings; s.backupRemindedAt = Date(); settings = s }
        NoticeMemory.fade?.cancel()
        notice = NoticeMemory.held; NoticeMemory.held = nil
    }

    /// A good check takes away what an earlier check said.
    func clearCheckNotice() {
        NoticeMemory.dismissedCheck = nil
        if notice?.fromCheck == true { notice = NoticeMemory.held; NoticeMemory.held = nil }
        if NoticeMemory.held?.fromCheck == true { NoticeMemory.held = nil }
    }

    func runNoticeAction(_ a: Notice.Action) {
        dismissNotice()
        switch a {
        case .checkAgain: perform(.checkNow)
        case .signIn(let id): openSignIn(id)
        case .showAll: settings.unreadOnly = false
        case .turnOffSafeMode: settings.safeMode = false
        case .saveBackup:
            #if os(macOS)
            settingsTab = "safety"; wantsSettings = true
            #endif
            wantsBackup = true
            // 0.22 review: a wish nobody could take (another sheet was up) never pops up later by itself.
            Task { [weak self] in try? await Task.sleep(for: .seconds(3)); self?.wantsBackup = false }
        }
    }

    /// Opens the password field of that account (iPhone) or Settings › Accounts (Mac). Leaves the notice line alone.
    func openSignIn(_ id: String?) {
            settingsTab = "accounts"
            #if os(macOS)
            wantsSettings = true
            #else
            // 0.21 review (H2): the password field of THAT account — never "Add account", which refuses an address already there.
            let needs = id ?? settings.accounts.first { signInRefused.contains($0.id) }?.id
                ?? settings.accounts.first { Keychain.password(accountID: $0.id) == nil }?.id
            if let needs, settings.accounts.contains(where: { $0.id == needs }) { wantsSignIn = needs }
            else if settings.accounts.isEmpty { wantsAddAccount = true }
            else { wantsSettings = true }
            #endif
    }

    /// U-M24: the words of an empty list (nil = the list has rows). "That is all for now" is only Go through's ending.
    var emptyListLine: String? {
        if isSearching { return conversations.isEmpty ? "No mail matches this search" : nil }
        if !conversations.isEmpty { return shownConversations.isEmpty ? "No unread mail" : nil }
        if isSyncing || firstLoadRetry != nil { return "Loading…" }
        return "No mail here"
    }
    /// True when the list is empty only because "Unread only" hides mail that was read.
    var emptyBecauseUnreadOnly: Bool { !isSearching && !conversations.isEmpty && shownConversations.isEmpty }

    /// U-M20: why an action cannot be done right now, in a few plain words (nil = it can, or there is nothing to say).
    func reasonCannot(_ action: MailAction) -> String? {
        guard !canPerform(action) else { return nil }
        let safe = "Safe mode is on — nothing is changed or sent."
        let needsMail = "Choose a mail first."
        let several = "This works on one conversation at a time."
        switch action {
        case .move, .putAway, .trash, .star, .markUnread, .reply, .replyAll, .forward:
            if settings.safeMode, selectedConversation != nil { return safe }
            if choosingSeveral { return several }
            return needsMail
        case .paragonTask, .addToCalendar, .copyLink, .sendToSubscriptions, .loadPictures, .everythingWithPerson:
            return choosingSeveral ? several : needsMail
        case .newMail: return settings.safeMode ? safe : "Add a mail account first."
        case .snooze:
            if choosingSeveral { return several }
            if isSearching { return "Snooze is off while you search." }
            return needsMail
        case .remindIfNoReply:
            if choosingSeveral { return several }
            if settings.safeMode { return safe }
            if selectedConversation == nil { return needsMail }
            return "Remind works when you wrote the last mail."
        case .undo: return "There is nothing to undo right now."
        case .blockSender:
            if choosingSeveral { return several }
            if settings.safeMode { return safe }
            if selectedConversation == nil { return needsMail }
            return "This sender is blocked already, or it is you."
        case .unsubscribe:
            if choosingSeveral { return several }
            if settings.safeMode { return safe }
            return "This mail has no way to unsubscribe."
        case .fileSenderAlways:
            if choosingSeveral { return several }
            if settings.safeMode { return safe }
            if selectedConversation == nil { return needsMail }
            return "This sender has a rule already, or it is you."
        case .switchAccount, .secondInbox:
            if sheet != nil || goingThrough { return "Close the open box first." }
            return "There is only one account."
        case .firstInbox:
            if sheet != nil || goingThrough { return "Close the open box first." }
            return "Add a mail account first."
        case .goThrough: return "There is no mail here to go through."
        default: return nil
        }
    }
}

/// The slim coloured line at the top of a window: what happened, an optional button, and Close.
struct NoticeBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if let n = model.notice {
            NoticeLine(notice: n, run: { model.runNoticeAction($0) }, close: { model.dismissNotice() })
        }
    }
}

/// One notice line, also used in the Write window (its own send and draft problems).
struct NoticeLine: View {
    let notice: Notice
    var run: (Notice.Action) -> Void = { _ in }
    let close: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: notice.symbol).foregroundStyle(notice.colour)
            Text(notice.text).font(.callout).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("notice-text")
            Spacer(minLength: 4)
            if let a = notice.action {
                Button(a.title) { run(a) }.buttonStyle(FilledButtonStyle(color: notice.kind == .problem ? .red : .orange))
                    .controlSize(.small).accessibilityIdentifier("notice-action")
            }
            Button { close() } label: { Label("Close", systemImage: "xmark").labelStyle(.titleAndIcon) }
                .buttonStyle(.borderless).controlSize(.small).accessibilityIdentifier("notice-close")
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(notice.kind == .info ? Color.secondary.opacity(0.12) : notice.colour.opacity(0.15))
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .contain).accessibilityIdentifier("notice")
    }
}

/// U-H2: while Safe mode is on, every main window says so — and why so much is grey.
struct SafeModeStrip: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.settings.safeMode {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill").foregroundStyle(.orange)
                Text("Safe mode is on — nothing is changed or sent.").font(.callout)
                Spacer(minLength: 4)
                Button("Turn off") { model.settings.safeMode = false }
                    .buttonStyle(FilledButtonStyle(color: .orange)).controlSize(.small).accessibilityIdentifier("safe-mode-off")
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color.orange.opacity(0.15))
            .overlay(alignment: .bottom) { Divider() }
            .accessibilityElement(children: .contain).accessibilityIdentifier("safe-mode-strip")
        }
    }
}
