import Foundation
import CheinRoute
import L04Passport

/// Live data for lane L04 (CheinUI `L04PassportData`), built from the same Core readers the old
/// screens used: `RoamExperienceHubView` (passport totals), `RoamHistoryView` (device history),
/// `RoamMonthlyRecapView` / `RoamAnniversaryView` (passport tools reader), `RoamExplorationGoalsView`
/// and `RoamExplorationExportView` (private tools reader through the Core coordinators, so the
/// pending-request journal, one-way cancel and snapshot rules stay exactly as before).
@MainActor final class L04PassportLive: L04PassportData {
    private weak var session: AppSession?

    private var goalsCoordinator: RoamGoalsCoordinator?
    private var goalsOwner: RoamExperienceIdentity?
    private var exportCoordinator: RoamExportCoordinator?
    private var exportOwner: RoamExperienceIdentity?
    private var anniversaryBoundary: RoamAnniversaryMemory?
    private var anniversaryCursor: String?

    init(session: AppSession) {
        self.session = session
    }

    var l04SignedIn: Bool { session?.account != nil }

    // MARK: 漫游护照

    func l04Summary() async -> CheinLoad<L04LiveSummary> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        do {
            let value: RoamPassportServerSummary = try await session.roamPassportHistoryReader.summary()
            let kilometers: Double? = value.distanceM.map { Double($0) / 1000 }
            return .loaded(L04LiveSummary(trips: Self.clamp(value.trips), shops: value.shops.map { Self.clamp($0) },
                                          days: value.days.map { Self.clamp($0) }, kilometers: kilometers))
        } catch {
            return .failed(message: Self.describe(error))
        }
    }

    // MARK: 漫游记录

    func l04History() async -> CheinLoad<L04LiveHistory> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        let reader = session.roamExperienceReader
        let records: [RoamHistoryRecord]
        do {
            records = try reader.history()
        } catch {
            return .failed(message: Self.describe(error))
        }
        var inProgress = false
        if let status = try? reader.localWalkStatus() {
            inProgress = status == .unfinished || status == .finishPending
        }
        let sorted: [RoamHistoryRecord] = records.sorted { $0.ts > $1.ts }
        let runs: [L04LiveRun] = sorted.map { record in
            var medals: [String] = []
            if let medal = record.medal, medal.isEmpty == false { medals.append(medal) }
            if let shopMedal = record.shopMedalName, shopMedal.isEmpty == false { medals.append(shopMedal) }
            return L04LiveRun(id: String(record.ts), zone: record.meaningfulZone, recordedAtMs: record.ts,
                              kilometers: record.distance, shops: record.shops, duration: record.durationText,
                              seconds: record.durSec, medals: medals, stamps: record.photos.count)
        }
        return .loaded(L04LiveHistory(runs: runs, walkInProgress: inProgress))
    }

    // MARK: 月度回顾

    func l04RecapMonths() -> [String] {
        let current = RoamShanghaiCalendar.month(now: Date())
        var months: [String] = [current]
        if let previous = RoamShanghaiCalendar.shift(current, by: -1) { months.append(previous) }
        if let earlier = RoamShanghaiCalendar.shift(current, by: -2) { months.append(earlier) }
        return months
    }

    func l04MonthlyRecap(month: String, kind: L04LiveRecapKind, beforeID: String?) async -> CheinLoad<L04LiveRecap> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        let recapKind: RoamRecapKind
        switch kind {
        case .routes: recapKind = .routes
        case .places: recapKind = .places
        case .stamps: recapKind = .stamps
        }
        let query = RoamMonthlyRecapQuery(month: month, kind: recapKind, beforeID: beforeID)
        do {
            try query.validate(currentMonth: RoamShanghaiCalendar.month(now: Date()))
            let page: RoamMonthlyRecapPage = try await session.roamPassportToolsReader.monthlyRecap(query)
            let counts: [Int] = [page.counts.routes, page.counts.places, page.counts.stamps]
            let rows: [L04LiveRecapRow] = page.items.map { item in
                L04LiveRecapRow(id: item.id, title: item.title, day: String(item.occurredAt.prefix(10)))
            }
            let weeks: [Int] = page.weeks.map { $0.count }
            let value = L04LiveRecap(month: page.month, counts: counts, rows: rows, weeks: weeks,
                                     nextBeforeID: page.hasMore ? page.nextBeforeID : nil)
            if beforeID == nil && counts.allSatisfy({ $0 == 0 }) && rows.isEmpty { return .empty }
            return .loaded(value)
        } catch {
            return .failed(message: Self.describe(error))
        }
    }

    // MARK: 那年今日

    func l04Anniversary(month: Int?, day: Int?, cursor: String?) async -> CheinLoad<L04LiveAnniversary> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        let boundary: RoamAnniversaryMemory? = (cursor != nil && cursor == anniversaryCursor) ? anniversaryBoundary : nil
        if cursor != nil && boundary == nil { return .failed(message: Self.describe(APIError.invalidRequest)) }
        let query = RoamAnniversaryQuery(month: month, day: day, cursor: cursor)
        do {
            try query.validate()
            let page: RoamAnniversaryPage = try await session.roamPassportToolsReader.anniversary(query, boundary: boundary)
            anniversaryBoundary = page.items.last
            anniversaryCursor = page.hasMore ? page.nextCursor : nil
            let items: [L04LiveMemory] = page.items.map { item in
                L04LiveMemory(id: item.id, topicID: item.topicID, title: item.title,
                              completedAt: item.completedMinuteText, yearsAgo: item.yearsAgo)
            }
            if cursor == nil && items.isEmpty { return .empty }
            return .loaded(L04LiveAnniversary(month: page.month, day: page.day, referenceYear: page.referenceYear,
                                              items: items, nextCursor: page.hasMore ? page.nextCursor : nil))
        } catch {
            return .failed(message: Self.describe(error))
        }
    }

    // MARK: 探索目标

    private func goals() -> RoamGoalsCoordinator? {
        guard let session else { return nil }
        let tools = session.roamPrivateToolsReader
        if let goalsCoordinator, goalsOwner == tools.identity, goalsOwner != nil { return goalsCoordinator }
        let made = RoamGoalsCoordinator(tools: tools)
        goalsCoordinator = made
        goalsOwner = tools.identity
        return made
    }

    var l04GoalPending: Bool {
        guard let coordinator = goals() else { return false }
        return coordinator.pending != nil || coordinator.pendingRequestID != nil
    }

    func l04Goals() async -> CheinLoad<[L04LiveGoal]> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        guard let coordinator = goals() else { return .failed(message: Self.signInText) }
        await coordinator.load()
        if let issue = coordinator.issue, coordinator.phase == .failed || coordinator.rows.isEmpty {
            if case .readFailed = issue { return .failed(message: Self.describe(issue)) }
            if issue == .signInRequired || issue == .notConfigured || issue == .changedContext {
                return .failed(message: Self.describe(issue))
            }
        }
        let rows: [L04LiveGoal] = coordinator.rows.map { Self.goal($0) }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    func l04GoalPeriods() -> [L04LiveRange] {
        RoamGoalPeriod.periods(now: Date()).map { L04LiveRange(start: $0.startDate, endExclusive: $0.endDateExclusive) }
    }

    func l04CreateGoal(routes: Bool, target: Int, start: String, endExclusive: String) async -> L04LiveWrite {
        guard let session, session.account != nil else { return .signedOut }
        guard let coordinator = goals() else { return .signedOut }
        coordinator.prepareCreate(metric: routes ? .distinctRoutes : .explorationDays, target: target,
                                  startDate: start, endDateExclusive: endExclusive)
        guard coordinator.review != nil else { return Self.write(coordinator.issue) }
        if await coordinator.confirmCreate() { return .done }
        return Self.write(coordinator.issue)
    }

    func l04RetryGoal() async -> L04LiveWrite {
        guard let session, session.account != nil else { return .signedOut }
        guard let coordinator = goals() else { return .signedOut }
        if coordinator.pending != nil {
            if await coordinator.retryPending() { return .done }
            return Self.write(coordinator.issue)
        }
        if coordinator.pendingRequestID != nil {
            await coordinator.verifyPending()
            if coordinator.pendingRequestID == nil && coordinator.pending == nil { return .done }
            return Self.write(coordinator.issue ?? .outcomeUnknown)
        }
        return .done
    }

    func l04CancelGoal(id: String) async -> L04LiveWrite {
        guard let session, session.account != nil else { return .signedOut }
        guard let coordinator = goals() else { return .signedOut }
        await coordinator.open(id)
        guard coordinator.detail?.id == id else { return Self.write(coordinator.issue) }
        coordinator.prepareCancel()
        guard coordinator.cancelReview == id else { return Self.write(coordinator.issue ?? .writesDisabled) }
        await coordinator.confirmCancel()
        if coordinator.detail?.state == .cancelled { return .done }
        return Self.write(coordinator.issue)
    }

    // MARK: 导出探索记录

    func l04ExportRanges() -> [L04LiveRange] {
        RoamExportRangePreset.presets(now: Date()).map { L04LiveRange(start: $0.startDate, endExclusive: $0.endDateExclusive) }
    }

    func l04PrepareExport(start: String, endExclusive: String) async -> L04LiveExportStep {
        guard let session, session.account != nil else { return .signedOut }
        let tools = session.roamPrivateToolsReader
        let coordinator = RoamExportCoordinator(tools: tools)
        exportCoordinator = coordinator
        exportOwner = tools.identity
        await coordinator.prepare(startDate: start, endDateExclusive: endExclusive)
        if coordinator.phase != .prepared { return exportFailure(coordinator) }
        if coordinator.expected == 0 {
            // An empty snapshot still completes through one read, as the old page did.
            await coordinator.readNext()
            if coordinator.phase == .complete { return .noRecords }
            return exportFailure(coordinator)
        }
        return .prepared(read: coordinator.read, expected: coordinator.expected)
    }

    func l04ReadExport() async -> L04LiveExportStep {
        guard let session, session.account != nil else { return .signedOut }
        guard let coordinator = exportCoordinator, exportOwner == session.roamPrivateToolsReader.identity else {
            return .restart
        }
        await coordinator.readNext()
        switch coordinator.phase {
        case .complete:
            guard let file = coordinator.fileForDelivery(foreground: true) ?? coordinator.file else { return .noRecords }
            if file.rows == 0 { return .noRecords }
            return .ready(L04LiveExportFile(fileName: file.fileName, rows: file.rows, url: Self.temporaryFile(file)))
        case .prepared:
            return .prepared(read: coordinator.read, expected: coordinator.expected)
        default:
            return exportFailure(coordinator)
        }
    }

    private func exportFailure(_ coordinator: RoamExportCoordinator) -> L04LiveExportStep {
        if coordinator.sourceChanged { return .restart }
        guard let issue = coordinator.issue else { return .failed(message: Self.describe(RoamPrivateToolIssue.readFailed(nil))) }
        if issue == .signInRequired { return .signedOut }
        if issue == .expired || issue == .changedContext { return .restart }
        return .failed(message: Self.describe(issue))
    }

    /// Same hand-off as `RoamExportShareItem`: a protected temporary file the share sheet can read.
    private static func temporaryFile(_ file: RoamExportFile) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.fileName)
        guard let data = file.content.data(using: .utf8) else { return nil }
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            return nil
        }
    }

    // MARK: Mapping

    private static func goal(_ value: RoamExplorationGoal) -> L04LiveGoal {
        let state: L04LiveGoalState
        switch value.state {
        case .active: state = .active
        case .scheduled: state = .scheduled
        case .ended: state = .ended
        case .achieved: state = .achieved
        case .cancelled: state = .cancelled
        }
        return L04LiveGoal(id: value.id, routes: value.metric == .distinctRoutes, target: value.target,
                           progress: value.progress, state: state, start: value.startDate,
                           endExclusive: value.endDateExclusive)
    }

    private static func write(_ issue: RoamPrivateToolIssue?) -> L04LiveWrite {
        guard let issue else { return .failed(message: describe(RoamPrivateToolIssue.readFailed(nil))) }
        switch issue {
        case .signInRequired: return .signedOut
        case .outcomeUnknown, .pendingFirst: return .pending
        default: return .failed(message: describe(issue))
        }
    }

    private static func clamp(_ value: Int64) -> Int {
        value > Int64(Int.max) ? Int.max : Int(value)
    }

    private static let signInText = "登录后查看 / Sign in to view"

    private static func describe(_ issue: RoamPrivateToolIssue) -> String {
        switch issue {
        case .signInRequired: return signInText
        case .notConfigured: return "暂未开放 / Not available yet"
        case .changedContext: return "账号已切换 / Account changed"
        case .writesDisabled: return "暂不能修改 / Changes are off"
        case .outcomeUnknown, .pendingFirst: return "结果未确认 / Result not confirmed"
        case .rejected(let message): return message ?? "未通过 / Not accepted"
        case .invalidDraft: return "日期不可用 / Dates not valid"
        case .expired: return "已过期 / Expired"
        case .readFailed: return "读取失败 / Could not load"
        }
    }

    private static func describe(_ error: Error) -> String {
        if let api = error as? APIError {
            switch api {
            case .unauthorized: return signInText
            case .notConfigured: return "暂未开放 / Not available yet"
            default: return "读取失败 / Could not load"
            }
        }
        return "读取失败 / Could not load"
    }
}

@MainActor enum L04PassportLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L04PassportData.self, L04PassportLive(session: session) as L04PassportData)
    }
}
