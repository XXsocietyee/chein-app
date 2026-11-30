import SwiftUI

/// Localized rendering of source official-inbox/official-mine facts. Unknown values keep
/// the source's explicit "待确认" wording; nothing is inferred.
enum OfficialPrivateFactsText {
    static func window(_ value: OfficialServiceWindow, locale: Locale = .current) -> Text {
        switch value {
        case .unbounded: return Text("official.w206.window.unbounded")
        case let .range(start, end):
            return Text("official.w206.window.range \(bound(start, locale: locale)) \(bound(end, locale: locale))")
        }
    }
    /// a11y-dt r3: VoiceOver form of `window`. The visible "12/5 2:00 PM" is spoken "December 5, 2:00 PM"
    /// and the range dash as "to", instead of "12 slash 5" and "dash".
    static func spokenWindow(_ value: OfficialServiceWindow, locale: Locale = .current) -> Text {
        switch value {
        case .unbounded: return Text("official.w206.window.unbounded")
        case let .range(start, end):
            return Text("official.w206.window.range.spoken \(spokenBound(start, locale: locale)) \(spokenBound(end, locale: locale))")
        }
    }
    private static func spokenBound(_ value: OfficialServiceWindow.Bound, locale: Locale) -> Text {
        switch value {
        case .open: return Text("official.w206.window.open")
        case let .time(month, day, hour, minute):
            let clock = wallClock(hour: hour, minute: minute, locale: locale)
            let date = PageTemplateVoiceOver.monthDay(month: month, day: day)
            return Text("official.w206.window.time.spoken \(date) \(clock)")
        case .text(let text): return Text(verbatim: text)
        }
    }
    private static func bound(_ value: OfficialServiceWindow.Bound, locale: Locale) -> Text {
        switch value {
        case .open: return Text("official.w206.window.open")
        case let .time(month, day, hour, minute):
            let clock = wallClock(hour: hour, minute: minute, locale: locale)
            return Text("official.w206.window.time \(month) \(day) \(clock)")
        case .text(let text): return Text(verbatim: text)
        }
    }
    /// The server's Beijing wall-clock hour and minute in the locale's clock: `14:00` (zh) / `2:00 PM` (en-US).
    /// Printed in UTC from UTC components, so the wall time is never shifted.
    private static func wallClock(hour: Int, minute: Int, locale: Locale) -> String {
        let utc = TimeZone(secondsFromGMT: 0) ?? .current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        guard let value = calendar.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: hour, minute: minute)) else {
            return String(format: "%02d:%02d", hour, minute)
        }
        return LocaleDisplay.time(value, locale: locale, timeZone: utc)
    }
    static func broadcastLine(_ facts: OfficialPublishedBroadcastFacts) -> Text {
        let mode: Text
        switch facts.mode {
        case .together: mode = Text("official.w206.broadcast.together")
        case .separate: mode = Text("official.w206.broadcast.separate")
        case .unknown: mode = Text("official.w206.broadcast.modeUnknown")
        }
        var audience = Text("official.w206.broadcast.audienceUnknown")
        if let roles = facts.audience, !roles.isEmpty {
            audience = roles.enumerated().reduce(Text(verbatim: "")) { result, item in
                (item.offset == 0 ? result : result + Text(verbatim: " / ")) + audienceName(item.element)
            }
        }
        let city = facts.city.map { Text(verbatim: $0) } ?? Text("official.w206.broadcast.scopeUnknown")
        return Text("official.w206.broadcast.line \(mode) \(audience) \(city)")
    }
    private static func audienceName(_ role: OfficialAudience) -> Text {
        switch role {
        case .player: return Text("official.w206.audience.player")
        case .club: return Text("official.w206.audience.club")
        case .merchant: return Text("official.w206.audience.merchant")
        }
    }
    static func broadcastStatusKey(_ status: OfficialPublishedBroadcastFacts.Status) -> LocalizedStringKey {
        switch status {
        case .draft: return "official.w206.broadcast.status.draft"
        // MP official-mine BC_ST: 1 待处理／部分待核, 2 投递处理结束（非已读）.
        case .pending: return "activityR3.official.mine.broadcastPending"
        case .sent: return "activityR3.official.mine.broadcastDelivered"
        case .withdrawn: return "official.w206.broadcast.status.withdrawn"
        case .unknown: return "official.w206.broadcast.status.unknown"
        }
    }
}
