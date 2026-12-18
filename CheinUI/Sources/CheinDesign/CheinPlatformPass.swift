import Foundation

/// The platform pass (城瘾通行证) and every pass purchase path, from `QUESTIFY_PLATFORM_PASS`
/// (Info.plist `QuestifyPlatformPass`). Only `YES` turns it on: the pass unlocks themes, so on iOS it may only be sold
/// through in-app purchase (App Review 3.1.1). Without the key, DEBUG builds (previews, CheinHost) keep the prototype.
public enum CheinPlatformPass {
    public static var enabled: Bool { isOn(Bundle.main.object(forInfoDictionaryKey: "QuestifyPlatformPass") as? String) }

    /// Pass pages: hub, product, order, membership, gift claim / redeem code and the reveal.
    public static let pageIDs: Set<String> = [
        "market", "market-pass", "market-pass-order", "market-membership", "market-gift", "pass-reveal"
    ]

    public static func closes(_ pageID: String) -> Bool { !enabled && pageIDs.contains(pageID) }

    static func isOn(_ raw: String?) -> Bool {
        guard let raw else {
            #if DEBUG
            return true
            #else
            return false
            #endif
        }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "YES"
    }
}
