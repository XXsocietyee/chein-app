import Foundation
import UIKit
import CheinDesign
import CheinRoute
import L08Clubs

/// Server switches for the club loop, read from `POST /api/config/features` once per signed-in token and kept for
/// five minutes. Any failed or refused read is all off.
@MainActor final class ClubLoopFlags {
    private weak var session: AppSession?
    private var cached: (token: String, at: Date, flags: LaunchFeatureFlags)?
    private var loading: Task<LaunchFeatureFlags, Never>?

    init(session: AppSession) { self.session = session }

    func isOn(_ feature: ClubLoopFeature) async -> Bool {
        await flags().isOn(feature.rawValue)
    }

    private func flags() async -> LaunchFeatureFlags {
        guard let session, let token = session.token, AuthRequestBuilder.isValidToken(token),
              let api = session.regionalConfiguration?.apiConfiguration else { return .allOff }
        if let cached, cached.token == token, Date().timeIntervalSince(cached.at) < 300 { return cached.flags }
        if let loading { return await loading.value }
        let url = api.baseURL.appendingPathComponent(LaunchFeatureFlagsReader.path)
        let approved = !ChinaReviewedRouteCapability.targetsChinaProduction(url) || ChinaReviewedRouteCapability.admitsChinaProductionCall(url)
        let reader = LaunchFeatureFlagsReader(configuration: api, transport: session.runtimeHTTPTransport, approved: approved,
                                              currentIdentity: { [weak session] in session?.token })
        let task = Task { @MainActor () -> LaunchFeatureFlags in
            if case .loaded(let flags) = await reader.load(token: token) { return flags }
            return .allOff
        }
        loading = task
        let flags = await task.value
        loading = nil
        if session.token == token { cached = (token, Date(), flags) }
        return flags
    }

    static func client(session: AppSession, flags: ClubLoopFlags) -> ClubLoopClient {
        ClubLoopClient(configuration: session.regionalConfiguration?.apiConfiguration, transport: session.runtimeHTTPTransport,
                       token: { [weak session] in session?.token }, features: { [weak flags] in await flags?.isOn($0) ?? false })
    }
}

/// Maps Core club-loop failures into the lanes' value types and zh / en copy.
enum ClubLoopMapping {
    static func copy(_ failure: ClubLoopFailure) -> CheinCopy {
        let message = ClubLoopMessage.of(failure)
        return CheinCopy(zh: message.zh, en: message.en)
    }

    static func failure(_ error: Error) -> ClubLoopFailure { error as? ClubLoopFailure ?? .malformed }

    static func readFail(_ failure: ClubLoopFailure) -> String {
        switch failure {
        case .featureOff, .notConfigured, .productionRefused: return L08ClubLoopFail.off
        case .signedOut: return L08ClubLoopFail.signedOut
        case .rejected(let status, _, _, _) where status == 404: return L08ClubLoopFail.gone
        case .rejected(let status, _, _, _) where status == 403: return L08ClubLoopFail.forbidden
        default: return L08ClubLoopFail.offline
        }
    }

    static func write<V: Sendable & Equatable>(_ failure: ClubLoopFailure) -> L08LoopWrite<V> {
        switch failure {
        case .featureOff: return .off
        case .signedOut: return .signedOut
        case .rejected(_, let reason, _, _): return .rejected(code: reason, message: copy(failure))
        case .unknown, .offline, .malformed: return .unknown(message: copy(failure))
        case .notConfigured, .productionRefused, .invalidInput: return .notSent(message: copy(failure))
        }
    }

    static func choice(_ response: ClubRsvpResponse?) -> L08RsvpChoice? {
        switch response {
        case .going: return .going
        case .interested: return .interested
        case .cant: return .cant
        case nil: return nil
        }
    }

    static func response(_ choice: L08RsvpChoice) -> ClubRsvpResponse {
        switch choice {
        case .going: return .going
        case .interested: return .interested
        case .cant: return .cant
        }
    }

    static func date(_ raw: String?) -> Date? { raw.flatMap(ClubLoopTime.parse) }
}

/// Live club loop for the L08 lane (RSVP, calendar feed + webcal handoff, meetup check-in, medals).
@MainActor final class L08ClubLoopLive: L08ClubLoopData {
    private weak var session: AppSession?
    private let flags: ClubLoopFlags
    private let client: ClubLoopClient

    init(session: AppSession, flags: ClubLoopFlags) {
        self.session = session
        self.flags = flags
        self.client = ClubLoopFlags.client(session: session, flags: flags)
    }

    func isOn(_ feature: L08ClubLoopFeature) async -> Bool {
        guard let core = ClubLoopFeature(rawValue: feature.rawValue) else { return false }
        return await flags.isOn(core)
    }

    // MARK: RSVP

    func rsvp(activityID: Int) async -> CheinLoad<L08EventRsvp> {
        do { return .loaded(Self.rsvp(try await client.rsvpSummary(activityID: activityID))) } catch {
            return .failed(message: ClubLoopMapping.readFail(ClubLoopMapping.failure(error)))
        }
    }

