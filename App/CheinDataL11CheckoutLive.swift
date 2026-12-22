import Foundation
import SwiftUI
import CheinRoute
import L11Checkout

// QA-201: live data for the L11 `activity-detail` / `official-detail` pages. Reads go through the same session readers
// the old screens use, so every reviewed gate still applies:
// - activity: `AppSession.activityDetail(id:)` → `ActivityService.detail` → `POST api/activity/info` with the form field
//   `id` (MP scene-play-activity-detail/index.js:233; ApiActivityController.activityInfo(String id), @Anonymous). A guest
//   sends no token (`SignedInContentDetailReadRoute`, `contentDetails == .activityAndTopic`).
// - official event: `officialEventReader.detail(id:)` → `GET api/official/events/{id}` (MP pages/activity/official-detail
//   index.js:287), public through the selected official source (QA-201, RegionalLaunchConfiguration).
// Sign-up reuses the existing live registration page (`SessionRegistrationSheet`) for an activity. Official events have
// no sign-up flow of their own outside the old detail screen, so that button stays disabled with its reason.

@MainActor
enum L11CheckoutLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L11CheckoutData.self, L11CheckoutLive(session: session))
    }
}

@MainActor
final class L11CheckoutLive: L11CheckoutData {
    private weak var session: AppSession?
    /// The last allowed activity body per id: the registration page opens on exactly what the detail showed.
    private var details: [String: ActivityDetail] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    func activity(id: String) async -> L11LiveRead<L11LiveActivity> {
        guard let session, let number = Int(id), number > 0 else { return .notFound }
        do {
            let access = try await session.activityDetail(id: number)
            return Self.activityRead(access, signedIn: session.account != nil, merchant: session.mpViewerIsMerchant,
                                     now: Date(), locale: Locale.current) { [weak self] detail in
                self?.details[id] = detail
            }
        } catch {
            return Self.activityFailure(error)
        }
    }

    func officialEvent(id: String) async -> L11LiveRead<L11LiveOfficialEvent> {
        guard let session, let number = Int(id), number > 0 else { return .notFound }
        do {
            let event = try await session.officialEventReader.detail(id: number)
            return .loaded(Self.official(event, signedIn: session.account != nil, locale: Locale.current))
        } catch {
            return Self.officialFailure(error)
        }
    }

    func registration(activityID: String) -> AnyView? {
        guard let session, session.account != nil, let detail = details[activityID] else { return nil }
        return AnyView(SessionRegistrationSheet(activity: detail)
            .environmentObject(session)
            .cyPushedChrome(domain: .player))
    }

    // MARK: Mapping (pure, unit-tested)

    static func activityRead(_ access: ActivityDetailAccess, signedIn: Bool, merchant: Bool, now: Date, locale: Locale,
                             paymentOpen: Bool = ReleaseMoneyWriteSwitch.paymentEnabled,
                             keep: (ActivityDetail) -> Void = { _ in }) -> L11LiveRead<L11LiveActivity> {
        switch access {
        case .clubRequired(_, let message):
            return .clubOnly(message: nonempty(message))
        case .cancelled:
            return .cancelled
        case .allowed(let detail):
            keep(detail)
            return .loaded(activity(detail, signedIn: signedIn, merchant: merchant, now: now, locale: locale, paymentOpen: paymentOpen))
        }
    }

    static func activityFailure(_ error: Error) -> L11LiveRead<L11LiveActivity> {
        if error as? ActivityDetailFailure == .notFound { return .notFound }
        if case .httpStatus(let status)? = error as? APIError, status == 404 || status == 410 { return .notFound }
        return .failed
    }

    static func officialFailure(_ error: Error) -> L11LiveRead<L11LiveOfficialEvent> {
        if error as? OfficialReadFailure == .unavailable { return .notFound }
        return .failed
    }

