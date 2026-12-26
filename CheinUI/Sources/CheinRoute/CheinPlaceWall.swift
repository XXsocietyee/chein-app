import Foundation

/// Publishing: a clock time picked AT THE PLACE, and the China text the server reads (plan us-event-timezone-20261224,
/// "Where the zone comes from"). The server reads `startDate` / `endDate` / ticket times as China time with or without
/// a `timezone`, so a place time goes out converted. Foundation only, like `CheinPlaceTime`.
///
/// - A time the clocks skip (02:30 on the spring night in Los Angeles) is read with the offset before the jump, so it
///   is the moment the clock shows one hour later (03:30 PDT).
/// - A time that happens twice (01:30 on the autumn night) is the first of the two (01:30 PDT).
extension CheinPlaceTime {
    /// The moment of a wall text (`yyyy-MM-dd HH:mm`, `… HH:mm:ss`, with `T` or `/` too) at `place`. Nil when the
    /// text is not in one of those forms.
    public static func placeMoment(wall: String, in place: TimeZone) -> Date? {
        let text = wall.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let pattern = wallPattern(text),
              let naive = formatter(pattern, zone: TimeZone(secondsFromGMT: 0) ?? .gmt, locale: posix).date(from: text) else { return nil }
        let day: TimeInterval = 86_400
        let before = place.secondsFromGMT(for: naive.addingTimeInterval(-day))
        let offsets = Set([before, place.secondsFromGMT(for: naive), place.secondsFromGMT(for: naive.addingTimeInterval(day))])
        let fits: [Date] = offsets.map { naive.addingTimeInterval(TimeInterval(-$0)) }
            .filter { place.secondsFromGMT(for: $0) == Int(naive.timeIntervalSince($0)) }
            .sorted()
        return fits.first ?? naive.addingTimeInterval(TimeInterval(-before))
    }

    /// The wall text picked at `place` as China time, in the same pattern (`2026-12-11 16:40` in Los Angeles is
    /// `2026-12-12 08:40`). Nil when the text does not read.
    public static func chinaWall(_ wall: String, at place: TimeZone) -> String? {
        let text = wall.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let pattern = wallPattern(text), let moment = placeMoment(wall: text, in: place) else { return nil }
        return formatter(pattern, zone: china, locale: posix).string(from: moment)
    }

    /// Now as `yyyy-MM-dd HH:mm` at `place`, for "the start can't be in the past".
    public static func wallNow(_ now: Date, in place: TimeZone) -> String {
        formatter("yyyy-MM-dd HH:mm", zone: place, locale: posix).string(from: now)
    }

    /// The short zone name for a time picked at `place` (`PST`), only when it differs from `phone` at that moment
    /// (rule 3). Nil otherwise, or when the text does not read.
    public static func pickedZoneName(wall: String, place: TimeZone, phone: TimeZone) -> String? {
        guard let moment = placeMoment(wall: wall, in: place),
              needsZoneName(place: place, phone: phone, at: moment) else { return nil }
        return shortName(place, at: moment)
    }
}
