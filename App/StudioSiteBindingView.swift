#if DEBUG
import CryptoKit
import SwiftUI
import CheinDesign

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

struct StudioPlacePage: Decodable {
    struct Place: Decodable, Identifiable, Equatable {
        let placeId: Int
        let name, address: String
        var id: Int { placeId }
    }
    let submissionId: UUID
    let digest: String
    let sceneId: UUID
    let city: String
    let items: [Place]
    let nextAfterId: Int?

    func matches(_ input: StudioSiteBindingRoute.Search, digest: String) -> Bool {
        guard input.valid, submissionId == input.submissionId, sceneId == input.sceneId, self.digest == digest,
              city == input.city, items.count <= 20 else { return false }
        var last = input.afterId ?? 0
        for item in items {
            guard item.placeId > last,
                  StudioSiteBindingRoute.Search.visible(item.name, limit: 128),
                  StudioSiteBindingRoute.Search.visible(item.address, limit: 256),
                  item.name.range(of: input.query, options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]) != nil
            else { return false }
            last = item.placeId
        }
        // Invalid catalog entries are withheld. Even a page with no displayable rows may have a successor.
        guard let nextAfterId else { return true }
        return nextAfterId > (input.afterId ?? 0) && nextAfterId >= last
    }
}

enum StudioSiteBindingRoute {
    struct Search: Codable, Equatable {
        let submissionId, projectId: UUID
        let version: Int
        let sceneId: UUID
        let city, query: String
        let afterId: Int?

        static func visible(_ value: String, limit: Int) -> Bool {
            guard (1...limit).contains(value.unicodeScalars.count),
                  value == value.trimmingCharacters(in: .whitespacesAndNewlines),
                  value.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else { return false }
            let normalized = value.precomposedStringWithCompatibilityMapping
            return normalized.range(of: #"(?i)://|www\.|[<>@]|1[3-9][0-9]{9}|[0-9]{17}[0-9x]|(?:mailto|tel|data|file|javascript)\s*:"#,
                                    options: .regularExpression) == nil
        }

