import CheinRoute
import SwiftUI

// MARK: - Route params for the live office pages (wave 2)
//
// The office pages read live data for one club (`clubId`), one member (`memberId`) or one registration
// (`registrationId`). The params arrive from the link query (`club-customers?clubId=12`) through
// `L09ClubOffice.screen(id:state:params:)` and `OfficeLinkedPage`, and flow down to in-lane pushes, so a customer
// opened from the customers list keeps its club.

private struct OfficeParamsKey: EnvironmentKey {
    static let defaultValue: [String: String] = [:]
}

extension EnvironmentValues {
    /// The current office page's route params (merged with the params of the page that pushed it).
    var officeParams: [String: String] {
        get { self[OfficeParamsKey.self] }
        set { self[OfficeParamsKey.self] = newValue }
    }
}

enum L09Params {
    /// A positive integer param, or nil (demo ids such as `c1` never select a real record).
    static func int(_ params: [String: String], _ key: String) -> Int? {
        guard let raw = params[key], let value = Int(raw), value > 0 else { return nil }
        return value
    }

    /// `clubId`, also accepting the prototype's `id`.
    static func clubID(_ params: [String: String]) -> Int? {
        int(params, "clubId") ?? int(params, "id")
    }
}

/// The club a live office page reads. A real `clubId` param wins; without one (the app drops the query on some
/// entries), the account's single owned club is used, as the old workbench route did. Several owned clubs and no
/// param is the page's `missing-param` state; no owned club is its `no-permission` state.
enum L09ClubResolve {
    @MainActor static func clubID(_ params: [String: String], live: L09ClubOfficeData) async -> CheinLoad<Int> {
        if let id = L09Params.clubID(params) { return .loaded(id) }
        let owned: CheinLoad<[L09OwnedClub]> = await live.l09OwnedClubs()
        switch owned {
        case .loading:
            return .loading
        case .empty:
            return .failed(message: L09LoadMessage.noPermission)
        case .failed(let message):
            return .failed(message: message)
        case .loaded(let clubs):
            if clubs.count == 1, let only = clubs.first { return .loaded(only.id) }
            return .failed(message: L09LoadMessage.missingParam)
        }
    }

    /// The page state for a failed live read: offline, no-permission, missing-param or error.
    static func state(for message: String) -> String {
        switch message {
        case L09LoadMessage.offline: return "offline"
        case L09LoadMessage.noPermission: return "no-permission"
        case L09LoadMessage.missingParam: return "missing-param"
        default: return "error"
        }
    }
}
