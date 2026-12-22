import Foundation

/// 城市大富翁, 城市迷雾 and 城市定向: the owner's finished games, bundled as HTML and played on the phone only (本地试玩).
///
/// Owner 2026-12-22: a signed-in player may open them in a TestFlight build, not yet in the App Store build. The build
/// setting `QUESTIFY_CITY_GAMES_PREVIEW` decides (off by default, pinned off in Config/Release.xcconfig, on only when
/// scripts/release/archive.sh runs with RELEASE_CHANNEL=testflight). A receipt check at run time would not do: App
/// Review runs with the same sandbox receipt as TestFlight.
public enum CheinCityGames {
    public static let infoKey = "QuestifyCityGamesPreview"

    /// The games a preview build lists, in the order of the play hub.
    public static let pages = ["monopoly", "city-fog", "orienteering"]

    /// True in builds that may open the games for a signed-in player.
    public static var previewBuild: Bool { isOn(Bundle.main.object(forInfoDictionaryKey: infoKey)) }

    /// Only the exact value `YES` turns the games on; a missing or unresolved setting keeps them off.
    static func isOn(_ value: Any?) -> Bool { (value as? String) == "YES" }
}
