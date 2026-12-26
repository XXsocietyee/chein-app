import CheinRoute
import Foundation

/// The event page, checkout, public route page, discover page and the old route page: their times at the PLACE
/// (server plan us-event-timezone-20261224, step 5, part 2). The rule is `CheinPlaceTime` (CheinRoute); this file
/// only writes it in the forms those pages already use, so each page keeps its own line and adds `?? today`.
///
/// Every entry point returns nil when the server sent no `timezone` it knows (or the time does not read, or is a
/// day without a time of day): the caller then runs exactly today's code. The zone is never guessed from a country,
/// a market or the phone. A short zone name (`PST`, `PDT`, `GMT+8`) is added only when the place's clock differs
/// from the phone's at that moment (`CheinPlaceTime.needsZoneName`). Pay-by times and the member's own actions do
/// not come here: they stay in the phone's zone.
enum PlaceTimeLive {
    // MARK: zone and moment

    /// The place's zone, nil when the server sent none it knows (rule 2 of `CheinPlaceTime`).
    static func zone(_ fields: PlaceTimeFields) -> TimeZone? {
        CheinPlaceTime.zone(fields.timezone)
    }

    /// The fields of a row inside a parent (a ticket of an event or a route): its own zone, else the parent's. The
    /// parent's zone is the server's zone for that same event or route, not a guess.
    static func fields(_ own: PlaceTimeFields, parent: PlaceTimeFields) -> PlaceTimeFields {
        var merged = own
        if zone(own) == nil { merged.timezone = parent.timezone }
        return merged
    }

    /// The fields of a discover feed card: an event carries them, a route card (`TopicSummary`) has none yet.
    static func fields(_ item: HomeFeedItem) -> PlaceTimeFields {
        if case .activity(let activity) = item { return activity.placeTime }
        return .empty
    }

    /// The moment of a time with a known place zone: the UTC field, else the China text. Nil without a zone, and for
    /// a server day without a time of day (that keeps the China day, as today).
    static func moment(_ fields: PlaceTimeFields, utc: String?, chinaText: String?) -> Date? {
        guard zone(fields) != nil else { return nil }
        if let text = trimmed(chinaText), !text.contains(":") { return nil }
        return CheinPlaceTime.moment(utc: utc, chinaText: chinaText)
    }

    /// ` PST` when the place's clock differs from the phone's at `moment`, else "".
    static func zoneSuffix(_ place: TimeZone, at moment: Date, phone: TimeZone) -> String {
        guard CheinPlaceTime.needsZoneName(place: place, phone: phone, at: moment) else { return "" }
        return " " + CheinPlaceTime.shortName(place, at: moment)
    }

    // MARK: event page (L11): hero, 时间与地点, ticket and session rows, share text

    /// The form of `L11CheckoutLive.dateRange` (`12月12日 周六 19:30 – 22:00` / `Sat, Dec 12, 19:30 – 22:00`) at the
    /// place, with the zone name after the range (after each end when the two ends have different names).
    static func eventRange(_ fields: PlaceTimeFields, start: String?, end: String?, startUtc: String?, endUtc: String?,
                           locale: Locale, phone: TimeZone = CheinZone.player) -> String? {
        guard let place = zone(fields) else { return nil }
        for raw in [start, end] { if let text = trimmed(raw), !text.contains(":") { return nil } }
        let from = trimmed(start) == nil ? nil : moment(fields, utc: startUtc, chinaText: start)
        let to = trimmed(end) == nil ? nil : moment(fields, utc: endUtc, chinaText: end)
        let english = locale.language.languageCode?.identifier == "en"
        let shownZone = CheinZone.fixed(place)
        func day(_ date: Date) -> String {
            var monthDay = Date.FormatStyle.dateTime.month(.abbreviated).day().locale(locale)
            monthDay.timeZone = shownZone
            var weekday = Date.FormatStyle.dateTime.weekday(.abbreviated).locale(locale)
            weekday.timeZone = shownZone
            return english ? "\(date.formatted(weekday)), \(date.formatted(monthDay))"
                : "\(date.formatted(monthDay)) \(date.formatted(weekday))"
        }
        func time(_ date: Date) -> String {
            let parts = CheinZone.calendar(shownZone).dateComponents([.hour, .minute], from: date)
            return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        }
        func full(_ date: Date) -> String { day(date) + (english ? ", " : " ") + time(date) }
        func name(_ date: Date) -> String { zoneSuffix(place, at: date, phone: phone) }
        switch (from, to) {
        case let (from?, to?) where to > from:
            let sameDay = day(from) == day(to)
            let last = sameDay ? time(to) : full(to)
            if name(from) == name(to) { return full(from) + " – " + last + name(to) }
            return full(from) + name(from) + " – " + last + name(to)
        case let (from?, _): return full(from) + name(from)
        case let (nil, to?): return full(to) + name(to)
        default: return nil
        }
    }

