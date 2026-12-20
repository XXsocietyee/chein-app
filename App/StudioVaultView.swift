#if DEBUG
import SwiftUI

private struct StudioVaultKey: EnvironmentKey {
    static let defaultValue: StudioRemoteAPI? = nil
}

extension EnvironmentValues {
    var studioVault: StudioRemoteAPI? {
        get { self[StudioVaultKey.self] }
        set { self[StudioVaultKey.self] = newValue }
    }
}

struct StudioVaultVisit: Identifiable {
    let id = UUID()
    let api: StudioRemoteAPI
}

/// TEST-only account storage. The local library remains explicitly device-wide.
@MainActor struct StudioVaultView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let store: (StudioProject) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var index: StudioVaultIndex?
    @State private var copies: [StudioArchive.FrozenCopy] = []
    @State private var message = ""
    @State private var prompt: Confirmation?
    @State private var retry: StudioVaultRoute.Mutation?
    @State private var operation: Task<Void, Never>?

    private struct Confirmation: Identifiable {
        let id = UUID()
        let title: String
        let detail: String
        let route: StudioVaultRoute
        var destructive = false
    }

    var body: some View {
        NavigationStack {
            List {
                if api.current {
                    Section {
                        Button("刷新云端版本") { perform(.open) }
                            .accessibilityIdentifier("studio.vault.refresh")
                        if operation != nil { ProgressView() }
                        if !message.isEmpty { Text(message) }
                        if let retry {
                            Button("重试已确认的操作") { perform(.change(retry)) }
                        }
                    }
                    if let index, retry == nil {
                        Section {
                            Text("TEST 临时保管至 \(index.expiry.formatted(date: .abbreviated, time: .shortened))")
                            if index.projects.count < 3 { uploadMenu(index, nil) }
                            if copies.isEmpty { Text("先在本机冻结可试玩版本，再选择上传。") }
                        }
                        ForEach(index.projects) { project in
                            versions(index, project)
                        }
                    }
                } else { Text("账号已变化，请重新打开") }
            }
            .disabled(operation != nil)
            .navigationTitle("我的 TEST 云端版本")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .alert(prompt?.title ?? "", isPresented: Binding(
                get: { prompt != nil && api.current }, set: { if !$0 { prompt = nil } }
            ), presenting: prompt) { action in
                Button(action.destructive ? "永久删除" : "确认", role: action.destructive ? .destructive : nil) {
                    perform(action.route)
                }
                Button("取消", role: .cancel) {}
            } message: { action in Text(action.detail) }
            .onAppear { perform(.open) }
            .onChange(of: api.current) { _, current in
                guard !current else { return }
                operation?.cancel()
                index = nil
                copies = []
                prompt = nil
                retry = nil
                dismiss()
            }
            .onDisappear { operation?.cancel() }
        }
    }

    private func uploadMenu(_ vault: StudioVaultIndex, _ project: StudioVaultIndex.Project?) -> some View {
        Menu(project == nil ? "上传冻结版为新作品" : "追加一个冻结版") {
            ForEach(copies) { copy in
                Button("\(copy.story.title) · 本机第 \(copy.version) 版") {
                    guard let bytes = try? copy.story.encodedFile() else { message = "请检查本机版本格式和大小"; return }
                    let target = project.map { "追加至《\($0.title)》第 \($0.latestVersion + 1) 版" } ?? "另存为新作品"
                    prompt = Confirmation(title: "上传至 TEST 云端？",
                        detail: "《\(copy.story.title)》本机第 \(copy.version) 版将\(target)，包含完整剧情、答案及提示。请勿上传个人信息。",
                        route: .change(.init(vaultId: vault.vaultId, projectId: project?.id ?? UUID(),
                                             expectedRevision: project?.revision ?? 0, id: UUID(), action: .save(bytes))))
                }
            }
        }
        .disabled(copies.isEmpty)
        .accessibilityIdentifier(project == nil ? "studio.vault.create" : "studio.vault.append")
    }

    private func versions(_ vault: StudioVaultIndex, _ project: StudioVaultIndex.Project) -> some View {
        Section(project.title) {
            if project.latestVersion < 6 { uploadMenu(vault, project) }
            ForEach((1...project.latestVersion).reversed(), id: \.self) { number in
                Menu(number == project.currentVersion ? "第 \(number) 版 · 当前" : "第 \(number) 版") {
                    Button("取回为新草稿") {
                        prompt = Confirmation(title: "取回第 \(number) 版？",
                            detail: "将另存到本机，不覆盖已有草稿。能使用这台设备的人可以打开该副本。",
                            route: .read(vault.vaultId, project.id, number))
                    }
                    if number != project.currentVersion {
                        Button("设为云端当前版本") {
                            prompt = Confirmation(title: "恢复云端第 \(number) 版？",
                                detail: "《\(project.title)》的其他历史版本会保留。",
                                route: .change(.init(vaultId: vault.vaultId, projectId: project.id,
                                                     expectedRevision: project.revision, id: UUID(), action: .restore(number))))
                        }
                    }
                }
            }
            Button("删除云端作品", role: .destructive) {
                prompt = Confirmation(title: "永久删除云端作品？",
                    detail: "将清除《\(project.title)》全部 \(project.latestVersion) 个云端版本，本机草稿会保留。",
                    route: .change(.init(vaultId: vault.vaultId, projectId: project.id,
                                         expectedRevision: project.revision, id: UUID(), action: .delete)), destructive: true)
            }
        }
    }

    private func refresh() async throws -> StudioVaultIndex {
        let current: StudioVaultIndex = try await api.send(.vault(.open))
        guard current.valid else { throw APIError.malformedResponse }
        return current
    }

    private func perform(_ route: StudioVaultRoute) {
        guard api.current, operation == nil else { return }
        message = ""
        operation = Task {
            defer { operation = nil }
            do {
                switch route {
                case .open:
                    index = try await refresh()
                    retry = nil
                    do { copies = try StudioArchive.frozenCopies() }
                    catch { copies = []; message = "无法读取本机冻结版" }
                case .read(let vault, let id, let version):
                    guard let index, vault == index.vaultId,
                          let project = index.projects.first(where: { $0.id == id }) else { return }
                    let copy: StudioVaultIndex.Copy = try await api.send(.vault(route))
                    let draft = try copy.localDraft(from: project, version: version)
                    guard api.current, !Task.isCancelled else { return }
                    message = store(draft) ? "已取回为本机新草稿" : "本机保存失败，原草稿已保留"
                case .change(let change):
                    guard let previous = index, previous.vaultId == change.vaultId else { return }
                    let result: StudioVaultIndex.Project = try await api.send(.vault(route))
                    guard change.accepts(result, in: previous) else { throw APIError.malformedResponse }
                    // An idempotent replay may describe an older head. Only show the fresh index.
                    retry = nil
                    guard let fresh = try? await refresh() else {
                        index = nil
                        message = "操作已收到回执，请刷新核对当前版本"
                        return
                    }
                    index = fresh
                    let latest = fresh.projects.first { $0.id == result.id }
                    let verified = fresh.vaultId == change.vaultId && (result.deleted ? latest == nil : latest == result)
                    message = verified ? "已核对云端版本" : "云端已有变化，已载入最新列表"
                }
            } catch APIError.businessCode(let code) {
                retry = nil
                switch code {
                case 409, 404:
                    index = try? await refresh()
                    message = index == nil ? "版本已变化，请刷新后再试" : "版本已变化，请核对最新列表后再操作"
                case 413: message = "单份剧本最多 512 KB，云端最多 3 个作品、每个 6 版，总共 1 MB"
                case 429: message = "请稍后重试，临时保管期间最多可写入 48 次"
                case 400: message = "剧本未通过校验，请先检查冻结版"
                default: index = nil; message = "暂时无法确认云端状态，请刷新"
                }
            } catch {
                guard api.current, !Task.isCancelled else { return }
                if case .change(let change) = route {
                    retry = change
                    message = "未能确认操作结果，请刷新或重试"
                } else {
                    message = "读取或校验失败，本机内容未变化"
                }
            }
        }
    }
}
#endif
