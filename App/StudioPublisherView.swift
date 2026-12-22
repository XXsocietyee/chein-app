#if DEBUG
import SwiftUI
import CheinDesign

struct StudioPublisherPage: Decodable {
    struct Topic: Decodable {
        let topicId: Int
        let title: String
    }
    let topics: [Topic]
    let hasMore: Bool

    func valid(before cursor: Int?) -> Bool {
        guard topics.count <= 20, !hasMore || topics.count == 20 else { return false }
        var previous = cursor
        for topic in topics {
            guard topic.topicId > 0, previous.map({ topic.topicId < $0 }) ?? true else { return false }
            previous = topic.topicId
        }
        return true
    }
}

struct StudioPublisherMetrics: Decodable {
    struct Node: Decodable {
        let nodeId: Int
        let title: String
        let answerCount, wrongCount, hintCount: Int?
    }
    struct Week: Decodable {
        struct Result: Decodable {
            let nodeId: Int
            let wrong, hints: StudioWeekly.Share
        }
        enum Stars: String, Decodable {
            case none = "NONE", pending = "PENDING", underThree = "UNDER_THREE"
            case threeToFour = "THREE_TO_FOUR", fourPlus = "FOUR_PLUS"
            var label: String {
                switch self {
                case .none: "暂无评分"
                case .pending: "待积累"
                case .underThree: "不足 3 星"
                case .threeToFour: "3 至不足 4 星"
                case .fourPlus: "4 星及以上"
                }
            }
        }
        let weekStart: String
        let participants, players, reviewers: StudioWeekly.Band
        let completion: StudioWeekly.Share
        let rating: Stars
        let nodes: [Result]

        func valid(visible: Set<Int>) -> Bool {
            let ids = Set(nodes.map(\.nodeId))
            return ids.count == nodes.count && ids.isSubset(of: visible) && players.permits(completion)
                && (reviewers == .none) == (rating == .none)
                && (reviewers == .pending) == (rating == .pending)
        }
    }
    let topicId: Int
    let title: String
    let participantCount, playerCount, runCount, completedRunCount, ratingCount: Int?
    let averageRating: Double?
    let nodes: [Node]
    var weeks: [Week]? = nil

    func valid(for expected: Int) -> Bool {
        let ids = Set(nodes.map(\.nodeId))
        guard topicId == expected, expected > 0, nodes.count <= (weeks == nil ? 10 : 300),
              ids.count == nodes.count, ids.allSatisfy({ $0 > 0 }) else { return false }
        if let weeks {
            return participantCount == nil && playerCount == nil && runCount == nil &&
                completedRunCount == nil && ratingCount == nil && averageRating == nil &&
                nodes.allSatisfy { $0.answerCount == nil && $0.wrongCount == nil && $0.hintCount == nil } &&
                StudioWeekly.valid(weeks.map(\.weekStart)) && weeks.allSatisfy { $0.valid(visible: ids) }
        }
        // Legacy payloads remain structurally verifiable, but are never rendered as a report.
        guard let participantCount, let playerCount, let runCount, let completedRunCount, let ratingCount,
              participantCount >= 0, playerCount >= 0, playerCount <= runCount, (runCount == 0) == (playerCount == 0),
              completedRunCount >= 0, completedRunCount <= runCount, ratingCount >= 0 else { return false }
        if let averageRating {
            guard ratingCount > 0, averageRating.isFinite, (1...5).contains(averageRating) else { return false }
        } else if ratingCount > 0 { return false }
        return nodes.allSatisfy { node in
            guard let wrong = node.wrongCount, let answers = node.answerCount, let hints = node.hintCount else { return false }
            return wrong >= 0 && wrong <= answers && hints >= 0
        }
    }
}

enum StudioRetestScope: Hashable {
    case topic(Int, Int)
    case release(UUID, String, Int)

    init?(topic: Int?, node: Int?, submission: UUID?, digest: String?, scene: Int?) {
        switch (topic, node, submission, digest, scene) {
        case let (topic?, node?, nil, nil, nil) where topic > 0 && node > 0:
            self = .topic(topic, node)
        case let (nil, nil, id?, digest?, scene?) where Self.valid(digest, scene):
            self = .release(id, digest, scene)
        default: return nil
        }
    }