    /// The end of the event for 已结束 on the event page: `endAtUtc` when present (an absolute moment), else nil.
    static func endMoment(_ fields: PlaceTimeFields) -> Date? {
        CheinPlaceTime.utcMoment(fields.endAtUtc)
    }

    // MARK: checkout (RegistrationSheetView): event row, ticket picker, 截止, sign-up result

    /// The form of `QuestifyCardText.date` (`12月12日 19:30`, the year when it is not this year's) at the place.
    static func cardDate(_ fields: PlaceTimeFields, utc: String?, chinaText: String?, locale: Locale,
                         phone: TimeZone = CheinZone.player, now: Date = Date()) -> String? {
        guard let place = zone(fields), trimmed(chinaText) != nil,
              let date = moment(fields, utc: utc, chinaText: chinaText) else { return nil }
        let shownZone = CheinZone.fixed(place)
        let calendar = CheinZone.calendar(shownZone)
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day().hour().minute().locale(locale)
        if calendar.component(.year, from: date) != calendar.component(.year, from: now) {
            style = Date.FormatStyle.dateTime.year().month(.abbreviated).day().hour().minute().locale(locale)
        }
        style.timeZone = shownZone
        return date.formatted(style) + zoneSuffix(place, at: date, phone: phone)
    }

    /// The ticket picker's `start – end` (each in the form of `cardDate`), the zone name once at the end when both
    /// ends have the same one.
    static func cardRange(_ fields: PlaceTimeFields, start: String?, end: String?, locale: Locale,
                          phone: TimeZone = CheinZone.player, now: Date = Date()) -> String? {
        guard let place = zone(fields), trimmed(start) != nil,
              let from = moment(fields, utc: fields.startAtUtc, chinaText: start) else { return nil }
        guard trimmed(end) != nil else { return cardDate(fields, utc: fields.startAtUtc, chinaText: start, locale: locale, phone: phone, now: now) }
        guard let to = moment(fields, utc: fields.endAtUtc, chinaText: end) else { return nil }
        let bare = PlaceTimeFields(timezone: fields.timezone)
        // Written without a name (the phone given is the place), then the name added once or after each end.
        guard let first = cardDate(bare, utc: fields.startAtUtc, chinaText: start, locale: locale, phone: place, now: now),
              let last = cardDate(bare, utc: fields.endAtUtc, chinaText: end, locale: locale, phone: place, now: now) else { return nil }
        let a = zoneSuffix(place, at: from, phone: phone), b = zoneSuffix(place, at: to, phone: phone)
        return a == b ? "\(first) – \(last)\(b)" : "\(first)\(a) – \(last)\(b)"
    }

    /// 截止 under the ticket: the same choice as the checkout's (`ticket.endTime`, else the event's end date), written
    /// as `cardDate` at the place with that value's own UTC field.
    static func signupDeadline(_ ticket: ActivityTicket, summary: ActivitySummary, locale: Locale,
                               phone: TimeZone = CheinZone.player, now: Date = Date()) -> String? {
        if trimmed(ticket.endTime) != nil {
            return cardDate(fields(ticket.placeTime, parent: summary.placeTime), utc: ticket.placeTime.endAtUtc,
                            chinaText: ticket.endTime, locale: locale, phone: phone, now: now)
        }
        guard trimmed(summary.endDate) != nil else { return nil }
        return cardDate(summary.placeTime, utc: summary.placeTime.endAtUtc, chinaText: summary.endDate, locale: locale,
                        phone: phone, now: now)
    }

