#if DEBUG
import SwiftUI
import CheinDesign

/// Inside a verified team channel. The captain is checked again at launch, both here and by the server.
@MainActor struct StudioDirectoryBrowser: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let teamId: Int
    let start: (StudioDirectoryRoute.Launch) -> Void
    @Environment(\.scenePhase) private var phase
    @State private var city = ""
    @State private var cards: [StudioDirectoryPage.Card] = []
    @State private var cursor: Int?
    @State private var choice: StudioDirectoryPage.Card?
    @State private var operation: Task<Void, Never>?
    @State private var notice = ""

    private var region: String { city.isEmpty ? "CN" : "CN-" + city }
    private var ready: Bool { phase == .active && session === api.session && api.current && teamId > 0 }

    var body: some View {
        Section {
            TextField("城市代码（六位，留空看全国作品）", text: $city).keyboardType(.numberPad)
                .accessibilityIdentifier("studio.directory.region")
            Button("查看公开作品") { fetch(nil) }
                .disabled(!ready || !StudioPublicPanelState.validRegion(region))
                .accessibilityIdentifier("studio.directory.browse")
            if let _ = operation { ProgressView() }
            if !notice.isEmpty { Text(verbatim: notice) }
            if ready && !StudioDirectoryRoute.canLaunch {
                Text("当前测试环境未配置有效的作品验签公钥，暂不能开局。")
            }
            if ready {
                ForEach(cards) { item in
                    Button { choice = item } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: item.title).font(.headline)
                            Text("第 \(item.version) 版 · \(item.scenes) 场 · 免费").font(.caption)
                            if let source = item.source { Text(verbatim: "改编来源 " + source.label).font(.caption) }
                        }
                    }
                    .disabled(!StudioDirectoryRoute.canLaunch)
                    .accessibilityIdentifier("studio.directory.card")
                    StudioAdaptationControls(session: session, api: api,
                        credit: .init(workId: item.workId, revision: item.revision, version: item.version),
                        region: region, mode: .inspect, directorySource: item.source)
                        .id("source.\(item.id).\(item.revision).\(api.revision)")
                    StudioReleaseReportForm(api: api, work: item.workId, revision: item.revision) {
                        ready && cards.contains { $0.id == item.id && $0.revision == item.revision }
                    }
                    .id("\(item.workId).\(item.revision).\(api.revision)")
                }
                if let cursor {
                    Button("继续查看") { fetch(cursor) }
                }
            }
        } header: { Text("TEST 免费公开作品 · 待 UI 设计") }
        .disabled(operation != nil)
        .onChange(of: city) { _, _ in reset() }
        .onChange(of: ready) { _, active in if !active { reset() } }
        .onDisappear { reset() }
        .alert("为本队开启这个版本？", isPresented: Binding(
            get: { ready && choice != nil }, set: { if !$0 { choice = nil } }
        ), presenting: choice) { selected in
            Button("确认开局") {
                guard ready, StudioDirectoryRoute.canLaunch,
                      cards.contains(where: { $0.id == selected.id && $0.revision == selected.revision }) else { return }
                start(.init(workId: selected.id, revision: selected.revision, teamId: teamId,
                            requestId: UUID(), capabilities: StudioDirectoryRoute.supported))
            }
            Button("取消", role: .cancel) {}
        } message: { selected in
            Text("《\(selected.title)》第 \(selected.version) 版。开局后本队按此版本继续，不产生费用。")
        }
    }

    private func reset() {
        operation?.cancel()
        operation = nil
        cards = []
        cursor = nil
        choice = nil
        notice = ""
    }

    private func fetch(_ before: Int?) {
        guard ready, operation == nil, StudioPublicPanelState.validRegion(region) else { return }
        if before == nil { reset() }
        let selected = region
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                if before == nil {
                    let catalog: [StudioRemoteReport.Capability] = try await api.directory(.catalog)
                    guard !Task.isCancelled, ready, selected == region else { return }
                    let versions = catalog.map { $0.key + "@" + String($0.version) }
                    guard versions.count == Set(versions).count,
                          Set(StudioDirectoryRoute.supported).isSubset(of: Set(versions)) else {
                        notice = "服务器与当前玩法目录不一致，请刷新后再试。"
                        return
                    }
                }
                let page: StudioDirectoryPage = try await api.directory(.browse(selected, before))
                guard !Task.isCancelled, ready, selected == region else { return }
                guard page.matches(region: selected, before: before),
                      Set(cards.map(\.id)).isDisjoint(with: page.items.map(\.id))
                else { throw APIError.malformedResponse }
                cards += page.items
                cursor = page.nextBeforeId
                notice = cards.isEmpty ? (cursor == nil ? "暂无对本队开放的作品。" : "本页没有适用作品，可继续查看。") : ""
            } catch {
                guard !Task.isCancelled, ready else { return }
                notice = "无法读取公开作品，请重新加载。"
            }
        }
    }
}