    func reply(activityID: Int, choice: L08RsvpChoice) async -> L08LoopWrite<L08EventRsvp> {
        do { return .done(Self.rsvp(try await client.reply(activityID: activityID, response: ClubLoopMapping.response(choice)))) } catch {
            return ClubLoopMapping.write(ClubLoopMapping.failure(error))
        }
    }

    private static func rsvp(_ summary: ClubRsvpSummary) -> L08EventRsvp {
        L08EventRsvp(activityID: summary.activityId, mine: ClubLoopMapping.choice(summary.myResponse),
                     going: summary.counts.going, interested: summary.counts.interested, cant: summary.counts.cant,
                     faces: (summary.faces ?? []).map { L08RsvpFace(name: $0.nickname ?? "", avatarURL: $0.avatar ?? "") },
                     canSeeGuests: summary.canSeeGuests == true, host: summary.host == true, checkedIn: summary.checkedIn == true,
                     openForReplies: summary.openForReplies == true, cancelled: summary.event?.cancelled == true,
                     ended: summary.event?.ended == true)
    }

    // MARK: Calendar

    func calendar(clubID: Int?, past: Bool) async -> CheinLoad<[L08CalendarRow]> {
        do {
            let list = try await client.calendarEvents(clubID: clubID, range: past ? .past : .upcoming)
            let rows = list.items.map { item in
                L08CalendarRow(id: item.activityId, title: item.title ?? "", clubName: item.clubName ?? "",
                               start: ClubLoopMapping.date(item.startAt), end: ClubLoopMapping.date(item.endAt),
                               timeZoneID: item.timezone, placeName: item.placeName ?? "",
                               mine: ClubLoopMapping.choice(item.myResponse), cancelled: item.cancelled == true,
                               photoCount: item.photoCount)
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: ClubLoopMapping.readFail(ClubLoopMapping.failure(error)))
        }
    }

    func calendarSubscription(clubID: Int?) async -> CheinLoad<L08CalendarSubscription> {
        do {
            let state = try await client.calendarStatus(clubID: clubID)
            return .loaded(L08CalendarSubscription(subscribed: state.subscribed, lastFetched: ClubLoopMapping.date(state.lastFetchedAt)))
        } catch {
            return .failed(message: ClubLoopMapping.readFail(ClubLoopMapping.failure(error)))
        }
    }

    /// The system takes it from here: `webcal://` opens Calendar's subscribe sheet; without a handler the `https://`
    /// feed opens in Safari, which offers the same subscription.
    func subscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> {
        let urls: ClubCalendarSubscriptionURLs
        do { urls = try await client.calendarSubscriptionURLs(clubID: clubID) } catch {
            return ClubLoopMapping.write(ClubLoopMapping.failure(error))
        }
        var opened = await UIApplication.shared.open(urls.webcal)
        if !opened { opened = await UIApplication.shared.open(urls.https) }
        guard opened else {
            return .notSent(message: CheinCopy(zh: "没有找到可以订阅日历的应用", en: "No app can subscribe to this calendar"))
        }
        return .done(L08CalendarSubscription(subscribed: true, lastFetched: nil))
    }

    func unsubscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> {
        do {
            let revoke = try await client.revokeCalendar(clubID: clubID)
            return .done(L08CalendarSubscription(subscribed: revoke.subscribed ?? false, lastFetched: nil))
        } catch {
            return ClubLoopMapping.write(ClubLoopMapping.failure(error))
        }
    }

    // MARK: Check-in

    func checkIn(activityID: Int) async -> L08CheckinOutcome {
        guard await flags.isOn(.clubMeetupCheckin) else { return .off }
        let fix: RoamDeviceFix
        do { fix = try await RuntimeNativeLocationProvider(enabled: true).currentFix() } catch { return .noLocation }
        let accuracy = ClubCheckinPolicy.reportedAccuracy(fix.accuracyMeters)
        guard let accuracy, Double(accuracy) <= ClubCheckinPolicy.maxAccuracyM else { return .inaccurate(accuracyM: accuracy) }
        let system: ClubCheckinCoordSystem = fix.datum == .gcj02 ? .gcj02 : .wgs84
        do {
            let result = try await client.checkIn(activityID: activityID, latitude: fix.coordinate.latitude,
                                                  longitude: fix.coordinate.longitude, coordSystem: system,
                                                  accuracyMeters: fix.accuracyMeters)
            return .checkedIn(Self.stamp(result, accuracyM: accuracy))
        } catch {
            return Self.checkinFailure(ClubLoopMapping.failure(error))
        }
    }

    func checkIn(activityID: Int, groupCode: String) async -> L08CheckinOutcome {
        do { return .checkedIn(Self.stamp(try await client.checkIn(activityID: activityID, groupCode: groupCode), accuracyM: nil)) } catch {
            return Self.checkinFailure(ClubLoopMapping.failure(error))
        }
    }

