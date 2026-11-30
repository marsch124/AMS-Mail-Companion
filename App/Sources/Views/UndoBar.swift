import SwiftUI
import MailCompanionCore

/// "Moved to Travel 2027" + Undo, with a thin line that runs down over the seconds.
struct UndoBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if let step = model.undoStep, step.until > Date() {
            let total = max(1, TimeInterval(model.settings.undoSeconds))
            VStack(spacing: 0) {
                TimelineView(.animation) { ctx in
                    let left = max(0, min(1, step.until.timeIntervalSince(ctx.date) / total))
                    GeometryReader { g in Rectangle().fill(Theme.conversation).frame(width: g.size.width * left) }.frame(height: 2)
                }
                HStack(spacing: 8) {
                    Text(step.words).font(.callout)
                    Spacer()
                    Button { model.perform(.undo) } label: { HStack(spacing: 4) { Text("Undo"); KeyHint(action: .undo) } }
                        .buttonStyle(.borderedProminent).tint(Theme.conversation).controlSize(.small)
                        .accessibilityIdentifier("undo-button")
                }.padding(.horizontal, 8).padding(.vertical, 4)
            }
            .background(.bar)
            .accessibilityIdentifier("undo-bar")
            .task(id: step.id) {
                let wait = step.until.timeIntervalSinceNow
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if !Task.isCancelled, model.undoStep?.id == step.id { model.undoStep = nil }
            }
        }
    }
}
