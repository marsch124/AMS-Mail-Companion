import Foundation

/// One colour of a look: a hex for daylight and one for night ("#RRGGBB").
public struct LookColor: Hashable, Sendable {
    public let day: String, night: String
    public init(day: String, night: String) { self.day = day; self.night = night }
    public func hex(dark: Bool) -> String { dark ? night : day }
}

/// The five part colours of a look (folders violet, list blue, conversation warm red, search pink, keys green)
/// plus two more for the people in a conversation. A look may change these and its page colours, never the signal colours.
public struct LookPalette: Hashable, Sendable {
    public let folders, list, conversation, search, keys, personTwo, personFive: LookColor
    /// The five part colours in the order shown on the look tiles.
    public var parts: [LookColor] { [folders, list, conversation, search, keys] }
    public var all: [LookColor] { parts + [personTwo, personFive] }
}

/// The signal colours (0.21): each means ONE thing in the whole app and is the SAME in every look.
/// danger = Trash / danger / went wrong; warning = check this / a problem; success = done; star = the star only; unread = not read only.
public struct SignalColors: Sendable {
    public let danger, warning, success, star, unread: LookColor
    public var all: [LookColor] { [danger, warning, success, star, unread] }
}

/// The numbers behind the three looks, so a small test can check them. The app turns them into colours (`Theme`).
public enum LookRules {
    /// The fixed signal colours (0.21). Danger, warning and success are read as small text (4.5:1 by day and night);
    /// star and unread are shapes (3:1). Tested against every look's page colours.
    public static let signals = SignalColors(
        danger: .init(day: "#C02A1B", night: "#FF6B5E"), warning: .init(day: "#A34900", night: "#FFA033"),
        success: .init(day: "#1C7331", night: "#3FD46A"), star: .init(day: "#966700", night: "#FFD426"),
        unread: .init(day: "#0A64D6", night: "#4DA3FF"))

