import AuthenticationServices
import CheinRoute
import Combine
import Foundation
import L15Account
import UIKit

/// L15Account part b: 设置 · 关于 · 营销消息与优惠券 · 隐私保护 · 用户服务协议 · 账号注销 on live data.
/// Built from the same `AppSession` readers and Core coordinators the old screens used
/// (SettingsView, SettingsAboutView, SettingsLegalDocumentView, AccountComplianceSheet .marketing / .cancellation,
/// PrivacyProtectionView + SettingsPrivacyLocationView). No new endpoints; writes go through the existing services.
@MainActor final class L15SettingsLive: L15SettingsData {
    private let session: AppSession
    /// One presentation lease per page visit, as the old sheets held one per appearance.
    private var marketingModel: ComplianceViewModel?
    private var deregisterModel: ComplianceViewModel?
    /// st-wechat-reconfirm: the current delete page instance. A WeChat code is used only while the same page is open.
    private var deregisterPage = UUID()
    private var deregisterPageOpen = false
    private var cancellationNotice: SettingsLegalDocument?
    /// 帖文处置与申诉: one coordinator, access and last snapshot per sheet visit (SettingsPostGovernanceSheet's state).
    private var governance: (coordinator: SquareGovernanceCoordinator, access: SquareGovernanceSessionAccess)?
    private var governanceSnapshot: SquareGovernanceSnapshot?
    /// 我的照片审核: the rows of the account's own list, and the watch that drops them and every preview at sign-out and
    /// account change.
    private var mediaRows: [Int64: OwnMediaAsset] = [:]
    private var mediaWatch: AnyCancellable?

