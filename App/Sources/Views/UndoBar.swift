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
                    GeometryReader { g in Rectangle().fill(Theme.list).frame(width: g.size.width * left) }.frame(height: 2)
                }
                HStack(spacing: 8) {
                    Text(step.words).font(.callout).lineLimit(2)
                    Spacer()
                    let offer = model.ruleOffer?.step == step.id ? model.ruleOffer : nil
                    // Both buttons share one width and one height, side by side.
                    Button { model.perform(.undo) } label: {
                        HStack(spacing: 4) { Text("Undo"); KeyHint(action: .undo) }.frame(maxWidth: offer == nil ? nil : .infinity, minHeight: 16)
                    }
                    .buttonStyle(FilledButtonStyle(color: Theme.list)).controlSize(.small)   // 0.21: not red (red = danger only)
                    .frame(width: offer == nil ? nil : 190)
                    .accessibilityIdentifier("undo-button")
                    if let offer {
                        Button { model.acceptRuleOffer() } label: {
                            Text("Always file \(offer.senderName) here").lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, minHeight: 16)
                        }
                        .buttonStyle(.bordered).tint(Theme.folders).controlSize(.small).frame(width: 190)
                        .accessibilityIdentifier("rule-offer-button")
                    }
                }.padding(.horizontal, 8).padding(.vertical, 4)
            }
            .background(.bar)
            .accessibilityIdentifier("undo-bar")
            .onAppear { AccessibilityNotification.Announcement("\(step.words). Undo is possible for \(Int(total)) seconds.").post() }
            .task(id: step.id) {
                let wait = step.until.timeIntervalSinceNow
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if !Task.isCancelled, model.undoStep?.id == step.id { model.undoStep = nil }
            }
        }
    }
}
