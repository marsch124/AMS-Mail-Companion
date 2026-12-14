import Foundation
import MailCompanionCore
import SwiftMail
import NIOCore

/// What went wrong, in plain words. Never holds a password or the server's own text (which may echo credentials).
public enum MailProblem: LocalizedError, Equatable, Sendable, PlainSpokenError {
    case unreachable(service: String)
    case wrongPassword(service: String)
    case timeout
    case noFolder(String)           // "Sent", "Drafts"
    case cannotMoveSafely(service: String)
    case rejectedRecipient
    case notSent(service: String)
    case other(service: String)

    public var errorDescription: String? {
        switch self {
        case .unreachable(let s): return "Could not reach \(s). Will try again."
        case .wrongPassword(let s): return "\(s) did not accept the password. Open Settings › Accounts and sign in again."
        case .timeout: return "The mail server took too long. Will try again."
        case .noFolder(let n) where n == "attachment": return "This file is no longer in the mail on the server."
        case .noFolder(let n): return "This account has no \(n) folder yet."
        case .cannotMoveSafely(let s): return "\(s) cannot move mail safely. Nothing was changed."
        case .rejectedRecipient: return "The mail server did not accept one of the addresses."
        case .notSent(let s): return "\(s) did not send the mail."
        case .other(let s): return "Something went wrong with \(s). Will try again."
        }
    }

    public var plainSentence: String { errorDescription ?? "Something went wrong. Try again later." }
    public var needsSignIn: Bool { if case .wrongPassword = self { return true }; return false }

    /// Whether a second try on a fresh connection makes sense.
    static func isConnectionLoss(_ error: Error) -> Bool {
        if let e = error as? MailProblem { return e == .timeout }
        if let e = error as? IMAPError {
            switch e { case .connectionFailed, .timeout, .greetingFailed: return true; default: return false }
        }
        if error is ChannelError || error is IOError { return true }
        // NIO's own connect and TLS failures (NIOConnectionError, NIOSSLError …).
        if String(describing: type(of: error)).hasPrefix("NIO") { return true }
        if let e = error as? SMTPError, case .connectionFailed = e { return true }
        let ns = error as NSError
        return ns.domain == NSPOSIXErrorDomain || ns.domain == NSURLErrorDomain
    }

    /// Any error from SwiftMail or the network → one of the plain sentences.
    static func from(_ error: Error, service: String) -> MailProblem {
        if let e = error as? MailProblem { return e }
        if let e = error as? IMAPError {
            switch e {
            case .authFailed, .loginFailed, .unsupportedAuthMechanism: return .wrongPassword(service: service)
            case .timeout: return .timeout
            case .connectionFailed, .greetingFailed: return .unreachable(service: service)
            default: return .other(service: service)
            }
        }
        if let e = error as? SMTPSendError {
            if case .timedOut = e.reason { return .timeout }
            if case .connectionLost = e.reason { return .unreachable(service: service) }
            if e.rejectedRecipient != nil { return .rejectedRecipient }
            return .notSent(service: service)
        }
        if let e = error as? SMTPError {
            switch e {
            case .authenticationFailed: return .wrongPassword(service: service)
            case .connectionFailed, .tlsFailed: return .unreachable(service: service)
            case .invalidEmailAddress: return .rejectedRecipient
            default: return .notSent(service: service)
            }
        }
        if isConnectionLoss(error) { return .unreachable(service: service) }
        if error is CancellationError { return .other(service: service) }
        return .other(service: service)
    }
}