    static func activity(_ detail: ActivityDetail, signedIn: Bool, merchant: Bool, now: Date, locale: Locale,
                         paymentOpen: Bool = ReleaseMoneyWriteSwitch.paymentEnabled) -> L11LiveActivity {
        let summary = detail.summary
        let stage = activityStage(detail, now: now)
        let categories = summary.categoryNames.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let rating: String?
        if let average = detail.reviews.averageRating, average.isFinite, average > 0, (detail.reviews.commentCount ?? 0) > 0 {
            rating = String(format: "%.1f", average)
        } else {
            rating = nil
        }
        let host = nonempty(detail.organizerShopName) ?? detail.people.host?.name
        return L11LiveActivity(
            id: String(summary.id),
            name: nonempty(summary.name) ?? "—",
            coverURL: nonempty(summary.imageURL),
            stage: stage,
            statusText: nil,
            dateText: dateRange(summary.startDate, summary.endDate, locale: locale),
            category: categories.isEmpty ? nil : categories.joined(separator: " · "),
            place: nonempty(summary.addressName) ?? nonempty(summary.address),
            joined: detail.people.registrationCount,
            rating: rating,
            reviewCount: detail.reviews.commentCount,
            about: nonempty(summary.description),
            host: host,
            hostIsShop: nonempty(detail.organizerShopName) != nil,
            tickets: detail.tickets.map { ticket in
                L11LiveTicket(
                    id: String(ticket.id),
                    name: nonempty(ticket.name) ?? "—",
                    price: ticket.price.map { NSDecimalNumber(decimal: $0).doubleValue },
                    left: ticket.remainingInventory,
                    when: dateRange(ticket.startTime, ticket.endTime, locale: locale),
                    closed: ticket.registrationClosed(at: now))
            },
            action: activityAction(detail, stage: stage, signedIn: signedIn, merchant: merchant, now: now, paymentOpen: paymentOpen))
    }

    static func activityStage(_ detail: ActivityDetail, now: Date) -> L11LiveStage {
        if detail.isCancelled { return .cancelled }
        if let end = lastMoment(detail.summary.endDate ?? detail.summary.startDate), end < now { return .ended }
        if !detail.tickets.isEmpty, detail.tickets.allSatisfy(\.isSoldOut) { return .full }
        return .open
    }

    static func activityAction(_ detail: ActivityDetail, stage: L11LiveStage, signedIn: Bool, merchant: Bool, now: Date,
                               paymentOpen: Bool = ReleaseMoneyWriteSwitch.paymentEnabled) -> L11LiveAction {
        switch stage {
        case .cancelled: return .unavailable(L11LiveCopy(zh: "活动已取消", en: "Event cancelled"))
        case .ended where detail.signUpFlag != 1: return .unavailable(L11LiveCopy(zh: "活动已结束", en: "Event ended"))
        default: break
        }
        // Same rule as the old detail screen (owner 2026-12-01): payment closed and no free ticket means no sign-up button.
        let paidOnly = ReleaseCommerce.hidesPaidSignUp(ticketPrices: detail.tickets.map { $0.price },
                                                       minimumAmount: detail.summary.minimumAmount, paymentOpen: paymentOpen)
        let notSold = L11LiveAction.unavailable(L11LiveCopy(zh: "App 内暂不售票", en: "Tickets aren’t sold in the app yet"))
        guard signedIn else {
            if stage == .full { return .unavailable(L11LiveCopy(zh: "已满员", en: "Full")) }
            if paidOnly { return notSold }
            return .signIn
        }
        switch detail.primaryAction(now: now) {
        case .viewRegistration, .continueExploring, .viewTrace:
            return .signedUp
        case .cancelled:
            return .unavailable(L11LiveCopy(zh: "活动已取消", en: "Event cancelled"))
        case .unavailable:
            return .unavailable(L11LiveCopy(zh: "暂时无法报名", en: "Sign-up unavailable"))
        case .signUp:
            // MP scene-play-activity-detail/index.js:400-401: a merchant account cannot register.
            if merchant { return .unavailable(L11LiveCopy(zh: "商家账号不能报名", en: "Merchant accounts can’t sign up")) }
            if let block = detail.signUpBlock(now: now) {
                return .unavailable(block == .noTicketsOpen
                    ? L11LiveCopy(zh: "暂未开放票种", en: "No tickets open yet")
                    : L11LiveCopy(zh: "暂无可报名票种", en: "No tickets available"))
            }
            if paidOnly { return notSold }
            return .signUp
        }
    }

