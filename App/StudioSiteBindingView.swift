#if DEBUG
import CryptoKit
import SwiftUI

struct StudioLandmarks: Decodable {
    struct Entry: Decodable {
        let number: Int
        let sceneId: UUID
        let landmark: String
    }
    let submissionId: UUID
    let digest: String
    let sites: [Entry]

    func matches(_ receipt: StudioReviewReceipt) -> Bool {
        guard receipt.status == .approved, submissionId == receipt.submissionId, digest == receipt.digest,
              sites.count <= 128, Set(sites.map(\.sceneId)).count == sites.count else { return false }
        var last = 0
        for site in sites {
            guard site.number > last, site.number <= 128,
                  !site.landmark.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            last = site.number
        }
        return true
    }
}

enum StudioSiteBindingRoute {
    struct Command: Codable {
        let submissionId: UUID
        let projectId: UUID
        let version: Int
        let sceneId: UUID
        let requestId: UUID
        let expectedRevision: Int
        let mode: String
        let placeId: Int?
        let observation: String?
        let accessibleAlternative: String?
        let opensAt: String?
        let closesAt: String?
        var closedDates: [String]? = nil

        static func validDates(_ dates: [String], limit: Int) -> Bool {
            guard dates.count <= limit, Set(dates).count == dates.count else { return false }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .gmt
            return dates.allSatisfy { value in
                guard value.range(of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}$"#, options: .regularExpression) != nil,
                      value.utf8.count == 10 else { return false }
                let parts = value.split(separator: "-").compactMap { Int($0) }
                guard parts.count == 3, parts[0] > 0 else { return false }
                return DateComponents(year: parts[0], month: parts[1], day: parts[2]).isValidDate(in: calendar)
            }
        }

        var valid: Bool {
            guard (1...Int(Int32.max)).contains(version), (0..<Int(Int32.max)).contains(expectedRevision) else { return false }
            guard Self.validDates(closedDates ?? [], limit: 64) else { return false }
            if mode == "archiveOnly" || mode == "closures" {
                guard placeId == nil, observation == nil, accessibleAlternative == nil,
                      opensAt == nil, closesAt == nil else { return false }
                return mode == "archiveOnly" ? closedDates == nil : expectedRevision > 0 && closedDates?.isEmpty == false
            }
            guard mode == "candidate", let placeId, placeId > 0, let observation, let accessibleAlternative,
                  let opensAt, let closesAt, opensAt != closesAt else { return false }
            return [observation, accessibleAlternative].allSatisfy {
                !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.unicodeScalars.count <= 300 &&
                $0.rangeOfCharacter(from: .controlCharacters) == nil
            } && [opensAt, closesAt].allSatisfy {
                $0.utf8.count == 5 && $0.range(of: #"^([01][0-9]|2[0-3]):[0-5][0-9]$"#, options: .regularExpression) != nil
            }
        }
    }

