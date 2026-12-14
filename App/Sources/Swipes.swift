import SwiftUI
import MailCompanionCore

/// 0.10: the same four swipes on the Mac, iPhone and iPad (his choice, 2 Dec 2026).
/// Left to right: short = Move (uncovers the button to press), long = Archive.
/// Right to left: short = Unread / Read (uncovers the button), long = Trash — asks first,
/// unless "Long swipe moves to Trash without asking" is on in Settings (0.19, his ask 7 Dec 2026). Undo takes it back either way.
struct MailSwipes: ViewModifier {
    @Environment(AppModel.self) private var model
    let c: Conversation
    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button { model.act(.putAway, on: c) } label: { Label("Archive", systemImage: MailAction.putAway.symbol) }
                    .tint(Theme.folders).disabled(model.settings.safeMode)
                Button { model.act(.move, on: c) } label: { Label("Move", systemImage: MailAction.move.symbol) }
                    .tint(Theme.moveTint).disabled(model.settings.safeMode)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button { if model.settings.trashWithoutAsking { model.act(.trash, on: c) } else { model.trashAsk = c } } label: { Label("Trash", systemImage: MailAction.trash.symbol) }
                    .tint(Theme.danger).disabled(model.settings.safeMode)
                Button { model.setRead(c.hasUnread, conversations: [c]) } label: {
                    Label(c.hasUnread ? "Mark read" : "Mark not read", systemImage: c.hasUnread ? "envelope.open" : MailAction.markUnread.symbol)
                }.tint(Theme.list).disabled(model.settings.safeMode)
            }
    }
}

/// The question after a long swipe to the left: nothing goes to the Trash without a yes.
struct TrashQuestion: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View {
        @Bindable var m = model
        let subject = model.trashAsk?.newest?.subject ?? ""
        return content.confirmationDialog("Move this mail to the Trash?", isPresented: Binding(get: { m.trashAsk != nil }, set: { if !$0 { m.trashAsk = nil } }),
                                          titleVisibility: .visible) {
            Button("Move to Trash", role: .destructive) { if let c = model.trashAsk { model.trashAsk = nil; model.act(.trash, on: c) } }
                .accessibilityIdentifier("trash-confirm")
            Button("Cancel", role: .cancel) { model.trashAsk = nil }
        } message: {
            Text(subject.isEmpty ? "You can take it back with Undo." : "“\(subject)” — you can take it back with Undo.")
        }
    }
}

extension View {
    func mailSwipes(_ c: Conversation) -> some View { modifier(MailSwipes(c: c)) }
    func trashQuestion() -> some View { modifier(TrashQuestion()) }
}
