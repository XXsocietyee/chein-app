import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import L17Topics

/// Live data for the L17Topics pages (info-guide, earnings, income-detail, earnings-analysis, template-shelf).
/// Same Core readers as the old screens:
/// - earnings: `WalletCommerceReader` → `withdrawalBalance` (api/user/info), `stages` (api/wallet/stages),
///   `ledger(.income(.all))` (api/user/balance/list) — as `WalletCommerceHomeView`.
/// - income-detail: `ledger(.income(filter), page:)` — as `WalletIncomeView`.
/// - earnings-analysis: `WalletIncomeAnalysisReader` + `WalletIncomeAnalysisPresentation` — as `WalletIncomeAnalysisView`.
/// - info-guide: `socialAccountReader.informationList()` and `discoveryTemplateHome()` — as `SocialPlayGuideView`.
/// - template-shelf: `publicTopicTemplateCatalogRequest()` and `discoveryPlayTemplates(keyword: "", packType: .single)`
///   — as `DiscoveryTemplateBrowserView`.
/// Wave 2 (pages that used to borrow another id's old screen):
/// - my-projects / project-detail: `creatorContentReader.projects(query:)` (api/project/my) — as
///   `CreatorContentProjectsView`; card writes through `MyProjectMutationFactory.makeMutator()` + `MyProjectMutationBuilder`
///   (the same gated writer the old list used; gated → `.unavailable`, nothing sent).
/// - topic-tickets / topic-detail: `topicReader.topicList` / `topicReader.topicDetail` (api/topic/list, api/topic/info-to-user).
/// - template-detail: `discoveryPlayTemplate(id:)` (api/template/info) — as `DiscoveryTemplateDetailView`.
/// - topic-template-detail / topic-preview: `discoveryTopicTemplateDetail(id:)` (public topic template detail).
/// No payout, no new endpoint.
@MainActor final class L17TopicsLive: L17TopicsData {
    private weak var session: AppSession?
    /// Topic details `l17Topic` read, by id; the self-play page starts from the same detail.
    private var details: [Int: TopicDetail] = [:]

    init(session: AppSession) {
        self.session = session
    }

    /// For `AppSession+SelfPlayStart.swift`.
    var startSession: AppSession? { session }
    func readTopic(_ id: Int) -> TopicDetail? { details[id] }

    var l17SignedIn: Bool {
        guard let session else { return false }
        return session.account != nil && session.walletHistoryReader.scope != nil
    }

    // MARK: earnings

    private func fundsStages(_ reader: WalletCommerceReader) async -> WalletFundsStages? {
        try? await reader.read { service, token in try await service.stages(token: token) }
    }

    private func incomeLedger(_ reader: WalletCommerceReader) async -> WalletPage<WalletLedgerRow>? {
        try? await reader.read { service, token in
            try await service.ledger(.income(.all), page: 1, pageSize: 20, token: token)
        }
    }

