#if DEBUG
import SwiftUI
import CheinDesign

struct StudioSeason: Decodable, Equatable {
    struct Site: Decodable, Equatable, Identifiable {
        let scene: Int
        let sceneId: UUID
        let bindingRevision: Int
        let label: String
        let receipt: Receipt?
        var id: UUID { sceneId }
    }

    enum Reason: String, Codable {
        case order = "ORDER", eligibility = "ELIGIBILITY"
    }

    struct Receipt: Decodable, Equatable {
        enum Appeal: String, Decodable { case pending = "PENDING", upheld = "UPHELD", dismissed = "DISMISSED" }
        let claimId, requestId, roomId, sceneId: UUID
        let seasonStart, expiresAt: Int64
        let won: Bool
        let appealStatus: Appeal?
        let reason: Reason?
        var claimedAt: Int64? = nil

        func historical(at now: Date = .now) -> Bool {
            guard let claimedAt, (appealStatus == nil) == (reason == nil),
                  seasonStart <= claimedAt, claimedAt < expiresAt, Double(claimedAt) <= now.timeIntervalSince1970 * 1000
            else { return false }
            return StudioSeason.validWeek(start: seasonStart, end: expiresAt)
        }

        func matches(room: UUID, site: UUID, start: Int64, request: UUID, now: Date = .now) -> Bool {
            roomId == room && sceneId == site && requestId == request && seasonStart == start &&
                StudioSeason.current(start: start, end: expiresAt, now: now) &&
                ((appealStatus == nil) == (reason == nil))
        }

        // Human review can resolve a dispute but can never rewrite the recorded order.
        func follows(_ prior: Self) -> Bool {
            claimId == prior.claimId && requestId == prior.requestId && roomId == prior.roomId &&
                sceneId == prior.sceneId && seasonStart == prior.seasonStart && expiresAt == prior.expiresAt &&
                (prior.claimedAt == nil || claimedAt == prior.claimedAt) &&
                won == prior.won && (prior.reason == nil || reason == prior.reason) &&
                (prior.appealStatus == nil || prior.appealStatus == appealStatus ||
                    (prior.appealStatus == .pending && appealStatus != nil))
        }
    }

    let seasonStart, expiresAt: Int64
    let sites: [Site]

    static let week: Int64 = 604_800_000

    static func validWeek(start: Int64, end: Int64) -> Bool {
        // 1970-01-05 00:00 UTC+8 was a Monday. Use a fixed zone, independent of device settings.
        return start > 0 && start <= Int64.max - week && start % week == 316_800_000 &&
            end == start + week
    }

    static func current(start: Int64, end: Int64, now: Date = .now) -> Bool {
        let ms = now.timeIntervalSince1970 * 1000
        return validWeek(start: start, end: end) && Double(start) <= ms && ms < Double(end)
    }

    struct History: Decodable {
        let items: [Receipt]
        let hasMore: Bool

        func valid(after prior: [Receipt], now: Date = .now) -> Bool {
            guard items.count <= 20, !hasMore || items.count == 20,
                  items.allSatisfy({ $0.historical(at: now) }) else { return false }
            let all = prior + items
            return Set(all.map(\.claimId)).count == all.count && Set(all.map(\.requestId)).count == all.count
        }
    }

    func valid(room: UUID, now: Date = .now) -> Bool {
        guard Self.current(start: seasonStart, end: expiresAt, now: now), sites.count <= 128,
              Set(sites.map(\.sceneId)).count == sites.count, Set(sites.map(\.scene)).count == sites.count else { return false }
        var claims = Set<UUID>(), requests = Set<UUID>()
        for site in sites {
            guard (1...128).contains(site.scene), (1...Int(Int32.max)).contains(site.bindingRevision),
                  (1...128).contains(site.label.unicodeScalars.count),
                  !site.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  site.label.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else { return false }
            if let value = site.receipt {
                guard claims.insert(value.claimId).inserted, requests.insert(value.requestId).inserted,
                      value.matches(room: room, site: site.sceneId, start: seasonStart, request: value.requestId, now: now)
                else { return false }
            }
        }
        return true
    }
}

enum StudioSeasonRoute {
    enum Action {
        case status
        case claim(StudioSeason.Site, start: Int64, request: UUID)
        case receipt(UUID)
        case appeal(StudioSeason.Receipt, StudioSeason.Reason, request: UUID)
    }

    case ending(Int, StudioChannelState, Action)
    case history(before: UUID?)
    case historyReceipt(StudioSeason.Receipt)
    case historyAppeal(StudioSeason.Receipt, StudioSeason.Reason, request: UUID)

