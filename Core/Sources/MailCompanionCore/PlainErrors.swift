import Foundation

/// An error that already knows its plain sentence (MailEngine's `MailProblem` is one).
public protocol PlainSpokenError: Error {
    /// One finished sentence for the screen, no prefix needed: "iCloud did not accept the password. …"
    var plainSentence: String { get }
    /// True when signing in again is the way out (the notice then offers a button to Settings › Accounts).
    var needsSignIn: Bool { get }
}

/// 0.21: turns ANY error into one plain sentence. The system's own text (`localizedDescription`, error codes, HTTP numbers)
/// never reaches the screen.
public enum PlainErrors {
    /// `service` = who was being talked to ("iCloud", "Gmail", "Harbour Weekly"), when known.
    public static func sentence(_ error: Error, service: String? = nil) -> String {
        let who = service ?? "the server"
        if let p = error as? PlainSpokenError { return p.plainSentence }
        if error is CancellationError { return "It was stopped before it finished." }
        if let u = error as? URLError {
            switch u.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
                return "This device is not connected to the internet. Try again when it is."
            case .timedOut: return "\(cap(who)) took too long to answer. Try again later."
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .resourceUnavailable:
                return "Could not reach \(who). Try again later."
            case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid,
                 .serverCertificateHasUnknownRoot, .clientCertificateRejected:
                return "The connection to \(who) was not safe, so it was stopped."
            case .cancelled: return "It was stopped before it finished."
            default: return "Could not reach \(who). Try again later."
            }
        }
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain {
            switch CocoaError.Code(rawValue: ns.code) {
            case .fileWriteOutOfSpace: return "There is no room left on this device."
            case .fileWriteNoPermission, .fileWriteVolumeReadOnly: return "This app may not save there. Choose another place."
            case .fileReadNoSuchFile, .fileNoSuchFile: return "That file is not there any more."
            case .fileReadNoPermission: return "This app may not open that file."
            case .fileReadCorruptFile, .propertyListReadCorrupt, .coderReadCorrupt: return "That file cannot be read."
            default: break
            }
            if (NSFileErrorMinimum...NSFileErrorMaximum).contains(ns.code) { return "The file could not be used. Try another place." }
        }
        if ns.domain == NSPOSIXErrorDomain {
            if ns.code == Int(ENOSPC) { return "There is no room left on this device." }
            return "Could not reach \(who). Try again later."
        }
        if ns.domain == NSURLErrorDomain { return "Could not reach \(who). Try again later." }
        return "Something went wrong with \(who). Try again later."
    }

    /// True when the way out is signing in again.
    public static func needsSignIn(_ error: Error) -> Bool { (error as? PlainSpokenError)?.needsSignIn ?? false }

    /// A web page's answer by number ("they answered 404") in plain words.
    public static func webAnswer(_ code: Int, who: String) -> String {
        switch code {
        case 200..<300: return ""
        case 404, 410: return "\(cap(who))'s page is not there any more."
        case 401, 403: return "\(cap(who)) did not let this app in."
        case 500..<600: return "\(cap(who))'s server has a problem. Try again later."
        default: return "\(cap(who)) did not answer as expected. Try again later."
        }
    }

    private static func cap(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
