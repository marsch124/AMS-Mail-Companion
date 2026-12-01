import CoreGraphics
import Foundation

// Writes App/Resources/AppIcon.icon (the Mac's layered app icon, Icon Composer format): a flat bright blue tile with
// the white hand-drawn envelope from the AMS Icon Library (hand-drawn icon "envelope").
// The icon fills whatever shape it is given, so the drawn line is turned into one filled outline first.
// Run from the repo:  swift Tools/make-icon.swift
let canvas: CGFloat = 1024, share: CGFloat = 0.62, weight: CGFloat = 1.9
let s = canvas * share / 24, off = (canvas - 24 * s) / 2
var t = CGAffineTransform(translationX: off, y: off).scaledBy(x: s, y: s)
let key = CGMutablePath()
// envelope on the 24 grid (AMS Icon Library "envelope"): body 3.5…20.5 × 5.5…18.5 (radius 1.5), flap 4.2,6.6 → 12,13 → 19.8,6.6
key.addRoundedRect(in: CGRect(x: 3.5, y: 5.5, width: 17, height: 13), cornerWidth: 1.5, cornerHeight: 1.5, transform: t)
key.move(to: CGPoint(x: 4.2, y: 6.6), transform: t); key.addLine(to: CGPoint(x: 12, y: 13), transform: t); key.addLine(to: CGPoint(x: 19.8, y: 6.6), transform: t)
let outline = key.copy(strokingWithWidth: weight * s, lineCap: .round, lineJoin: .round, miterLimit: 4)
var d = ""
func f(_ v: CGFloat) -> String { String(format: "%.2f", v) }
outline.applyWithBlock { e in
    let p = e.pointee.points
    switch e.pointee.type {
    case .moveToPoint: d += "M\(f(p[0].x)) \(f(p[0].y))"
    case .addLineToPoint: d += "L\(f(p[0].x)) \(f(p[0].y))"
    case .addQuadCurveToPoint: d += "Q\(f(p[0].x)) \(f(p[0].y)) \(f(p[1].x)) \(f(p[1].y))"
    case .addCurveToPoint: d += "C\(f(p[0].x)) \(f(p[0].y)) \(f(p[1].x)) \(f(p[1].y)) \(f(p[2].x)) \(f(p[2].y))"
    case .closeSubpath: d += "Z"
    @unknown default: break
    }
}
let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"1024\" height=\"1024\" viewBox=\"0 0 1024 1024\"><path fill=\"#FFFFFF\" fill-rule=\"nonzero\" d=\"\(d)\"/></svg>\n"
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/AppIcon.icon")
try! FileManager.default.createDirectory(at: root.appendingPathComponent("Assets"), withIntermediateDirectories: true)
try! svg.write(to: root.appendingPathComponent("Assets/mark.svg"), atomically: true, encoding: .utf8)
// #1F7AE8, bright blue — his pick "1 Bright blue" (1 Dec 2026; it was calm warm red #C9502E until 0.3). TestFlight takes its
// page colour from this. The same by day and night, every glass effect off.
let bg = "srgb:0.12157,0.47843,0.90980,1.00000", white = "srgb:1.00000,1.00000,1.00000,1.00000"
let json = """
{
  "fill-specializations": [ { "value": { "solid": "\(bg)" } }, { "appearance": "dark", "value": { "solid": "\(bg)" } } ],
  "groups": [ { "layers": [ { "fill-specializations": [ { "value": { "solid": "\(white)" } }, { "appearance": "dark", "value": { "solid": "\(white)" } } ],
      "glass": false, "image-name": "mark.svg", "name": "Mark" } ],
    "name": "Mark", "blur-material": null, "lighting": "individual", "shadow": { "kind": "none", "opacity": 0 },
    "specular": false, "translucency": { "enabled": false, "value": 0 } } ],
  "supported-platforms": { "squares": [ "macOS" ] }
}
"""
try! json.write(to: root.appendingPathComponent("icon.json"), atomically: true, encoding: .utf8)
print("wrote", root.path)
