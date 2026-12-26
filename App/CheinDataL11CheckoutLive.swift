import Foundation
import SwiftUI
import UIKit
import CheinDesign
import CheinRoute
import L11Checkout

// QA-201: live data for the L11 `activity-detail` / `official-detail` pages. Reads go through the same session readers
// the old screens use, so every reviewed gate still applies:
// - activity: `AppSession.activityDetail(id:)` → `ActivityService.detail` → `POST api/activity/info` with the form field
//   `id` (MP scene-play-activity-detail/index.js:233; ApiActivityController.activityInfo(String id), @Anonymous). A guest
//   sends no token (`SignedInContentDetailReadRoute`, `contentDetails == .activityAndTopic`).
// - official event: `officialEventReader.detail(id:)` → `GET api/official/events/{id}` (MP pages/activity/official-detail
//   index.js:287), public through the selected official source (QA-201, RegionalLaunchConfiguration).
// Sign-up reuses the existing live registration page (`SessionRegistrationSheet`) for an activity. An official event runs
// the same kept command as the old detail screen (`OfficialSignupCommandFlow`, same store and key); see
// `L11OfficialSignup` at the end of this file.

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
    /// The full ticket whose waitlist the event page offers: the registration page opens on it.
    private var waitlistTickets: [String: Int] = [:]
    /// One sign-up per official event, so a request still running is found again when its page is reopened.
    private var officialSignups: [Int: L11OfficialSignup] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    func activity(id: String) async -> L11LiveRead<L11LiveActivity> {
        guard let session, let number = Int(id), number > 0 else { return .notFound }
        do {
            let access = try await session.activityDetail(id: number)
            let safety = session.makeUGCSafetyContext()
            return Self.activityRead(access, signedIn: session.account != nil, merchant: session.mpViewerIsMerchant,
                                     now: Date(), locale: Locale.current, accountID: session.account?.id,
                                     hostCancels: hostCancelAccess != nil,
                                     hidesAuthor: { (name: String?) -> Bool in safety.isBlocked(memberID: nil, authorName: name) }) { [weak self] detail in
                self?.details[id] = detail
            }
        } catch {
            return Self.activityFailure(error)
        }
    }

    func waitlist(for event: L11LiveActivity) async -> L11LiveWaitlist? {
        waitlistTickets[event.id] = nil
        guard let session, let detail = details[event.id] else { return nil }
        let found = await Self.waitlist(detail, action: event.action, now: Date(),
                                        service: session.registrationWaitlistService(activityID: detail.summary.id))
        waitlistTickets[event.id] = found?.ticketID
        return found?.place
    }

    func officialEvent(id: String) async -> L11LiveRead<L11LiveOfficialEvent> {
        guard let session, let number = Int(id), number > 0 else { return .notFound }
        let account = session.account?.id
        do {
            let event = try await session.officialEventReader.detail(id: number)
            let signup = officialSignup(number, session: session)
            signup.update(event, account: account)
            return .loaded(Self.official(event, signedIn: account != nil, merchant: session.mpViewerIsMerchant,
                                         canSignUp: signup.hasService, locale: Locale.current))
        } catch {
            return Self.officialFailure(error)
        }
    }

    /// The same reviewed service and switches as 我的项目 · 取消活动 (China, reviewed host, refund switch); nil while closed.
    private var hostCancelAccess: (any ActivityHostCancelAccess)? {
        guard MyProjectMutatorInstall.cancelOpen(session), ReleaseMoneyWriteSwitch.hostCancelRefundEnabled,
              let access = session?.activityHostCancelAccess, access.enabled else { return nil }
        return access
    }

    func hostCancelPreview(activityID: String) async -> L11LiveHostCancelPreview {
        guard let access = hostCancelAccess, let number = Int(activityID) else { return .refused(nil) }
        do {
            switch try await access.preview(activityID: number) {
            case .paidPlayers(let count): return count >= 0 ? .ready(paidPlayers: count) : .failed
            case .blocked(let message): return .refused(message)
            // No count, no cancel: the host must know how many people are refunded.
            case .unknownCount: return .failed
            }
        } catch { return .failed }
    }

    func cancelHostedActivity(activityID: String, reason: String) async -> L11LiveHostCancelResult {
        guard let access = hostCancelAccess, let number = Int(activityID) else { return .refused(nil) }
        do {
            switch try await access.cancel(activityID: number, reason: reason) {
            case .cancelled(let message): return .done(message)
            case .rejected(let message): return .refused(message)
            }
        } catch ActivityHostCancelFailure.busy {
            return .busy
        } catch { return .failed }
    }

    // MARK: Official tasks and attendance (MP official-detail, event-attendance)

    func handOfficialEventToRoam(eventID: String, missionCode: String?) {
        guard let number = Int(eventID), number > 0 else { return }
        RoamOfficialEventHandoff.shared.hand(eventID: number, missionCode: missionCode)
    }

    private var attendanceService: OfficialAttendanceService? {
        guard let session, session.account != nil, let api = session.regionalConfiguration?.apiConfiguration else { return nil }
        return OfficialAttendanceService(configuration: api, transport: session.compositionTransport)
    }

    func officialAttendance(eventID: String) async -> L11LiveAttendanceRead {
        guard let session, let number = Int(eventID), number > 0, let service = attendanceService else { return .absent }
        let token = session.token
        let snapshot: OfficialAttendanceSnapshot
        do {
            snapshot = try await service.fetchAttendance(eventID: number, organizer: false, token: token)
        } catch OfficialOrganizerFailure.unauthorized {
            return .absent
        } catch {
            return .failed
        }
        // MP index.js:76: the host's number is read with the event's own id; no number leaves the call row out.
        let contact = await service.fetchContact(activityID: number, token: token)
        return .loaded(Self.attendance(snapshot, contact: contact, now: Date()))
    }

    func claimCheckInCode(eventID: String) async -> L11LiveWriteResult {
        await attendanceCommand(eventID, .attendanceClaim)
    }

    func rotateCheckInCode(eventID: String) async -> L11LiveWriteResult {
        await attendanceCommand(eventID, .attendanceRotate)
    }

    private func attendanceCommand(_ eventID: String, _ action: OfficialAttendanceAction) async -> L11LiveWriteResult {
        guard let session, let number = Int(eventID), number > 0 else { return .unconfirmed }
        guard let service = attendanceService else { return .signedOut }
        do {
            return Self.attendanceResult(try await service.sendCommand(eventID: number, action: action, token: session.token))
        } catch OfficialOrganizerFailure.unauthorized {
            return .signedOut
        } catch let refusal as OfficialAttendanceCommandRefusal {
            // Refused before the server registered it: its sentence, and 重试 may ask again.
            return .refused(Self.nonempty(refusal.message))
        } catch {
            return .unconfirmed
        }
    }

    // MARK: 评价 (MP scene-play-activity-detail openComment / submitComment)

    /// The same writer and upload as the live topic-detail (`L17TopicsLive`): `ContextualReviewCoordinator` for
    /// `.activity(id)` (`api/comment/add`, one request id per draft) and `PlayerContentImageUploader` (`api/common/uploadOSS`).
    private func showsRoute(_ path: String) -> Bool { session?.regionalConfiguration?.showsRoute(path) == true }

    func reviewWriteOpen(activityID: String) -> Bool {
        guard let number = Int(activityID), number > 0, showsRoute("/api/comment/add"),
              let host: ContextualReviewHost = session?.contextualReviews else { return false }
        return host.coordinator(.activity(number)).writer.isConfigured
    }

    var reviewPhotosOpen: Bool {
        showsRoute("/api/common/uploadOSS") && session?.makePlayerContentImageUploader() != nil
    }

    func postReview(activityID: String, rating: Int, text: String, photos: [String]) async -> L11ReviewWriteResult {
        guard let session, session.isSignedIn else { return .signIn }
        guard let number = Int(activityID), number > 0, showsRoute("/api/comment/add"),
              let host: ContextualReviewHost = session.contextualReviews else { return .unavailable }
        let owner: ContextualReviewCoordinator = host.coordinator(.activity(number))
        guard owner.writer.isConfigured else { return .unavailable }
        guard let expected: ContextualReviewSession = owner.writer.session else { return .signIn }
        let resends: Bool = owner.canResend
        guard owner.canSubmit || resends else {
            switch owner.state {
            case .unknown: return .unconfirmed
            case .acknowledged: return .already
            default: return .unavailable
            }
        }
        var draft = ContextualReviewDraft(rating: rating, contents: text)
        draft.imageURLs = Array(photos.prefix(9))
        guard draft.isValid else { return .refused(nil) }
        if resends { await owner.resend(draft, expected: expected) } else { await owner.submit(draft, expected: expected) }
        guard owner.writer.session == expected else { return .unconfirmed }
        switch owner.state {
        case .acknowledged: return owner.keptEarlierReview ? .already : .posted
        case .rejected: return .refused(owner.refusalMessage)
        case .notSent: return .refused(nil)
        case .unknown, .idle, .submitting: return .unconfirmed
        }
    }

    func uploadReviewPhoto(_ data: Data) async -> L11ReviewPhotoResult {
        guard let session, session.isSignedIn, let account: Int = session.account?.id else { return .signIn }
        guard reviewPhotosOpen, let uploader: PlayerContentImageUploader = session.makePlayerContentImageUploader(),
              let jpeg: Data = PlayerContentImageUploader.jpeg(from: data) else { return .failed }
        do {
            let url: String = try await uploader.upload(jpeg: jpeg)
            guard session.account?.id == account else { return .failed }
            return .uploaded(url: url)
        } catch PlayerContentImageUploader.Failure.notSignedIn {
            return .signIn
        } catch {
            return .failed
        }
    }

    func registration(activityID: String) -> AnyView? {
        guard let session, session.account != nil, let detail = details[activityID] else { return nil }
        return AnyView(SessionRegistrationSheet(activity: detail)
            .environment(\.registrationPreselectedTicketID, waitlistTickets[activityID])
            .environmentObject(session)
            .cyPushedChrome(domain: .player))
    }

    func officialSignup(eventID: String, refresh: @escaping @MainActor () async -> Bool) -> L11LiveOfficialSignup? {
        guard let session, let number = Int(eventID), let model = officialSignups[number] else { return nil }
        return L11LiveOfficialSignup(
            recovery: AnyView(L11OfficialSignupRecovery(session: session, model: model, refresh: refresh)),
            safety: AnyView(L11OfficialSignupSafety(session: session, model: model)),
            button: AnyView(L11OfficialSignupButton(session: session, model: model, refresh: refresh)))
    }

    private func officialSignup(_ number: Int, session: AppSession) -> L11OfficialSignup {
        if let kept = officialSignups[number] { return kept }
        let made = L11OfficialSignup(eventID: number, source: L11OfficialSignup.Source(
            accountID: { [weak session] in session?.account?.id },
            isMerchant: { [weak session] in session?.mpViewerIsMerchant ?? false },
            service: { [weak session] in session?.playerGapService },
            store: OfficialSignupCommandDefaultsStore(),
            askNotifications: { _ = try? await NativeNotificationPermissionAdapter().requestFromUserAction() }))
        officialSignups[number] = made
        return made
    }

    // MARK: Mapping (pure, unit-tested)

    static func activityRead(_ access: ActivityDetailAccess, signedIn: Bool, merchant: Bool, now: Date, locale: Locale,
                             paymentOpen: Bool = ReleaseMoneyWriteSwitch.paymentEnabled,
                             accountID: Int? = nil, hostCancels: Bool = false,
                             hidesAuthor: (String?) -> Bool = { _ in false },
                             keep: (ActivityDetail) -> Void = { _ in }) -> L11LiveRead<L11LiveActivity> {
        switch access {
        case .clubRequired(let clubID, let message):
            // 查看俱乐部 opens L08 `club-detail`, which reads a positive `id`.
            return .clubOnly(message: nonempty(message), clubID: clubID.flatMap { $0 > 0 ? String($0) : nil })
        case .cancelled(let ownOrders):
            return ownOrders ? .cancelledWithOrder : .cancelled
        case .allowed(let detail):
            keep(detail)
            return .loaded(activity(detail, signedIn: signedIn, merchant: merchant, now: now, locale: locale, paymentOpen: paymentOpen,
                                    accountID: accountID, hostCancels: hostCancels, hidesAuthor: hidesAuthor))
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
                         paymentOpen: Bool = ReleaseMoneyWriteSwitch.paymentEnabled,
                         accountID: Int? = nil, hostCancels: Bool = false,
                         hidesAuthor: (String?) -> Bool = { _ in false }) -> L11LiveActivity {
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
            dateText: PlaceTimeLive.eventRange(summary.placeTime, start: summary.startDate, end: summary.endDate, startUtc: summary.placeTime.startAtUtc, endUtc: summary.placeTime.endAtUtc, locale: locale) ?? dateRange(summary.startDate, summary.endDate, .event, locale: locale),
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
                    when: PlaceTimeLive.eventRange(PlaceTimeLive.fields(ticket.placeTime, parent: summary.placeTime), start: ticket.startTime, end: ticket.endTime, startUtc: ticket.placeTime.startAtUtc, endUtc: ticket.placeTime.endAtUtc, locale: locale) ?? dateRange(ticket.startTime, ticket.endTime, .event, locale: locale),
                    closed: ticket.registrationClosed(at: now),
                    detail: nonempty(ticket.description),
                    deadline: dateRange(ticket.signupDeadline, nil, .china, locale: locale))
            },
            action: hostAction(detail, stage: stage, accountID: accountID, cancels: hostCancels && !merchant)
                ?? activityAction(detail, stage: stage, signedIn: signedIn, merchant: merchant, now: now, paymentOpen: paymentOpen),
            topicID: summary.linkedTopicID.map { String($0) },
            address: nonempty(summary.address),
            point: summary.hasValidCoordinates ? CheinMapPoint(latitude: summary.latitude, longitude: summary.longitude) : nil,
            hostMemberID: detail.people.host?.memberID.map { String($0) },
            reviews: reviews(detail.reviews, hides: hidesAuthor),
            cancelReason: detail.isCancelled ? nonempty(detail.cancelReason) : nil,
            hasOwnOrder: signedIn && detail.signUpFlag == 1,
            plays: plays(detail.associatedPlays))
    }

    /// `memberTemplateList` rows with a title; the id opens `template-detail` only when it is a positive public id.
    static func plays(_ rows: [ActivityAssociatedPlay]) -> [L11LivePlay] {
        var out: [L11LivePlay] = []
        for (index, row) in rows.enumerated() {
            guard let title = row.title else { continue }
            let minutes: Int? = row.durationMinutes.flatMap { (value: Double) -> Int? in value > 0 ? Int(value.rounded()) : nil }
            out.append(L11LivePlay(id: String(index), title: title, players: nonempty(row.playersValue), minutes: minutes,
                                   templateID: row.publicTemplateID.map { String($0) }))
        }
        return out
    }

    /// The preview rows of `api/activity/info`; a blocked person's rows stay out (by name: the row has no member id).
    static func reviews(_ reviews: ActivityReviews, hides: (String?) -> Bool) -> [L11LiveReview] {
        var out: [L11LiveReview] = []
        for (index, row) in reviews.preview.enumerated() {
            guard row.contents != nil || row.rating != nil, !hides(row.authorName) else { continue }
            out.append(L11LiveReview(id: String(index), author: row.authorName, when: row.createTime.map { String($0.prefix(10)) }, rating: row.rating, text: row.contents))
        }
        return out
    }

    /// QA-489, MP scene-play-activity-detail `isOwner`: the host never signs up to the own event. Nil for everyone else,
    /// and once the event is over. A merchant account can't cancel here: the server takes the club host only.
    static func hostAction(_ detail: ActivityDetail, stage: L11LiveStage, accountID: Int?, cancels: Bool) -> L11LiveAction? {
        guard stage != .cancelled, stage != .ended,
              ActivityHostCancelRules.isHost(hostMemberID: detail.hostMemberID, accountID: accountID) else { return nil }
        return cancels ? .hostCancel : .notice(L11LiveCopy(zh: "你主办的活动", en: "You host this event"))
    }

    static func activityStage(_ detail: ActivityDetail, now: Date) -> L11LiveStage {
        if detail.isCancelled { return .cancelled }
        if let end = PlaceTimeLive.endMoment(detail.summary.placeTime) ?? lastMoment(detail.summary.endDate ?? detail.summary.startDate), end < now { return .ended }
        if !detail.tickets.isEmpty, detail.tickets.allSatisfy(\.isSoldOut) { return .full }
        return .open
    }

    /// Tickets exist, but none can be signed up for.
    static let noneSelectable = L11LiveAction.unavailable(L11LiveCopy(zh: "暂无可报名票种", en: "No tickets available"))

    /// QA-521: `activity/info` doesn't say whether a full ticket has a waitlist, so its own status is asked, and only for a
    /// viewer who could sign up here. With places left on another ticket only a place already held goes first. A status
    /// that can't be read offers nothing: the page keeps 暂无可报名票种 and a pull asks again.
    static func waitlist(_ detail: ActivityDetail, action: L11LiveAction, now: Date, service: (any RegistrationWaitlistServing)?,
                         paymentOpen: Bool = ReleaseMoneyWriteSwitch.paymentEnabled) async -> (ticketID: Int, place: L11LiveWaitlist)? {
        guard let service, action == .signUp || action == noneSelectable else { return nil }
        var found: (ticketID: Int, place: L11LiveWaitlist)?
        for ticket in ReleaseCommerce.selectableTickets(detail.tickets, paymentOpen: paymentOpen) where ticket.isSoldOut {
            guard let scope = try? RegistrationWaitlistScope(activityID: detail.summary.id, ticketID: ticket.id),
                  let status = try? await service.status(scope) else { continue }
            switch status.entry(at: now, ticketClosed: ticket.registrationClosed(at: now)) {
            case .offered?: return (ticket.id, .offered)
            case .waiting? where found?.place != .waiting: found = (ticket.id, .waiting)
            case .join? where found == nil: found = (ticket.id, .join)
            default: break
            }
        }
        return action == noneSelectable ? found : nil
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
        let notSold = L11LiveAction.unavailable(L11LiveCopy(zh: "暂不可购票", en: "Tickets unavailable"))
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
            if merchant { return .unavailable(L11LiveCopy(zh: "商家账号不可报名", en: "Unavailable for merchant accounts")) }
            if let block = detail.signUpBlock(now: now) {
                return block == .noTicketsOpen ? .unavailable(L11LiveCopy(zh: "暂未开放票种", en: "No tickets open yet")) : noneSelectable
            }
            if paidOnly { return notSold }
            return .signUp
        }
    }

    private static func copy(_ zh: String, _ en: String) -> L11LiveCopy { L11LiveCopy(zh: zh, en: en) }

    /// The main button of an official event, from the same state machine as the old page (`OfficialEvent.detailCTA`).
    /// Only `.signUp` ever sends a request. The server sends no "full" flag: a full event is its refusal sentence.
    /// `recruitmentBlocked` is a mark for merchants (a partner is missing); players still sign up, as on the server and MP.
    static func officialAction(_ event: OfficialEvent, signedIn: Bool, merchant: Bool, canSignUp: Bool) -> L11LiveAction {
        switch event.detailCTA {
        case .offline, .ended, .settling: return .unavailable(copy("活动已结束", "Event ended"))
        case .paused: return .unavailable(copy("活动已暂停", "Event paused"))
        case .participationInvalid: return .unavailable(copy("参与资格已失效", "Entry no longer valid"))
        case .signedWaiting, .signed, .roamArrival, .themeSync, .unsupportedTasks, .waitTasks, .roamLight, .explore:
            return .unavailable(copy("已报名", "Signed up"))
        case .registrationSoon: return .unavailable(copy("报名即将开放", "Opens soon"))
        case .unavailable: return .unavailable(copy("暂不可报名", "Sign-up unavailable"))
        case .signup: break
        }
        guard signedIn else { return .signIn }
        if merchant { return .unavailable(copy("商家账号不可报名", "Unavailable for merchant accounts")) }
        guard canSignUp else { return .notice(copy("当前账号不可报名", "Unavailable for this account")) }
        return .signUp
    }

    static func official(_ event: OfficialEvent, signedIn: Bool, merchant: Bool, canSignUp: Bool, locale: Locale) -> L11LiveOfficialEvent {
        let stage: L11LiveStage
        if event.hasEndedListStatus || event.status == 4 { stage = .ended }
        else if event.paused { stage = .paused }
        else if event.status == 1 { stage = .upcoming }
        else { stage = .open }
        let notice: String? = officialNotice(event, paused: stage == .paused, locale: locale)
        return L11LiveOfficialEvent(
            id: String(event.id),
            title: event.title.trimmingCharacters(in: .whitespacesAndNewlines),
            subtitle: nonempty(event.subtitle),
            coverURL: nonempty(event.coverImage),
            stage: stage,
            city: nonempty(event.city),
            dateText: officialDates(event.activityStart, event.activityEnd, .event, locale: locale),
            participants: event.participants.flatMap { $0 >= 0 ? $0 : nil },
            story: nonempty(event.story),
            missions: event.missions.enumerated().compactMap { index, mission -> L11LiveMission? in
                guard let title = nonempty(mission.title) else { return nil }
                return L11LiveMission(id: mission.code.isEmpty ? "m\(index)" : mission.code, title: title,
                                      detail: nonempty(mission.description), done: mission.complete,
                                      kind: missionKind(mission, v2: event.isV2))
            },
            notice: notice,
            action: officialAction(event, signedIn: signedIn, merchant: merchant, canSignUp: canSignUp),
            signedUp: event.signed == true,
            next: signedIn ? officialNext(event) : nil,
            hasAttendance: event.isV2,
            category: nonempty(event.category))
    }

    /// MP official-detail `onMissionTap` (index.js:548-562) per task: arrival → the roam with this task; a bound theme →
    /// that theme (`binding.sourceRefId`, a cms_topic id); a type the server cannot verify says so. Old events: plain rows.
    static func missionKind(_ mission: OfficialMission, v2: Bool) -> L11LiveMission.Kind {
        guard v2, mission.complete != true else { return .plain }
        guard OfficialDetailMission.isSupported(mission.type) else { return .unsupported }
        if mission.canVerifyArrival == true { return .arrival(code: mission.code) }
        if mission.type == "THEME_VERIFIED_FINISH" {
            if mission.binding?.bindingType == "THEME", let topic = mission.binding?.sourceRefID { return .theme(topicID: String(topic)) }
            return .automatic
        }
        return .plain
    }

    /// MP official-detail `_cta` / `onCta` (index.js:391-416, :491-501) for a signed-up player while the event runs.
    static func officialNext(_ event: OfficialEvent) -> L11LiveOfficialNext? {
        switch event.detailCTA {
        case .roamArrival: return .roam(light: false)
        case .roamLight: return .roam(light: true)
        // 去探索 · 完成任务 of an old event: the server refuses every call (`OfficialEventServiceImpl.completeTask`), so no button.
        case .explore: return nil
        case .themeSync:
            let open = event.missions.first { mission in
                mission.type == "THEME_VERIFIED_FINISH" && mission.complete != true
                    && mission.binding?.bindingType == "THEME" && mission.binding?.sourceRefID != nil
            }
            guard let topic = open?.binding?.sourceRefID else { return nil }
            return .theme(topicID: String(topic))
        default: return nil
        }
    }

    /// MP `event-attendance` `playerView` (index.js:28-39) on the page's own words.
    static func attendance(_ snapshot: OfficialAttendanceSnapshot, contact: OfficialPlayContact?, now: Date) -> L11LiveAttendance {
        let view = OfficialAttendancePlayerView(snapshot: snapshot, contact: contact, now: now)
        var line: CheinCopy?
        if let month = view.meetMonth, let day = view.meetDay {
            line = CheinCopy(zh: "\(month)月\(day)日 \(view.meetTime) 集合", en: "Meet \(month)/\(day), \(view.meetTime)")
        }
        var point: CheinMapPoint?
        if let coordinate = OfficialAttendanceDirections.coordinate(snapshot) {
            point = CheinMapPoint(latitude: coordinate.latitude, longitude: coordinate.longitude)
        }
        var checkIn: L11LiveAttendance.CheckIn?
        if let mine = view.checkin {
            switch mine.chip {
            case .done: checkIn = .done(at: mine.doneAt)
            case .closed: checkIn = .closed
            case .opensAt(let time): checkIn = .opensAt(time)
            case .open: checkIn = .open
            }
        }
        return L11LiveAttendance(meetName: nonempty(view.meetName), meetLine: line, point: point,
                                 address: nonempty(snapshot.meetingAddress), hostName: nonempty(view.hostName),
                                 dial: nonempty(view.phone).flatMap { PhoneDialLink.url($0) }, checkIn: checkIn,
                                 bib: nonempty(snapshot.bib), codePicture: nonempty(snapshot.qrImage),
                                 hasCode: !snapshot.credential.isEmpty)
    }

    /// An attendance command's receipt: APPLIED is done, REJECTED / CANCELLED keep the server's sentence. No receipt
    /// (no answer, HTTP 5xx, or an envelope without one) stays not confirmed and the page reads again.
    static func attendanceResult(_ receipt: OfficialOrganizerReceipt?) -> L11LiveWriteResult {
        guard let receipt else { return .unconfirmed }
        switch receipt.state {
        case .applied: return .done
        case .rejected, .cancelled: return .refused(nonempty(receipt.message))
        }
    }

    // MARK: Text

    /// The status note of an official event. Paused: the server's reason on the Chinese page when it is a short
    /// Chinese sentence, else MP official-detail/index.wxml:122's 等待运营处理后恢复; the English page has our own
    /// line. A blocked recruitment: only the server's short Chinese sentence on the Chinese page, nothing on English.
    static func officialNotice(_ event: OfficialEvent, paused: Bool, locale: Locale) -> String? {
        let chinese: Bool = locale.language.languageCode?.identifier == "zh"
        if paused {
            guard chinese else { return "This event is paused for now." }
            return L11ServerSentence.usable(event.pausedReason) ?? "活动暂时暂停，等待运营处理后恢复"
        }
        guard event.recruitmentBlocked == true, chinese else { return nil }
        return L11ServerSentence.usable(event.recruitmentBlockedReason)
    }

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

    /// What a server date stands for; the caller says which.
    enum DateKind {
        /// An event's or a session's start or end: shown by `CheinZone.eventFallback` (these events carry no zone of
        /// their own): Beijing time in the China market, else the phone's zone.
        case event
        /// A sale window or a ticket's validity: a China date, shown in Beijing time.
        case china
    }

    /// The zone a value of `kind` is shown in. A day without a time of day always keeps the China day.
    static func shownZone(_ kind: DateKind, raw: String?, phone: TimeZone, market: String?) -> TimeZone {
        if kind == .china || isDay(raw) { return CheinZone.beijing }
        return CheinZone.fixed(CheinZone.place(nil, phone: phone, market: market))
    }

    /// `2026-12-27` or `2026/12/27`: a server day without a time of day.
    static func isDay(_ raw: String?) -> Bool {
        guard let text = nonempty(raw) else { return false }
        return text.range(of: #"^\d{4}[-/]\d{1,2}[-/]\d{1,2}$"#, options: .regularExpression) != nil
    }

    /// Server text, read as Beijing wall-clock time and shown in the viewer's locale in the zone of `kind`; a value
    /// that does not parse is hidden. `phone`: the phone's zone (tests pass one).
    /// The form of HTML proto/pages/ticketing-a/a-common.js:50 (`12月12日 周六 19:30 – 22:00`) and its English rule
    /// (zzz-r2-1219f.js:37, `Sat, Dec 12, 19:30`): the day once when start and end fall on the same shown day, both
    /// days when they differ; a server day without a time of day shows no time.
    static func dateRange(_ start: String?, _ end: String?, _ kind: DateKind, locale: Locale,
                          phone: TimeZone = CheinZone.player, market: String? = CheinRoutePrice.market()) -> String? {
        let from = HomeFeedDate.parse(start, sourceTimeZone: CheinZone.beijing)
        let to = HomeFeedDate.parse(end, sourceTimeZone: CheinZone.beijing)
        let english = locale.language.languageCode?.identifier == "en"
        func day(_ date: Date, _ raw: String?) -> String {
            let zone = shownZone(kind, raw: raw, phone: phone, market: market)
            var monthDay = Date.FormatStyle.dateTime.month(.abbreviated).day().locale(locale)
            monthDay.timeZone = zone
            var weekday = Date.FormatStyle.dateTime.weekday(.abbreviated).locale(locale)
            weekday.timeZone = zone
            return english ? "\(date.formatted(weekday)), \(date.formatted(monthDay))"
                : "\(date.formatted(monthDay)) \(date.formatted(weekday))"
        }
        func time(_ date: Date, _ raw: String?) -> String? {
            guard !isDay(raw) else { return nil }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = shownZone(kind, raw: raw, phone: phone, market: market)
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        }
        func full(_ date: Date, _ raw: String?) -> String {
            guard let clock = time(date, raw) else { return day(date, raw) }
            return day(date, raw) + (english ? ", " : " ") + clock
        }
        switch (from, to) {
        case let (from?, to?) where to > from:
            if day(from, start) == day(to, end), let clock = time(to, end), time(from, start) != nil {
                return full(from, start) + " – " + clock
            }
            return full(from, start) + " – " + full(to, end)
        case let (from?, _): return full(from, start)
        case let (nil, to?): return full(to, end)
        default: return nil
        }
    }

    /// An official event's dates: a moment (milliseconds) shows its day in the zone of `kind`; a text is read as in
    /// `dateRange`.
    static func officialDates(_ start: OfficialEventTime?, _ end: OfficialEventTime?, _ kind: DateKind, locale: Locale,
                              phone: TimeZone = CheinZone.player, market: String? = CheinRoutePrice.market()) -> String? {
        func text(_ value: OfficialEventTime?) -> String? {
            guard let value else { return nil }
            if let date = value.displayDate {
                var style = Date.FormatStyle.dateTime.month(.abbreviated).day().locale(locale)
                style.timeZone = shownZone(kind, raw: nil, phone: phone, market: market)
                return date.formatted(style)
            }
            if case .text(let raw) = value { return dateRange(raw, nil, kind, locale: locale, phone: phone, market: market) }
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

// MARK: - Official sign-up

/// Sign-up on the live official-event page. It only drives the existing `OfficialSignupCommandFlow` (same store, same
/// key) in the order of the old page (`OfficialEventDetailView.beginFreeSignup`): sign in, event still valid, 安全须知,
/// then the command. A kept request is never replaced; it is checked, resent or stopped first.
@MainActor @Observable final class L11OfficialSignup {
    /// Reads the event again and shows it; false when the read failed.
    typealias Refresh = @MainActor () async -> Bool

    struct Source {
        var accountID: @MainActor () -> Int?
        var isMerchant: @MainActor () -> Bool
        var service: @MainActor () -> PlayerGapService?
        var store: any OfficialSignupCommandStoring
        var askNotifications: @MainActor () async -> Void
    }

    enum Step: Equatable { case signIn, ready, busy, recovery, result, signedUp }
    enum Command { case query, retry, cancel }
    enum Note: Equatable { case safety, reread }

    let eventID: Int
    private(set) var event: OfficialEvent?
    private(set) var flow: OfficialSignupCommandFlow?
    private(set) var note: Note?
    /// From the tap until the event has been read again.
    private(set) var working = false
    /// The running command belongs to a kept request, so its card stays on screen.
    private(set) var recovering = false
    /// Count server-settled outcomes, so the haptic follows the result and never the tap.
    private(set) var appliedCount = 0
    private(set) var warningCount = 0
    /// 安全须知 is never pre-checked.
    var agreed = false
    var asksSignIn = false
    @ObservationIgnored private let source: Source
    /// The account the event was last read for; nil is a guest read.
    @ObservationIgnored private var readFor: Int?
    @ObservationIgnored private var flowAccount: Int?
    /// A guest tapped the button: continue once when sign-in closes with an account.
    @ObservationIgnored private(set) var resumes = false
    /// Changes when the player leaves the page; a continuation from an earlier visit sends nothing.
    @ObservationIgnored private var visit = 0

    init(eventID: Int, source: Source) {
        self.eventID = eventID
        self.source = source
    }

    var hasService: Bool { activeFlow != nil }

    var step: Step {
        if working { return .busy }
        if let flow = activeFlow {
            switch flow.phase {
            case .busy: return .busy
            case .unknown: return .recovery
            case .settled(let state, _): return state == .applied ? .signedUp : .result
            // The receipt arrived but the kept request could not be cleared: it is still there to check.
            case .storageError: if flow.hasPending { return .recovery }
            case .idle: break
            }
        }
        if event?.signed == true { return .signedUp }
        return source.accountID() == nil ? .signIn : .ready
    }

    /// The request could not be stored, so nothing was sent.
    var storageFailed: Bool {
        guard let flow = activeFlow, flow.phase == .storageError else { return false }
        return !flow.hasPending
    }

    var showsRecovery: Bool { step == .recovery || (recovering && step == .busy) }

    /// The notice to agree to before a request can be sent; nil when the event has none or sign-up is not open.
    var safetyTitle: String? {
        guard let event, event.signed != true, let title = event.safetyNoticeTitle else { return nil }
        let action = L11CheckoutLive.officialAction(event, signedIn: source.accountID() != nil,
                                                    merchant: source.isMerchant(), canSignUp: hasService)
        return action == .signUp || action == .signIn ? title : nil
    }

    /// The flow of the account signed in now, never the one of an account that left.
    private var activeFlow: OfficialSignupCommandFlow? {
        guard let flow, let account = source.accountID(), account == flowAccount else { return nil }
        return flow
    }

    /// Every read of the event lands here first.
    func update(_ event: OfficialEvent, account: Int?) {
        if event.safetyNoticeTitle != self.event?.safetyNoticeTitle { agreed = false }
        self.event = event
        readFor = account
        prepareFlow()
        // The event itself says 已报名 now; a rejected or stopped request still waits for 确认结果.
        if event.signed == true, let flow = activeFlow, case .settled(.applied, _) = flow.phase { flow.acknowledge() }
    }

    /// Built again from the store unless it is sending or shows a result, so it always carries the current session.
    private func prepareFlow() {
        if let flow = activeFlow {
            switch flow.phase {
            case .busy, .settled: return
            case .idle, .unknown, .storageError: break
            }
        }
        guard let account = source.accountID(), let service = source.service(), service.accountID == account else {
            flow = nil
            flowAccount = nil
            return
        }
        flowAccount = account
        flow = OfficialSignupCommandFlow(service: service, store: source.store, accountID: account, eventID: eventID)
    }

    func signUp(refresh: Refresh) async {
        guard !working else { return }
        note = nil
        guard let account = source.accountID() else {
            resumes = true
            asksSignIn = true
            return
        }
        let started = visit
        var fresh = false
        working = true
        // The page still shows what a guest (or another account) read: whether this account may sign up is not known yet.
        if readFor != account {
            let read = await refresh()
            guard started == visit else { working = false; return }
            guard read, readFor == account, source.accountID() == account else {
                working = false
                warn(.reread)
                return
            }
            fresh = true
        }
        prepareFlow()
        guard let event, let flow = activeFlow,
              L11CheckoutLive.officialAction(event, signedIn: true, merchant: source.isMerchant(), canSignUp: true) == .signUp else {
            // Something changed since the page was read: read it again, so the page says what.
            var shown = fresh
            if !shown { shown = await refresh() }
            working = false
            if !shown { warn(.reread) }
            return
        }
        // A kept request, or a result not confirmed yet, is on screen now and always comes first.
        guard canStart(flow) else { working = false; return }
        if event.safetyNoticeTitle != nil, !agreed {
            working = false
            warn(.safety)
            return
        }
        await finish(await flow.start(), refresh: refresh)
    }

    /// Query, resend or stop the kept request. Its id never changes.
    func recover(_ command: Command, refresh: Refresh) async {
        guard !working else { return }
        note = nil
        prepareFlow()
        guard let flow = activeFlow else { return }
        working = true
        recovering = true
        let state: OfficialSignupReceipt.State?
        switch command {
        case .query: state = await flow.query()
        case .retry: state = await flow.retry()
        case .cancel: state = await flow.cancel()
        }
        await finish(state, refresh: refresh)
    }

    func confirmResult() { activeFlow?.acknowledge() }

    /// The sign-in sheet closed. Without an account the tap is forgotten.
    func signInClosed(refresh: Refresh) async {
        guard resumes else { return }
        resumes = false
        guard source.accountID() != nil else { return }
        await signUp(refresh: refresh)
    }

    /// The page went away: nothing the player started here continues later, except a request already sent.
    func leave() {
        visit += 1
        resumes = false
        asksSignIn = false
        agreed = false
        note = nil
    }

    private func finish(_ state: OfficialSignupReceipt.State?, refresh: Refresh) async {
        if state == .applied { appliedCount += 1 }
        if state == .rejected { warningCount += 1 }
        if state != nil { _ = await refresh() }
        working = false
        recovering = false
        // Same place as the old page: right after a confirmed sign-up, and only while iOS has not asked yet.
        if state == .applied { await source.askNotifications() }
    }

    private func canStart(_ flow: OfficialSignupCommandFlow) -> Bool {
        switch flow.phase {
        case .idle, .storageError: return !flow.hasPending
        case .busy, .unknown, .settled: return false
        }
    }

    private func warn(_ note: Note) {
        self.note = note
        warningCount += 1
    }
}

/// The kept request (查询 / 重试 / 终止) or the result to confirm. It also hosts sign-in, because it stays on the page
/// whatever the button shows.
private struct L11OfficialSignupRecovery: View {
    @ObservedObject var session: AppSession
    @Bindable var model: L11OfficialSignup
    let refresh: L11OfficialSignup.Refresh
    @Environment(\.locale) private var locale
    @Environment(\.cheinLang) private var lang
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.showsRecovery {
                kept
            } else if model.step == .result {
                result
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cheinHaptic(.success, trigger: model.appliedCount)
        .cheinHaptic(.warning, trigger: model.warningCount)
        .onChange(of: model.step) { _, step in announce(step) }
        .onChange(of: session.account?.id) { _, _ in
            // Signed in from this page: the continuation reads the event itself.
            guard !model.resumes else { return }
            Task { _ = await refresh() }
        }
        .onDisappear { model.leave() }
        .cySheet(isPresented: $model.asksSignIn, onDismiss: {
            Task { await model.signInClosed(refresh: refresh) }
        }) {
            LoginView(intent: .player).environmentObject(session)
        }
    }

    private func words(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    @ViewBuilder private var kept: some View {
        // The server's sentence on the Chinese page only, as `L11ServerSentence` allows it; the title says the rest.
        let sentence: String? = lang == .en ? nil : L11ServerSentence.usable(model.flow?.failureMessage)
        let message: String = sentence ?? ""
        CheinPaperSection(words("报名结果待确认", "Sign-up result pending"))
        CheinPaperList {
            if !message.isEmpty {
                CheinPaperRow(message, chevron: false) { CheinPaperLeadIcon("exclamationmark.triangle", tint: CheinPaper.warn) }
                    .accessibilityIdentifier("gap.signup.serverMessage")
            }
            CheinPaperRow(appLocalized("playerGap.signup.queryOriginal", locale: locale), chevron: false,
                          separator: message.isEmpty ? nil : 70, titleWeight: .semibold, action: { run(.query) }) {
                CheinPaperLeadIcon("magnifyingglass")
            }
            .accessibilityIdentifier("gap.signup.query")
            CheinPaperRow(appLocalized("playerGap.signup.retryOriginal", locale: locale), chevron: false, separator: 70,
                          titleWeight: .semibold, action: { run(.retry) }) {
                CheinPaperLeadIcon("arrow.clockwise")
            }
            .accessibilityIdentifier("gap.signup.retry")
            CheinPaperRow(copied ? words("编号已复制", "Reference number copied")
                              : appLocalized("playerGap.signup.copyRequest", locale: locale),
                          chevron: false, separator: 70, titleWeight: .semibold, action: copyRequestID) {
                CheinPaperLeadIcon(copied ? "checkmark" : "doc.on.doc")
            }
            .accessibilityIdentifier("gap.signup.copyRequest")
            CheinPaperRow(appLocalized("playerGap.signup.stopOriginal", locale: locale), chevron: false, separator: 70,
                          titleWeight: .semibold, action: { run(.cancel) }) {
                CheinPaperLeadIcon("stop.circle", tint: CheinPaper.danger)
            }
            .accessibilityIdentifier("gap.signup.cancel")
        }
        .disabled(model.step == .busy)
    }

    @ViewBuilder private var result: some View {
        CheinPaperList {
            CheinPaperRow(resultTitle, subtitle: model.flow?.safetyBlocked == true
                              ? appLocalized("playerGap.signup.safetyBlocked", locale: locale) : nil,
                          chevron: false, titleWeight: .semibold) {
                CheinPaperLeadIcon("exclamationmark.triangle", tint: CheinPaper.warn)
            }
            .accessibilityIdentifier("gap.signup.result")
            CheinPaperRow(appLocalized("playerGap.signup.acknowledge", locale: locale), chevron: false, separator: 70,
                          titleWeight: .semibold, action: { model.confirmResult() }) {
                CheinPaperLeadIcon("checkmark")
            }
            .accessibilityIdentifier("gap.signup.acknowledge")
        }
        .padding(.top, 22)
    }

    /// The server's own sentence for a refusal.
    private var resultTitle: String {
        if case .settled(.cancelled, _)? = model.flow?.phase { return appLocalized("playerGap.signup.cancelled", locale: locale) }
        if lang != .en, case .settled(_, let message)? = model.flow?.phase, let sentence = L11ServerSentence.usable(message) {
            return sentence
        }
        return appLocalized("playerGap.signup.rejected", locale: locale)
    }

    private func run(_ command: L11OfficialSignup.Command) {
        copied = false
        Task { await model.recover(command, refresh: refresh) }
    }

    private func copyRequestID() {
        guard let id = model.flow?.requestID else { return }
        UIPasteboard.general.setItems([["public.utf8-plain-text": id]],
                                      options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
        copied = true
    }

    /// VoiceOver hears each change; the button it stands on only changes its label.
    private func announce(_ step: L11OfficialSignup.Step) {
        let text: String
        switch step {
        case .busy: text = L11OfficialSignupButton.busyText(model, locale: locale)
        case .recovery: text = words("报名结果待确认", "Sign-up result pending")
        case .result: text = resultTitle
        case .signedUp: text = words("已报名", "Signed up")
        case .signIn, .ready: return
        }
        AccessibilityNotification.Announcement(text).post()
    }
}

/// 安全须知: the player agrees here before the request is sent.
private struct L11OfficialSignupSafety: View {
    @ObservedObject var session: AppSession
    @Bindable var model: L11OfficialSignup

    var body: some View {
        if let title = model.safetyTitle {
            CheinPaperList {
                Toggle(isOn: $model.agreed) {
                    Text("official.safetyNotice.agree \(title)")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .toggleStyle(.cheinSwitchOnly) // a consent: the switch alone toggles it
                .disabled(model.step == .busy)
                .padding(16)
                .accessibilityIdentifier("officialAction." + "safetyNotice.consent")
            }
            .padding(.top, 22)
        }
    }
}

/// The page's one primary button.
private struct L11OfficialSignupButton: View {
    @ObservedObject var session: AppSession
    let model: L11OfficialSignup
    let refresh: L11OfficialSignup.Refresh
    @Environment(\.locale) private var locale
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        let step = model.step
        VStack(spacing: 8) {
            if let noteText {
                Text(verbatim: noteText)
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("activity." + "signup.note")
            }
            Button {
                taps += 1
                tap(step)
            } label: {
                HStack(spacing: 8) {
                    if step == .busy {
                        ProgressView().tint(CheinPaper.onPrimary).accessibilityHidden(true)
                    }
                    Text(verbatim: title(step))
                        .lineLimit(nil)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 8)
            }
            .buttonStyle(CheinDockButtonStyle(.primary))
            .disabled(step == .busy || step == .signedUp)
            .compositingGroup()
            .opacity(step == .signedUp ? CheinButton.disabledOpacity : 1)
            .cheinHaptic(.medium, trigger: taps)
            .accessibilityIdentifier(identifier(step))
        }
        .onChange(of: noteText) { _, text in
            if let text { AccessibilityNotification.Announcement(text).post() }
        }
    }

    private func words(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    static func busyText(_ model: L11OfficialSignup, locale: Locale) -> String {
        model.recovering ? appLocalized("officialAction.working", locale: locale) : appLocalized("playerGap.signup.busy", locale: locale)
    }

    private var noteText: String? {
        switch model.note {
        case .safety?: return appLocalized("official.safetyNotice.required", locale: locale)
        case .reread?: return words("活动更新失败，请重试", "Update failed. Try again.")
        case nil: return model.storageFailed ? appLocalized("playerGap.signup.storageError", locale: locale) : nil
        }
    }

    private func title(_ step: L11OfficialSignup.Step) -> String {
        switch step {
        case .signIn: return words("登录后报名", "Sign in to sign up")
        case .ready: return words("报名", "Sign up")
        case .busy: return Self.busyText(model, locale: locale)
        case .recovery: return appLocalized("playerGap.signup.queryOriginal", locale: locale)
        case .result: return appLocalized("playerGap.signup.acknowledge", locale: locale)
        case .signedUp: return words("已报名", "Signed up")
        }
    }

    private func identifier(_ step: L11OfficialSignup.Step) -> String {
        switch step {
        case .signIn: return "activity." + "signin"
        case .busy: return "gap.signup.busy"
        default: return "activity." + "signup"
        }
    }

    private func tap(_ step: L11OfficialSignup.Step) {
        switch step {
        case .signIn, .ready: Task { await model.signUp(refresh: refresh) }
        case .recovery: Task { await model.recover(.query, refresh: refresh) }
        case .result: model.confirmResult()
        case .busy, .signedUp: break
        }
    }
}