    static func valid(_ digest: String, _ scene: Int) -> Bool {
        (1...128).contains(scene) && digest.utf8.count == 64 &&
            digest.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    var route: StudioRemoteRoute {
        switch self {
        case .topic(let topic, let node): .retestPlan(topic, node)
        case .release(let id, let digest, let scene): .releaseRetestPlan(id, digest, scene)
        }
    }
}

struct StudioRetestPlan: Decodable, Equatable {
    let topicId, nodeId: Int?
    let revision: Int
    var observation, change, targetVersion, criterion: String
    var resolved: Bool
    var submissionId: UUID? = nil
    var digest: String? = nil
    var scene: Int? = nil

    var scope: StudioRetestScope? {
        StudioRetestScope(topic: topicId, node: nodeId, submission: submissionId, digest: digest, scene: scene)
    }

    struct Save: Codable {
        let topicId, nodeId: Int?
        let submissionId: UUID?
        let digest: String?
        let scene: Int?
        let expectedRevision: Int
        let requestId: UUID
        let observation, change, targetVersion, criterion: String
        let resolved: Bool

        init(_ draft: StudioRetestPlan, requestId: UUID = UUID()) {
            topicId = draft.topicId
            nodeId = draft.nodeId
            submissionId = draft.submissionId
            digest = draft.digest
            scene = draft.scene
            expectedRevision = draft.revision
            self.requestId = requestId
            observation = draft.observation.trimmingCharacters(in: .whitespacesAndNewlines)
            change = draft.change.trimmingCharacters(in: .whitespacesAndNewlines)
            targetVersion = draft.targetVersion.trimmingCharacters(in: .whitespacesAndNewlines)
            criterion = draft.criterion.trimmingCharacters(in: .whitespacesAndNewlines)
            resolved = draft.resolved
        }

        var scope: StudioRetestScope? {
            StudioRetestScope(topic: topicId, node: nodeId, submission: submissionId, digest: digest, scene: scene)
        }

        var valid: Bool {
            (0..<Int(Int32.max)).contains(expectedRevision) && scope != nil &&
                StudioRetestPlan.validFields(observation, change, targetVersion, criterion)
        }

        // A replay can return today's newer document instead of the original receipt.
        func superseded(by result: StudioRetestPlan) -> Bool {
            valid && result.valid(scope: scope) && result.revision > expectedRevision + 1
        }

        func matches(_ receipt: StudioRetestPlan) -> Bool {
            valid && receipt.valid(scope: scope) && receipt.revision == expectedRevision + 1 &&
                receipt.observation == observation && receipt.change == change && receipt.targetVersion == targetVersion &&
                receipt.criterion == criterion && receipt.resolved == resolved
        }
    }

    private static func validFields(_ observation: String, _ change: String, _ target: String, _ criterion: String) -> Bool {
        zip([observation, change, target, criterion], [300, 300, 64, 300]).allSatisfy { text, limit in
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.unicodeScalars.count <= limit &&
                text.unicodeScalars.allSatisfy { scalar in
                    let value = scalar.value
                    return value == 10 || value == 13 || (value >= 32 && !(127...159).contains(value))
                }
        }
    }

    var canSave: Bool {
        scope != nil && (0..<Int(Int32.max)).contains(revision) &&
            Self.validFields(observation, change, targetVersion, criterion)
    }

    func valid(topic: Int, node: Int) -> Bool {
        valid(scope: .topic(topic, node))
    }

    func valid(scope expected: StudioRetestScope?) -> Bool {
        guard let expected, scope == expected,
              (0...Int(Int32.max)).contains(revision) else { return false }
        if revision == 0 {
            return observation.isEmpty && change.isEmpty && targetVersion.isEmpty && criterion.isEmpty && !resolved
        }
        return Self.validFields(observation, change, targetVersion, criterion)
    }

    // An unchanged revision must still refer to the exact same server document.
    func follows(_ prior: Self?) -> Bool {
        guard let prior else { return true }
        return valid(scope: prior.scope) && (revision > prior.revision || self == prior)
    }
}

struct RetestTarget: Identifiable {
    let scope: StudioRetestScope
    let title: String
    var id: StudioRetestScope { scope }
}

/// TEST-only publisher readback, 待 UI 设计. No local copies of account-scoped results.
@MainActor struct StudioPublisherView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    @Environment(\.dismiss) private var dismiss
    @State private var topics = [StudioPublisherPage.Topic]()
    @State private var more = false
    @State private var metrics: StudioPublisherMetrics?
    @State private var fetchedAt: Date?
    @State private var retest: RetestTarget?
    @State private var operation: Task<Void, Never>?
    @State private var message = ""

