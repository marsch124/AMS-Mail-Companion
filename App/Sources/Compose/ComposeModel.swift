import SwiftUI
import MailCompanionCore

/// Things the compose lane must remember that `AppModel` has no room for (timers, the save timer).
@MainActor
final class ComposeState {
    static let shared = ComposeState()
    var saveTask: Task<Void, Never>?
    var waiting: [String: Task<Void, Never>] = [:]     // draft id → the Undo-send countdown
    var stepToDraft: [UUID: String] = [:]               // undoStep id → draft id
    static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("AMS Mail Companion", isDirectory: true).appendingPathComponent("drafts.json")
    }
}

extension AppModel {
    // MARK: Starting

    /// Reply, Reply to all, Forward and Write: builds the draft; RootView then opens its window.
    func beginWriting(_ action: MailAction) {
        guard !settings.safeMode else { status = "Safe mode is on — nothing is sent"; return }
        let newest = selectedConversation?.newest
        let mine = accounts.map(\.address)
        let body = newest.flatMap { bodies[$0.id] }
        var draft: OutgoingMail
        switch action {
        case .reply, .replyAll:
            guard let m = newest else { return }
            draft = ComposeRules.reply(to: m, body: body, all: action == .replyAll, myAddresses: mine)
        case .forward:
            guard let m = newest else { return }
            draft = ComposeRules.forward(m, body: body, myAddresses: mine)
        default:
            guard let id = ComposeRules.fromAccount(for: nil, accounts: accounts) else { return }
            draft = OutgoingMail(accountID: id)
        }
        // Reply and Forward write from the account the mail arrived in; Write from the one being looked at, else the first.
        if action == .newMail, let folder = selectedFolder, accounts.contains(where: { $0.id == folder.accountID }) { draft.accountID = folder.accountID }
        drafts.append(draft)
        saveDraftsSoon()
    }

    // MARK: Drafts

    func draft(id: String) -> OutgoingMail? { drafts.first { $0.id == id } }

    func update(draft: OutgoingMail) {
        guard let i = drafts.firstIndex(where: { $0.id == draft.id }), drafts[i] != draft else { return }
        drafts[i] = draft
        saveDraftsSoon()
    }

    func discard(draftID: String) {
        drafts.removeAll { $0.id == draftID }
        saveDraftsSoon()
    }

    /// "Save as draft and close": a copy goes to the account's Drafts folder; the Mac keeps it until that worked.
    func saveAsDraft(draftID: String) {
        guard let mail = draft(id: draftID) else { return }
        guard !isDemo, let account = account(mail.accountID), let t = transport(for: mail.accountID) else { discard(draftID: draftID); return }
        Task { [weak self] in
            do { try await t.saveDraft(mail, from: account); self?.discard(draftID: draftID); self?.status = "Draft saved in \(account.name)" }
            catch { self?.status = "Could not save the draft in \(account.name) — it is kept on this Mac" }
        }
        // The window closes now; the draft stays in the list (and on disk) until the server has it.
    }

    // MARK: Sending

    /// Checks the mail, then holds it for `settings.undoSeconds` (Undo) and really sends it when the time is over.
    @discardableResult
    func send(draftID: String, ignoreWarnings: Bool = false) -> MailProblems {
        guard let mail = draft(id: draftID) else { return MailProblems() }
        let found = ComposeRules.problems(mail)
        guard !settings.safeMode else { return MailProblems(blocking: ["Safe mode is on — nothing is sent"]) }
        guard found.blocking.isEmpty, found.warnings.isEmpty || ignoreWarnings else { return found }
        let state = ComposeState.shared
        drafts.removeAll { $0.id == draftID }
        pendingSends.append(mail)
        let seconds = max(settings.undoSeconds, 0)
        let first = mail.to.first?.display.split(separator: " ").first.map(String.init) ?? "them"
        let step = UndoableStep(kind: .sent, messages: [], words: "Sending to \(first)…", until: Date().addingTimeInterval(TimeInterval(seconds)))
        undoStep = step
        state.stepToDraft[step.id] = mail.id
        state.waiting[mail.id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            state.waiting[mail.id] = nil
            await self.deliver(mail, step: step.id)
        }
        saveDraftsSoon()
        return found
    }

    private func deliver(_ mail: OutgoingMail, step: UUID) async {
        defer {
            ComposeState.shared.stepToDraft[step] = nil
            if undoStep?.id == step { undoStep = nil }
        }
        let account = account(mail.accountID)
        do {
            guard !settings.safeMode, let account, let t = transport(for: mail.accountID) else { throw SendFailure.notAllowed }
            try await t.send(mail, from: account)
            pendingSends.removeAll { $0.id == mail.id }
            saveDraftsSoon()
            status = "Sent to \(mail.to.first?.display ?? "them")"
            if !isDemo, let sent = folder(.sent, account: account.id) { await sync(folderIDs: [sent.id]) }
        } catch {
            pendingSends.removeAll { $0.id == mail.id }
            drafts.append(mail)
            saveDraftsSoon()
            status = "Could not send — the mail is back in your drafts window"
        }
    }
    private enum SendFailure: Error { case notAllowed }

    /// Undo while the seconds run: the mail comes back as an open draft.
    func undoSend() {
        guard let step = undoStep, case .sent = step.kind, let id = ComposeState.shared.stepToDraft[step.id],
              let task = ComposeState.shared.waiting[id], let mail = pendingSends.first(where: { $0.id == id }) else { return }
        task.cancel()
        ComposeState.shared.waiting[id] = nil
        ComposeState.shared.stepToDraft[step.id] = nil
        pendingSends.removeAll { $0.id == id }
        undoStep = nil
        drafts.append(mail)
        saveDraftsSoon()
        status = "Not sent — the mail is back in your drafts window"
    }

    /// True (and done) when the Undo was about a send; main's `undo()` calls this first.
    func undoHandlesSend() -> Bool {
        guard let step = undoStep, case .sent = step.kind else { return false }
        undoSend()
        return true
    }

    // MARK: On disk

    /// Drafts (and mails waiting out Undo) are kept as JSON, so a crash loses nothing. Saved about a second after a change.
    func saveDraftsSoon() {
        let state = ComposeState.shared
        state.saveTask?.cancel()
        state.saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            self.writeDraftsNow()
        }
    }

    func writeDraftsNow() {
        let url = ComposeState.fileURL
        let all = drafts + pendingSends
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if all.isEmpty { try? FileManager.default.removeItem(at: url); return }
            try JSONEncoder().encode(all).write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch { status = "Could not keep your drafts on this Mac" }
    }

    /// Main calls this once at start: drafts from last time open again (a crash loses nothing).
    func loadSavedDrafts() {
        guard let data = try? Data(contentsOf: ComposeState.fileURL), let saved = try? JSONDecoder().decode([OutgoingMail].self, from: data) else { return }
        for d in saved where !drafts.contains(where: { $0.id == d.id }) { drafts.append(d) }
    }
}
