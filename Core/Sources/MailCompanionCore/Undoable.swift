import Foundation

/// Something that was just done and can be taken back for a few seconds.
public struct UndoableStep: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable { case moved(from: MailFolder, to: MailFolder), sent }
    public var id = UUID()
    public var kind: Kind
    public var messages: [MailMessage]
    public var words: String           // "Moved to Travel 2027"
    public var until: Date
    public init(kind: Kind, messages: [MailMessage], words: String, until: Date) {
        self.kind = kind; self.messages = messages; self.words = words; self.until = until
    }
}