    private var current: Bool { session === api.session && api.current }

    var body: some View {
        List {
            if current {
                if metrics == nil {
                    Section("工作室作品 · 按开局房间统计") {
                        NavigationLink("邀请与公开试局 · 分版查看") {
                            StudioReleaseLibrary(session: session, api: api, reportsOnly: true)
                        }
                        .accessibilityIdentifier("studio.publisher.versions")
                    }
                }
                Section {
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(verbatim: message) }
                    if let metrics {
                        Button("返回主题列表") { self.metrics = nil; message = "" }
                        Button("刷新本主题数据") { load(.metrics(metrics.topicId)) }
                    } else {
                        Button("刷新普通主题列表") { load(.topics(before: nil)) }
                            .accessibilityIdentifier("studio.publisher.refresh")
                    }
                }
                if let metrics {
                    PublisherMetricsPanel(metrics: metrics, fetchedAt: fetchedAt) { node in
                        retest = RetestTarget(scope: .topic(metrics.topicId, node.nodeId),
                                              title: "\(node.title) · #\(node.nodeId)")
                    }
                } else {
                    Section("普通在架主题 · 按参与者统计") {
                        if topics.isEmpty && operation == nil && message.isEmpty {
                            Text("暂无普通在架主题。")
                        }
                        ForEach(topics, id: \.topicId) { item in
                            Button { load(.metrics(item.topicId)) } label: {
                                Text(verbatim: item.title.isEmpty ? "主题 \(item.topicId)" : item.title)
                            }
                        }
                        if more, let last = topics.last {
                            Button("加载下一页") { load(.topics(before: last.topicId)) }
                        }
                    }
                }
            }
        }.cheinListSkin()
        .disabled(operation != nil)
        .navigationTitle("TEST 我的主题数据")
        .sheet(item: $retest) { target in
            StudioRetestEditor(session: session, api: api, target: target) {
                clear()
                if current { load(.topics(before: nil)) }
            }
        }
        .onAppear {
            guard retest == nil, metrics == nil else { return }
            guard current else { close(); return }
            load(.topics(before: nil))
        }
        .onChange(of: current) { _, active in if !active { close() } }
        .onDisappear { if retest == nil { clear() } }
    }

    private func clear() {
        operation?.cancel()
        operation = nil
        topics = []
        retest = nil
        fetchedAt = nil
        metrics = nil
        more = false
        message = ""
    }

    private func close() { clear(); dismiss() }

    private func load(_ route: StudioRemoteRoute) {
        guard current, operation == nil else { return }
        message = ""
        operation = Task {
            var refreshTopics = false
            defer {
                if !Task.isCancelled {
                    operation = nil
                    if refreshTopics {
                        load(.topics(before: nil))
                        message = "主题已不可用。"
                    }
                }
            }
            do {
                switch route {
                case .topics(let cursor):
                    let page: StudioPublisherPage = try await api.send(route)
                    guard current, !Task.isCancelled else { return }
                    guard page.valid(before: cursor), cursor == nil || cursor == topics.last?.topicId
                    else { throw APIError.malformedResponse }
                    topics = (cursor == nil ? [] : topics) + page.topics
                    more = page.hasMore
                    metrics = nil
                case .metrics(let id):
                    let data: StudioPublisherMetrics = try await api.send(route)
                    guard current, !Task.isCancelled else { return }
                    guard data.valid(for: id), data.weeks != nil else { throw APIError.malformedResponse }
                    metrics = data
                    fetchedAt = Date()
                default: return
                }
            } catch {
                guard !Task.isCancelled else { return }
                guard current else { close(); return }
                switch error {
                case APIError.unauthorized: close()
                case APIError.businessCode(404), APIError.httpStatus(404),
                     APIError.businessCode(403), APIError.httpStatus(403):
                    metrics = nil
                    topics = []
                    more = false
                    if case .metrics = route {
                        refreshTopics = true
                    } else {
                        message = "测试入口已不可用，请刷新列表。"
                    }
                case APIError.businessCode(429), APIError.httpStatus(429):
                    message = "查询过于频繁，请稍后刷新。"
                default: message = "本次读取失败，已有数据未更新，请重试。"
                }
            }
        }
    }
}

