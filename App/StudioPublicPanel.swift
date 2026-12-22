#if DEBUG
import Foundation
import SwiftUI
import CheinDesign

struct StudioPublicPanelState {
    enum Action: String {
        case apply = "申请免费公开再审"
        case withdraw = "撤回再审申请"
        case revoke = "撤销公开授权"
        case publish = "公开上架或回滚至本版"
        case remove = "下架本版"
    }

    enum Receipt {
        case review(StudioPublicReview)
        case pointer(StudioPublicPointer)
    }

    struct Draft {
        var materials = false
        var privacy = false
        var regional = false
        var code = ""
        var rollout = 1
        var reason = ""

        var region: String { regional ? "CN-" + code : "CN" }
    }

    static let rollouts = [1, 10, 25, 50, 100]
    private static let links = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    let info: StudioReleaseInfo
    let grant: StudioPublisherGrant
    let review: StudioPublicReview
    let pointer: StudioPublicPointer

    var valid: Bool {
        info.valid && grant.valid && review.matches(info) && pointer.valid
            && (pointer.submissionId != info.submissionId || pointer.digest == info.digest)
    }

    /// The navigation argument pins the approved source, not its mutable invitation status.
    func matches(_ source: StudioReleaseInfo, after previous: StudioReleaseInfo?,
                 priorReview: StudioPublicReview? = nil, priorPointer: StudioPublicPointer? = nil) -> Bool {
        guard valid, pointer.follows(priorPointer),
              info.matches(id: source.submissionId, digest: source.digest, after: source),
              review.matches(info, after: priorReview),
              info.matches(id: source.submissionId, digest: source.digest, after: previous) else { return false }
        if pointer.visible && pointer.submissionId == info.submissionId {
            return info.listed && review.status == .approved && review.reviewId == pointer.reviewId
                && grant.status == .active && grant.identityRegistered && grant.grantId == review.grantId
        }
        return true
    }

    // The status alone cannot distinguish operator revocation from author withdrawal.
    // A withdrawn appeal may still refer to a previous operator decision.
    var possibleAppeal: Int? {
        guard grant.grantId == review.grantId else { return nil }
        switch review.status {
        case .rejected, .revoked: return review.reviewId
        case .withdrawn: return review.appealOf
        default: return nil
        }
    }

    var needsRelistingAfterAppeal: Bool {
        review.appealOf != nil && review.status == .approved
            && (!pointer.visible || pointer.submissionId != info.submissionId || pointer.reviewId != review.reviewId)
    }

    /// A transport failure, including a gateway 503, cannot tell us whether the write landed.
    static func refusal(_ error: Error) -> String? {
        switch error {
        case APIError.invalidRequest, APIError.businessCode(400), APIError.httpStatus(400):
            return "未提交成功。请核对地区和原因，勿填写链接、联系方式或私信。"
        case APIError.businessCode(403), APIError.httpStatus(403):
            return "当前资格或公开复审未生效。"
        case APIError.businessCode(404), APIError.httpStatus(404),
             APIError.businessCode(409), APIError.httpStatus(409):
            return "作品或发布状态已变化，请核对后重新确认。"
        case APIError.businessCode(429), APIError.httpStatus(429):
            return "操作过于频繁，请稍后刷新。"
        case APIError.businessCode(503):
            return "TEST 服务暂不可用，请核对发行签名配置。"
        default:
            return nil
        }
    }

    static func validRegion(_ value: String) -> Bool {
        value == "CN" || (value.hasPrefix("CN-") && value.utf8.count == 9
            && value.utf8.dropFirst(3).allSatisfy { (48...57).contains($0) })
    }

