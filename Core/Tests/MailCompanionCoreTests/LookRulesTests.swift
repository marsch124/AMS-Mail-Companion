import XCTest
@testable import MailCompanionCore

final class LookRulesTests: XCTestCase {
    private func luminance(_ hex: String) -> Double {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0
        let c = [Double((v >> 16) & 255), Double((v >> 8) & 255), Double(v & 255)].map { x -> Double in
            let s = x / 255; return s <= 0.03928 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4) }
        return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    }
    private func contrast(_ a: String, _ b: String) -> Double {
        let x = luminance(a), y = luminance(b); return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
    private func saturation(_ hex: String) -> Double {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0
        let c = [Double((v >> 16) & 255), Double((v >> 8) & 255), Double(v & 255)].map { $0 / 255 }
        let mx = c.max()!, mn = c.min()!, l = (mx + mn) / 2
        return mx == mn ? 0 : (mx - mn) / (1 - abs(2 * l - 1))
    }
    func testEveryLookHasSevenValidColours() {
        for look in AppLook.allCases {
            let all = LookRules.palette(for: look).all
            XCTAssertEqual(all.count, 7, "\(look)")
            for c in all { for hex in [c.day, c.night] { XCTAssertNotNil(LookRules.hue(ofHex: hex), "\(look) \(hex)") } }
        }
    }
    func testNewLooksAreReadableAsText() {   // 3:1 against white by day, against #1E1E1E by night
        for look in [AppLook.candy, .bleached, .sunny, .sleepy, .icloud, .gmail, .appleMail, .gmailWeb] {
            for c in LookRules.palette(for: look).all {
                XCTAssertGreaterThanOrEqual(contrast(c.day, "#FFFFFF"), 3.0, "\(look) day \(c.day)")
                XCTAssertGreaterThanOrEqual(contrast(c.night, "#1E1E1E"), 3.0, "\(look) night \(c.night)")
            }
        }
    }
    func testNoNewLookIsTeal() {   // hue 160 to 195 with saturation above 0.25 is refused
        for look in [AppLook.candy, .bleached, .sunny, .sleepy] {
            for c in LookRules.palette(for: look).all {
                for hex in [c.day, c.night] {
                    let h = LookRules.hue(ofHex: hex) ?? 0
                    XCTAssertFalse((160...195).contains(h) && saturation(hex) > 0.25, "\(look) \(hex)")
                }
            }
        }
    }
    func testEveryLookIsItsOwn() {   // 0.5: his "much more distinct" — no two looks share colours, cards, letters and corners
        let keys = AppLook.allCases.map { l in
            "\(LookRules.palette(for: l).parts.map(\.day))|\(LookRules.card(for: l))|\(LookRules.letters(for: l))|\(LookRules.corner(for: l))|\(LookRules.page(for: l)?.list.day ?? "-")"
        }
        XCTAssertEqual(Set(keys).count, AppLook.allCases.count)
        XCTAssertEqual(LookRules.card(for: .candy), .outline); XCTAssertEqual(LookRules.letters(for: .bleached), .serif)
        XCTAssertEqual(LookRules.letters(for: .candy), .rounded); XCTAssertEqual(LookRules.searchCorner(for: .gmail), 18)
    }
    func testPartColoursReadOnTheirOwnPages() {   // 3:1 for every part colour on each of the look's three column colours
        for look in AppLook.allCases {
            guard let page = LookRules.page(for: look) else { continue }
            for c in LookRules.palette(for: look).parts {
                for bg in [page.folders, page.list, page.conversation] {
                    XCTAssertGreaterThanOrEqual(contrast(c.day, bg.day), 3.0, "\(look) day \(c.day) on \(bg.day)")
                    XCTAssertGreaterThanOrEqual(contrast(c.night, bg.night), 3.0, "\(look) night \(c.night) on \(bg.night)")
                }
            }
        }
    }
    func testNoLookUsesTealOrCyan() {
        for look in AppLook.allCases {
            for c in LookRules.palette(for: look).all {
                for hex in [c.day, c.night] {
                    let h = LookRules.hue(ofHex: hex)
                    XCTAssertNotNil(h, "\(look) \(hex)")
                    XCTAssertFalse((160...200).contains(h ?? 0), "\(look) \(hex) hue \(h ?? -1) is teal/cyan")
                }
            }
        }
    }
    func testClassicIsTheLookOfZeroPointOne() {
        let p = LookRules.palette(for: .classic)
        // 0.21: conversation and keys a little darker (4.5:1), search pink (amber is the star's alone)
        XCTAssertEqual(p.parts.map(\.day), ["#6B5CD6", "#2E70DE", "#CB4C24", "#C74080", "#3D8549"])
        XCTAssertEqual(p.parts.map(\.night), ["#A79BFF", "#6AA6FF", "#FF8A66", "#FF86BC", "#6CCB7E"])   // brighter by night
    }
    func testPlayfulIsRounderAndCalmIsSofter() {
        XCTAssertGreaterThan(LookRules.corner(for: .playful), LookRules.corner(for: .classic))
        XCTAssertLessThan(LookRules.tintStrength(for: .calm), LookRules.tintStrength(for: .classic))
    }

    func testTheFourNewLooksHaveTheirOwnPageColours() {
        for look in [AppLook.candy, .bleached, .sunny, .sleepy, .icloud, .gmail] { XCTAssertNotNil(LookRules.page(for: look)) }
        for look in [AppLook.classic, .calm, .playful] { XCTAssertNil(LookRules.page(for: look)) }
        let pages = [AppLook.candy, .bleached, .sunny, .sleepy].compactMap { LookRules.page(for: $0)?.folders.day }
        XCTAssertEqual(Set(pages).count, 4)
    }

    func testEachAccountItsOwnLook() {
        var s = AppSettings(); s.look = .sunny
        let icloud = MailAccount.icloud(address: "me@example.com"), gmail = MailAccount.gmail(address: "me@example.org")
        XCTAssertEqual(LookRules.look(account: gmail, settings: s), .sunny)            // off: the one look
        s.lookPerAccount = true
        XCTAssertEqual(LookRules.look(account: icloud, settings: s), .appleMail)
        XCTAssertEqual(LookRules.look(account: gmail, settings: s), .gmailWeb)
        s.accountLooks[gmail.id] = .candy
        XCTAssertEqual(LookRules.look(account: gmail, settings: s), .candy)
        XCTAssertEqual(LookRules.look(account: nil, settings: s), .sunny)
    }

    func testTextColoursReadAtFourAndAHalf() {   // 0.21 (U-M13): every look colour on each of its page colours, day and night
        for look in AppLook.allCases {
            let page = LookRules.page(for: look)
            let day = page.map { [$0.folders.day, $0.list.day, $0.conversation.day] } ?? ["#FFFFFF"]
            let night = page.map { [$0.folders.night, $0.list.night, $0.conversation.night] } ?? ["#1E1E1E"]
            for c in LookRules.palette(for: look).all {
                for bg in day { XCTAssertGreaterThanOrEqual(contrast(c.day, bg), 4.5, "\(look) day \(c.day) on \(bg)") }
                for bg in night { XCTAssertGreaterThanOrEqual(contrast(c.night, bg), 4.5, "\(look) night \(c.night) on \(bg)") }
            }
        }
    }
    func testSignalColoursAreFixedAndReadOnEveryLook() {   // 0.21 (U-M12): one set for all looks; text 4.5, shapes 3
        let s = LookRules.signals
        for look in AppLook.allCases {
            let page = LookRules.page(for: look)
            let day = page.map { [$0.list.day, $0.conversation.day] } ?? ["#FFFFFF"]
            let night = page.map { [$0.list.night, $0.conversation.night] } ?? ["#1E1E1E"]
            for (c, need) in [(s.danger, 4.5), (s.warning, 4.5), (s.success, 4.5), (s.star, 3.0), (s.unread, 3.0)] {
                for bg in day { XCTAssertGreaterThanOrEqual(contrast(c.day, bg), need, "\(look) \(c.day) on \(bg)") }
                for bg in night { XCTAssertGreaterThanOrEqual(contrast(c.night, bg), need, "\(look) \(c.night) on \(bg)") }
            }
        }
        for c in s.all { for hex in [c.day, c.night] { XCTAssertFalse((160...200).contains(LookRules.hue(ofHex: hex) ?? 0), hex) } }
    }
}
