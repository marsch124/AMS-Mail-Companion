import SwiftUI
import MailCompanionCore

/// Only while the app runs on invented mail.
struct DemoBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.isDemo {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill").foregroundStyle(Theme.calm)   // 0.21: a calm note, not a warning
                Text("This is invented mail to try the app. Nothing here is real.").font(.callout)
                Spacer()
                Button("Add my mail account") { model.perform(.settings) }
                    .buttonStyle(FilledButtonStyle(color: Theme.list))
                    .accessibilityIdentifier("demo-add-account")
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Theme.calm.opacity(0.14))
            .overlay(alignment: .bottom) { Divider() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("demo-banner")
        }
    }
}
