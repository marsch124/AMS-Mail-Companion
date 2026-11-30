import Foundation

/// Where "Go through" stands: the conversations still to look at, the place in them, and what was handled or skipped.
public struct GoThroughRules: Equatable, Sendable {
    public private(set) var ids: [String]
    public private(set) var position: Int
    public private(set) var handled = 0
    public private(set) var skipped = 0
    private var finished = false

    /// Starts at `startID` when it is in the list, else at the first.
    public init(ids: [String], startID: String? = nil) {
        self.ids = ids
        position = startID.flatMap { ids.firstIndex(of: $0) } ?? 0
        finished = ids.isEmpty
    }

    public var current: String? { isDone ? nil : ids[position] }
    public var isDone: Bool { finished || position >= ids.count }
    public var isAtLast: Bool { !isDone && position == ids.count - 1 }
    /// Everything seen so far plus what is still waiting: stays steady while mails leave the list.
    public var total: Int { handled + ids.count }
    public var fraction: Double { total == 0 ? 1 : isDone ? 1 : Double(handled + position) / Double(total) }

    /// "Go through · Inbox · 3 of 12"
    public func progressWords(folder: String) -> String {
        isDone ? "Go through · \(folder) · all \(total) seen" : "Go through · \(folder) · \(handled + position + 1) of \(total)"
    }
    /// "You handled 7 conversations · 2 skipped"
    public var summaryWords: String {
        "You handled \(handled) \(handled == 1 ? "conversation" : "conversations")" + (skipped > 0 ? " · \(skipped) skipped" : "")
    }

    /// Skip: on to the next without doing anything. Past the last one it is done.
    public mutating func skip() { guard !isDone else { return }; skipped += 1; position += 1; if position >= ids.count { finished = true } }
    /// Back one (never before the first).
    public mutating func back() { guard !ids.isEmpty else { return }; finished = false; position = min(max(position - 1, 0), ids.count - 1) }
    /// The user moved to another conversation of the list (a key or a click): follow, counting jumps forward as skipped.
    public mutating func moved(to id: String) {
        guard let i = ids.firstIndex(of: id), i != position, !isDone || i < ids.count else { return }
        if i > position { skipped += i - position }
        finished = false; position = i
    }
    /// The list changed (a mail was put away, moved, trashed, or new mail came). If the one in view left it, that is one handled;
    /// the next one slides into its place.
    public mutating func advance(afterListChangedTo new: [String]) {
        let cur = current
        ids = new
        guard !finished else { return }
        if let cur, let i = new.firstIndex(of: cur) { position = i }
        else { handled += 1; position = min(position, new.count); if position >= new.count { finished = true } }
    }
}
