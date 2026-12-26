import Foundation
import Observation
import SwiftUI
import UIKit
import CheinRoute
import L04Passport

/// Live data for lane L04 (CheinUI `L04PassportData`), built from the same Core readers the old
/// screens used: `RoamExperienceHubView` (passport totals), `RoamPassportHistoryReader` + device history (漫游记录),
/// `RoamMonthlyRecapView` / `RoamAnniversaryView` (passport tools reader), `RoamExplorationGoalsView`
/// and `RoamExplorationExportView` (private tools reader through the Core coordinators, so the
/// pending-request journal, one-way cancel and snapshot rules stay exactly as before).
/// city-stamp (今日城市签 / 城市贴纸) uses the old citystamp route's pipeline: `RoamStampCaptureCoordinator`
/// (4:5 crop, upload, `api/roam/stamp/create`), `AppSession.exchangeStamp` (`api/roam/stamp/exchange`),
/// `RoamStampSlip` for the ticket and `RoamSharePhotoLibraryWriter` (add-only) for 保存到相册.
@MainActor @Observable final class L04PassportLive: L04PassportData, CheinCityStampGateData {
    @ObservationIgnored private weak var session: AppSession?
    /// Observed by the open page: the account id changed (saved sign-in back, expired, another account).
    private(set) var l04AccountEpoch = 0

    @ObservationIgnored private var goalsCoordinator: RoamGoalsCoordinator?
    @ObservationIgnored private var goalsOwner: RoamExperienceIdentity?
    /// The last goals request; the next one waits for it (`goalsTurn`).
    @ObservationIgnored private var goalsLast: Task<Void, Never>?
    /// Pages of goals read in one go (20 a page). `tools-goals` has no 读取更多, so the list must come whole.
    private static let goalPages = 25
    @ObservationIgnored private var exportCoordinator: RoamExportCoordinator?
    @ObservationIgnored private var exportOwner: RoamExperienceIdentity?
    /// QA-155: a file built from the passport history (the list 漫游记录 shows) when that lists walks in the range.
    @ObservationIgnored private var passportExport: L04LiveExportFile?
    @ObservationIgnored private var anniversaryBoundary: RoamAnniversaryMemory?
    @ObservationIgnored private var anniversaryCursor: String?

    init(session: AppSession) {
        self.session = session
    }

    var l04SignedIn: Bool { session?.account != nil }

    /// When the account id changes (through `L05JourneyLive.accountChanged`).
    static func accountChanged() {
        (CheinData.resolve(L04PassportData.self) as? L04PassportLive)?.l04AccountEpoch += 1
    }

    // MARK: 漫游护照

