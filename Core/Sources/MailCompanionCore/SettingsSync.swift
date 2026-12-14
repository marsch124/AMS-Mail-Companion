import Foundation

/// 0.10: settings travel between the Mac, iPhone and iPad through iCloud (key-value store, one JSON).
/// What belongs to ONE device stays on it: column widths, folders hidden, the menu bar, Safe mode, Search in,
/// and (0.21) what changes by mere use: the recent folders and "only mail not read yet".
/// 0.21: lists are joined item by item (a filing rule made on one device is never lost by a click on another),
/// and a few changes from another device are asked first (lock off, an account added or removed, a server changed).
public enum SettingsSync {
    /// The remote settings, with this device's own things kept.
    public static func applying(_ remote: AppSettings, onto local: AppSettings) -> AppSettings {
        var s = remote
        s.folderColumnWidth = local.folderColumnWidth; s.listColumnWidth = local.listColumnWidth
        s.foldersHidden = local.foldersHidden; s.safeMode = local.safeMode
        s.menuBarOn = local.menuBarOn; s.menuBarMark = local.menuBarMark; s.menuListSize = local.menuListSize
        s.searchField = local.searchField; s.searchPlace = local.searchPlace
        s.recentFolderIDs = local.recentFolderIDs; s.unreadOnly = local.unreadOnly
        // 0.22: the newer backup and reminder dates win, so a device that has not been updated yet never forgets a backup.
        if let l = local.lastBackupAt, l > (remote.lastBackupAt ?? .distantPast) { s.lastBackupAt = l; s.lastBackupLocked = local.lastBackupLocked }
        if let l = local.backupRemindedAt, l > (remote.backupRemindedAt ?? .distantPast) { s.backupRemindedAt = l }
        return s
    }

    /// True when the two differ in what travels (device-only things and reminder subjects do not count).
    public static func differ(_ a: AppSettings, _ b: AppSettings) -> Bool {
        let tb = travelling(b)
        return applying(travelling(a), onto: tb) != tb
    }

    /// What is sent to iCloud: no mail subjects (a reminder travels by its conversation key only), and the
    /// servers of iCloud and Gmail accounts as they must be.
    public static func travelling(_ s: AppSettings) -> AppSettings {
        var t = fixedHosts(s)
        for i in t.reminders.indices { t.reminders[i].subject = "" }
        return t
    }

    /// iCloud and Gmail accounts always talk to Apple's and Google's servers, whatever a synced file says.
    public static func fixedHosts(_ s: AppSettings) -> AppSettings {
        var t = s
        for i in t.accounts.indices {
            let a = t.accounts[i]
            let model: MailAccount
            switch a.kind {
            case .icloud: model = .icloud(address: a.address)
            case .gmail: model = .gmail(address: a.address)
            case .other: continue
            }
            t.accounts[i].imapHost = model.imapHost; t.accounts[i].imapPort = model.imapPort
            t.accounts[i].smtpHost = model.smtpHost; t.accounts[i].smtpPort = model.smtpPort
        }
        return t
    }

    public enum Step: Equatable { case nothing, takeRemote, sendLocal }
    /// At start and on every change from iCloud: who is newer? `localStamp` = when this device last changed or took settings.
    /// A device that never had settings (no stamp) always takes the remote ones; settings without accounts are never sent over real ones.
    public static func step(local: AppSettings, localStamp: Date?, remote: AppSettings?, remoteStamp: Date?) -> Step {
        guard let remote, let remoteStamp else { return local.accounts.isEmpty ? .nothing : .sendLocal }
        guard differ(remote, local) else { return .nothing }
        guard let localStamp else { return .takeRemote }
        if remoteStamp > localStamp { return .takeRemote }
        if local.accounts.isEmpty && !remote.accounts.isEmpty { return .takeRemote }
        return localStamp > remoteStamp ? .sendLocal : .nothing
    }

