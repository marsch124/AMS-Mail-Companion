import SwiftUI
import MailCompanionCore

/// "Go through": the conversations of the list on screen, one at a time. The screen is `GoThroughView`.
extension AppModel {
    /// Starts at the selected conversation (or the first), or leaves and keeps the current one selected.
    func toggleGoThrough() {
        if goingThrough { goingThrough = false; return }
        guard !conversations.isEmpty else { return }
        goThroughDone = 0
        if selectedConversation == nil { selectedConversationID = conversations.first?.id }
        loadBodies()
        goingThrough = true
    }
}
