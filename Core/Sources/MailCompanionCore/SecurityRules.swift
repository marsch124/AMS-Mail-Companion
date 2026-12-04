import Foundation

/// 0.17 security: when to lock, the FileVault words, and the file that keeps rules and answers.
public enum LockRules {
    /// Lock again when the app was away longer than `after` seconds (60 on the Mac, 0 on the iPhone). Never when the lock is off.
    public static func shouldLock(enabled: Bool, leftAt: Date?, now: Date, after: TimeInterval) -> Bool {
        guard enabled, let left = leftAt else { return false }
        return now.timeIntervalSince(left) > after
    }
}

public enum SecurityWords {
    /// `nil` = could not be found out. Never claims "encrypted" when unknown.
    public static func fileVault(_ on: Bool?) -> String {
        switch on {
        case true?: return "Your Mac's disk is encrypted (FileVault)"
        case false?: return "FileVault is off: mail stored on this Mac is not protected if the Mac is lost"
        case nil: return "Cannot check FileVault from inside this app. Look in System Settings, Privacy & Security, FileVault."
        }
    }
}

/// The rules and answers in a file the user keeps (0.17). Never passwords, accounts or mail.
public struct SettingsBackup: Codable, Equatable, Sendable {
    public static let currentVersion = 1
    public var version = SettingsBackup.currentVersion
    public var filingRules: [FilingRule] = []
    public var blockedSenders: [String] = []
    public var standardAnswers: [StandardAnswer] = []
    public var keys: [String: KeyStroke] = [:]
    public var favouriteFolderIDs: [String] = []

    public init() {}
    public init(from s: AppSettings) {
        filingRules = s.filingRules; blockedSenders = s.blockedSenders; standardAnswers = s.standardAnswers
        keys = s.keys; favouriteFolderIDs = s.favouriteFolderIDs
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decode(Int.self, forKey: .version)) ?? 1
        filingRules = (try? c.decode([FilingRule].self, forKey: .filingRules)) ?? []
        blockedSenders = (try? c.decode([String].self, forKey: .blockedSenders)) ?? []
        standardAnswers = (try? c.decode([StandardAnswer].self, forKey: .standardAnswers)) ?? []
        keys = (try? c.decode([String: KeyStroke].self, forKey: .keys)) ?? [:]
        favouriteFolderIDs = (try? c.decode([String].self, forKey: .favouriteFolderIDs)) ?? []
    }

    public func encoded() throws -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; return try e.encode(self)
    }
    /// Nil when the file is not a backup of this kind at all.
    public static func decode(_ data: Data) -> SettingsBackup? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              obj.keys.contains(where: { ["filingRules", "blockedSenders", "standardAnswers", "keys", "favouriteFolderIDs"].contains($0) }) else { return nil }
        return try? JSONDecoder().decode(SettingsBackup.self, from: data)
    }
    /// Puts these into the settings; everything else (accounts, look …) stays as it is.
    public func apply(to s: inout AppSettings) {
        s.filingRules = filingRules; s.blockedSenders = blockedSenders; s.standardAnswers = standardAnswers
        s.keys = keys; s.favouriteFolderIDs = favouriteFolderIDs
    }
}
