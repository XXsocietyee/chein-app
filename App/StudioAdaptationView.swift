#if DEBUG
import SwiftUI
import CheinDesign

/// Browsing for adaptation needs no team, invitation or gameplay rights.
@MainActor struct StudioAdaptationBrowser: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let store: (StudioProject) -> Bool
    @Environment(\.scenePhase) private var phase
    @State private var city = ""
    @State private var cards: [StudioDirectoryPage.Card] = []
    @State private var cursor: Int?
    @State private var operation: Task<Void, Never>?
    @State private var message = ""

    private var region: String { city.isEmpty ? "CN" : "CN-" + city }
    private var active: Bool { api.current && session === api.session && phase == .active }

    var body: some View {
        List {
            if active {
                Section("TEST 公开作品 · 待 UI") {
                    TextField("城市代码（六位，留空看全国作品）", text: $city).keyboardType(.numberPad)
                    Button("查看公开作品") { load(nil) }
                        .disabled(!StudioPublicPanelState.validRegion(region))
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(verbatim: message) }
                }
                ForEach(cards) { card in
                    Section {
                        Text(verbatim: card.title)
                        Text("第 \(card.version) 版 · \(card.scenes) 场 · 免费")
                        if let source = card.source { Text(verbatim: "改编来源 " + source.label) }
                        StudioAdaptationControls(session: session, api: api,
                            credit: .init(workId: card.workId, revision: card.revision, version: card.version),
                            region: region, mode: .adopt(card.scenes, store), directorySource: card.source)
                            .id("\(card.id).\(card.revision).\(region)")
                    }
                }
                if let cursor { Button("继续查看") { load(cursor) } }
            }
        }.cheinListSkin()
        .navigationTitle("改编公开作品")
        .disabled(operation != nil)
        .privacySensitive()
        .onChange(of: city) { _, _ in reset() }
        .onChange(of: active) { _, current in if !current { reset() } }
        .onDisappear { reset() }
    }

    private func reset() {
        operation?.cancel()
        operation = nil
        cursor = nil
        cards = []
        message = ""
    }

    private func load(_ before: Int?) {
        guard active, operation == nil, StudioPublicPanelState.validRegion(region) else { return }
        if before == nil { reset() }
        let selected = region
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let page: StudioDirectoryPage = try await api.directory(.browse(selected, before))
                guard !Task.isCancelled, active, selected == region else { return }
                guard page.matches(region: selected, before: before),
                      Set(cards.map(\.id)).isDisjoint(with: page.items.map(\.id)) else { throw APIError.malformedResponse }
                cards += page.items
                cursor = page.nextBeforeId
                message = cards.isEmpty ? "暂无可见作品。" : ""
            } catch {
                guard !Task.isCancelled, active else { return }
                message = "无法读取公开作品，请重新加载。"
            }
        }
    }
}

@MainActor struct StudioAdaptationControls: View {
    enum Mode {
        case inspect
        case owner(StudioPublicPointer, allowEnable: Bool)
        case adopt(Int, (StudioProject) -> Bool)
    }
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let credit: StudioAdaptationOrigin.Credit
    let region: String
    let mode: Mode
    var directorySource: StudioAdaptationOrigin.Credit? = nil
    @Environment(\.scenePhase) private var phase
    @State private var offer: StudioAdaptationOffer?
    @State private var operation: Task<Void, Never>?
    @State private var pending: StudioAdaptationRoute?
    @State private var message = ""
    @State private var confirm = false
    @State private var saved = false

