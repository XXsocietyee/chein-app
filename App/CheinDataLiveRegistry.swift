import CheinDesign
import CheinRoute
import Foundation
import L11Checkout

/// Registers every lane's live data provider for a signed-in session (12-17 data wave).
/// Pages resolve these through `CheinData`; with nothing registered (guest) they show the prototype fixtures.
@MainActor enum CheinDataLiveRegistry {
    private static weak var current: AppSession?
    static var isSignedIn: Bool { current?.account != nil }

    /// Idempotent per session: SwiftUI re-creates the root view often; providers keep their caches.
    static func register(_ session: AppSession) {
        guard current !== session || !CheinData.isLive else { return }
        current = session
        CheinData.reset()
        CheinAgeGateLive.install()
        // QA-414: the support sheets offer what this player can use: China the phone, US the e-mail once set; no chat yet.
        CheinSupportLine.source = { [weak session] in
            CheinDataLiveRegistry.supportContact(market: UserMarketMemory.legalDocumentMarket(deployment: session?.operationalMarket))
        }
        L01FrameLiveRegistration.register(session)
        L02DiscoverLiveRegistration.register(session)
        L02DiscoverSocialLiveRegistration.register(session)
        L03RoamLiveLiveRegistration.register(session)
        L04PassportLiveRegistration.register(session)
        L05JourneyLiveRegistration.register(session)
        L06MessagesLiveRegistration.register(session)
        L08ClubsLiveRegistration.register(session)
        L09ClubOfficeLiveRegistration.register(session)
        L10TeamsLiveRegistration.register(session)
        let clubLoopFlags = ClubLoopFlags(session: session)
        L08ClubLoopLiveRegistration.register(session, flags: clubLoopFlags)
        L10PickupLiveRegistration.register(session, flags: clubLoopFlags)
        L11CheckoutLiveRegistration.register(session)
        L11OfficialOpsLiveRegistration.register(session) // 官方活动邀约 / 我发布的
        L12PassesLiveRegistration.register(session)
        L13OrdersLiveRegistration.register(session)
        L14WalletLiveRegistration.register(session)
        L15AccountProfileLiveRegistration.register(session)
        L15SettingsLiveRegistration.register(session)
        SignedInDevicesLiveRegistration.register(session)
        SupportRequestsLiveRegistration.register(session) // st-support: 客服记录
        L15LoginPasswordLive.register(session) // 设置 → 登录密码
        PrivacyYourDataLiveRegistration.register(session)
        L16GrowthLiveRegistration.register(session)
        L17TopicsLiveRegistration.register(session)
        CheinUsageLiveRegistration.register(session)
        L18PublishLiveRegistration.register(session)
        L20PlayLiveRegistration.register(session)
        CheinSafetyLiveRegistration.register(session)
        CheinCommunityLiveRegistration.register(session)
        L19FinishLiveRegistration.register(session)
        L19GameReportLiveRegistration.register(session) // G6
        L19CityPlayLiveRegistration.register(session)
        L19CityPetLiveRegistration.register(session)
        #if DEBUG
        // `--fixture-world`: fixture data sources for the non-game domains replace the live ones (handoff/fixtures).
        CheinDataFixtureWorldRegistration.install()
        #endif
    }

    /// What the support sheets may offer a player of `market`. No support conversation exists in the app yet.
    static func supportContact(market: RegionalMarket?, address: String = SettingsSourceContact.usSupportEmail) -> CheinSupportContact {
        CheinSupportContact(
            phone: SettingsSourceContact.phone(market: market) != nil,
            email: SettingsSourceContact.email(market: market, address: address),
            chat: false
        )
    }

    static func clear() {
        current = nil
        CheinSupportLine.source = nil
        CheinData.reset()
        CheinBlocked.shared.replace([])
        L19CityPlayLiveRegistration.clear()
    }
}

// MARK: - L11 官方活动邀约 / 我发布的 (ui-3 allin5 officialhost)
//
// The native official-ops pages over the calls the old screens use (`App/OfficialPrivateViews.swift`): reads through
// `session.officialEventReader`, inbox replies through `session.officialActionCoordinator` (its durable lock per party
// keeps one tap to one request). Kept here because the only `CheinDataL11*` file belongs to the event pages.

@MainActor
enum L11OfficialOpsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L11OfficialOpsData.self, L11OfficialOpsLive(session: session))
    }
}

@MainActor
final class L11OfficialOpsLive: L11OfficialOpsData {
    private weak var session: AppSession?
    /// The decoded rows of the last inbox read: a reply is built from the server row the page showed.
    private var rows: [Int: OfficialPartyInvite] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    /// `GET api/official/v2/party-inbox` (MP pages/activity/official-inbox/index.js:62).
    func invites() async -> L11OpsRead<[L11OpsInvite]> {
        guard let session, session.account != nil else { return .signedOut }
        do {
            let found = try await session.officialEventReader.partyInbox()
            rows = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            return .loaded(found.map(Self.invite))
        } catch {
            return Self.readFailure(error)
        }
    }