    public static func palette(for look: AppLook) -> LookPalette {
        switch look {
        case .classic:   // by day exactly the colours of 0.1; by night brighter ones of the same families (his pick, 30 Nov 2026)
            return LookPalette(folders: .init(day: "#6B5CD6", night: "#A79BFF"), list: .init(day: "#2E70DE", night: "#6AA6FF"),
                               conversation: .init(day: "#CB4C24", night: "#FF8A66"), search: .init(day: "#C74080", night: "#FF86BC"),
                               keys: .init(day: "#3D8549", night: "#6CCB7E"),
                               personTwo: .init(day: "#7A54CC", night: "#C29BFF"), personFive: .init(day: "#C74080", night: "#FF86BC"))
        case .calm:      // softer, slightly greyed, close together; text still readable
            return LookPalette(folders: .init(day: "#6F66AD", night: "#9A92D0"), list: .init(day: "#4673AD", night: "#7AA2D6"),
                               conversation: .init(day: "#B0604A", night: "#D98F7A"), search: .init(day: "#A8587F", night: "#D08AAC"),
                               keys: .init(day: "#557E5F", night: "#8DB89A"),
                               personTwo: .init(day: "#7E6AA9", night: "#A998D0"), personFive: .init(day: "#A8587F", night: "#D08AAC"))
        case .playful:   // brighter and friendlier; flat colours
            return LookPalette(folders: .init(day: "#7A5AF0", night: "#A58BFF"), list: .init(day: "#0B6EF4", night: "#5AA0FF"),
                               conversation: .init(day: "#DD390E", night: "#FF7A55"), search: .init(day: "#DC267A", night: "#FF74B0"),
                               keys: .init(day: "#248645", night: "#4CD07A"),
                               personTwo: .init(day: "#924EEF", night: "#B98BFF"), personFive: .init(day: "#DC267A", night: "#FF74B0"))
        case .candy:   // sweet shop (0.5, from candy mood boards): bubblegum, grape, sky, strawberry, caramel, mint
            return LookPalette(folders: .init(day: "#A3158E", night: "#FF8AD8"), list: .init(day: "#1C55BB", night: "#8AB8FF"),
                               conversation: .init(day: "#AE1C4E", night: "#FF7AA2"), search: .init(day: "#B0155C", night: "#FF8CC0"),
                               keys: .init(day: "#096839", night: "#5EE08F"),
                               personTwo: .init(day: "#751AE8", night: "#C79BFF"), personFive: .init(day: "#B0155C", night: "#FF8CC0"))
        case .bleached:   // sun-faded (0.5): faded lilac, faded denim, dusty rose, faded mustard, dusty olive — on sand and paper
            return LookPalette(folders: .init(day: "#695C88", night: "#B6AAD6"), list: .init(day: "#4C667F", night: "#9DB8D3"),
                               conversation: .init(day: "#955047", night: "#DFA196"), search: .init(day: "#8C5165", night: "#DDA2B6"),
                               keys: .init(day: "#546742", night: "#AFC395"),
                               personTwo: .init(day: "#71597A", night: "#C7AFCF"), personFive: .init(day: "#8C5165", night: "#DDA2B6"))
        case .sunny:   // sunshine (0.5): warm violet on sunflower, sky blue, orange, golden, leafy green
            return LookPalette(folders: .init(day: "#6E35B8", night: "#C9A2FF"), list: .init(day: "#195DB5", night: "#7DB8FF"),
                               conversation: .init(day: "#AA390D", night: "#FF8F5E"), search: .init(day: "#B22456", night: "#FF7FA8"),
                               keys: .init(day: "#2D6914", night: "#8FD46A"),
                               personTwo: .init(day: "#8D3AA1", night: "#D59CFF"), personFive: .init(day: "#B22456", night: "#FF7FA8"))
        case .sleepy:   // dusk and bedtime (0.5): deep lavender, twilight blue, muted rose, honey, sage — low and soft
            return LookPalette(folders: .init(day: "#5B4B8A", night: "#B9AEEB"), list: .init(day: "#435681", night: "#9DB2E6"),
                               conversation: .init(day: "#794659", night: "#D9A0B8"), search: .init(day: "#72486B", night: "#D7A6CF"),
                               keys: .init(day: "#405D4A", night: "#A3C9AE"),
                               personTwo: .init(day: "#5E4E7E", night: "#C6B5F0"), personFive: .init(day: "#72486B", night: "#D7A6CF"))
        case .icloud:   // Apple's own system colours, as in iCloud Mail and Apple Mail
            return LookPalette(folders: .init(day: "#5856D6", night: "#817FEB"), list: .init(day: "#006BE0", night: "#1489FF"),
                               conversation: .init(day: "#D7251A", night: "#FF453A"), search: .init(day: "#D61E46", night: "#FF3C63"),
                               keys: .init(day: "#217E38", night: "#30D158"),
                               personTwo: .init(day: "#A338D9", night: "#C15FF2"), personFive: .init(day: "#D61E46", night: "#FF3C63"))
        case .gmail:   // Google's colours, as in Gmail: blue, green, red, yellow, purple
            return LookPalette(folders: .init(day: "#0B57D0", night: "#A8C7FA"), list: .init(day: "#177C36", night: "#6DD58C"),
                               conversation: .init(day: "#C5221F", night: "#F28B82"), search: .init(day: "#CB1781", night: "#FF8BCB"),
                               keys: .init(day: "#8430CE", night: "#D7AEFB"),
                               personTwo: .init(day: "#1567D3", night: "#8AB4F8"), personFive: .init(day: "#CB1781", night: "#FF8BCB"))
        case .appleMail:   // Apple Mail on the Mac: blue for everything you act on, black headings, grey for the quiet things
            return LookPalette(folders: .init(day: "#0064D2", night: "#409CFF"), list: .init(day: "#0064D1", night: "#2993FF"),
                               conversation: .init(day: "#3A3A3C", night: "#E5E5EA"), search: .init(day: "#67676B", night: "#AEAEB2"),
                               keys: .init(day: "#1F7634", night: "#30D158"),
                               personTwo: .init(day: "#5856D6", night: "#8A88ED"), personFive: .init(day: "#9D2BD7", night: "#C568F3"))
        case .gmailWeb:   // Gmail on the web (2022 on): navy side bar, Gmail blue, Gmail red, grey-black headings
            return LookPalette(folders: .init(day: "#041E49", night: "#D3E3FD"), list: .init(day: "#0B57D0", night: "#A8C7FA"),
                               conversation: .init(day: "#B3261E", night: "#F2B8B5"), search: .init(day: "#7B1FA2", night: "#CE93D8"),
                               keys: .init(day: "#146C2E", night: "#6DD58C"),
                               personTwo: .init(day: "#0842A0", night: "#7CACF8"), personFive: .init(day: "#7B1FA2", night: "#CE93D8"))
        }
    }