    static func official(_ event: OfficialEvent, signedIn: Bool, locale: Locale) -> L11LiveOfficialEvent {
        let stage: L11LiveStage
        if event.hasEndedListStatus || event.status == 4 { stage = .ended }
        else if event.paused { stage = .paused }
        else if event.status == 1 { stage = .upcoming }
        else { stage = .open }
        let notice: String?
        if stage == .paused { notice = nonempty(event.pausedReason) }
        else if event.recruitmentBlocked == true { notice = nonempty(event.recruitmentBlockedReason) }
        else { notice = nil }
        let action: L11LiveAction
        switch stage {
        case .ended: action = .unavailable(L11LiveCopy(zh: "活动已结束", en: "Event ended"))
        case .paused: action = .unavailable(L11LiveCopy(zh: "活动已暂停", en: "Event paused"))
        default:
            if !signedIn { action = .signIn }
            else if event.signed == true { action = .unavailable(L11LiveCopy(zh: "已报名", en: "Signed up")) }
            // Open: the official sign-up (api/official/events/{id}/signup) runs only inside the old detail screen's
            // confirmation coordinator; it is not offered here (QA-201 PR: open item).
            else { action = .unavailable(L11LiveCopy(zh: "暂不支持在此报名", en: "Sign-up isn’t available here yet")) }
        }
        return L11LiveOfficialEvent(
            id: String(event.id),
            title: event.title.trimmingCharacters(in: .whitespacesAndNewlines),
            subtitle: nonempty(event.subtitle),
            coverURL: nonempty(event.coverImage),
            stage: stage,
            city: nonempty(event.city),
            dateText: officialDates(event.activityStart, event.activityEnd, locale: locale),
            participants: event.participants.flatMap { $0 >= 0 ? $0 : nil },
            story: nonempty(event.story),
            missions: event.missions.enumerated().compactMap { index, mission -> L11LiveMission? in
                guard let title = nonempty(mission.title) else { return nil }
                return L11LiveMission(id: mission.code.isEmpty ? "m\(index)" : mission.code, title: title,
                                      detail: nonempty(mission.description), done: mission.complete)
            },
            notice: notice,
            action: action)
    }

    // MARK: Text

    static func nonempty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The last moment of a Beijing wall-clock server date; a day-only date lasts to the end of that day.
    static func lastMoment(_ raw: String?) -> Date? {
        guard let raw = nonempty(raw), let date = HomeFeedDate.parse(raw, sourceTimeZone: TimeZone(identifier: "Asia/Shanghai")) else { return nil }
        return raw.count <= 10 ? date.addingTimeInterval(24 * 3600 - 1) : date
    }

    /// Beijing wall-clock text from the server, shown in the viewer's locale; a value that does not parse is hidden.
    static func dateRange(_ start: String?, _ end: String?, locale: Locale) -> String? {
        let china = TimeZone(identifier: "Asia/Shanghai")
        let from = HomeFeedDate.parse(start, sourceTimeZone: china)
        let to = HomeFeedDate.parse(end, sourceTimeZone: china)
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day().hour().minute().locale(locale)
        if let china { style.timeZone = china }
        switch (from, to) {
        case let (from?, to?) where to > from: return from.formatted(style) + " – " + to.formatted(style)
        case let (from?, _): return from.formatted(style)
        case let (nil, to?): return to.formatted(style)
        default: return nil
        }
    }

    static func officialDates(_ start: OfficialEventTime?, _ end: OfficialEventTime?, locale: Locale) -> String? {
        func text(_ value: OfficialEventTime?) -> String? {
            guard let value else { return nil }
            if let date = value.displayDate {
                var style = Date.FormatStyle.dateTime.month(.abbreviated).day().locale(locale)
                if let china = TimeZone(identifier: "Asia/Shanghai") { style.timeZone = china }
                return date.formatted(style)
            }
            if case .text(let raw) = value { return dateRange(raw, nil, locale: locale) }
            return nil
        }
        switch (text(start), text(end)) {
        case let (from?, to?): return from == to ? from : from + " – " + to
        case let (from?, nil): return from
        case let (nil, to?): return to
        default: return nil
        }
    }
}