    func l17Earnings() async -> CheinLoad<L17LiveEarnings> {
        guard let session else { return .failed(message: "unavailable") }
        let reader: WalletCommerceReader = session.walletHistoryReader
        guard let owner = reader.scope?.accountID else { return .failed(message: "signed out") }
        async let stagesRead = fundsStages(reader)
        async let ledgerRead = incomeLedger(reader)
        let balance: WithdrawalBalance
        do {
            balance = try await reader.read { service, token in
                try await service.withdrawalBalance(memberID: owner, token: token)
            }
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
        var withdrawable: Double? = nil
        var pending: Double? = nil
        if let stages: WalletFundsStages = await stagesRead, stages.amountsKnown {
            withdrawable = L17TopicsLiveFormat.double(stages.withdrawable.value)
            pending = L17TopicsLiveFormat.double(stages.pendingSettlement.value)
        }
        let prefix = L17TopicsLiveFormat.monthKey(Date())
        var month: [L17LiveIncomeRow] = []
        var anyRows = false
        if let page: WalletPage<WalletLedgerRow> = await ledgerRead {
            anyRows = !page.rows.isEmpty
            month = page.rows
                .filter { $0.incomeDirection == .income && ($0.createTime ?? "").hasPrefix(prefix) }
                .map { L17TopicsLiveFormat.row($0) }
        }
        let total = L17TopicsLiveFormat.double(balance.balance.value)
        if total == 0 && !anyRows && (withdrawable ?? 0) == 0 && (pending ?? 0) == 0 {
            return .empty
        }
        let label = L17TopicsLiveFormat.monthLabel(Date())
        return .loaded(L17LiveEarnings(balance: total, withdrawable: withdrawable, pending: pending, month: month,
                                       monthZH: label.zh, monthEN: label.en))
    }

    func l17Income(filter: L17LiveIncomeFilter, page: Int) async -> CheinLoad<L17LiveIncomePage> {
        guard let session else { return .failed(message: "unavailable") }
        let reader: WalletCommerceReader = session.walletHistoryReader
        guard reader.scope != nil else { return .failed(message: "signed out") }
        let kind: WalletIncomeFilter
        switch filter {
        case .create: kind = .create
        case .brand: kind = .brand
        case .all: kind = .all
        }
        let pageSize = 20
        do {
            let result: WalletPage<WalletLedgerRow> = try await reader.read { service, token in
                try await service.ledger(.income(kind), page: max(page, 1), pageSize: pageSize, token: token)
            }
            let rows: [L17LiveIncomeRow] = result.rows.map { L17TopicsLiveFormat.row($0) }
            if rows.isEmpty && page <= 1 { return .empty }
            let loaded = (max(page, 1) - 1) * pageSize + result.rows.count
            return .loaded(L17LiveIncomePage(rows: rows, hasMore: result.hasMore(loadedCount: loaded)))
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    func l17Analysis() async -> CheinLoad<L17LiveAnalysis> {
        guard let session else { return .failed(message: "unavailable") }
        let reader: WalletCommerceReader = session.walletHistoryReader
        let model = WalletIncomeAnalysisReader()
        await model.load(reader)
        if model.requiresLogin { return .failed(message: "signed out") }
        if model.unavailable { return .failed(message: "unavailable") }
        if model.failed { return .failed(message: "failed") }
        guard let slice = model.result else { return .failed(message: "failed") }
        let now = Date()
        let currencies: [String] = WalletIncomeAnalysisPresentation.currencies(slice.rows)
        let currency: String? = currencies.contains("CNY") ? "CNY" : currencies.first
        let income = WalletIncomeAnalysisPresentation(rows: slice.rows, mode: .income, currency: currency, now: now)
        let withdrawal = WalletIncomeAnalysisPresentation(rows: slice.rows, mode: .withdrawal, currency: currency, now: now)
        let months: [String] = income.months.map { $0.id }
        let incomeSeries: [Double] = income.months.map { L17TopicsLiveFormat.double($0.amount) }
        let withdrawSeries: [Double] = withdrawal.months.map { L17TopicsLiveFormat.double($0.amount) }
        let sources: [L17LiveSource] = income.sources.map { L17LiveSource(key: $0.id, amount: L17TopicsLiveFormat.double($0.amount)) }
        if slice.rows.isEmpty && !slice.isPartial { return .empty }
        return .loaded(L17LiveAnalysis(months: months, income: incomeSeries, withdraw: withdrawSeries, sources: sources))
    }

    // MARK: info-guide

    func l17GuideDocs() async -> CheinLoad<[L17LiveDoc]> {
        guard let session else { return .failed(message: "unavailable") }
        do {
            let rows: [SocialInformation] = try await session.socialAccountReader.informationList()
            let docs: [L17LiveDoc] = rows.filter(\.isUsable).map { row in
                L17LiveDoc(id: row.id,
                           title: row.title.trimmingCharacters(in: .whitespacesAndNewlines),
                           summary: row.summary ?? "",
                           time: row.createTime ?? "",
                           paragraphs: L17TopicsLiveFormat.paragraphs(row.contents ?? ""))
            }
            return docs.isEmpty ? .empty : .loaded(docs)
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    func l17GuideGames() async -> CheinLoad<[L17LiveGame]> {
        guard let session else { return .failed(message: "unavailable") }
        guard session.isConfigured else { return .failed(message: "unavailable") }
        do {
            let home: DiscoveryTemplateHome = try await session.discoveryTemplateHome()
            let games: [L17LiveGame] = SocialGuideTemplateRows.select(home).map { L17TopicsLiveFormat.game($0) }
            return games.isEmpty ? .empty : .loaded(games)
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    // MARK: template-shelf

    func l17ShelfGames() async -> CheinLoad<[L17LiveGame]> {
        guard let session else { return .failed(message: "unavailable") }
        guard session.isConfigured else { return .failed(message: "unavailable") }
        do {
            let rows: [DiscoveryPlayTemplate] = try await session.discoveryPlayTemplates(keyword: "", packType: .single)
            let games: [L17LiveGame] = SearchDiscoveryFilterParity.shelfGames(rows).map { L17TopicsLiveFormat.game($0) }
            return games.isEmpty ? .empty : .loaded(games)
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    func l17ShelfThemes() async -> CheinLoad<[L17LiveTheme]> {
        guard let session else { return .failed(message: "unavailable") }
        guard session.isConfigured else { return .failed(message: "unavailable") }
        let request: DiscoveryReadRequest<[DiscoveryTopicTemplate]> = session.publicTopicTemplateCatalogRequest()
        do {
            let rows: [DiscoveryTopicTemplate] = try await request.read()
            let themes: [L17LiveTheme] = SearchDiscoveryFilterParity.visibleTopics(rows).map { row in
                L17LiveTheme(id: row.id,
                             name: row.name,
                             subtitle: row.subtitle,
                             productType: row.productType ?? 1,
                             minutes: (row.totalTime ?? 0) / 60,
                             chapters: row.chapterCount,
                             games: row.gameCount ?? 0)
            }
            return themes.isEmpty ? .empty : .loaded(themes)
        } catch {
            if (error as? APIError) == .unauthorized { request.onUnauthorized() }
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }
}

extension L17TopicsLive {
    // MARK: my-projects

    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]> {
        guard let session else { return .failed(message: "unavailable") }
        let reader: CreatorContentSessionReader = session.creatorContentReader
        guard reader.isAuthenticated else { return .failed(message: "signed out") }
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        let query = CreatorContentQuery(type: kind)
        guard query.isValid else { return .failed(message: "invalid") }
        do {
            let page: CreatorContentProjectPage = try await reader.projects(query: query)
            let rows: [L17LiveProject] = page.rows
                .filter { $0.bizType == kind }
                .map { L17TopicsLiveFormat.project($0) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    /// Team page phase 1 (brief §4): /api/team/my rows whose `topicId` is this route, status 0/1/2. The first running team
    /// wins, else the first recruiting or full one, in the server's order. A failed read draws no card.
    func l17MyTopicTeam(topicID: Int) async -> L17TopicTeam? {
        guard let session, topicID > 0, session.account != nil else { return nil }
        let reader: TeamCoordinator = session.makeTeamCoordinator()
        guard reader.configured else { return nil }
        await reader.loadTeams()
        guard reader.messageKey == nil, reader.authenticated else { return nil }
        let mine = reader.teams.filter { $0.topicID == topicID && [.recruiting, .full, .inProgress].contains($0.status) }
        guard let row = mine.first(where: { $0.status == .inProgress }) ?? mine.first else { return nil }
        let named = row.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let leader = (row.leaderName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let title = !named.isEmpty ? named : (!leader.isEmpty ? leader + "的队伍" : "队伍")
        let status: L17TopicTeam.Status = row.status == .inProgress ? .inProgress : (row.status == .full ? .full : .recruiting)
        let time = (row.expireTime ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return L17TopicTeam(id: row.id, title: title, status: status, joined: row.joinedCount, maxMembers: row.maxMembers,
                            timeText: time.isEmpty ? nil : time)
    }

    /// The expanded card's rows: one /api/team/info read for a team the viewer is in.
    func l17TopicTeamMembers(teamID: Int) async -> CheinLoad<[L17TopicTeamMember]> {
        guard let session, teamID > 0, session.account != nil else { return .failed(message: "") }
        let reader: TeamCoordinator = session.makeTeamCoordinator()
        guard reader.configured else { return .failed(message: "") }
        await reader.loadDetail(.id(teamID), requireMembership: true)
        guard let detail = reader.detail, detail.team.id == teamID else { return .failed(message: "") }
        return .loaded(detail.members.filter(\.identified).map {
            L17TopicTeamMember(id: $0.id, name: $0.name, captain: $0.isCaptain, avatar: L10TeamsLive.httpsImage($0.memberAvatar))
        })
    }

    // MARK: author funnel (r17-L16, `GET api/author/topic/{id}/funnel`)

    func l17OffersFunnel(topicID: Int) -> Bool {
        // 1.0: the r17-L16 retention routes follow the launch switch (CheinUnservedFeature.playExtras), then the China list.
        guard CheinUnservedFeature.playExtras.isShown, let session, topicID > 0 else { return false }
        let client = CityRetentionBridge.client(for: session)
        return client.isSignedIn && client.opens(CityRetentionRoute.funnel(topicID: topicID))
    }

    func l17Funnel(topicID: Int) async -> CheinLoad<L17LiveFunnel> {
        guard let session else { return .failed(message: "") }
        do {
            let funnel = try await CityRetentionBridge.client(for: session).funnel(topicID: topicID)
            let drop = AuthorFunnelFormatter.largestDrop(funnel)
            return .loaded(L17LiveFunnel(
                runs: funnel.runs, finished: funnel.finished, finishedRate: AuthorFunnelFormatter.percent(funnel.finished, of: funnel.runs),
                stops: funnel.nodes.map {
                    L17LiveFunnelStop(id: $0.nodeID, title: $0.title, order: $0.order, reached: $0.reached, passed: $0.passed, hints: $0.hintUsed,
                                      left: $0.dropAfter, passRate: AuthorFunnelFormatter.percent($0.passed, of: $0.reached), mostLeft: drop == $0.nodeID)
                }))
        } catch {
            return .failed(message: PlayerSafeMessage.display((error as? CityRetentionFailure)?.serverMessage) ?? "")
        }
    }

    func l17ProjectAction(_ action: L17LiveProjectAction) async -> L17LiveWriteResult {
        guard session != nil else { return .unavailable }
        let mutator: MyProjectMutating = MyProjectMutationFactory.makeMutator()
        if mutator is GatedMyProjectMutator { return .unavailable }
        let mutation: MyProjectMutation
        switch action {
        case .setOnline(let kind, let id, let online):
            guard let biz = MyProjectBiz(rawValue: kind) else { return .unavailable }
            mutation = .toggleOnline(biz: biz, id: id, currentlyOnline: !online)
        case .cancelActivity(let id):
            // Same gate as `MyProjectMutationModel.beginActivityCancel`: no refund count, no cancel.
            guard let count = await mutator.previewActivityCancel(id: id, scope: ""), count >= 0 else {
                return .failed(message: cheinLiveText("chein.live.project.refundCountFailed"))
            }
            mutation = .cancelActivity(id: id)
        case .delete(let kind, let id):
            guard let biz = MyProjectBiz(rawValue: kind) else { return .unavailable }
            mutation = .delete(biz: biz, id: id)
        case .deleteTemplate(let id):
            mutation = .deleteTemplate(id: id)
        case .setTemplateLibrary(let id, let published):
            mutation = .setTemplateLibrary(id: id, published: published)
        }
        let request: MyProjectMutationRequest = MyProjectMutationBuilder.request(for: mutation, scope: "")
        let outcome: MyProjectMutationOutcome = await mutator.perform(request)
        switch outcome {
        case .done: return .done
        case .failed(let message): return .failed(message: message)
        case .unavailable: return .unavailable
        }
    }

    // MARK: topics

    func l17Topics() async -> CheinLoad<[L17LiveTopic]> {
        guard let session else { return .failed(message: "unavailable") }
        let reader: TopicSessionReader = session.topicReader
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        do {
            let page: TopicPage = try await reader.topicList(query: TopicQuery(pageSize: 20), pageNumber: 1)
            let rows: [L17LiveTopic] = page.rows.map { L17TopicsLiveFormat.topic($0) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    func l17Topic(id: Int) async -> CheinLoad<L17LiveTopic> {
        guard let session else { return .failed(message: "unavailable") }
        let reader: TopicSessionReader = session.topicReader
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        guard id > 0 else { return .empty }
        do {
            let detail: TopicDetail = try await reader.topicDetail(id: id)
            details[id] = detail
            SelfPlayStartRuntime.shared(for: session).read(detail)
            return .loaded(L17TopicsLiveFormat.topic(detail))
        } catch {
            if (error as? APIError) == .httpStatus(404) || (error as? TopicReadFailure) == .unavailable { return .empty }
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    /// `api/play/theme/history`, the same read as the retired `TopicThemeRecordsView`. A run without a result is still
    /// being played and has no report yet.
    func l17Runs(topicID: Int, before: Int?) async -> CheinLoad<L17LiveRunPage> {
        guard let session, l17SignedIn else { return .empty }
        let reader: TopicSessionReader = session.topicReader
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        do {
            let page: TopicThemeHistoryPage = try await reader.themeHistory(topicID: topicID, beforeSessionID: before)
            return .loaded(L17LiveRunPage(runs: page.rows.compactMap { L17TopicsLiveFormat.run($0) }, next: page.nextBefore))
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    func l17SelfPlayPage(topicID: Int) -> AnyView? {
        guard let session, let detail = details[topicID], session.topicSelfPlayFlow(topic: detail) != nil else { return nil }
        return AnyView(SessionTopicSelfPlayView(session: session, topic: detail))
    }

    func l17SelfPlayRefusal(topicID: Int) -> CheinCopy? {
        guard session?.publishingSession?.role == "merchant" else { return nil }
        return CheinCopy(zh: "商家不能报名俱乐部活动", en: "Merchant accounts can't sign up for club events")
    }

    // MARK: templates

    func l17Game(id: Int) async -> CheinLoad<L17LiveGame> {
        guard let session else { return .failed(message: "unavailable") }
        guard session.isConfigured else { return .failed(message: "unavailable") }
        guard id > 0 else { return .empty }
        do {
            let read: DiscoveryPlayTemplateRead = try await session.discoveryPlayTemplateRead(id: id)
            return .loaded(L17TopicsLiveFormat.game(read.template, rating: read.extras?.rating))
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail> {
        guard let session else { return .failed(message: "unavailable") }
        guard session.isConfigured else { return .failed(message: "unavailable") }
        guard id > 0 else { return .empty }
        do {
            let detail: PublicTopicTemplateDetail = try await session.discoveryTopicTemplateDetail(id: id)
            return .loaded(L17TopicsLiveFormat.theme(detail))
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }
}

@MainActor enum L17TopicsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L17TopicsData.self, L17TopicsLive(session: session))
    }
}

/// Core → L17 value mapping helpers.
enum L17TopicsLiveFormat {
    /// r17-L24: a score from fewer than three reviews says little, so it is not shown. An older server that sends no
    /// review count keeps showing its score.
    static func rating(_ detail: TopicDetail) -> Double {
        if let count = detail.commentCount, count < 3 { return 0 }
        return detail.averageRating ?? 0
    }

    static func double(_ value: Decimal) -> Double {
        NSDecimalNumber(decimal: value).doubleValue
    }

    static func message(_ error: Error) -> String {
        String(describing: error)
    }

    private static var beijing: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = BeijingServerTime.beijing
        return calendar
    }

    /// "yyyy-MM" in Beijing time.
    static func monthKey(_ date: Date) -> String {
        let parts = beijing.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    static func monthLabel(_ date: Date) -> (zh: String, en: String) {
        let month = beijing.component(.month, from: date)
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let en = (1...12).contains(month) ? names[month - 1] : ""
        return ("\(month)月", en)
    }

    private static func day(_ text: String) -> Date? {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = BeijingServerTime.beijing
        format.dateFormat = "yyyy-MM-dd"
        return format.date(from: text)
    }

    /// Nil for a run that is still being played.
    static func run(_ row: TopicThemeRecord) -> L17LiveRun? {
        let result: L17LiveRun.Result
        switch row.title {
        case .server(let name): result = .ending(name)
        case .completed: result = .cleared
        case .ended: result = .stopped
        case .playing:
            guard row.endedAt != nil else { return nil }
            result = .stopped
        }
        var ended: Date?
        var hasTime = true
        if let raw = row.endedAt, raw.count >= 13, let millis = Int64(raw) {
            ended = Date(timeIntervalSince1970: Double(millis) / 1000)
        } else {
            switch BeijingServerTime(row.endedAt) {
            case .instant(let value): ended = value
            case .calendarDay(let text): (ended, hasTime) = (day(text), false)
            case .unknown: break
            }
        }
        return L17LiveRun(id: row.sessionID, result: result, endedAt: ended, hasTime: hasTime, scene: row.sceneName, summary: row.summary)
    }

    static func dateLabel(_ raw: String?) -> (zh: String, en: String) {
        let date: Date?
        switch BeijingServerTime(raw) {
        case .instant(let value): date = value
        case .calendarDay(let text): date = day(text)
        case .unknown: date = nil
        }
        guard let date else { return (raw ?? "", raw ?? "") }
        let calendar = beijing
        if calendar.isDate(date, inSameDayAs: Date()) { return ("今天", "Today") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: Date()), calendar.isDate(date, inSameDayAs: yesterday) {
            return ("昨天", "Yesterday")
        }
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let en = (1...12).contains(month) ? "\(names[month - 1]) \(day)" : ""
        return ("\(month)月\(day)日", en)
    }

    static func eventTitle(_ event: Int?) -> String {
        switch event {
        case 1: return cheinLiveText("chein.live.earnings.topicShare")
        case 2: return cheinLiveText("chein.live.earnings.eventShare")
        case 3: return cheinLiveText("chein.live.earnings.withdrawal")
        case 4: return cheinLiveText("chein.live.earnings.withdrawalReturned")
        case 5: return cheinLiveText("chein.live.earnings.inviteReward")
        default: return cheinLiveText("chein.live.earnings.other")
        }
    }

    static func row(_ row: WalletLedgerRow) -> L17LiveIncomeRow {
        let reason = (row.changeReason ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let amount: Decimal = row.changeBalance?.value ?? 0
        let magnitude: Double = abs(double(amount))
        let income: Bool
        switch row.incomeDirection {
        case .income: income = true
        case .expense: income = false
        case .unknown: income = amount >= 0
        }
        let date = dateLabel(row.createTime)
        return L17LiveIncomeRow(id: String(row.id),
                                event: row.eventType ?? 0,
                                title: reason.isEmpty ? eventTitle(row.eventType) : reason,
                                dateZH: date.zh,
                                dateEN: date.en,
                                income: income,
                                amount: String(format: "%.2f", magnitude))
    }

    static func game(_ row: DiscoveryPlayTemplate, rating: String? = nil) -> L17LiveGame {
        L17LiveGame(id: row.id,
                    title: row.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    summary: (row.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    minutes: row.durationMinutes ?? 0,
                    players: row.playersText ?? "",
                    difficulty: (row.difficulty ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    uses: max(row.useNum ?? 0, 0),
                    rating: rating)
    }

    static func trimmed(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "yyyy-MM-dd HH:mm" (or the day) of a server time; empty when absent.
    static func shortTime(_ raw: String?) -> String {
        let text = trimmed(raw)
        return text.count > 16 ? String(text.prefix(16)) : text
    }

    static func project(_ row: CreatorContentProject) -> L17LiveProject {
        let start = shortTime(row.startTime)
        let end = shortTime(row.endTime)
        let when: String
        if !start.isEmpty && !end.isEmpty { when = "\(start) – \(end)" }
        else { when = start.isEmpty ? end : start }
        let invite = row.projectTypeText == CreatorContentProject.pendingChapterInviteTypeText
        return L17LiveProject(id: row.sourceID,
                              kind: row.bizType,
                              title: row.title,
                              state: row.state,
                              stateText: trimmed(row.stateText),
                              when: when,
                              address: row.addressName,
                              signups: max(row.signupCount, 0),
                              views: max(row.viewCount, 0),
                              invite: invite)
    }

    /// Yuan rounded up; 0 when absent or not finite.
    static func yuan(_ amount: Decimal?) -> Int {
        guard let amount else { return 0 }
        let value = double(amount)
        guard value.isFinite, value > 0 else { return 0 }
        return Int(value.rounded(.up))
    }

    /// True when the sale deadline (or end date) is before now, in Beijing time.
    static func ended(_ raw: String?) -> Bool {
        switch BeijingServerTime(raw) {
        case .instant(let date): return date < Date()
        case .calendarDay(let day):
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.calendar = Calendar(identifier: .gregorian)
            format.timeZone = BeijingServerTime.beijing
            format.dateFormat = "yyyy-MM-dd"
            return day < format.string(from: Date())
        case .unknown: return false
        }
    }

    static func topic(_ row: TopicSummary) -> L17LiveTopic {
        let author = trimmed(row.clubName).isEmpty ? trimmed(row.merchantName) : trimmed(row.clubName)
        return L17LiveTopic(id: row.id,
                            title: trimmed(row.name),
                            subtitle: trimmed(row.introduction),
                            productType: row.productType ?? 1,
                            price: yuan(row.minimumAmount),
                            minutes: 0,
                            stops: max(row.locationCount ?? 0, 0),
                            sold: max(row.signupCount ?? 0, 0),
                            rating: 0,
                            author: author,
                            place: trimmed(row.addressName),
                            chapters: [],
                            soldOut: false,
                            ended: false,
                            signedUp: false,
                            coverURL: row.imageURL)
    }

    static func topic(_ detail: TopicDetail) -> L17LiveTopic {
        let prices: [Int] = detail.tickets.compactMap { $0.price }.map { yuan($0) }.filter { $0 > 0 }
        let price: Int = prices.min() ?? yuan(detail.selfPlayPrice)
        let chapters: [L17LiveChapter] = detail.chapters.enumerated().map { index, chapter in
            let readable: Bool = detail.chapterReadable(at: index)
            return L17LiveChapter(
                id: chapter.id,
                title: trimmed(chapter.title),
                story: readable ? trimmed(chapter.description) : "",
                stops: chapter.nodes.map { node in
                    let duration: Int = node.template?.duration ?? 0
                    return L17LiveStop(name: trimmed(node.name),
                                       address: trimmed(node.address),
                                       game: trimmed(node.template?.title),
                                       minutes: duration > 300 ? duration / 60 : max(duration, 0),
                                       nodeID: node.id)
                },
                minutes: chapter.totalTimeSeconds.flatMap { $0 > 0 ? Int((Double($0) / 60).rounded()) : nil },
                coverURL: chapter.imageSources.first { $0.hasPrefix("https://") },
                locked: !readable
            )
        }
        let visibleStops: Int = detail.chapters.reduce(0) { $0 + $1.nodes.count }
        let sold: Int = detail.tickets.reduce(0) { $0 + $1.registrants.count }
        let soldOut = !detail.tickets.isEmpty && detail.tickets.allSatisfy { $0.isSoldOut }
        return L17LiveTopic(id: detail.id,
                            title: trimmed(detail.name),
                            subtitle: trimmed(detail.subtitle ?? detail.introduction),
                            productType: detail.productType,
                            price: price,
                            minutes: max((detail.totalTimeSeconds ?? 0) / 60, 0),
                            // `locationCount` 0 with listed stops is a missing count, not an empty route.
                            stops: max(detail.locationCount ?? 0, visibleStops),
                            sold: sold,
                            rating: rating(detail),
                            author: publisherName(detail),
                            place: trimmed(detail.addressName),
                            chapters: chapters,
                            soldOut: soldOut,
                            ended: ended(detail.saleEndAt ?? detail.endDate),
                            signedUp: detail.isSignUp,
                            coverURL: detail.imageURL,
                            selfPlayPrice: selfPlayPrice(detail),
                            tickets: detail.tickets.map { ticket in
                                L17LiveTicket(id: ticket.id,
                                              name: trimmed(ticket.name),
                                              price: yuan(ticket.price),
                                              time: [trimmed(ticket.startTime), trimmed(ticket.endTime)].filter { !$0.isEmpty }.joined(separator: " – "),
                                              remaining: ticket.remaining,
                                              soldOut: ticket.isSoldOut)
                            },
                            km: detail.totalMileage ?? 0,
                            difficulty: detail.difficulty ?? "",
                            reviews: detail.commentCount ?? 0)
    }

    /// `contentPublisherName`, else the club; a platform topic with none is 城瘾官方.
    static func publisherName(_ detail: TopicDetail) -> String {
        let named = [detail.publisher?.name, detail.clubName].map(trimmed).first { !$0.isEmpty }
        if let named { return named }
        return detail.contentPublisherType?.uppercased() == "PLATFORM" ? "城瘾官方" : ""
    }

    /// Yuan; nil unless the topic has self-play with a known price.
    static func selfPlayPrice(_ detail: TopicDetail) -> Int? {
        guard detail.selfPlay == 1, let price = detail.selfPlayPrice else { return nil }
        return yuan(price)
    }

    static func theme(_ detail: PublicTopicTemplateDetail) -> L17LiveThemeDetail {
        let chapters: [L17LiveChapter] = detail.chapters.map { chapter in
            L17LiveChapter(
                id: chapter.id,
                title: trimmed(chapter.name),
                story: trimmed(chapter.description),
                stops: chapter.nodes.map { node in
                    L17LiveStop(name: trimmed(node.name),
                                address: trimmed(node.addressName),
                                game: trimmed(node.game),
                                minutes: max(node.duration ?? 0, 0))
                }
            )
        }
        let theme = L17LiveTheme(id: detail.id,
                                 name: trimmed(detail.name),
                                 subtitle: trimmed(detail.subtitle),
                                 productType: detail.productType ?? 1,
                                 minutes: max((detail.totalTime ?? 0) / 60, 0),
                                 chapters: detail.chapters.count,
                                 games: detail.templateCount ?? detail.games.count)
        let author = detail.isOfficial ? "" : trimmed(detail.author)
        return L17LiveThemeDetail(theme: theme, author: author, chapters: chapters)
    }

    /// Plain-text paragraphs from the article body (rich text from the CMS).
    static func paragraphs(_ contents: String) -> [String] {
        var text = contents
        for tag in ["<br>", "<br/>", "<br />", "</p>", "</div>", "</li>", "</h1>", "</h2>", "</h3>"] {
            text = text.replacingOccurrences(of: tag, with: "\n", options: .caseInsensitive)
        }
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities: [(String, String)] = [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&amp;", "&")]
        for (entity, value) in entities {
            text = text.replacingOccurrences(of: entity, with: value)
        }
        return text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