private struct PublisherMetricsPanel: View {
    let metrics: StudioPublisherMetrics
    let fetchedAt: Date?
    let edit: (StudioPublisherMetrics.Node) -> Void
    @State private var selected = 0

    var body: some View {
        if let weeks = metrics.weeks, weeks.indices.contains(selected) {
            let week = weeks[selected]
            Section {
                StudioWeekPicker(dates: weeks.map(\.weekStart), selected: $selected)
                row("参与人数", week.participants.label)
                row("路线玩家", week.players.label)
                row("玩家完成比例", week.completion.label)
            } header: {
                Text(verbatim: metrics.title)
            } footer: {
                Text("按当周新增进度或有效报名去重。完成比例指当周开启路线的玩家中，当周至少完成一次的人数占比。")
                if let fetchedAt { Text("最近读取 · \(fetchedAt.formatted())") }
            }
            Section {
                row("评分人数", week.reviewers.label)
                row("平均星级", week.rating.label)
            } header: { Text("星级评价") }
            footer: { Text("先计算每位评价者的当周均分，再按人平均。") }
            Section {
                if metrics.nodes.isEmpty { Text("暂无可查看的关卡。") }
                let results = Dictionary(uniqueKeysWithValues: week.nodes.map { ($0.nodeId, $0) })
                ForEach(metrics.nodes, id: \.nodeId) { node in
                    Button { edit(node) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(verbatim: "\(node.title) · #\(node.nodeId)").font(.headline)
                            if let result = results[node.nodeId] {
                                row("曾答错", result.wrong.label)
                                row("曾用提示", result.hints.label)
                            } else { Text("此关未纳入该周汇总") }
                            Label("复测计划", systemImage: "checklist")
                        }
                    }
                    .accessibilityIdentifier("studio.retest.open.\(node.nodeId)")
                }
            } header: { Text("关卡复测") }
            footer: { Text("按关卡编号显示有效关卡。旧周报未收录的关卡不补算。曾答错按作答人数计算，曾用提示按作答或取提示人数计算。有活动的周，未到达的关卡也显示“待积累”。") }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        LabeledContent { Text(verbatim: value).monospacedDigit() } label: { Text(verbatim: label) }
    }
}

struct StudioWeekPicker: View {
    let dates: [String]
    @Binding var selected: Int
    var body: some View {
        Picker("统计周（UTC 周一起）", selection: $selected) {
            ForEach(dates.indices, id: \.self) { index in Text(verbatim: dates[index]).tag(index) }
        }
        Text("本周未结算。仅显示最近四个完整周，每周首次读取后封存。满 5 人或 5 个独立房间才分档。小样本及可能推算个人结果的比例显示“待积累”，0% 表示已确认零次。")
            .font(.caption).foregroundStyle(.secondary)
    }
}

