import SwiftUI
import MailCompanionCore

/// 0.21 (U-H3): read and star changes are told to the server and CHECKED. One that did not arrive is kept (here and in
/// pending-changes.json next to the drafts), tried again at every check, and laid over what a check brings, so the
/// user's change is never flipped back. The user is told once, in plain words.
extension AppModel {
    static var pendingURL: URL { ComposeState.fileURL.deletingLastPathComponent().appendingPathComponent("pending-changes.json") }

    /// The device copy was already changed by the caller; this tells the server and keeps the wish until it is taken.
    func changeOnServer(_ flag: PendingFlagChange.Flag, _ value: Bool, _ messages: [MailMessage]) {
        guard !settings.safeMode, !messages.isEmpty else { return }
        for (accountID, group) in Dictionary(grouping: messages, by: \.accountID) {
            let change = PendingFlagChange(accountID: accountID, messages: group, flag: flag, value: value)
            pendingFlags = PendingFlagRules.adding(change, to: pendingFlags)
            Task { [weak self] in await self?.send(change) }
        }
        savePendingFlags()
    }

    /// Tries one change on the server. True = done (it leaves the list).
    @discardableResult
    private func send(_ change: PendingFlagChange) async -> Bool {
        guard let t = transport(for: change.accountID) else { return false }
        do {
            switch change.flag {
            case .read: try await t.setRead(change.value, change.messages)
            case .starred: try await t.setStarred(change.value, change.messages)
            }
            pendingFlags.removeAll { $0.id == change.id }
            savePendingFlags()
            return true
        } catch {
            guard let i = pendingFlags.firstIndex(where: { $0.id == change.id }), !pendingFlags[i].told else { return false }
            pendingFlags[i].told = true; savePendingFlags()
            let name = account(change.accountID)?.name ?? "the server"
            let what: String
            switch (change.flag, change.value) {
            case (.read, true): what = "that you read this"
            case (.read, false): what = "that this is not read"
            case (.starred, true): what = "about the star"
            case (.starred, false): what = "that the star is off"
            }
            tell("Could not tell \(name) \(what). I will try again.", .warning,
                 action: PlainErrors.needsSignIn(error) ? .signIn : nil)
            return false
        }
    }

    /// At the start of every check: what the server has not taken yet is tried again.
    func retryPendingFlags() async {
        if pendingFlags.isEmpty { loadPendingFlags() }
        for change in pendingFlags { await send(change) }
    }

    /// After a check: the wishes still waiting are laid over what the server said, so nothing flips back.
    func overlayPendingFlags() {
        guard !pendingFlags.isEmpty else { return }
        let folderIDs = Set(pendingFlags.flatMap { $0.messages.map(\.folderID) })
        let here = folderIDs.flatMap { (try? store.messages(inFolder: $0)) ?? [] }
        let fix = PendingFlagRules.overlay(pendingFlags, on: here)
        if !fix.isEmpty { try? store.save(messages: fix) }
    }

    private func savePendingFlags() {
        guard !isDemo else { return }
        let url = Self.pendingURL
        if pendingFlags.isEmpty { try? FileManager.default.removeItem(at: url); return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(pendingFlags).write(to: url, options: .atomic)
    }

    private func loadPendingFlags() {
        guard !isDemo, let data = try? Data(contentsOf: Self.pendingURL),
              let saved = try? JSONDecoder().decode([PendingFlagChange].self, from: data) else { return }
        pendingFlags = saved
    }
}
