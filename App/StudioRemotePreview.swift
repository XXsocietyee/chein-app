import SwiftUI

private struct StudioRemotePreviewKey: EnvironmentKey {
    static let defaultValue: ((StudioStory) -> AnyView)? = nil
}

extension EnvironmentValues {
    var studioRemotePreview: ((StudioStory) -> AnyView)? {
        get { self[StudioRemotePreviewKey.self] }
        set { self[StudioRemotePreviewKey.self] = newValue }
    }
}

#if DEBUG
import CryptoKit
import UIKit

extension StudioRemoteReport {
    func adviceRows(for story: StudioStory) -> [(tip: Issue, routes: [StudioRouteKey])] {
        // advice(for:) has already checked the complete path order and original scene numbers.
        advice(for: story).map { tip in
            (tip, paths.compactMap { tip.scene == 0 || $0.scenes.contains(tip.scene) ? $0.route : nil })
        }
    }
}

/// A device-only index shared across this account's frozen copies. The rule message is part
/// of the digest so a new recommendation cannot silently inherit a false-positive mark.
@MainActor struct StudioAdviceMarks {
    enum Mark: Int, Codable { case adjust = 1, falsePositive = 2 }
    private struct Entry: Codable { let id: Data, mark: Mark }
    static let limit = 64
    let visit = UUID()
    private let storage: any ProjectEditDataStorage
    private let current: @MainActor () -> Bool
    private let slot, document: String
    private var entries: [Entry] = []

    init(api: StudioRemoteAPI, story: StudioStory) throws {
        guard api.current, let scope = api.session.storageScope,
              let context = api.session.currentRuntimeDependencyContext,
              context.session.namespace == scope.service
        else { throw ProjectEditError.persistenceUnavailable }
        let host = E2ETestHostOverride.testHost
        try self.init(namespace: scope.service, host: host, account: context.session.accountID,
                      story: story, storage: ProjectEditSecureStorage(scope: scope)) {
            api.current && api.session.storageScope == scope && E2ETestHostOverride.testHost == host
                && UIApplication.shared.isProtectedDataAvailable
        }
    }

    init(namespace: String, host: String, account: Int, story: StudioStory,
         storage: any ProjectEditDataStorage, current: @escaping @MainActor () -> Bool) throws {
        guard account > 0, !namespace.isEmpty, !host.isEmpty, current()
        else { throw ProjectEditError.persistenceUnavailable }
        self.storage = storage
        self.current = current
        slot = "studio.advice.v1." + Self.digest([namespace, host, String(account)]).base64EncodedString()
        document = Data(SHA256.hash(data: try story.encodedFile())).base64EncodedString()
        entries = try read()
    }

    private static func digest(_ fields: [String]) -> Data {
        Data(SHA256.hash(data: Data(fields.map { "\($0.utf8.count):\($0)" }.joined().utf8)))
    }

    private func id(_ tip: StudioRemoteReport.Issue) -> Data {
        Self.digest([slot, document, String(tip.scene), tip.code, tip.message])
    }

    private func read() throws -> [Entry] {
        guard current() else { throw ProjectEditError.persistenceUnavailable }
        guard let data = try storage.read(slot) else { return [] }
        guard data.count <= 8192 else { throw APIError.malformedResponse }
        let next = try JSONDecoder().decode([Entry].self, from: data)
        guard next.count <= Self.limit, next.allSatisfy({ $0.id.count == 32 }),
              Set(next.map(\.id)).count == next.count else { throw APIError.malformedResponse }
        return next
    }

    func mark(for tip: StudioRemoteReport.Issue) -> Mark? {
        guard current() else { return nil }
        let key = id(tip)
        return entries.first { $0.id == key }?.mark
    }

    mutating func set(_ mark: Mark?, for tip: StudioRemoteReport.Issue) throws {
        let key = id(tip)
        var next = try read()
        // Merge other rows, but never overwrite a newer change to this recommendation.
        guard current(), next.first(where: { $0.id == key })?.mark == self.mark(for: tip)
        else { throw ProjectEditError.persistenceUnavailable }
        next.removeAll { $0.id == key }
        if let mark { next.append(Entry(id: key, mark: mark)) }
        next = Array(next.suffix(Self.limit))
        let data: Data? = next.isEmpty ? nil : (try JSONEncoder().encode(next))
        if let data { try storage.write(data, key: slot) } else { try storage.remove(slot) }
        guard current(), try storage.read(slot) == data else { throw ProjectEditError.persistenceUnavailable }
        entries = next
    }
}

@MainActor struct StudioRemotePreviewView: View {
    let story: StudioStory
    let viewer: UInt64
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @State private var result: StudioRemoteReport?
    @State private var marks: StudioAdviceMarks?
    @State private var failed = false
    @State private var upload: Task<Void, Never>?