    private var active: Bool { phase == .active && session === api.session && api.current && credit.valid }
    private var status: StudioAdaptationRoute {
        .status(.init(workId: credit.workId, revision: credit.revision, region: region))
    }
    private var warning: String {
        switch mode {
        case .owner:
            return offer?.enabled == true ? "关闭后停止新采用，已采用的项目保留来源和改写权。" :
                "允许其他人免费采用本版玩法、路线和风格。不会提供剧本、答案或素材。改编作品保留本版来源。"
        case .adopt:
            return "将空结构存为本机新草稿，保留匿名来源。请自行填写内容并选择素材。能使用这台设备的人可以打开草稿。"
        case .inspect: return ""
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if active {
                if let pending, operation == nil {
                    Button("按原请求重试") { run(pending) }
                } else {
                    Button("查看来源和改编许可") { run(nil) }
                        .accessibilityIdentifier("studio.adaptation.status")
                }
                if operation != nil { ProgressView() }
                if let offer {
                    if let source = offer.source {
                        if directorySource == nil { Text(verbatim: "改编来源 " + source.label) }
                        Text("改编作品不能再次授权。")
                    } else {
                        Text(offer.enabled ? "本版已开启改编许可" : "本版未开启改编许可")
                        if pending == nil {
                            switch mode {
                            case .owner(_, let allowEnable):
                                if !offer.mayAdopt && (offer.enabled || allowEnable) {
                                    Button(offer.enabled ? "关闭本版改编许可" : "允许免费改编本版结构") { confirm = true }
                                        .accessibilityIdentifier("studio.adaptation.change")
                                }
                            case .adopt:
                                if offer.mayAdopt && !saved {
                                    Button("采用到本机新草稿") { confirm = true }
                                        .accessibilityIdentifier("studio.adaptation.adopt")
                                }
                            case .inspect: EmptyView()
                            }
                        }
                    }
                }
                if !message.isEmpty { Text(verbatim: message) }
            }
        }
        .buttonStyle(.borderless)
        .disabled(operation != nil)
        .alert("确认本版改编操作？", isPresented: $confirm) {
            Button("确认") { submit() }
            Button("取消", role: .cancel) {}
        } message: { Text(verbatim: credit.label + "\n" + warning) }
        .onChange(of: active) { _, current in if !current { reset() } }
        .onDisappear { reset() }
    }

    private func reset() {
        operation?.cancel()
        operation = nil
        pending = nil
        offer = nil
        confirm = false
        saved = false
        message = ""
    }

    private func submit() {
        guard active, pending == nil, operation == nil, let offer, offer.matches(credit), offer.source == nil else { return }
        switch mode {
        case .owner(let pointer, let allowEnable):
            guard !offer.mayAdopt, pointer.valid, pointer.workId == credit.workId, pointer.revision == credit.revision,
                  pointer.version == credit.version, let submission = pointer.submissionId,
                  offer.enabled || (allowEnable && pointer.visible && pointer.rollout > 0) else { return }
            run(.change(.init(workId: credit.workId, revision: credit.revision, submissionId: submission,
                              digest: pointer.digest, expectedRevision: offer.licenseRevision,
                              enabled: !offer.enabled, requestId: UUID())))
        case .adopt:
            guard offer.mayAdopt, !saved else { return }
            run(.adopt(.init(workId: credit.workId, revision: credit.revision, region: region,
                             licenseRevision: offer.licenseRevision, requestId: UUID())))
        case .inspect: return
        }
    }

    private func run(_ command: StudioAdaptationRoute?) {
        guard active, operation == nil else { return }
        message = ""
        pending = command
        if command == nil { offer = nil }
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                switch command {
                case nil:
                    let fresh: StudioAdaptationOffer = try await api.adaptation(status)
                    guard active, !Task.isCancelled else { return }
                    guard fresh.matches(credit), directorySource == nil || directorySource == fresh.source
                    else { throw APIError.malformedResponse }
                    offer = fresh
                case .change(let input):
                    guard let prior = offer else { return }
                    let ack: StudioAdaptationOffer = try await api.adaptation(.change(input))
                    guard active, !Task.isCancelled else { return }
                    let fresh: StudioAdaptationOffer = try await api.adaptation(status)
                    guard active, !Task.isCancelled else { return }
                    pending = nil
                    offer = nil
                    guard input.matches(ack, prior: prior), fresh == ack else { throw APIError.malformedResponse }
                    offer = fresh
                    message = "已核对本版改编许可。"
                case .adopt(let input):
                    guard case .adopt(let count, let store) = mode, let offer else { return }
                    let result: StudioAdaptationCopy = try await api.adaptation(.adopt(input))
                    guard active, !Task.isCancelled, result.requestId == input.requestId, result.source == credit
                    else { throw APIError.malformedResponse }
                    let origin: StudioAdaptationOrigin = try await api.adaptation(.origin(result.projectId))
                    guard active, !Task.isCancelled else { return }
                    let project = try result.project(adopting: offer, request: input, count: count, origin: origin)
                    guard store(project) else { message = "本机保存失败，请按原请求重试。"; return }
                    pending = nil
                    saved = true
                    message = "已保存空结构。返回本机创作，编辑未命名草稿。"
                case .origin, .status: return
                }
            } catch {
                guard active, !Task.isCancelled else { return }
                switch error {
                case APIError.businessCode(403), APIError.businessCode(404), APIError.businessCode(409),
                     APIError.businessCode(400), APIError.unauthorized, APIError.malformedResponse:
                    pending = nil
                    offer = nil
                    message = "无法核对本版来源或许可，请重新读取。"
                default:
                    message = pending == nil ? "无法读取改编许可。" : "未能确认结果，请按原请求重试。"
                }
            }
        }
    }
}
#endif
