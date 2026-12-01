import SwiftUI
import MailCompanionCore

/// Colours and small shared pieces. Each part of the app has its own colour; never teal, no glow.
/// The colours follow the chosen look (Settings > Look): `Theme.look` is set at launch and whenever settings change.
enum Theme {
    nonisolated(unsafe) static var look: AppLook = .classic
    private static var palette: LookPalette { LookRules.palette(for: look) }

    static var folders: Color { Self.color(palette.folders) }          // violet family: the folder column
    static var list: Color { Self.color(palette.list) }                // blue: the mail list and the main button
    static var conversation: Color { Self.color(palette.conversation) } // warm red / clay: the conversation
    static var search: Color { Self.color(palette.search) }            // amber: search
    static var keys: Color { Self.color(palette.keys) }                // green: keys and the Command-K box
    /// The soft background of each column in the looks that have one (Candy, Bleached, Sunny, Sleepy); nil = the Mac's own.
    static var folderPage: Color? { LookRules.page(for: look).map { color($0.folders) } }
    static var listPage: Color? { LookRules.page(for: look).map { color($0.list) } }
    static var conversationPage: Color? { LookRules.page(for: look).map { color($0.conversation) } }
    /// Card corner radius of the look (for screens that take it up).
    static var corner: CGFloat { CGFloat(LookRules.corner(for: look)) }
    /// How strong a card's colour wash is, 0 to 1 (use as `.opacity(Theme.tintStrength)`).
    static var tintStrength: Double { LookRules.tintStrength(for: look) }
    /// A colour per person in a conversation, steady for the same address.
    static var people: [Color] { [conversation, color(palette.personTwo), keys, search, color(palette.personFive)] }

    /// A colour of a look: one value by day, one by night, switching with the Mac's appearance.
    static func color(_ c: LookColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(Color(hex: c.hex(dark: dark)))
        })
    }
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

/// The background of one mail card in a conversation. By day: a soft wash of the person's colour.
/// By night: a quiet grey card with a thin bar in the person's colour, so the text stays easy to read.
struct MailCard: View {
    let colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        if scheme == .dark {
            RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.07))
                .overlay(alignment: .leading) { UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 10).fill(colour).frame(width: 4) }
        } else {
            RoundedRectangle(cornerRadius: 10).fill(colour.opacity(0.13))
        }
    }
}

extension View {
    /// Paints a look's column background (and lets a List show it); does nothing in the looks without one.
    @ViewBuilder func lookPage(_ colour: Color?) -> some View {
        if let colour { self.scrollContentBackground(.hidden).background(colour) } else { self }
    }
}

