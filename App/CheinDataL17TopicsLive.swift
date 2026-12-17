import Foundation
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
/// Read only: no payout, no new endpoint.
@MainActor final class L17TopicsLive: L17TopicsData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    var l17SignedIn: Bool {
        guard let session else { return false }
        return session.account != nil && session.walletHistoryReader.scope != nil
    }

    // MARK: earnings

    func l17Earnings() async -> CheinLoad<L17LiveEarnings> {
        guard let session else { return .failed(message: "unavailable") }
        let reader: WalletCommerceReader = session.walletHistoryReader
        guard let owner = reader.scope?.accountID else { return .failed(message: "signed out") }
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
        if let stages: WalletFundsStages = try? await reader.read({ service, token in try await service.stages(token: token) }),
           stages.amountsKnown {
            withdrawable = L17TopicsLiveFormat.double(stages.withdrawable.value)
            pending = L17TopicsLiveFormat.double(stages.pendingSettlement.value)
        }
        let prefix = L17TopicsLiveFormat.monthKey(Date())
        var month: [L17LiveIncomeRow] = []
        var anyRows = false
        if let page: WalletPage<WalletLedgerRow> = try? await reader.read({ service, token in
            try await service.ledger(.income(.all), page: 1, pageSize: 20, token: token)
        }) {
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

@MainActor enum L17TopicsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L17TopicsData.self, L17TopicsLive(session: session))
    }
}

/// Core → L17 value mapping helpers.
enum L17TopicsLiveFormat {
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

    static func dateLabel(_ raw: String?) -> (zh: String, en: String) {
        let date: Date?
        switch BeijingServerTime(raw) {
        case .instant(let value): date = value
        case .calendarDay(let day):
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.calendar = Calendar(identifier: .gregorian)
            format.timeZone = BeijingServerTime.beijing
            format.dateFormat = "yyyy-MM-dd"
            date = format.date(from: day)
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
        case 1: return "主题分润"
        case 2: return "活动分润"
        case 3: return "提现"
        case 4: return "提现退回"
        case 5: return "邀请奖励"
        default: return "其他"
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

    static func game(_ row: DiscoveryPlayTemplate) -> L17LiveGame {
        L17LiveGame(id: row.id,
                    title: row.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    summary: (row.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    minutes: row.durationMinutes ?? 0,
                    players: row.playersText ?? "",
                    difficulty: (row.difficulty ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    uses: max(row.useNum ?? 0, 0))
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