    // MARK: Joining two sets (0.21)

    /// Joins the newer set (`winner`) with the other one. Single values come from the winner; the lists that matter
    /// (accounts, filing rules, blocked senders, answers, keys, favourites, snoozes, reminders) are joined item by item:
    /// an item added on either side stays, an item removed on one side (and unchanged on the other) goes, and when both
    /// have it the winner's version counts. `base` = the set both devices last agreed on; without one nothing is removed.
    public static func merge(winner: AppSettings, other: AppSettings, base: AppSettings?) -> AppSettings {
        var s = winner
        s.accounts = list(winner.accounts, other.accounts, base?.accounts, id: \.id)
        s.filingRules = list(winner.filingRules, other.filingRules, base?.filingRules, id: \.id)
        s.blockedSenders = list(winner.blockedSenders, other.blockedSenders, base?.blockedSenders, id: { $0 })
        s.standardAnswers = list(winner.standardAnswers, other.standardAnswers, base?.standardAnswers, id: \.id)
        s.favouriteFolderIDs = list(winner.favouriteFolderIDs, other.favouriteFolderIDs, base?.favouriteFolderIDs, id: { $0 })
        s.snoozed = list(winner.snoozed, other.snoozed, base?.snoozed, id: \.threadKey)
        s.reminders = list(winner.reminders, other.reminders, base?.reminders, id: \.threadKey)
        func pairs(_ k: [String: KeyStroke]) -> [KeyPair] { k.map { KeyPair(name: $0.key, stroke: $0.value) }.sorted { $0.name < $1.name } }
        let keys = list(pairs(winner.keys), pairs(other.keys), base.map { pairs($0.keys) }, id: \.name)
        s.keys = Dictionary(keys.map { ($0.name, $0.stroke) }, uniquingKeysWith: { a, _ in a })
        return s
    }
    private struct KeyPair: Equatable { var name: String; var stroke: KeyStroke }

    /// 0.21 review (L1): the first meeting after the update has no agreed set yet. Then the older side counts as the agreed
    /// set, so the newer side wins whole (as before 0.21): what was removed there is not brought back by the older device.
    public static func firstBase(localIsNewer: Bool, local: AppSettings, remote: AppSettings) -> AppSettings {
        travelling(localIsNewer ? remote : local)
    }

    static func list<T: Equatable>(_ winner: [T], _ other: [T], _ base: [T]?, id: (T) -> String) -> [T] {
        let w = Set(winner.map(id)), o = Set(other.map(id))
        guard let base else { return winner + other.filter { !w.contains(id($0)) } }
        let b = Dictionary(base.map { (id($0), $0) }, uniquingKeysWith: { a, _ in a })
        var out: [T] = []
        for x in winner {
            let k = id(x)
            if o.contains(k) || b[k] == nil || b[k] != x { out.append(x) }   // both have it, new here, or changed here after the other removed it
        }
        for x in other where !w.contains(id(x)) {
            let k = id(x)
            if b[k] == nil || b[k] != x { out.append(x) }                   // new there, or changed there after the winner removed it
        }
        return out
    }

    // MARK: Asked first (0.21)

    /// Changes from another device that this device asks about before taking them: "Your other device wants to …".
    public static func questions(from local: AppSettings, to incoming: AppSettings) -> [String] {
        var out: [String] = []
        if local.appLock && !incoming.appLock { out.append("turn the lock off") }
        for a in incoming.accounts where !local.accounts.contains(where: { $0.id == a.id }) { out.append("add the account \(a.address)") }
        for a in local.accounts where !incoming.accounts.contains(where: { $0.id == a.id }) { out.append("remove the account \(a.address) from here") }
        for a in incoming.accounts {
            guard let l = local.accounts.first(where: { $0.id == a.id }) else { continue }
            if l.imapHost != a.imapHost || l.imapPort != a.imapPort || l.smtpHost != a.smtpHost || l.smtpPort != a.smtpPort || l.username != a.username {
                out.append("change the mail server of \(a.address)")
            }
        }
        return out
    }

