import Foundation

/// The place's zone and the UTC moments the server adds to events, routes, tickets and orders (server plan
/// us-event-timezone-20261224: `timezone`, `startAtUtc`, `endAtUtc`, `signupDeadlineUtc`, on official events
/// `signupStartUtc`, and on orders
/// `usableFromUtc`, `usableUntilUtc`, `refundDeadlineUtc`). Raw text only: Core decides nothing about them, the
/// rule that turns them into a time on screen is `CheinPlaceTime` (CheinRoute).
///
/// Every field is optional. An older server sends none of them; a missing, blank or non-text value is nil and
/// never fails the model that carries it. The old time texts (`yyyy-MM-dd HH:mm:ss`, China time) are unchanged.
public struct PlaceTimeFields: Equatable, Sendable {
    /// IANA zone id of the place (`America/Los_Angeles`). Nil: unknown; the page keeps today's output.
    public var timezone: String?
    public var startAtUtc: String?
    public var endAtUtc: String?
    public var signupDeadlineUtc: String?
    public var usableFromUtc: String?
    public var usableUntilUtc: String?
    public var refundDeadlineUtc: String?
    /// Official events only (`signupStart` as UTC, `OfficialEventServiceImpl.attachEventTimes`).
    public var signupStartUtc: String?

    public static let empty = PlaceTimeFields()

    public init(timezone: String? = nil, startAtUtc: String? = nil, endAtUtc: String? = nil,
                signupDeadlineUtc: String? = nil, usableFromUtc: String? = nil, usableUntilUtc: String? = nil,
                refundDeadlineUtc: String? = nil, signupStartUtc: String? = nil) {
        self.timezone = timezone
        self.startAtUtc = startAtUtc
        self.endAtUtc = endAtUtc
        self.signupDeadlineUtc = signupDeadlineUtc
        self.usableFromUtc = usableFromUtc
        self.usableUntilUtc = usableUntilUtc
        self.refundDeadlineUtc = refundDeadlineUtc
        self.signupStartUtc = signupStartUtc
    }

    /// The fields from the same JSON object the model reads (pass the model's own `decoder`). Never throws: a
    /// decoder that is not an object, a missing key, `null`, a blank or a non-text value all give nil.
    public init(lenient decoder: Decoder) {
        guard let c = try? decoder.container(keyedBy: Key.self) else { self.init(); return }
        func text(_ key: Key) -> String? {
            guard let value = (try? c.decodeIfPresent(String.self, forKey: key)) ?? nil else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        self.init(timezone: text(.timezone), startAtUtc: text(.startAtUtc), endAtUtc: text(.endAtUtc),
                  signupDeadlineUtc: text(.signupDeadlineUtc), usableFromUtc: text(.usableFromUtc),
                  usableUntilUtc: text(.usableUntilUtc), refundDeadlineUtc: text(.refundDeadlineUtc),
                  signupStartUtc: text(.signupStartUtc))
    }

    /// True when the server sent none of the fields (an older server, or a place without a zone and moments).
    public var isEmpty: Bool { self == .empty }

    private enum Key: String, CodingKey {
        case timezone, startAtUtc, endAtUtc, signupDeadlineUtc, usableFromUtc, usableUntilUtc, refundDeadlineUtc, signupStartUtc
    }
}
