import CheinRoute
import Foundation

/// 1.0: the decisions for entries to features the server does not serve (`CheinUnservedFeature`) that are more than a
/// plain `if feature.isShown`. The switch comes in as a value, so both answers are tested
/// (`Tests/AppUnitTests/UnservedFeatureEntriesTests.swift`). Callers pass `CheinUnservedFeature.<case>.isShown`.
enum UnservedFeatureEntries {
    /// A value an entry is built from (a destination, a service, a model), or nil when its feature is hidden.
    static func gated<Value>(_ value: Value?, shown: Bool) -> Value? {
        shown ? value : nil
    }

    /// The City place a notification tap opens on the territory board. Hidden, the tap opens only its page (the 漫游
    /// tab, `NotificationTapPage.roam`), never the board.
    static func territoryID(_ raw: String, shown: Bool) -> String {
        shown ? raw : ""
    }

    /// A 套餐 hub row (`BundleCommerceCatalog.shows`). Master serves order status, refund quote, cancel, merchant swap
    /// and public reviews; shelf, voucher, transfer, renewal intent and voucher appeal are money extras it does not serve.
    static func showsBundleEntry(_ entry: BundleCommerceEntry, shown: Bool) -> Bool {
        switch entry {
        case .shelf, .voucher, .transfer, .renewal, .appeal: return shown
        case .orderStatus, .refundQuote, .cancel, .exitSwap, .review: return true
        }
    }
}