    init(session: AppSession) {
        self.session = session
        mediaWatch = session.$account
            .map { account in account.map { "\($0.id)|\($0.effectiveRole)" } }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                MainActor.assumeIsolated { self?.dropMediaPictures() }
            }
    }

    var isSignedIn: Bool { session.isSignedIn }

    func settingsChats() -> L15SettingsChatSource { L15SettingsChatsLive(session: session) }
    func settingsChatsAnswer() async -> L15SettingsChatAnswer { await L15SettingsChatsLive(session: session).answer() }
    var settingsChatsLast: Bool? { L15SettingsChatsLive.last(session) }

    /// 发票: only where the invoice pages open (`L13OrdersLive.invoicesOpen`); never for a US player (a Chinese tax
    /// document; Apple sends the receipt). 成为商家 (`merchant-intro`) leads to the mini-program: not for a US player.
    func settingsHelpAvailable(_ route: String) -> Bool {
        switch route {
        case "invoice-list":
            guard legalMarket != .unitedStates else { return false }
            return session.makeInvoiceLaunchPresentation() != nil
        case "merchant-intro":
            return legalMarket != .unitedStates
        case "marketing":
            // A guest is asked to sign in; a member needs the consent reader (China only), or the page could only fail.
            guard legalMarket != .unitedStates else { return false }
            guard let context = session.currentRuntimeDependencyContext else { return true }
            return session.composition.selectedMerchantMarketingConsentApproval(context) != nil
        default:
            return Self.helpAvailable(route, session: session)
        }
    }

    /// 我的申诉 / 我的举报 read only through supplied leases (L16GrowthLive.appeals / reports); without one they cannot load.
    /// The one check for these entries, shared with the frame's channel and safety pages (L01FrameLive).
    static func helpAvailable(_ route: String, session: AppSession) -> Bool {
        switch route {
        case "club-create", "club-apply":
            return clubHostingOpen(session)
        case "appeal":
            guard let context = session.memberScoreReadIdentity.context else { return false }
            return session.composition.selectedMemberScoreReadApproval(context)?.capabilities.contains(.list) == true
        case "report-list":
            guard let context = session.memberReportProgressIdentity.context else { return false }
            return session.composition.selectedMemberReportProgressApproval(context)?.capabilities.contains(.history) == true
        default:
            return true
        }
    }

    /// club-links-1224: 创建俱乐部 (`api/club/create`, `clubOperationsAccess`) and 成为主理人 (`api/club/become-leader`,
    /// `MPFirstClubApprovals.governance`) are approved only for the China market with player writes on. This is that
    /// approval's condition without the signed-in part, so it is known at once and is the same for a guest: a guest in
    /// China sees the entries (the pages ask to sign in), nobody in the US does. `isConfigured` alone is not enough: it
    /// only says a server is configured, in either market.
    static func clubHostingOpen(_ session: AppSession) -> Bool {
        guard let reviewed = session.composition.reviewed else { return false }
        return session.clubOperationsAccess.isConfigured && reviewed.playerWritesEnabled && reviewed.regional.market == .china
    }

    /// QA-160 (OWNER-DECISIONS-1219 #3): a merchant account gets 切换到商家端. The in-app merchant side follows the
    /// Lane G gate (`PlayerLaunch.merchantCenterEnabled`); without it the row opens the mini-program intro.
    func settingsMerchantEntry() -> L15SettingsMerchantEntry {
        guard session.account?.effectiveRole == "merchant" else { return .become }
        return .merchant(inApp: PlayerLaunch.merchantCenterEnabled)
    }

    /// 设置 account row: 护照 · N 枚印章 · Lv.N from the same reads as the 我的 passport card (PassportOverviewSection:
    /// album total, else the device count) and the growth-center level (AccountView hero), else the account level.
    func settingsPassport() async -> L15SettingsPassport? {
        guard let account = session.account, account.id > 0 else { return nil }
        async let growthLevel = passportLevel()
        async let stampCount = passportStamps()
        let level: Int? = await growthLevel ?? (account.level > 0 ? account.level : nil)
        let stamps: Int? = await stampCount
        let avatar = account.avatar.trimmingCharacters(in: .whitespacesAndNewlines)
        // Read after the waits: another account may be signed in by now, and the name may have arrived meanwhile.
        guard let current = session.account, current.id == account.id else { return nil }
        let name = current.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return L15SettingsPassport(stamps: stamps, level: level, avatarURL: avatar.isEmpty ? nil : avatar, nickname: name.isEmpty ? nil : name)
    }

    private func passportLevel() async -> Int? {
        let growth = session.growthCenterReader
        guard growth.isConfigured, growth.isAuthenticated, let overview = try? await growth.overview() else { return nil }
        return overview.center.value?.level ?? overview.progress.value?.level
    }

    private func passportStamps() async -> Int? {
        let album = session.roamAlbumMetadataReader
        if album.isConfigured, let page = try? await album.album(page: 1, pageSize: 1) { return page.total }
        guard let records = try? session.roamExperienceReader.history() else { return nil }
        return try? RoamPassportHome(records: records).stamps
    }

    /// In the language chosen in the app, not the phone's (`cheinLiveText`), as the neighbouring adapters.
    private func text(_ key: String) -> String {
        cheinLiveText(String.LocalizationValue(key))
    }

    // MARK: 设置

    /// SettingsView.refreshAccountProfile: fresh `POST /api/user/info`, 403 = denied.
    func settingsAccess() async -> L15SettingsAccess {
        guard let memberID = session.account?.id, memberID > 0,
              let token = session.token, AuthRequestBuilder.isValidToken(token),
              let api = session.regionalConfiguration?.apiConfiguration else {
            return session.account == nil ? .signedOut : .failed
        }
        do {
            let request = try AccountPublishMPContract.userInfoRequest(baseURL: api.baseURL, memberID: String(memberID), token: token)
            let (data, status) = try await session.runtimeHTTPTransport.send(request)
            switch AccountPublishMPContract.settingsAccess(status: status, body: data) {
            case .signedOut:
                return .signedOut
            case .denied:
                return .denied
            case .failed:
                return .failed
            case .ready(let read):
                let home = AccountPublishMPContract.homeAccount(from: data)
                let leader: Bool = home?.isClubLeader == true || read.role == "club"
                return .ready(isClubLeader: leader)
            }
        } catch {
            return .failed
        }
    }

    /// shezhi `pickClub` (B-SZ-05): an owned club opens it, a leader without one creates, others apply.
    func settingsClubRoute(isClubLeader: Bool) async -> L15SettingsClubRoute {
        let route: SettingsClubHostRoute = await session.resolveSettingsClubHostRoute(isClubLeader: isClubLeader)
        switch route {
        case .applyForHost:
            return .apply
        case .createClub:
            return .create
        case .openManage(let club):
            return .manage(clubID: String(club.id))
        case .failed(let message):
            return .failed(message: message)
        }
    }

    func settingsCacheBytes() async -> Int64 {
        Int64(URLCache.shared.currentDiskUsage + URLCache.shared.currentMemoryUsage)
    }

    func settingsClearCache() async {
        URLCache.shared.removeAllCachedResponses()
    }

    /// SettingsView 退出账号: the confirmed snapshot, then `logout(matching:)` (server first).
    func settingsSignOut() async -> Bool {
        guard let accountID = session.account?.id,
              let snapshot = session.signOutConfirmation(accountID: accountID) else {
            return session.account == nil
        }
        MyDataCopyCleanup.purge()
        return await session.logout(matching: snapshot)
    }

    // MARK: 关于

    func settingsAboutNow() -> L15SettingsAbout? { about(filing: nil) }

    func settingsAbout() async -> L15SettingsAbout {
        let owner = session.account?.id
        var filing: String?
        if let raw = try? await session.squareReader.aigcFilingNumber(), session.account?.id == owner {
            filing = AIGCDisclosure.filingNumber(raw)
        }
        return about(filing: filing)
    }

    private func about(filing: String?) -> L15SettingsAbout {
        let info = SettingsAppInformation.current()
        return L15SettingsAbout(
            version: info.version,
            build: info.build,
            filingNumber: filing,
            // QA-414: what the player reads follows the storefront. US: no phone, the e-mail once the owner sets it.
            contactPhone: SettingsSourceContact.phone(market: legalMarket),
            icpFiling: info.icpFiling,
            contactEmail: SettingsSourceContact.email(market: legalMarket)
        )
    }

    // MARK: 协议

    private var legalMarket: RegionalMarket? {
        UserMarketMemory.legalDocumentMarket(deployment: session.operationalMarket)
    }

    func settingsLegal(_ kind: L15SettingsLegalKind) async -> CheinLoad<L15SettingsLegalDocument> {
        let type: SettingsLegalType
        switch kind {
        case .service: type = .userAgreement
        case .privacy: type = .privacyPolicy
        case .deregister: type = .cancellationNotice
        }
        do {
            let availability: SettingsLegalAvailability = try await session.legalReader.document(type: type, market: legalMarket)
            switch availability {
            case .sourceDocument(let document):
                return .loaded(Self.lane(document))
            case .missing:
                return .empty
            }
        } catch {
            return .failed(message: text("fixr3.common.retry"))
        }
    }

    private static func lane(_ document: SettingsLegalDocument) -> L15SettingsLegalDocument {
        L15SettingsLegalDocument(
            title: document.title,
            intro: document.intro,
            version: document.version,
            effectiveDate: document.effectiveDate,
            sections: document.sections.map { L15SettingsLegalSection(heading: $0.heading, body: $0.body) }
        )
    }

    // MARK: 营销消息与优惠券

    func settingsMarketing() async -> CheinLoad<[L15SettingsMerchant]> {
        guard let coordinator = session.accountComplianceCoordinator else {
            return .failed(message: text("compliance.unavailable"))
        }
        marketingModel?.endPresentation()
        let model = ComplianceViewModel(coordinator, isMarketing: true)
        marketingModel = model
        guard let intent = model.marketingRead() else {
            return .failed(message: text("compliance.unavailable"))
        }
        await coordinator.loadMarketing(intent: intent)
        let state = coordinator.state
        if state.marketingLoaded {
            let rows = Self.merchants(state)
            return rows.isEmpty ? .empty : .loaded(rows)
        }
        return .failed(message: state.error.map { text($0) } ?? text("compliance.unavailable"))
    }

    /// `AccountComplianceService.setMarketing` asks `marketing-consents/result` before it sends anything. The server does not
    /// have that route, so no change ever leaves the phone; the page is read only until the route is live.
    var settingsMarketingWritable: Bool {
        ShezhiMarketingIndexPageModel.routeIsLive(ShezhiMarketingIndexPageModel.resultPath)
    }

    func settingsSetMarketing(merchantID: String, coupon: Bool, on: Bool) async -> L15SettingsMarketingWrite {
        guard let coordinator = session.accountComplianceCoordinator,
              let row = coordinator.state.marketing.first(where: { $0.id == merchantID }) else {
            return .failed(message: text("compliance.unavailable"))
        }
        let channel: ComplianceMarketingChannel = coupon ? .coupon : .inApp
        guard let review = coordinator.reviewMarketing(row, channel: channel, optedIn: on) else {
            return .failed(message: text("compliance.unavailable"))
        }
        await coordinator.setMarketing(review, explicitlyConfirmed: true)
        let state = coordinator.state
        if let error = state.error {
            return .failed(message: text(error))
        }
        // Saved only when the server's list holds the new value: a write that never started changes nothing and sets no error.
        guard state.marketingLoaded, let saved = state.marketing.first(where: { $0.id == merchantID }), saved.value(channel) == on else {
            return .failed(message: text("compliance.unavailable"))
        }
        return .saved(Self.merchants(state))
    }

    private static func merchants(_ state: ComplianceState) -> [L15SettingsMerchant] {
        state.marketing.filter(\.valid).map { row in
            let name = row.merchantName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let editable = !state.marketingUnresolved.contains(row.operation(.inApp))
                && !state.marketingUnresolved.contains(row.operation(.coupon))
            return L15SettingsMerchant(
                id: row.id,
                name: name.isEmpty ? "—" : name,
                eventOn: row.inAppOptedIn,
                couponOn: row.couponOptedIn,
                editable: editable
            )
        }
    }

    // MARK: 隐私保护

    var privacyConsentGranted: Bool { UsageConsentEnvironment.policy.granted }

    /// MP agreePrivacy: kept on this device (recorded once signed in and online).
    func privacyAgree() -> Bool {
        let policy = UsageConsentEnvironment.policy
        try? policy.agree(agreementChecked: true)
        UsageConsentRecording.send()
        return policy.granted
    }

    /// MP disagreePrivacy: clears the stored choice; browsing stays available.
    /// Withdrawing also ends the location sessions that are running.
    func privacyDecline() {
        UsageConsentEnvironment.policy.decline(accountID: session.account?.id)
        UsageConsentRecording.send()
        UsageConsentLocationGate.stopSessions()
    }

    func privacySettings() async -> L15SettingsPrivacy {
        var homeCity: Bool?
        var homeCityReadFailed = false
        var roam: L15SettingsRoamConsent = .unknown
        if let coordinator = session.accountComplianceCoordinator {
            if let baseline = try? await coordinator.latestHomeCityLocationConsent() {
                homeCity = baseline.consent?.matches(.homeCityLocation, event: .agree) ?? false
            } else {
                // There is an account record to read, so nil here is a failed read, not a missing setting.
                homeCityReadFailed = true
            }
            await coordinator.loadRoamConsent()
            switch coordinator.state.roamConsent {
            case .agreed: roam = .agreed
            case .notAgreed: roam = .withdrawn
            case .unknown: roam = .unknown
            }
        }
        let nearby: Bool? = await session.readRoamPresenceVisibility()
        // nil with a roam session on the server is a failed read; without one there is nothing to read.
        let hasRoamSession: Bool = session.isSignedIn
            && ((try? session.roamExperienceReader.history())?.compactMap(\.serverSessionID).last).map { $0 > 0 } == true
        return L15SettingsPrivacy(homeCity: homeCity, nearby: nearby, roam: roam,
                                  homeCityReadFailed: homeCityReadFailed,
                                  nearbyReadFailed: nearby == nil && hasRoamSession,
                                  roamCollecting: SessionBackgroundLocationTracker.shared.ledger.activePurposes.contains(.roam))
    }

    func privacySetHomeCity(_ on: Bool) async -> Bool? {
        guard let coordinator = session.accountComplianceCoordinator else { return nil }
        await settleLocationWrite(.homeCityLocation)
        do {
            if on {
                _ = try await coordinator.recordHomeCityLocationAgree()
            } else {
                _ = try await coordinator.recordHomeCityLocationRevoke()
            }
            return on
        } catch {
            return nil
        }
    }

    /// A location write whose answer was lost stays in the compliance journal, and the journal refuses every later 撤回 of
    /// the same kind: the switch could not be turned off any more. The server's latest record tells which of the two it
    /// was, so read it once and close the entry. Nothing is written here; if neither fits, the entry stays.
    private func settleLocationWrite(_ subject: ComplianceSubject) async {
        guard let (service, scope) = session.complianceSignupContext(),
              let pending = try? service.unresolved(subject.operation, session: scope), pending.operation == subject.operation else { return }
        if (try? await service.reconcileConsent(subject, event: .revoke, session: scope)) != nil { return }
        _ = try? await service.reconcileConsent(subject, event: .agree, session: scope)
    }

    func privacyDisableNearby() async -> Bool {
        let outcome: RoamPresenceDisableOutcome = await session.disableRoamPresenceVisibility()
        return outcome == .disabled
    }

    func privacyWithdrawRoam() async -> Bool {
        guard let coordinator = session.accountComplianceCoordinator else { return false }
        await settleLocationWrite(.roamLocation)
        await coordinator.revokeRoam(explicitlyConfirmed: true)
        return coordinator.state.roamCleanup == .complete
    }

    var privacyMediaOffered: Bool {
        let reader = session.ownMediaReader
        return reader.isSignedIn && reader.isAvailable
    }

    func privacyMedia(before cursor: String?) async -> CheinLoad<L15SettingsMediaPage> {
        let reader = session.ownMediaReader
        guard reader.isSignedIn, reader.isAvailable else {
            return .failed(message: text("compliance.unavailable"))
        }
        let before: Int64? = cursor.flatMap { Int64($0) }
        do {
            let page: OwnMediaPage = try await reader.page(before: before)
            session.noteOwnMediaListed(page.rows, before: before)
            for row in page.rows { mediaRows[row.id] = row }
            let items: [L15SettingsMedia] = page.rows.map { row in
                let status: L15SettingsMediaStatus
                switch row.reviewState {
                case .hold: status = .reviewing
                case .approved: status = .approved
                case .rejected: status = .rejected
                case .unavailable: status = .unavailable
                }
                let kind: L15SettingsMediaKind
                switch row.mediaType {
                case .image: kind = .image
                case .audio: kind = .audio
                case .model3D: kind = .model
                case .other: kind = .other
                }
                let reason = row.reviewReason.trimmingCharacters(in: .whitespacesAndNewlines)
                return L15SettingsMedia(id: String(row.id), kind: kind, date: row.uploadDate, status: status,
                                        reason: reason.isEmpty ? nil : reason)
            }
            if items.isEmpty && before == nil { return .empty }
            return .loaded(L15SettingsMediaPage(items: items, nextCursor: page.nextCursor.map { String($0) }))
        } catch {
            return .failed(message: text("fixr3.common.retry"))
        }
    }

    /// The small picture of one own photo; nil draws the neutral symbol. Asked for only by a row on screen.
    func privacyMediaPicture(_ id: String) async -> L15SettingsMediaPicture? {
        guard let number = Int64(id), let row = mediaRows[number], row.mediaType == .image,
              let picture = await session.ownMediaThumbnail(row, currentAsset: { [weak self] in self?.mediaRows[number] }) else { return nil }
        return L15SettingsMediaPicture(data: picture.jpeg, until: picture.until)
    }

    private func dropMediaPictures() {
        mediaRows = [:]
        session.composition.dropOwnMediaImagePreviews()
        // A picture that is on screen goes too.
        NotificationCenter.default.post(name: L15SettingsMediaPicture.dropped, object: nil)
    }

    // MARK: 账号注销

    /// AccountComplianceSheet .cancellation: read the 账号注销须知, then the coordinator's status,
    /// then (eligible) the read-only entry precheck so blockers show before the form.
    func deregisterStatus() async -> L15SettingsDeregisterStage {
        // st-wechat-reconfirm: a new page instance. Any earlier WeChat confirmation ends here.
        session.accountDeleteWeChatReconfirm.cancel()
        deregisterPage = UUID(); deregisterPageOpen = true
        guard session.isSignedIn else { return .signedOut }
        guard let coordinator = session.accountComplianceCoordinator else {
            return .failed(message: text("compliance.unavailable"))
        }
        deregisterModel?.endPresentation()
        let model = ComplianceViewModel(coordinator, isDeregistration: true)
        // st-wechat-reconfirm: WECHAT_APP is offered only when WeChat is installed and the SDK is configured.
        model.proofMethods = AccountDeleteProofMethod.thisPhone(weChatAppReady: session.accountDeleteWeChatReconfirm.isAvailable)
        // deletion-1226: the page's own sender, on the app's transport (the same route gates).
        model.contractSender = ComplianceViewModel.ContractSender(
            baseURL: { [weak session] in session?.regionalConfiguration?.apiConfiguration?.baseURL },
            token: { [weak session] in session?.token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil } },
            send: { [weak session] request in
                guard let transport = session?.runtimeHTTPTransport else { throw APIError.invalidRequest }
                return try await transport.send(request)
            })
        deregisterModel = model
        guard let intent = model.cancellationIntent() else {
            coordinator.noteSignedOut()
            return .signedOut
        }
        if case .sourceDocument(let document)? = try? await session.legalReader.document(type: .cancellationNotice, market: legalMarket) {
            cancellationNotice = document
        } else {
            cancellationNotice = nil
        }
        await coordinator.load(intent: intent)
        if coordinator.state.step == .notice {
            await model.entryPrecheckOnContract()
            if !model.entryBlockers.isEmpty { return .blocked(reasons: model.entryBlockers) }
        }
        // QA-158: 须知 condition 4 — a club owner or admin must transfer or step down first. The server precheck
        // only reports clubs the account created, so read the managed clubs here. Every step that shows the form
        // (须知 / 验证 / 确认) checks it, not only the first one.
        if [ComplianceStep.notice, .verify, .review].contains(coordinator.state.step) {
            let clubs = await clubIdentityBlockers()
            if !clubs.isEmpty { return .blocked(reasons: clubs) }
        }
        return stage(coordinator)
    }

    /// One reason per club this account owns or administers; empty when none or when the read is unavailable
    /// (the server still re-checks every condition on submit and at the end of the cooling-off period).
    private func clubIdentityBlockers() async -> [String] {
        guard let configuration = session.regionalConfiguration?.apiConfiguration, let token = session.token else { return [] }
        let service = ClubService(configuration: configuration, transport: session.runtimeHTTPTransport)
        guard let home = try? await service.home(token: token) else {
            return []
        }
        // QA-158: api/club/home marks owned clubs (isOwner) but never sets viewerIsAdmin on joined ones — only
        // api/club/detail carries the viewer's admin role (club_member.role). Read the detail of each joined club
        // that is not owned, so an admin of 7001 / 7003 is told to step down first as the 须知 requires.
        let ownedIDs = Set(home.owned.map(\.id))
        var adminIDs = Set<Int>()
        for club in home.joined where !ownedIDs.contains(club.id) && !club.isOwner {
            if club.viewerIsAdmin || club.viewerCanGovern == true {
                adminIDs.insert(club.id)
                continue
            }
            guard let detail = try? await service.detail(id: club.id, token: token) else { continue }
            if detail.isOwner || detail.viewerIsAdmin || detail.viewerCanGovern == true { adminIDs.insert(club.id) }
        }
        var seen = Set<Int>()
        var reasons: [String] = []
        for club in home.owned + home.joined where seen.insert(club.id).inserted {
            let owner = club.isOwner || ownedIDs.contains(club.id)
            guard owner || adminIDs.contains(club.id) else { continue }
            let name = club.name.trimmingCharacters(in: .whitespacesAndNewlines)
            reasons.append(owner
                ? (name.isEmpty ? cheinLiveText("chein.live.deregister.host") : cheinLiveText("chein.live.deregister.hostNamed \(name)"))
                : (name.isEmpty ? cheinLiveText("chein.live.deregister.admin") : cheinLiveText("chein.live.deregister.adminNamed \(name)")))
        }
        return reasons
    }

    /// 获取验证码 after 我已阅读并理解注销后果: precheck (nothing recorded), then the bound-phone SMS.
    func deregisterSendCode() async -> L15SettingsCodeResult {
        guard let coordinator = session.accountComplianceCoordinator, let model = deregisterModel,
              let intent = model.cancellationIntent() else {
            return .failed(message: text("compliance.unavailable"))
        }
        if coordinator.state.step == .notice {
            guard let document = cancellationNotice else { return .failed(message: text("compliance.legalMissing")) }
            await model.precheckOnContract(documentRead: true, explicitAgreement: true,
                                           expectedConsentVersion: document.version, intent: intent)
        }
        guard coordinator.state.step == .verify else {
            if let error = coordinator.state.error, coordinator.state.step == .notice { return .failed(message: text(error)) }
            return .moved(stage(coordinator))
        }
        if coordinator.state.status?.verifiesWithApple == true { return .moved(.form(viaApple: true)) }
        if coordinator.state.status?.verifiesWithWeChatApp == true { return .moved(.formViaWeChat) }
        await model.sendBoundSMSOnContract(intent: intent)
        if coordinator.state.error == DeregistrationBoundPhone.missingMessage { return .noPhone }
        if coordinator.state.smsSent { return .sent(hint: coordinator.state.smsNotice) }
        // The general line speaks of an action whose status to check; here only a code was asked for.
        let reason: String? = coordinator.state.error == "compliance.failed" ? nil : coordinator.state.error
        return .failed(message: text(reason ?? "fixr3.deregister.smsFailed"))
    }

    /// 确认申请注销 (after the page's confirm dialog): the code (or Apple reauth) moves to review, then apply
    /// records AGREE and submits, as the old review step did.
    func deregisterSubmit(code: String) async -> L15SettingsDeregisterStage {
        guard let coordinator = session.accountComplianceCoordinator, let model = deregisterModel,
              let intent = model.cancellationIntent() else {
            return .failed(message: text("compliance.unavailable"))
        }
        var stillOpen: () -> Bool = { true }
        // An earlier application whose answer was lost: ask the server where it stands instead of refusing for good.
        if coordinator.state.step == .unknown { return await deregisterLookup() }
        if coordinator.state.step == .notice {
            guard let document = cancellationNotice else { return .failed(message: text("compliance.legalMissing")) }
            await model.precheckOnContract(documentRead: true, explicitAgreement: true,
                                           expectedConsentVersion: document.version, intent: intent)
        }
        guard coordinator.state.step == .verify else {
            if let error = coordinator.state.error, coordinator.state.step == .notice { return .failed(message: text(error)) }
            return stage(coordinator)
        }
        if coordinator.state.status?.verifiesWithApple == true {
            // st-account-delete: a fresh one-time nonce for every Apple request (also after any DEREGISTER_APPLE_*
            // refusal, since the proof is cleared then). No nonce → nothing is sent; the button stays for a retry.
            guard let rawNonce = await appleDeleteNonce() else {
                return .failed(message: text(AccountDeleteRefusal.nonceUnavailableKey))
            }
            let credential: L15SettingsAppleCredential? = await L15SettingsAppleReauth().run(rawNonce: rawNonce)
            guard let credential else {
                coordinator.noteAppleReauthFailed(cancelled: true)
                return .failed(message: text("compliance.apple.failedTitle"))
            }
            coordinator.prepareAppleReview(identityToken: credential.token, authorizationCode: credential.code,
                                           rawNonce: rawNonce, intent: intent)
        } else if coordinator.state.status?.verifiesWithWeChatApp == true {
            // st-wechat-reconfirm: a fresh WeChat reconfirmation for this member on every submit. The code goes only to
            // the review step and then once to apply. Cancel in WeChat = back to the page, no error.
            guard let memberID = session.account?.id else { return .signedOut }
            let page = deregisterPage
            stillOpen = { [weak self] in self?.deregisterPageOpen == true && self?.deregisterPage == page }
            switch await weChatReconfirm(memberID: memberID) {
            case .code(let wxCode):
                // The page closed while WeChat was open: the code is dropped and nothing is sent.
                guard stillOpen() else { return .formViaWeChat }
                coordinator.prepareWeChatAppReview(code: wxCode, intent: intent)
            case .cancelled:
                coordinator.noteWeChatAppReconfirmFailed(cancelled: true)
                return .formViaWeChat
            case .failed:
                coordinator.noteWeChatAppReconfirmFailed(cancelled: false)
                return .failed(message: text(AccountDeleteRefusal.weChatAppFailedKey))
            }
        } else {
            guard coordinator.state.smsSent else { return .failed(message: text("compliance.codeRequired")) }
            model.rememberContractCode(code)
            coordinator.prepareReview(code: code)
        }
        guard coordinator.state.step == .review else {
            return .failed(message: coordinator.state.error.map { text($0) } ?? text("fixr3.deregister.applyFailed"))
        }
        await model.applyOnContract(recordNoticeConsent: true, expectedConsentVersion: cancellationNotice?.version, intent: intent,
                                    stillOpen: stillOpen)
        let step = coordinator.state.step
        // No answer to the application: the server's status says whether it arrived.
        if step == .unknown { return await deregisterLookup() }
        if let error = coordinator.state.error, step != .pending, step != .freshLogin, step != .completed {
            return .failed(message: text(error))
        }
        // Nothing was submitted (the agreement was not recorded, or the request never went out): say so.
        if [ComplianceStep.notice, .verify, .review].contains(step) {
            return .failed(message: text("fixr3.deregister.applyFailed"))
        }
        return stage(coordinator)
    }

    /// After a lost answer: the server's status. Still the form means that nothing was submitted, and the page says so.
    private func deregisterLookup() async -> L15SettingsDeregisterStage {
        let stage = await deregisterStatus()
        switch stage {
        case .form, .formViaWeChat: return .failed(message: text("fixr3.deregister.applyFailed"))
        default: return stage
        }
    }

    /// st-wechat-reconfirm: the delete page closed. The WeChat confirmation ends; a later code finds the page gone.
    func deregisterClosed() {
        deregisterPageOpen = false
        deregisterPage = UUID()
        session.accountDeleteWeChatReconfirm.cancel()
    }

    func deregisterResumed() -> Bool {
        guard session.isSignedIn, let coordinator = session.accountComplianceCoordinator, let model = deregisterModel,
              model.cancellationIntent() != nil, !coordinator.state.busy, coordinator.state.status != nil,
              coordinator.state.step == .notice || coordinator.state.step == .verify else { return false }
        deregisterPage = UUID(); deregisterPageOpen = true
        return true
    }

    /// One WeChat confirmation. While it runs, coming back to the app without a reply ends it as cancelled after
    /// a short grace (`noteAppActive`), so the button works again instead of waiting for the 120 s limit.
    private func weChatReconfirm(memberID: Int) async -> AccountDeleteWeChatReconfirm.Outcome {
        let reconfirm = session.accountDeleteWeChatReconfirm
        let center = NotificationCenter.default
        let observers = [
            center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
                Task { @MainActor in reconfirm.noteAppActive(true) }
            },
            center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
                Task { @MainActor in reconfirm.noteAppActive(false) }
            },
        ]
        defer { observers.forEach { center.removeObserver($0) } }
        return await reconfirm.run(memberID: memberID)
    }

    /// `POST /api/login/apple/nonce` on the app's own transport (route allowlist applies). Nil on any failure.
    private func appleDeleteNonce() async -> String? {
        guard let baseURL = session.regionalConfiguration?.apiConfiguration?.baseURL,
              let request = try? AccountDeleteAppleNonce.request(baseURL: baseURL),
              let (data, status) = try? await session.runtimeHTTPTransport.send(request) else { return nil }
        return AccountDeleteAppleNonce.rawNonce(from: data, status: status)
    }

    func deregisterCancel() async -> L15SettingsDeregisterStage {
        guard let coordinator = session.accountComplianceCoordinator, let model = deregisterModel,
              let intent = model.cancellationIntent(), coordinator.state.step == .pending else {
            return .failed(message: text("fixr3.deregister.cancelFailed"))
        }
        await model.cancelOnContract(intent: intent)
        if let error = coordinator.state.error, coordinator.state.step == .pending {
            return .failed(message: text(error))
        }
        return stage(coordinator)
    }

    private func stage(_ coordinator: AccountComplianceCoordinator) -> L15SettingsDeregisterStage {
        let state = coordinator.state
        if let error = state.error, state.status == nil, error != DeregistrationBoundPhone.missingMessage {
            return .failed(message: text(error))
        }
        let apple: Bool = state.status?.verifiesWithApple == true
        switch state.step {
        case .notice, .verify, .review:
            if state.status?.verifiesWithWeChatApp == true { return .formViaWeChat }
            return .form(viaApple: apple)
        case .blocked:
            return .blocked(reasons: state.status?.blockers ?? [])
        case .pending:
            let raw = state.status?.executeAfter?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return .pending(executeAfter: Self.executeAfterText(raw), ended: coordinator.coolingOffHasPassed(now: Date()))
        case .completed:
            return .completed
        case .freshLogin:
            return .signInAgain
        case .denied:
            return .noPermission
        case .verificationUnavailable:
            return .verificationUnavailable
        case .idle, .unknown:
            return .failed(message: state.error.map { text($0) } ?? text("compliance.status.unconfirmed"))
        }
    }
}

