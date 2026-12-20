#if DEBUG
import SwiftUI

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
        let answerCount, wrongCount, hintCount: Int
    }
    let topicId: Int
    let title: String
    let participantCount, playerCount, runCount, completedRunCount, ratingCount: Int
    let averageRating: Double?
    let nodes: [Node]

    func valid(for expected: Int) -> Bool {
        guard topicId == expected, expected > 0, participantCount >= 0, playerCount >= 0,
              playerCount <= runCount, (runCount == 0) == (playerCount == 0),
              completedRunCount >= 0, completedRunCount <= runCount, ratingCount >= 0,
              nodes.count <= 10, Set(nodes.map(\.nodeId)).count == nodes.count else { return false }
        if let averageRating {
            guard ratingCount > 0, averageRating.isFinite, (1...5).contains(averageRating) else { return false }
        } else if ratingCount > 0 { return false }
        return nodes.allSatisfy {
            $0.nodeId > 0 && $0.wrongCount >= 0 && $0.wrongCount <= $0.answerCount && $0.hintCount >= 0
        }
    }
}

/// TEST-only publisher readback, 待 UI 设计. No local copies of account-scoped results.
@MainActor struct StudioPublisherView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    @Environment(\.dismiss) private var dismiss
    @State private var topics = [StudioPublisherPage.Topic]()
    @State private var more = false
    @State private var metrics: StudioPublisherMetrics?
    @State private var operation: Task<Void, Never>?
    @State private var message = ""

    private var current: Bool { session === api.session && api.current }

    var body: some View {
        List {
            if current {
                Section {
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(verbatim: message) }
                    if let metrics {
                        Button("返回主题列表") { self.metrics = nil; message = "" }
                        Button("刷新本主题数据") { load(.metrics(metrics.topicId)) }
                    } else {
                        Button("刷新我的已发布主题") { load(.topics(before: nil)) }
                            .accessibilityIdentifier("studio.publisher.refresh")
                    }
                }
                if let metrics {
                    PublisherMetricsPanel(metrics: metrics)
                } else {
                    Section("本人已发布且在架的主题") {
                        if topics.isEmpty && operation == nil && message.isEmpty {
                            Text("暂无已上架主题。")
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
        }
        .disabled(operation != nil)
        .navigationTitle("TEST 我的主题数据")
        .onAppear {
            guard current else { close(); return }
            load(.topics(before: nil))
        }
        .onChange(of: current) { _, active in if !active { close() } }
        .onDisappear { clear() }
    }

    private func clear() {
        operation?.cancel()
        operation = nil
        topics = []
        metrics = nil
        more = false
        message = ""
    }

    private func close() { clear(); dismiss() }

    private func load(_ route: StudioRemoteRoute) {
        guard current, operation == nil else { return }
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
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
                    guard data.valid(for: id) else { throw APIError.malformedResponse }
                    metrics = data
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
                    message = "主题或测试入口已不可用，请刷新列表。"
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

    var body: some View {
        Section {
            row("参与人数", "\(metrics.participantCount) 人")
            row("路线玩家", "\(metrics.playerCount) 人")
            row("完成局数 / 路线局数", "\(metrics.completedRunCount) / \(metrics.runCount)")
            row("完成率", rate(metrics.completedRunCount, metrics.runCount))
            note(metrics.runCount)
        } header: {
            Text(verbatim: metrics.title)
        } footer: {
            Text("跨版本累计。参与人数按进度或有效报名去重，路线玩家按路线会话去重。")
        }
        Section("星级评价") {
            if let rating = metrics.averageRating {
                row("平均星级", "\(rating.formatted(.number.precision(.fractionLength(1)))) / 5")
            } else { Text("暂无评分") }
            row("有效评分", "\(metrics.ratingCount) 条")
            note(metrics.ratingCount)
        }
        Section {
            if metrics.nodes.isEmpty { Text("暂无关卡作答或提示记录。") }
            ForEach(metrics.nodes, id: \.nodeId) { node in
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: "\(node.title) · #\(node.nodeId)").font(.headline)
                    row("答错 / 作答", "\(node.wrongCount) / \(node.answerCount)")
                    row("答错率", rate(node.wrongCount, node.answerCount))
                    row("提示", "\(node.hintCount) 次")
                    note(node.answerCount)
                }
            }
        } header: { Text("建议优先检查的关卡") }
        footer: { Text("按答错次数、提示次数排序，最多 10 关。答错率仅含正误作答，提示单独统计。") }
    }

    private func row(_ label: String, _ value: String) -> some View {
        LabeledContent { Text(verbatim: value).monospacedDigit() } label: { Text(verbatim: label) }
    }

    private func rate(_ value: Int, _ total: Int) -> String {
        guard total > 0 else { return "暂无数据" }
        return (Double(value) / Double(total)).formatted(.percent.precision(.fractionLength(1)))
    }

    @ViewBuilder private func note(_ count: Int) -> some View {
        if (1..<5).contains(count) {
            Text("样本少于 5，仅供参考。").font(.caption).foregroundStyle(.secondary)
        }
    }
}
#endif
