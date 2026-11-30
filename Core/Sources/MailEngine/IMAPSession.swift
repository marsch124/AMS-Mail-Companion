import Foundation
import MailCompanionCore
import SwiftMail

/// The one connection of an account. Commands run one after the other (a gate, not just an actor: an actor
/// would let a second command start while the first waits for the server). Connects lazily, reconnects once.
actor IMAPSession {
    private let account: MailAccount
    private let password: @Sendable () -> String?
    private let options: IMAPTransport.Options
    private var server: IMAPServer?
    private var busy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(account: MailAccount, password: @escaping @Sendable () -> String?, options: IMAPTransport.Options) {
        self.account = account; self.password = password; self.options = options
    }

    private func acquire() async {
        if !busy { busy = true; return }
        await withCheckedContinuation { waiting.append($0) }
    }
    private func release() {
        if waiting.isEmpty { busy = false } else { waiting.removeFirst().resume() }
    }

    /// Runs `work` with a logged-in server. On a dropped connection: connects afresh and tries once more (only when `idempotent`).
    func perform<T: Sendable>(idempotent: Bool, _ work: @Sendable (IMAPServer) async throws -> T) async throws -> T {
        await acquire(); defer { release() }
        var attempts = 0
        while true {
            attempts += 1
            do {
                let s = try await connected()
                return try await work(s)
            } catch {
                let lost = MailProblem.isConnectionLoss(error)
                if lost { await drop() }
                // A command that changes things is repeated only when we know it never reached the server (connect failed).
                if lost && attempts < 2 && (idempotent || server == nil) { continue }
                throw error
            }
        }
    }

    private func connected() async throws -> IMAPServer {
        if let s = server, await s.isConnected { return s }
        await drop()
        guard let pw = password(), !pw.isEmpty else { throw MailProblem.wrongPassword(service: account.name) }
        let security = IMAPTransport.security(options.imapSecurity, port: account.imapPort, implicitTLSPort: 993, host: account.imapHost)
        let s = IMAPServer(host: account.imapHost, port: account.imapPort, transportSecurity: security,
                           certificateVerificationPolicy: options.trustAnyCertificate ? .noVerification : .fullVerification,
                           responseBufferLimit: 8 * 1024 * 1024)
        do {
            try await s.connect()
            try await s.login(username: account.username, password: pw)
        } catch {
            try? await s.disconnect()
            throw error
        }
        server = s
        return s
    }

    private func drop() async {
        if let s = server { try? await s.disconnect() }
        server = nil
    }
}