    private static func stamp(_ result: ClubCheckinResult, accuracyM: Int?) -> L08CheckinStamp {
        let at = result.checkedInAtMs.map(ClubLoopTime.date(epochMs:)) ?? ClubLoopMapping.date(result.checkedInAt)
        return L08CheckinStamp(activityID: result.activityId, eventName: result.stamp?.eventName ?? "",
                               clubName: result.stamp?.clubName ?? "", city: result.stamp?.city ?? "",
                               method: result.method ?? "", distanceM: result.distanceM,
                               accuracyM: result.method == "SELF_GPS" ? accuracyM : nil,
                               alreadyCheckedIn: result.alreadyCheckedIn == true, checkedInAt: at,
                               inPersonCount: result.inPerson?.count, remainingToNext: result.inPerson?.remainingToNext,
                               newlyUnlocked: result.newlyUnlocked ?? [])
    }

    private static func checkinFailure(_ failure: ClubLoopFailure) -> L08CheckinOutcome {
        switch failure {
        case .featureOff, .notConfigured, .productionRefused: return .off
        case .signedOut: return .signedOut
        case .invalidInput("location"): return .noLocation
        case .rejected(_, "CHECKIN_LOCATION_INACCURATE", _, _): return .inaccurate(accuracyM: nil)
        case .rejected(_, "CHECKIN_TOO_FAR", _, let facts): return .tooFar(distanceM: facts?.distanceM, message: ClubLoopMapping.copy(failure))
        case .rejected(_, "CHECKIN_TOO_EARLY", _, let facts):
            let opens = facts?.opensAtMs.map(ClubLoopTime.date(epochMs:)) ?? ClubLoopMapping.date(facts?.opensAt)
            return .tooEarly(opensAt: opens, message: ClubLoopMapping.copy(failure))
        case .rejected(_, let reason, _, _):
            return .rejected(code: reason, message: ClubLoopMapping.copy(failure))
        case .invalidInput(let field):
            return .rejected(code: field, message: ClubLoopMapping.copy(failure))
        case .unknown, .offline, .malformed: return .unknown(message: ClubLoopMapping.copy(failure))
        }
    }

    func medals() async -> CheinLoad<L08MedalBoard> {
        do {
            let mine = try await client.myMedals()
            let stamps = (mine.stamps ?? []).compactMap { stamp -> L08StampRow? in
                guard let id = stamp.activityId else { return nil }
                return L08StampRow(id: id, eventName: stamp.eventName ?? "", clubName: stamp.clubName ?? "", city: stamp.city ?? "",
                                   checkedInAt: stamp.checkedInAtMs.map(ClubLoopTime.date(epochMs:)) ?? ClubLoopMapping.date(stamp.checkedInAt))
            }
            return .loaded(L08MedalBoard(inPersonCount: mine.inPerson?.count ?? 0, inPersonRemaining: mine.inPerson?.remainingToNext,
                                         inPersonTier: Self.tier(mine.inPerson), leaderCount: mine.leader?.count ?? 0,
                                         leaderRemaining: mine.leader?.remainingToNext, leaderTier: Self.tier(mine.leader),
                                         stamps: stamps))
        } catch {
            return .failed(message: ClubLoopMapping.readFail(ClubLoopMapping.failure(error)))
        }
    }

    private static func tier(_ progress: ClubMedalProgress?) -> String? {
        guard let code = progress?.currentCode else { return nil }
        return progress?.levels?.first { $0.code == code }?.tier ?? code.split(separator: "_").last.map(String.init)
    }
}

/// The club's sessions by month for `club-calendar` and `club-event`: the read the club page's workbench uses, with the
/// signed-in session's checks, given to the pages as the server's `data`.
@MainActor final class ClubDatesSessionsLive: ClubDatesSessionsData {
    private weak var session: AppSession?

    init(session: AppSession) { self.session = session }

    func clubDatesSessions(clubID: String, month: String) async -> CheinLoad<Data> {
        guard let session, let monthKey = ClubEventMonth(key: month) else { return .failed(message: Self.message(nil)) }
        guard let id = Int(clubID), id > 0 else { return .failed(message: ClubDatesSessionsFail.gone) }
        do {
            return .loaded(try await session.clubGovernanceAccess.readCalendarSessionsData(clubID: id, month: monthKey))
        } catch {
            return .failed(message: Self.message(ClubCalendarSessionsRefusal(error)))
        }
    }

    /// The page's word for a refusal; empty: a plain failure.
    static func message(_ refusal: ClubCalendarSessionsRefusal?) -> String {
        switch refusal {
        case .signedOut: return ClubDatesSessionsFail.signedOut
        case .membersOnly: return ClubDatesSessionsFail.membersOnly
        case .clubMissing: return ClubDatesSessionsFail.gone
        case nil: return ""
        }
    }
}

@MainActor
enum L08ClubLoopLiveRegistration {
    static func register(_ session: AppSession, flags: ClubLoopFlags) {
        CheinData.register(L08ClubLoopData.self, L08ClubLoopLive(session: session, flags: flags))
        CheinData.register(ClubDatesSessionsData.self, ClubDatesSessionsLive(session: session))
    }
}
