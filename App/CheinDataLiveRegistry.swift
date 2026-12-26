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
        CheinData.register(L11OrganizerData.self, L11OrganizerLive(session: session))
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
            let started = Date()
            let found = try await session.officialEventReader.partyInbox()
            rows = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            // A reply without a proving answer ends when this read shows the party settled, or unchanged 120 s on.
            session.officialActionCoordinator?.settleParties(found, readStartedAt: started)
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

    /// official-detail 榜单 · 奖励 · 全城点亮: the same public read the page opens with (`officialEventReader.detail`), so a
    /// guest sees the board too. Any failure draws nothing; the page's own read already shows its error state.
    func standings(eventID: String) async -> L11OfficialStandings? {
        guard let session, let number = Int(eventID), number > 0, String(number) == eventID else { return nil }
        guard let event = try? await session.officialEventReader.detail(id: number), event.id == number else { return nil }
        let value = Self.standings(event)
        return value.isEmpty ? nil : value
    }

    /// Core's decoded `leaderboard`, `rewardJson` and `collective` (Core/OfficialEventContracts.swift), unchanged.
    nonisolated static func standings(_ event: OfficialEvent) -> L11OfficialStandings {
        var board: L11OfficialStandings.Board?
        if let found = event.leaderboard {
            let rows = found.rows.map { row -> L11OfficialStandings.Rank in
                // Core puts 城瘾玩家 in for a missing name; the page words it per language.
                let name: String? = row.displayName == "城瘾玩家" ? nil : row.displayName
                return L11OfficialStandings.Rank(id: row.id, rank: row.rank, name: name, score: row.scoreText)
            }
            board = L11OfficialStandings.Board(rows: rows, myRank: found.myRank, isFinal: found.isFinal)
        }
        var collective: L11OfficialStandings.Collective?
        var goalOn = false
        if let found = event.collective, found.enabled {
            goalOn = (found.threshold ?? 0) > 0
            collective = L11OfficialStandings.Collective(percent: found.percent, current: found.current, threshold: found.threshold,
                                                         hasReward: event.hasCollectiveReward)
        }
        let rewards = event.rewards.map { reward -> L11OfficialStandings.Reward in
            switch reward {
            case .badge: return .badge
            case .coupon: return .coupon
            case .experience(let amount): return .experience(amount)
            case .collectiveCoupon: return .collective(goalOn: goalOn)
            }
        }
        return L11OfficialStandings(board: board, rewards: rewards, collective: collective)
    }

    /// MP official-mine `_decoEvent` / `_decoBc`: 未命名官方活动, 未命名官方通知, `—` for a missing city, mode or audience.
    nonisolated static func published(_ value: OfficialPublished) -> L11OpsPublished {
        let events = value.events.filter { $0.id > 0 }.map { event -> L11OpsPublished.Event in
            let category = OfficialPublishedPresentation.categorySuffix(event.category) ?? ""
            let city = nonBlank(event.city) ?? "—"
            return L11OpsPublished.Event(id: event.id, title: nonBlank(event.title) ?? "未命名官方活动",
                                         meta: L11LiveCopy(zh: city + category, en: city + category),
                                         status: ownerStatus(event.status), console: event.isV2)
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

// MARK: - L11 主办控制台 (ui-3 allin7 organizer)
//
// The native console over the old console's own model (`OfficialOrganizerConsoleModel`, App/OfficialOrganizerConsoleView.swift):
// publish-check and the event state through `coordinator.organizer`, every command with a request id saved before it is
// sent (one per account and event), and only the server's receipt says what happened. Attendance goes through
// `OfficialAttendanceService` as the MP's event-attendance component (organizer) sends it.

@MainActor
final class L11OrganizerLive: L11OrganizerData {
    private weak var session: AppSession?
    /// One console model per event, made for the account that opened it.
    private var models: [Int: (account: Int, model: OfficialOrganizerConsoleModel)] = [:]
    /// An attendance command without a proving answer: sent again only with the same id and the same input.
    private var openAttendance: [String: (requestID: String, fields: [String: String])] = [:]
    private var attendanceBusy: Set<String> = []
    /// What was typed for an unconfirmed `attendance-config`, by the slot of `openAttendance`.
    private var openSaves: [String: L11OrganizerOpenSave] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    private func model(_ eventID: Int) -> OfficialOrganizerConsoleModel? {
        guard eventID > 0, let session, let account = session.account?.id,
              let access = session.officialActionCoordinator?.organizer else { return nil }
        if let kept = models[eventID], kept.account == account { return kept.model }
        let made = OfficialOrganizerConsoleModel(eventID: eventID, access: access)
        models[eventID] = (account, made)
        return made
    }

    func load(eventID: Int) async -> L11OrganizerLoad {
        guard session?.account != nil else { return .signedOut }
        guard let model = model(eventID) else { return .failed(accountChanged: false) }
        await model.load()
        return Self.load(model)
    }

    func canOrganize(eventID: Int) async -> Bool {
        guard eventID > 0, let session, session.account != nil,
              let access = session.officialActionCoordinator?.organizer else { return false }
        guard case .allowed(_)? = try? await access.publishCheck(eventID: eventID) else { return false }
        return true
    }

    func command(eventID: Int, _ action: L11OrganizerAction, picks: [String: String], extras: [String: String],
                 resumeNote: String) async -> L11OrganizerResult {
        guard session?.account != nil else { return .signedOut }
        guard let model = model(eventID), let wanted = OfficialOrganizerAction(rawValue: action.rawValue) else { return .notSent }
        for field in OfficialOrganizerRules.pauseFields {
            model.pause[field] = OfficialOrganizerPauseEntry(preset: picks[field] ?? "", extra: extras[field] ?? "")
        }
        model.resumeReason = resumeNote
        // `canStart`: the console is ready, no request is open or running, and the state allows the action.
        guard model.canStart(wanted), model.validate(wanted) else { return .notSent }
        await model.start(wanted)
        return Self.result(model)
    }

    func recover(eventID: Int, _ mode: L11OrganizerRecovery) async -> L11OrganizerResult {
        guard session?.account != nil else { return .signedOut }
        guard let model = model(eventID), model.hasPendingIntent, !model.busy else { return .notSent }
        model.outcome = nil
        switch mode {
        case .query: await model.send(.query)
        case .retry: await model.send(.submit)
        case .cancel: await model.send(.cancel)
        }
        return Self.result(model)
    }

    // MARK: Attendance (MP event-attendance, organizer)

    private var attendanceService: OfficialAttendanceService? {
        guard let session, session.account != nil, let api = session.regionalConfiguration?.apiConfiguration else { return nil }
        return OfficialAttendanceService(configuration: api, transport: session.compositionTransport)
    }

    func attendance(eventID: Int) async -> L11OpsRead<L11OrganizerAttendance> {
        guard let session, session.account != nil else { return .signedOut }
        guard eventID > 0, let service = attendanceService else { return .failed(nil) }
        do {
            let snapshot = try await service.fetchAttendance(eventID: eventID, organizer: true, token: session.token)
            return .loaded(Self.attendance(snapshot))
        } catch OfficialOrganizerFailure.unauthorized {
            return session.account == nil ? .signedOut : .noAccess
        } catch {
            return .failed(nil)
        }
    }

    func saveAttendance(eventID: Int, fields: [String: String], publicConfirmed: Bool, configVersion: Int?) async -> L11OrganizerResult {
        let key = "config"
        let slot = openKey(eventID, key)
        let typed = L11OrganizerOpenSave(fields: fields, publicConfirmed: publicConfirmed)
        let body: [String: String]
        if let open = openAttendance[slot] {
            // Only the same input goes out under the open request; another one is never answered with its result.
            guard Self.maySend(typed, open: openSaves[slot]) else { return .unconfirmed }
            body = open.fields
        } else {
            guard let made = Self.configBody(fields, publicConfirmed: publicConfirmed, configVersion: configVersion) else { return .notSent }
            body = made
            openSaves[slot] = typed
        }
        let result = await attendanceCommand(eventID, key: key, action: .attendanceConfig, body: body)
        if openAttendance[slot] == nil { openSaves[slot] = nil }
        return result
    }

    func openSave(eventID: Int) -> L11OrganizerOpenSave? {
        let slot = openKey(eventID, "config")
        return openAttendance[slot] == nil ? nil : openSaves[slot]
    }

    /// While a save is open only its own input may be sent again.
    static func maySend(_ typed: L11OrganizerOpenSave, open: L11OrganizerOpenSave?) -> Bool {
        guard let open else { return true }
        return open == typed
    }

    func verify(eventID: Int, code: String) async -> L11OrganizerResult {
        let text = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard L11OrganizerRule.isFullCode(text) else { return .notSent }
        return await attendanceCommand(eventID, key: "verify:" + text, action: .attendanceVerify, body: ["credentialCode": text])
    }

    private func openKey(_ eventID: Int, _ key: String) -> String {
        "\(session?.account?.id ?? 0):\(eventID):\(key)"
    }

    /// One tap, one request: a running command blocks a second; an unconfirmed one is sent again with its own id and input,
    /// which the server answers with the stored receipt (TeamEventCommandService `locked` / `view`).
    private func attendanceCommand(_ eventID: Int, key: String, action: OfficialAttendanceAction,
                                   body: [String: String]) async -> L11OrganizerResult {
        guard let session, session.account != nil else { return .signedOut }
        guard eventID > 0, let service = attendanceService else { return .notSent }
        let slot = openKey(eventID, key)
        guard !attendanceBusy.contains(slot) else { return .notSent }
        let open: (requestID: String, fields: [String: String]) = openAttendance[slot]
            ?? (requestID: OfficialOrganizerCommand.newRequestID(), fields: body)
        openAttendance[slot] = open
        attendanceBusy.insert(slot)
        defer { attendanceBusy.remove(slot) }
        do {
            let receipt = try await service.sendCommand(eventID: eventID, action: action, fields: open.fields,
                                                        token: session.token, requestId: open.requestID)
            guard let receipt else { return .unconfirmed }
            openAttendance[slot] = nil
            switch receipt.state {
            case .applied: return .applied(Self.nonBlank(receipt.message), seen: true)
            case .rejected: return .refused(Self.nonBlank(receipt.message))
            case .cancelled: return .cancelled
            }
        } catch let refusal as OfficialAttendanceCommandRefusal {
            // Refused before the server registered it: nothing ran, the next save is a new request.
            openAttendance[slot] = nil
            return .refused(refusal.message)
        } catch OfficialOrganizerFailure.unauthorized {
            return .signedOut
        } catch OfficialOrganizerFailure.invalid {
            openAttendance[slot] = nil
            return .notSent
        } catch {
            return .unconfirmed
        }
    }

    // MARK: Mapping (pure, unit-tested)

    static func load(_ model: OfficialOrganizerConsoleModel) -> L11OrganizerLoad {
        switch model.phase {
        case .signedOut: return .signedOut
        case .denied(let message): return .denied(message)
        case .loading, .error: return .failed(accountChanged: model.accountChanged)
        case .ready:
            if model.staleSnapshotNotice {
                // A later read failed: the page keeps what it shows and says so.
                model.staleSnapshotNotice = false
                return .failed(accountChanged: false)
            }
            return .loaded(console(model), pending: pending(model))
        }
    }

    static func console(_ model: OfficialOrganizerConsoleModel) -> L11OrganizerConsole {
        let state = model.state ?? OfficialOrganizerEventState(status: nil, control: nil)
        let check = model.check
        let availability = model.availability
        var allowed: Set<L11OrganizerAction> = []
        for action in L11OrganizerAction.allCases {
            guard let core = OfficialOrganizerAction(rawValue: action.rawValue), availability[core]?.enabled == true else { continue }
            if core == .schedule && !check.pass { continue }
            allowed.insert(action)
        }
        let paused: Bool? = state.control.map { $0 == .paused }
        return L11OrganizerConsole(title: state.title, status: state.status, paused: paused, pausedReason: state.pausedReason,
                                   resumeNote: state.resumeNote, checkKnown: check.known, blockers: check.blockers,
                                   risks: check.risks, allowed: allowed, missing: model.eventMissing)
    }

    static func pending(_ model: OfficialOrganizerConsoleModel) -> L11OrganizerPending? {
        guard let intent = model.intent, let action = L11OrganizerAction(rawValue: intent.action) else { return nil }
        return L11OrganizerPending(action: action, requestID: intent.requestId)
    }

    /// The model's state after a send: no receipt keeps the request open; a receipt is the only proof.
    static func result(_ model: OfficialOrganizerConsoleModel) -> L11OrganizerResult {
        if model.phase == .signedOut { return .signedOut }
        if model.unconfirmedMessage != nil { return .unconfirmed }
        switch model.outcome {
        case .applied(_, let message)?: return .applied(nonBlank(message), seen: true)
        case .notConfirmed?: return .applied(nil, seen: false)
        case .rejected(let message)?: return .refused(nonBlank(message))
        case .cancelled?: return .cancelled
        case .notSent?: return .notSent
        case nil: return model.hasPendingIntent ? .unconfirmed : .notSent
        }
    }

    /// MP event-attendance `reload` view (Beijing time, `formatted`).
    static func attendance(_ s: OfficialAttendanceSnapshot) -> L11OrganizerAttendance {
        let duty: L11LiveCopy
        switch s.dutyState {
        case "UNCONFIGURED": duty = L11LiveCopy(zh: "未配置值班联络", en: "No duty contact set")
        case "NOT_STARTED": duty = L11LiveCopy(zh: "值班尚未开始", en: "Duty hasn't started")
        case "ON_DUTY": duty = L11LiveCopy(zh: "配置的值班时段内", en: "Within the set duty hours")
        case "ENDED": duty = L11LiveCopy(zh: "值班已结束", en: "Duty has ended")
        default: duty = L11LiveCopy(zh: "值班状态未知", en: "Duty status unknown")
        }
        func window(_ start: Double?, _ end: Double?) -> String? {
            guard let start else { return nil }
            return L11OrganizerRule.beijing(start) + " 至 " + (end.map { L11OrganizerRule.beijing($0) } ?? "")
        }
        func number(_ value: Double?) -> String { value.map { String($0) } ?? "" }
        func time(_ value: Double?) -> String { value.map { L11OrganizerRule.beijing($0) } ?? "" }
        let fields: [String: String] = [
            "phone": s.phone, "role": s.role, "backupPhone": s.backupPhone, "backupRole": s.backupRole,
            "dutyStart": time(s.dutyStartMs), "dutyEnd": time(s.dutyEndMs),
            "meetingName": s.meetingName, "meetingAddress": s.meetingAddress,
            "latitude": number(s.latitude), "longitude": number(s.longitude),
            "checkinOpenAt": time(s.checkinOpenAtMs), "checkinCloseAt": time(s.checkinCloseAtMs)
        ]
        return L11OrganizerAttendance(duty: duty, dutyWindow: window(s.dutyStartMs, s.dutyEndMs),
                                      checkinWindow: window(s.checkinOpenAtMs, s.checkinCloseAtMs),
                                      meetingName: s.meetingName, meetingAddress: s.meetingAddress, phone: s.phone,
                                      backupPhone: s.backupPhone, fields: fields, publicConfirmed: s.publicConfirmed,
                                      configVersion: s.configVersion)
    }

    /// MP `saveConfig`: `attendanceConfig` is the JSON text of the form, times in epoch ms, coordinates as numbers, and
    /// `publicConfirmed`; `configVersion` as the server sent it. Nil when the form is not complete (the page says why).
    static func configBody(_ fields: [String: String], publicConfirmed: Bool, configVersion: Int?) -> [String: String]? {
        guard L11OrganizerRule.attendanceProblem(fields, publicConfirmed: publicConfirmed) == nil else { return nil }
        var config: [String: Any] = ["publicConfirmed": publicConfirmed]
        for field in L11OrganizerRule.attendanceFields {
            let value = fields[field.key] ?? ""
            if L11OrganizerRule.timeKeys.contains(field.key) {
                guard let ms = L11OrganizerRule.beijingMS(value) else { return nil }
                config[field.key] = NSNumber(value: ms)
            } else if field.key == "latitude" || field.key == "longitude" {
                guard let number = Double(value.trimmingCharacters(in: .whitespaces)), number.isFinite else { return nil }
                config[field.key] = NSNumber(value: number)
            } else {
                config[field.key] = value
            }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: config, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return nil }
        var body = ["attendanceConfig": text]
        if let configVersion { body["configVersion"] = String(configVersion) }
        return body
    }

    static func nonBlank(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}
