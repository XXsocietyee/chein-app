#if DEBUG
import CryptoKit
import SwiftUI
import CheinDesign

struct StudioManuscript: Decodable {
    let submissionId, vaultId, projectId: UUID
    let version: Int
    let digest, document: String
    let adaptation: StudioAdaptationLookup

    init(submissionId: UUID, vaultId: UUID, projectId: UUID, version: Int, digest: String, document: String) {
        self.submissionId = submissionId
        self.vaultId = vaultId
        self.projectId = projectId
        self.version = version
        self.digest = digest
        self.document = document
        self.adaptation = .init(projectId: projectId, source: nil)
    }

    func recover(_ item: StudioReviewHistory.Item) throws -> StudioProject {
        let expected = item.receipt, data = Data(document.utf8)
        guard submissionId == expected.submissionId, vaultId == expected.vaultId, projectId == expected.projectId,
              version == expected.version, version > 0, version <= Int(Int32.max),
              digest == expected.digest, data.count <= StudioStory.fileLimit,
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == digest
        else { throw APIError.malformedResponse }
        var story = try StudioStory.decodeDocument(data)
        guard story.title == item.title else { throw APIError.malformedResponse }
        story.reidentify()
        return StudioProject(draft: story, adaptation: try adaptation.checked(for: projectId))
    }
}

struct StudioRevisionDraft: Codable {
    let baseId: UUID
    let baseDigest: String
    let vaultId, projectId: UUID
    let version: Int
    let digest: String
    let requestId: UUID

    var valid: Bool {
        (1...6).contains(version) && digest != baseDigest && [baseDigest, digest].allSatisfy { value in
            value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
        }
    }

    func confirms(_ receipt: StudioReviewReceipt, base: StudioReviewReceipt, prior: StudioReviewReceipt? = nil) -> Bool {
        guard valid, baseId == base.submissionId, baseDigest == base.digest, base.version > 0,
              base.version < Int(Int32.max), receipt.version == base.version + 1,
              receipt.submissionId != baseId, receipt.vaultId == base.vaultId,
              receipt.projectId == base.projectId, receipt.digest == digest else { return false }
        guard let prior else { return true }
        return receipt.submissionId == prior.submissionId && (prior.status == .pending || prior.status == receipt.status)
    }
}

