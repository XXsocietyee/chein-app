import Foundation

/// What the server says it stored for one usage-consent record.
public struct UsageConsentEcho: Equatable {
    public let requestID: String?
    public let docType: String?
    public let scene: String?
    public let eventType: String?
    public let docVersion: String?
    public init(requestID: String?, docType: String?, scene: String?, eventType: String?, docVersion: String?) {
        self.requestID = requestID; self.docType = docType; self.scene = scene
        self.eventType = eventType; self.docVersion = docVersion
    }
}

/// Mini-program usage-consent.js `syncPending`: sends the records the signed-in account still owes.
/// Every call to `send()` is one occasion (sign-in, launch, return to the foreground, a new choice). It tries each owed
/// record once and is silent. A record that fails stays owed under the same request ID. One that the server answers with
/// another version stays owed under a new ID and waits for the next app start, so no occasion adds a record for nothing.
@MainActor public final class UsageConsentRecorder {
    public typealias Sender = @MainActor (UsageConsentRecordRequest, ComplianceSession) async throws -> UsageConsentEcho
    private let policy: () -> UsageConsentPolicy
    private let current: () -> ComplianceSession?
    private let sender: Sender
    private var flight: (id: UInt64, session: ComplianceSession, task: Task<Void, Never>)?
    private var flights: UInt64 = 0
    /// Account, document and event that the server answered with another version since the app started.
    private var waiting: Set<String> = []

    public init(policy: @escaping () -> UsageConsentPolicy, current: @escaping () -> ComplianceSession?,
                sender: @escaping Sender) {
        self.policy = policy; self.current = current; self.sender = sender
    }

    /// Nil when nobody is signed in. A call during a running pass for the same session joins it.
    @discardableResult public func send() -> Task<Void, Never>? {
        guard let session = current(), session.valid else { return nil }
        if let flight, flight.session == session { return flight.task }
        flights &+= 1
        let id = flights
        let task = Task { [weak self] in
            await self?.run(session)
            if self?.flight?.id == id { self?.flight = nil }
        }
        flight = (id, session, task)
        return task
    }

    /// Reads the owed records again after each answer, so a choice made meanwhile goes out in the same pass.
    private func run(_ session: ComplianceSession) async {
        var tried: Set<String> = []
        while current() == session,
              let record = policy().pendingRecords(accountID: session.accountID).first(where: {
                  !tried.contains($0.requestID) && !waiting.contains(Self.key($0))
              }) {
            tried.insert(record.requestID)
            guard let echo = try? await sender(record, session) else { continue }
            guard current() == session else { return }
            if Self.storedOtherVersion(record, echo) {
                policy().renew(record)
                waiting.insert(Self.key(record))
                continue
            }
            _ = policy().confirm(record, echoedRequestID: echo.requestID, echoedDocType: echo.docType,
                                 echoedScene: echo.scene, echoedEventType: echo.eventType, echoedVersion: echo.docVersion)
        }
    }

    private static func key(_ record: UsageConsentRecordRequest) -> String {
        "\(record.accountID)|\(record.document.rawValue)|\(record.eventType)"
    }

    /// Everything matches except the version. An answer without a version, or about another record, proves nothing.
    private static func storedOtherVersion(_ record: UsageConsentRecordRequest, _ echo: UsageConsentEcho) -> Bool {
        guard let version = echo.docVersion, !version.isEmpty, version != record.docVersion else { return false }
        return echo.requestID == record.requestID && echo.docType == record.document.rawValue
            && echo.scene == record.scene && echo.eventType == record.eventType
    }
}
