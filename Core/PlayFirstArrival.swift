import Foundation

/// r17 #6 first-run arrival (mini program `run-start-mode.js` `_placeGoStart` / `_farNote`, same rules):
/// before a city-orientation run starts, the reader of the chapter that holds the first place ends with a
/// 「去起点」 card (name, address, distance and walking minutes when a foreground fix exists, Apple Maps).
/// Display only: the arrival policy (start 300–500 m + 我已到达, server decides) does not change.
@available(macOS 14.0, *)
@MainActor public enum PlayFirstArrival {
    /// Same pace as the mini program compass and leg card (80 m per minute).
    public static let walkMetersPerMinute = 80.0

    public static func walkMinutes(_ meters: Double) -> Int {
        guard meters.isFinite, meters > 0 else { return 1 }
        return max(1, Int((meters / walkMetersPerMinute).rounded(.up)))
    }

    /// The place to walk to before a city-orientation run starts: the first open place that has coordinates.
    /// Nil once the run has started, for a desk / alternate start, or outside city orientation.
    public static func startStop(snapshot: PlaySnapshot) -> PlayNode? {
        guard snapshot.result.mode == PlayGameplayMode.cityOrientation.rawValue, snapshot.availability == .active,
              snapshot.result.runStartMode == nil, !PlayArrivalService.runStarted(snapshot) else { return nil }
        return snapshot.visibleNodes.first { !snapshot.isDone($0) && !snapshot.isLocked($0) && hasCoordinates($0) }
    }

    /// The same place, when this chapter's reader should end with the card (the start belongs to this chapter).
    public static func startStop(snapshot: PlaySnapshot, chapterID: Int) -> PlayNode? {
        startStop(snapshot: snapshot).flatMap { $0.chapterID == chapterID ? $0 : nil }
    }

    public static func hasCoordinates(_ node: PlayNode) -> Bool {
        guard let latitude = node.latitude, let longitude = node.longitude else { return false }
        return latitude.isFinite && longitude.isFinite && latitude != 0 && longitude != 0
    }

    /// Start name without the route's leading number ("1 · 外滩源" → "外滩源").
    public static func stopName(_ raw: String?) -> String {
        let name = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let range = name.range(of: #"^\d+\s*[·.、]\s*"#, options: .regularExpression) else { return name }
        return String(name[range.upperBound...])
    }
}
