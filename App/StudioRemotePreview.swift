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
@MainActor struct StudioRemotePreviewView: View {
    let story: StudioStory
    let viewer: UInt64
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @State private var result: StudioRemoteReport?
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
                                let title = path.route == .both ? "全程" : (path.route == .first ? "第一条路线" : "第二条路线")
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
                        let suggestions = result.advice(for: story)
                        if !suggestions.isEmpty {
                            Section("体验建议 · 可选") {
                                ForEach(suggestions.indices, id: \.self) { index in
                                    let tip = suggestions[index]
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
                dismiss()
            }
            .onDisappear { upload?.cancel() }
        }
    }

    private func validate(_ api: StudioRemoteAPI) {
        guard upload == nil, api.current, api.revision == viewer else { return }
        result = nil
        failed = false
        upload = Task {
            defer { upload = nil }
            do {
                let report: StudioRemoteReport = try await api.send(.preview(story))
                guard report.matches(story) else { throw APIError.malformedResponse }
                result = report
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