    static func destination(_ session: AppSession) -> ((StudioStory) -> AnyView)? {
        guard StudioRemoteAPI(session) != nil else { return nil }
        let viewer = session.compositionViewerRevision
        return { [weak session] story in
            guard let session, session.compositionViewerRevision == viewer else { return AnyView(EmptyView()) }
            return AnyView(Self(story: story, viewer: viewer).environmentObject(session).id(viewer))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if session.compositionViewerRevision == viewer, let api = StudioRemoteAPI(session) {
                    Section(story.title) {
                        Text("将向 TEST 服务器上传这份冻结版的完整剧本，包括剧情、答案和提示。不会发布作品。请勿上传个人信息。")
                        Button("同意上传并校验") { validate(api) }
                            .disabled(upload != nil)
                            .accessibilityIdentifier("studio.preview.upload")
                        if upload != nil { ProgressView() }
                        if failed { Text("校验未完成，仍可在本机预览。") }
                    }
                    if let result {
                        Section(result.playable ? "校验通过" : "需要修改") {
                            ForEach(result.issues.indices, id: \.self) { i in
                                let issue = result.issues[i]
                                Text((issue.scene == 0 ? "作品" : "第 \(issue.scene) 场") + " · " + issue.message)
                            }
                            ForEach(result.paths.indices, id: \.self) { i in
                                let path = result.paths[i]
                                let title = path.route.title
                                Text(title + " · " + path.scenes.map(String.init).joined(separator: " → "))
                            }
                        }
                        if result.playable, let games = result.requiredGames {
                            Section("玩法与设备要求") {
                                ForEach(games, id: \.key) { game in
                                    let device = ["map":"地图","screen":"屏幕","channel":"队伍频道","model":"设备模型",
                                                  "audio":"声音","motion":"动作感应","video":"视频","spatial":"空间互动",
                                                  "nearby":"附近设备","web":"内置网页"][game.device]
                                    let fallback = ["archive":"查档","manualChoice":"手动选择","rules":"本地规则",
                                                    "indoor":"室内","tap":"点按"][game.fallback]
                                    let action = ["choice":"选择路线","twoRoles":"两位队员分别作答",
                                                  "server":"服务端核对","local":"本机排练回执"][game.resolution]
                                    VStack(alignment: .leading) {
                                        Text(verbatim: "\(game.key) · v\(game.version)")
                                        Text(verbatim: [device, fallback.map { "可改为" + $0 }, action]
                                            .compactMap { $0 }.joined(separator: " · ")).font(.caption)
                                    }
                                }
                            }
                        }
                        let suggestions = result.adviceRows(for: story)
                        if !suggestions.isEmpty {
                            Section("体验建议 · 可选") {
                                if marks == nil {
                                    Text("无法确认本机标记，剧本校验结果不受影响。")
                                    Button("重新读取标记") { marks = try? StudioAdviceMarks(api: api, story: story) }
                                } else {
                                    Text("仅本机保留最近 64 条标记，不影响校验结果。")
                                }
                                ForEach(suggestions.indices, id: \.self) { index in
                                    suggestion(suggestions[index])
                                }
                            }
                            .accessibilityIdentifier("studio.preview.suggestions")
                        }
                    }
                } else {
                    Text("测试会话已失效")
                }
            }
            .navigationTitle("TEST 剧本校验")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .onChange(of: session.compositionViewerRevision) { _, next in
                guard next != viewer else { return }
                upload?.cancel()
                result = nil
                marks = nil
                dismiss()
            }
            .onDisappear { upload?.cancel() }
        }
    }

    private func suggestion(_ row: (tip: StudioRemoteReport.Issue, routes: [StudioRouteKey])) -> some View {
        let tip = row.tip
        return VStack(alignment: .leading) {
            if tip.scene == 0 {
                Text("全篇 · \(tip.message)")
            } else {
                let scene = story.scenes[tip.scene - 1]
                DisclosureGroup {
                    Text(scene.prompt)
                    if !scene.hint.isEmpty { Text("提示 · \(scene.hint)") }
                } label: {
                    VStack(alignment: .leading) {
                        Text("第 \(tip.scene) 场 · \(scene.game.label)").font(.headline)
                        Text(tip.message)
                    }
                }
            }
            Text(verbatim: row.routes.map(\.title).joined(separator: " · ")).font(.caption)
            if let marks {
                let selected = marks.mark(for: tip)
                Menu {
                    Button("需调整") { change(.adjust, tip, marks.visit) }
                    Button("误报") { change(.falsePositive, tip, marks.visit) }
                    if selected != nil { Button("清除标记") { change(nil, tip, marks.visit) } }
                } label: {
                    switch selected {
                    case .adjust: Text("需调整")
                    case .falsePositive: Text("误报")
                    case nil: Text("标记建议")
                    }
                }.buttonStyle(.borderless)
            }
        }
    }

    private func change(_ mark: StudioAdviceMarks.Mark?, _ tip: StudioRemoteReport.Issue, _ visit: UUID) {
        guard session.compositionViewerRevision == viewer, result != nil, upload == nil,
              var updated = marks, updated.visit == visit else { return }
        do {
            try updated.set(mark, for: tip)
            marks = updated
        } catch { marks = nil }
    }

    private func validate(_ api: StudioRemoteAPI) {
        guard upload == nil, api.current, api.revision == viewer else { return }
        result = nil
        marks = nil
        failed = false
        upload = Task {
            defer { upload = nil }
            do {
                let report: StudioRemoteReport = try await api.send(.preview(story))
                guard !Task.isCancelled, api.current, api.revision == viewer else { return }
                guard report.matches(story) else { throw APIError.malformedResponse }
                // A route survey started on this device adds the walking and opening-hours checks.
                let survey = (try? StudioRouteSurveyRecord.load(story)).flatMap { saved in
                    (try? StudioRouteSurveyRecord(story)) == saved ? nil : saved
                }
                let local = StudioTrialSimulation(story: story, record: survey).report
                result = report.applyingLocalChecks(local, for: story)
                if !report.advice(for: story).isEmpty { marks = try? StudioAdviceMarks(api: api, story: story) }
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}
#else
enum StudioRemotePreviewView {
    static func destination(_ session: AppSession) -> ((StudioStory) -> AnyView)? { nil }
}
#endif
