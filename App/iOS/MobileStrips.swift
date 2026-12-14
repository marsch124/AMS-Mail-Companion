import SwiftUI
import MailCompanionCore

/// 0.21: the strips at the top of the iPhone and iPad list and mail: invented mail (U-H6), Safe mode (U-H2), and the
/// notice of what just happened (U-H1). The same words and colours as on the Mac.
struct MobileTopStrips: View {
    var body: some View {
        VStack(spacing: 0) {
            MobileDemoStrip()
            SafeModeStrip()
            NoticeBanner()
        }
        .background(.bar)
    }
}

/// The amber "This is invented mail" strip, as the Mac's DemoBanner — with a way to add a real account.
struct MobileDemoStrip: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.isDemo {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.search)
                    Text("This is invented mail to try the app. Nothing here is real.").font(.callout)
                }
                HStack(spacing: 8) {
                    Text("Accounts added on the Mac also come over through iCloud.").font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Button("Add my mail account") { model.wantsAddAccount = true }
                        .buttonStyle(.borderedProminent).tint(Theme.list).controlSize(.small)
                        .accessibilityIdentifier("demo-add-account")
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Theme.search.opacity(0.18))
            .overlay(alignment: .bottom) { Divider() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("demo-banner")
        }
    }
}
