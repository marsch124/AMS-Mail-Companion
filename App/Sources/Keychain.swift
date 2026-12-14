import Foundation
import Security

/// App passwords live here and nowhere else — never in the settings file, never in a log. (While the app is connected, the
/// mail library keeps the password in memory to sign in again; it never writes it anywhere either.)
/// 0.10: kept in iCloud Keychain (synchronizable, end-to-end encrypted by Apple), so the iPhone and iPad get them by themselves.
/// 0.21: "Keep passwords on this device only" (a switch per device, off by default): the password is kept only here
/// (never synced, readable only while this device is unlocked) and the other devices ask for it themselves.
/// A password kept by an older Mac version (this Mac only) is copied into iCloud Keychain the first time it is read
/// (unless this device keeps passwords to itself).
enum Keychain {
    static let service = "com.schabbauer.AMSMailCompanion.account"
    static let deviceOnlyKey = "passwordsThisDeviceOnly"

    /// This device's choice (UserDefaults: it never travels).
    static var deviceOnly: Bool { UserDefaults.standard.bool(forKey: deviceOnlyKey) }

    private static func base(_ accountID: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: accountID]
    }
    private static func synced(_ accountID: String) -> [String: Any] {
        var q = base(accountID)
        q[kSecAttrSynchronizable as String] = kCFBooleanTrue
        q[kSecUseDataProtectionKeychain as String] = true
        return q
    }
    private static func here(_ accountID: String) -> [String: Any] {
        var q = base(accountID)
        q[kSecAttrSynchronizable as String] = kCFBooleanFalse
        q[kSecUseDataProtectionKeychain as String] = true
        return q
    }

    private static func addSynced(_ password: String, _ accountID: String) -> Bool {
        var q = synced(accountID); q[kSecValueData as String] = Data(password.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    private static func addHere(_ password: String, _ accountID: String) -> Bool {
        SecItemDelete(here(accountID) as CFDictionary)
        var q = here(accountID); q[kSecValueData as String] = Data(password.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func save(password: String, accountID: String) -> Bool {
        // 0.21 review (M6): a device that keeps passwords to itself never touches the iCloud Keychain copy the other
        // devices use — before, every sign-in here (even a mistyped one) signed the iPhone out.
        if deviceOnly { SecItemDelete(base(accountID) as CFDictionary); return addHere(password, accountID) }
        delete(accountID: accountID)
        if addSynced(password, accountID) { return true }
        // A copy without the iCloud Keychain right (a test copy): this device only, as before 0.10.
        if addHere(password, accountID) { return true }
        var local = base(accountID); local[kSecValueData as String] = Data(password.utf8)
        return SecItemAdd(local as CFDictionary, nil) == errSecSuccess
    }

    static func password(accountID: String) -> String? {
        if deviceOnly { return read(here(accountID)) ?? read(base(accountID)) ?? read(synced(accountID)) }
        if let p = read(synced(accountID)) { return p }
        guard let old = read(here(accountID)) ?? read(base(accountID)) else { return nil }
        // Kept by an older version on this Mac only: copy it into iCloud Keychain once (the old one is left as it is).
        _ = addSynced(old, accountID)
        return old
    }

    private static func read(_ query: [String: Any]) -> String? {
        var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    /// Note: removing the synced copy removes it from iCloud Keychain, so from the user's other devices too.
    /// 0.21 review (M6): on a device that keeps passwords to itself only this device's copies go.
    @discardableResult static func delete(accountID: String) -> Bool {
        let a = !deviceOnly && SecItemDelete(synced(accountID) as CFDictionary) == errSecSuccess
        let h = SecItemDelete(here(accountID) as CFDictionary) == errSecSuccess
        let b = SecItemDelete(base(accountID) as CFDictionary) == errSecSuccess
        return a || h || b
    }

    /// "Sign out everywhere" (0.17) and "Remove account" (0.21): every copy of this account's password — on this device and in iCloud Keychain.
    @discardableResult static func deleteEverywhere(accountID: String) -> Bool {
        var any = base(accountID)
        any[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        any[kSecUseDataProtectionKeychain as String] = true
        let a = SecItemDelete(any as CFDictionary) == errSecSuccess
        var plain = base(accountID); plain[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        let b = SecItemDelete(plain as CFDictionary) == errSecSuccess
        return delete(accountID: accountID) || a || b
    }

    /// 0.21: switches this device between iCloud Keychain and "this device only", moving each saved password across.
    /// On: the password is kept here first, then taken out of iCloud Keychain (the other devices then ask for it).
    /// Off: the password goes into iCloud Keychain, then the device-only copy goes. Never loses a password: an account
    /// whose password could not be moved keeps the copy it had, and the switch stays as it was.
    /// 0.21 review (L7): when one fails, the ones already moved are put back, so "nothing was changed" is true.
    /// Returns the accounts that could not be moved, and those that moved but could not be put back.
    @discardableResult static func setDeviceOnly(_ on: Bool, accountIDs: [String]) -> (failed: [String], notPutBack: [String]) {
        var failed: [String] = [], moved: [(String, String)] = []
        for id in accountIDs {
            guard let p = password(accountID: id) else { continue }
            if on {
                if addHere(p, id) { SecItemDelete(synced(id) as CFDictionary); moved.append((id, p)) } else { failed.append(id) }
            } else {
                SecItemDelete(synced(id) as CFDictionary)
                if addSynced(p, id) { SecItemDelete(here(id) as CFDictionary); moved.append((id, p)) } else { _ = addHere(p, id); failed.append(id) }
            }
        }
        if failed.isEmpty { UserDefaults.standard.set(on, forKey: deviceOnlyKey); return ([], []) }
        var notPutBack: [String] = []
        for (id, p) in moved {
            if on { if addSynced(p, id) || read(synced(id)) != nil { SecItemDelete(here(id) as CFDictionary) } else { notPutBack.append(id) } }
            else { if addHere(p, id) { SecItemDelete(synced(id) as CFDictionary) } else { notPutBack.append(id) } }
        }
        return (failed, notPutBack)
    }
}
