import Foundation

/// Sizes of the window and its three columns (folders | mail list | conversation). Pure rules, no screens.
public enum WindowRules {
    public static let minWindowWidth = 900.0, minWindowHeight = 520.0
    public static let folderRange: ClosedRange<Double> = 160...320, folderStart = 210.0
    public static let listRange: ClosedRange<Double> = 260...520, listStart = 340.0
    public static let conversationMinimum = 380.0

    /// The size of the main window the very first time: 90 % of the visible width (at most 1440),
    /// 92 % of the visible height (at most 900), never below the window minimum 900 x 520.
    public static func startSize(visibleWidth: Double, visibleHeight: Double) -> (width: Double, height: Double) {
        (max(minWindowWidth, min(1440, (visibleWidth * 0.9).rounded())),
         max(minWindowHeight, min(900, (visibleHeight * 0.92).rounded())))
    }

    /// The widths the columns really get. `available` = width for the columns (dividers already taken off).
    /// The conversation keeps at least 380: the list shrinks first (down to 260), then the folders (down to 160).
    public static func columnWidths(folder: Double, list: Double, available: Double, foldersHidden: Bool) -> (folder: Double, list: Double) {
        var f = foldersHidden ? 0 : min(max(folder, folderRange.lowerBound), folderRange.upperBound)
        var l = min(max(list, listRange.lowerBound), listRange.upperBound)
        if f + l + conversationMinimum > available {
            l = max(listRange.lowerBound, available - conversationMinimum - f)
            if f + l + conversationMinimum > available, !foldersHidden {
                f = max(folderRange.lowerBound, available - conversationMinimum - l)
            }
        }
        return (f, l)
    }

    /// The most a column may grow to while dragged: its own limit, and the conversation keeps 380 next to `other`.
    public static func dragged(_ proposed: Double, range: ClosedRange<Double>, other: Double, available: Double) -> Double {
        let upper = min(range.upperBound, max(range.lowerBound, available - conversationMinimum - other))
        return min(max(proposed, range.lowerBound), upper)
    }
}