    static func cleanReason(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...200).contains(value.unicodeScalars.count), let links,
              value.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        let text = value.precomposedStringWithCompatibilityMapping
        let pattern = #"(?i)(?:[a-z][a-z0-9+.-]*://|https?:|www\.|mailto:|(?:[a-z0-9-]+\.)+[a-z]{2,})"#
        guard text.range(of: pattern, options: .regularExpression) == nil,
              text.range(of: #"1[3-9][0-9]{9}|私信|聊天记录|私聊|微信号"#, options: .regularExpression) == nil,
              links.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) == nil
        else { return nil }
        return value
    }

    func allows(_ action: Action, at now: Date) -> Bool {
        guard valid else { return false }
        switch action {
        case .apply:
            return grant.active(at: now)
                && [.none, .rejected, .withdrawn, .revoked, .invalidated].contains(review.status)
        case .withdraw:
            return review.status == .pending
        case .revoke:
            return review.status == .approved
        case .publish:
            return info.listed && grant.active(at: now) && review.status == .approved
                && review.grantId == grant.grantId
        case .remove:
            return pointer.submissionId == info.submissionId && pointer.rollout > 0
                && (pointer.reviewId ?? 0) > 0
        }
    }

    func attempt(_ action: Action, draft: Draft, at now: Date, requestId: UUID) -> Attempt? {
        guard allows(action, at: now) else { return nil }
        let route: StudioDirectoryRoute
        switch action {
        case .apply:
            guard draft.materials, draft.privacy else { return nil }
            route = .apply(.init(submissionId: info.submissionId, digest: info.digest,
                grantId: grant.grantId, expectedReviewId: review.reviewId,
                materialsAuthorized: draft.materials, privacyAuthorized: draft.privacy,
                requestId: requestId))
        case .withdraw, .revoke:
            route = .withdraw(.init(submissionId: info.submissionId, reviewId: review.reviewId,
                expectedStatus: review.status, requestId: requestId))
        case .publish, .remove:
            let removing = action == .remove
            let region = removing ? pointer.region : draft.region
            let target: Int? = removing ? pointer.reviewId : review.reviewId
            guard let target, let reason = Self.cleanReason(draft.reason),
                  removing || (Self.validRegion(region) && Self.rollouts.contains(draft.rollout))
            else { return nil }
            route = .change(.init(submissionId: info.submissionId, digest: info.digest,
                expectedRevision: pointer.revision, reviewId: target,
                rollout: removing ? 0 : draft.rollout, region: region, reason: reason,
                requestId: requestId))
        }
        return Attempt(base: self, action: action, route: route)
    }

    struct Attempt {
        let base: StudioPublicPanelState
        let action: Action
        let route: StudioDirectoryRoute
        var receipt: Receipt?

        func canSend(over latest: StudioPublicPanelState?, at now: Date) -> Bool {
            let current = latest ?? base
            guard receipt == nil, current.info == base.info,
                  current.pointer.follows(base.pointer),
                  base.allows(action, at: now), current.allows(action, at: now) else { return false }
            switch action {
            case .apply:
                return current.grant.grantId == base.grant.grantId && current.review == base.review
            case .withdraw, .revoke:
                return current.review == base.review
            case .publish:
                return current.review == base.review && current.pointer == base.pointer
            case .remove:
                return current.pointer.revision == base.pointer.revision
                    && current.pointer.workId == base.pointer.workId
                    && current.pointer.region == base.pointer.region
                    && current.pointer.reviewId == base.pointer.reviewId
            }
        }

        func verified(by read: StudioPublicPanelState) -> Bool {
            guard read.valid, read.info == base.info, read.review.matches(read.info, after: base.review),
                  read.pointer.follows(base.pointer), let receipt else { return false }
            switch (route, receipt) {
            case (.apply(let p), .review(let r)):
                return r == read.review && r.status == .pending
                    && r.reviewId > p.expectedReviewId && r.grantId == p.grantId
                    && (r.appealOf == nil || r.appealOf == base.possibleAppeal)
            case (.withdraw(let p), .review(let r)):
                let expected: StudioPublicReview.Status = p.expectedStatus == .pending ? .withdrawn : .revoked
                return r == read.review && r.reviewId == p.reviewId && r.status == expected
                    && r.grantId == base.review.grantId && r.appliedAt == base.review.appliedAt
            case (.change(let p), .pointer(let r)):
                return r == read.pointer && r.revision == p.expectedRevision + 1
                    && r.revision - 1 == p.expectedRevision
                    && (base.pointer.workId == nil || r.workId == base.pointer.workId)
                    && r.submissionId == p.submissionId && r.digest == p.digest
                    && r.reviewId == p.reviewId && r.region == p.region
                    && r.rollout == p.rollout && r.reason == p.reason
                    && r.visible == (p.rollout > 0)
            default:
                return false
            }
        }

        var warning: String {
            switch route {
            case .apply:
                return "确认素材已获授权，且已完成隐私审核。提交后须等待公开再审。"
            case .withdraw(let p):
                return p.expectedStatus == .pending
                    ? "撤回后本次审核将终止，再次申请需要重新排队。"
                    : "撤销后本版将失去公开资格，可能立即停止目录展示。恢复公开需要重新审核。"
            case .change(let p):
                let effect = p.rollout == 0
                    ? "下架后本版将停止公开展示。"
                    : "本版将替换作品当前的公开版本，可能影响正在灰度中的用户。"
                return "\(effect)\n地区 \(p.region) · 放量 \(p.rollout)%\n原因：\(p.reason)"
            default:
                return ""
            }
        }
    }
}

