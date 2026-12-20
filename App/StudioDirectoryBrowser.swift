#if DEBUG
import SwiftUI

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
                        }
                    }
                    .disabled(!StudioDirectoryRoute.canLaunch)
                    .accessibilityIdentifier("studio.directory.card")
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
                    }
                }
                if cursor != nil { Button("查看更早的记录") { query = UUID() }.disabled(busy) }
            }
        }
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
#endif
