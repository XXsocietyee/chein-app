import Foundation

/// The app root hands these on (`CheinAppRoot`): an office page reads the club, session, member or check-in its link
/// names. Positive whole numbers only, so a prototype id (`c1`, `t1`) never reaches a live read.
extension L09ClubOffice {
    public static let readsRouteIDs = true

    static let routeKeys: Set<String> = [
        "clubId", "activityId", "sessionId", "memberId", "registrationId", "topicId", "eventId", "settleClub"
    ]

    public static func routeParams(_ params: [String: String]) -> [String: String] {
        params.filter { (entry: (key: String, value: String)) -> Bool in
            guard routeKeys.contains(entry.key), let value = Int(entry.value) else { return false }
            return value > 0
        }
    }
}