@MainActor struct StudioRevisionPanel: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let item: StudioReviewHistory.Item
    let store: (StudioProject) -> Bool
    @State private var index: StudioVaultIndex?
    @State private var candidate: StudioReviewVersion?
    @State private var pending: StudioRevisionDraft?
    @State private var receipt: StudioReviewReceipt?
    @State private var task: Task<Void, Never>?
    @State private var message = ""
    @State private var recovering = false
    @State private var confirming = false

    private var active: Bool { api.current && session === api.session && !Task.isCancelled }
    private var base: StudioReviewReceipt { item.receipt }

    var body: some View {
        List {
            if api.current {
                Section("功能测试 · 待 UI 设计") {
                    Text(verbatim: "《\(item.title)》· 送审第 \(base.version) 版")
                    Button("另存本机新草稿") { recovering = true }
                    if task != nil { ProgressView() }
                    if !message.isEmpty { Text(verbatim: message) }
                }
                if let pending {
                    Section("上次送审结果待核实") {
                        Button("只查询结果") { persist(pending, readOnly: true) }
                        Button("用原请求重试") { persist(pending, readOnly: false) }
                    }
                } else if receipt == nil && base.version < Int(Int32.max) {
                    Section("追加新版并重新送审") {
                        Button("读取当前保管库") { fetch() }
                        if let index {
                            if index.vaultId == base.vaultId && base.version < 6 &&
                                index.projects.contains(where: { $0.id == base.projectId }) {
                                Text("原云稿仍可用。请返回保管库，在原项目中追加并送审。")
                            } else if index.projects.isEmpty {
                                Text("请先把修改后的草稿冻结，再存到当前保管库。")
                            } else {
                                ForEach(index.projects) { project in
                                    Button { inspect(index, project) } label: {
                                        Text(verbatim: "选取《\(project.title)》· 云稿第 \(project.currentVersion) 版")
                                    }
                                }
                            }
                        }
                        if let candidate {
                            Text(verbatim: "新稿《\(candidate.title)》· 摘要 \(candidate.digest.prefix(12))")
                            Button("核对并送审") { confirming = true }
                        }
                    }
                }
            }
        }.cheinListSkin()
        .privacySensitive()
        .navigationTitle("取回与续作")
        .disabled(task != nil)
        .alert("另存一份到这台设备？", isPresented: $recovering) {
            Button("另存") { recover() }
            Button("取消", role: .cancel) {}
        } message: { Text("会保存完整剧本和解谜规则。能使用本机的人可以打开。已有草稿会保留。") }
        .alert("确认追加送审版？", isPresented: $confirming, presenting: candidate) { selected in
            Button("追加送审") {
                persist(.init(baseId: base.submissionId, baseDigest: base.digest, vaultId: selected.vaultId,
                              projectId: selected.projectId, version: selected.version, digest: selected.digest,
                              requestId: UUID()), readOnly: false)
            }
            Button("取消", role: .cancel) {}
        } message: { selected in
            Text(verbatim: "将《\(selected.title)》的完整云稿作为《\(item.title)》第 \(base.version + 1) 版送审。新版本需要单独授权上架，旧版继续保留。")
        }
        .onDisappear { reset() }
        .onChange(of: api.current) { _, current in if !current { reset() } }
    }

    private func reset() {
        task?.cancel()
        task = nil
        pending = nil
        candidate = nil
        index = nil
        receipt = nil
        message = ""
        recovering = false
        confirming = false
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        guard task == nil, active else { return }
        message = ""
        task = Task {
            defer { if !Task.isCancelled { task = nil } }
            do { try await work() }
            catch {
                guard active else { return }
                switch error {
                case APIError.businessCode(409), APIError.httpStatus(409):
                    message = "原项目仍可追加，或版本已变化。请回到保管库和送审记录核对。"
                    pending = nil
                    candidate = nil
                    index = nil
                case APIError.businessCode(429), APIError.httpStatus(429):
                    message = "操作过于频繁，请稍后再试。"
                default:
                    message = pending == nil ? "未能核对版本，未覆盖本机草稿。" : "送审结果尚未核实，先查询结果。"
                }
            }
        }
    }

    private func recover() {
        run {
            let copy: StudioManuscript = try await api.send(.manuscript(base.submissionId))
            let project = try copy.recover(item)
            guard active else { return }
            message = store(project) ? "已另存为本机草稿" : "本机保存失败，原稿仍保留"
        }
    }

    private func fetch() {
        candidate = nil
        index = nil
        run {
            let fresh: StudioVaultIndex = try await api.send(.vault(.open))
            guard active, fresh.valid else { throw APIError.malformedResponse }
            index = fresh
        }
    }

    private func inspect(_ index: StudioVaultIndex, _ project: StudioVaultIndex.Project) {
        candidate = nil
        run {
            let copy: StudioVaultIndex.Copy = try await api.send(.vault(.read(index.vaultId, project.id, project.currentVersion)))
            let source = try StudioReviewVersion(index: index, project: project, version: project.currentVersion, copy: copy)
            let currentOrigin = try copy.adaptation.checked(for: project.id)
            if project.id != base.projectId {
                let prior: StudioManuscript = try await api.send(.manuscript(base.submissionId))
                let old = try prior.recover(item)
                guard active else { return }
                guard currentOrigin == nil && old.adaptation == nil else {
                    message = "改编作品只能在原云项目中续作。"
                    return
                }
            }
            guard active else { return }
            if source.digest == base.digest { message = "原稿与所选版本完全相同" }
            else { candidate = source }
        }
    }

    private func persist(_ draft: StudioRevisionDraft, readOnly: Bool) {
        guard active, task == nil, draft.valid, base.version < Int(Int32.max) else { return }
        pending = draft
        run {
            var reply: StudioReviewReceipt?
            if !readOnly {
                let saved: StudioReviewReceipt = try await api.send(.revise(draft))
                guard active, draft.confirms(saved, base: base) else { throw APIError.malformedResponse }
                reply = saved
            }
            let actual: StudioReviewReceipt = try await api.send(.submissionStatus(base.vaultId, base.projectId, base.version + 1))
            guard active, draft.confirms(actual, base: base, prior: reply) else { throw APIError.malformedResponse }
            receipt = actual
            pending = nil
            candidate = nil
            message = "已查回第 \(actual.version) 版。请刷新送审记录查看当前审核状态。"
        }
    }
}
#endif
