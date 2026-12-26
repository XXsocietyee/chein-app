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
    /// 用这个模板, by account and theme: the model keeps the request id of an unanswered copy and the draft of a made one,
    /// so leaving the page and tapping again never makes a second copy.
    private var themeUses: [String: TopicTemplateUseModel] = [:]

    init(session: AppSession) {
        self.session = session
    }

    /// For `AppSession+SelfPlayStart.swift`.
    var startSession: AppSession? { session }
    func readTopic(_ id: Int) -> TopicDetail? { details[id] }

    var l17AccountKey: String? { session?.account.map { String($0.id) } }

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
        // Empty only on a zero the server sent: a balance it did not send is shown as a dash, never as 还没有收益.
        if balance.balanceSent && total == 0 && !anyRows && (withdrawable ?? 0) == 0 && (pending ?? 0) == 0 {
            return .empty
        }
        let label = L17TopicsLiveFormat.monthLabel(Date())
        return .loaded(L17LiveEarnings(balance: total, withdrawable: withdrawable, pending: pending, month: month,
                                       monthZH: label.zh, monthEN: label.en, currency: balance.currency,
                                       balanceSent: balance.balanceSent))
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
        return .loaded(L17LiveAnalysis(months: months, income: incomeSeries, withdraw: withdrawSeries, sources: sources,
                                       currency: currency))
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

/// topic-detail 评价 (TopicReviews.swift) and stop places (TopicStopMap.swift), with the old screen's code:
/// - list: `api/comment/list` owner_type 1 (`TopicReviewListClient.fields` / `.decode`, as `topicAllReviewsReader`), by page;
/// - 发布评价: `session.contextualReviews` (`ContextualReviewCoordinator`, `api/comment/add`, one request id per draft,
///   a lost answer stays locked), as `ContextualReviewComposer`;
/// - photos: `PlayerContentImageUploader` (`api/common/uploadOSS`), as the review composer's photo row;
/// - a stop's point: the theme's last `topicDetail`, only for a chapter `chapterReadable` lets this player read.
/// Each control is offered only where `RegionalConfiguration.showsRoute` offers its route (none in the US build).
extension L17TopicsLive: L17TopicReviewsData, L17TopicStopMapData {
    private static let reviewPageSize = 20

    private func showsReviewRoute(_ path: String) -> Bool {
        session?.regionalConfiguration?.showsRoute(path) == true
    }

    var l17ReviewsOpen: Bool {
        session?.regionalConfiguration?.apiConfiguration != nil && showsReviewRoute("/" + TopicReviewListClient.path)
    }

    func l17ReviewWriteOpen(topicID: Int) -> Bool {
        guard topicID > 0, showsReviewRoute("/api/comment/add"), let host: ContextualReviewHost = session?.contextualReviews else { return false }
        return host.coordinator(.topic(topicID)).writer.isConfigured
    }

    var l17ReviewPhotosOpen: Bool {
        showsReviewRoute("/api/common/uploadOSS") && session?.makePlayerContentImageUploader() != nil
    }

    func l17ReviewSummary(topicID: Int) -> L17LiveReviewSummary? {
        guard let detail: TopicDetail = details[topicID] else { return nil }
        return L17LiveReviewSummary(average: detail.reviews.averageRating, count: detail.reviews.commentCount)
    }

    func l17Reviews(topicID: Int, page: Int) async -> CheinLoad<L17LiveReviewPage> {
        guard let session, topicID > 0, page > 0, l17ReviewsOpen,
              let configuration: APIConfiguration = session.regionalConfiguration?.apiConfiguration else { return .failed(message: "unavailable") }
        var fields: [String: String] = TopicReviewListClient.fields(topicID: topicID)
        fields["pageNum"] = String(page)
        fields["pageSize"] = String(Self.reviewPageSize)
        let token: String? = session.token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
        let url: URL = configuration.baseURL.appendingPathComponent(TopicReviewListClient.path)
        guard let request: URLRequest = try? AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: token) else {
            return .failed(message: "unavailable")
        }
        let transport: any HTTPTransport = session.runtimeHTTPTransport
        let data: Data
        let status: Int
        do { (data, status) = try await transport.send(request) } catch { return .failed(message: "network") }
        guard (200..<300).contains(status) else { return .failed(message: "unavailable") }
        guard case .loaded(let rows) = TopicReviewListClient.decode(data) else { return .failed(message: "unavailable") }
        // A blocked person's reviews are not listed. The row carries no member id, so the name decides (as the old list).
        let safety = session.makeUGCSafetyContext()
        let reviews: [L17LiveReview] = rows.enumerated()
            .filter { _, row in !safety.isBlocked(memberID: nil, authorName: row.authorName) }
            .map { index, row in L17TopicsLiveFormat.review(row, page: page, index: index) }
        if reviews.isEmpty && page == 1 { return .empty }
        return .loaded(L17LiveReviewPage(reviews: reviews, more: rows.count >= Self.reviewPageSize))
    }

    func l17PostReview(topicID: Int, rating: Int, text: String, photos: [String]) async -> L17ReviewWriteResult {
        guard let session, session.isSignedIn else { return .signIn }
        guard topicID > 0, showsReviewRoute("/api/comment/add"), let host: ContextualReviewHost = session.contextualReviews else { return .unavailable }
        let owner: ContextualReviewCoordinator = host.coordinator(.topic(topicID))
        guard owner.writer.isConfigured else { return .unavailable }
        guard let expected: ContextualReviewSession = owner.writer.session else { return .signIn }
        // After a lost answer the same button sends again under the first request id: never a second review.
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
        guard draft.isValid else { return .refused(reason: nil) }
        if resends { await owner.resend(draft, expected: expected) } else { await owner.submit(draft, expected: expected) }
        guard owner.writer.session == expected else { return .unconfirmed }
        switch owner.state {
        case .acknowledged: return owner.keptEarlierReview ? .already : .posted
        case .rejected: return .refused(reason: owner.refusalMessage ?? "")
        case .notSent: return .refused(reason: nil)
        case .unknown, .idle, .submitting: return .unconfirmed
        }
    }

    func l17UploadReviewPhoto(_ data: Data) async -> L17ReviewPhotoResult {
        guard let session, session.isSignedIn, let account: Int = session.account?.id else { return .signIn }
        guard l17ReviewPhotosOpen, let uploader: PlayerContentImageUploader = session.makePlayerContentImageUploader(),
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

    func l17StopPlace(topicID: Int, nodeID: Int) -> L17LiveStopPlace? {
        guard nodeID > 0, let detail: TopicDetail = details[topicID] else { return nil }
        for (index, chapter) in detail.chapters.enumerated() {
            guard let node: TopicNode = chapter.nodes.first(where: { $0.id == nodeID }) else { continue }
            // A chapter the server keeps from this player keeps its stops' places too.
            guard detail.chapterReadable(at: index), let latitude = node.latitude, let longitude = node.longitude else { return nil }
            return L17LiveStopPlace(nodeID: node.id, name: L17TopicsLiveFormat.trimmed(node.name),
                                    address: L17TopicsLiveFormat.trimmed(node.address), latitude: latitude, longitude: longitude)
        }
        return nil
    }
}

