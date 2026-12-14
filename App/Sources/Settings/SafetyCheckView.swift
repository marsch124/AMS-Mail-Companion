import SwiftUI
import MailCompanionCore

/// 0.22: the safety check — lock, passwords, backup — in one place (Mac: top of Settings › Safety; iPhone: Settings › Safety check).
/// Green seal with a tick = fine (as "Signed in"). Orange triangle = check this (as everywhere); the button beside it fixes it.
struct SafetyCheckRows: View {
    @Environment(AppModel.self) private var model
    let device: String                     // "this Mac", "this iPhone", "this iPad"
    let saveBackup: () -> Void

    var body: some View {
        let rows = SafetyCheck.rows(model.settings, canLock: AppLock.canAsk, deviceOnly: Keychain.deviceOnly, device: device,
                                    signedIn: model.accountsSignedIn, now: Date())
        let look = rows.filter { !$0.good }.count
        Text(look == 0 ? "All three are fine." : "\(look) of 3 need\(look == 1 ? "s" : "") a look — the button beside it fixes it.")
            .font(.callout.weight(.semibold)).foregroundStyle(look == 0 ? Theme.success : Theme.warning)
            .accessibilityIdentifier("safety-check-summary")
        ForEach(rows) { r in
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: r.good ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.title2).foregroundStyle(r.good ? Theme.success : Theme.warning)
                    .accessibilityLabel(r.good ? "Fine" : "Worth a look")
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.title).font(.body.weight(.semibold))
                    Text(r.line).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                if let b = button(r) {
                    Button(b.title) { fix(r.part) }
                        .buttonStyle(FilledButtonStyle(color: b.colour)).fixedSize()
                        .accessibilityIdentifier("safety-check-\(r.id)-fix")
                }
            }
            .accessibilityElement(children: .contain).accessibilityIdentifier("safety-check-\(r.id)")
        }
    }

    private func button(_ r: SafetyCheckRow) -> (title: String, colour: Color)? {
        switch r.part {
        case .lock: return !r.good && !model.settings.appLock && AppLock.canAsk ? ("Turn on", Theme.list) : nil
        case .passwords: return r.good ? nil : ("Sign in", Theme.list)
        case .backup: return ("Save now", Theme.keys)
        }
    }
    private func fix(_ part: SafetyCheckRow.Part) {
        switch part {
        case .lock: model.settings.appLock = true; model.tell("The lock is on.", .success)
        case .passwords: model.openSignIn(nil)
        case .backup: saveBackup()
        }
    }
}
