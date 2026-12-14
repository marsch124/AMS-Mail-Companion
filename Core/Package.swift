// swift-tools-version: 6.0
// MailCompanionCore = the rules (no network, tested with `swift test`). MailEngine = talks to the mail servers.
import PackageDescription

let package = Package(
    name: "MailCompanionCore",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "MailCompanionCore", targets: ["MailCompanionCore"]),
        .library(name: "MailEngine", targets: ["MailEngine"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift", from: "7.0.0"),
        // 0.21: SwiftMail carries all mail traffic (TLS, sign-in): only fix releases are taken by themselves.
        .package(url: "https://github.com/Cocoanetics/SwiftMail", .upToNextMinor(from: "1.15.0")),
        // SwiftMail 1.15 still supports older systems; swift-nio-imap 0.5 does not — keep 0.4 until SwiftMail moves.
        .package(url: "https://github.com/apple/swift-nio-imap", "0.4.0"..<"0.5.0"),
    ],
    targets: [
        .target(name: "MailCompanionCore",
                dependencies: [.product(name: "GRDB", package: "GRDB.swift")],
                swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "MailEngine",
                dependencies: ["MailCompanionCore", .product(name: "SwiftMail", package: "SwiftMail")],
                swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "MailCompanionCoreTests", dependencies: ["MailCompanionCore"],
                    swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
