import XCTest
@testable import MailCompanionCore

final class LookRulesTests: XCTestCase {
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
}
