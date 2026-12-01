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
        for look in [AppLook.candy, .bleached, .sunny, .sleepy] {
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
    func testNewLooksCornersAndTints() {
        XCTAssertEqual(LookRules.corner(for: .candy), 14); XCTAssertEqual(LookRules.tintStrength(for: .candy), 0.16)
        XCTAssertEqual(LookRules.corner(for: .bleached), 12); XCTAssertEqual(LookRules.tintStrength(for: .bleached), 0.08)
        XCTAssertEqual(LookRules.corner(for: .sunny), 10); XCTAssertEqual(LookRules.tintStrength(for: .sunny), 0.12)
        XCTAssertEqual(LookRules.corner(for: .sleepy), 12); XCTAssertEqual(LookRules.tintStrength(for: .sleepy), 0.07)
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
        XCTAssertEqual(p.parts.map(\.day), ["#6B5CD6", "#2E70DE", "#D9542B", "#CC8C1A", "#408C4D"])
        XCTAssertEqual(p.parts.map(\.night), ["#A79BFF", "#6AA6FF", "#FF8A66", "#F2B84B", "#6CCB7E"])   // brighter by night
    }
    func testPlayfulIsRounderAndCalmIsSofter() {
        XCTAssertGreaterThan(LookRules.corner(for: .playful), LookRules.corner(for: .classic))
        XCTAssertLessThan(LookRules.tintStrength(for: .calm), LookRules.tintStrength(for: .classic))
    }

    func testTheFourNewLooksHaveTheirOwnPageColours() {
        for look in [AppLook.candy, .bleached, .sunny, .sleepy] { XCTAssertNotNil(LookRules.page(for: look)) }
        for look in [AppLook.classic, .calm, .playful] { XCTAssertNil(LookRules.page(for: look)) }
        let pages = [AppLook.candy, .bleached, .sunny, .sleepy].compactMap { LookRules.page(for: $0)?.list.day }
        XCTAssertEqual(Set(pages).count, 4)
    }
}
