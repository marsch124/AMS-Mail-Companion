import Foundation
import CryptoKit
import CommonCrypto
import Security

public enum BackupLockError: Error { case couldNotLock }

/// 0.17 security: when to lock, the FileVault words, and the file that keeps rules and answers.
public enum LockRules {
    /// Lock again when the app was away longer than `after` seconds (60 on the Mac, 0 on the iPhone). Never when the lock is off.
    public static func shouldLock(enabled: Bool, leftAt: Date?, now: Date, after: TimeInterval) -> Bool {
        guard enabled, let left = leftAt else { return false }
        return now.timeIntervalSince(left) > after
    }
}

public enum SecurityWords {
    /// 0.21 review (L7): what "Keep passwords on this device only" did, naming the accounts — true words when a move failed.
    /// `failed`: accounts whose password could not be moved; `notPutBack`: moved before the failure and could not be put back.
    public static func passwordsMoved(toThisDevice on: Bool, failed: [String], notPutBack: [String], device: String) -> String {
        let there = on ? "on \(device) only" : "in your iCloud Keychain"
        if failed.isEmpty { return "Passwords are now kept \(there)." }
        func names(_ n: [String]) -> String { n.count < 2 ? (n.first ?? "") : n.dropLast().joined(separator: ", ") + " and " + n.last! }
        var line = "Could not move the password of \(names(failed)), so the switch stays as it was."
        if notPutBack.isEmpty { line += " Nothing was changed." }
        else { line += " The password of \(names(notPutBack)) is now kept \(there) — switch again to bring it back." }
        return line + " Try again."
    }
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
    /// Which parts the file really holds (and could be read). Only these replace anything; the others stay as they are.
    public var present: Set<String> = Set(Part.allCases.map(\.rawValue))
    public enum Part: String, CaseIterable, Sendable { case filingRules, blockedSenders, standardAnswers, keys, favouriteFolderIDs }