@MainActor
struct StudioPublicPanel: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let info: StudioReleaseInfo

    private typealias Model = StudioPublicPanelState
    private struct Scope: Equatable {
        let session: ObjectIdentifier
        let account: String
        let info: StudioReleaseInfo
    }

    @Environment(\.scenePhase) private var phase
    @State private var owner: Scope?
    @State private var data: Model?
    @State private var lastRelease: StudioReleaseInfo?
    @State private var lastReview: StudioPublicReview?
    @State private var lastPointer: StudioPublicPointer?
    @State private var draft = Model.Draft()
    @State private var prompt: Model.Attempt?
    @State private var pending: Model.Attempt?
    @State private var task: Task<Void, Never>?
    @State private var notice = ""

    private var scope: Scope? {
        guard phase == .active, session === api.session, api.current,
              (session.account?.id ?? 0) > 0, info.valid else { return nil }
        return Scope(session: ObjectIdentifier(session),
                     account: String(describing: session.account?.id ?? 0), info: info)
    }

    var body: some View {
        Form {
            Section {
                Text("仅限开启此功能的 TEST 签包。个人免费公开目录与普通 CMS、购票完全隔离。")
                Text("地区按个人填写的信息筛选，不读取 GPS。灰度按队长计算。")
            }
            if let owner, owner == scope {
                Section {
                    Button("刷新资格、再审和公开版本") { run() }
                        .disabled(task != nil)
                    if task != nil { ProgressView("正在处理，请稍候") }
                    if !notice.isEmpty { Text(notice) }
                    if let pending, pending.receipt == nil, task == nil {
                        Button("按原参数同号重试") { prompt = pending }
                            .disabled(data == nil || !pending.canSend(over: data, at: .now))
                        if data != nil {
                            Button("已核对最新状态，结束本次重试") {
                                self.pending = nil
                                notice = "已结束重试，未确认此前操作成功。"
                            }
                        }
                    }
                }
                if let data {
                    Section("作品当前公开版本") {
                        if let id = data.pointer.submissionId {
                            LabeledContent("公开版本", value: "V\(data.pointer.version)")
                            LabeledContent("版本归属", value: id == info.submissionId ? "本版" : "其他版本")
                            if let topic = data.pointer.topicId, let activity = data.pointer.activityId {
                                LabeledContent("主题编号", value: String(topic))
                                LabeledContent("活动编号", value: String(activity))
                            }
                            if let work = data.pointer.workId {
                                NavigationLink("公开版本变更记录") {
                                    StudioDirectoryLog(session: session, api: api, work: work, submission: info.submissionId)
                                }
                                if id == info.submissionId && data.pointer.rollout > 0 {
                                    StudioAdaptationControls(session: session, api: api,
                                        credit: .init(workId: work, revision: data.pointer.revision, version: data.pointer.version),
                                        region: data.pointer.region, mode: .owner(data.pointer, allowEnable: data.pointer.visible))
                                        .id("license.\(work).\(data.pointer.revision).\(api.revision)")
                                }
                            }
                            LabeledContent("地区", value: data.pointer.region)
                            LabeledContent("放量", value: "\(data.pointer.rollout)%")
                            LabeledContent("目录可见", value: data.pointer.visible ? "是" : "否")
                            if !data.pointer.reason.isEmpty { Text(data.pointer.reason) }
                        } else {
                            Text("作品尚无公开版本")
                        }
                        LabeledContent("发布修订号", value: "\(data.pointer.revision)")
                        if let rehearsal = data.pointer.rehearsal {
                            DisclosureGroup("TEST 路线模拟") {
                                Text("无需编程，系统会自动按路线模拟。共用场景按经过次数统计，不代表玩家作答、实地验证或评分。")
                                LabeledContent("剧本场数", value: String(rehearsal.scenes))
                                LabeledContent("模拟路线数", value: String(rehearsal.paths))
                                LabeledContent("累计经过场次", value: String(rehearsal.visits))
                                LabeledContent("其中合作场次", value: String(rehearsal.cooperative))
                                LabeledContent("其中玩法库场次", value: String(rehearsal.kitBoards))
                                LabeledContent("模拟回合数", value: String(rehearsal.turns))
                            }
                        }
                    }
                    Section("个人免费公开再审") {
                        TimelineView(.explicit([Date.distantPast, StudioPublisherGrant.date(data.grant.expiresAt ?? 0)])) { _ in
                            controls(data, now: .now)
                        }
                    }
                }
            } else {
                Text("请使用当前作者账号，在应用活跃时查看有效的已审版本。")
            }
        }.cheinListSkin()
        .navigationTitle("TEST 免费公开管理")
        .onAppear {
            if scope != owner { reset(); owner = scope }
            if owner != nil { run() }
        }
        .onChange(of: scope) { _, next in
            reset()
            owner = next
            if next != nil { run() }
        }
        // Keep the history link mounted while its destination is on the stack.
        .onDisappear { task?.cancel(); task = nil; prompt = nil }
        .alert(prompt?.action.rawValue ?? "确认操作", isPresented: Binding(
            get: { prompt != nil }, set: { if !$0 { prompt = nil } }
        ), presenting: prompt) { attempt in
            Button("确认\(attempt.action.rawValue)", role: attempt.action == .apply ? nil : .destructive) {
                run(attempt)
            }
            Button("取消", role: .cancel) {}
        } message: { Text($0.warning) }
    }

    private func controls(_ model: Model, now: Date) -> some View {
        let statuses: [StudioPublicReview.Status: String] = [
            .none: "未申请", .pending: "审核中", .approved: "已通过", .rejected: "已拒绝",
            .withdrawn: "已撤回", .revoked: "已撤销", .invalidated: "已失效"
        ]
        return VStack(alignment: .leading, spacing: 12) {
            Text(model.grant.active(at: now) ? "个人资格有效（有效期 30 天）" : "个人资格未生效或已失效")
            if let expiry = model.grant.expiresAt {
                Text("资格到期时间：\(StudioPublisherGrant.date(expiry).formatted())")
            }
            if !model.grant.reason.isEmpty { Text(model.grant.reason) }
            Text("本版再审：\(statuses[model.review.status] ?? "未知")")
            if !model.review.reason.isEmpty { Text(model.review.reason) }
            if let original = model.review.appealOf {
                LabeledContent("申诉关联审核单", value: String(original))
                Text("申诉由其他审核员处理，原举报记录保留。")
                if model.needsRelistingAfterAppeal {
                    Text("申诉已通过。请手动重新上架，旧目录记录不会自动恢复。")
                }
            }
            Text(model.info.listed ? "本版已开启受邀上架" : "本版未开启受邀上架")
            if pending == nil {
                if model.allows(.apply, at: now) {
                    if model.possibleAppeal != nil {
                        Text("同一资格下，原稿被审核员拒绝或撤销后再次申请，将由其他审核员处理申诉。作者自行撤回或撤销不会产生新的申诉。")
                    }
                    Toggle("确认已取得全部素材授权", isOn: $draft.materials).toggleStyle(.chein)
                    Toggle("确认已完成隐私审核", isOn: $draft.privacy).toggleStyle(.chein)
                    action(.apply, model).disabled(!draft.materials || !draft.privacy)
                }
                if model.allows(.withdraw, at: now) { action(.withdraw, model) }
                if model.allows(.revoke, at: now) { action(.revoke, model) }
                if model.allows(.publish, at: now) {
                    Picker("公开范围", selection: $draft.regional) {
                        Text("全国 CN").tag(false)
                        Text("指定地区").tag(true)
                    }
                    if draft.regional {
                        TextField("六位地区代码，不含 CN-", text: $draft.code).keyboardType(.numberPad)
                    }
                    Picker("队长放量", selection: $draft.rollout) {
                        ForEach(Model.rollouts, id: \.self) { Text("\($0)%").tag($0) }
                    }
                } else if model.review.status == .approved {
                    Text("上架或回滚须开启受邀上架，并持有与本次再审一致的有效资格。")
                }
                if model.allows(.publish, at: now) || model.allows(.remove, at: now) {
                    TextField("变更原因，1–200 字，不含链接", text: $draft.reason, axis: .vertical)
                        .lineLimit(2...5)
                    if model.allows(.publish, at: now) { action(.publish, model) }
                    if model.allows(.remove, at: now) { action(.remove, model) }
                }
            }
        }
        .buttonStyle(.cheinSecondary)
        .disabled(task != nil)
    }

    private func action(_ kind: Model.Action, _ model: Model) -> some View {
        Button(kind.rawValue, role: kind == .apply || kind == .publish ? nil : .destructive) {
            guard task == nil, pending == nil, owner != nil, owner == scope else { return }
            guard let attempt = model.attempt(kind, draft: draft, at: .now, requestId: UUID()) else {
                notice = "请核对资格、授权和六位地区代码。原因限 1–200 字，不含链接、联系方式或私信。"
                return
            }
            prompt = attempt
        }
    }

    private func reset() {
        task?.cancel()
        task = nil
        owner = nil
        lastRelease = nil
        lastReview = nil
        lastPointer = nil
        data = nil
        pending = nil
        prompt = nil
        draft = .init()
        notice = ""
    }

    private func live(_ expected: Scope) -> Bool {
        !Task.isCancelled && owner == expected && scope == expected
    }

    private func post(_ route: StudioDirectoryRoute) async throws -> Model.Receipt {
        switch route {
        case .apply, .withdraw:
            return .review(try await api.directory(route))
        case .change:
            return .pointer(try await api.directory(route))
        default:
            throw URLError(.badURL)
        }
    }

    private func run(_ write: Model.Attempt? = nil) {
        guard task == nil, let expected = owner, scope == expected else { return }
        if let write, data == nil || !write.canSend(over: data, at: .now) {
            notice = "资格或版本已变化，请刷新后核对。"
            return
        }
        notice = ""
        task = Task { @MainActor in
            defer {
                if !Task.isCancelled && owner == expected {
                    if scope == expected { task = nil } else { reset() }
                }
            }
            guard live(expected) else { return }
            var refusal: String?
            if var write {
                guard let data, write.canSend(over: data, at: .now) else {
                    notice = "操作条件已变化，请刷新。"
                    return
                }
                // Keep the original operation ID if navigation interrupts a write before readback.
                pending = write
                do {
                    write.receipt = try await post(write.route)
                    guard live(expected) else { return }
                    pending = write
                } catch {
                    guard live(expected) else { return }
                    refusal = Model.refusal(error)
                    if refusal != nil { pending = nil }
                }
            }
            do {
                let grant = try await api.sendPublisher(.status)
                guard live(expected) else { return }
                let review: StudioPublicReview = try await api.directory(.review(info.submissionId))
                guard live(expected) else { return }
                let pointer: StudioPublicPointer = try await api.directory(.pointer(info.submissionId))
                guard live(expected) else { return }
                let release: StudioReleaseInfo = try await api.send(.releaseInfo(info.submissionId))
                guard live(expected) else { return }
                let latest = Model(info: release, grant: grant, review: review, pointer: pointer)
                guard latest.matches(info, after: lastRelease, priorReview: lastReview, priorPointer: lastPointer)
                else { throw APIError.malformedResponse }
                lastRelease = release
                lastReview = review
                lastPointer = pointer
                data = latest
                draft = .init()
                if let refusal {
                    notice = refusal
                } else if let pending {
                    if pending.receipt == nil {
                        notice = "提交结果未知。请核对最新状态，仅在条件仍匹配时同号重试。"
                    } else {
                        notice = pending.verified(by: latest)
                            ? "本次变更已通过独立读回核实。"
                            : "回执与最新状态不一致，无法确认本次变更成功。请核对当前版本。"
                        self.pending = nil
                    }
                }
            } catch {
                guard live(expected) else { return }
                data = nil
                draft = .init()
                let problem = pending == nil ? "读取失败或数据不匹配，请刷新重试。"
                    : "暂时无法核实变更结果，请刷新读回。未收到回执时可按原参数同号重试。"
                notice = (refusal ?? "") + problem
            }
        }
    }
}
#endif
