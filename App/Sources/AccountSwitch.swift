import Foundation
import MailCompanionCore

/// Keys to switch between the accounts (0.5): the Inboxes in the order of the folder column.
extension AppModel {
    /// The Inbox of every account that has one, in account order.
    var inboxFolders: [MailFolder] { accounts.compactMap { folder(.inbox, account: $0.id) } }

    /// Shows the Inbox of the other account (3 or more: the next one, round again). Leaves a search first.
    func switchAccount() {
        let inboxes = inboxFolders
        guard inboxes.count >= 2 else { return }
        let here = selectedFolder.flatMap { f in inboxes.firstIndex { $0.accountID == f.accountID } } ?? -1
        select(folderID: inboxes[(here + 1) % inboxes.count].id)
    }

    /// Shows the Inbox of the first (1) or second (2) account.
    func showInbox(number: Int) {
        let inboxes = inboxFolders
        guard number >= 1, number <= inboxes.count else { return }
        select(folderID: inboxes[number - 1].id)
    }
}