    init(team: Int, room: StudioChannelState, action: Action) {
        self = .ending(team, room, action)
    }
    @TaskLocal private static var approved: URLRequest?

    private struct Body: Encodable {
        var teamId: Int?
        var roomId: UUID?
        var revision: Int?
        var sceneId: UUID?
        var bindingRevision: Int?
        var seasonStart: Int64?
        var requestId: UUID?
        var claimId: UUID?
        var reason: StudioSeason.Reason?
        var before: UUID?
    }

    func request(baseURL: URL, token: String, now: Date = .now) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var body = Body()
        let path: String
        switch self {
        case .history(let before):
            path = "history"
            body.before = before
        case .historyReceipt(let prior):
            guard prior.historical(at: now) else { throw APIError.invalidRequest }
            path = "receipt"
            body.requestId = prior.requestId
        case .historyAppeal(let prior, let reason, let request):
            guard prior.historical(at: now), prior.appealStatus == nil,
                  request != prior.requestId else { throw APIError.invalidRequest }
            path = "appeal"
            body.claimId = prior.claimId
            body.reason = reason
            body.requestId = request
        case .ending(let team, let room, let action):
            guard team > 0, room.valid, room.finished, room.publication != nil, room.stationPack != nil,
                  (1...Int(Int32.max)).contains(room.revision) else { throw APIError.invalidRequest }
            return try Self.endingRequest(baseURL: baseURL, token: token, team: team, room: room, action: action, now: now)
        }
        return try Self.post(path, body: body, baseURL: baseURL, token: token)
    }

    private static func endingRequest(baseURL: URL, token: String, team: Int, room: StudioChannelState,
                                      action: Action, now: Date) throws -> URLRequest {
        var body = Body()
        let path: String
        switch action {
        case .status, .claim:
            body.teamId = team
            body.roomId = room.roomId
            body.revision = room.revision
            if case let .claim(site, start, request) = action {
                guard start > 0, start <= Int64.max - StudioSeason.week, site.receipt == nil,
                      StudioSeason(seasonStart: start, expiresAt: start + StudioSeason.week, sites: [site])
                        .valid(room: room.roomId, now: now) else { throw APIError.invalidRequest }
                path = "claim"
                body.sceneId = site.sceneId
                body.bindingRevision = site.bindingRevision
                body.seasonStart = start
                body.requestId = request
            } else { path = "status" }
        case .receipt(let request):
            path = "receipt"
            body.requestId = request
        case .appeal(let original, let reason, let request):
            guard original.matches(room: room.roomId, site: original.sceneId, start: original.seasonStart,
                                   request: original.requestId, now: now),
                  original.appealStatus == nil, request != original.requestId else { throw APIError.invalidRequest }
            path = "appeal"
            body.claimId = original.claimId
            body.reason = reason
            body.requestId = request
        }
        return try Self.post(path, body: body, baseURL: baseURL, token: token)
    }

    private static func post(_ path: String, body: Body, baseURL: URL, token: String) throws -> URLRequest {
        let url = baseURL.appendingPathComponent("api/studio/season/" + path)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        request.httpBody = try encoder.encode(body)
        return request
    }

    @MainActor func perform<T: Decodable>(baseURL: URL, token: String,
                                        send: @MainActor (URLRequest) async throws -> T) async throws -> T {
        try Task.checkCancellation()
        let value = try request(baseURL: baseURL, token: token)
        if case .ending(_, let room, _) = self {
            try await room.checkStation(pin: StudioDirectoryRoute.signingPin,
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
        }
        try Task.checkCancellation()
        return try await Self.$approved.withValue(value) { try await send(value) }
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let approved, let url = request.url,
              url.absoluteString == baseURL.appendingPathComponent("api/studio/season/" + url.lastPathComponent).absoluteString,
              url.absoluteString == approved.url?.absoluteString, request.httpMethod == "POST",
              !request.httpShouldHandleCookies, request.httpBodyStream == nil else { return false }
        return request.httpBody == approved.httpBody && request.allHTTPHeaderFields == approved.allHTTPHeaderFields
    }
}

