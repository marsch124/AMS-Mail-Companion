import SwiftUI
import AppKit
import MailCompanionCore

/// The envelope in the menu bar (0.6): a click shows the list, a two-finger click a short menu, resting the pointer says
/// how much mail waits and when the app last checked.
@MainActor
final class MenuBarController: NSObject {
    static let shared = MenuBarController()
    private var item: NSStatusItem?
    private var popover: NSPopover?
    private weak var model: AppModel?
    private var clock: Timer?

    func attach(_ model: AppModel) {
        self.model = model
        // A full menu bar hides a new icon at the far left; this place sits next to the other AMS icons.
        // It is the place AMS Mail Menu had. A place the user drags it to is kept.
        let key = "NSStatusItem Preferred Position MailCompanionMenu"
        if UserDefaults.standard.object(forKey: key) == nil { UserDefaults.standard.set(290, forKey: key) }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "MailCompanionMenu"
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.setAccessibilityIdentifier("menubar-envelope")
        self.item = item
        MacLockWatch.start(model)                  // 0.21: the lock watches the screen and sleep even with no window open
        AppLock.shared.appStarted(enabled: model.settings.appLock)
        clock = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in Task { @MainActor in MenuBarController.shared.refresh() } }
        watch()
    }

    /// Redraws whenever what the envelope shows changes.
    private func watch() {
        withObservationTracking { refresh() } onChange: { Task { @MainActor in MenuBarController.shared.watch() } }
    }

    func refresh() {
        guard let model, let item, let button = item.button else { return }
        let s = model.settings
        item.isVisible = s.menuBarOn
        let unread = model.menuUnread
        _ = AppLock.shared.locked   // watched: the hover text hides the time of the newest mail while locked
        let icon = MenuBarRules.icon(unread: unread, problem: model.syncProblem)
        button.image = MenuBarArt.image(icon, mark: s.menuBarMark)
        let words = icon == .problem ? nil : MenuBarRules.markText(unread: unread, mark: s.menuBarMark)
        button.title = words.map { " " + $0 } ?? ""
        button.imagePosition = .imageLeading
        button.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        button.toolTip = AppLock.shared.covers(enabled: s.appLock) ? "AMS Mail Companion is locked"
            : MenuBarRules.hover(unread: unread, newestUnread: model.menuNewestUnread, checked: model.checkFinished, problem: model.syncProblem, now: Date())
        _ = model.menuMail   // watched: the list changes the hover's "newest at"
    }

    @objc private func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true { showMenu() } else { togglePanel() }
    }

    private func togglePanel() {
        guard let model, let button = item?.button else { return }
        if let p = popover, p.isShown { p.performClose(nil); return }
        AppLock.shared.lookedIn(enabled: model.settings.appLock, after: 60)   // 0.21: away for a minute → locked before the list shows; the minute is not reset
        let p = NSPopover()
        p.behavior = .transient
        let host = NSHostingController(rootView: MenuBarPanel(close: { [weak p] in p?.performClose(nil) })
            .environment(model).fontDesign(Theme.fontDesign))
        host.sizingOptions = .preferredContentSize
        p.contentViewController = host
        popover = p
        NSApp.activate()
        p.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        p.contentViewController?.view.window?.makeKey()
    }

    private func showMenu() {
        guard let item else { return }
        popover?.performClose(nil)
        let menu = NSMenu()
        for entry in MenuBarRules.IconMenuEntry.allCases {
            if entry == .separator { menu.addItem(.separator()); continue }
            let mi = NSMenuItem(title: entry.title, action: #selector(menuChose(_:)), keyEquivalent: "")
            mi.target = self; mi.representedObject = entry.rawValue
            mi.image = NSImage(systemSymbolName: Self.symbol(entry), accessibilityDescription: nil)
            menu.addItem(mi)
        }
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    private static func symbol(_ e: MenuBarRules.IconMenuEntry) -> String {
        switch e {
        case .checkNow: "arrow.clockwise"; case .openApp: "macwindow"; case .goThrough: "rectangle.stack"
        case .settings: "gearshape"; case .quit: "power"; case .separator: ""
        }
    }

    @objc private func menuChose(_ sender: NSMenuItem) {
        guard let model, let raw = sender.representedObject as? String, let e = MenuBarRules.IconMenuEntry(rawValue: raw) else { return }
        switch e {
        case .checkNow: model.perform(.checkNow)
        case .openApp: model.showMainWindow()
        case .goThrough: model.goThroughFromMenu()
        case .settings: model.showSettingsWindow()
        case .quit: NSApp.terminate(nil)
        case .separator: break
        }
    }
}

/// The envelope's three looks. Blue = mail not read (always blue, in every look); orange = a problem, and nothing else.
enum MenuBarArt {
    static func image(_ icon: MenuBarRules.Icon, mark: MenuBarMark) -> NSImage? {
        let size = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        switch icon {
        case .new where mark != .plain:
            let img = NSImage(systemSymbolName: "envelope.fill", accessibilityDescription: "Mail not read")?
                .withSymbolConfiguration(size.applying(.init(paletteColors: [.systemBlue])))
            img?.isTemplate = false
            return img
        case .problem:
            guard let env = NSImage(systemSymbolName: "envelope", accessibilityDescription: "A problem")?
                .withSymbolConfiguration(size.applying(.init(paletteColors: [.systemOrange]))) else { return nil }
            let out = NSImage(size: NSSize(width: env.size.width + 5, height: max(env.size.height, 16)), flipped: false) { r in
                env.draw(in: NSRect(x: 0, y: (r.height - env.size.height) / 2, width: env.size.width, height: env.size.height))
                let dot = NSRect(x: r.width - 9, y: r.height - 9, width: 9, height: 9)
                NSColor.systemOrange.setFill(); NSBezierPath(ovalIn: dot).fill()
                let bang = NSAttributedString(string: "!", attributes: [.font: NSFont.systemFont(ofSize: 7.5, weight: .heavy), .foregroundColor: NSColor.white])
                let b = bang.size()
                bang.draw(at: NSPoint(x: dot.midX - b.width / 2, y: dot.midY - b.height / 2))
                return true
            }
            out.isTemplate = false
            return out
        default:
            let img = NSImage(systemSymbolName: "envelope", accessibilityDescription: "No new mail")?.withSymbolConfiguration(size)
            img?.isTemplate = true
            return img
        }
    }
}
