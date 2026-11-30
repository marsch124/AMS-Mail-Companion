import SwiftUI
import MailCompanionCore

// Empty first forms of what the 0.2 lanes write. Each lane DELETES its own lines here and writes the real thing in its own file.

// go-through lane
struct GoThroughView: View { var body: some View { Text("Go through").frame(maxWidth: .infinity, maxHeight: .infinity) } }
extension AppModel { func toggleGoThrough() { goingThrough.toggle() } }

// block lane
extension AppModel {
    var canBlockSender: Bool { false }
    var canUnsubscribe: Bool { false }
    func blockSender() {}
    func unsubscribe() {}
    func applyBlocks() async {}
}
struct BlockedPane: View { var body: some View { Text("Blocked senders").padding() } }

// statistics lane
struct StatisticsView: View { var body: some View { Text("Statistics").padding() } }

// compose lane
struct AnswersPane: View { var body: some View { Text("Standard answers").padding() } }