@MainActor struct StudioSeasonHistory: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI

    private typealias Receipt = StudioSeason.Receipt
    private struct Appeal {
        let original: Receipt
        let reason: StudioSeason.Reason
        let request = UUID()
    }
    private struct Job {
        let id = UUID()
        var more = false
        var appeal: Appeal?
    }

    @Environment(\.scenePhase) private var phase
    @State private var records: [Receipt] = []
    @State private var hasMore = false
    @State private var confirmation: Appeal?
    @State private var retry: Appeal?
    @State private var job: Job?
    @State private var notice: String?

    private var active: Bool {
        phase == .active && session === api.session && api.current && (session.account?.id ?? 0) > 0
    }

    var body: some View {
        List {
            if active {
                Section("功能测试 · 待 UI 设计") {
                    Text("按申请时间显示本人虚拟挑战记录（北京时间）。不证明到场，不产生奖励或经营权益。")
                    if let notice { Text(verbatim: notice) }
                    if job != nil { ProgressView() }
                    else {
                        if let retry {
                            Button("核对并重试原请求") { job = Job(appeal: retry) }
                        }
                        Button("刷新挑战记录") { job = Job() }
                        if records.isEmpty && notice == nil { Text("还没有地点挑战记录。") }
                    }
                }
                ForEach(records, id: \.claimId) { record in
                    Section {
                        Text(record.won ? "原始结果 · 取得当周优先" : "原始结果 · 未取得当周优先")
                        if let status = record.appealStatus {
                            Text(record.reason == .order ? "异议原因 · 先后次序" : "异议原因 · 参与资格")
                            switch status {
                            case .pending: Text("异议待人工复核")
                            case .upheld: Text("异议成立，原始次序不变")
                            case .dismissed: Text("异议未成立")
                            }
                        } else {
                            Menu("对本次记录提出异议") {
                                Button("先后次序") { confirmation = Appeal(original: record, reason: .order) }
                                Button("参与资格") { confirmation = Appeal(original: record, reason: .eligibility) }
                            }
                            .disabled(job != nil || retry != nil)
                        }
                    } header: { Text(verbatim: date(record)) }
                }
                if hasMore && job == nil && retry == nil {
                    Button("加载更早记录") { job = Job(more: true) }
                }
            }
        }.cheinListSkin()
        .privacySensitive()
        .navigationTitle("TEST 我的地点挑战")
        .confirmationDialog("确认提交本次异议？", isPresented: Binding(
            get: { active && confirmation != nil }, set: { if !$0 { confirmation = nil } }
        ), titleVisibility: .visible, presenting: confirmation) { appeal in
            Button("确认提交") {
                guard active, job == nil, retry == nil, records.contains(appeal.original) else { return }
                job = Job(appeal: appeal)
            }
            Button("取消", role: .cancel) {}
        } message: { appeal in
            Text("\(date(appeal.original)) · \(appeal.reason == .order ? "先后次序" : "参与资格")。每条记录只能提出一次异议，人工复核不会改变原始次序。")
        }
        .task(id: job?.id) { if let job { await run(job) } }
        .onChange(of: active, initial: true) { _, value in
            clear()
            if value { job = Job() }
        }
        .onDisappear { clear() }
    }

    private func date(_ record: Receipt) -> String {
        guard let ms = record.claimedAt else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 8 * 3_600)
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1_000))
    }

    private func clear() {
        job = nil
        retry = nil
        confirmation = nil
        records = []
        hasMore = false
        notice = nil
    }

    private func send<T: Decodable>(_ route: StudioSeasonRoute, id: UUID) async throws -> T {
        guard active, job?.id == id, !Task.isCancelled else { throw CancellationError() }
        let value: T = try await api.season(route)
        guard active, job?.id == id, !Task.isCancelled else { throw CancellationError() }
        return value
    }

    private func run(_ task: Job) async {
        guard active, task.id == job?.id else { return }
        defer { if task.id == job?.id { job = nil } }
        notice = nil
        do {
            if let appeal = task.appeal {
                guard let index = records.firstIndex(of: appeal.original) else { throw APIError.invalidRequest }
                retry = appeal
                let result = try await confirm(appeal, id: task.id)
                guard active, job?.id == task.id else { return }
                records[index] = result
                notice = String(localized: "已回读确认本人的异议状态。")
            } else {
                let previous = task.more ? records : []
                let page: StudioSeason.History = try await send(.history(before: previous.last?.claimId), id: task.id)
                guard page.valid(after: previous) else { throw APIError.malformedResponse }
                records = previous + page.items
                hasMore = page.hasMore
            }
            retry = nil
        } catch {
            guard active, task.id == job?.id, !Task.isCancelled else { return }
            switch error {
            case APIError.businessCode(400), APIError.businessCode(403), APIError.businessCode(404),
                 APIError.businessCode(409), APIError.httpStatus(400), APIError.httpStatus(403),
                 APIError.httpStatus(404), APIError.httpStatus(409), APIError.invalidRequest:
                clear()
                notice = String(localized: "记录已变更或不可用，请刷新。")
            default:
                notice = retry == nil ? String(localized: "查询失败，请稍后再试。") :
                    String(localized: "结果未确认，可用原请求核对并重试。")
            }
        }
    }

    private func confirm(_ appeal: Appeal, id: UUID) async throws -> Receipt {
        // The history row may be old or have been appealed on another device. Read before every attempt.
        let before: Receipt = try await send(.historyReceipt(appeal.original), id: id)
        guard before.historical(), before.follows(appeal.original) else { throw APIError.malformedResponse }
        if before.appealStatus != nil { return before }
        let ack: Receipt = try await send(.historyAppeal(before, appeal.reason, request: appeal.request), id: id)
        guard ack.historical(), ack.follows(before), ack.reason == appeal.reason else { throw APIError.malformedResponse }
        let latest: Receipt = try await send(.historyReceipt(appeal.original), id: id)
        guard latest.historical(), latest.follows(ack) else { throw APIError.malformedResponse }
        return latest
    }
}