extension L15SettingsLive {
    /// 预计执行时间 as the page writes it, in China time (a day the server keeps); — when the server sent nothing readable.
    static func executeAfterText(_ raw: String) -> String {
        guard let at = DeregistrationStatusRules.timestamp(raw) else { return "—" }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US_POSIX")
        out.calendar = Calendar(identifier: .gregorian)
        out.timeZone = TimeZone(identifier: "Asia/Shanghai")
        out.dateFormat = "yyyy-MM-dd HH:mm"
        return out.string(from: at)
    }
}

// MARK: 帖文处置与申诉

/// SettingsPostGovernanceSheet on the same `SquareGovernanceCoordinator` (GET /api/v1/community/me/enforcements,
/// POST /api/v1/community/appeals) and the same row mapping (`PostGovernanceRow`). No sample rows on live data.
extension L15SettingsLive {
    private static let zhLocale = Locale(identifier: "zh-Hans")
    private static let enLocale = Locale(identifier: "en")

    /// A fresh coordinator + access per list read (the access is bound to the identity signed in now); the appeal reuses it.
    private func freshGovernancePair() -> (coordinator: SquareGovernanceCoordinator, access: SquareGovernanceSessionAccess)? {
        guard let coordinator = session.squareGovernance() else { return nil }
        let pair = (coordinator: coordinator, access: session.squareGovernanceAccess())
        governance = pair
        governanceSnapshot = nil
        return pair
    }

