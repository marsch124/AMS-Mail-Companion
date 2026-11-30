import Foundation
import MailCompanionCore
import MailEngine

extension AppModel {
    /// Real mail instead of the demo transport: each account gets an `IMAPTransport` that reads its app password
    /// from the Keychain at every connect (the password is never held by the transport and never logged).
    /// Main calls this once at start, before the first sync.
    func useRealMail() {
        makeTransport = { account, _ in
            let id = account.id
            return IMAPTransport(account: account, password: { Keychain.password(accountID: id) })
        }
    }
}
