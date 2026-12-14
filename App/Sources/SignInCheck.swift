import Foundation
import MailCompanionCore
import MailEngine

/// 0.21: the sign-in test, shared by the Mac sheet and the iPhone/iPad sheet: keep the password in the Keychain, ask the real
/// server for its folders, and put the earlier password back if the server says no. Returns nil when it worked, else one
/// plain sentence. The password never leaves the Keychain and is never written anywhere else.
enum SignInCheck {
    static func service(_ kind: AccountKind) -> String { kind == .gmail ? "Gmail" : "iCloud" }

    /// How to make an app password, with the page to open as a real link (U-M32).
    static func steps(_ kind: AccountKind) -> [(words: String, link: URL?)] {
        kind == .gmail
            ? [("Turn on 2-Step Verification in your Google Account", nil),
               ("Open myaccount.google.com/apppasswords", URL(string: "https://myaccount.google.com/apppasswords")),
               ("Make an app password named “AMS Mail Companion”", nil), ("Paste it here", nil)]
            : [("Open account.apple.com", URL(string: "https://account.apple.com")),
               ("Sign-In and Security › App-Specific Passwords", nil),
               ("Make one named “AMS Mail Companion”", nil), ("Paste it here", nil)]
    }

    static func tryAccount(_ account: MailAccount, password: String) async -> String? {
        let earlier = Keychain.password(accountID: account.id)
        guard Keychain.save(password: password, accountID: account.id) else {
            return "The password could not be kept safely on this device. Please try again."
        }
        do {
            let found = try await AppModel.realTransport(for: account).folders()
            if found.isEmpty { throw MailProblem.other(service: service(account.kind)) }
            return nil
        } catch {
            if let earlier { _ = Keychain.save(password: earlier, accountID: account.id) } else { Keychain.delete(accountID: account.id) }
            return plain(error, kind: account.kind)
        }
    }

    /// One clean sentence (before 0.21 the sign-in sheet said "check the app password" twice).
    static func plain(_ error: Error, kind: AccountKind) -> String {
        let who = service(kind)
        if let p = error as? MailProblem {
            switch p {
            case .wrongPassword: return "\(who) did not accept this address and app password. Check both, then try again."
            case .unreachable, .timeout: return "Could not reach \(who). Check the internet connection, then try again."
            default: break
            }
        }
        return "Could not sign in to \(who). Check the address and the app password, then try again."
    }
}
