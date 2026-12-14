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
    static var search: Color { Self.color(palette.search) }            // pink: search (0.21: amber is the star's alone)
    static var keys: Color { Self.color(palette.keys) }                // green: keys and the Command-K box
    /// 0.21: Add to calendar has its own colour (it was red, and red means danger only).
    static var calendar: Color { Self.color(palette.personTwo) }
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
    static var people: [Color] { [conversation, color(palette.personTwo), keys, list, color(palette.personFive)] }

    // MARK: Signals (0.21) — ONE meaning each, the SAME in every look; looks change part colours and pages only.
    /// Danger, Trash, something went wrong. Nothing else is red.
    static var danger: Color { color(LookRules.signals.danger) }
    /// Check this, a problem, a warning (with a triangle). Nothing else is orange.
    static var warning: Color { color(LookRules.signals.warning) }
    /// Done, signed in, all clear.
    static var success: Color { color(LookRules.signals.success) }
    /// The star, and only the star.
    static var star: Color { color(LookRules.signals.star) }
    /// Not read: the dot, the counts. Nothing else is this blue dot.
    static var unread: Color { color(LookRules.signals.unread) }
    /// A calm slate for notes that are neither good nor bad (the invented-mail strip, with an info sign).
    static var calm: Color { color(LookColor(day: "#4F5D6E", night: "#A9B4C2")) }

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
    var fill = false                   // 0.21: stretch to its slot in an EqualWidthRow
    var body: some View {
        let b = Button { model.perform(action) } label: {
            HStack(spacing: 4) { Image(systemName: action.symbol); Text(action.title); KeyHint(action: action) }
                .frame(maxWidth: fill ? .infinity : nil)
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


/// 0.21: side-by-side buttons share one width — the widest one's. Give each button's label `.fillsSlot()` so it stretches.
struct EqualWidthRow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let w = sizes.map(\.width).max() ?? 0, h = sizes.map(\.height).max() ?? 0
        let ideal = w * CGFloat(subviews.count) + spacing * CGFloat(subviews.count - 1)
        return CGSize(width: min(ideal, proposal.width ?? ideal), height: h)   // narrower room: all shrink alike
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let w = (bounds.width - spacing * CGFloat(subviews.count - 1)) / CGFloat(subviews.count)
        let h = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        for (i, v) in subviews.enumerated() {
            v.place(at: CGPoint(x: bounds.minX + CGFloat(i) * (w + spacing), y: bounds.midY), anchor: .leading,
                    proposal: ProposedViewSize(width: w, height: h))
        }
    }
}

extension View {
    /// A button label that fills its slot in an `EqualWidthRow`.
    func fillsSlot() -> some View { frame(maxWidth: .infinity) }
}

/// 0.21: which mailbox a mail belongs to, in words: a small tag with the account's name in its colour ("iCloud", "Gmail").
/// The account colour lives only here and in the account's own places — never on the unread dot.
struct AccountTag: View {
    let account: MailAccount
    var body: some View {
        let c = Color(hex: account.colourHex)
        Text(account.name).font(.caption2.weight(.semibold)).lineLimit(1).foregroundStyle(c)
            .padding(.horizontal, 4).padding(.vertical, 0.5)
            .background(c.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(c.opacity(0.5), lineWidth: 0.5))
            .fixedSize()
            .accessibilityLabel("Account \(account.name)")
            .accessibilityIdentifier("account-tag")
    }
}

/// 0.21: the one sign for "not read": a filled dot in the fixed unread blue. Read mail has no dot.
struct UnreadDot: View {
    var size: CGFloat = 9
    var body: some View {
        Circle().fill(Theme.unread).frame(width: size, height: size)
            .accessibilityLabel("Not read").accessibilityIdentifier("unread-dot")
    }
}