    /// MP official-inbox `_submitAction`: the row's own party id and type, the fixed audit reason
    /// (`OfficialActionCommand.sourceInboxResponse`). The coordinator reads the inbox before and after the send.
    func respond(_ invite: L11OpsInvite, _ action: L11OpsResponse) async -> L11OpsWrite {
        guard let session, session.account != nil else { return .signedOut }
        guard let row = rows[invite.id], let coordinator = session.officialActionCoordinator else { return .notSent }
        let response = Self.response(action)
        guard OfficialInboxPresentation.actions(for: row).contains(response),
              !OfficialInboxPresentation.requiresOrganizerTransfer(row, action: response) else { return .refused(nil) }
        do {
            let review = try await coordinator.prepare(.sourceInboxResponse(to: row, action: response))
            _ = try await coordinator.confirm(review)
            return .done
        } catch {
            return Self.replyFailure(error, state: coordinator.state, signedIn: self.session?.account != nil)
        }
    }

    /// `GET api/official/my-published` (MP pages/activity/official-mine/index.js:203).
    func published() async -> L11OpsRead<L11OpsPublished> {
        guard let session, session.account != nil else { return .signedOut }
        do {
            return .loaded(Self.published(try await session.officialEventReader.myPublished()))
        } catch {
            return Self.readFailure(error)
        }
    }

    /// `GET api/official/broadcast/{id}/stats` (MP official-mine `openBroadcastStats`); no sentence is a failed read.
    func noticeReach(id: Int) async -> L11OpsRead<L11LiveCopy> {
        guard let session, session.account != nil else { return .signedOut }
        do {
            let stats = try await session.officialEventReader.broadcastStats(id: id)
            guard let zh = stats.presentedSummaryLine(locale: Locale(identifier: "zh-Hans")),
                  let en = stats.presentedSummaryLine(locale: Locale(identifier: "en")) else { return .failed(nil) }
            return .loaded(L11LiveCopy(zh: zh, en: en))
        } catch {
            return Self.readFailure(error)
        }
    }

    /// MP official-mine `_decoEvent` / `_decoBc`: 未命名官方活动, 未命名官方通知, `—` for a missing city, mode or audience.
    nonisolated static func published(_ value: OfficialPublished) -> L11OpsPublished {
        let events = value.events.filter { $0.id > 0 }.map { event -> L11OpsPublished.Event in
            let category = OfficialPublishedPresentation.categorySuffix(event.category) ?? ""
            let city = nonBlank(event.city) ?? "—"
            return L11OpsPublished.Event(id: event.id, title: nonBlank(event.title) ?? "未命名官方活动",
                                         meta: L11LiveCopy(zh: city + category, en: city + category),
                                         status: ownerStatus(event.status))
        }
        let notices = value.broadcasts.filter { $0.id > 0 }.map { item -> L11OpsPublished.Notice in
            let reached = item.reach ?? 0
            return L11OpsPublished.Notice(id: item.id, title: nonBlank(item.title) ?? "未命名官方通知", line: noticeLine(item.facts),
                                          status: noticeStatus(item.facts?.status), sent: item.facts?.status == .sent,
                                          reach: L11LiveCopy(zh: "站内触达 \(reached) 人", en: "In-app reach \(reached)"))
        }
        return L11OpsPublished(events: events, notices: notices)
    }

    /// `activityStatusText(status, 'owner')`, the words of `OfficialPublishedPresentation.ownerStatusKey`.
    nonisolated static func ownerStatus(_ status: Int?) -> L11LiveCopy {
        switch status {
        case 0?: return L11LiveCopy(zh: "草稿", en: "Draft")
        case 1?: return L11LiveCopy(zh: "待发布", en: "Pending release")
        case 2?: return L11LiveCopy(zh: "报名中", en: "Registration open")
        case 3?: return L11LiveCopy(zh: "进行中", en: "In progress")
        case 4?: return L11LiveCopy(zh: "结算中", en: "Settling")
        case 5?, 6?: return L11LiveCopy(zh: "已结束", en: "Ended")
        case 9?: return L11LiveCopy(zh: "已下线", en: "Taken offline")
        default: return L11LiveCopy(zh: "状态待确认", en: "Status to be confirmed")
        }
    }

    /// MP `BC_ST`.
    nonisolated static func noticeStatus(_ status: OfficialPublishedBroadcastFacts.Status?) -> L11LiveCopy {
        switch status {
        case .draft?: return L11LiveCopy(zh: "草稿", en: "Draft")
        case .pending?: return L11LiveCopy(zh: "待发", en: "Scheduled")
        case .sent?: return L11LiveCopy(zh: "已发", en: "Sent")
        case .withdrawn?: return L11LiveCopy(zh: "已撤", en: "Withdrawn")
        case .unknown?, nil: return L11LiveCopy(zh: "状态待确认", en: "Status to be confirmed")
        }
    }

