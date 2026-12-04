import Foundation
import Security

/// App passwords live here and nowhere else — never in the settings file, never in a log.
/// 0.10: kept in iCloud Keychain (synchronizable), so the iPhone and iPad get them from the Mac by themselves.
/// A password kept by an older Mac version (this Mac only) is copied into iCloud Keychain the first time it is read.
enum Keychain {
    static let service = "com.schabbauer.AMSMailCompanion.account"

    private static func base(_ accountID: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: accountID]
    }
    private static func synced(_ accountID: String) -> [String: Any] {
        var q = base(accountID)
        q[kSecAttrSynchronizable as String] = kCFBooleanTrue
        q[kSecUseDataProtectionKeychain as String] = true
        return q
    }

    static func save(password: String, accountID: String) -> Bool {
        delete(accountID: accountID)
        var q = synced(accountID); q[kSecValueData as String] = Data(password.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        if SecItemAdd(q as CFDictionary, nil) == errSecSuccess { return true }
        // A copy without the iCloud Keychain right (a test copy): this device only, as before 0.10.
        var local = base(accountID); local[kSecValueData as String] = Data(password.utf8)
        return SecItemAdd(local as CFDictionary, nil) == errSecSuccess
    }

    static func password(accountID: String) -> String? {
        if let p = read(synced(accountID)) { return p }
        guard let old = read(base(accountID)) else { return nil }
        // Kept by an older version on this Mac only: copy it into iCloud Keychain once (the old one is left as it is).
        var q = synced(accountID); q[kSecValueData as String] = Data(old.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        _ = SecItemAdd(q as CFDictionary, nil)
        return old
    }

    private static func read(_ query: [String: Any]) -> String? {
        var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    @discardableResult static func delete(accountID: String) -> Bool {
        let a = SecItemDelete(synced(accountID) as CFDictionary) == errSecSuccess
        let b = SecItemDelete(base(accountID) as CFDictionary) == errSecSuccess
        return a || b
    }

    /// "Sign out everywhere" (0.17): every copy of this account's password — on this device and in iCloud Keychain.
    @discardableResult static func deleteEverywhere(accountID: String) -> Bool {
        var any = base(accountID)
        any[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        any[kSecUseDataProtectionKeychain as String] = true
        let a = SecItemDelete(any as CFDictionary) == errSecSuccess
        var plain = base(accountID); plain[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        let b = SecItemDelete(plain as CFDictionary) == errSecSuccess
        return delete(accountID: accountID) || a || b
    }
}
