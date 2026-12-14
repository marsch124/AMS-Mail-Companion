import Foundation

/// The one line under the folders that says how the last check for mail went — in plain words.
public enum SyncWords {
    /// A first load is tried this many times by itself (one minute apart) before the line asks the user to check.
    public static let firstLoadTries = 5

    /// `problems` = finished sentences (0.21: no "Could not reach" in front — a wrong password is not "could not reach").
    /// `stillLoading` = accounts whose very first load has not finished; `tries` = which try this was (1 = the first).
    public static func status(problems: [String], stillLoading: [String], tries: Int, filed: String?, time: String, checkKey: String?) -> String {
        if !problems.isEmpty { return problems.joined(separator: " ") }
        if !stillLoading.isEmpty {
            let names = stillLoading.joined(separator: " and ")
            if tries >= firstLoadTries { return "\(names) could not be loaded yet. Press \(checkKey ?? "Check for mail now") to try again." }
            return "Still loading \(names) for the first time — trying again in a minute"
        }
        return "Up to date · checked \(time)" + (filed.map { " · " + $0 } ?? "")
    }
}
