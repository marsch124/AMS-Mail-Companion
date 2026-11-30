import SwiftUI
import MailCompanionCore

/// Only while the app runs on invented mail.
struct DemoBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.isDemo {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.search)
                Text("This is invented mail to try the app. Nothing here is real.").font(.callout)
                Spacer()
                Button("Add my mail account") { model.perform(.settings) }
                    .buttonStyle(.borderedProminent).tint(Theme.list)
                    .accessibilityIdentifier("demo-add-account")
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Theme.search.opacity(0.18))
            .overlay(alignment: .bottom) { Divider() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("demo-banner")
        }
    }
}
