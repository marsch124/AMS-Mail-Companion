import SwiftUI
import MailCompanionCore

extension AppModel {
    /// The account being looked at: the shown folder's, else the open conversation's (in a search), else the first.
    var lookedAtAccount: MailAccount? {
        let id = selectedFolder?.accountID ?? selectedConversation?.newest?.accountID ?? accounts.first?.id
        return id.flatMap { account($0) }
    }
    /// The look of the window right now (0.5: "Each account its own look").
    var effectiveLook: AppLook { LookRules.look(account: lookedAtAccount, settings: settings) }
}

extension Theme {
    /// Sets the look the colours come from; returns nothing so a view body can call it before it draws.
    static func apply(_ l: AppLook) { if look != l { look = l } }
}