    // MARK: rows that show the server's text (discover, map search, route page tickets)

    /// The server's text in its own pattern at the place (`CheinPlaceTime.wallText`) plus the zone name.
    static func wall(_ fields: PlaceTimeFields, utc: String?, chinaText: String?, phone: TimeZone = CheinZone.player) -> String? {
        guard let place = zone(fields), let text = trimmed(chinaText),
              let written = CheinPlaceTime.wallText(utc: utc, chinaText: text, timezone: fields.timezone),
              let instant = CheinPlaceTime.moment(utc: utc, chinaText: text) else { return nil }
        return written + zoneSuffix(place, at: instant, phone: phone)
    }

    /// `wall` of a start text with `startAtUtc`.
    static func wallStart(_ fields: PlaceTimeFields, _ chinaText: String?, phone: TimeZone = CheinZone.player) -> String? {
        wall(fields, utc: fields.startAtUtc, chinaText: chinaText, phone: phone)
    }

    /// `wall` of an end text with `endAtUtc`.
    static func wallEnd(_ fields: PlaceTimeFields, _ chinaText: String?, phone: TimeZone = CheinZone.player) -> String? {
        wall(fields, utc: fields.endAtUtc, chinaText: chinaText, phone: phone)
    }

    /// The form of `L17TopicsLiveFormat.ticketTime` (`start – end`, each the server's pattern) at the place. Nil when a
    /// given end does not read, so a row is never half converted.
    static func ticketTime(_ fields: PlaceTimeFields, start: String?, end: String?, phone: TimeZone = CheinZone.player) -> String? {
        guard let place = zone(fields) else { return nil }
        var parts: [(text: String, at: Date)] = []
        for (raw, utc) in [(start, fields.startAtUtc), (end, fields.endAtUtc)] {
            guard let text = trimmed(raw) else { continue }
            guard let written = CheinPlaceTime.wallText(utc: utc, chinaText: text, timezone: fields.timezone),
                  let instant = CheinPlaceTime.moment(utc: utc, chinaText: text) else { return nil }
            parts.append((written, instant))
        }
        guard !parts.isEmpty else { return nil }
        let names = parts.map { zoneSuffix(place, at: $0.at, phone: phone) }
        if Set(names).count == 1 { return parts.map(\.text).joined(separator: " – ") + names[0] }
        return zip(parts, names).map { pair in pair.0.text + pair.1 }.joined(separator: " – ")
    }

    /// 已截止 on the public route page: with no sale deadline, the end is `endAtUtc` when present. Nil (today's check)
    /// when there is a sale deadline or no `endAtUtc`.
    static func routeEnded(_ detail: TopicDetail, now: Date = Date()) -> Bool? {
        guard trimmed(detail.saleEndAt) == nil, let end = CheinPlaceTime.utcMoment(detail.placeTime.endAtUtc) else { return nil }
        return end < now
    }

    // MARK: old route page (TopicDetailView and its parts)

    /// The old route page's session line (`TopicXcxFacts.sessionTime`, which slices the text) from the texts at the
    /// place, with the zone name of the first moment.
    static func sessionTime(_ fields: PlaceTimeFields, start: String?, end: String?, phone: TimeZone = CheinZone.player) -> String? {
        guard let place = zone(fields) else { return nil }
        var texts: [String?] = [nil, nil]
        var first: Date?
        for (index, (raw, utc)) in [(start, fields.startAtUtc), (end, fields.endAtUtc)].enumerated() {
            guard let text = trimmed(raw) else { continue }
            guard let written = CheinPlaceTime.wallText(utc: utc, chinaText: text, timezone: fields.timezone),
                  let instant = CheinPlaceTime.moment(utc: utc, chinaText: text) else { return nil }
            texts[index] = written
            first = first ?? instant
        }
        guard let first, let line = TopicXcxFacts.sessionTime(start: texts[0], end: texts[1]) else { return nil }
        return line + zoneSuffix(place, at: first, phone: phone)
    }