    public init() {}
    public init(from s: AppSettings) {
        filingRules = s.filingRules; blockedSenders = s.blockedSenders; standardAnswers = s.standardAnswers
        keys = s.keys; favouriteFolderIDs = s.favouriteFolderIDs
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decode(Int.self, forKey: .version)) ?? 1
        var found = Set<String>()
        if let v = try? c.decode([FilingRule].self, forKey: .filingRules) { filingRules = v; found.insert("filingRules") }
        if let v = try? c.decode([String].self, forKey: .blockedSenders) { blockedSenders = v; found.insert("blockedSenders") }
        if let v = try? c.decode([StandardAnswer].self, forKey: .standardAnswers) { standardAnswers = v; found.insert("standardAnswers") }
        if let v = try? c.decode([String: KeyStroke].self, forKey: .keys) { keys = v; found.insert("keys") }
        if let v = try? c.decode([String].self, forKey: .favouriteFolderIDs) { favouriteFolderIDs = v; found.insert("favouriteFolderIDs") }
        present = found
    }
    enum CodingKeys: String, CodingKey { case version, filingRules, blockedSenders, standardAnswers, keys, favouriteFolderIDs }

    public func encoded() throws -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; return try e.encode(self)
    }
    /// Nil when the file is not a backup of this kind at all.
    public static func decode(_ data: Data) -> SettingsBackup? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              obj.keys.contains(where: { ["filingRules", "blockedSenders", "standardAnswers", "keys", "favouriteFolderIDs"].contains($0) }) else { return nil }
        return try? JSONDecoder().decode(SettingsBackup.self, from: data)
    }
    // MARK: 0.21: a file locked with a password (optional)

    /// A locked file = this line, 16 random bytes (salt), then the file sealed with AES-GCM.
    public static let protectedMagic = Data("AMSMC-PROTECTED-1\n".utf8)
    public static let minimumPasswordLength = 8
    static let rounds: UInt32 = 600_000
    static let saltLength = 16

    public static func isProtected(_ data: Data) -> Bool { data.starts(with: protectedMagic) }

    /// The one-line reason the main button cannot be used yet, or nil when the two passwords may be used.
    public static func passwordProblem(_ password: String, again: String) -> String? {
        if password.count < minimumPasswordLength { return "The password needs at least \(minimumPasswordLength) characters." }
        if password != again { return "The two passwords are not the same." }
        return nil
    }

    /// The file locked with this password. The password itself is never written anywhere.
    public func protected(password: String) throws -> Data {
        var salt = Data(count: Self.saltLength)
        let ok = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, Self.saltLength, $0.baseAddress!) }
        guard ok == errSecSuccess, let key = Self.key(password: password, salt: salt) else { throw BackupLockError.couldNotLock }
        guard let sealed = try AES.GCM.seal(try encoded(), using: key).combined else { throw BackupLockError.couldNotLock }
        return Self.protectedMagic + salt + sealed
    }

    /// The plain file inside a locked one. Nil when the password is wrong or the file is damaged (never a crash).
    public static func open(_ data: Data, password: String) -> Data? {
        guard isProtected(data), data.count > protectedMagic.count + saltLength + 28 else { return nil }
        let rest = data.dropFirst(protectedMagic.count)
        let salt = Data(rest.prefix(saltLength)), sealed = Data(rest.dropFirst(saltLength))
        guard let key = key(password: password, salt: salt),
              let box = try? AES.GCM.SealedBox(combined: sealed) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }

    /// PBKDF2-HMAC-SHA256, 600,000 rounds, 32-byte key.
    static func key(password: String, salt: Data) -> SymmetricKey? {
        let pw = Array(password.utf8)
        guard !pw.isEmpty, !salt.isEmpty else { return nil }
        var out = [UInt8](repeating: 0, count: 32)
        let status = salt.withUnsafeBytes { s in
            pw.withUnsafeBufferPointer { p in
                p.baseAddress!.withMemoryRebound(to: CChar.self, capacity: max(pw.count, 1)) { pp in
                    CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pp, pw.count,
                                         s.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                         CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds, &out, out.count)
                }
            }
        }
        guard status == Int32(kCCSuccess) else { return nil }
        return SymmetricKey(data: out)
    }

    /// Puts these into the settings; everything else (accounts, look …) stays as it is.
    public func apply(to s: inout AppSettings) {
        if present.contains("filingRules") { s.filingRules = filingRules }
        if present.contains("blockedSenders") { s.blockedSenders = blockedSenders }
        if present.contains("standardAnswers") { s.standardAnswers = standardAnswers }
        if present.contains("keys") { s.keys = keys }
        if present.contains("favouriteFolderIDs") { s.favouriteFolderIDs = favouriteFolderIDs }
    }

    /// The words of the question before a restore: what is replaced (with the numbers now and in the file) and what stays.
    public func question(now s: AppSettings) -> String {
        func line(_ name: String, _ key: String, _ now: Int, _ file: Int) -> (Bool, String) {
            present.contains(key) ? (true, "\(name): \(now) now → \(file) from the file") : (false, name)
        }
        let all = [line("Filing rules", "filingRules", s.filingRules.count, filingRules.count),
                   line("Blocked senders", "blockedSenders", s.blockedSenders.count, blockedSenders.count),
                   line("Standard answers", "standardAnswers", s.standardAnswers.count, standardAnswers.count),
                   line("Your own keys", "keys", s.keys.count, keys.count),
                   line("Favourite folders", "favouriteFolderIDs", s.favouriteFolderIDs.count, favouriteFolderIDs.count)]
        let replaced = all.filter(\.0).map(\.1), kept = all.filter { !$0.0 }.map(\.1)
        var t = replaced.isEmpty ? "Nothing in this file can be used." : "These are replaced — " + replaced.joined(separator: "; ") + "."
        if !kept.isEmpty { t += " Not in the file, so they stay as they are: " + kept.joined(separator: ", ") + "." }
        return t
    }
}