    /// The incoming set without the changes that are asked first: the lock stays on, the accounts stay as they are here
    /// (only their name, colour and "Your name" may change).
    public static func withoutAsked(_ incoming: AppSettings, local: AppSettings) -> AppSettings {
        var s = incoming
        if local.appLock { s.appLock = true }
        s.accounts = local.accounts.map { l in
            guard var a = incoming.accounts.first(where: { $0.id == l.id }) else { return l }
            a.imapHost = l.imapHost; a.imapPort = l.imapPort; a.smtpHost = l.smtpHost; a.smtpPort = l.smtpPort; a.username = l.username
            return a
        }
        return s
    }

    /// Reminders that came without their subject get it back from this device, when it knows it.
    public static func keepingSubjects(_ s: AppSettings, from local: AppSettings) -> AppSettings {
        var t = s
        let known = Dictionary(local.reminders.map { ($0.threadKey, $0.subject) }, uniquingKeysWith: { a, _ in a })
        for i in t.reminders.indices where t.reminders[i].subject.isEmpty { t.reminders[i].subject = known[t.reminders[i].threadKey] ?? "" }
        return t
    }
}

/// 0.21: the settings' safety copies. One at most per hour (a click no longer burns them); the 6 newest stay, and so does
/// the newest of each of the last 7 days — so an older good state can always be found.
public enum SafetyCopyRules {
    public static let minimumGap: TimeInterval = 3600
    /// Write a new safety copy now?
    public static func shouldWrite(newest: Date?, now: Date) -> Bool {
        guard let newest else { return true }
        return now.timeIntervalSince(newest) >= minimumGap || newest > now
    }
    /// Which copies stay (by their date).
    public static func keep(_ dates: [Date], now: Date, calendar: Calendar = .current) -> Set<Date> {
        let sorted = dates.sorted(by: >)
        var keep = Set(sorted.prefix(6))
        var days = Set<DateComponents>()
        for d in sorted where now.timeIntervalSince(d) < 7 * 86400 {
            if days.insert(calendar.dateComponents([.year, .month, .day], from: d)).inserted { keep.insert(d) }
        }
        return keep
    }
}

/// 0.21: what "remove the mail copy on this device" takes away. Names only, so it can be checked without the disk.
public enum LocalCopyRules {
    /// Files in the app's folder that hold mail text and are removed whole: the drafts, the mails waiting to be sent
    /// later and the read / star changes not yet on the server (0.21 review). (The mail copy, mail.sqlite with its two journal files, stays open: it is emptied and its free space cleared.)
    public static func mailFiles(in names: [String]) -> [String] {
        names.filter { ["drafts.json", "scheduled.json", "pending-changes.json"].contains($0) }
    }
    /// The folder of sender pictures, beside the mail copy.
    public static let pictureFolder = "Sender Pictures"
    /// The settings after an account's mail copy is gone: its snoozes, reminders, favourites and recent folders go too.
    /// Filing rules stay (they are the user's own work; without the account they simply do nothing).
    /// 0.21 review: a conversation is shared by both accounts when it has mail in both — `stillUsed` (the conversations
    /// that still have mail of another account) keep their snooze and reminder.
    public static func settings(_ s: AppSettings, without accountID: String, threadKeys: Set<String>, stillUsed: Set<String> = []) -> AppSettings {
        var t = s
        let prefix = accountID + "|"
        let gone = threadKeys.subtracting(stillUsed)
        t.snoozed.removeAll { gone.contains($0.threadKey) }
        t.reminders.removeAll { gone.contains($0.threadKey) }
        t.favouriteFolderIDs.removeAll { $0.hasPrefix(prefix) }
        t.recentFolderIDs.removeAll { $0.hasPrefix(prefix) }
        return t
    }
}