    /// MP `{{_mode}} · 发给 {{_aud}} · {{_city}}`.
    nonisolated static func noticeLine(_ facts: OfficialPublishedBroadcastFacts?) -> L11LiveCopy {
        let zhNames: [OfficialAudience: String] = [.player: "玩家", .club: "俱乐部", .merchant: "商家"]
        let enNames: [OfficialAudience: String] = [.player: "players", .club: "clubs", .merchant: "merchants"]
        let audience = facts?.audience
        let zhAudience = audience.map { $0.compactMap { zhNames[$0] }.joined(separator: " / ") } ?? "—"
        let enAudience = audience.map { $0.compactMap { enNames[$0] }.joined(separator: " / ") } ?? "—"
        let city = facts?.city ?? "—"
        let zhMode: String
        let enMode: String
        switch facts?.mode {
        case .together?: zhMode = "一起发"; enMode = "One message"
        case .separate?: zhMode = "分开发"; enMode = "Per audience"
        case .unknown?, nil: zhMode = "—"; enMode = "—"
        }
        return L11LiveCopy(zh: zhMode + " · 发给 " + zhAudience + " · " + city, en: enMode + " · to " + enAudience + " · " + city)
    }

    nonisolated static func readFailure<Value: Sendable>(_ error: Error) -> L11OpsRead<Value> {
        if error as? APIError == .unauthorized { return .signedOut }
        switch error as? OfficialReadFailure {
        case .noPublisherPermission?, .forbidden?: return .noAccess
        case .explained(_, let note)?: return .failed(note)
        default: return .failed(nil)
        }
    }

    /// The coordinator's outcome as the page's: a refusal keeps its sentence; a request that left without a proving answer
    /// (state `.unknown`) or an earlier reply still locked is not confirmed; a failure before the send sent nothing.
    nonisolated static func replyFailure(_ error: Error, state: OfficialActionState, signedIn: Bool) -> L11OpsWrite {
        guard signedIn else { return .signedOut }
        if let failure = error as? OfficialActionFailure {
            switch failure {
            case .rejected(_, let message): return .refused(message)
            case .locked: return .unconfirmed
            case .disabled, .forbidden, .invalid: return .refused(nil)
            case .unknown, .busy, .stale, .storage: break
            }
        }
        if state == .unknown { return .unconfirmed }
        if error as? APIError == .unauthorized { return .signedOut }
        return .notSent
    }

    nonisolated static func response(_ action: L11OpsResponse) -> OfficialResponseAction {
        switch action {
        case .accept: return .accept
        case .decline: return .decline
        case .withdraw: return .withdraw
        }
    }

    /// MP official-inbox `fetch` row mapping (ROLE, STATUS, TARGET_LABEL); unknown values stay unknown.
    nonisolated static func invite(_ row: OfficialPartyInvite) -> L11OpsInvite {
        let role: L11OpsInvite.Role
        switch row.role {
        case "ORGANIZER": role = .organizer
        case "CO_ORGANIZER": role = .coOrganizer
        case "FULFILLMENT_MERCHANT": role = .fulfillmentMerchant
        case "FULFILLMENT_CLUB": role = .fulfillmentClub
        case "SPONSOR": role = .sponsor
        case "PROMOTION_PARTNER": role = .promotion
        default: role = .unknown
        }
        let status: L11OpsInvite.Status
        switch row.status {
        case "INVITED": status = .invited
        case "ACCEPTED": status = .accepted
        case "ACTIVE": status = .active
        default: status = .unknown
        }
        let scope: L11OpsInvite.Scope
        switch row.targetType {
        case nil, "EVENT"?: scope = .event
        case "NODE"?: scope = .node
        case "ROUTE"?: scope = .route
        case "CHAPTER"?: scope = .chapter
        default: scope = .other
        }
        let actions: [L11OpsResponse] = OfficialInboxPresentation.actions(for: row)
            .filter { !OfficialInboxPresentation.requiresOrganizerTransfer(row, action: $0) }
            .map { action -> L11OpsResponse in
                switch action {
                case .accept: return .accept
                case .decline: return .decline
                case .withdraw: return .withdraw
                }
            }
        return L11OpsInvite(id: row.id, eventTitle: nonBlank(row.eventTitle), city: nonBlank(row.city), role: role,
                            status: status, scope: scope, window: window(row.windowFacts?.window ?? .unbounded),
                            capacity: row.capacity, summary: nonBlank(row.responsibilitySummary), paused: row.isPaused,
                            actions: actions, transferNotice: OfficialInboxPresentation.showsOrganizerTransferNotice(row))
    }

    nonisolated static func nonBlank(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// MP `timeRange` for the Chinese page (`OfficialServiceWindow.sourceText`); the same bounds in English.
    nonisolated static func window(_ window: OfficialServiceWindow) -> L11LiveCopy {
        guard case .range(let start, let end) = window else {
            return L11LiveCopy(zh: window.sourceText, en: "No service window")
        }
        return L11LiveCopy(zh: window.sourceText, en: englishBound(start) + " — " + englishBound(end))
    }

    nonisolated static func englishBound(_ bound: OfficialServiceWindow.Bound) -> String {
        switch bound {
        case .open:
            return "Open"
        case .text(let raw):
            return raw
        case .time(let month, let day, let hour, let minute):
            let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            let name = (1...12).contains(month) ? names[month - 1] : String(month)
            return "\(name) \(day) " + String(format: "%02d:%02d", hour, minute)
        }
    }
}
