import Foundation

/// The form's first values. Live: the first date is today in the zone the form is typed in; nothing from the sample.
struct L09EventOpsSeed: Equatable {
    var recurrence: String
    var startDate: String
    var customDates: [String]
    var count: String
    var time: String

    /// The approved prototype's sample (previews only).
    static let prototype = L09EventOpsSeed(recurrence: "WEEKLY", startDate: "2026-12-13",
                                           customDates: ["2026-12-13", "2026-12-20"], count: "4", time: "19:30")

    static func live(now: Date, zone: TimeZone, allPatterns: Bool) -> L09EventOpsSeed {
        let today = L09EventOpsZone.today(in: zone, now: now)
        return L09EventOpsSeed(recurrence: allPatterns ? "WEEKLY" : "ONCE", startDate: today, customDates: [today],
                               count: allPatterns ? "4" : "1", time: "19:30")
    }
}

/// The `series/create` / `series/update-future` fields from what the form holds. nil when the date or time is not a
/// moment in the chosen zone.
enum L09EventOpsBody {
    static func series(topicID: Int, recurrence: String, startDate: String, time: String, count: String,
                       customDates: [String], capacity: String, leadMemberID: Int?, waitlist: Bool, offer: String,
                       input: L09EventOpsZone.Input, phone: TimeZone, zoneSwitch: Bool) -> L09EventSeriesBody? {
        let zone: TimeZone = L09EventOpsZone.zone(input, phone: phone)
        let first: String = recurrence == "CUSTOM_DATES" ? (customDates.sorted().first ?? startDate) : startDate
        guard let wire = L09EventOpsZone.wire(date: first, time: time, zone: zone, zoneSwitch: zoneSwitch) else { return nil }
        var dates: [String]? = nil
        if recurrence == "CUSTOM_DATES" {
            var moved: [String] = []
            for day in customDates {
                guard let value = L09EventOpsZone.wireDate(day, time: time, zone: zone, zoneSwitch: zoneSwitch) else { return nil }
                if !moved.contains(value) { moved.append(value) }
            }
            guard !moved.isEmpty else { return nil }
            dates = moved
        }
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
            startDate: wire.date,
            startTime: wire.time,
            occurrenceCount: occurrences,
            customDates: dates,
            capacity: trimmedCapacity.isEmpty ? nil : Int(trimmedCapacity),
            leadMemberID: leadMemberID,
            waitlistEnabled: waitlist,
            // The server wants an offer time even with the waitlist off; the form's value or its default.
            offerMinutes: Int(offer).flatMap { (5...1440).contains($0) ? $0 : nil } ?? 30,
            timeZoneID: wire.timeZoneID
        )
    }
}