@MainActor struct StudioDirectoryLog: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let work: UUID
    let submission: UUID
    @State private var entries: [StudioPublicPointer] = []
    @State private var cursor: Int?
    @State private var busy = false
    @State private var failure = false
    @State private var query = UUID()
    @Environment(\.scenePhase) private var phase
    private var current: Bool { phase == .active && session === api.session && api.current }

    var body: some View {
        List {
            if current {
                Section("功能测试 · 待 UI 设计") {
                    Button("重新读取") { entries = []; cursor = nil; query = UUID() }.disabled(busy)
                    if busy { ProgressView() }
                    if failure { Text("无法核实发布记录，请重试。") }
                }
                ForEach(entries, id: \.revision) { entry in
                    Section("修订 \(entry.revision) · 第 \(entry.version) 版") {
                        LabeledContent("上架范围", value: entry.region)
                        LabeledContent("当次放量", value: entry.rollout == 0 ? "已下架" : "\(entry.rollout)%")
                        Text(verbatim: entry.reason)
                        if entry.rollout > 0 {
                            StudioAdaptationControls(session: session, api: api,
                                credit: .init(workId: work, revision: entry.revision, version: entry.version),
                                region: entry.region, mode: .owner(entry, allowEnable: false))
                        }
                    }
                }
                if cursor != nil { Button("查看更早的记录") { query = UUID() }.disabled(busy) }
            }
        }.cheinListSkin()
        .navigationTitle("公开版本变更")
        .privacySensitive()
        .onChange(of: current) { _, _ in entries = []; cursor = nil; query = UUID() }
        .task(id: query) {
            guard current else { return }
            busy = true
            failure = false
            defer { if !Task.isCancelled { busy = false } }
            do {
                let page: StudioDirectoryHistory = try await api.directory(.history(submission, cursor))
                guard current, !Task.isCancelled else { return }
                guard page.matches(workId: work, before: cursor) else { throw APIError.malformedResponse }
                entries += page.items
                cursor = page.nextBeforeRevision
            } catch {
                if current && !Task.isCancelled { failure = true }
            }
        }
    }
}
/// Reuses the edition on the displayed card or the signed room. A later listing of the same story is a new target.
@MainActor struct StudioReleaseReportForm: View {
    let api: StudioRemoteAPI
    let work: UUID
    let revision: Int
    var team: Int? = nil
    var room: UUID? = nil
    let current: () -> Bool
    @Environment(\.scenePhase) private var phase
    @State private var reason: StudioReleaseReport.Reason?
    @State private var pending: StudioDirectoryRoute.Report?
    @State private var receipt: StudioReleaseReport?
    @State private var operation: Task<Void, Never>?
    @State private var message = ""

    private var ready: Bool { phase == .active && api.current && current() }

    var body: some View {
        DisclosureGroup("举报此公开版本") {
            if ready {
                if let receipt {
                    StudioReportResult(row: receipt)
                } else if let pending {
                    Text(LocalizedStringKey(pending.reason.title))
                    Button("按原编号重试") { check(pending) }
                } else {
                    Picker("举报原因", selection: $reason) {
                        Text("请选择原因").tag(nil as StudioReleaseReport.Reason?)
                        ForEach(StudioReleaseReport.Reason.allCases, id: \.self) { option in
                            Text(LocalizedStringKey(option.title)).tag(Optional(option))
                        }
                    }
                    if let reason {
                        Button("确认提交举报", role: .destructive) {
                            check(.init(workId: work, revision: revision, teamId: team, roomId: room,
                                        reason: reason, requestId: UUID()))
                        }
                        .accessibilityIdentifier("studio.editionReport.submit")
                    }
                }
                Button("查看本人处理结果") { check(nil) }
                    .accessibilityIdentifier("studio.editionReport.read")
                if operation != nil { ProgressView() }
                if !message.isEmpty { Text(LocalizedStringKey(message)) }
            }
        }
        .disabled(!ready || operation != nil)
        .onChange(of: ready) { _, active in if !active { reset() } }
        .onDisappear { reset() }
    }

