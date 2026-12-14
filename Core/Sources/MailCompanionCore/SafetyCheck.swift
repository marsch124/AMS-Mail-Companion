import Foundation

/// 0.22: the safety check — lock, passwords, backup — in one place, and the weekly reminder to save the backup.
public enum BackupCare {
    public static let week: TimeInterval = 7 * 24 * 3600
    /// When this run of the app started (the reminder waits 2 minutes for iCloud).
    public static let appStarted = Date()

    /// Due when the reminder is on, the last backup is a week old or older (or there is none),
    /// and the reminder was not shown in the last week.
    public static func isDue(_ s: AppSettings, now: Date) -> Bool {
        guard s.backupReminder else { return false }
        if let b = s.lastBackupAt, now.timeIntervalSince(b) < week { return false }
        if let r = s.backupRemindedAt, now.timeIntervalSince(r) < week { return false }
        return true
    }

    /// The words of the reminder notice.
    public static func reminder(_ s: AppSettings, now: Date) -> String {
        guard let b = s.lastBackupAt else { return "Your rules and answers have no saved copy yet. Save one, locked with your password." }
        return "Your rules and answers were last saved \(age(b, now: now)). Save a fresh copy, locked with your password."
    }

    /// "today", "yesterday", "3 days ago", "2 weeks ago", "5 months ago".
    public static func age(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return "today"
        case 1: return "yesterday"
        case 2..<14: return "\(days) days ago"
        case 14..<60: return "\(days / 7) weeks ago"
        default: return "\(days / 30) months ago"
        }
    }
}

public struct SafetyCheckRow: Identifiable, Equatable, Sendable {
    public enum Part: String, Sendable { case lock, passwords, backup }
    public var part: Part
    public var title: String
    public var line: String
    public var good: Bool          // true: green shield with a tick; false: orange shield — worth a look
    public var id: String { part.rawValue }
}

public enum SafetyCheck {
    /// `device`: "this Mac" / "this iPhone"; `signedIn`: accounts whose password is there and was not refused.
    public static func rows(_ s: AppSettings, canLock: Bool, deviceOnly: Bool, device: String,
                            signedIn: Int, now: Date, calendar: Calendar = .current) -> [SafetyCheckRow] {
        let lock: SafetyCheckRow
        if !s.appLock { lock = .init(part: .lock, title: "Lock", line: "Off — anyone at your unlocked \(device.replacingOccurrences(of: "this ", with: "")) can read your mail.", good: false) }
        else if !canLock { lock = .init(part: .lock, title: "Lock", line: "On, but \(device) has no passcode, so it cannot ask.", good: false) }
        else { lock = .init(part: .lock, title: "Lock", line: "On — the app asks for you before it shows mail.", good: true) }

        let total = s.accounts.count
        var where_ = deviceOnly ? "On \(device) only, in its Keychain — never in a file." : "In your iCloud Keychain, encrypted — never in a file."
        var good = true
        if total > 0, signedIn < total {
            let missing = total - signedIn
            where_ += " \(missing) of \(total) account\(total == 1 ? "" : "s") need\(missing == 1 ? "s" : "") the password again."
            good = false
        }
        let passwords = SafetyCheckRow(part: .passwords, title: "Passwords", line: where_, good: good)

        let backup: SafetyCheckRow
        if let b = s.lastBackupAt {
            let age = BackupCare.age(b, now: now, calendar: calendar)
            let old = now.timeIntervalSince(b) >= BackupCare.week
            let how = s.lastBackupLocked ? "locked with your password" : "without a password"
            backup = .init(part: .backup, title: "Backup", line: "Saved \(age), \(how).", good: !old && s.lastBackupLocked)
        } else {
            backup = .init(part: .backup, title: "Backup", line: "Never saved — your rules and answers have no copy.", good: false)
        }
        return [lock, passwords, backup]
    }
}
