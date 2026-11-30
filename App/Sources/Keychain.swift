import Foundation
import Security

/// App passwords live here and nowhere else — never in the settings file, never in iCloud, never in a log.
enum Keychain {
    static let service = "com.schabbauer.AMSMailCompanion.account"
    static func save(password: String, accountID: String) -> Bool {
        delete(accountID: accountID)
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: accountID, kSecValueData as String: Data(password.utf8)]
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    static func password(accountID: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: accountID, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    @discardableResult static func delete(accountID: String) -> Bool {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: accountID]
        return SecItemDelete(q as CFDictionary) == errSecSuccess
    }
}
