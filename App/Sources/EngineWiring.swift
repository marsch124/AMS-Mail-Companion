import Foundation
import MailCompanionCore
import MailEngine

extension AppModel {
    /// Real mail instead of the demo transport: each account gets an `IMAPTransport` that reads its app password
    /// from the Keychain at every connect (the app's own code never keeps or logs it; while connected the mail library
    /// SwiftMail holds it in memory to sign in again, and it is gone when the connection closes).
    /// Main calls this once at start, before the first sync.
    func useRealMail() {
        makeTransport = { account, _ in AppModel.realTransport(for: account) }
    }

    /// True when the server said no to the password — the one first-load problem that waiting does not cure.
    nonisolated static func isPasswordProblem(_ error: Error) -> Bool {
        if let p = error as? MailProblem, case .wrongPassword = p { return true }
        return false
    }

    /// A connection to the real mail server of an account — also while the app still shows invented mail.
    /// The sign-in test uses this, so the very first account is checked against the real server.
    nonisolated static func realTransport(for account: MailAccount) -> MailTransport {
        let id = account.id
        return IMAPTransport(account: account, password: { Keychain.password(accountID: id) })
    }
}