    func governanceRecords() async -> L15SettingsGovernanceRead {
        guard session.isSignedIn else { return .signedOut }
        guard let pair = freshGovernancePair() else { return .failed(message: text("mpd.postGov.loadFailed")) }
        guard pair.access.identity != nil else { return .signedOut }
        do {
            let snapshot = try await pair.coordinator.load(access: pair.access)
            governanceSnapshot = snapshot
            return .loaded(records(snapshot, coordinator: pair.coordinator))
        } catch SquareGovernanceFailure.signedOut {
            return .signedOut
        } catch {
            return .failed(message: text("mpd.postGov.loadFailed"))
        }
    }

    func governanceAppeal(recordID: String, reason: String) async -> L15SettingsAppealResult {
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failed(message: text("mpd.postGov.reasonRequired")) }
        guard let id = Int(recordID), id > 0, let pair = governance, let snapshot = governanceSnapshot else {
            return .failed(message: text("mpd.postGov.submitFailed"))
        }
        guard pair.access.identity != nil else { return .failed(message: text("mpd.postGov.signInFirst")) }
        let action = SquareGovernanceAction.appeal(enforcementID: id, reason: trimmed)
        guard pair.coordinator.service.allows(action) else { return .failed(message: text("mpd.postGov.liveDisabled")) }
        do {
            let review = try pair.coordinator.prepare(action, snapshot: snapshot, access: pair.access)
            _ = try await pair.coordinator.confirm(review, access: pair.access)
            return .submitted
        } catch SquareGovernanceFailure.unknown, SquareGovernanceFailure.outcomeLocked {
            return .unconfirmed(message: text("mpd.postGov.unconfirmed"))
        } catch SquareGovernanceFailure.appealRefused(let message) {
            if let message, cheinLiveIsChinese { return .failed(message: message) }
            return .failed(message: text("mpd.postGov.submitFailed"))
        } catch {
            return .failed(message: text("mpd.postGov.submitFailed"))
        }
    }

    private func records(_ snapshot: SquareGovernanceSnapshot, coordinator: SquareGovernanceCoordinator) -> [L15SettingsGovernanceRecord] {
        // The page has both languages: the same rows in the same order, each with its own times.
        let chinese: [PostGovernanceRow] = PostGovernanceRow.rows(snapshot.enforcements, locale: Self.zhLocale)
        let english: [PostGovernanceRow] = PostGovernanceRow.rows(snapshot.enforcements, locale: Self.enLocale)
        return zip(chinese, english).map { row, englishRow in
            func both(_ key: String) -> (String, String) {
                (appLocalized(String.LocalizationValue(key), locale: Self.zhLocale), appLocalized(String.LocalizationValue(key), locale: Self.enLocale))
            }
            func meta(_ row: PostGovernanceRow, _ locale: Locale) -> String {
                var parts = [appLocalized(String.LocalizationValue(row.isPost ? "mpd.postGov.target.post" : "mpd.postGov.target.account"), locale: locale)]
                if !row.created.isEmpty { parts.append(row.created) }
                if !row.ends.isEmpty { parts.append(appLocalized("mpd.postGov.until \(row.ends)", locale: locale)) }
                return parts.joined(separator: " · ")
            }
            let type = both("mpd.postGov.type." + row.typeKey)
            let label = both("mpd.postGov.state." + row.state.rawValue)
            let hasNote = row.state != .expired && row.state != .unknown
            let note = hasNote ? both("mpd.postGov.note." + row.state.rawValue) : nil
            let tone: L15SettingsGovernanceTone
            switch row.state {
            case .reversed: tone = .reversed
            case .upheld, .active: tone = .alert
            case .appealing: tone = .pending
            case .expired, .unknown: tone = .expired
            }
            let appealable = row.canAppeal && coordinator.service.allows(.appeal(enforcementID: row.id, reason: ""))
            return L15SettingsGovernanceRecord(
                id: String(row.id), typeZh: type.0, typeEn: type.1, labelZh: label.0, labelEn: label.1,
                metaZh: meta(row, Self.zhLocale), metaEn: meta(englishRow, Self.enLocale), noteZh: note?.0, noteEn: note?.1,
                reason: row.decisionReason.isEmpty ? nil : row.decisionReason, canAppeal: appealable, tone: tone)
        }
    }
}

