import Foundation

/// Outcome of the original play write. Pending is not a rejection and not a new success.
public enum PlayActionReceiptOutcome: Equatable {
    case pending
    case confirmed(PlayWireValue)
    /// U05-03: the original receipt is a terminal refusal replayed verbatim (`intentTerminal`).
    /// The action did not apply; a new attempt needs a new action id.
    case failed(PlayCommandRefusal)
}

/// A retry may reuse only the id stored with the original write.
public enum PlayActionReceiptIdentity {
    public static func retained(original: String, proposed: String) -> String? {
        let original = original.trimmingCharacters(in: .whitespacesAndNewlines)
        let proposed = proposed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !original.isEmpty, original.utf8.count <= 96, original == proposed,
              original.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7e }) else { return nil }
        return original
    }
}

/// Production read: GET api/play/action-receipt. Code 520 means the original result is still unknown.
public enum PlayActionReceipt {
    public static func decode(_ data: Data, status: Int, routeActionID: String) throws -> PlayActionReceiptOutcome {
        guard PlayActionReceiptIdentity.retained(original: routeActionID, proposed: routeActionID) != nil else {
            throw APIError.invalidRequest
        }
        guard (200..<300).contains(status), data.count <= 512 * 1024,
              let envelope = try? JSONDecoder().decode(PlayWireValue.self, from: data),
              let code = envelope["code"].tolerantInteger else {
            throw PlayExperienceError.unknownResult
        }
        if code == 401 { throw PlayExperienceError.unauthorized }
        if code == 520 { return .pending }
        let payload = envelope["data"]
        // Legacy receipts may omit IDs. Any ID echoed by a result must identify the original write.
        for part in [envelope, payload, payload["data"]] {
            for field in ["routeActionId", "actionId"] {
                guard let value = part.object?[field] else { continue }
                guard let echoed = value.text,
                      PlayActionReceiptIdentity.retained(original: routeActionID, proposed: echoed) != nil else {
                    throw PlayExperienceError.malformed
                }
            }
        }
        if code != 200 {
            guard let refusal = PlayCommandRefusal(envelope: envelope),
                  refusal.intentTerminal, refusal.settlesAsFailed else { throw PlayExperienceError.unknownResult }
            return .failed(refusal)
        }
        return .confirmed(payload)
    }
}