extension L17TopicsLive {
    // MARK: my-projects

    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]> {
        guard let session else { return .failed(message: "unavailable") }
        if kind == "template" { return await ownTemplates(session) }
        let reader: CreatorContentSessionReader = session.creatorContentReader
        guard reader.isAuthenticated else { return .failed(message: "signed out") }
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        do {
            let page: CreatorContentProjectPage = try await reader.projects(query: CreatorContentQuery())
            let rows: [L17LiveProject] = page.rows(kind: kind)
                // 受邀 opens the merchant pages: no card while the merchant center is off.
                .filter { PlayerLaunch.merchantCenterEnabled || $0.projectTypeText != CreatorContentProject.pendingChapterInviteTypeText }
                .map { L17TopicsLiveFormat.project($0) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    /// My own play templates, from the own shelf (the project list only knows theme templates, whose ids are themes).
    private func ownTemplates(_ session: AppSession) async -> CheinLoad<[L17LiveProject]> {
        guard session.isSignedIn, let account = session.account?.id else { return .failed(message: "signed out") }
        let reader: TemplateOwnShelfReader = session.templateShelfCoordinator().shelfReader
        reader.operationScope = nil
        guard await reader.refreshAll(), session.account?.id == account else { return .failed(message: "") }
        let rows: [L17LiveProject] = reader.rows.map { row in
            let state: TemplateOwnShelfStateProjection = reader.rowStates[row.id] ?? .unknown
            return L17LiveProject(id: row.id, kind: "template", title: row.title,
                                  state: state.projectState(publishStatus: row.publishStatus), stateText: "",
                                  when: "", address: nil, signups: 0, views: 0, invite: false,
                                  cover: L17LiveCover.address(row.imgUrl), signupsKnown: false, viewsKnown: false)
        }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    /// The same gate `l17ProjectAction` answers `.unavailable` behind: the writer answers only while signed in.
    var l17ProjectWrites: Bool { session?.isSignedIn == true && MyProjectMutationFactory.isLive }

    /// 取消活动 (a refund): the writer's own rule (signed in, China, reviewed host, refund switch); the US has none.
    var l17CancelActivity: Bool { l17ProjectWrites && MyProjectMutatorInstall.cancelOpen(session) }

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
        if mutation.publishes { guard AgeSessionGate.shared.enter(.studioPublishing) else { return .unavailable } }
        let request: MyProjectMutationRequest = MyProjectMutationBuilder.request(for: mutation, scope: "")
        let outcome: MyProjectMutationOutcome = await mutator.perform(request)
        switch outcome {
        case .done:
            if case .delete(let kind, let id) = action, kind == MyProjectBiz.topic.rawValue { forgetThemeUses(ofDraft: id) }
            return .done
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
            let asked: Int? = session.account?.id
            let detail: TopicDetail = try await reader.topicDetail(id: id)
            // Another account meanwhile: its read is not this one's (isOwner, betaFlag belong to the viewer).
            guard session.account?.id == asked else { return .failed(message: "unavailable") }
            details[id] = detail
            L17TopicLineupLiveStore.readBy[id] = asked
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
        // waysin-1226: a 带票分享 link's club source goes into the order body, as on the old theme page.
        let source: TopicClubShareLink? = TopicTicketSourceHandoff.shared.source(topicID: topicID, accountID: session.account?.id)
        return AnyView(SessionTopicSelfPlayView(session: session, topic: detail, ticketSource: source))
    }

    /// Signed in: the same check `l17SelfPlayPage` makes, without building the page (the flow it creates is retained per
    /// account). Signed out: the app-wide sale switch, so 免费开玩 asks to sign in only where self-play is on sale.
    func l17SelfPlayOpens(topicID: Int) -> Bool {
        guard let session, let detail = details[topicID] else { return false }
        guard session.publishingSession != nil else { return session.topicSelfPlayOnSale }
        return session.topicSelfPlayFlow(topic: detail) != nil
    }

    func l17SelfPlayRefusal(topicID: Int) -> CheinCopy? {
        guard session?.publishingSession?.role == "merchant" else { return nil }
        return CheinCopy(zh: "商家不能报名俱乐部活动", en: "Merchant accounts can't sign up for club events")
    }

    // MARK: templates

    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame> {
        guard let session else { return .failed(message: "unavailable") }
        guard session.isConfigured else { return .failed(message: "unavailable") }
        guard id > 0 else { return .empty }
        if own {
            // One of my own templates: the member-template id, read with `api/template/myinfo` (never the library).
            guard let memberID = MemberPlayTemplateID(rawValue: id) else { return .empty }
            do {
                let detail: MemberTemplateDetail = try await session.makeOwnedMemberTemplateReader().memberTemplate(id: memberID)
                return .loaded(L17TopicsLiveFormat.game(detail.overview))
            } catch is TemplateAuthoringRejection {
                // The server refused its author (模版已下架 / 审核未通过 / 审核中): the page keeps the row's facts.
                return .empty
            } catch APIError.businessCode(_) {
                return .empty
            } catch {
                // No answer: the page's 加载失败 with 重试.
                return .failed(message: L17TopicsLiveFormat.message(error))
            }
        }
        do {
            let read: DiscoveryPlayTemplateRead = try await session.discoveryPlayTemplateRead(id: id)
            return .loaded(L17TopicsLiveFormat.game(read.template, rating: read.extras?.rating))
        } catch let refusal as DiscoveryTemplateUnavailable where !refusal.retryable {
            // The server's own answer: taken down, deleted or never there. The page's 链接已失效, not a 重试 that fails again.
            return .empty
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }

    /// 复制为新模板: the copy 仅为本站另存副本 makes (`author-myinfo`, then `POST api/template/draft`), personal scope.
    /// The source read rides the composition transport (play grant); the draft goes only through the 创建玩法 sender
    /// (`makeL18TemplateWriteSend`), the one Release gate that admits `api/template/draft`. Without it nothing is sent.
    func l17CopyTemplate(id: Int) async -> L17TemplateCopyResult {
        guard let session, session.isSignedIn, let context = session.currentRuntimeDependencyContext,
              let approval = session.composition.templateAuthoringOriginalSubmitApproval(context),
              let draftSend = session.compositionTransport.makeL18TemplateWriteSend(context: context, approval: approval,
                  path: TemplateAdoptionService.templateDraftPath,
                  currentRuntime: { [weak session] in session?.currentRuntimeDependencyContext }) else { return .sourceUnavailable }
        let transport = L17TemplateCopyTransport(reads: session.compositionTransport, draftPath: TemplateAdoptionService.templateDraftPath,
                                                 draftSend: draftSend)
        let client = PlayerCapabilityClient(context: context, transport: transport)
        return await L17TemplateCopy.run { try await TemplateAdoptionService(client: client).copyForNode(sourceID: id, scope: "") }
    }

    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail> {
        guard let session else { return .failed(message: "unavailable") }
        guard session.isConfigured else { return .failed(message: "unavailable") }
        guard id > 0 else { return .empty }
        do {
            let detail: PublicTopicTemplateDetail = try await session.discoveryTopicTemplateDetail(id: id)
            return .loaded(L17TopicsLiveFormat.theme(detail))
        } catch let refusal as DiscoveryTemplateUnavailable where !refusal.retryable {
            // Taken down, deleted or never there (the server said so): the page's missing state, not 重试.
            return .empty
        } catch {
            return .failed(message: L17TopicsLiveFormat.message(error))
        }
    }
}

extension L17TopicsLive {
    // MARK: 用这个模板 (mini-program topic-use-flow.js; the same writer as `TopicTemplateUseSection`)

    var l17ThemeUseOpen: Bool { TopicTemplateUseFactory.isLive }

    /// 用这个模板 keeps the draft its copy made, so a second tap opens it instead of copying again. Once that draft is
    /// deleted, the kept copy goes too: the next tap makes a new copy instead of opening a draft that is gone (#1361).
    private func forgetThemeUses(ofDraft topicID: Int) {
        guard topicID > 0 else { return }
        var keys: [String] = []
        for (key, model) in themeUses where model.copiedReceipt?.topicId == topicID { keys.append(key) }
        for key in keys { themeUses[key] = nil }
    }

    func l17UseTheme(id: Int) async -> L17ThemeUseResult {
        guard let session, let account = session.account, l17SignedIn else { return .signIn }
        guard id > 0, TopicTemplateUseFactory.isLive else { return .refused(message: nil) }
        let key: String = "\(account.id)-\(id)"
        let model: TopicTemplateUseModel = themeUses[key] ?? TopicTemplateUseModel(writer: TopicTemplateUseFactory.makeUser(), readOnly: false)
        themeUses[key] = model
        guard model.state != .using else { return .busy }
        await SessionOfflineSyncModel.shared.performWriteOptIn(session: session, routes: ["/api/template/topic-template/use"]) {
            await model.use(id: id, scope: nil)
        }
        return L17ThemeUseMapping.result(model.state)
    }
}

/// Core's use state as the page's answer. Only the server's code 200 with a draft is a copy; only its refusal is refused.
enum L17ThemeUseMapping {
    static func result(_ state: TopicTemplateUseState) -> L17ThemeUseResult {
        switch state {
        case .copied(let receipt): return .copied(topicID: receipt.topicId)
        case .failed(let message): return .refused(message: message)
        case .using: return .busy
        case .readOnly, .unavailable: return .refused(message: nil)
        case .unknown, .idle: return .unconfirmed
        }
    }
}

@MainActor enum L17TopicsLiveRegistration {
    static func register(_ session: AppSession) {
        // 我的项目 上架 / 下架 / 删除 go through the app's writer (it answers only while signed in).
        CloudB3SessionBridge.installMyProjectMutator(for: session)
        CheinData.register(L17TopicsData.self, L17TopicsLive(session: session))
    }
}

/// topic-detail 游玩记录 and its 战报 card (GATE E1): exactly `GET api/play/theme/history?topicId=&limit=[&beforeSessionId=]`
/// and `GET api/play/theme/card?sessionId=`, as `TopicService.themeHistory` / `themeCard` build them, with the signed-in
/// player's own token and no body (`ApiThemeRuntimeController`, the member's own sessions only). Nothing else.
enum ReviewedThemeHistoryReadRoute {
    static let historyPath = "api/play/theme/history"
    static let cardPath = "api/play/theme/card"

    static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool {
        guard let token, AuthRequestBuilder.isValidToken(token),
              request.httpMethod == "GET", request.httpBody == nil, request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true,
              request.value(forHTTPHeaderField: "Cookie") == nil,
              request.value(forHTTPHeaderField: "Proxy-Authorization") == nil,
              let url = request.url, url.fragment == nil,
              url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil,
              let items = parts.queryItems, !items.isEmpty else { return false }
        var values: [String: String] = [:]
        for item in items {
            guard values[item.name] == nil, let value = item.value, positive(value) else { return false }
            values[item.name] = value
        }
        let names: Set<String> = Set(values.keys)
        if parts.path == baseURL.appendingPathComponent(historyPath).path {
            return names == ["topicId", "limit"] || names == ["topicId", "limit", "beforeSessionId"]
        }
        if parts.path == baseURL.appendingPathComponent(cardPath).path {
            return names == ["sessionId"]
        }
        return false
    }

    private static func positive(_ text: String) -> Bool {
        guard (1...19).contains(text.count), text.first != "0", text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        return Int64(text).map { $0 > 0 } ?? false
    }
}

/// 复制为新模板: the draft write goes to its own approved sender, every other request (the `author-myinfo` read) to the
/// composition transport. A request for the draft path never reaches the general transport, which refuses it in Release.
struct L17TemplateCopyTransport: HTTPTransport {
    let reads: any HTTPTransport
    let draftPath: String
    let draftSend: (URLRequest) async throws -> (Data, Int)

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        let path: String = request.url?.path ?? ""
        if path.hasSuffix("/" + draftPath) {
            return try await draftSend(request)
        }
        return try await reads.send(request)
    }
}

/// 复制为新模板 of an own template: Core's copy failures as the page's three outcomes. One call is one copy.
enum L17TemplateCopy {
    static func run(_ copy: () async throws -> Int) async -> L17TemplateCopyResult {
        do {
            let id: Int = try await copy()
            return id > 0 ? .copied(id: id) : .unconfirmed
        } catch let failure as ProjectEditSharedTemplate.CopyFailure {
            switch failure {
            case .sourceUnavailable: return .sourceUnavailable
            case .rejected: return .rejected
            case .unconfirmed: return .unconfirmed
            }
        } catch {
            return .unconfirmed
        }
    }
}

/// Core → L17 value mapping helpers.
enum L17TopicsLiveFormat {
    /// A ticket's session in the zone of its event (CheinZone rule 2), as on the event page and in checkout.
    static func ticketTime(start: String?, end: String?, zone: TimeZone = CheinZone.eventFallback()) -> String {
        [start, end].map { CheinZone.wallText(($0 ?? "").trimmingCharacters(in: .whitespacesAndNewlines), in: zone) }
            .filter { !$0.isEmpty }.joined(separator: " – ")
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

    /// 今天 / 昨天 / `12月3日` in the phone's zone (the server's text is China time); nothing for an unreadable value.
    static func dateLabel(_ raw: String?, now: Date = Date(), zone: TimeZone = .current) -> (zh: String, en: String) {
        switch BeijingServerTime(raw) {
        case .instant(let value): return L17LiveDay.label(value, timed: true, now: now, zone: zone)
        case .calendarDay(let text): return L17LiveDay.label(day(text), timed: false, now: now, zone: zone)
        case .unknown: return ("", "")
        }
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
        // No amount from the server: the row shows none (never 0.00).
        let sent: Decimal? = row.changeBalance?.value
        let amount: Decimal = sent ?? 0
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
                                amount: sent == nil ? "" : String(format: "%.2f", magnitude),
                                currency: row.currency)
    }

    static func game(_ row: DiscoveryPlayTemplate, rating: String? = nil) -> L17LiveGame {
        let scenes = lines(row.usageLocation, splitOn: "\n,，、;；")
        return L17LiveGame(id: row.id,
                    title: row.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    summary: (row.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    minutes: row.durationMinutes ?? 0,
                    players: row.playersText ?? "",
                    difficulty: (row.difficulty ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    uses: max(row.useNum ?? 0, 0),
                    rating: rating,
                    rules: lines(row.ruleInstructions, splitOn: "\n"),
                    method: verification(row.verification),
                    question: optionalText(row.questionName),
                    scenes: scenes,
                    scenesEN: scenes.map(sceneEnglish),
                    materials: lines(row.requiredMaterials, splitOn: "\n,，、;；"))
    }

    /// A server text list split into its non-empty items; empty when the read omitted it.
    static func lines(_ raw: String?, splitOn separators: String) -> [String] {
        // "\r\n" is one Character in Swift, so Windows line ends are listed on their own.
        var marks = Set(separators)
        marks.formUnion(["\r\n", "\r"])
        return (raw ?? "").split(whereSeparator: { marks.contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// A place type the app knows (`MerchantTemplateVenueChoice`) in English, from its catalog entry; any other
    /// value as the server sent it.
    static func sceneEnglish(_ raw: String) -> String {
        guard let choice = MerchantTemplateVenueChoice(rawValue: raw) else { return raw }
        return appLocalized(String.LocalizationValue(stringLiteral: choice.titleKey), locale: Locale(identifier: "en_US"))
    }

    static func optionalText(_ raw: String?) -> String? {
        let text = trimmed(raw)
        return text.isEmpty ? nil : text
    }

    /// The check method the server named; nil for none, an unknown code or no value.
    static func verification(_ value: DiscoveryVerification?) -> String? {
        guard let value else { return nil }
        switch value {
        case .text: return cheinLiveText("discovery.verification.text")
        case .photo: return cheinLiveText("discovery.verification.photo")
        case .choice: return cheinLiveText("discovery.verification.choice")
        case .shopQR: return cheinLiveText("discovery.verification.shopQR")
        case .gps: return cheinLiveText("discovery.verification.gps")
        case .preferences: return cheinLiveText("discovery.verification.preferences")
        case .sensor: return cheinLiveText("discovery.verification.sensor")
        case .none, .other: return nil
        }
    }

    static func trimmed(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// One `api/comment/list` row for topic-detail 评价. A row without a server id gets a page-local id and no report.
    static func review(_ row: TopicReview, page: Int, index: Int) -> L17LiveReview {
        let id: String = row.id.map { "c\($0)" } ?? "p\(page)-\(index)"
        let when: String = String(trimmed(row.createTime).prefix(10))
        return L17LiveReview(id: id, commentID: row.id, author: trimmed(row.authorName), when: when, rating: row.rating ?? 0,
                             verified: row.verified, text: trimmed(row.displayText), spoiler: row.isSpoiler,
                             photos: row.photos.filter { $0.hasPrefix("https://") })
    }

    /// `place`: the row's `timezone`, `startAtUtc`, `endAtUtc` (empty while `CreatorContentProject` does not carry them).
    static func project(_ row: CreatorContentProject, zone: TimeZone = .current, place: PlaceTimeFields = .empty) -> L17LiveProject {
        // The approved forms (`12月13日 – 1月31日`, `12月12日 19:30`), China days for a route, an event in the phone's zone;
        // with a known place zone, the time at the place (`L17LiveWhen.label(…place:)`).
        let at: L17LivePlace = L17LivePlace(timezone: place.timezone, startAtUtc: place.startAtUtc, endAtUtc: place.endAtUtc)
        let when: (zh: String, en: String) = L17LiveWhen.label(start: row.startTime, end: row.endTime, kind: row.bizType, zone: zone, place: at)
        let invite = row.projectTypeText == CreatorContentProject.pendingChapterInviteTypeText
        return L17LiveProject(id: row.sourceID,
                              kind: row.bizType,
                              title: row.title,
                              state: row.state,
                              stateText: trimmed(row.stateText),
                              when: when.zh,
                              address: row.addressName,
                              signups: max(row.signupCount, 0),
                              views: max(row.viewCount, 0),
                              invite: invite,
                              // As the topic reads take theirs: the first https picture; blank or relative: none.
                              cover: L17LiveCover.address(row.cover),
                              whenEN: when.en,
                              // A count the server did not send is left out, never shown as 0.
                              signupsKnown: row.signupCountFact != .unknown,
                              viewsKnown: row.viewCountFact != .unknown)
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
                            rating: detail.averageRating ?? 0,
                            author: publisherName(detail),
                            place: trimmed(detail.addressName),
                            chapters: chapters,
                            soldOut: soldOut,
                            ended: PlaceTimeLive.routeEnded(detail) ?? ended(detail.saleEndAt ?? detail.endDate),
                            signedUp: detail.isSignUp,
                            coverURL: detail.imageURL,
                            selfPlayPrice: selfPlayPrice(detail),
                            tickets: detail.tickets.map { ticket in
                                L17LiveTicket(id: ticket.id,
                                              name: trimmed(ticket.name),
                                              price: yuan(ticket.price),
                                              time: PlaceTimeLive.ticketTime(PlaceTimeLive.fields(ticket.placeTime, parent: detail.placeTime), start: ticket.startTime, end: ticket.endTime) ?? L17TopicsLiveFormat.ticketTime(start: ticket.startTime, end: ticket.endTime),
                                              remaining: ticket.remaining,
                                              soldOut: ticket.isSoldOut)
                            },
                            km: detail.totalMileage ?? 0)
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

// MARK: - topic-detail player actions (CheinUI L17Topics/TopicPlayerActions.swift)

/// What the actions below read last: a later account never sees an earlier one's session. The 收藏 host belongs to one
/// sign-in (it is fenced to the session it was made in), so signing in again as the same account makes a new one.
@MainActor private enum L17TopicActionsLiveStore {
    static var favorite: (revision: UInt64, host: TopicFavoriteHost)?
    static var sessions: [Int: (account: Int?, detail: ActivityDetail)] = [:]
}

// MARK: - topic-detail 合作伙伴, author, author actions (CheinUI L17Topics/Topics.swift `L17TopicLineupData`)

/// The account each theme read belongs to: the author facts of one account never show for another.
@MainActor private enum L17TopicLineupLiveStore {
    static var readBy: [Int: Int?] = [:]
}

/// As `TopicDetailView`: the lineup from `TopicXcxFacts.lineup` (club → club-detail, shop → `PublicMerchantHomeView`,
/// read-only context), 转为正式主题 and 移交给俱乐部承接 through the publisher lifecycle coordinator the old page's
/// `popupCloseActions` use, the author's clubs from `loadSettingsClubEntry` (`api/club/my`). No new endpoint.
extension L17TopicsLive: L17TopicLineupData {
    /// The theme read last, when it was read by the account signed in now.
    private func viewerDetail(_ topicID: Int) -> TopicDetail? {
        guard let session, let detail = details[topicID], let reader = L17TopicLineupLiveStore.readBy[topicID],
              reader == session.account?.id else { return nil }
        return detail
    }

    func l17Partners(topicID: Int) -> [L17LivePartner] {
        guard let detail = viewerDetail(topicID) else { return [] }
        let clubs: Bool = chinaReviewed && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/club/detail")
        let shops: Bool = chinaReviewed && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/merchant/public-home")
            && session?.readOnlyPublicMerchantHomeContext.reader.isConfigured == true
        let members: [TopicXcxFacts.LineupMember] = TopicXcxFacts.lineup(detail)
        return members.map { (member: TopicXcxFacts.LineupMember) -> L17LivePartner in
            switch member.kind {
            case .club:
                return L17LivePartner(kind: .club, serverID: member.targetID, name: member.name, opens: clubs && member.targetID > 0)
            case .merchant:
                let owner: PublicMerchantOwnerID? = PublicMerchantOwnerID(member.targetID)
                return L17LivePartner(kind: .shop, serverID: member.targetID, name: member.name, opens: shops && owner != nil)
            }
        }
    }

    func l17ShopPage(memberID: Int) -> AnyView? {
        guard let session, chinaReviewed, let owner = PublicMerchantOwnerID(memberID) else { return nil }
        let context: PublicMerchantHomeContext = session.readOnlyPublicMerchantHomeContext
        guard context.reader.isConfigured else { return nil }
        return AnyView(L17TopicShopSheet(owner: owner, context: context).environmentObject(session))
    }

    func l17AuthorMemberID(topicID: Int) -> Int? {
        guard chinaReviewed, ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/user/public-info"),
              let detail = viewerDetail(topicID), !detail.isOwner,
              detail.contentPublisherType?.uppercased() == "MEMBER" else { return nil }
        return detail.ownerMemberID
    }

    func l17OwnerFacts(topicID: Int) -> L17LiveOwnerFacts {
        guard chinaReviewed, let session, session.account != nil, let detail = viewerDetail(topicID), detail.isOwner,
              let grants = session.publisherLifecycleContext?.client.grants else { return .hidden }
        let graduates: Bool = detail.betaFlag == 1 && grants.graduation != nil
            && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/topic/beta/graduate")
        let transfers: Bool = grants.ownership != nil
            && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/topic/transfer-to-club")
            && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/club/my")
        return L17LiveOwnerFacts(graduates: graduates, transfers: transfers)
    }

    func l17HostClubs() async -> L17HostClubsRead {
        guard let session, let account = session.account?.id else { return .failed }
        let outcome: SettingsClubPickerOutcome = await session.loadSettingsClubEntry()
        guard session.account?.id == account else { return .failed }
        switch outcome {
        case .chooseClub(let clubs): return .clubs(clubs.map { L17LiveHostClub(id: $0.id, name: $0.name) })
        case .openClub(let club): return .clubs([L17LiveHostClub(id: club.id, name: club.name)])
        case .applyForHost: return .clubs([])
        case .failed: return .failed
        }
    }

    func l17Graduate(topicID: Int) async -> L17OwnerWrite {
        await lifecycleWrite(.graduate(topicID: topicID), topicID: topicID)
    }

    func l17Transfer(topicID: Int, clubID: Int) async -> L17OwnerWrite {
        await lifecycleWrite(.transfer(topicID: topicID, clubID: clubID), topicID: topicID)
    }

    /// `AppSession.popupCloseActions` graduate / transfer, keeping 未发送 apart from 结果未知: prepare reads the owner's
    /// authority, confirm sends the one write (its pending journal refuses a second send while one is unanswered).
    private func lifecycleWrite(_ action: PublisherLifecycleAction, topicID: Int) async -> L17OwnerWrite {
        guard let session, let account = session.account?.id, let context = session.publisherLifecycleContext else { return .notSent }
        let coordinator: PublisherLifecycleCoordinator = context.coordinator
        let review: PublisherLifecycleReview
        do {
            _ = try PublishedResource(kind: .topic, value: topicID)
            review = try await coordinator.prepare(action)
        } catch PublisherLifecycleError.forbidden {
            return .refused(nil)
        } catch PublisherLifecycleError.rejected(let message) {
            return .refused(message)
        } catch {
            return .notSent
        }
        guard session.account?.id == account else { return .notSent }
        let outcome: PublisherLifecycleOutcome = await coordinator.confirm(review, consequentialApproval: true)
        switch outcome {
        case .acknowledged(_, let newTopicID): return .done(newTopicID: newTopicID)
        case .rejected(let message): return .refused(message)
        case .notSent: return .notSent
        case .unknown: return .unclear
        }
    }
}

/// A partner shop from 合作伙伴: the app's public shop page, read-only (no NPC chat, no writes), in its own sheet.
private struct L17TopicShopSheet: View {
    let owner: PublicMerchantOwnerID
    let context: PublicMerchantHomeContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PublicMerchantHomeView(target: .ownerMemberID(owner), context: context)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { dismiss() } } }
        }
        .cyPushedChrome(domain: .player)
    }
}

/// 收藏 as `TopicDetailView` (`api/topic/like`, readback through `api/topic/like_list`), 场次 → 票种 → 报名 as
/// `TopicSessionSelectionView` (`api/activity/info`, then `SessionRegistrationSheet` with the ticket chosen, as the L11
/// live registration mounts it), 组队 as `TopicTeamsCard` (`api/team/nearby`; the rows open the native team pages). No new endpoint.
extension L17TopicsLive: L17TopicActionsData {
    /// The China host with reviewed routes; the US build has none, so every action stays hidden there.
    private var chinaReviewed: Bool {
        guard let session else { return false }
        return session.regionalConfiguration?.market == .china && session.composition.reviewed?.productionGatesEnabled == true
    }

    private func favoriteHost() -> TopicFavoriteHost? {
        guard let session, session.account != nil else { return nil }
        let revision: UInt64 = session.sessionRevision
        if let kept = L17TopicActionsLiveStore.favorite, kept.revision == revision { return kept.host }
        guard let made = session.makeTopicFavoriteHost() else { return nil }
        L17TopicActionsLiveStore.favorite = (revision, made)
        return made
    }

    func l17FavoriteOffered(topicID: Int) -> Bool {
        guard chinaReviewed, ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/topic/like"),
              ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/topic/like_list") else { return false }
        // A guest gets the heart and is sent to sign in; a signed-in player needs the reviewed lease.
        guard session?.account != nil else { return true }
        return favoriteHost() != nil
    }

    func l17FavoriteRead(topicID: Int) async -> L17FavRead {
        guard session?.account != nil else { return .signedOut }
        guard let host = favoriteHost() else { return .failed }
        if let liked = host.controller.confirmedLiked(topicID: topicID) { return .liked(liked) }
        // MP wave2: the detail payload's flag first; without one, the like list.
        if let flag = details[topicID]?.likedFlag { return .liked(flag) }
        return await rereadFavorite(host, topicID: topicID).map { L17FavRead.liked($0) } ?? .failed
    }

    func l17FavoriteWrite(topicID: Int, liked: Bool) async -> L17FavWrite {
        guard session?.account != nil else { return .signedOut }
        guard let host = favoriteHost() else { return .refused }
        let direction: TopicLikeDirection = TopicLikeDirection(liked: liked)
        let state: TopicLikeLedger.State?
        do {
            state = try await host.controller.setLikeDirection(topicID: topicID, direction: direction, readback: host.readLiked)
        } catch {
            state = host.controller.state(for: topicID)
        }
        guard session?.account != nil else { return .signedOut }
        switch state {
        case .confirmed(let now)?: return .saved(now)
        case .mismatch(_, let now)?: return .saved(now)
        // Accepted by the server; only the readback did not answer.
        case .awaitingReadback(let sent)?: return .saved(sent.liked)
        case .rejected?: return .refused
        case .sending?, .unknown?, nil:
            // An uncertain write is resolved by reading back, never by sending again.
            return .unconfirmed(await rereadFavorite(host, topicID: topicID))
        }
    }

    private func rereadFavorite(_ host: TopicFavoriteHost, topicID: Int) async -> Bool? {
        _ = try? await host.controller.performReadback(topicID: topicID, using: host.readLiked)
        return host.controller.confirmedLiked(topicID: topicID)
    }

    func l17Sessions(topicID: Int) async -> CheinLoad<[L17LiveSession]> {
        if details[topicID] == nil {
            let read: CheinLoad<L17LiveTopic> = await l17Topic(id: topicID)
            if case .failed(let message) = read { return .failed(message: message) }
        }
        guard let detail = details[topicID], let activities = detail.activities, !activities.isEmpty else { return .empty }
        let rows: [L17LiveSession] = activities.map { activity in
            let fields: PlaceTimeFields = PlaceTimeLive.fields(.empty, parent: detail.placeTime)
            let time: String = PlaceTimeLive.ticketTime(fields, start: activity.startDate, end: activity.endDate)
                ?? L17TopicsLiveFormat.ticketTime(start: activity.startDate, end: activity.endDate)
            let ended: Bool = L17TopicsLiveFormat.ended(activity.endDate ?? activity.startDate)
            return L17LiveSession(id: activity.id, name: L17TopicsLiveFormat.trimmed(activity.name), time: time,
                                  place: L17TopicsLiveFormat.trimmed(activity.addressName), block: ended ? .ended : nil)
        }
        return .loaded(rows)
    }

    func l17SessionTickets(topicID: Int, sessionID: Int) async -> L17SessionTicketsRead {
        guard let session else { return .failed }
        let account: Int? = session.account?.id
        let access: ActivityDetailAccess
        do { access = try await session.activityDetail(id: sessionID) } catch { return .failed }
        guard session.account?.id == account else { return .failed }
        switch access {
        case .clubRequired: return .clubOnly
        case .cancelled: return .cancelled
        case .allowed(let detail):
            guard !detail.isCancelled else { return .cancelled }
            L17TopicActionsLiveStore.sessions[sessionID] = (account, detail)
            return .tickets(Self.sessionTickets(detail, now: Date(), paymentOpen: ReleaseMoneyWriteSwitch.paymentEnabled))
        }
    }

    /// A ticket is closed after its window (`registrationClosed`), sold out at a confirmed zero, and, while the app
    /// takes no payment, open only when it is free (as `TopicSessionSelectionView.isPaidLocked`).
    static func sessionTickets(_ detail: ActivityDetail, now: Date, paymentOpen: Bool) -> [L17LiveSessionTicket] {
        detail.tickets.map { ticket in
            let block: L17PickBlock?
            if ticket.registrationClosed(at: now) { block = .ended }
            else if ticket.isSoldOut { block = .soldOut }
            else if !paymentOpen && ticket.price != Decimal.zero { block = .paidClosed }
            else { block = nil }
            let fields: PlaceTimeFields = PlaceTimeLive.fields(ticket.placeTime, parent: detail.summary.placeTime)
            let time: String = PlaceTimeLive.ticketTime(fields, start: ticket.startTime, end: ticket.endTime)
                ?? L17TopicsLiveFormat.ticketTime(start: ticket.startTime, end: ticket.endTime)
            let price: Int? = ticket.price.map { L17TopicsLiveFormat.yuan($0) }
            return L17LiveSessionTicket(id: ticket.id, name: L17TopicsLiveFormat.trimmed(ticket.name), price: price, time: time,
                                        remaining: ticket.remainingInventory, block: block)
        }
    }

    func l17SignUpPage(sessionID: Int, ticketID: Int) -> AnyView? {
        guard let session, let account = session.account?.id, let kept = L17TopicActionsLiveStore.sessions[sessionID],
              kept.account == account, kept.detail.tickets.contains(where: { $0.id == ticketID }) else { return nil }
        // The sign-up page L11 opens for an activity (`CheinDataL11CheckoutLive.registration`), the ticket preselected.
        return AnyView(SessionRegistrationSheet(activity: kept.detail)
            .environment(\.registrationPreselectedTicketID, ticketID)
            .environmentObject(session)
            .cyPushedChrome(domain: .player))
    }

    /// `TopicTeamsCard`: the teams are searched around the first stop with coordinates.
    private static func teamPoint(_ detail: TopicDetail) -> (latitude: Double, longitude: Double)? {
        for chapter in detail.chapters {
            for node in chapter.nodes {
                guard let lat = node.latitude, let lng = node.longitude, lat.isFinite, lng.isFinite, lat != 0 || lng != 0 else { continue }
                return (lat, lng)
            }
        }
        return nil
    }

    func l17TeamsOffered(topicID: Int) -> Bool {
        guard chinaReviewed, ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/nearby"),
              let detail = details[topicID] else { return false }
        return Self.teamPoint(detail) != nil
    }

    func l17Teams(topicID: Int) async -> L17TeamsRead {
        guard let session, let detail = details[topicID], let point = Self.teamPoint(detail) else { return .failed }
        guard let account = session.account?.id else { return .signedOut }
        let read: [NearbyTeam]? = await session.topicNearbyTeams(latitude: point.latitude, longitude: point.longitude)
        guard session.account?.id == account else { return .failed }
        guard let read else { return .failed }
        let mine: [NearbyTeam] = read.filter { $0.topicID == topicID }
        let rows: [L17LiveTeam] = mine.map { team in
            let title: String = team.title.isEmpty ? team.activityName : team.title
            let line: String = [Self.teamStart(team, topic: detail), team.addressName].filter { !$0.isEmpty }.joined(separator: " · ")
            return L17LiveTeam(id: team.teamID.rawValue, title: title, line: line, joined: team.joinedCount, size: team.maxMembers,
                               mine: team.viewerStatus == .joined || team.viewerStatus == .leader)
        }
        return .teams(rows, opens: Self.opensTeams(detail))
    }

    /// `TopicTeamsCard.canOpen`: a signed-up city-orienteering player.
    private static func opensTeams(_ detail: TopicDetail) -> Bool { detail.isSignUp && detail.productType == 1 }

    /// `TopicTeamsCard.startText`: the server's China time, shown at the route's place.
    private static func teamStart(_ team: NearbyTeam, topic: TopicDetail) -> String {
        let china: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let date = team.startDate?.date(timeZone: china) else { return "" }
        let zone: TimeZone = PlaceTimeLive.teamZone(topic) ?? CheinZone.fixed(CheinZone.place(nil))
        let style: Date.FormatStyle = Date.FormatStyle(locale: .current, timeZone: zone).month(.defaultDigits).day().hour().minute()
        return date.formatted(style) + PlaceTimeLive.teamSuffix(topic, at: date)
    }
}

/// 我的项目 (ui-2 12-26b): 审核记录 and 申诉 as `CreatorAuditSheet` (`CreatorAuditAppealFlow`: `api/audit/timeline`,
/// `api/audit/appeal`, `api/audit/appeal/receipt`, pictures through `api/common/uploadOSS`), 另存为模板 and 提交广场 as
/// `TemplateProjectActions` (`TemplateAdoptionService.saveAsTemplate` / `submitToMarket`). China host only. An unclear
/// answer is settled by a read, never by a second send. No new endpoint.
extension L17TopicsLive: L17ProjectReviewData {
    @MainActor private enum ProjectReviewStore {
        /// One appeal flow per session revision, account and record; another key drops the rest.
        static var flows: [String: CreatorAuditAppealFlow] = [:]
        /// Theme template count before a 另存为模板 whose answer was lost (-1: not known), by account and theme.
        static var pendingSaves: [String: Int] = [:]
        /// 提交广场 whose answer was lost, by account and template.
        static var pendingMarket: Set<String> = []
    }

    private var projectChina: Bool {
        guard let session, session.isSignedIn, session.account != nil else { return false }
        return session.regionalConfiguration?.market == .china && session.composition.reviewed?.productionGatesEnabled == true
    }

    private func projectAdmits(_ path: String) -> Bool {
        ChinaReviewedRouteCapability.admitsChinaProductionCall(path)
    }

    private static func auditTarget(kind: String, id: Int, state: String) -> CreatorAuditTarget? {
        if kind == "template" {
            guard state == "rejected", id > 0 else { return nil }
            return CreatorAuditTarget(bizType: "TEMPLATE", bizID: String(id))
        }
        return CreatorAuditTarget.project(id: id, bizType: kind, state: state)
    }

    private var auditRoutesOpen: Bool {
        projectAdmits("/api/audit/timeline") && projectAdmits("/api/audit/appeal") && projectAdmits("/api/audit/appeal/receipt")
    }

    func l17ReviewOffered(kind: String, id: Int, state: String) -> Bool {
        guard projectChina, auditRoutesOpen, session?.playerGapService != nil else { return false }
        return Self.auditTarget(kind: kind, id: id, state: state) != nil
    }

    private func auditFlow(kind: String, id: Int, state: String) -> CreatorAuditAppealFlow? {
        guard l17ReviewOffered(kind: kind, id: id, state: state), let session, let account: Int = session.account?.id,
              let target: CreatorAuditTarget = Self.auditTarget(kind: kind, id: id, state: state) else { return nil }
        let prefix: String = "\(session.sessionRevision):\(account):"
        let key: String = prefix + "\(target.bizType):\(target.bizID)"
        if let kept: CreatorAuditAppealFlow = ProjectReviewStore.flows[key] { return kept }
        guard let service: PlayerGapService = session.playerGapService,
              let made: CreatorAuditAppealFlow = CreatorAuditAppealFlow(service: service, store: PlayCreatorTailDefaultsStore(), target: target) else { return nil }
        ProjectReviewStore.flows = ProjectReviewStore.flows.filter { (entry: (key: String, value: CreatorAuditAppealFlow)) -> Bool in entry.key.hasPrefix(prefix) }
        ProjectReviewStore.flows[key] = made
        return made
    }

    func l17AppealReason(kind: String, id: Int, state: String) -> String {
        auditFlow(kind: kind, id: id, state: state)?.draft.reason ?? ""
    }

    func l17Review(kind: String, id: Int, state: String, step: L17LiveAppealStep) async -> CheinLoad<L17LiveAudit> {
        guard let account: Int = session?.account?.id, let flow: CreatorAuditAppealFlow = auditFlow(kind: kind, id: id, state: state) else {
            return .failed(message: "unavailable")
        }
        switch step {
        case .read:
            await flow.loadTimeline()
        case .addImages(let raw):
            let jpegs: [Data] = raw.compactMap { (data: Data) -> Data? in PlayerContentImageUploader.jpeg(from: data) }
            if raw.isEmpty || jpegs.count != raw.count || !projectAdmits("/api/common/uploadOSS") {
                flow.failImagePick()
            } else {
                await flow.uploadImages(jpegs)
            }
        case .removeImage(let index):
            flow.removeImage(at: index)
        case .dismissImageProblem:
            flow.dismissImageProblem()
        case .submit(let reason):
            await flow.submit(reason: reason)
        case .receipt:
            await flow.recover()
        }
        // An answer that arrives after the account changed is dropped.
        guard session?.account?.id == account else { return .failed(message: "signed out") }
        return Self.audit(flow, imagesOpen: projectAdmits("/api/common/uploadOSS"))
    }

    private static func audit(_ flow: CreatorAuditAppealFlow, imagesOpen: Bool) -> CheinLoad<L17LiveAudit> {
        let timeline: CreatorAuditTimeline
        switch flow.load {
        case .loading: return .loading
        case .failed(let message): return .failed(message: message ?? "")
        case .ready(let value): timeline = value
        }
        let rows: [L17LiveAuditRow] = timeline.rows.map { (row: CreatorAuditTimelineRow) -> L17LiveAuditRow in
            L17LiveAuditRow(id: row.id, action: row.action, round: row.kind.rawValue, detail: row.detail)
        }
        return .loaded(L17LiveAudit(rows: rows, appealState: flow.appealState, canAppeal: flow.offersAppeal,
                                    canAddImages: imagesOpen && flow.canAddImages, imageSlots: flow.imageSlots,
                                    attachments: flow.draft.attachments.count, pending: flow.offersRecovery || flow.draft.pending,
                                    uploading: flow.uploadingImages, note: note(flow)))
    }

    private static func note(_ flow: CreatorAuditAppealFlow) -> L17LiveAppealNote? {
        if let problem: CreatorAppealImageProblem = flow.imageProblem {
            switch problem {
            case .rejected(let reason): return .imageFailed(message: reason)
            case .server(let message): return .imageFailed(message: message)
            case .oversize, .missingAddress, .pendingReview, .unknown: return .imageFailed(message: nil)
            }
        }
        switch flow.note {
        case .none: return nil
        case .confirmed?: return .confirmed
        case .readFailed?: return .readFailed
        case .storageFailed?: return .storageFailed
        case .server(let message)?: return .refused(message: message)
        case .pendingOnOpen?, .legacyUnbound?, .recordIncomplete?, .unconfirmed?, .submitted?, .networkPending?: return .unconfirmed
        }
    }

    // MARK: 另存为模板

    var l17SaveAsTemplateOpen: Bool {
        projectChina && projectAdmits("/" + TemplateAdoptionService.saveAsPath) && session?.playerCapabilityClient() != nil
    }

    /// The account's theme templates in 我的项目 (`api/project/my` rows marked as templates); nil when unread.
    private func themeTemplateCount() async -> Int? {
        guard let reader: CreatorContentSessionReader = session?.creatorContentReader, reader.isAuthenticated, reader.isConfigured,
              let page: CreatorContentProjectPage = try? await reader.projects(query: CreatorContentQuery()), !page.isTruncated else { return nil }
        return page.rows.filter { (row: CreatorContentProject) -> Bool in row.bizType == "topic" && row.isTemplate }.count
    }

    func l17SaveAsTemplate(topicID: Int) async -> L17LiveSaveResult {
        guard topicID > 0, l17SaveAsTemplateOpen, let account: Int = session?.account?.id,
              let client: PlayerCapabilityClient = session?.playerCapabilityClient() else { return .unavailable }
        let key: String = "\(account):\(topicID)"
        let before: Int? = await themeTemplateCount()
        guard session?.account?.id == account else { return .failed }
        if let baseline: Int = ProjectReviewStore.pendingSaves[key] {
            // The last answer was lost: only a read that shows nothing new frees a second send.
            guard baseline >= 0, let before else { return .unconfirmed }
            ProjectReviewStore.pendingSaves[key] = nil
            if before > baseline { return .done }
        }
        do {
            try await TemplateAdoptionService(client: client).saveAsTemplate(topicID: topicID, scope: "")
            return .done
        } catch PlayerCapabilityFailure.rejected(_, let message) {
            return .refused(message: message)
        } catch PlayerCapabilityFailure.outcomeUnknown {
            ProjectReviewStore.pendingSaves[key] = before ?? -1
            guard let before, let after: Int = await themeTemplateCount(), session?.account?.id == account, after > before else { return .unconfirmed }
            ProjectReviewStore.pendingSaves[key] = nil
            return .done
        } catch {
            return .failed
        }
    }

    // MARK: 提交广场

    private func marketPath(_ templateID: Int) -> String { "/" + TemplateAdoptionService.marketSubmitPath(templateID) }

    func l17MarketSubmitOffered(templateID: Int) -> Bool {
        guard templateID > 0, projectChina, projectAdmits(marketPath(templateID)), let session,
              session.playerCapabilityClient() != nil else { return false }
        let state: TemplateOwnShelfStateProjection = session.templateShelfCoordinator().shelfReader.rowStates[templateID] ?? .unknown
        return TemplateOwnShelfMarketPlan(state).action == .submitReview
    }

    func l17MarketSubmit(templateID: Int) async -> L17LiveSaveResult {
        guard templateID > 0, projectChina, projectAdmits(marketPath(templateID)), let session, let account: Int = session.account?.id,
              let client: PlayerCapabilityClient = session.playerCapabilityClient() else { return .unavailable }
        let key: String = "\(account):\(templateID)"
        let pending: Bool = ProjectReviewStore.pendingMarket.contains(key)
        // Read the shelf first: never from a stale row, and after a lost answer the read decides.
        guard let market: TemplateOwnShelfStateProjection.Market = await shelfMarket(templateID, account: account) else {
            return pending ? .unconfirmed : .failed
        }
        if pending {
            if market == .reviewing || market == .listed { ProjectReviewStore.pendingMarket.remove(key); return .done }
            ProjectReviewStore.pendingMarket.remove(key)
        }
        let state: TemplateOwnShelfStateProjection = session.templateShelfCoordinator().shelfReader.rowStates[templateID] ?? .unknown
        guard TemplateOwnShelfMarketPlan(state).action == .submitReview else { return .failed }
        guard AgeSessionGate.shared.enter(.studioPublishing) else { return .unavailable }
        do {
            try await TemplateAdoptionService(client: client).submitToMarket(templateID: templateID, scope: "")
            return .done
        } catch PlayerCapabilityFailure.rejected(_, let message) {
            return .refused(message: message)
        } catch PlayerCapabilityFailure.outcomeUnknown {
            ProjectReviewStore.pendingMarket.insert(key)
            guard let after: TemplateOwnShelfStateProjection.Market = await shelfMarket(templateID, account: account),
                  after == .reviewing || after == .listed else { return .unconfirmed }
            ProjectReviewStore.pendingMarket.remove(key)
            return .done
        } catch {
            return .failed
        }
    }

    /// The template's plaza state after a fresh read of 我的模板; nil when the read failed or the account changed.
    private func shelfMarket(_ templateID: Int, account: Int) async -> TemplateOwnShelfStateProjection.Market? {
        guard let session else { return nil }
        let reader: TemplateOwnShelfReader = session.templateShelfCoordinator().shelfReader
        reader.operationScope = nil
        guard await reader.refreshAll(), session.account?.id == account else { return nil }
        return (reader.rowStates[templateID] ?? .unknown).market
    }
}

// MARK: - topic-detail 开局前准备 (CheinUI L17Topics/L17TopicPrep.swift)

/// The mini-program topic page's reads: `api/play/setup` (`PlayTopicSetup`), and before a start the server's pre-check
/// `api/orient/safety/check` (`PlayRuntimeGapBridge.orientSafety`, as the old topic page).
extension L17TopicsLive: L17TopicPrepData {
    private var prepOpen: Bool {
        chinaReviewed && session?.account != nil && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/play/setup")
            && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/orient/safety/check")
    }

    func l17Prep(topicID: Int) async -> L17PrepRead {
        guard topicID > 0, prepOpen, let session, let client = PlayRuntimeGapBridge.topicClient(session: session)() else { return .hidden }
        switch await PlayTopicSetup.read(client: client, topicID: topicID) {
        case .hidden: return .hidden
        case .failed: return .failed
        case .loaded(let setup):
            let window: L17LivePrep.Window?
            if setup.windowText.isEmpty {
                window = nil
            } else if setup.windowText.hasPrefix("夜间") {
                window = .night
            } else if setup.windowText.hasPrefix("白天") {
                window = .day
            } else {
                window = .hours(setup.windowText)
            }
            let items: [String] = setup.items.map { (item: PlayTopicSetup.Item) -> String in item.text }
            return .loaded(L17LivePrep(items: items, window: window, closed: setup.closed))
        }
    }

    func l17PrepCheck(topicID: Int) async -> L17PrepAnswer {
        guard topicID > 0, prepOpen, let session else { return .retry(message: nil) }
        let account: Int? = session.account?.id
        let decision: PlayerOrientSafetyDecision = await PlayRuntimeGapBridge.orientSafety(session: session)(topicID)
        guard session.account?.id == account else { return .retry(message: nil) }
        switch decision {
        case .proceed: return .go
        case .refused: return .refused
        case .retry(let message): return .retry(message: message)
        }
    }
}

// MARK: - 举报 of a play template (CheinUI L17Topics template detail)

extension L17TopicsLive: L17TemplateReportData {
    /// 举报 of a library play template: the app's shared report sheet (`POST api/template/report`).
    func l17TemplateReportPage(id: Int, title: String) -> AnyView? {
        guard let session, l17SignedIn, id > 0 else { return nil }
        let target: UGCReportPresentationTarget = UGCReportPresentationTarget(target: .template(id: id, personal: false), subjectTitle: title)
        return AnyView(UGCReportSheet(presentation: target).environment(\.ugcSafetyContext, session.makeUGCSafetyContext()))
    }
}

// MARK: - 我的项目 · 取消主题并退款

/// Mini-program myproject cancelTopic / onConfirmCancelTopic through the my-project writer (`MyProjectHTTPMutator`):
/// the preview's epoch and count are kept per account and theme in `TopicCancelIntentStore` before the cancel is sent,
/// and removed only after a DONE answer for the same epoch. An answer for another account is dropped.
extension L17TopicsLive: L17ProjectCancelData {
    @MainActor private enum TopicCancelLiveStore {
        /// The epoch and count the last ask chose, by account and theme: the confirmation sends exactly these.
        static var chosen: [String: (epoch: String, count: Int)] = [:]
    }

    /// The personal list sends no scope, like the activity cancel of this page.
    private static let topicCancelScope: String = ""

    /// The same rule as 取消活动 (signed in, China, reviewed host) with the host-cancel refund switch on.
    var l17TopicCancelOpen: Bool { l17CancelActivity && ReleaseMoneyWriteSwitch.isEnabled(.hostCancelRefund) }

    private func topicCancelWriter() -> MyProjectMutating? {
        let mutator: MyProjectMutating = MyProjectMutationFactory.makeMutator()
        return mutator is GatedMyProjectMutator ? nil : mutator
    }

    func l17TopicCancelAsk(topicID: Int) async -> L17TopicCancelAsk {
        guard topicID > 0, l17TopicCancelOpen, let account: Int = session?.account?.id,
              let writer: MyProjectMutating = topicCancelWriter() else { return .unavailable }
        let preview: TopicCancelPreviewOutcome = await writer.previewTopicCancel(id: topicID, scope: Self.topicCancelScope)
        guard session?.account?.id == account else { return .dropped }
        let key: String = "\(account):\(topicID)"
        switch preview {
        case .ready(let paidPlayers, let epoch):
            let peek: TopicCancelIntentPeek = TopicCancelIntentStore().peek(actor: account, scope: Self.topicCancelScope, id: topicID)
            switch peek {
            case .intent(let kept):
                TopicCancelLiveStore.chosen[key] = (kept.epoch, kept.count)
                return .confirm(count: kept.count, resumed: true)
            case .unreadable:
                TopicCancelLiveStore.chosen[key] = nil
                return .kept
            case .none:
                TopicCancelLiveStore.chosen[key] = (epoch, paidPlayers)
                return .confirm(count: paidPlayers, resumed: false)
            }
        case .refused(let message): return .refused(message: message)
        case .incomplete: return .noCount
        case .network: return .network
        case .unavailable: return .unavailable
        }
    }

    func l17TopicCancel(topicID: Int) async -> L17TopicCancelResult {
        guard topicID > 0, l17TopicCancelOpen, let account: Int = session?.account?.id,
              let writer: MyProjectMutating = topicCancelWriter() else { return .unavailable }
        let key: String = "\(account):\(topicID)"
        let store: TopicCancelIntentStore = TopicCancelIntentStore()
        let selection: (epoch: String, count: Int)
        if let chosen: (epoch: String, count: Int) = TopicCancelLiveStore.chosen[key] {
            selection = chosen
        } else if case .intent(let kept) = store.peek(actor: account, scope: Self.topicCancelScope, id: topicID) {
            selection = (kept.epoch, kept.count)
        } else {
            return .unavailable
        }
        guard let intent: TopicCancelIntent = store.remember(actor: account, scope: Self.topicCancelScope, id: topicID,
                                                            epoch: selection.epoch, count: selection.count) else { return .notSaved }
        let answer: TopicCancelAnswer = await writer.cancelTopic(id: topicID, scope: Self.topicCancelScope, epoch: intent.epoch)
        guard session?.account?.id == account else { return .dropped }
        switch answer {
        case .done(let receipt):
            store.acknowledge(actor: account, scope: Self.topicCancelScope, id: topicID, epoch: intent.epoch)
            TopicCancelLiveStore.chosen[key] = nil
            return .done(refunded: receipt.refundedOrders, manual: receipt.manualOrders, closedPending: receipt.closedPendingOrders)
        case .refused(let message): return .refused(message: message)
        case .unconfirmed: return .unconfirmed
        case .busy: return .busy
        case .unavailable: return .unavailable
        }
    }
}
