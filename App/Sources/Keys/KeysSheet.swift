import SwiftUI
import MailCompanionCore
import AMSKeys

/// Every action with its key, grouped as the menus are. The window itself is the shared AMS-Keys one.
struct KeysSheet: View {
    @Environment(AppModel.self) private var model

    private var groups: [KeysGroup] {
        KeyRules.cardGroups.map { g in
            KeysGroup(title: g.title, rows: g.actions.map {
                KeysRow(id: $0.rawValue, symbol: $0.symbol, title: $0.title, key: KeyRules.key(for: $0, in: model.settings)?.label)
            })
        }
    }

    private func close(thenOpen tab: String) {
        model.sheet = nil
        model.settingsTab = tab
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { model.perform(.settings) }
    }

    var body: some View {
        KeysWindow(groups: groups, tint: Theme.keys,
                   openSettings: { close(thenOpen: "keys") },
                   openHelp: { close(thenOpen: "guide") },
                   done: { model.sheet = nil })
    }
}
