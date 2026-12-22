import Foundation

/// r17 #6 first-run arrival (mini program `run-start-mode.js` `_placeGoStart` / `_farNote`, same rules):
/// before a city-orientation run starts, the reader of the chapter that holds the first place ends with a
/// 「去起点」 card (name, address, distance and walking minutes when a foreground fix exists, Apple Maps).
/// Display only: the arrival policy (start 300–500 m + 我已到达, server decides) does not change.
public enum PlayFirstArrival {
    /// Same pace as the mini program compass and leg card (80 m per minute).
    public static let walkMetersPerMinute = 80.0

    public static func walkMinutes(_ meters: Double) -> Int {
        guard meters.isFinite, meters > 0 else { return 1 }
        return max(1, Int((meters / walkMetersPerMinute).rounded(.up)))
    }

    /// r17 L06 (CheinUI play-session): the place to walk to before the run starts, whichever chapter it is in.
    /// Same rule as `startStop(snapshot:chapterID:)` without the chapter check.
    public static func startStop(snapshot: PlaySnapshot) -> PlayNode? {
        guard snapshot.result.mode == PlayGameplayMode.cityOrientation.rawValue, snapshot.availability == .active,
              snapshot.result.runStartMode == nil, !runStarted(snapshot) else { return nil }
        return snapshot.visibleNodes.first { !snapshot.isDone($0) && !snapshot.isLocked($0) && hasCoordinates($0) }
    }

    /// The place to walk to before the run starts, when this chapter's reader should show the card.
    /// Nil once the run has started, for a desk / alternate start, outside city orientation, without coordinates,
    /// or when the first open place belongs to another chapter.
    public static func startStop(snapshot: PlaySnapshot, chapterID: Int) -> PlayNode? {
        guard snapshot.result.mode == PlayGameplayMode.cityOrientation.rawValue, snapshot.availability == .active,
              snapshot.result.runStartMode == nil, !runStarted(snapshot) else { return nil }
        guard let first = snapshot.visibleNodes.first(where: { !snapshot.isDone($0) && !snapshot.isLocked($0) && hasCoordinates($0) }),
              first.chapterID == chapterID else { return nil }
        return first
    }

    /// Same rule as `PlayArrivalService.runStarted` (the server checks the start only while the run has no progress).
    static func runStarted(_ snapshot: PlaySnapshot) -> Bool {
        if let done = snapshot.displayedDoneCount, done > 0 { return true }
        return snapshot.visibleNodes.contains { snapshot.isDone($0) || $0.arrived == true }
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
