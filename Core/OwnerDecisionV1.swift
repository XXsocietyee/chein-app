import Foundation

/// Owner decisions 2026-12-19 that the player build applies in both Debug and Release.
public enum OwnerDecisionV1 {
    /// #7 Anniversary (那年今日) stays off. Monthly recap stays on.
    public static let anniversaryVisible = false
    /// #8 Video bounty stays off.
    public static let videoBountyVisible = false
    /// #34 Shop NPC chat is not in v1.
    public static let shopNPCChatVisible = false
    /// #3 Merchant back-office stays in the mini-program. 成为商家 opens the intro.
    public static let merchantApplyMiniProgramPath = "pages/merchant/apply/index"
    /// #4 / #40. Orders stay read-only. The only order write is 申请退款, judged by server refundInfo.
    public static let ordersReadOnlyExceptRefund = true
    /// #42 Keep the under-18 block until the legal bands change.
    public static let adultConfirmationKey = "questify.ageGate.adult.v1"

    /// #18 / #39. A topic offered for sale is hidden when a station uses a method this build cannot finish.
    /// Methods 0...7 are the native station tasks. 8...10 are the kit stations this build declares.
    public static let saleStationMethods: Set<Int> = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

    public static func stationMethodSupported(_ method: Int?) -> Bool {
        guard let method else { return true }
        return saleStationMethods.contains(method)
    }

    public static func topicOfferedForSale(stationMethods: [Int?]) -> Bool {
        stationMethods.allSatisfy(stationMethodSupported)
    }

    /// #40. Three tiers the order page shows from the server refund verdict. The client does not recompute the window.
    public enum RefundTier: String, Equatable, Sendable {
        case full, half, none, unknown
    }

    public static func refundTier(refundable: Bool?, ratio: Decimal?) -> RefundTier {
        if refundable == false { return .none }
        guard let ratio else { return refundable == true ? .full : .unknown }
        if ratio >= 1 { return .full }
        if ratio > 0 { return .half }
        return .none
    }
}
