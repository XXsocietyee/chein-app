import CheinDesign
import Foundation

// MARK: - club-calendar (ui2-1222 round 5): the rules behind "the dates are the pictures"
//
// Spec: handoff/ui2-1222/r5-phones.html #cd, brief briefs/club-calendar.md, HTML proto/pages/zz-bets-clubs/zzz-club-calendar.js.
// Pure logic, unit-tested in Tests/L08ClubsTests/ClubDatesTests.swift. Only what is certain has colour: a photo turns to
// colour only when the server says I am going (coming) or I was there (past); everything is said in words as well.
// There is no calendar feed, so nothing here talks about subscribing.

/// One event on the club calendar, with what the server says about me.
struct ClubDatesItem: Identifiable, Equatable {
    /// club-event knows only 我去, so that is the only answer the calendar shows (review on #792).
    enum Answer: Equatable { case going, none }

    var event: L08MeetEvent
    /// The server says the event was called off. The current club-events feed has no such field, so it is false there.
    var cancelled: Bool = false
    /// Past events only: true when the server says I was there, false when it says I was not, nil when it does not say.
    var attended: Bool?
    /// The zone the event is shown in: the event's own zone from the server when it sends a valid one, else the
    /// phone's (`ClubDatesSessions.item` always sets it). Nil: the phone's zone. Month heading, day, weekday and time
    /// all use this one zone; the moment itself never depends on it.
    var timeZone: TimeZone?
    /// The server says the session is not published yet (`UNPUBLISHED`, sent only to people who run the club).
    var unpublished: Bool = false

    var id: String { event.id }
    var zone: TimeZone { timeZone ?? .current }

    var answer: Answer {
        event.reply == .going ? .going : .none
    }
}

/// A month heading and the events under it. `title` nil: the events without a date, under 时间待定.
struct ClubDatesSection: Identifiable, Equatable {
    var id: String
    var title: CheinCopy
    var items: [ClubDatesItem]
}

enum ClubDatesRules {
    /// China time (GMT+8): only the zone the server's date text is written in, never a zone to show.
    static let legacyZone = TimeZone(identifier: "Asia/Shanghai") ?? .current

