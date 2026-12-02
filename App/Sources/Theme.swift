import SwiftUI
import MailCompanionCore

/// Colours and small shared pieces. Each part of the app has its own colour; never teal, no glow.
/// The colours follow the chosen look (Settings > Look): `Theme.look` is set at launch and whenever settings change.
enum Theme {
    nonisolated(unsafe) static var look: AppLook = .classic
    private static var palette: LookPalette { LookRules.palette(for: look) }

    static var folders: Color { Self.color(palette.folders) }          // violet family: the folder column
    static var list: Color { Self.color(palette.list) }                // blue: the mail list and the main button
    static var moveTint: Color { .indigo }                              // 0.10: Move (swipe and buttons), indigo beside Archive's violet
    static var conversation: Color { Self.color(palette.conversation) } // warm red / clay: the conversation
    static var search: Color { Self.color(palette.search) }            // amber: search
    static var keys: Color { Self.color(palette.keys) }                // green: keys and the Command-K box
    /// The soft background of each column in the looks that have one (Candy, Bleached, Sunny, Sleepy); nil = the Mac's own.
    static var folderPage: Color? { LookRules.page(for: look).map { color($0.folders) } }
    static var listPage: Color? { LookRules.page(for: look).map { color($0.list) } }
    static var conversationPage: Color? { LookRules.page(for: look).map { color($0.conversation) } }
    /// The letters of the look: Apple's standard sizes, in the standard, rounded or serif design (0.5).
    static var fontDesign: Font.Design {
        switch LookRules.letters(for: look) { case .standard: .default; case .rounded: .rounded; case .serif: .serif }
    }
    static var cardStyle: LookRules.CardStyle { LookRules.card(for: look) }
    static var folderSelection: (fill: Color, corner: CGFloat)? { LookRules.folderSelection(for: look).map { (color($0.fill), CGFloat($0.corner)) } }
    static var searchCorner: CGFloat { CGFloat(LookRules.searchCorner(for: look)) }
    static var searchFill: Color { LookRules.searchFill(for: look).map { color($0) } ?? search.opacity(0.14) }
    /// Card corner radius of the look (for screens that take it up).
    static var corner: CGFloat { CGFloat(LookRules.corner(for: look)) }
    /// How strong a card's colour wash is, 0 to 1 (use as `.opacity(Theme.tintStrength)`).
    static var tintStrength: Double { LookRules.tintStrength(for: look) }
    /// A colour per person in a conversation, steady for the same address.
    static var people: [Color] { [conversation, color(palette.personTwo), keys, search, color(palette.personFive)] }

    /// A colour of a look: one value by day, one by night, switching with the Mac's appearance.
    static func color(_ c: LookColor) -> Color {
        #if os(macOS)
        Color(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(Color(hex: c.hex(dark: dark)))
        })
        #else
        Color(uiColor: UIColor { traits in UIColor(Color(hex: c.hex(dark: traits.userInterfaceStyle == .dark))) })
        #endif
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
    var main = false                   // 0.8: the screen's main button, full colour
    var body: some View {
        let b = Button { model.perform(action) } label: {
            HStack(spacing: 4) { Image(systemName: action.symbol); Text(action.title); KeyHint(action: action) }
        }
        Group { if main { b.buttonStyle(FilledButtonStyle(color: tint)) } else { b.buttonStyle(.bordered) } }.tint(tint).disabled(!model.canPerform(action))
        .accessibilityIdentifier("action-\(action.rawValue)")
    }
}

/// The background of one mail card in a conversation. By day: a soft wash of the person's colour.
/// By night: a quiet grey card with a thin bar in the person's colour, so the text stays easy to read.
/// Since 0.5 each look draws its cards its own way: a colour wash (Classic, Calm, Playful, Sunny, Sleepy), a white card with
/// a coloured outline (Candy), or plain paper with a hairline (Bleached, iCloud, Gmail) — the person's colour then shows in the name.
struct MailCard: View {
    let colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let r = Theme.corner, dark = scheme == .dark
        switch Theme.cardStyle {
        case .outline:
            RoundedRectangle(cornerRadius: r).fill(dark ? Color.white.opacity(0.06) : Color.white)
                .overlay(RoundedRectangle(cornerRadius: r).strokeBorder(colour, lineWidth: 2))
        case .paper:
            RoundedRectangle(cornerRadius: r).fill(dark ? Color.white.opacity(0.05) : Color.white)
                .overlay(RoundedRectangle(cornerRadius: r).strokeBorder(dark ? Color.white.opacity(0.10) : Color.black.opacity(0.10), lineWidth: 1))
        case .wash:
            if dark {
                RoundedRectangle(cornerRadius: r).fill(Color.white.opacity(0.07))
                    .overlay(alignment: .leading) { UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: r).fill(colour).frame(width: 4) }
            } else {
                RoundedRectangle(cornerRadius: r).fill(colour.opacity(Theme.tintStrength + 0.03))
            }
        }
    }
}

extension View {
    /// Paints a look's column background (and lets a List show it); does nothing in the looks without one.
    @ViewBuilder func lookPage(_ colour: Color?) -> some View {
        if let colour { self.scrollContentBackground(.hidden).background(colour) } else { self }
    }
}

