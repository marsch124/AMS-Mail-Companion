import SwiftUI
import MailCompanionCore

/// ⇧M: "Always file <sender> in" — the Move box in its rule form.
struct FileAlwaysBox: View {
    var body: some View { MoveBox(purpose: .rule) }
}
