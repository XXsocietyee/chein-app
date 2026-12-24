import CheinRoute
import Foundation

/// What the system's age range means for an external-game launch. Never treated as a birth date: a shared 18+ range
/// skips the form, a range below 18 goes to the under-18 result, everything else falls back to the birth-date form.
/// Gates come from the per-market age policy (`CheinAgeGate.current.declaredAgeGates`): US [13, 16, 18], CN [18].
enum L15DeclaredAge: Equatable {
    case adult
    case under18
    case unknown

    /// The upper bound is the next gate above the person's age, so 16–17 arrives as 16...18.
    init(_ reply: CheinAgeRangeReply) {
        switch reply {
        case .range(let lower?, _) where lower >= 18: self = .adult
        case .range(_, let upper?) where upper <= 18: self = .under18
        case .range, .declined, .unavailable: self = .unknown
        }
    }
}

enum L15AgeRangeBridge {
    /// The answer from this app start when there is one; otherwise asks the system.
    @MainActor
    static func request() async -> L15DeclaredAge {
        if let known = CheinAgeSession.shared.reply { return L15DeclaredAge(known) }
        return L15DeclaredAge(await CheinAgeRangeBridge.request(gates: CheinAgeGate.current.declaredAgeGates))
    }
}