    static func calendar(_ zone: TimeZone) -> Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = zone
        return value
    }

    static func string(_ date: Date, _ format: String, _ lang: CheinLang, zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        formatter.timeZone = zone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    static func copy(_ date: Date, zh: String, en: String, zone: TimeZone) -> CheinCopy {
        CheinCopy(zh: string(date, zh, .zh, zone: zone), en: string(date, en, .en, zone: zone))
    }

    /// The day as the picture draws it: always two digits ("9" → "09"). Empty when there is no date.
    static func twoDigits(_ day: String) -> String {
        let digits = day.trimmingCharacters(in: .whitespaces)
        guard let value = Int(digits), (1...31).contains(value) else { return "" }
        return value < 10 ? "0\(value)" : "\(value)"
    }

    /// The day of `item`, from its start when there is one, else from the feed's day text.
    static func day(_ item: ClubDatesItem) -> String {
        if let start = item.event.start { return twoDigits(String(calendar(item.zone).component(.day, from: start))) }
        return twoDigits(item.event.day)
    }

    /// The month heading. The year is added only when the same month a year later could be mistaken for this one.
    static func monthTitle(_ date: Date, now: Date, zone: TimeZone = legacyZone) -> CheinCopy {
        let cal = calendar(zone)
        let target = cal.dateComponents([.year, .month], from: date)
        let today = cal.dateComponents([.year, .month], from: now)
        let ahead = ((target.year ?? 0) - (today.year ?? 0)) * 12 + (target.month ?? 0) - (today.month ?? 0)
        let month = target.month ?? 0
        if ahead >= 12 || ahead <= -12 {
            return CheinCopy(zh: "\(target.year ?? 0)年\(month)月", en: string(date, "LLLL yyyy", .en, zone: zone))
        }
        return CheinCopy(zh: "\(month)月", en: string(date, "LLLL", .en, zone: zone))
    }

    /// Coming events by month, in date order; a new heading at every change of month (also across a year change).
    /// Events without a start come last, under 时间待定.
    static func sections(_ items: [ClubDatesItem], now: Date) -> [ClubDatesSection] {
        let dated = items.filter { $0.event.start != nil }.sorted { ($0.event.start ?? .distantPast) < ($1.event.start ?? .distantPast) }
        var out: [ClubDatesSection] = []
        var key = ""
        for item in dated {
            guard let start = item.event.start else { continue }
            let parts = calendar(item.zone).dateComponents([.year, .month], from: start)
            let next = "\(parts.year ?? 0)-\(parts.month ?? 0)"
            if next != key {
                key = next
                out.append(ClubDatesSection(id: next, title: monthTitle(start, now: now, zone: item.zone), items: []))
            }
            out[out.count - 1].items.append(item)
        }
        let undated = items.filter { $0.event.start == nil }
        if !undated.isEmpty {
            out.append(ClubDatesSection(id: "undated", title: notSet, items: undated))
        }
        return out
    }

    /// Past events, newest first.
    static func pastOrder(_ items: [ClubDatesItem]) -> [ClubDatesItem] {
        items.sorted { ($0.event.start ?? .distantPast) > ($1.event.start ?? .distantPast) }
    }

    static let notSet = CheinCopy(zh: "时间待定", en: "Time to be announced")

    /// Only something with a fixed time can go to the system calendar; a cancelled or ended event cannot.
    static func canAdd(_ item: ClubDatesItem) -> Bool {
        item.event.start != nil && !item.event.dateOnly && !item.cancelled && !item.unpublished && !item.event.ended
    }

    /// The events the add sheet starts with: every coming event that can be added.
    static func initialPicks(_ items: [ClubDatesItem]) -> Set<String> {
        Set(items.filter(canAdd).map(\.id))
    }

    /// The sheet's button: 加 N 场, or 选一场 (disabled) when nothing is ticked.
    static func addTitle(_ count: Int) -> CheinCopy {
        if count <= 0 { return CheinCopy(zh: "选择活动", en: "Select events") }
        return CheinCopy(zh: "添加 \(count) 场", en: count == 1 ? "Add 1 event" : "Add \(count) events")
    }

    /// The word beside a coming event. Nil when there is nothing to say.
    static func answerText(_ item: ClubDatesItem) -> CheinCopy? {
        if item.cancelled { return CheinCopy(zh: "已取消", en: "Cancelled") }
        if item.unpublished { return CheinCopy(zh: "未发布", en: "Not published") }
        return item.answer == .going ? CheinCopy(zh: "我去", en: "Going") : nil
    }

    /// The state the one event page (`club-event`) opens in.
    static func eventState(_ item: ClubDatesItem) -> String {
        if item.event.ended { return "ended" }
        if item.cancelled { return "cancelled" }
        return item.answer == .going ? "going" : "normal"
    }

    /// The coming event's photo has colour only when I am going and it still takes place.
    static func inColour(_ item: ClubDatesItem) -> Bool {
        item.answer == .going && !isGrey(item)
    }

    /// Cancelled and not-published sessions are drawn grey, with the reason in words.
    static func isGrey(_ item: ClubDatesItem) -> Bool {
        item.cancelled || item.unpublished
    }

    /// The past event's word: 已参加 only when the server says so. Unknown and not-there say nothing.
    static func pastText(_ item: ClubDatesItem) -> CheinCopy? {
        item.attended == true ? CheinCopy(zh: "已参加", en: "Attended") : nil
    }

    /// Weekday and time, or 时间待定.
    static func when(_ item: ClubDatesItem) -> CheinCopy {
        guard let start = item.event.start else { return notSet }
        // A day without a time: the weekday alone, never 00:00.
        if item.event.dateOnly { return copy(start, zh: "EEE", en: "EEE", zone: item.zone) }
        return copy(start, zh: "EEE HH:mm", en: "EEE HH:mm", zone: item.zone)
    }

    /// "周五 19:30 · 外白渡桥北堍".
    static func line(_ item: ClubDatesItem) -> CheinCopy {
        let time = when(item)
        let place = item.event.place
        guard !place.zh.isEmpty || !place.en.isEmpty else { return time }
        return CheinCopy(zh: "\(time.zh) · \(place.zh)", en: "\(time.en) · \(place.en.isEmpty ? place.zh : place.en)")
    }

    /// "12月25日 周五" for a past event.
    static func pastLine(_ item: ClubDatesItem) -> CheinCopy {
        guard let start = item.event.start else { return item.event.dateLine }
        return copy(start, zh: "M月d日 EEE", en: "EEE, MMM d", zone: item.zone)
    }

    /// The full sentence VoiceOver reads for the big number: "外滩夜行，12月25日，周五 19:30，外白渡桥北堍，我去".
    /// It starts with the title, so two events on one day are never heard as the same number twice.
    static func label(_ item: ClubDatesItem) -> CheinCopy {
        var zh: [String] = [item.event.title.zh]
        var en: [String] = [item.event.title.en.isEmpty ? item.event.title.zh : item.event.title.en]
        if let start = item.event.start {
            zh.append(string(start, "M月d日", .zh, zone: item.zone))
            en.append(string(start, "MMMM d", .en, zone: item.zone))
        }
        let time = when(item)
        zh.append(time.zh)
        en.append(time.en)
        if !item.event.place.zh.isEmpty { zh.append(item.event.place.zh) }
        if !item.event.place.en.isEmpty { en.append(item.event.place.en) } else if !item.event.place.zh.isEmpty { en.append(item.event.place.zh) }
        if let answer = answerText(item) {
            zh.append(answer.zh)
            en.append(answer.en)
        }
        return CheinCopy(zh: zh.joined(separator: "，"), en: en.joined(separator: ", "))
    }

    /// "霓虹拾光，12月18日 周五，已参加".
    static func pastLabel(_ item: ClubDatesItem) -> CheinCopy {
        let date = pastLine(item)
        var zh = [item.event.title.zh, date.zh]
        var en = [item.event.title.en.isEmpty ? item.event.title.zh : item.event.title.en, date.en]
        if let went = pastText(item) {
            zh.append(went.zh)
            en.append(went.en)
        }
        return CheinCopy(zh: zh.filter { !$0.isEmpty }.joined(separator: "，"), en: en.filter { !$0.isEmpty }.joined(separator: ", "))
    }

    /// The sheet row's sentence when the event cannot be ticked.
    static func cannotAddLabel(_ item: ClubDatesItem) -> CheinCopy {
        let title = item.event.title
        return CheinCopy(zh: "\(title.zh)，时间待定，无法添加", en: "\(title.en.isEmpty ? title.zh : title.en), time to be announced, can't be added")
    }
}