    /// The old session picker's ticket window (`LocaleDisplay.civil` of each end, ` – ` between) from the texts at
    /// the place, the zone name once at the end (after each end when the two names differ).
    static func civilWindow(_ fields: PlaceTimeFields, start: String?, end: String?, locale: Locale,
                            phone: TimeZone = CheinZone.player) -> String? {
        guard let place = zone(fields) else { return nil }
        var parts: [(text: String, name: String)] = []
        for (raw, utc) in [(start, fields.startAtUtc), (end, fields.endAtUtc)] {
            guard let raw else { continue }
            guard let written = CheinPlaceTime.wallText(utc: utc, chinaText: raw, timezone: fields.timezone),
                  let instant = CheinPlaceTime.moment(utc: utc, chinaText: raw) else { return nil }
            parts.append((LocaleDisplay.civil(written, locale: locale), zoneSuffix(place, at: instant, phone: phone)))
        }
        guard !parts.isEmpty else { return nil }
        if Set(parts.map(\.name)).count == 1 { return parts.map(\.text).joined(separator: " – ") + parts[0].name }
        return parts.map { $0.text + $0.name }.joined(separator: " – ")
    }

    /// Team row start on the route page (`TopicTeamsCard`): the zone the route is at, nil without one.
    static func teamZone(_ topic: TopicDetail) -> TimeZone? {
        zone(topic.placeTime).map(CheinZone.fixed)
    }

    /// The name after a team's start: "" without a route zone or when the clocks agree.
    static func teamSuffix(_ topic: TopicDetail, at date: Date, phone: TimeZone = CheinZone.player) -> String {
        guard let place = zone(topic.placeTime) else { return "" }
        return zoneSuffix(place, at: date, phone: phone)
    }

    /// The last day of a route at its place (start of that day in `calendar`, whose zone is the place's): from
    /// `endAtUtc`, else from the China text (a day-only text is that same day). Nil without a place zone.
    static func endDay(_ fields: PlaceTimeFields, chinaText: String?, calendar: Calendar) -> Date? {
        guard zone(fields) != nil else { return nil }
        if let end = CheinPlaceTime.utcMoment(fields.endAtUtc) { return calendar.startOfDay(for: end) }
        guard let text = trimmed(chinaText) else { return nil }
        if let end = CheinPlaceTime.chinaMoment(text) { return calendar.startOfDay(for: end) }
        let digits = text.prefix(10).split(whereSeparator: { $0 == "-" || $0 == "/" || $0 == "." })
        guard text.count == 10, digits.count == 3, let y = Int(digits[0]), let m = Int(digits[1]), let d = Int(digits[2]) else { return nil }
        let parts = DateComponents(year: y, month: m, day: d)
        guard parts.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: parts)
    }

    /// 有效期 N 天 of a free-explore route (`TopicXcxStatRules.freeExploreValidDays`) counted in the place's days.
    static func validDays(_ topic: TopicDetail, now: Date = Date()) -> Int? {
        guard let place = zone(topic.placeTime) else { return nil }
        let calendar = CheinZone.calendar(CheinZone.fixed(place))
        var days = 90
        if let end = endDay(topic.placeTime, chinaText: topic.endDate, calendar: calendar) {
            days = min(days, calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: end).day ?? days)
        }
        return max(0, days)
    }

    /// The zone the after-purchase card (`TopicPurchaseRevealBuilder`) counts its days in, nil without one.
    static func revealZone(_ topic: TopicDetail) -> TimeZone? {
        zone(topic.placeTime).map(CheinZone.fixed)
    }

    // MARK: calendar entry (ActivityAddToCalendar)

    /// The moment of an event's start or end for the system calendar: the UTC field when the place zone is known.
    static func calendarMoment(_ fields: PlaceTimeFields, utc: String?) -> Date? {
        guard zone(fields) != nil else { return nil }
        return CheinPlaceTime.utcMoment(utc)
    }

    // MARK: parts

    static func trimmed(_ value: String?) -> String? {
        guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}