        var valid: Bool {
            (1...Int(Int32.max)).contains(version) && RoamCityGuideCatalog.cities.contains { $0.id == city } &&
            (afterId ?? 1) > 0 && query.unicodeScalars.count >= 2 && Self.visible(query, limit: 48)
        }
    }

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
        var survey: StudioSiteSurvey? = nil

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
                guard survey == nil, placeId == nil, observation == nil, accessibleAlternative == nil,
                      opensAt == nil, closesAt == nil else { return false }
                return mode == "archiveOnly" ? closedDates == nil : expectedRevision > 0 && closedDates?.isEmpty == false
            }
            guard mode == "candidate", survey?.valid != false, let placeId, placeId > 0, let observation, let accessibleAlternative,
                  let opensAt, let closesAt, opensAt != closesAt else { return false }
            return [observation, accessibleAlternative].allSatisfy { StudioSiteSurvey.safe($0, limit: 300) } &&
            [opensAt, closesAt].allSatisfy {
                $0.utf8.count == 5 && $0.range(of: #"^([01][0-9]|2[0-3]):[0-5][0-9]$"#, options: .regularExpression) != nil
            }
        }
    }

    case landmarks(UUID)
    case photos(beforeId: Int?)
    case status(UUID, UUID, Int, UUID)
    case search(Search)
    case bind(Command)

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token), baseURL.scheme == "https" else { throw APIError.invalidRequest }
        let path: String, data: Data?
        switch self {
        case .photos(let before):
            guard (before ?? 1) > 0 else { throw APIError.invalidRequest }
            path = "photos" + (before.map { "?beforeId=\($0)" } ?? "")
            data = nil
        case let .landmarks(submission):
            path = "landmarks?submissionId=\(submission)"
            data = nil
        case let .status(submission, project, version, scene):
            guard (1...Int(Int32.max)).contains(version) else { throw APIError.invalidRequest }
            path = "status?submissionId=\(submission)&projectId=\(project)&version=\(version)&sceneId=\(scene)"
            data = nil
        case .search(let input):
            guard input.valid else { throw APIError.invalidRequest }
            path = "search"
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            data = try encoder.encode(input)
        case .bind(let command):
            guard command.valid else { throw APIError.invalidRequest }
            path = "bind"
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            data = try encoder.encode(command)
            guard (data?.count ?? 0) <= 12 * 1024 else { throw APIError.invalidRequest }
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
        if parts.path.hasSuffix("/api/studio/sites/photos") {
            guard request.httpMethod == "GET", request.httpBody == nil else { return nil }
            if parts.query == nil { return .photos(beforeId: nil) }
            guard let q = parts.queryItems, q.map(\.name) == ["beforeId"],
                  let id = Int(q[0].value ?? ""), id > 0, parts.percentEncodedQuery == "beforeId=\(id)" else { return nil }
            return .photos(beforeId: id)
        }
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
        if parts.path.hasSuffix("/api/studio/sites/search") {
            guard parts.query == nil, request.httpMethod == "POST", let body = request.httpBody,
                  body.count <= 1024, let input = try? JSONDecoder().decode(Search.self, from: body),
                  input.valid else { return nil }
            return .search(input)
        }
        guard parts.path.hasSuffix("/api/studio/sites/bind"), parts.query == nil, request.httpMethod == "POST",
              let data = request.httpBody, data.count <= 12 * 1024,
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
    var survey: StudioSiteSurvey? = nil
    var surveyState: StudioSiteSurvey.State? = nil
    var checkedAt: Int64? = nil
    var photoAvailable: Bool? = nil

    var consistentSurvey: Bool {
        guard let survey else {
            return (surveyState == nil || surveyState == StudioSiteSurvey.State.none) && checkedAt == nil && photoAvailable != true
        }
        guard survey.valid, let surveyState, (placeId ?? 0) > 0 else { return false }
        switch surveyState {
        case .none: return false
        case .pending:
            return mode == .candidate && !canVisit && photoAvailable == true && checkedAt == nil && validUntil == nil
        case .verified:
            guard mode == .reviewed, photoAvailable == true, let checkedAt, let validUntil else { return false }
            return checkedAt >= survey.photo.observedAt && checkedAt < validUntil &&
                validUntil <= survey.photo.observedAt + StudioSiteSurvey.Photo.lifetime
        case .recheck:
            return !canVisit && mode != .reviewed && (mode == .archiveOnly || checkedAt == nil) &&
                (mode != .candidate || photoAvailable == false)
        }
    }

    func confirms(_ submitted: StudioSiteBindingRoute.Command, after previous: Self?) -> Bool {
        guard submitted.valid, consistentSurvey, submissionId == submitted.submissionId, projectId == submitted.projectId,
              version == submitted.version, sceneId == submitted.sceneId,
              bindingRevision == submitted.expectedRevision + 1 else { return false }
        let requested = Set(submitted.closedDates ?? [])
        if submitted.mode == "closures" {
            guard let previous, previous.mode == .reviewed, previous.bindingId == bindingId,
                  previous.bindingRevision == submitted.expectedRevision else { return false }
            return (mode == .reviewed || mode == .archiveOnly) && previous.placeId == placeId &&
                survey == previous.survey && observation == previous.observation &&
                accessibleAlternative == previous.accessibleAlternative && feedback == previous.feedback &&
                previous.opensAt == opensAt && previous.closesAt == closesAt && validUntil == previous.validUntil &&
                Set(closedDates ?? []) == requested.union(previous.closedDates ?? [])
        }
        return mode.rawValue == submitted.mode && placeId == submitted.placeId &&
            survey == submitted.survey && observation == submitted.observation &&
            accessibleAlternative == submitted.accessibleAlternative &&
            opensAt == submitted.opensAt && closesAt == submitted.closesAt && Set(closedDates ?? []) == requested
    }

    func matches(_ receipt: StudioReviewReceipt, scene: UUID, after previous: Self?) -> Bool {
        guard receipt.status == .approved, submissionId == receipt.submissionId, projectId == receipt.projectId,
              version == receipt.version, sceneId == scene, (0...Int(Int32.max)).contains(bindingRevision), consistentSurvey,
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
        }.cheinListSkin()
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
    @State private var city = "SH"
    @State private var keyword = ""
    @State private var results: StudioPlacePage?
    @State private var place: StudioPlacePage.Place?
    @State private var observation = ""
    @State private var alternative = ""
    @State private var opensAt = ""
    @State private var closesAt = ""
    @State private var closedDates = ""
    @State private var operation: Task<Void, Never>?
    @State private var pending: StudioSiteBindingRoute.Command?
    @State private var confirming: StudioSiteBindingRoute.Command?
    @State private var surveying = false
    @State private var survey = StudioSiteSurvey.Draft()
    @Environment(\.scenePhase) private var phase
    @State private var message = ""

    var body: some View {
        Section("TEST 站点核验 · 功能测试 · 待 UI 设计") {
            if active {
                Button("读取本版现场站点") { load() }
                    .accessibilityIdentifier("studio.site.load")
                ForEach(sites) { site in
                    if site.eligible {
                        Button(site.label) { select(site) }
                    } else {
                        Text("\(site.label) · 仅查档")
                    }
                }
                if let selected {
                    Text(verbatim: selected.label).bold()
                    Button("刷新站点状态") { select(selected) }
                    if let status { editor(selected, status).disabled(pending != nil) }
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
        .confirmationDialog("确认提交站点资料？", isPresented: Binding(
            get: { active && confirming != nil }, set: { if !$0 { confirming = nil } }
        ), titleVisibility: .visible, presenting: confirming) { command in
            Button("确认提交") { submit(command) }
            Button("取消", role: .cancel) {}
        } message: { command in
            if command.survey != nil {
                Text("将引用本人已审图片供获授权的审核员核对。提交后先仅查档，审核通过前没有勘验资格。")
            } else {
                Text("操作后将清除原勘验资料和资格。基础核验不提供勘验推荐资格。")
            }
        }
        .onChange(of: active) { _, active in if !active { clear() } }
        .onChange(of: receipt.submissionId) { _, _ in clear() }
        .onDisappear { clear() }
    }

    private var active: Bool {
        phase == .active && session === api.session && api.current && receipt.status == .approved
    }

    @ViewBuilder private func editor(_ site: Site, _ value: StudioSiteBindingStatus) -> some View {
        switch value.mode {
        case .archiveOnly: Text("仅查档")
        case .candidate: Text("候选地点待核验，仅查档")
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
        switch value.surveyState ?? .none {
        case .none: Text("未提交实地勘验，没有勘验推荐资格。")
        case .pending: Text("实地勘验待复核。")
        case .recheck: Text("需重新核验。请核对图片有效期、站点变化和审核反馈。")
        case .verified:
            if let checked = value.checkedAt {
                Text("上次刷新时实地勘验通过 · \(Date(timeIntervalSince1970: Double(checked) / 1000), format: .dateTime)")
            }
        }
        if let evidence = value.survey {
            Text("上次提交 · 素材 \(evidence.photo.assetId) · 版本 \(evidence.photo.version) · \(evidence.photo.date, format: .dateTime)")
            if value.photoAvailable != true { Text("图片已失效，请重新选择合规素材。") }
            LabeledContent("许可依据", value: evidence.permissionBasis)
            LabeledContent("室内替代", value: evidence.indoorAlternative)
            LabeledContent("风险说明", value: evidence.safetyNotice)
            LabeledContent("住宅距离（米）", value: String(evidence.residentialDistanceM))
            LabeledContent("距离依据", value: evidence.residentialBasis)
        }
        if let feedback = value.feedback { LabeledContent("审核反馈", value: feedback) }
        picker(site, value).disabled(pending != nil)
        TextField("公共观察点与安全站位", text: $observation)
        TextField("无障碍或室内替代方式", text: $alternative)
        TextField("每日开放时间（北京时间 HH:mm）", text: $opensAt)
        TextField("每日关闭时间（北京时间 HH:mm）", text: $closesAt)
        if let dates = value.closedDates, !dates.isEmpty {
            let closed = dates.joined(separator: "、")
            Text("已闭场日期 · \(closed)")
        }
        TextField("闭场日 YYYY-MM-DD，多个用逗号分隔", text: $closedDates)
        if value.mode == .reviewed {
            Button("追加临时闭场日") { prepare(site, value, archive: false, closures: true) }
                .disabled(closedDates.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("studio.site.closeDates")
        }
        Text("关闭早于开放即跨夜。闭场日全天关闭，跨夜场次也不会延至次日。追加闭场日立即生效。重新提交候选会替换全部日期，需重新核验。")
        Text("请勿填写个人位置、联系方式或答案。")
        if let place {
            Toggle("同时申请实地勘验", isOn: $surveying).toggleStyle(.chein)
                .onChange(of: surveying) { _, enabled in if !enabled { survey = .init() } }
            if surveying {
                StudioSiteSurveyForm(draft: $survey, city: city) { before in
                    guard active, selected?.id == site.id, self.place?.id == place.id else { throw CancellationError() }
                    return try await api.send(.site(.photos(beforeId: before)))
                }
                .id(place.id)
            } else {
                Text("只申请基础核验，不获得实地勘验推荐资格。")
            }
        }
        Button(surveying ? LocalizedStringKey("提交候选与勘验资料") : LocalizedStringKey("提交候选地点核验")) { prepare(site, value, archive: false) }
            .disabled(place == nil || pending != nil)
            .accessibilityIdentifier("studio.site.bind")
        if value.bindingId != nil && value.mode != .archiveOnly {
            Button("改为仅查档") { prepare(site, value, archive: true) }
        }
    }

    @ViewBuilder private func picker(_ site: Site, _ value: StudioSiteBindingStatus) -> some View {
        if let place {
            LabeledContent("已选地点", value: place.name)
            Text(verbatim: place.address)
        } else if let id = value.placeId {
            LabeledContent("上次提交的地点编号", value: String(id))
        }
        Picker("地点城市", selection: $city) {
            ForEach(RoamCityGuideCatalog.cities, id: \.id) { item in
                Text(verbatim: item.name).tag(item.id)
            }
        }
        .onChange(of: city) { _, _ in resetResults() }
        TextField("输入公开地名，至少两个字", text: $keyword)
            .autocorrectionDisabled()
            .onChange(of: keyword) { _, _ in resetResults() }
            .accessibilityIdentifier("studio.site.keyword")
        let input = StudioSiteBindingRoute.Search(submissionId: receipt.submissionId, projectId: receipt.projectId,
            version: receipt.version, sceneId: site.id, city: city,
            query: keyword.trimmingCharacters(in: .whitespacesAndNewlines), afterId: nil)
        Button("查找公开地点") { search(input) }
            .disabled(!input.valid)
            .accessibilityIdentifier("studio.site.search")
        if let results {
            if results.items.isEmpty { Text("本页没有可选地点") }
            ForEach(results.items) { item in
                Button {
                    resetSurvey()
                    place = item
                    self.results = nil
                    message = ""
                } label: {
                    VStack(alignment: .leading) {
                        Text(verbatim: item.name)
                        Text(verbatim: item.address).font(.caption)
                    }
                }
                .accessibilityIdentifier("studio.site.choice.\(item.id)")
            }
            if let after = results.nextAfterId {
                Button("下一页地点") {
                    search(.init(submissionId: input.submissionId, projectId: input.projectId, version: input.version,
                                 sceneId: input.sceneId, city: input.city, query: input.query, afterId: after))
                }
            }
        }
    }

    private func resetResults() {
        resetSurvey()
        results = nil
        place = nil
        message = ""
    }

    private func resetSurvey() {
        surveying = false
        survey = .init()
        confirming = nil
    }

    private func search(_ input: StudioSiteBindingRoute.Search) {
        guard input.valid, api.current, operation == nil, selected?.id == input.sceneId,
              status?.sceneId == input.sceneId, receipt.status == .approved else { return }
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let page: StudioPlacePage = try await api.send(.site(.search(input)))
                guard api.current, !Task.isCancelled, selected?.id == input.sceneId, city == input.city,
                      keyword.trimmingCharacters(in: .whitespacesAndNewlines) == input.query else { return }
                guard page.matches(input, digest: receipt.digest) else { throw APIError.malformedResponse }
                results = page
            } catch {
                guard api.current, !Task.isCancelled, selected?.id == input.sceneId else { return }
                results = nil
                message = String(localized: "未能核对地点，请确认本版站点和地名。")
            }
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
                if sites.isEmpty { message = String(localized: "本版没有现场观察场景。") }
            } catch {
                guard api.current, !Task.isCancelled else { return }
                message = String(localized: "无法核对已审版本的站点，请刷新审核状态。")
            }
        }
    }

    private func select(_ site: Site) {
        guard operation == nil, site.eligible, api.current else { return }
        resetResults()
        closedDates = ""
        keyword = ""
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
        var command = StudioSiteBindingRoute.Command(
            submissionId: receipt.submissionId, projectId: receipt.projectId, version: receipt.version, sceneId: site.id,
            requestId: UUID(), expectedRevision: value.bindingRevision,
            mode: archive ? "archiveOnly" : (closures ? "closures" : "candidate"),
            placeId: candidate ? place?.placeId : nil, observation: candidate ? observation : nil,
            accessibleAlternative: candidate ? alternative : nil, opensAt: candidate ? opensAt : nil,
            closesAt: candidate ? closesAt : nil, closedDates: archive || raw.isEmpty ? nil : dates)
        if candidate && surveying {
            guard let evidence = survey.value(city: city) else {
                message = String(localized: "请选择 30 天内有效的本人已审图片，如实填全勘验资料和两项确认。距离限 1 至 100000 米。")
                return
            }
            command.survey = evidence
        }
        guard command.valid else {
            message = closures || (!raw.isEmpty && !StudioSiteBindingRoute.Command.validDates(dates, limit: 64))
                ? String(localized: "请填写有效闭场日，例如 2026-12-31。单次最多 64 天，日期不可重复。")
                : String(localized: "请选择地点并填写两项说明和开放时段，例如 22:00 到 02:00。")
            return
        }
        if command.survey != nil || (!closures && value.survey != nil) { confirming = command }
        else { submit(command) }
    }

    private func submit(_ command: StudioSiteBindingRoute.Command) {
        guard operation == nil, active, command.submissionId == receipt.submissionId,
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
                var result: StudioSiteBindingStatus = try await api.send(.site(route))
                guard api.current, !Task.isCancelled, selected?.id == scene else { return }
                guard result.matches(receipt, scene: scene, after: previous) else { throw APIError.malformedResponse }
                if case .bind(let submitted) = route {
                    guard result.confirms(submitted, after: previous) else { throw APIError.malformedResponse }
                    let read: StudioSiteBindingStatus = try await api.send(.site(.status(
                        receipt.submissionId, receipt.projectId, receipt.version, scene)))
                    guard active, !Task.isCancelled, selected?.id == scene else { return }
                    guard read.matches(receipt, scene: scene, after: result), read.confirms(submitted, after: previous),
                          result.surveyState == read.surveyState, result.checkedAt == read.checkedAt,
                          result.photoAvailable == read.photoAvailable else { throw APIError.malformedResponse }
                    result = read
                    message = String(localized: "已独立回读确认站点状态。")
                }
                pending = nil
                resetSurvey()
                closedDates = ""
                status = result
                results = nil
                if result.placeId != place?.placeId { place = nil }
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
                    message = String(localized: "站点版本有变，请先刷新。")
                case APIError.businessCode(400), APIError.businessCode(422):
                    pending = nil
                    message = String(localized: "请核对所选地点、站位和开放时段。")
                case APIError.businessCode(404):
                    pending = nil
                    status = nil
                    message = String(localized: "本版现场站点不可用。")
                default:
                    message = String(localized: "未能确认站点状态，请重试或刷新。")
                }
            }
        }
    }

    private func clear() {
        resetSurvey()
        closedDates = ""
        operation?.cancel()
        operation = nil
        sites = []
        selected = nil
        status = nil
        pending = nil
        place = nil
        keyword = ""
        results = nil
        observation = ""
        alternative = ""
        opensAt = ""
        closesAt = ""
        message = ""
    }
}
#endif