    /// The soft colour behind the whole window (new in 0.4), so a look is felt and not only seen in small words.
    /// One colour for each of the three columns: folders, mail list, conversation. nil = the Mac's own background (the first three looks).
    public static func page(for look: AppLook) -> (folders: LookColor, list: LookColor, conversation: LookColor)? {
        switch look {
        case .classic, .calm, .playful: return nil
        case .candy:     // bubblegum pink, cotton candy, lilac haze; at night raspberry and plum
            return (.init(day: "#FFC2DE", night: "#4A1F3A"), .init(day: "#FFE3F0", night: "#3A1E33"), .init(day: "#F3EEFF", night: "#2C2238"))
        case .bleached:  // sand, paper, cream — like a page left in the sun; at night warm grey-brown
            return (.init(day: "#E8DFCB", night: "#2E2A24"), .init(day: "#F3EDE0", night: "#29261F"), .init(day: "#FAF6EC", night: "#24221D"))
        case .sunny:     // sunflower, butter, cream; at night dark amber
            return (.init(day: "#FFD54F", night: "#3D2E0A"), .init(day: "#FFF0BF", night: "#33260F"), .init(day: "#FFF9E6", night: "#2B2213"))
        case .sleepy:    // dusky lavender and mist; at night the sky after sunset
            return (.init(day: "#CFC7EA", night: "#1B1A33"), .init(day: "#E4E1F3", night: "#201F38"), .init(day: "#EFEDF7", night: "#24233B"))
        case .icloud:    // Apple's light grey sidebar and white mail; at night Apple's dark greys
            return (.init(day: "#F2F2F7", night: "#1C1C1E"), .init(day: "#FFFFFF", night: "#232325"), .init(day: "#FFFFFF", night: "#1E1E1E"))
        case .gmail:     // "Google": Google's light blue beside white; at night Google's dark grey
            return (.init(day: "#E8F0FE", night: "#202124"), .init(day: "#FFFFFF", night: "#28292C"), .init(day: "#FFFFFF", night: "#28292C"))
        case .appleMail: // Apple Mail: a grey side bar, white list and mail; at night Apple's dark greys
            return (.init(day: "#E8E8ED", night: "#2A2A2D"), .init(day: "#FFFFFF", night: "#1E1E1E"), .init(day: "#FFFFFF", night: "#1E1E1E"))
        case .gmailWeb:  // Gmail on the web: the pale blue-grey page, white rounded panels; at night its dark grey
            return (.init(day: "#F6F8FC", night: "#1F1F1F"), .init(day: "#FFFFFF", night: "#2D2E30"), .init(day: "#FFFFFF", night: "#2D2E30"))
        }
    }

    /// How a mail card in a conversation is drawn (0.5): a colour wash, a white card with a coloured outline, or plain paper.
    public enum CardStyle: String, Sendable { case wash, outline, paper }
    public static func card(for look: AppLook) -> CardStyle {
        switch look {
        case .classic, .calm, .playful, .sunny, .sleepy: return .wash
        case .candy: return .outline
        case .bleached, .icloud, .gmail, .appleMail, .gmailWeb: return .paper
        }
    }

