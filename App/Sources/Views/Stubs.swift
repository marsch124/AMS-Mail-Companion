import SwiftUI
import MailCompanionCore

// Empty first forms of what the 0.3 lanes write. A lane DELETES its own lines here and writes the real thing in its own file.

// ---- filing lane (App/Sources/Filing.swift, App/Sources/Settings/FilingPane.swift, App/Sources/Views/FileAlwaysBox.swift) ----
extension AppModel {
    /// True when the open mail's sender can get a filing rule (not yourself, no rule for them yet).
    var canFileSenderAlways: Bool { false }
    /// The key "Always file this sender": opens the box that asks for the folder.
    func startFilingRule() {}
    /// After every check for mail, right after blocking: mail that fits a rule leaves the Inbox for its folder, quietly.
    /// Returns the quiet line for the status ("3 filed to Receipts"), or nil when nothing was filed.
    func applyFiling() async -> String? { nil }
    /// Called by `move` each time mails are moved: decides whether the Undo bar offers "Always file <sender> here".
    /// Called by `undo()` for the step being undone: when that step made a filing rule, the rule goes away too.
    func filingUndone(step: UUID) {}
    func noteMoveForRuleOffer(_ messages: [MailMessage], from: MailFolder, to: MailFolder) {}
}
struct FilingPane: View { var body: some View { Text("Filing").accessibilityIdentifier("settings-filing") } }
struct FileAlwaysBox: View { var body: some View { Text("Always file") } }

// ---- sentence lane (App/Sources/SentenceSearch.swift) ----
extension AppModel {
    /// Return in the search field: reads the typed sentence and turns it into the search's own filters.
    func understandSearch() {}
    /// Back to the words as typed, filters gone.
    func forgetSentence() {}
}