    func l04Summary() async -> CheinLoad<L04LiveSummary> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        do {
            async let growthRead = growthOverview(session)
            let value: RoamPassportServerSummary = try await session.roamPassportHistoryReader.summary()
            let kilometers: Double? = value.distanceM.map { Double($0) / 1000 }
            // Lv / EXP come from the growth center (成长中心); a failed read leaves them nil.
            let overview: GrowthCenterOverview? = await growthRead
            let center: GrowthCenterRecord? = overview?.center.value
            let progress: GrowthPlayProgress? = overview?.progress.value
            return .loaded(L04LiveSummary(trips: Self.clamp(value.trips), shops: value.shops.map { Self.clamp($0) },
                                          days: value.days.map { Self.clamp($0) }, kilometers: kilometers,
                                          // The server's streakDays counts stops completed in a play and never a roam, and it
                                          // is not reset on read: as in the mini-program the passport shows no streak.
                                          streakDays: nil,
                                          level: GrowthCenterFormatting.nonnegative(center?.level ?? progress?.level),
                                          experience: GrowthCenterFormatting.nonnegative(center?.experience)))
        } catch {
            return .failed(message: Self.describe(error))
        }
    }

    private func growthOverview(_ session: AppSession) async -> GrowthCenterOverview? {
        let growth = session.growthCenterReader
        guard growth.isAuthenticated else { return nil }
        return try? await growth.overview()
    }

    // MARK: 去走走 (the passport's cards)

    /// MP `activeRoamEventCard`: the first open event names the card, its picture is the cover.
    func l04ActiveEvents() async -> CheinLoad<L04LiveActiveEvents> {
        guard let session, session.account != nil else { return .failed(message: "") }
        let reader = session.officialEventReader
        guard reader.isConfigured else { return .empty }
        do {
            let rows: [OfficialEvent] = try await reader.activeForRoam()
            return Self.activeEvents(rows)
        } catch {
            return .failed(message: "")
        }
    }

    static func activeEvents(_ rows: [OfficialEvent]) -> CheinLoad<L04LiveActiveEvents> {
        guard let first = rows.first else { return .empty }
        let title: String = first.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return .loaded(L04LiveActiveEvents(title: title, count: rows.count, cover: cover(first.coverImage)))
    }

    /// The city routes only (城市线路 of 官方路线): platform topics on that page are not routes, as in the mini-program.
    func l04OfficialRoutes() async -> CheinLoad<L04LiveOfficialRoutes> {
        guard let session, session.account != nil else { return .failed(message: "") }
        guard let reader = session.officialRouteReader else { return .empty }
        do {
            let rows: [OfficialRoute] = try await reader.list()
            return Self.officialRoutes(rows)
        } catch {
            return .failed(message: "")
        }
    }

    static func officialRoutes(_ rows: [OfficialRoute]) -> CheinLoad<L04LiveOfficialRoutes> {
        let presets: [OfficialRoute] = rows.filter { $0.kind == .preset }
        guard let first = presets.first else { return .empty }
        return .loaded(L04LiveOfficialRoutes(count: presets.count, cover: cover(first.previewImage)))
    }

    /// MP `getImgUrl`: a stored http address of the same picture is read over https; anything else keeps the card's own.
    private static func cover(_ raw: String?) -> String? {
        var address: String = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if address.lowercased().hasPrefix("http://") { address = "https://" + address.dropFirst("http://".count) }
        return RoamStampSlipPhotoPort.displayURL(address)?.absoluteString
    }

    // MARK: 漫游记录

    /// The server history (`GET api/roam/passport/history`) is the account's record and survives a reinstall. As in the
    /// mini-program, server walks carry the stats: their distance, shops and time win, and this device's record of the same
    /// walk adds its time stamp, zone, medals and stamps. A walk that just finished here and is not listed yet shows on top
    /// as syncing, without stats.
    func l04History() async -> CheinLoad<L04LiveHistory> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        let reader = session.roamExperienceReader
        let local: Result<[RoamHistoryRecord], Error> = Result { try reader.history() }
        let server: Result<ServerWalks, Error>? = await Self.serverHistory(session.roamPassportHistoryReader)
        let records: [RoamHistoryRecord] = (try? local.get()) ?? []
        var runs: [L04LiveRun]
        var nextBefore: String?
        switch server {
        case .success(let walks)?:
            let facts: [RoamPassportHistoryFact] = walks.facts
            nextBefore = walks.nextBefore
            runs = facts.map { Self.run($0, local: RoamPassportHistoryContract.localRecord(for: $0, in: records)) }
            runs += RoamPassportHistoryContract.pendingSync(records, facts: facts).map(Self.syncing)
        case .failure(let error)?:
            // QA-109: a cancelled transfer (-999) is an interrupted read, not a failure; the page keeps its rows.
            if Self.isCancellation(error) { return .loading }
            // An unread server history is a read failure, not "no roams yet".
            return .failed(message: Self.describe(error))
        case nil:
            if case .failure(let error) = local { return .failed(message: Self.describe(error)) }
            runs = records.map(Self.run)
        }
        // Stored records this phone cannot read (`RoamExperienceFailure`); an interrupted session says nothing about them.
        var localUnread = false
        if case .failure(let error) = local, error is RoamExperienceFailure { localUnread = true }
        var inProgress = false
        if let status = try? reader.localWalkStatus() {
            inProgress = status == .unfinished || status == .finishPending
        }
        runs.sort { $0.recordedAtMs > $1.recordedAtMs }
        return .loaded(L04LiveHistory(runs: runs, walkInProgress: inProgress, nextBefore: nextBefore,
                                      localUnread: localUnread))
    }

    func l04MoreHistory(before: String) async -> CheinLoad<L04LiveHistory> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        let records: [RoamHistoryRecord] = (try? session.roamExperienceReader.history()) ?? []
        let server: Result<ServerWalks, Error>? = await Self.serverHistory(session.roamPassportHistoryReader, before: before)
        switch server {
        case .success(let walks)?:
            let runs: [L04LiveRun] = walks.facts.map { Self.run($0, local: RoamPassportHistoryContract.localRecord(for: $0, in: records)) }
            return .loaded(L04LiveHistory(runs: runs, walkInProgress: false, nextBefore: walks.nextBefore))
        case .failure(let error)?:
            return .failed(message: Self.describe(error))
        case nil:
            return .failed(message: Self.describe(APIError.notConfigured))
        }
    }

    /// Walks read in one go and the cursor of the next older one (nil at the last page).
    private struct ServerWalks {
        var facts: [RoamPassportHistoryFact]
        var nextBefore: String?
    }

    /// nil when the owner read is not configured for this account; otherwise up to 10 pages (30 a page) from `start`.
    /// What is left after them is read by 加载更多.
    private static func serverHistory(_ reader: RoamPassportHistoryReader, before start: String? = nil) async -> Result<ServerWalks, Error>? {
        guard reader.isConfigured else { return nil }
        var facts: [RoamPassportHistoryFact] = []
        var seen = Set<String>()
        var before: String? = start
        do {
            for _ in 0..<10 {
                let page: RoamPassportHistoryPage = try await reader.page(before: before)
                // A walk repeated across a page boundary is one walk (one row, counted once).
                facts += page.items.filter { seen.insert($0.sessionID).inserted }
                before = page.hasMore ? page.nextBefore : nil
                if before == nil { break }
            }
            return .success(ServerWalks(facts: facts, nextBefore: before))
        } catch {
            // The walks already read stay, as in the mini-program; 加载更多 asks for the page that failed. An
            // interrupted read, an ended sign-in and a failed first page are still failures.
            if !facts.isEmpty, before != nil, !isCancellation(error), error as? APIError != .unauthorized {
                return .success(ServerWalks(facts: facts, nextBefore: before))
            }
            return .failure(error)
        }
    }

    private static func run(_ record: RoamHistoryRecord) -> L04LiveRun {
        var medals: [String] = []
        if let medal = record.medal, medal.isEmpty == false { medals.append(medal) }
        if let shopMedal = record.shopMedalName, shopMedal.isEmpty == false { medals.append(shopMedal) }
        return L04LiveRun(id: String(record.ts), zone: record.meaningfulZone, recordedAtMs: record.ts,
                          kilometers: record.distance, shops: record.shops, duration: record.durationText,
                          seconds: record.durSec, medals: medals, stamps: record.photos.count)
    }

    private static func syncing(_ record: RoamHistoryRecord) -> L04LiveRun {
        L04LiveRun(id: String(record.ts), zone: record.meaningfulZone, recordedAtMs: record.ts, kilometers: nil, shops: nil,
                   duration: nil, seconds: nil, medals: [], stamps: 0, syncing: true)
    }

    /// QA-260: a server-listed walk opens the server record (`roam-record/server:<id>`, the same
    /// `api/roam/passport/record` fact the detail reads), dated by its start like the detail page, and its duration
    /// is the detail's h:mm, so the row and the detail never disagree. The server's zone names the walk (as the mini-program's
    /// `merge`); the device record adds medals, stamps, and its zone when the server sent none.
    static func run(_ fact: RoamPassportHistoryFact, local: RoamHistoryRecord?) -> L04LiveRun {
        let seconds: Int? = fact.durationSeconds.map { clamp($0) }
        let medals: [String] = local.map { run($0).medals } ?? []
        let started: Int64? = fact.startedAt.flatMap { $0 > 0 ? $0 : nil }
        return L04LiveRun(id: fact.id, zone: fact.zone ?? local?.meaningfulZone, recordedAtMs: started ?? fact.timestamp,
                          kilometers: fact.distanceKM, shops: fact.shops.map { clamp($0) },
                          duration: seconds.map(Self.clockText),
                          seconds: seconds, medals: medals, stamps: local?.photos.count ?? 0)
    }

    /// The record page's 用时 (`passportDuration`, zh): h:mm.
    static func clockText(_ seconds: Int) -> String {
        "\(seconds / 3600):" + String(format: "%02d", seconds % 3600 / 60)
    }

    // MARK: 月度回顾

    func l04RecapMonths() -> [String] {
        // Three years, newest first. The mini-program's 上个月 has no end; a list needs one.
        let current = RoamShanghaiCalendar.month(now: Date())
        guard let (year, month) = RoamShanghaiCalendar.parseMonth(current), year >= 2000 else { return [current] }
        let newest = year * 12 + month - 1
        return stride(from: newest, to: newest - 36, by: -1).map { index in
            String(format: "%04d-%02d", index / 12, index % 12 + 1)
        }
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

    /// nil when another account signed in while the request waited its turn: nothing is read or written for that one.
    private func goals(for account: Int?) -> RoamGoalsCoordinator? {
        guard let account, session?.account?.id == account else { return nil }
        return goals()
    }

    /// Goal requests run one after the other and to their end: the coordinator refuses a second one while it is busy,
    /// which read as "no goals" or as a failed write, and a page that is left must not cut a write off.
    private func goalsTurn<Value: Sendable>(_ work: @escaping @MainActor () async -> Value) async -> Value {
        let before = goalsLast
        let task = Task { @MainActor () -> Value in
            await before?.value
            return await work()
        }
        goalsLast = Task { @MainActor in _ = await task.value }
        return await task.value
    }

    func l04Goals() async -> CheinLoad<[L04LiveGoal]> {
        guard let session, session.account != nil else { return .failed(message: Self.signInText) }
        let account = session.account?.id
        return await goalsTurn { [weak self] () -> CheinLoad<[L04LiveGoal]> in
            guard let coordinator = self?.goals(for: account) else { return .failed(message: Self.describe(RoamPrivateToolIssue.changedContext)) }
            await coordinator.load()
            var pages = 1
            while coordinator.phase == .ready, coordinator.hasMore, pages < Self.goalPages {
                await coordinator.load(more: true)
                pages += 1
            }
            // Only a list read to its end is shown: a later page that failed is a failed read, not a shorter list.
            guard coordinator.phase == .ready else {
                return .failed(message: Self.describe(coordinator.issue ?? .readFailed(nil)))
            }
            let rows: [L04LiveGoal] = coordinator.rows.map { Self.goal($0) }
            return rows.isEmpty ? .empty : .loaded(rows)
        }
    }

    func l04GoalPeriods() -> [L04LiveRange] {
        RoamGoalPeriod.periods(now: Date()).map { L04LiveRange(start: $0.startDate, endExclusive: $0.endDateExclusive) }
    }

    func l04CreateGoal(routes: Bool, target: Int, start: String, endExclusive: String) async -> L04LiveWrite {
        guard let session, session.account != nil else { return .signedOut }
        let account = session.account?.id
        return await goalsTurn { [weak self] () -> L04LiveWrite in
            guard let coordinator = self?.goals(for: account) else { return .failed(message: Self.describe(RoamPrivateToolIssue.changedContext)) }
            coordinator.prepareCreate(metric: routes ? .distinctRoutes : .explorationDays, target: target,
                                      startDate: start, endDateExclusive: endExclusive)
            guard coordinator.review != nil else { return Self.write(coordinator.issue) }
            if await coordinator.confirmCreate() { return .done }
            return Self.write(coordinator.issue)
        }
    }

    func l04RetryGoal() async -> L04LiveWrite {
        guard let session, session.account != nil else { return .signedOut }
        let account = session.account?.id
        return await goalsTurn { [weak self] () -> L04LiveWrite in
            guard let coordinator = self?.goals(for: account) else { return .failed(message: Self.describe(RoamPrivateToolIssue.changedContext)) }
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
    }

    func l04CancelGoal(id: String) async -> L04LiveWrite {
        guard let session, session.account != nil else { return .signedOut }
        let account = session.account?.id
        return await goalsTurn { [weak self] () -> L04LiveWrite in
            guard let coordinator = self?.goals(for: account) else { return .failed(message: Self.describe(RoamPrivateToolIssue.changedContext)) }
            await coordinator.open(id)
            guard coordinator.detail?.id == id else { return Self.write(coordinator.issue) }
            coordinator.prepareCancel()
            guard coordinator.cancelReview == id else { return Self.write(coordinator.issue ?? .writesDisabled) }
            await coordinator.confirmCancel()
            if coordinator.detail?.state == .cancelled { return .done }
            return Self.write(coordinator.issue)
        }
    }

    // MARK: 导出探索记录

    func l04ExportRanges() -> [L04LiveRange] {
        RoamExportRangePreset.presets(now: Date()).map { L04LiveRange(start: $0.startDate, endExclusive: $0.endDateExclusive) }
    }

    func l04PrepareExport(start: String, endExclusive: String) async -> L04LiveExportStep {
        guard let session, session.account != nil else { return .signedOut }
        let account = session.account?.id
        exportCoordinator = nil
        exportOwner = nil
        passportExport = nil
        // QA-155: the count must match 漫游记录, so the passport history in the range is the reference. The server
        // export snapshot reported 0 / 1 rows for ranges where the passport lists 2 / 51 walks. It is prepared only when
        // the passport gives no file.
        let passport: PassportWalks = await passportWalks(start: start, endExclusive: endExclusive)
        // Another account signed in while the history was read: nothing is prepared for it.
        guard session.account?.id == account else { return .restart }
        switch passport {
        case .read(let walks) where !walks.isEmpty:
            guard let file = Self.passportFile(walks, start: start, endExclusive: endExclusive) else {
                return .failed(message: Self.describe(RoamPrivateToolIssue.readFailed(nil)))
            }
            passportExport = file
            return .prepared(read: 0, expected: file.rows)
        case .cut(let message):
            return .failed(message: message)
        case .read, .unread:
            break
        }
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

    private enum PassportWalks {
        /// The history could not be read at all.
        case unread
        /// Its older pages, which the range needs, could not be read: a shorter file would pass for the whole range.
        case cut(message: String)
        case read([L04LiveRun])
    }

    /// The walks 漫游记录 lists (server passport history + this device's syncing walks) whose Shanghai day is in range,
    /// read back until the range begins.
    private func passportWalks(start: String, endExclusive: String) async -> PassportWalks {
        guard case .loaded(let history) = await l04History() else { return .unread }
        var runs: [L04LiveRun] = history.runs
        var before: String? = history.nextBefore
        while let cursor = before, runs.allSatisfy({ Self.exportDay($0) >= start }) {
            switch await l04MoreHistory(before: cursor) {
            case .loaded(let older):
                runs += older.runs
                before = older.nextBefore == cursor ? nil : older.nextBefore
            case .empty:
                before = nil
            case .failed(let message):
                return .cut(message: message)
            case .loading:
                return .cut(message: Self.describe(RoamPrivateToolIssue.readFailed(nil)))
            }
        }
        return .read(runs.filter { run in
            let day = Self.exportDay(run)
            return day >= start && day < endExclusive
        })
    }

    /// CheinZone rule 3: the export's start and end are server days, so a walk is matched by its Beijing day.
    private static func exportDay(_ run: L04LiveRun) -> String {
        let day = RoamShanghaiCalendar.day(atMilliseconds: run.recordedAtMs)
        return String(format: "%04d-%02d-%02d", day.year, day.month, day.day)
    }

    /// One JSON object per walk (JSONL), oldest first, written to a protected temporary file for the share sheet.
    private static func passportFile(_ runs: [L04LiveRun], start: String, endExclusive: String) -> L04LiveExportFile? {
        let lines: [String] = runs.sorted { $0.recordedAtMs < $1.recordedAtMs }.compactMap { run in
            // CheinZone rule 3: the file's dates are the server days the export range is counted in (Beijing).
            let day = RoamShanghaiCalendar.day(atMilliseconds: run.recordedAtMs)
            var row: [String: Any] = [
                "id": run.id,
                "date": String(format: "%04d-%02d-%02d", day.year, day.month, day.day),
                "recordedAtMs": run.recordedAtMs,
                "stamps": run.stamps
            ]
            if let zone = run.zone { row["zone"] = zone }
            if let km = run.kilometers, km.isFinite { row["distanceKm"] = km }
            if let seconds = run.seconds { row["durationSeconds"] = seconds }
            if let shops = run.shops { row["shops"] = shops }
            if !run.medals.isEmpty { row["medals"] = run.medals }
            if run.syncing { row["syncing"] = true }
            guard let data = try? JSONSerialization.data(withJSONObject: row, options: [.sortedKeys]) else { return nil }
            return String(data: data, encoding: .utf8)
        }
        guard lines.count == runs.count else { return nil }
        let name = "chengyin-exploration-\(start.replacingOccurrences(of: "-", with: ""))-\(endExclusive.replacingOccurrences(of: "-", with: "")).jsonl"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        guard let data = (lines.joined(separator: "\n") + "\n").data(using: .utf8) else { return nil }
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            return nil
        }
        return L04LiveExportFile(fileName: name, rows: lines.count, url: url)
    }

    func l04ReadExport() async -> L04LiveExportStep {
        guard let session, session.account != nil else { return .signedOut }
        if let file = passportExport {
            passportExport = nil
            return .ready(file)
        }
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

    // MARK: 今日城市签 (city-stamp)

    var l04CityStampEnabled: Bool { session?.stampCameraEnabled ?? false }
    var cityStampOpen: Bool { l04CityStampEnabled }

    func l04CityStampCreate(jpeg: Data, caption: String) async -> L04LiveStampCreate {
        guard let session else { return .unavailable }
        guard session.account != nil else { return .signedOut }
        guard session.stampCameraEnabled, RoamExperienceCapabilities.mediaUpload else { return .unavailable }
        // MP citystamp: the line is at most 30 characters.
        let line = String(caption.trimmingCharacters(in: .whitespacesAndNewlines).prefix(RoamStampSlip.captionLimit))
        // Same 4:5 crop, resize and metadata strip as the old camera. A create without an answer is finished first with
        // its kept key, then this photo is sent (`RoamStampSaver`, shared with 集邮相机).
        let account = session.account?.id
        let refusal = RoamStampRefusal()
        let outcome = await RoamStampSaver.shared.save(photo: jpeg, caption: line, make: { [weak session] in
            // Another account signed in while this save waited its turn: nothing is sent for it.
            guard let session, session.account?.id == account else { return nil }
            return refusal.keep(session.makeRoamStampCaptureCoordinator())
        }, render: { data in
            UIImage(data: data).flatMap { try? RoamStampPixelCrop.render($0) }
        })
        switch outcome {
        case .saved(let id): return .created(id: id)
        case .unavailable: return .unavailable
        case .signedOut: return .signedOut
        case .noAnswer: return .failed(message: cheinLiveText("chein.live.upload.offline"))
        case .unconfirmed: return .failed(message: cheinLiveText("chein.live.resultUnconfirmed"))
        case .refused(let message):
            // The server writes Chinese only: the English page keeps its own line.
            let sentence: String? = cheinLiveIsChinese ? (message ?? refusal.sentence) : nil
            return .failed(message: sentence ?? cheinLiveText("chein.live.notAccepted"))
        case .notStored: return .failed(message: Self.saveFailedText)
        }
    }

    func l04CityStampExchange(stampID: Int) async -> L04LiveStampExchange {
        guard let session else { return .failed(message: Self.saveFailedText) }
        guard session.account != nil else { return .signedOut }
        guard RoamExperienceCapabilities.stampExchange else { return .failed(message: cheinLiveText("chein.live.notAvailable")) }
        do {
            let receipt: RoamStampExchangeReceipt = try await session.exchangeStamp(givenStampID: stampID)
            let slip = RoamStampSlip(receipt)
            guard slip.got else { return .noTicket(reason: slip.reason) }
            let picture: String = RoamStampSlipPhotoPort.displayURL(slip.pictureURL)?.absoluteString ?? ""
            // `leftAt` is Beijing wall text; the stamp was left by a player, so it is shown on the phone's clock.
            return .ticket(L04LiveTicket(serial: slip.serial, picture: picture, caption: slip.caption,
                                         leftAt: CheinZone.wallText(slip.leftAt, in: CheinZone.player)))
        } catch let api as APIError {
            if case .unauthorized = api { return .signedOut }
            return .failed(message: "")
        } catch {
            // The server's reason (这张票不是你的); anything else is the page's own 没换成.
            if case .rejected(let sentence)? = error as? RoamActionFailure { return .failed(message: sentence) }
            return .failed(message: "")
        }
    }

    func l04CityStampSavePhoto(picture: String) async -> L04LiveWrite {
        guard let url = RoamStampSlipPhotoPort.displayURL(picture) else { return .failed(message: Self.saveFailedText) }
        let writer = RoamSharePhotoLibraryWriter()
        var status: RoamSharePhotoSaveState.Authorization = writer.authorizationStatus()
        if case .notDetermined = status { status = await writer.requestAuthorization() }
        guard case .authorized = status else { return .failed(message: cheinLiveText("chein.live.photos.noAccess")) }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200, let image = UIImage(data: data) else {
                return .failed(message: Self.saveFailedText)
            }
            try await writer.add(image)
            return .done
        } catch {
            return .failed(message: Self.saveFailedText)
        }
    }

    private static var saveFailedText: String { cheinLiveText("chein.live.save.failed") }

    private static func clamp(_ value: Int64) -> Int {
        value > Int64(Int.max) ? Int.max : Int(value)
    }

    private static var signInText: String { cheinLiveText("chein.live.signInToView") }

    private static func describe(_ issue: RoamPrivateToolIssue) -> String {
        switch issue {
        case .signInRequired: return signInText
        case .notConfigured: return cheinLiveText("chein.live.notAvailable")
        case .changedContext: return cheinLiveText("chein.live.accountChanged")
        case .writesDisabled: return cheinLiveText("chein.live.changesOff")
        case .outcomeUnknown, .pendingFirst: return cheinLiveText("chein.live.resultUnconfirmed")
        case .rejected(let message): return message ?? cheinLiveText("chein.live.notAccepted")
        case .invalidDraft: return cheinLiveText("chein.live.datesInvalid")
        case .expired: return cheinLiveText("chein.live.expired")
        case .readFailed: return cheinLiveText("chein.live.loadFailed")
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let url = error as? URLError { return url.code == .cancelled }
        return (error as NSError).domain == NSURLErrorDomain && (error as NSError).code == NSURLErrorCancelled
    }

    private static func describe(_ error: Error) -> String {
        if let api = error as? APIError {
            switch api {
            case .unauthorized: return signInText
            case .notConfigured: return cheinLiveText("chein.live.notAvailable")
            default: return cheinLiveText("chein.live.loadFailed")
            }
        }
        return cheinLiveText("chein.live.loadFailed")
    }
}

@MainActor enum L04PassportLiveRegistration {
    static func register(_ session: AppSession) {
        let passport = L04PassportLive(session: session)
        CheinData.register(L04PassportData.self, passport as L04PassportData)
        // city-stamp: every way in asks CheinCityStampGate.isOpen (the same answer as l04CityStampEnabled).
        CheinData.register((any CheinCityStampGateData).self, passport as any CheinCityStampGateData)
        CheinData.register(RecordShareData.self, RecordShareLive(session: session) as RecordShareData)
        let named = L04RecordNamed()
        // roam-record (std-roam-1223): the native record page reads the same facts as RoamPassportRecordView /
        // RoamHistoryDetailView did.
        CheinData.register(L04RecordData.self, L04RecordLive(read: { [weak session] id in
            let answer = await L04RecordLiveRead.read(session: session, id: id)
            named.keep(answer)
            return answer
        }, picture: { [weak session] runID in
            // 存成图片: the same picture card the old record screen saved (RoamHistoryDetailView → RoamSessionShareSheet).
            AnyView(L04RecordPictureSheet(session: session, timestamp: Int64(runID) ?? 0, zone: named.zone(runID)))
        }) as L04RecordData)
    }
}

// MARK: - roam-record (std-roam-1223)

/// The name of the walk whose record was read last, so 存成图片 carries the same name as the page it is opened from.
/// This phone's own record of a walk has no zone (`RoamLiveSessionController.archive`).
@MainActor final class L04RecordNamed {
    private var runID: String?
    private var name: String?

    func keep(_ answer: L04RecordRead) {
        // A failed read leaves the page on the walk it shows, so its name stays too.
        guard case .loaded(let record) = answer else { return }
        runID = record.shareRunID
        name = record.zone
    }

    func zone(_ id: String) -> String? { runID == id ? name : nil }
}

/// 存成图片 on the native record page: this phone's walk as the old screen's picture card, no share link.
@MainActor struct L04RecordPictureSheet: View {
    weak var session: AppSession?
    let timestamp: Int64
    /// The page's name of the walk; nil keeps this phone's own.
    var zone: String? = nil
    @State private var record: RoamHistoryRecord?
    @State private var missing = false

    var body: some View {
        Group {
            if let record {
                RoamSessionShareSheet(record: record, publishesLink: false, zone: zone)
            } else if missing {
                Text("roam.session.openFailed")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView { Text("playerShare.session.generating") }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            let all: [RoamHistoryRecord] = (try? session?.roamExperienceReader.history()) ?? []
            let found: RoamHistoryRecord? = timestamp > 0 ? all.first(where: { $0.ts == timestamp }) : nil
            record = found
            missing = found == nil
        }
    }
}

/// `server:<sessionId>`: the server record (`api/roam/passport/record`) plus this phone's record of the same walk
/// (places, medals, photos, share). A device timestamp: this phone's walk history. Same reads as the old screens.
@MainActor enum L04RecordLiveRead {
    static func read(session: AppSession?, id: String) async -> L04RecordRead {
        guard let session else { return .failed }
        guard session.account != nil else { return .signedOut }
        let local: [RoamHistoryRecord] = (try? session.roamExperienceReader.history()) ?? []
        if id.hasPrefix("server:") {
            let sessionID = String(id.dropFirst("server:".count))
            guard RoamPassportHistoryContract.isSessionID(sessionID) else { return .notFound }
            let reader: RoamPassportHistoryReader = session.roamPassportHistoryReader
            guard reader.isConfigured else { return .failed }
            do {
                let fact: RoamPassportHistoryFact = try await reader.record(sessionID: sessionID)
                let match: RoamHistoryRecord? = local.first { $0.ts > 0 && $0.serverSessionID.map(String.init) == sessionID }
                return .loaded(server(id: id, fact: fact, local: match))
            } catch {
                if error as? APIError == .httpStatus(404) || error as? APIError == .businessCode(404) { return .notFound }
                if error as? APIError == .unauthorized { return .signedOut }
                return .failed
            }
        }
        guard let ts = Int64(id), ts > 0, let record = local.first(where: { $0.ts == ts }) else { return .notFound }
        return .loaded(device(id: id, record: record))
    }

    private static func medals(_ record: RoamHistoryRecord?) -> [String] {
        [record?.medal, record?.shopMedalName].compactMap { $0 }.filter { !$0.isEmpty }
    }

    private static func places(_ record: RoamHistoryRecord?) -> [L04LiveRecordPlace] {
        (record?.pois ?? []).filter { !$0.isDemoEntry }.map { place in
            L04LiveRecordPlace(name: place.name, poiID: place.id.flatMap { $0 > 0 ? String($0) : nil })
        }
    }

    /// The app archives a finished walk with empty place and photo lists (`RoamLiveSessionController.archive`): an empty
    /// list is "not kept", so 到达 and 印章 show 「—」 there, never a 0 that was not counted.
    private static func arrived(_ record: RoamHistoryRecord?) -> Int? {
        guard let record, !record.pois.isEmpty else { return nil }
        return record.footprintCount
    }

    private static func stamps(_ record: RoamHistoryRecord?) -> Int? {
        guard let record, !record.photos.isEmpty else { return nil }
        return record.photos.count
    }

    private static func points(_ track: [RoamHistoryPoint]) -> [RecordSharePoint] {
        track.map { RecordSharePoint(lat: $0.lat, lng: $0.lng) }
    }

    static func server(id: String, fact: RoamPassportHistoryFact, local: RoamHistoryRecord?) -> L04LiveRecord {
        let start: Int64? = fact.startedAt.flatMap { $0 > 0 ? $0 : nil }
        let track: [RoamHistoryPoint] = (local?.track.count ?? 0) >= 2 ? (local?.track ?? []) : fact.track
        return L04LiveRecord(
            id: id,
            shareRunID: local.map { String($0.ts) },
            zone: fact.zone ?? local?.meaningfulZone,
            startedAtMs: start ?? fact.timestamp,
            kilometers: fact.distanceKM,
            seconds: fact.durationSeconds.map { Int(clamping: max(0, $0)) },
            explorePct: local?.explorePct,
            shops: fact.shops.map { Int(clamping: max(0, $0)) },
            arrived: arrived(local),
            stamps: stamps(local),
            places: places(local),
            medals: medals(local),
            track: points(track),
            newPlaces: local?.newPois,
            newTiles: local?.newTiles,
            startKnown: start != nil
        )
    }

    static func device(id: String, record: RoamHistoryRecord) -> L04LiveRecord {
        L04LiveRecord(
            id: id,
            shareRunID: String(record.ts),
            zone: record.meaningfulZone,
            startedAtMs: record.ts,
            kilometers: record.distance,
            seconds: record.durSec,
            explorePct: record.explorePct,
            shops: record.shops,
            arrived: arrived(record),
            stamps: stamps(record),
            places: places(record),
            medals: medals(record),
            track: points(record.track),
            newPlaces: record.newPois,
            newTiles: record.newTiles
        )
    }
}

// MARK: - ui-1 walk-share: 分享这次漫游 (CheinUI `RecordShareSheet`)

/// The roam-record share sheet's live side. A device walk (`roam-record/<ts>`) is read from this phone's history; the
/// Core rules do the rest: `RoamWalkShareTrim` cuts both ends before upload (places in a cut end lose coordinates),
/// `RoamWalkShareFlow` retries a failed revoke before any new link (`RoamShareRevokePending`, per account),
/// `RoamShareSnapshotPublisher` posts the snapshot and `RoamPlayerExtrasService` revokes all shared walks.
@MainActor final class RecordShareLive: RecordShareData {
    private weak var session: AppSession?
    init(session: AppSession) { self.session = session }

    /// The walk read when the sheet opened (review on #700): trims and the link reuse it, so moving the slider never
    /// reads the stored history again.
    private var opened: (runID: String, record: RoamHistoryRecord)?

    private func readRecord(_ runID: String) -> RoamHistoryRecord? {
        guard let session, let ts = Int64(runID), ts > 0 else { return nil }
        return (try? session.roamExperienceReader.history())?.first { $0.ts == ts }
    }
    private func record(_ runID: String) -> RoamHistoryRecord? {
        opened?.runID == runID ? opened?.record : nil
    }
    private static func places(_ record: RoamHistoryRecord) -> [RoamHistoryPlace] { record.pois.filter { !$0.isDemoEntry } }
    private static func point(_ p: RoamHistoryPoint) -> RecordSharePoint { RecordSharePoint(lat: p.lat, lng: p.lng) }
    /// The link is offered only where it can be made: no snapshot publisher (1.0 has no approval for
    /// `RoamShareSnapshotPublisher.path`), no link choice.
    private func imageOnly(_ record: RoamHistoryRecord) -> RecordShareImageOnly? {
        let reason: RecordShareImageOnly?
        switch RoamWalkShareImageOnly.reason(signedIn: session?.account != nil, record: record) {
        case .signedOut?: reason = .signedOut
        case .noSession?: reason = .noSession
        case .trackExpired?: reason = .trackExpired
        case nil: reason = nil
        }
        return RecordShareImageOnly.offered(linkOpen: session?.makeRoamShareSnapshotPublisher() != nil, reason: reason)
    }

    func recordShareWalk(_ runID: String) async -> RecordShareWalk? {
        opened = nil
        guard let record = readRecord(runID) else { return nil }
        opened = (runID, record)
        return RecordShareWalk(route: record.track.map(Self.point),
                               places: Self.places(record).map { RecordSharePlace(name: $0.name, point: Self.point($0.point)) },
                               imageOnly: imageOnly(record))
    }

    func recordShareKept(_ runID: String, percent: Int) -> RecordShareKept {
        guard let record = record(runID), let trim = RoamWalkShareTrim.trim(record.track, percent: percent) else {
            return RecordShareKept(route: [], placeIndices: [])
        }
        let kept = Self.places(record).enumerated().filter {
            RoamWalkShareTrim.keepsCoordinates($0.element.point, of: record.track, trim: trim)
        }.map { $0.offset }
        return RecordShareKept(route: trim.track.map(Self.point), placeIndices: Set(kept))
    }

    private func flow(_ record: RoamHistoryRecord?) -> RoamWalkShareFlow? {
        guard let session, let capabilities = session.socialRoamCapabilities() else { return nil }
        let publisher = record == nil ? nil : session.makeRoamShareSnapshotPublisher()
        return capabilities.walkShareFlow { percent in
            guard let publisher, let record else { return .unavailable }
            return await publisher.publish(record, includeRoute: true, routeName: record.meaningfulZone, trimPercent: percent)
        }
    }

    func recordShareLink(_ runID: String, percent: Int, audience: RecordShareAudience) async -> RecordShareOutcome {
        guard let record = record(runID), imageOnly(record) == nil, audience.makesLink else { return .imageOnly }
        guard let flow = flow(record) else { return .failed }
        switch await flow.share(audience: .withLink, trimPercent: percent) {
        case .link(let token): return RoamShareSnapshotPublisher.link(token: token).map(RecordShareOutcome.link) ?? .failed
        case .imageOnly: return .imageOnly
        case .revokeStillPending: return .revokeStillPending
        case .failed: return .failed
        }
    }

    func recordShareStopAll() async -> Bool {
        guard let flow = flow(nil) else { return false }
        return await flow.stopAll()
    }
}

extension View {
    /// For App screens that do not import L04Passport (`RoamHistoryDetailView`).
    func roamWalkShareSheet(isPresented: Binding<Bool>, timestamp: Int64, onSaveImage: @escaping () -> Void) -> some View {
        recordShareSheet(isPresented: isPresented, runID: String(timestamp), onSaveImage: onSaveImage)
    }
}
