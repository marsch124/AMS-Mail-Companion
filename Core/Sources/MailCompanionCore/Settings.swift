import Foundation

/// Everything the user tailors. One small JSON file that syncs through iCloud (no mail, no passwords).
/// Tolerant decoding: an older or newer file never fails to load.
public struct AppSettings: Codable, Hashable, Sendable {
    public var accounts: [MailAccount] = []
    public var favouriteFolderIDs: [String] = []
    public var recentFolderIDs: [String] = []          // newest first, at most 12
    public var keys: [String: KeyStroke] = [:]         // only the keys the user changed (MailAction.rawValue → key)
    public var foldersHidden = false
    public var undoSeconds = 10
    public var safeMode = false                        // read-only: nothing is moved, sent or changed
    public var previewLines = 1
    public init() {}
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        accounts = (try? c.decode([MailAccount].self, forKey: .accounts)) ?? []
        favouriteFolderIDs = (try? c.decode([String].self, forKey: .favouriteFolderIDs)) ?? []
        recentFolderIDs = (try? c.decode([String].self, forKey: .recentFolderIDs)) ?? []
        keys = (try? c.decode([String: KeyStroke].self, forKey: .keys)) ?? [:]
        foldersHidden = (try? c.decode(Bool.self, forKey: .foldersHidden)) ?? false
        undoSeconds = (try? c.decode(Int.self, forKey: .undoSeconds)) ?? 10
        safeMode = (try? c.decode(Bool.self, forKey: .safeMode)) ?? false
        previewLines = (try? c.decode(Int.self, forKey: .previewLines)) ?? 1
    }
    public func key(for action: MailAction) -> KeyStroke? { keys[action.rawValue] ?? MailAction.defaultKeys[action] }
    public mutating func noteUse(of folderID: String) {
        recentFolderIDs.removeAll { $0 == folderID }; recentFolderIDs.insert(folderID, at: 0)
        recentFolderIDs = Array(recentFolderIDs.prefix(12))
    }
}