    case landmarks(UUID)
    case status(UUID, UUID, Int, UUID)
    case bind(Command)

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token), baseURL.scheme == "https" else { throw APIError.invalidRequest }
        let path: String, data: Data?
        switch self {
        case let .landmarks(submission):
            path = "landmarks?submissionId=\(submission)"
            data = nil
        case let .status(submission, project, version, scene):
            guard (1...Int(Int32.max)).contains(version) else { throw APIError.invalidRequest }
            path = "status?submissionId=\(submission)&projectId=\(project)&version=\(version)&sceneId=\(scene)"
            data = nil
        case .bind(let command):
            guard command.valid else { throw APIError.invalidRequest }
            path = "bind"
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            data = try encoder.encode(command)
        }
        guard let url = URL(string: baseURL.appendingPathComponent("api/studio/sites/").absoluteString + path)
        else { throw APIError.invalidRequest }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpShouldHandleCookies = false
        request.httpMethod = data == nil ? "GET" : "POST"
        request.httpBody = data
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if data != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        return request
    }

    // StudioRemoteRoute.accepts reconstructs the canonical URL, headers and exact bytes.
    static func parse(_ request: URLRequest) -> Self? {
        guard let url = request.url, !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false), parts.scheme == "https",
              parts.fragment == nil else { return nil }
        if parts.path.hasSuffix("/api/studio/sites/landmarks") {
            guard request.httpMethod == "GET", request.httpBody == nil, let q = parts.queryItems,
                  q.map(\.name) == ["submissionId"], let id = UUID(uuidString: q[0].value ?? "") else { return nil }
            return .landmarks(id)
        }
        if parts.path.hasSuffix("/api/studio/sites/status") {
            guard request.httpMethod == "GET", request.httpBody == nil, let q = parts.queryItems,
                  q.map(\.name) == ["submissionId", "projectId", "version", "sceneId"],
                  let submission = UUID(uuidString: q[0].value ?? ""), let project = UUID(uuidString: q[1].value ?? ""),
                  let version = Int(q[2].value ?? ""), (1...Int(Int32.max)).contains(version),
                  let scene = UUID(uuidString: q[3].value ?? "") else { return nil }
            return .status(submission, project, version, scene)
        }
        guard parts.path.hasSuffix("/api/studio/sites/bind"), parts.query == nil, request.httpMethod == "POST",
              let data = request.httpBody, data.count <= 4096,
              let command = try? JSONDecoder().decode(Command.self, from: data), command.valid else { return nil }
        return .bind(command)
    }
}

struct StudioSiteBindingStatus: Decodable {
    enum Mode: String, Decodable { case archiveOnly, candidate, reviewed, suspended }
    let submissionId: UUID
    let projectId: UUID
    let version: Int
    let sceneId: UUID
    let bindingId: UUID?
    let bindingRevision: Int
    let mode: Mode
    let canVisit: Bool
    let placeId: Int?
    let observation: String?
    let accessibleAlternative: String?
    let opensAt: String?
    let closesAt: String?
    let validUntil: Int64?
    let feedback: String?
    var closedDates: [String]? = nil

    func confirms(_ submitted: StudioSiteBindingRoute.Command, after previous: Self?) -> Bool {
        guard submitted.valid, submissionId == submitted.submissionId, projectId == submitted.projectId,
              version == submitted.version, sceneId == submitted.sceneId,
              bindingRevision == submitted.expectedRevision + 1 else { return false }
        let requested = Set(submitted.closedDates ?? [])
        if submitted.mode == "closures" {
            guard let previous, previous.mode == .reviewed, previous.bindingId == bindingId,
                  previous.bindingRevision == submitted.expectedRevision else { return false }
            return (mode == .reviewed || mode == .archiveOnly) && previous.placeId == placeId &&
                previous.opensAt == opensAt && previous.closesAt == closesAt && validUntil == previous.validUntil &&
                Set(closedDates ?? []) == requested.union(previous.closedDates ?? [])
        }
        return mode.rawValue == submitted.mode && placeId == submitted.placeId &&
            opensAt == submitted.opensAt && closesAt == submitted.closesAt && Set(closedDates ?? []) == requested
    }

    func matches(_ receipt: StudioReviewReceipt, scene: UUID, after previous: Self?) -> Bool {
        guard receipt.status == .approved, submissionId == receipt.submissionId, projectId == receipt.projectId,
              version == receipt.version, sceneId == scene, bindingRevision >= 0,
              StudioSiteBindingRoute.Command.validDates(closedDates ?? [], limit: 366),
              (bindingRevision == 0) == (bindingId == nil), !canVisit || mode == .reviewed,
              mode != .reviewed || ((validUntil ?? 0) > 0 && (placeId ?? 0) > 0),
              mode == .archiveOnly || bindingId != nil else { return false }
        guard let previous else { return true }
        return previous.sceneId == scene && previous.submissionId == submissionId &&
            bindingRevision >= previous.bindingRevision && (previous.bindingId == nil || bindingId == previous.bindingId)
    }
}