@MainActor struct StudioSeasonPanel: View {
    let api: StudioRemoteAPI
    let team: Int
    let room: StudioChannelState
    let current: () -> Bool

    private struct Intent {
        let site: StudioSeason.Site
        let start: Int64
        let reason: StudioSeason.Reason?
        let request = UUID()
        var original: UUID { site.receipt?.requestId ?? request }
    }
    private struct Job {
        let id = UUID()
        let intent: Intent?
        let retry: Bool
    }

    @Environment(\.scenePhase) private var phase
    @State private var state: StudioSeason?
    @State private var confirming: Intent?
    @State private var pending: Intent?
    @State private var job: Job?
    @State private var message = ""

    private var active: Bool {
        phase == .active && api.current && current() && room.finished && room.publication != nil && room.stationPack != nil
    }

    var body: some View {
        Section {
            if active {
                Text("按服务器收到申请的顺序记录，每周一北京时间零点更新。仅为虚拟挑战，不证明到场，不产生奖励或经营权益。")
                if !message.isEmpty { Text(verbatim: message) }
                if let state, state.valid(room: room.roomId) {
                    if state.sites.isEmpty { Text("本局暂无符合本周条件的地点。") }
                    ForEach(state.sites) { site in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("第 \(site.scene) 场 · \(site.label)")
                            if let receipt = site.receipt {
                                Text(receipt.won ? "原始结果 · 本周优先" : "原始结果 · 未取得本周优先")
                                if let verdict = receipt.appealStatus {
                                    Text(receipt.reason == .order ? "异议原因 · 先后次序" : "异议原因 · 参与资格")
                                    switch verdict {
                                    case .pending: Text("异议待人工复核")
                                    case .upheld: Text("异议成立，原始次序不变")
                                    case .dismissed: Text("异议未成立")
                                    }
                                } else {
                                    Menu("对本次记录提出异议") {
                                        Button("先后次序") { propose(site, .order) }
                                        Button("参与资格") { propose(site, .eligibility) }
                                    }
                                    .accessibilityIdentifier("studio.season.appeal.\(site.scene)")
                                }
                            } else {
                                Button("申请本周虚拟挑战") { propose(site, nil) }
                                    .accessibilityIdentifier("studio.season.claim.\(site.scene)")
                            }
                        }
                        .disabled(job != nil || pending != nil)
                    }
                }
                if job != nil { ProgressView() }
                else {
                    if let pending {
                        Button("核对并重试原请求") { job = Job(intent: pending, retry: true) }
                            .accessibilityIdentifier("studio.season.retry")
                    } else {
                        Button("查询本周地点与本人记录") { job = Job(intent: nil, retry: false) }
                            .accessibilityIdentifier("studio.season.status")
                    }
                }
            }
        } header: { Text("本周地点挑战 · 功能测试 · 待 UI 设计") }
        .privacySensitive()
        .buttonStyle(.borderless)
        .confirmationDialog("确认提交本周记录？", isPresented: Binding(
            get: { active && confirming != nil }, set: { if !$0 { confirming = nil } }
        ), titleVisibility: .visible, presenting: confirming) { intent in
            Button("确认提交") { job = Job(intent: intent, retry: false) }
            Button("取消", role: .cancel) {}
        } message: { intent in
            if let reason = intent.reason {
                Text("\(intent.site.label) · \(reason == .order ? "先后次序" : "参与资格")。每条记录只能提出一次异议，人工复核不会改变原始次序。")
            } else {
                Text("\(intent.site.label) · 本人本周只能在此地点申请一次。")
            }
        }
        .task(id: job?.id) { if let job { await run(job) } }
        .task(id: state?.expiresAt) {
            guard let expiry = state?.expiresAt else { return }
            let delay = Double(expiry) / 1000 - Date().timeIntervalSince1970
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            if !Task.isCancelled && state?.expiresAt == expiry { clear() }
        }
        .onChange(of: active) { _, value in if !value { clear() } }
        .onDisappear { clear() }
    }

    private func clear() {
        job = nil
        pending = nil
        confirming = nil
        state = nil
        message = ""
    }

    private func propose(_ site: StudioSeason.Site, _ reason: StudioSeason.Reason?) {
        guard active, job == nil, pending == nil, let state, state.valid(room: room.roomId),
              state.sites.contains(site), (reason == nil) == (site.receipt == nil),
              site.receipt?.appealStatus == nil else { return }
        confirming = Intent(site: site, start: state.seasonStart, reason: reason)
    }

    private func send<T: Decodable>(_ action: StudioSeasonRoute.Action, job id: UUID) async throws -> T {
        guard active, job?.id == id, !Task.isCancelled else { throw CancellationError() }
        let value: T = try await api.season(.init(team: team, room: room, action: action))
        guard active, job?.id == id, !Task.isCancelled else { throw CancellationError() }
        return value
    }

    private func run(_ operation: Job) async {
        guard active, job?.id == operation.id else { return }
        defer { if job?.id == operation.id { job = nil } }
        message = ""
        do {
            var confirmed: StudioSeason.Receipt?
            if let intent = operation.intent {
                guard let state, state.valid(room: room.roomId), state.seasonStart == intent.start,
                      state.sites.contains(intent.site) else { throw APIError.invalidRequest }
                pending = intent
                confirmed = try await confirm(intent, operation)
            }
            let latest: StudioSeason = try await send(.status, job: operation.id)
            guard latest.valid(room: room.roomId) else { throw APIError.malformedResponse }
            if let state, state.seasonStart == latest.seasonStart {
                for site in latest.sites {
                    if let previous = state.sites.first(where: { $0.id == site.id })?.receipt,
                       site.receipt?.follows(previous) != true { throw APIError.malformedResponse }
                }
            }
            if let confirmed {
                guard let site = operation.intent?.site, latest.sites.contains(where: {
                    $0.id == site.id && $0.bindingRevision == site.bindingRevision &&
                        $0.scene == site.scene && $0.receipt?.follows(confirmed) == true
                }) else { throw APIError.invalidRequest }
                message = "已独立核对本人的本周记录。"
            }
            pending = nil
            state = latest
        } catch {
            guard active, job?.id == operation.id, !Task.isCancelled else { return }
            switch error {
            case APIError.businessCode(400), APIError.httpStatus(400),
                 APIError.businessCode(403), APIError.httpStatus(403),
                 APIError.businessCode(404), APIError.httpStatus(404),
                 APIError.businessCode(409), APIError.httpStatus(409), APIError.invalidRequest:
                clear()
                message = "地点、资格或本周记录有变化，请重新查询。"
            default:
                message = pending == nil ? "查询失败，请稍后再试。" : "结果未确认，可用原请求核对并重试。"
            }
        }
    }

    private func confirm(_ intent: Intent, _ job: Job) async throws -> StudioSeason.Receipt {
        func verified(_ value: StudioSeason.Receipt) throws -> StudioSeason.Receipt {
            guard value.matches(room: room.roomId, site: intent.site.id, start: intent.start, request: intent.original),
                  intent.site.receipt.map({ value.follows($0) }) ?? true else { throw APIError.malformedResponse }
            return value
        }
        if job.retry {
            do {
                let prior = try verified(await send(.receipt(intent.original), job: job.id))
                if prior.reason == intent.reason { return prior }
                guard prior.reason == nil else { throw APIError.invalidRequest }
            } catch APIError.businessCode(404) where intent.reason == nil,
                    APIError.httpStatus(404) where intent.reason == nil {
                // No receipt yet. Only an explicit retry may repeat the identical claim UUID.
            }
        }
        let action: StudioSeasonRoute.Action
        if let original = intent.site.receipt, let reason = intent.reason {
            action = .appeal(original, reason, request: intent.request)
        } else {
            action = .claim(intent.site, start: intent.start, request: intent.request)
        }
        let ack = try verified(await send(action, job: job.id))
        let value = try verified(await send(.receipt(intent.original), job: job.id))
        guard ack.reason == intent.reason, value.follows(ack) else { throw APIError.malformedResponse }
        return value
    }
}
#endif
