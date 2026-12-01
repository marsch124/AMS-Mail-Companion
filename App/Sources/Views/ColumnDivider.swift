import SwiftUI
import MailCompanionCore

/// A thin calm line with a wider grab area. Drag changes the width live (reported as the distance moved),
/// the end of the drag is reported once, a double-click asks for the start width.
struct ColumnDivider: View {
    let id: String
    var onDrag: (Double) -> Void
    var onEnd: () -> Void
    var onReset: () -> Void
    var body: some View {
        Rectangle().fill(Color(nsColor: .separatorColor)).frame(width: 1)
            .overlay(
                Color.clear.frame(width: 7).contentShape(Rectangle())
                    .pointerStyle(.columnResize)
                    .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { onDrag($0.translation.width) }
                        .onEnded { _ in onEnd() })
                    .onTapGesture(count: 2) { onReset() }
                    .accessibilityIdentifier(id)
            )
            .zIndex(1)
    }
}

/// folders | mail list | conversation with draggable dividers. Live widths stay here; settings are written when a drag ends.
struct ThreeColumns: View {
    @Environment(AppModel.self) private var model
    @State private var folderLive: Double?
    @State private var listLive: Double?
    @State private var folderAtStart: Double?
    @State private var listAtStart: Double?

    var body: some View {
        GeometryReader { geo in
            let hidden = model.settings.foldersHidden
            let available = geo.size.width - (hidden ? 1 : 2)
            let w = WindowRules.columnWidths(folder: folderLive ?? model.settings.folderColumnWidth,
                                             list: listLive ?? model.settings.listColumnWidth,
                                             available: available, foldersHidden: hidden)
            HStack(spacing: 0) {
                if !hidden {
                    FolderColumn().lookPage(Theme.folderPage).frame(width: w.folder)
                    ColumnDivider(id: "divider-folders",
                        onDrag: { d in
                            let s = folderAtStart ?? w.folder; folderAtStart = s
                            folderLive = WindowRules.dragged(s + d, range: WindowRules.folderRange, other: w.list, available: available)
                        },
                        onEnd: { if let v = folderLive { model.settings.folderColumnWidth = v }; folderLive = nil; folderAtStart = nil },
                        onReset: { folderLive = nil; model.settings.folderColumnWidth = WindowRules.folderStart })
                }
                ListColumn().lookPage(Theme.listPage).frame(width: w.list)
                ColumnDivider(id: "divider-list",
                    onDrag: { d in
                        let s = listAtStart ?? w.list; listAtStart = s
                        listLive = WindowRules.dragged(s + d, range: WindowRules.listRange, other: w.folder, available: available)
                    },
                    onEnd: { if let v = listLive { model.settings.listColumnWidth = v }; listLive = nil; listAtStart = nil },
                    onReset: { listLive = nil; model.settings.listColumnWidth = WindowRules.listStart })
                ConversationColumn().lookPage(Theme.conversationPage).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
