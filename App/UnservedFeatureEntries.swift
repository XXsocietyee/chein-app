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

    /// The merchant workbench 其他工具 section is drawn only when at least one of its rows is drawn.
    static func showsMerchantOtherTools(otherRows: Bool, authoringRow: Bool, authoringShown: Bool) -> Bool {
        otherRows || (authoringRow && authoringShown)
    }

    /// The theme editor's 玩法 block holds only the merchant draft field; its header goes with the field.
    static func showsMerchantDraftBlock(hasContext: Bool, shown: Bool) -> Bool {
        hasContext && shown
    }
}
