import SwiftUI
import ServiceManagement
import MailCompanionCore

/// Settings › Menu bar (0.6): the envelope, its mark, how many mails the list shows, Open at login. Works on a draft.
struct MenuBarPane: View {
    @Environment(AppModel.self) private var model
    @State private var on: Bool?
    @State private var mark: MenuBarMark?
    @State private var size: Int?
    @State private var login: Bool?
    @State private var loginProblem: String?
    private var loginNow: Bool { SMAppService.mainApp.status == .enabled }

    var body: some View {
        let s = model.settings
        let onB = Binding(get: { on ?? s.menuBarOn }, set: { on = $0 })
        let markB = Binding(get: { mark ?? s.menuBarMark }, set: { mark = $0 })
        let sizeB = Binding(get: { size ?? s.menuListSize }, set: { size = min(max($0, 5), 100) })
        let loginB = Binding(get: { login ?? loginNow }, set: { login = $0 })
        let changed = onB.wrappedValue != s.menuBarOn || markB.wrappedValue != s.menuBarMark || sizeB.wrappedValue != s.menuListSize || loginB.wrappedValue != loginNow
        VStack(spacing: 0) {
            Form {
                Section {
                    Toggle("Show the envelope in the menu bar", isOn: onB).tint(Theme.list).accessibilityIdentifier("menubar-setting-on")
                    Text("A click on it shows your newest mail; a two-finger click shows a short menu.").font(.callout).foregroundStyle(.secondary)
                }
                Section("When mail is not read") {
                    Picker("The envelope shows", selection: markB) {
                        ForEach(MenuBarMark.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.radioGroup).accessibilityIdentifier("menubar-setting-mark")
                }
                Section("The list") {
                    Stepper("Newest \(sizeB.wrappedValue) mails", value: sizeB, in: 5...100, step: 5).accessibilityIdentifier("menubar-setting-size")
                }
                Section("Start") {
                    Toggle("Open at login", isOn: loginB).tint(Theme.list).accessibilityIdentifier("menubar-setting-login")
                    Text(loginProblem ?? "So the envelope is there after the Mac starts.").font(.callout).foregroundStyle(loginProblem == nil ? Color.secondary : Theme.warning)
                }
            }
            .formStyle(.grouped)
            Divider()
            DraftBar(changed: changed, idPrefix: "menubar", cancel: { on = nil; mark = nil; size = nil; login = nil }, save: {
                model.settings.menuBarOn = onB.wrappedValue; model.settings.menuBarMark = markB.wrappedValue
                model.settings.menuListSize = sizeB.wrappedValue
                if loginB.wrappedValue != loginNow {
                    do { if loginB.wrappedValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; loginProblem = nil }
                    catch { loginProblem = "Open at login could not be changed. " + PlainErrors.sentence(error, service: "macOS") }
                }
                on = nil; mark = nil; size = nil; login = nil
                model.reload()
            })
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-menubar")
    }
}
