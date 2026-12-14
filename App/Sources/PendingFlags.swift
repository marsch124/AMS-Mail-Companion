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
    /// 0.21 review: mails that still carry a stand-in number are never sent under it (the server would say "done" and do
    /// nothing). They wait, and after the next check are matched by Message-ID to the server's own numbers.
    @discardableResult
    private func send(_ change: PendingFlagChange) async -> Bool {
        guard let t = transport(for: change.accountID) else { return false }
        var c = change
        if c.targets.contains(where: \.isStandIn) {
            let here = Set(c.targets.filter(\.isStandIn).map(\.folderID)).flatMap { (try? store.messages(inFolder: $0)) ?? [] }
            c = PendingFlagRules.resolved(c, in: here)
        }
        let ready = c.targets.filter { !$0.isStandIn }
        let waiting = c.targets.filter(\.isStandIn)
        do {
            if !ready.isEmpty {
                switch c.flag {
                case .read: try await t.setRead(c.value, ready.map(\.bareMessage))
                case .starred: try await t.setStarred(c.value, ready.map(\.bareMessage))
                }
            }
            if let i = pendingFlags.firstIndex(where: { $0.id == change.id }) {
                if waiting.isEmpty { pendingFlags.remove(at: i) } else { pendingFlags[i].targets = waiting }
                savePendingFlags()
            }
            return waiting.isEmpty
        } catch {
            guard let i = pendingFlags.firstIndex(where: { $0.id == change.id }) else { return false }
            pendingFlags[i].targets = c.targets            // keep what was found by Message-ID
            if pendingFlags[i].told { savePendingFlags(); return false }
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
                 action: PlainErrors.needsSignIn(error) ? .signIn(change.accountID) : nil)
            return false
        }
    }

    /// At the start of every check: what the server has not taken yet is tried again. `onlyWaiting` (after a check):
    /// only the wishes that waited for the server's numbers of a just-moved mail.
    func retryPendingFlags(onlyWaiting: Bool = false) async {
        if pendingFlags.isEmpty { loadPendingFlags() }
        for change in pendingFlags where !onlyWaiting || change.targets.contains(where: \.isStandIn) { await send(change) }
    }

    /// 0.21 review: the wishes of a removed account (or of every account, when the whole mail copy goes) go with it.
    func dropPendingFlags(account id: String?) {
        if pendingFlags.isEmpty { loadPendingFlags() }
        pendingFlags.removeAll { id == nil || $0.accountID == id }
        savePendingFlags()
    }

    /// After a check: the wishes still waiting are laid over what the server said, so nothing flips back.
    func overlayPendingFlags() {
        guard !pendingFlags.isEmpty else { return }
        let folderIDs = Set(pendingFlags.flatMap { $0.targets.map(\.folderID) })
        let here = folderIDs.flatMap { (try? store.messages(inFolder: $0)) ?? [] }
        let fix = PendingFlagRules.overlay(pendingFlags, on: here)
        if !fix.isEmpty { try? store.save(messages: fix) }
    }

    private func savePendingFlags() {
        guard !isDemo else { return }
        let url = Self.pendingURL
        if pendingFlags.isEmpty { try? FileManager.default.removeItem(at: url); return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(pendingFlags).write(to: url, options: SmallFileProtection.writeOptions)
    }

    private func loadPendingFlags() {
        guard !isDemo, let data = try? Data(contentsOf: Self.pendingURL),
              let saved = try? JSONDecoder().decode([PendingFlagChange].self, from: data) else { return }
        pendingFlags = saved
    }
}
