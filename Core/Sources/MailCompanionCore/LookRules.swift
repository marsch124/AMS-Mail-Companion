import Foundation

/// One colour of a look: a hex for daylight and one for night ("#RRGGBB").
public struct LookColor: Hashable, Sendable {
    public let day: String, night: String
    public init(day: String, night: String) { self.day = day; self.night = night }
    public func hex(dark: Bool) -> String { dark ? night : day }
}

/// The five part colours of a look (folders violet, list blue, conversation warm red, search amber, keys green)
/// plus two more for the people in a conversation. The meaning of each colour is the same in every look.
public struct LookPalette: Hashable, Sendable {
    public let folders, list, conversation, search, keys, personTwo, personFive: LookColor
    /// The five part colours in the order shown on the look tiles.
    public var parts: [LookColor] { [folders, list, conversation, search, keys] }
    public var all: [LookColor] { parts + [personTwo, personFive] }
}

/// The numbers behind the three looks, so a small test can check them. The app turns them into colours (`Theme`).
public enum LookRules {
    public static func palette(for look: AppLook) -> LookPalette {
        switch look {
        case .classic:   // by day exactly the colours of 0.1; by night brighter ones of the same families (his pick, 30 Nov 2026)
            return LookPalette(folders: .init(day: "#6B5CD6", night: "#A79BFF"), list: .init(day: "#2E70DE", night: "#6AA6FF"),
                               conversation: .init(day: "#D9542B", night: "#FF8A66"), search: .init(day: "#CC8C1A", night: "#F2B84B"),
                               keys: .init(day: "#408C4D", night: "#6CCB7E"),
                               personTwo: .init(day: "#7A54CC", night: "#C29BFF"), personFive: .init(day: "#C74080", night: "#FF86BC"))
        case .calm:      // softer, slightly greyed, close together; text still readable
            return LookPalette(folders: .init(day: "#6F66AD", night: "#9A92D0"), list: .init(day: "#4673AD", night: "#7AA2D6"),
                               conversation: .init(day: "#B5654F", night: "#D98F7A"), search: .init(day: "#A8803A", night: "#D1AE6A"),
                               keys: .init(day: "#5F8D6A", night: "#8DB89A"),
                               personTwo: .init(day: "#8470AD", night: "#A998D0"), personFive: .init(day: "#A8587F", night: "#D08AAC"))
        case .playful:   // brighter and friendlier; flat colours
            return LookPalette(folders: .init(day: "#7A5AF0", night: "#A58BFF"), list: .init(day: "#1F7AF5", night: "#5AA0FF"),
                               conversation: .init(day: "#F2552C", night: "#FF7A55"), search: .init(day: "#E8920A", night: "#FFBE3D"),
                               keys: .init(day: "#2FAE5A", night: "#4CD07A"),
                               personTwo: .init(day: "#9B5CF0", night: "#B98BFF"), personFive: .init(day: "#E0408A", night: "#FF74B0"))
        case .candy:   // saturated sweet-shop colours: grape, sky blue, bubble-gum, lemon, mint-apple; bright but solid
            return LookPalette(folders: .init(day: "#8F3FD6", night: "#C39BFF"), list: .init(day: "#2D80E6", night: "#7DB6FF"),
                               conversation: .init(day: "#E83F5B", night: "#FF8497"), search: .init(day: "#B98A00", night: "#FFD23F"),
                               keys: .init(day: "#2F9E4E", night: "#7FDC8B"),
                               personTwo: .init(day: "#A845D8", night: "#D79BFF"), personFive: .init(day: "#E0388A", night: "#FF86C0"))
        case .bleached:   // sun-bleached, washed-out pastels with a little grey, like a faded beach towel
            return LookPalette(folders: .init(day: "#837AB8", night: "#B9B1E6"), list: .init(day: "#5A8CC0", night: "#9EC3EA"),
                               conversation: .init(day: "#C9705F", night: "#EBA595"), search: .init(day: "#A8883E", night: "#DCC585"),
                               keys: .init(day: "#5E9370", night: "#A5CDB1"),
                               personTwo: .init(day: "#9275B5", night: "#C5ADE0"), personFive: .init(day: "#BC6A92", night: "#E3A7C4"))
        case .sunny:   // warm sunshine: golden, orange-coral, warm sky blue, leafy green
            return LookPalette(folders: .init(day: "#8A5BC4", night: "#BE9AF0"), list: .init(day: "#2F7FC8", night: "#6FB4F0"),
                               conversation: .init(day: "#E0572A", night: "#FF9068"), search: .init(day: "#B8860B", night: "#FFD048"),
                               keys: .init(day: "#4A8F2A", night: "#8CD060"),
                               personTwo: .init(day: "#9A58BE", night: "#D09CF0"), personFive: .init(day: "#D2486A", night: "#FF8FA6"))
        case .sleepy:   // sweet and drowsy: dusky lavender, twilight blue, muted rose, honey, sage
            return LookPalette(folders: .init(day: "#7A6BB0", night: "#B3A6E0"), list: .init(day: "#5878B0", night: "#98B4E0"),
                               conversation: .init(day: "#B0646E", night: "#DE9AA2"), search: .init(day: "#A98233", night: "#DDB866"),
                               keys: .init(day: "#5F8A66", night: "#A0C8A6"),
                               personTwo: .init(day: "#8A6BA8", night: "#BFA3D8"), personFive: .init(day: "#A8588A", night: "#D697BC"))
        }
    }

    /// Corner radius of a card.
    public static func corner(for look: AppLook) -> Double {
        switch look { case .classic: 8; case .calm: 8; case .playful: 14; case .candy: 14; case .bleached: 12; case .sunny: 10; case .sleepy: 12 }
    }
    /// How strong the colour wash of a card is (0 to 1).
    public static func tintStrength(for look: AppLook) -> Double {
        switch look { case .classic: 0.10; case .calm: 0.07; case .playful: 0.14; case .candy: 0.16; case .bleached: 0.08; case .sunny: 0.12; case .sleepy: 0.07 }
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