    private func reset() {
        operation?.cancel()
        operation = nil
        reason = nil
        pending = nil
        receipt = nil
        message = ""
    }

    private func check(_ input: StudioDirectoryRoute.Report?) {
        guard ready, operation == nil else { return }
        if let input { pending = input }
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            guard ready, !Task.isCancelled else { return }
            var posted = receipt
            if let input {
                do {
                    let value: StudioReleaseReport = try await api.directory(.report(input))
                    guard !Task.isCancelled, ready else { return }
                    guard value.matches(work: work, revision: revision), value.reason == input.reason else {
                        message = "回执与当前举报不符，请重新核对。"
                        return
                    }
                    posted = value
                } catch {
                    // A lost response can still be reconciled by reading the only receipt for this member and edition.
                }
            }
            guard ready, !Task.isCancelled else { return }
            do {
                let value: StudioReleaseReport = try await api.directory(.reportStatus(work, revision))
                guard ready, !Task.isCancelled else { return }
                guard value.matches(work: work, revision: revision, prior: posted) else {
                    throw APIError.malformedResponse
                }
                if let pending, pending.reason != value.reason {
                    message = "此版本已有其他原因的举报，以下为原记录。"
                }
                receipt = value
                pending = nil
                reason = nil
            } catch APIError.businessCode(404) where pending == nil && receipt == nil {
                if !Task.isCancelled && ready { message = "尚无本人举报记录。" }
            } catch {
                if !Task.isCancelled && ready { message = "未能核对结果，请查询本人记录。" }
            }
        }
    }
}

private struct StudioReportResult: View {
    let row: StudioReleaseReport

    var body: some View {
        VStack(alignment: .leading) {
            Text(LocalizedStringKey(row.reason.title))
            Text(LocalizedStringKey(row.status.title))
            Text("目录修订 \(row.revision) · 单号尾码 \(String(row.id.uuidString.suffix(8)))").font(.caption)
            if let reportedAt = row.reportedAt {
                Text(Date(timeIntervalSince1970: Double(reportedAt) / 1000), format: .dateTime).font(.caption)
            }
        }
    }
}

@MainActor struct StudioReleaseReportHistory: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    @Environment(\.scenePhase) private var phase
    @State private var items: [StudioReleaseReport] = []
    @State private var operation: Task<Void, Never>?
    @State private var next: UUID?
    @State private var message = ""
    private var ready: Bool { phase == .active && session === api.session && api.current }

    var body: some View {
        List {
            if ready {
                Button("刷新举报记录") { fetch(nil) }
                ForEach(items) { row in StudioReportResult(row: row) }
                if let next { Button("继续查看") { fetch(next) } }
                if operation != nil { ProgressView() }
                if !message.isEmpty { Text(LocalizedStringKey(message)) }
            }
        }.cheinListSkin()
        .navigationTitle("我的作品举报")
        .disabled(operation != nil)
        .onChange(of: ready, initial: true) { _, active in
            reset()
            if active { fetch(nil) }
        }
        .onDisappear { reset() }
    }

    private func reset() {
        operation?.cancel()
        operation = nil
        items = []
        next = nil
        message = ""
    }

    private func fetch(_ cursor: UUID?) {
        guard ready, operation == nil, cursor == nil || cursor == next else { return }
        if cursor == nil { reset() }
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let page: StudioReleaseReport.Page = try await api.directory(.reports(cursor))
                guard !Task.isCancelled, ready else { return }
                guard page.follows(items) else { throw APIError.malformedResponse }
                items += page.items
                next = page.hasMore ? page.items.last?.id : nil
                if items.isEmpty { message = "尚无本人举报记录。" }
            } catch {
                if !Task.isCancelled && ready { message = "未能核对结果，请查询本人记录。" }
            }
        }
    }
}
#endif
