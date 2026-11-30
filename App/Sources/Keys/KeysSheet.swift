import SwiftUI
import MailCompanionCore

/// Every action with its key, grouped as the menus are.
struct KeysSheet: View {
    @Environment(AppModel.self) private var model

    private func group(_ g: (title: String, actions: [MailAction])) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(g.title).font(.headline).foregroundStyle(Theme.keys)
            ForEach(g.actions) { a in
                HStack(spacing: 6) {
                    Image(systemName: a.symbol).frame(width: 18).foregroundStyle(.secondary)
                    Text(a.title).font(.callout)
                    Spacer(minLength: 8)
                    KeyBox(action: a)
                }
                .accessibilityIdentifier("keys-row-\(a.rawValue)")
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("All keys").font(.title3.bold())
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) { group(KeyRules.groups[0]) }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 10) { ForEach(1..<KeyRules.groups.count, id: \.self) { group(KeyRules.groups[$0]) } }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack {
                Text("Change a key in Settings › Keys").font(.callout).foregroundStyle(.secondary)
                Button("Open Settings") {
                    model.sheet = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { model.perform(.settings) }
                }.accessibilityIdentifier("keys-open-settings")
                Spacer()
                Button("Done") { model.sheet = nil }
                    .buttonStyle(.borderedProminent).tint(Theme.keys)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("keys-done")
            }
        }
        .padding(12).frame(width: 560)
        .onExitCommand { model.sheet = nil }
        .accessibilityIdentifier("keys-sheet")
    }
}
