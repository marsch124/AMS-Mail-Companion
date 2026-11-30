import SwiftUI
import MailCompanionCore

/// The window: folders | mail list | conversation. The window lane owns the three columns' files.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            DemoBanner()
            if model.goingThrough { GoThroughView() } else {
            HStack(spacing: 0) {
                if !model.settings.foldersHidden { FolderColumn().frame(width: 210); Divider() }
                ListColumn().frame(minWidth: 280, idealWidth: 340, maxWidth: 420); Divider()
                ConversationColumn().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            }
            UndoBar()
        }
        .id(model.settings.look)   // a new look redraws the whole window
        .onChange(of: model.drafts.map(\.id)) { old, new in for id in new where !old.contains(id) { openWindow(id: "compose", value: id) } }
        .onChange(of: model.wantsSettings) { _, wants in if wants { model.wantsSettings = false; openSettings() } }
        .catchesKeys()
        .task { model.loadSavedDrafts() }
        .sheet(item: $model.sheet) { sheet in
            switch sheet {
            case .move: MoveBox(purpose: .move)
            case .goToFolder: MoveBox(purpose: .goTo)
            case .commandBox: CommandBox()
            case .keys: KeysSheet()
            case .statistics: StatisticsView()
            }
        }
    }
}
