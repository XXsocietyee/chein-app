import Foundation
import CheinDesign
import CheinRoute

/// 同伴席位: a seat a friend gave and this player claimed (MP signup `subpackageMember/signup/index.js` 293–300,
/// approved card `ticketing-b/00-shared.js` w5). It has no order of its own: no entry code, no order, no refund,
/// no team. 开始游戏 opens the seat's play by `activityId` / `topicId` without a `registrationId`; the play page
/// asks the server for the seat.
public enum L13CompanionSeat {
    /// Seat ids start with this, so a seat's id never equals an order's or a ticket's (those are plain digits).
    public static let idPrefix = "seat-"
    public static let line = CheinCopy(zh: "同伴席位", en: "Companion seat")

    public static func isSeat(id: String) -> Bool { id.hasPrefix(idPrefix) }

    /// The card for one claimed seat; nil without an invitation id, or once `usableUntil` has passed (an expired
    /// ticket leaves the wallet, MP 票夹 F13 `isWalletUsable`). An unreadable `usableUntil` keeps the seat, without
    /// 剩 N 天. `zone`: the zone the expiry is shown in, as on the other tickets (tests pass one).
    public static func ticket(invitationID: String, ownerID: String, ownerType: Int, title: String, coverURL: String,
                              usableUntil: String, now: Date = Date(),
                              zone: TimeZone = CheinZone.eventFallback(), topicID: String? = nil) -> L13Ticket? {
        let invitation = invitationID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !invitation.isEmpty else { return nil }
        let until = sourceDate(usableUntil)
        if let until, until < now { return nil }
        let sub = until.map { subline(daysLeft: daysLeft(until: $0, now: now)) } ?? line
        // The expiry line as the other live tickets write it, only from a date that reads.
        let shown = until == nil ? nil : short(CheinZone.wallText(usableUntil.trimmingCharacters(in: .whitespacesAndNewlines), in: zone))
        // English as the other L13 dates (`Valid until Mar 26, 10:48`, QA-574); Chinese as approved.
        let expiry: CheinCopy? = shown.map { L13TicketDates.validUntil($0) }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmedTitle.isEmpty ? "—" : trimmedTitle
        let cover = coverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return L13Ticket(
            id: idPrefix + invitation,
            title: CheinCopy(zh: name, en: name),
            subtitle: sub,
            tag: nil,
            expiry: expiry,
            tone: .info,
            team: nil,
            orderID: "",
            locked: false,
            completed: false,
            noGame: false,
            play: play(ownerID: ownerID, ownerType: ownerType, topicID: topicID),
            coverURL: cover.hasPrefix("https://") ? cover : nil,
            seat: true)
    }

    /// `activityId` (ownerType 2) or `topicId` (otherwise) from `ownerId` in plain digits; anything else opens
    /// nothing (no 开始游戏). An event seat also carries its theme's `topicId` when the server sends one (MP signup
    /// `_ticketTarget`: `activityId=…&topicId=…` for `wSeat`). Never a `registrationId`.
    public static func play(ownerID: String, ownerType: Int, topicID: String? = nil) -> [String: String] {
        guard plain(ownerID) else { return [:] }
        guard ownerType == 2 else { return ["topicId": ownerID] }
        var params: [String: String] = ["activityId": ownerID]
        if let topicID, plain(topicID) { params["topicId"] = topicID }
        return params
    }

    /// Canonical positive digits: no sign, no space, no leading zero (as `L20JourneyReportLink.plain`).
    public static func plain(_ raw: String) -> Bool {
        guard !raw.isEmpty, raw.utf8.count <= 18, raw.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(raw), value > 0, String(value) == raw else { return false }
        return true
    }

    /// 同伴席位 · 剩 N 天 / Companion seat · N day(s) left; on the last day the mini-program's 今天过期 / Expires today
    /// (`MoneyParityRules.text`, `ticketWallet.subline.today`). Never a negative number.
    static func subline(daysLeft days: Int) -> CheinCopy {
        if days <= 0 { return CheinCopy(zh: line.zh + " · 今天过期", en: line.en + " · Expires today") }
        let en = days == 1 ? "1 day left" : "\(days) days left"
        return CheinCopy(zh: line.zh + " · 剩 \(days) 天", en: line.en + " · " + en)
    }

    /// Whole Beijing calendar days from today to the last usable day (0 on that day, never below). An end at
    /// exactly midnight belongs to the day before (`MoneyParityRules.playableInstant`).
    static func daysLeft(until: Date, now: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let lastDay = calendar.startOfDay(for: until) == until ? until.addingTimeInterval(-0.001) : until
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: lastDay)).day ?? 0
        return max(0, days)
    }

    /// Server times are Beijing wall clock; a bare day lasts to its end (as `TicketWalletTicket.sourceDate`).
    static func sourceDate(_ text: String) -> Date? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 10 else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return format == "yyyy-MM-dd" ? date.addingTimeInterval(86_399) : date }
        }
        return nil
    }

    /// `yyyy-MM-dd HH:mm:ss` → `MM.dd HH:mm`, as the other live tickets write their expiry (`L13LiveMap.short`).
    static func short(_ value: String) -> String? {
        guard !value.isEmpty else { return nil }
        guard value.count >= 16 else { return value }
        let chars = Array(value)
        return String(chars[5...6]) + "." + String(chars[8...9]) + " " + String(chars[11...15])
    }
}

/// `play-session` accepts `registrationId` from batch 29 (plain digits, `L20JourneyReportLink.plain`), so the finish
/// page can show 同行席位. Only the player's own tickets and orders pass it; a companion seat never does.
public enum L13PlayRegistration {
    public static let key = "registrationId"

    /// The play params with this registration; unchanged without a play or with an id that is not positive.
    public static func adding(_ registrationID: Int, to play: [String: String]) -> [String: String] {
        guard !play.isEmpty, registrationID > 0 else { return play }
        var params = play
        params[key] = String(registrationID)
        return params
    }
}
