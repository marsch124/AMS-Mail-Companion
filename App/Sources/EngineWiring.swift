import Foundation
import MailCompanionCore
import MailEngine

extension AppModel {
    /// Real mail instead of the demo transport: each account gets an `IMAPTransport` that reads its app password
    /// from the Keychain at every connect (the password is never held by the transport and never logged).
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