    /// The style of the letters (0.5) — Apple's standard sizes always; only their design changes.
    public enum LetterStyle: String, Sendable { case standard, rounded, serif }
    public static func letters(for look: AppLook) -> LetterStyle {
        switch look {
        case .candy, .sleepy, .gmailWeb: return .rounded
        case .bleached: return .serif
        default: return .standard
        }
    }

    /// The fill of the search field (0.5) for the looks that do not tint it amber; nil = the search colour, faint.
    public static func searchFill(for look: AppLook) -> LookColor? {
        switch look {
        case .gmail: return .init(day: "#EAF1FB", night: "#3C4043")
        case .icloud: return .init(day: "#E5E5EA", night: "#2C2C2E")
        case .bleached: return .init(day: "#EAE3D3", night: "#36322B")
        case .appleMail: return .init(day: "#E3E3E8", night: "#3A3A3C")
        case .gmailWeb: return .init(day: "#E9EEF6", night: "#303134")
        default: return nil
        }
    }

    /// The highlight of the chosen folder in the folder column (0.5.1): Apple Mail's grey bar, Gmail's blue pill; nil = the folder colour, faint.
    public static func folderSelection(for look: AppLook) -> (fill: LookColor, corner: Double)? {
        switch look {
        case .appleMail: return (.init(day: "#D6D6DB", night: "#3A3A3D"), 6)
        case .gmailWeb: return (.init(day: "#D3E3FD", night: "#004A77"), 14)
        default: return nil
        }
    }

    /// Corner of the search field (0.5): Gmail's is a pill.
    public static func searchCorner(for look: AppLook) -> Double {
        switch look { case .gmail: 18; case .gmailWeb: 24; case .appleMail: 6; case .candy: 14; case .sleepy: 12; case .bleached: 2; default: 6 }
    }

    /// The look of the window right now (0.5): with "Each account its own look" on, the look of the account being looked at
    /// (its own pick, or iCloud → the iCloud look, Gmail → the Gmail look); otherwise the one chosen look.
    public static func look(account: MailAccount?, settings: AppSettings) -> AppLook {
        guard settings.lookPerAccount, let a = account else { return settings.look }
        return settings.accountLooks[a.id] ?? defaultLook(for: a.kind, otherwise: settings.look)
    }
    public static func defaultLook(for kind: AccountKind, otherwise: AppLook) -> AppLook {
        switch kind { case .icloud: .appleMail; case .gmail: .gmailWeb; case .other: otherwise }   // 0.5.1: the two very close ones
    }

    /// Corner radius of a card.
    public static func corner(for look: AppLook) -> Double {
        switch look { case .classic: 8; case .calm: 8; case .playful: 14; case .candy: 18; case .bleached: 3; case .sunny: 12; case .sleepy: 16; case .icloud: 10; case .gmail: 16; case .appleMail: 6; case .gmailWeb: 16 }
    }
    /// How strong the colour wash of a card is (0 to 1).
    public static func tintStrength(for look: AppLook) -> Double {
        switch look { case .classic: 0.10; case .calm: 0.07; case .playful: 0.14; case .candy: 0; case .bleached: 0; case .sunny: 0.22; case .sleepy: 0.12; case .icloud: 0; case .gmail: 0; case .appleMail: 0; case .gmailWeb: 0 }
    }

    /// The hue of a "#RRGGBB" colour in degrees (0 to 360); nil if it is not a colour.
    public static func hue(ofHex hex: String) -> Double? {
        let h = hex.replacingOccurrences(of: "#", with: "")
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        let r = Double((v >> 16) & 255) / 255, g = Double((v >> 8) & 255) / 255, b = Double(v & 255) / 255
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        if d == 0 { return 0 }
        var hue: Double
        if mx == r { hue = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
        else if mx == g { hue = (b - r) / d + 2 } else { hue = (r - g) / d + 4 }
        hue *= 60; if hue < 0 { hue += 360 }
        return hue
    }
}
