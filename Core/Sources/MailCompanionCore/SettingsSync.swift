import Foundation

/// 0.10: settings travel between the Mac, iPhone and iPad through iCloud (key-value store, one JSON).
/// What belongs to ONE device stays on it: column widths, folders hidden, the menu bar, Safe mode, Search in.
public enum SettingsSync {
    /// The remote settings, with this device's own things kept.
    public static func applying(_ remote: AppSettings, onto local: AppSettings) -> AppSettings {
        var s = remote
        s.folderColumnWidth = local.folderColumnWidth; s.listColumnWidth = local.listColumnWidth
        s.foldersHidden = local.foldersHidden; s.safeMode = local.safeMode
        s.menuBarOn = local.menuBarOn; s.menuBarMark = local.menuBarMark; s.menuListSize = local.menuListSize
        s.searchField = local.searchField; s.searchPlace = local.searchPlace
        return s
    }

    /// True when the two differ in what travels (device-only things do not count).
    public static func differ(_ a: AppSettings, _ b: AppSettings) -> Bool { applying(a, onto: b) != b }

    public enum Step: Equatable { case nothing, takeRemote, sendLocal }
    /// At start and on every change from iCloud: who is newer? `localStamp` = when this device last changed or took settings.
    /// A device that never had settings (no stamp) always takes the remote ones; settings without accounts are never sent over real ones.
    public static func step(local: AppSettings, localStamp: Date?, remote: AppSettings?, remoteStamp: Date?) -> Step {
        guard let remote, let remoteStamp else { return local.accounts.isEmpty ? .nothing : .sendLocal }
        guard differ(remote, local) else { return .nothing }
        guard let localStamp else { return .takeRemote }
        if remoteStamp > localStamp { return .takeRemote }
        if local.accounts.isEmpty && !remote.accounts.isEmpty { return .takeRemote }
        return localStamp > remoteStamp ? .sendLocal : .nothing
    }
}