@MainActor enum L15SettingsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L15SettingsData.self, L15SettingsLive(session: session))
        // ui-1 st-data-copy (WIP): 我的资料副本. A new session never inherits a data-copy file.
        MyDataCopyCleanup.purge()
        CheinData.register(MyDataCopyData.self, MyDataCopyLive(session: session))
    }
}

struct L15SettingsAppleCredential {
    let token: String
    let code: String?
}

/// Sign in with Apple re-authentication for 账号注销 (DeregistrationAppleReauthSection without its button):
/// no scopes, only proof of the same Apple ID. Nil when cancelled or failed.
@MainActor final class L15SettingsAppleReauth: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var continuation: CheckedContinuation<L15SettingsAppleCredential?, Never>?
    private var retained: L15SettingsAppleReauth?

    /// `rawNonce` is hashed into `request.nonce` (SHA-256, lowercase hex); the raw value goes only to apply.
    func run(rawNonce: String) async -> L15SettingsAppleCredential? {
        await withCheckedContinuation { (continuation: CheckedContinuation<L15SettingsAppleCredential?, Never>) in
            self.continuation = continuation
            self.retained = self
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.requestedScopes = []
            request.nonce = AccountDeleteAppleNonce.sha256Hex(rawNonce)
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
    }

    private func finish(_ value: L15SettingsAppleCredential?) {
        continuation?.resume(returning: value)
        continuation = nil
        retained = nil
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        var value: L15SettingsAppleCredential?
        if let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
           let data = credential.identityToken,
           let token = String(data: data, encoding: .utf8), !token.isEmpty {
            let code = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            value = L15SettingsAppleCredential(token: token, code: code)
        }
        let result = value
        Task { @MainActor in self.finish(result) }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }

    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let windows = scenes.flatMap { $0.windows }
            return windows.first(where: { $0.isKeyWindow }) ?? windows.first ?? ASPresentationAnchor()
        }
    }
}

