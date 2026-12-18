import Foundation

/// The platform pass and every pass purchase path, from `QUESTIFY_PLATFORM_PASS` (Info.plist `QuestifyPlatformPass`).
/// Only `YES` turns it on (App Review 3.1.1: the pass unlocks themes, so iOS may only sell it through in-app purchase).
/// Same rule as CheinUI `CheinPlatformPass`.
public enum PlatformPassLaunch {
    public static var enabled: Bool { isOn(Bundle.main.object(forInfoDictionaryKey: "QuestifyPlatformPass") as? String) }

    /// Mini-program pass pages. `market/library` (the public theme catalog) stays open.
    public static let pages: Set<String> = [
        "subpackageMember/market/passes/index",
        "subpackageMember/market/pass/index",
        "subpackageMember/market/gift/index",
        "subpackageMember/market/membership/index",
        "subpackageMember/market/pass-order/index",
        "subpackagePass/reveal/index",
    ]

    /// True when `path` (leading slash and query allowed) is a pass page and the pass is off.
    public static func isHidden(page path: String, enabled: Bool = PlatformPassLaunch.enabled) -> Bool {
        guard !enabled else { return false }
        let bare = path.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? path
        return pages.contains(bare.hasPrefix("/") ? String(bare.dropFirst()) : bare)
    }

    public static func isOn(_ raw: String?) -> Bool {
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
