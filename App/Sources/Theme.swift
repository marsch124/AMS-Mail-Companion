import SwiftUI
import MailCompanionCore

/// Colours and small shared pieces. Each part of the app has its own colour; never teal, no glow.
enum Theme {
    static let folders = Color(red: 0.42, green: 0.36, blue: 0.84)      // violet: the folder column
    static let list = Color(red: 0.18, green: 0.44, blue: 0.87)         // blue: the mail list and the main button
    static let conversation = Color(red: 0.85, green: 0.33, blue: 0.17) // warm red: the conversation
    static let search = Color(red: 0.80, green: 0.55, blue: 0.10)       // amber: search
    static let keys = Color(red: 0.25, green: 0.55, blue: 0.30)         // green: keys and the Command-K box
    /// A colour per person in a conversation, steady for the same address.
    static let people: [Color] = [conversation, Color(red: 0.48, green: 0.33, blue: 0.80), keys, search, Color(red: 0.78, green: 0.25, blue: 0.50)]
    static func person(_ p: Person, in c: Conversation) -> Color {
        let others = c.people.filter { $0.address.lowercased() != "" }
        let i = others.firstIndex { $0.address.lowercased() == p.address.lowercased() } ?? 0
        return people[i % people.count]
    }
}

extension Color {
    init(hex: String) {
        var v: UInt64 = 0; Scanner(string: hex.replacingOccurrences(of: "#", with: "")).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
}

/// The key printed beside a button: a small rounded box, "R", "⇧R", "⌘K".
struct KeyHint: View {
    @Environment(AppModel.self) private var model
    let action: MailAction
    var body: some View {
        if let key = model.settings.key(for: action), !key.key.isEmpty {
            Text(key.label).font(.caption.monospaced()).foregroundStyle(.secondary)
                .padding(.horizontal, 4).padding(.vertical, 1)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.5)))
                .accessibilityLabel("Key \(key.label)")
        }
    }
}

/// A button for one action: symbol, word, key. Every action button in the app is this one.
struct ActionButton: View {
    @Environment(AppModel.self) private var model
    let action: MailAction
    var tint: Color = Theme.conversation
    var body: some View {
        Button { model.perform(action) } label: {
            HStack(spacing: 4) { Image(systemName: action.symbol); Text(action.title); KeyHint(action: action) }
        }
        .buttonStyle(.bordered).tint(tint).disabled(!model.canPerform(action))
        .accessibilityIdentifier("action-\(action.rawValue)")
    }
}
