import SwiftUI
import MailCompanionCore

/// The window: folders | mail list | conversation. The window lane owns the three columns' files.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    var body: some View { LockGate(asksCloud: true) { content } }

    @ViewBuilder private var content: some View {
        @Bindable var model = model
        let look = model.effectiveLook
        let _ = Theme.apply(look)      // before anything below draws
        VStack(spacing: 0) {
            DemoBanner()
            SafeModeStrip()          // 0.21: why so much is grey
            NoticeBanner()           // 0.21: what happened, until it is closed (problems) or for a few seconds
            if model.goingThrough { GoThroughView() } else {
            ThreeColumns()
            }
            UndoBar()
        }
        .id(look)   // a new look (or another account's look) redraws the whole window
        .fontDesign(Theme.fontDesign)
        .onChange(of: model.drafts.map(\.id)) { old, new in for id in new where !old.contains(id) { openWindow(id: "compose", value: id) } }
        .onAppear { let open = openWindow; model.openMainWindowAction = { open(id: "main") } }
        .onChange(of: model.wantsSettings) { _, wants in if wants { model.wantsSettings = false; openSettings() } }
        .catchesKeys()
        .task { model.loadSavedDrafts(); model.returnScheduledToDrafts(); model.cleanForwardFiles() }   // scheduled mails first: their forwarded files must not be tidied away
        .task { await model.reminderClock() }
        .sheet(item: $model.sheet) { sheet in
            switch sheet {
            case .move: MoveBox(purpose: .move)
            case .goToFolder: MoveBox(purpose: .goTo)
            case .commandBox: CommandBox()
            case .keys: KeysSheet()
            case .statistics: StatisticsView()
            case .fileAlways: FileAlwaysBox()
            case .addToCalendar: AddToCalendarView()
            case .snooze: WhenBox(kind: .snooze)
            case .remind: WhenBox(kind: .remind)
            case .waiting: WaitingListView()
            case .files: FilesListView()
            }
        }
    }
}