// MARK: - ui-1 st-data-copy (WIP, NOT COMPILED): 我的资料副本 on live data

/// Deletes every data-copy file. Called at launch, at sign-out and when a session registers.
enum MyDataCopyCleanup {
    static func purge() { MyDataCopyFileStore.purgeAll() }
}

/// Backend draft #476 (not live, not on TEST). Every call goes through `session.runtimeHTTPTransport`, so the
/// composition allowlist (`MyDataCopyTransportGlue`) and `ChinaReviewedRouteCapability` still decide. A refused route
/// (`APIError.notConfigured`) or a missing switch hides the feature; it is never shown as an error.
/// Nothing here logs a body, a code, a token or the file.
@MainActor final class MyDataCopyLive: MyDataCopyData {
    private let session: AppSession

    init(session: AppSession) {
        self.session = session
    }

    private struct Context {
        let baseURL: URL
        let token: String
        let memberID: Int
    }

    private var context: Context? {
        guard session.isSignedIn, let memberID = session.account?.id, memberID > 0,
              let token = session.token, AuthRequestBuilder.isValidToken(token),
              let api = session.regionalConfiguration?.apiConfiguration else { return nil }
        return Context(baseURL: api.baseURL, token: token, memberID: memberID)
    }

    private func post(_ path: String, body: Data?, context: Context, timeout: TimeInterval = 15) -> URLRequest {
        var request = URLRequest(url: context.baseURL.appendingPathComponent(path), timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(context.token, forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        return request
    }

    /// The bound phone number from `POST /api/user/info` (the same read 账号注销 uses). Kept in memory only.
    private func boundPhone(_ context: Context) async -> String?? {
        guard let request = try? AccountPublishMPContract.userInfoRequest(baseURL: context.baseURL, memberID: String(context.memberID), token: context.token),
              let answer = try? await session.runtimeHTTPTransport.send(request), answer.1 == 200 else { return nil }
        return .some(AccountPublishMPContract.deregisterPhone(from: answer.0))
    }

    func dataCopyGate() async -> MyDataCopyGate {
        guard let context else { return session.account == nil ? .signedOut : .unavailable }
        // Switch: `personalDataCopy` in /api/config/features (needs the knownKeys entry listed in the PR).
        guard let reader = session.g6FeatureFlagsReader(),
              case .loaded(let flags) = await reader.load(token: context.token),
              flags.isOn("personalDataCopy") else { return .unavailable }
        let statusBody: Data
        do {
            let (data, code) = try await session.runtimeHTTPTransport.send(post(MyDataCopyRoute.statusPath, body: nil, context: context))
            // A body code 401 (HTTP 200) is decoded below as DATA_COPY_LOGIN_REQUIRED → signed out.
            if code == 401 { return .signedOut }
            if code == 403 || code == 404 || code == 409 { return .unavailable }
            guard code == 200 else { return .failed }
            statusBody = data
        } catch let error as APIError where error == .notConfigured {
            return .unavailable
        } catch {
            return .failed
        }
        let status: MyDataCopyStatus?
        do {
            status = try MyDataCopyStatus.decode(statusBody)
        } catch let failure as MyDataCopyFailure {
            switch failure.known {
            case .featureOff?: return .unavailable
            case .loginRequired?: return .signedOut
            default: return .failed
            }
        } catch {
            return .failed
        }
        guard let phone = await boundPhone(context) else { return .failed }
        let listed = Self.methods(in: statusBody)
        // WeChat app and Apple proofs are not wired on this branch yet (no wxcode hand-off, no nonce route): only SMS.
        let device = AccountProofDevice(hasPhoneNumber: phone != nil, canUseWeChatApp: false, canUseApple: false)
        let offered = AccountProofPlan.offered(listed: listed.list, single: listed.single ?? (phone != nil ? "SMS" : nil), device: device)
        guard MyDataCopyEntry.isVisible(featureOn: true, signedIn: true, offered: offered) else { return .unavailable }
        return .ready(status, offered: offered)
    }

    /// `availableMethods` / `verificationMethod`, when the server sends them next to the status.
    private static func methods(in body: Data) -> (list: [String]?, single: String?) {
        guard let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return (nil, nil) }
        let scope = (root["data"] as? [String: Any]) ?? root
        let list = (scope["availableMethods"] as? [String]) ?? (root["availableMethods"] as? [String])
        let single = (scope["verificationMethod"] as? String) ?? (root["verificationMethod"] as? String)
        return (list, single)
    }

    /// The same tested send as 账号注销: `AuthChannelService.sendBoundDeregistrationCode` reads the HTTP status and the
    /// body `code` (a refusal arrives as HTTP 200 with a code), so 验证码已发到 is shown only when it was sent.
    func dataCopySendCode() async -> MyDataCopyCodeResult {
        guard let context, let found = await boundPhone(context), let phone = found,
              let api = session.regionalConfiguration?.apiConfiguration else {
            return session.isSignedIn ? .failed(nil) : .signedOut
        }
        let service = AuthChannelService(configuration: api, transport: session.runtimeHTTPTransport)
        do {
            try await service.sendBoundDeregistrationCode(phone: phone)
            return .sent(tail: MyDataCopyPhoneHint.tail(phone))
        } catch AuthChannelError.rateLimited {
            return .limited(daily: false)
        } catch AuthChannelError.smsDailyLimit {
            return .limited(daily: true)
        } catch let error as APIError where error == .unauthorized {
            return .signedOut
        } catch {
            return .failed(nil)
        }
    }

    /// Not wired yet: the login page's WeChat app sign-in has no hand-off for a one-time `wxcode` here.
    func dataCopyWeChatCode() async -> String? { nil }

    /// Not wired yet: `/api/login/apple/nonce` is not on this branch (PR #488 / lane st-account-delete).
    func dataCopyAppleNonce() async -> String? { nil }

    func dataCopyRequest(requestID: String, proof: AccountProof) async -> MyDataCopyRequestResult {
        guard let context, MyDataCopyRequestID.isValid(requestID),
              let body = try? MyDataCopyRoute.requestBody(requestID: requestID, proof: proof) else { return .failed(nil) }
        do {
            let (data, _) = try await session.runtimeHTTPTransport.send(post(MyDataCopyRoute.requestPath, body: body, context: context))
            if let status = try MyDataCopyStatus.decode(data) { return .ready(status) }
            // Accepted without a body: read the status (the copy is ready at once).
            let (again, _) = try await session.runtimeHTTPTransport.send(post(MyDataCopyRoute.statusPath, body: nil, context: context))
            if let status = try MyDataCopyStatus.decode(again) { return .ready(status) }
            return .failed(nil)
        } catch let failure as MyDataCopyFailure {
            return .failed(failure)
        } catch {
            return .failed(nil) // lost answer: the page sends the same requestId once more
        }
    }

    func dataCopyDownload(requestNo: String) async -> MyDataCopyDownloadResult {
        guard let context, let body = try? MyDataCopyRoute.downloadBody(requestNo: requestNo) else { return .failed(nil) }
        // The composition transport returns the whole body (ephemeral session, no URL cache). It is written straight
        // to the protected file and dropped; a true byte stream needs a transport method (listed in the PR).
        let data: Data
        do {
            let answer = try await session.runtimeHTTPTransport.send(post(MyDataCopyRoute.downloadPath, body: body, context: context, timeout: 60))
            data = answer.0
        } catch {
            return .failed(nil)
        }
        switch MyDataCopyFile.check(data) {
        case .failure(let failure):
            return .failed(failure)
        case .malformed:
            return .failed(nil)
        case .file(let complete):
            guard let url = try? MyDataCopyFileStore.write(data, requestNo: requestNo) else { return .failed(nil) }
            var next: MyDataCopyStatus?
            if let again = try? await session.runtimeHTTPTransport.send(post(MyDataCopyRoute.statusPath, body: nil, context: context)),
               again.1 == 200 {
                next = try? MyDataCopyStatus.decode(again.0)
            }
            return .file(url, complete: complete, status: next)
        }
    }

    func dataCopyShareClosed(_ url: URL) {
        MyDataCopyFileStore.remove(url)
        MyDataCopyFileStore.purgeAll()
    }
}

/// Composition allowlist for the three data-copy routes (called from `AccountComplianceCompositionRoute.accepts`, see
/// "Shared entries"). Token, Accept and Authorization are already checked there. Bodies must be exactly the shapes in
/// `MyDataCopyRoute.acceptsBody`; the proof field sets are `AccountProofFields`, the same as 账号注销.
enum MyDataCopyTransportGlue {
    /// nil when `url` is not a data-copy route (the caller goes on), else the decision.
    static func decide(_ request: URLRequest, url: URL, baseURL: URL) -> Bool? {
        guard let path = MyDataCopyRoute.paths.first(where: { url == baseURL.appendingPathComponent($0) }) else { return nil }
        guard request.httpMethod == "POST" else { return false }
        if request.httpBody != nil && request.value(forHTTPHeaderField: "Content-Type") != "application/json" { return false }
        return MyDataCopyRoute.acceptsBody(path: path, body: request.httpBody)
    }
}