@MainActor struct StudioRetestEditor: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let target: RetestTarget
    let onRevoked: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var operation: Task<Void, Never>?
    @State private var original: StudioRetestPlan?
    @State private var draft: StudioRetestPlan?
    @State private var pending: StudioRetestPlan.Save?
    @State private var receipt: StudioRetestPlan?
    @State private var conflict = false
    @State private var confirmDiscard = false
    @State private var message = ""

    private var current: Bool { session === api.session && api.current }

    var body: some View {
        NavigationStack {
            Form {
                if current {
                    Section {
                        Text(verbatim: target.title)
                        if let original {
                            Text(original.revision == 0 ? "尚未创建计划" : "计划修订 \(original.revision)")
                        }
                        if operation != nil { ProgressView() }
                        if !message.isEmpty { Text(verbatim: message) }
                    } header: { Text("TEST 功能测试 · 待 UI 设计") }
                    if let fields = Binding($draft) {
                        Section {
                            field("观察现象与证据", fields.observation, "observation")
                            field("拟修改内容", fields.change, "change")
                            field("目标版本", fields.targetVersion, "targetVersion", limit: 64)
                            field("验证条件", fields.criterion, "criterion")
                            Toggle("已复测解决", isOn: fields.resolved).toggleStyle(.chein)
                                .accessibilityIdentifier("studio.retest.resolved")
                        } header: {
                            Text("仅记匿名现象，请勿录入个人信息")
                        } footer: {
                            Text("每次改一处，写明新人独立复测时如何判断通过。四项均需填写。")
                        }
                        .disabled(pending != nil || receipt != nil || conflict)
                    }
                    Section {
                        if receipt != nil {
                            Button("重试回读") { perform() }
                        } else if let pending {
                            Button("重试原保存请求") { perform(pending) }
                        } else if let draft, !conflict {
                            Button("保存复测计划") { perform(.init(draft)) }
                                .disabled(draft == original || !draft.canSave)
                                .accessibilityIdentifier("studio.retest.save")
                        }
                        if receipt == nil {
                            Button("读取最新计划") {
                                if draft != original { confirmDiscard = true } else { perform() }
                            }
                            .accessibilityIdentifier("studio.retest.read")
                        }
                    }
                }
            }.cheinListSkin()
            .privacySensitive()
            .disabled(operation != nil)
            .navigationTitle("复测计划")
            .toolbar { Button("关闭") { dismiss() } }
            .confirmationDialog("放弃当前输入并读取云端计划？", isPresented: $confirmDiscard) {
                Button("放弃输入并重新读取", role: .destructive) { perform() }
            }
        }
        .onAppear { if current { perform() } else { dismiss() } }
        .onChange(of: current) { _, active in if !active { clear(); dismiss() } }
        .onDisappear { clear() }
    }

    private func field(_ label: String, _ text: Binding<String>, _ id: String, limit: Int = 300) -> some View {
        let count = text.wrappedValue.unicodeScalars.count
        return VStack(alignment: .leading) {
            Text("\(label) · \(count)/\(limit)").font(.caption)
            TextField(label, text: text, axis: .vertical)
                .accessibilityIdentifier("studio.retest.\(id)")
        }
    }

    private func clear() {
        operation?.cancel()
        operation = nil
        original = nil
        draft = nil
        pending = nil
        receipt = nil
        conflict = false
        confirmDiscard = false
        message = ""
    }

    private func perform(_ save: StudioRetestPlan.Save? = nil) {
        guard current, operation == nil else { return }
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                if let save {
                    guard save.scope == target.scope,
                          save.expectedRevision == original?.revision, !conflict, receipt == nil
                    else { throw APIError.invalidRequest }
                    pending = save
                    let reply: StudioRetestPlan = try await api.send(.retestSave(save))
                    guard current, !Task.isCancelled else { return }
                    guard save.matches(reply) || save.superseded(by: reply) else { throw APIError.malformedResponse }
                    // Never repeat the write after a matching acknowledgement, even when the GET fails.
                    receipt = reply
                    pending = nil
                }
                let result: StudioRetestPlan = try await api.send(target.scope.route)
                guard current, !Task.isCancelled else { return }
                guard result.valid(scope: target.scope),
                      result.follows(receipt ?? original) else { throw APIError.malformedResponse }
                if let receipt {
                    let matched = original.map { $0.revision + 1 == receipt.revision } ?? false
                    message = matched && result == receipt ? "已保存并回读。" : "已有更新的修订，显示最新计划。"
                }
                original = result
                draft = result
                pending = nil
                receipt = nil
                conflict = false
            } catch {
                guard !Task.isCancelled else { return }
                guard current else { clear(); dismiss(); return }
                switch error {
                case APIError.unauthorized:
                    clear()
                    dismiss()
                case APIError.businessCode(403), APIError.httpStatus(403),
                     APIError.businessCode(404), APIError.httpStatus(404):
                    clear()
                    onRevoked()
                case APIError.businessCode(409), APIError.httpStatus(409):
                    pending = nil
                    conflict = true
                    message = "修订冲突，请读取最新计划后重新编辑。"
                case APIError.businessCode(400), APIError.httpStatus(400):
                    pending = nil
                    message = "请检查文字长度并移除联系方式、私信原文或链接。"
                case APIError.businessCode(429), APIError.httpStatus(429):
                    message = "请求过于频繁，请稍后重试。"
                default:
                    if receipt != nil { message = "尚未核对保存结果，请重试回读。" }
                    else if pending != nil { message = "保存结果未知，请重试原请求或读取最新计划。" }
                    else { message = "读取失败，当前内容未更新，请重试。" }
                }
            }
        }
    }
}
#endif