/// Both reads are authenticated against the same owner. Keep only metadata, never the script.
struct StudioReleaseSiteSource {
    let owner: Int
    let submissionId, vaultId, projectId: UUID
    let version: Int
    let digest: String

    init?(owner: Int, item: StudioReleasePage.Item, copy: StudioManuscript) {
        guard owner > 0, item.id > 0, item.info.valid, (1...Int(Int32.max)).contains(item.version),
              item.submissionId == copy.submissionId, item.version == copy.version, item.digest == copy.digest,
              !copy.document.isEmpty, copy.document.utf8.count <= StudioStory.fileLimit,
              SHA256.hash(data: Data(copy.document.utf8)).map({ String(format: "%02x", $0) }).joined() == copy.digest
        else { return nil }
        self.owner = owner
        submissionId = copy.submissionId
        vaultId = copy.vaultId
        projectId = copy.projectId
        version = copy.version
        digest = copy.digest
    }

    var statusRoute: StudioRemoteRoute { .submissionStatus(vaultId, projectId, version) }

    func matches(_ receipt: StudioReviewReceipt, viewer: Int?) -> Bool {
        viewer == owner && receipt.status == .approved && receipt.submissionId == submissionId &&
            receipt.vaultId == vaultId && receipt.projectId == projectId &&
            receipt.version == version && receipt.digest == digest
    }
}

@MainActor struct StudioReleaseSiteEntry: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let item: StudioReleasePage.Item
    let owner: Int
    @State private var verified: (StudioReleaseSiteSource, StudioReviewReceipt)?
    @State private var failed = false
    @State private var attempt = UUID()

    private var current: Bool { session === api.session && api.current && owner > 0 && session.account?.id == owner }

    var body: some View {
        List {
            if !current {
                Text("账号已变化，请重新打开")
            } else if let (source, receipt) = verified, source.matches(receipt, viewer: session.account?.id) {
                StudioSiteBindingView(receipt: receipt, api: api, session: session)
            } else if failed {
                Button("未能核实本版审核状态，重新核对") { attempt = UUID() }
            } else {
                ProgressView("正在核对已审版本")
            }
        }
        .navigationTitle("TEST 站点管理")
        .privacySensitive()
        .task(id: attempt) { await verify() }
        .onChange(of: current) { _, active in if !active { verified = nil } }
        .onDisappear { verified = nil }
    }

    private func verify() async {
        guard current else { return }
        verified = nil
        failed = false
        do {
            let copy: StudioManuscript = try await api.send(.manuscript(item.submissionId))
            guard current, !Task.isCancelled else { return }
            guard let source = StudioReleaseSiteSource(owner: owner, item: item, copy: copy)
            else { throw APIError.malformedResponse }
            let receipt: StudioReviewReceipt = try await api.send(source.statusRoute)
            guard current, !Task.isCancelled else { return }
            guard source.matches(receipt, viewer: session.account?.id) else { throw APIError.malformedResponse }
            verified = (source, receipt)
        } catch {
            if current, !Task.isCancelled { failed = true }
        }
    }
}

@MainActor struct StudioSiteBindingView: View {
    let receipt: StudioReviewReceipt
    let api: StudioRemoteAPI
    @ObservedObject var session: AppSession

    private struct Site: Identifiable {
        let id: UUID
        let label: String
        let eligible: Bool
    }

    @State private var sites: [Site] = []
    @State private var selected: Site?
    @State private var status: StudioSiteBindingStatus?
    @State private var place = ""
    @State private var observation = ""
    @State private var alternative = ""
    @State private var opensAt = ""
    @State private var closesAt = ""
    @State private var closedDates = ""
    @State private var operation: Task<Void, Never>?
    @State private var pending: StudioSiteBindingRoute.Command?
    @State private var message = ""

