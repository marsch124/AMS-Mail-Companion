import SwiftUI
import MailCompanionCore

// Empty first forms of what no lane has written yet.

struct GoThroughView: View { var body: some View { Text("Go through").frame(maxWidth: .infinity, maxHeight: .infinity) } }
extension AppModel { func toggleGoThrough() { goingThrough.toggle() } }
struct StatisticsView: View { var body: some View { Text("Statistics").padding() } }
struct AnswersPane: View { var body: some View { Text("Standard answers").padding() } }
