import Foundation

/// The form's first values. Live: the first date is today in the zone the form is picked in; nothing from the sample.
struct L09EventOpsSeed: Equatable {
    var recurrence: String
    var startDate: String
    var customDates: [String]
    var count: String
    var time: String

    /// The approved prototype's sample (previews only).
    static let prototype = L09EventOpsSeed(recurrence: "WEEKLY", startDate: "2026-12-13",
                                           customDates: ["2026-12-13", "2026-12-20"], count: "4", time: "19:30")

    static func live(now: Date, zone: TimeZone) -> L09EventOpsSeed {
        let today = L09EventOpsZone.today(in: zone, now: now)
        return L09EventOpsSeed(recurrence: "WEEKLY", startDate: today, customDates: [today], count: "4", time: "19:30")
    }
}

/// The `series/create` / `series/update-future` fields from what the form holds: date and time exactly as picked,
/// plus `timezone` when `zoneName` is given. nil when a date or the time is not a valid value.
enum L09EventOpsBody {
    static func series(topicID: Int, recurrence: String, startDate: String, time: String, count: String,
                       customDates: [String], capacity: String, leadMemberID: Int?, waitlist: Bool, offer: String,
                       zoneName: String?) -> L09EventSeriesBody? {
        let clock = time.split(separator: ":")
        guard clock.count == 2, clock[0].count == 2, clock[1].count == 2,
              let hour = Int(clock[0]), let minute = Int(clock[1]), (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        var dates: [String]? = nil
        if recurrence == "CUSTOM_DATES" {
            var unique: [String] = []
            for day in customDates {
                guard L09EventOpsZone.dayParts(day) != nil else { return nil }
                if !unique.contains(day) { unique.append(day) }
            }
            guard !unique.isEmpty else { return nil }
            dates = unique
        }
        let first: String = dates?.sorted().first ?? startDate
        guard L09EventOpsZone.dayParts(first) != nil else { return nil }
        let occurrences: Int
        switch recurrence {
        case "ONCE": occurrences = 1
        case "CUSTOM_DATES": occurrences = dates?.count ?? 1
        default: occurrences = Int(count) ?? 0
        }
        let trimmedCapacity: String = capacity.trimmingCharacters(in: .whitespaces)
        return L09EventSeriesBody(
            topicID: topicID,
            recurrence: recurrence,
            startDate: first,
            startTime: time,
            occurrenceCount: occurrences,
            customDates: dates,
            capacity: trimmedCapacity.isEmpty ? nil : Int(trimmedCapacity),
            leadMemberID: leadMemberID,
            waitlistEnabled: waitlist,
            // The server wants an offer time even with the waitlist off; the form's value or its default.
            offerMinutes: Int(offer).flatMap { (5...1440).contains($0) ? $0 : nil } ?? 30,
            timeZoneID: zoneName
        )
    }
}