    var body: some View {
        Section("TEST 站点核验") {
            if api.current && receipt.status == .approved {
                Button("读取本版现场站点") { load() }
                    .accessibilityIdentifier("studio.site.load")
                ForEach(sites) { site in
                    if site.eligible {
                        Button(site.label) { select(site) }
                    } else {
                        Text(verbatim: "\(site.label) · 仅查档")
                    }
                }
                if let selected {
                    Text(verbatim: selected.label).bold()
                    Button("刷新站点状态") { select(selected) }
                    if let status { editor(selected, status) }
                }
                if operation != nil { ProgressView() }
                if let pending {
                    Button("重试上次提交") { submit(pending) }
                }
                if !message.isEmpty { Text(message) }
            }
        }
        .disabled(operation != nil)
        .privacySensitive()
        .onChange(of: api.current) { _, active in if !active { clear() } }
        .onChange(of: receipt.submissionId) { _, _ in clear() }
        .onDisappear { clear() }
    }

    @ViewBuilder private func editor(_ site: Site, _ value: StudioSiteBindingStatus) -> some View {
        switch value.mode {
        case .archiveOnly: Text("仅查档")
        case .candidate: Text("待实地核验，仅查档")
        case .suspended: Text("已停用，仅查档")
        case .reviewed:
            if let expires = value.validUntil {
                TimelineView(.periodic(from: .now, by: 30)) { tick in
                    let date = Date(timeIntervalSince1970: Double(expires) / 1000)
                    if date <= tick.date {
                        Text("核验已过期，仅查档")
                    } else {
                        Text(value.canVisit ? "上次刷新时在核验开放时段内" : "上次刷新时已闭场，仅查档")
                        LabeledContent("核验有效至", value: date.formatted())
                    }
                }
            }
        }
        if let feedback = value.feedback { Text(verbatim: feedback) }
        TextField("公开目录地点编号", text: $place).keyboardType(.numberPad)
        TextField("公共观察点与安全站位", text: $observation)
        TextField("无障碍或室内替代方式", text: $alternative)
        TextField("每日开放时间（北京时间 HH:mm）", text: $opensAt)
        TextField("每日关闭时间（北京时间 HH:mm）", text: $closesAt)
        if let dates = value.closedDates, !dates.isEmpty {
            Text(verbatim: "已闭场日期 · " + dates.joined(separator: "、"))
        }
        TextField("闭场日 YYYY-MM-DD，多个用逗号分隔", text: $closedDates)
            .onChange(of: value.bindingRevision, initial: true) { _, _ in closedDates = "" }
            .onDisappear { closedDates = "" }
        if value.mode == .reviewed {
            Button("追加临时闭场日") { prepare(site, value, archive: false, closures: true) }
                .disabled(closedDates.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("studio.site.closeDates")
        }
        Text("关闭早于开放即跨夜。闭场日全天关闭，跨夜场次也不会延至次日。追加闭场日立即生效。重新提交候选会替换全部日期，需重新核验。")
        Text("请勿填写个人位置、联系方式或答案。")
        Button("提交候选地点核验") { prepare(site, value, archive: false) }
            .accessibilityIdentifier("studio.site.bind")
        if value.bindingId != nil && value.mode != .archiveOnly {
            Button("改为仅查档") { prepare(site, value, archive: true) }
        }
    }

    private func load() {
        guard operation == nil, api.current, receipt.status == .approved else { return }
        clear()
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let page: StudioLandmarks = try await api.send(.site(.landmarks(receipt.submissionId)))
                guard api.current, !Task.isCancelled else { return }
                guard page.matches(receipt) else { throw APIError.malformedResponse }
                sites = page.sites.map { site in
                    Site(id: site.sceneId, label: "第 \(site.number) 场 · \(site.landmark)",
                         eligible: StudioSitePuzzle.allowsVisit(site.landmark))
                }
                if sites.isEmpty { message = "本版没有现场观察场景。" }
            } catch {
                guard api.current, !Task.isCancelled else { return }
                message = "无法核对已审版本的站点，请刷新审核状态。"
            }
        }
    }

    private func select(_ site: Site) {
        guard operation == nil, site.eligible, api.current else { return }
        selected = site
        pending = nil
        let previous = status?.sceneId == site.id ? status : nil
        status = nil
        run(.status(receipt.submissionId, receipt.projectId, receipt.version, site.id), site.id, previous)
    }

    private func prepare(_ site: Site, _ value: StudioSiteBindingStatus, archive: Bool, closures: Bool = false) {
        let raw = closedDates.trimmingCharacters(in: .whitespacesAndNewlines)
        let dates = raw.replacingOccurrences(of: "，", with: ",").components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let candidate = !archive && !closures
        let command = StudioSiteBindingRoute.Command(
            submissionId: receipt.submissionId, projectId: receipt.projectId, version: receipt.version, sceneId: site.id,
            requestId: UUID(), expectedRevision: value.bindingRevision,
            mode: archive ? "archiveOnly" : (closures ? "closures" : "candidate"),
            placeId: candidate ? Int(place) : nil, observation: candidate ? observation : nil,
            accessibleAlternative: candidate ? alternative : nil, opensAt: candidate ? opensAt : nil,
            closesAt: candidate ? closesAt : nil, closedDates: archive || raw.isEmpty ? nil : dates)
        guard command.valid else {
            message = closures || (!raw.isEmpty && !StudioSiteBindingRoute.Command.validDates(dates, limit: 64))
                ? "请填写有效闭场日，例如 2026-12-31。单次最多 64 天，日期不可重复。"
                : "请填写目录编号、两项说明和开放时段，例如 22:00 到 02:00。"
            return
        }
        submit(command)
    }

    private func submit(_ command: StudioSiteBindingRoute.Command) {
        guard operation == nil, api.current, command.submissionId == receipt.submissionId,
              command.sceneId == selected?.id, selected?.eligible == true,
              command.expectedRevision == status?.bindingRevision else { return }
        pending = command
        run(.bind(command), command.sceneId, status)
    }

    private func run(_ route: StudioSiteBindingRoute, _ scene: UUID, _ previous: StudioSiteBindingStatus?) {
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let result: StudioSiteBindingStatus = try await api.send(.site(route))
                guard api.current, !Task.isCancelled, selected?.id == scene else { return }
                guard result.matches(receipt, scene: scene, after: previous) else { throw APIError.malformedResponse }
                if case .bind(let submitted) = route {
                    guard result.confirms(submitted, after: previous)
                    else { throw APIError.malformedResponse }
                }
                pending = nil
                status = result
                place = result.placeId.map { String($0) } ?? ""
                observation = result.observation ?? ""
                alternative = result.accessibleAlternative ?? ""
                opensAt = result.opensAt ?? ""
                closesAt = result.closesAt ?? ""
            } catch {
                guard api.current, !Task.isCancelled, selected?.id == scene else { return }
                switch error {
                case APIError.businessCode(409):
                    pending = nil
                    status = nil
                    message = "站点版本有变，请先刷新。"
                case APIError.businessCode(400), APIError.businessCode(422):
                    pending = nil
                    message = "请核对公开地点编号、站位和开放时段。"
                case APIError.businessCode(404):
                    pending = nil
                    status = nil
                    message = "本版现场站点不可用。"
                default:
                    message = "未能确认站点状态，请重试或刷新。"
                }
            }
        }
    }

    private func clear() {
        operation?.cancel()
        operation = nil
        sites = []
        selected = nil
        status = nil
        pending = nil
        place = ""
        observation = ""
        alternative = ""
        opensAt = ""
        closesAt = ""
        message = ""
    }
}
#endif
