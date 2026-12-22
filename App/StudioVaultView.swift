#if DEBUG
import SwiftUI
import CheinDesign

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
    @State private var retry: (change: StudioVaultRoute.Mutation, origin: StudioAdaptationOrigin?)?
    @State private var submission: StudioReviewSelection?
    @State private var operation: Task<Void, Never>?

    private struct Confirmation: Identifiable {
        let id = UUID()
        let title: String
        let detail: String
        let route: StudioVaultRoute
        var origin: StudioAdaptationOrigin? = nil
        var destructive = false
    }

    var body: some View {
        NavigationStack {
            List {
                if api.current {
                    if let identity = session.messagingReader.identity, session.messagingReader.isConfigured,
                       session.account?.id == identity.accountID {
                        NavigationLink("TEST 免费组队与频道试局") {
                            StudioCrewView(session: session, api: api, identity: identity, teamVisit: session.teamViewIdentity)
                        }
                        .accessibilityIdentifier("studio.crew.entry")
                    }
                    NavigationLink("TEST 个人公开发布资格") {
                        StudioPublisherGrantView(session: session, api: api)
                    }
                    .accessibilityIdentifier("studio.publisher.grant.open")
                    NavigationLink("TEST 采用公开玩法结构 · 待 UI") {
                        StudioAdaptationBrowser(session: session, api: api, store: store)
                    }
                    .accessibilityIdentifier("studio.adaptation.browse")
                    NavigationLink("TEST 我的送审记录") {
                        StudioHistoryView(session: session, api: api, store: store)
                    }
                    .accessibilityIdentifier("studio.submissions.history")
                    NavigationLink("TEST 已审版本管理 · 功能测试（待 UI）") {
                        StudioReleaseLibrary(session: session, api: api)
                    }
                    .accessibilityIdentifier("studio.releases.mine")
                    StudioPersonalMemoryPanel(api: api, team: nil, room: nil) { api.current }
                    Section {
                        Button("刷新云端版本") { perform(.open) }
                            .accessibilityIdentifier("studio.vault.refresh")
                        if operation != nil { ProgressView() }
                        if !message.isEmpty { Text(message) }
                        if let retry {
                            Button("重试已确认的操作") { perform(.change(retry.change), origin: retry.origin) }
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
            }.cheinListSkin()
            .disabled(operation != nil)
            .navigationTitle("我的 TEST 云端版本")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .alert(prompt?.title ?? "", isPresented: Binding(
                get: { prompt != nil && api.current }, set: { if !$0 { prompt = nil } }
            ), presenting: prompt) { action in
                Button(action.destructive ? "永久删除" : "确认", role: action.destructive ? .destructive : nil) {
                    perform(action.route, origin: action.origin)
                }
                Button("取消", role: .cancel) {}
            } message: { action in Text(action.detail) }
            .sheet(item: $submission) { target in
                StudioVaultSubmissionView(session: session, api: api, selection: target)
            }
            .onAppear { perform(.open) }
            .onChange(of: api.current) { _, current in
                guard !current else { return }
                operation?.cancel()
                index = nil
                copies = []
                prompt = nil
                retry = nil
                submission = nil
                dismiss()
            }
            .onDisappear { operation?.cancel() }
        }
    }

    private func uploadMenu(_ vault: StudioVaultIndex, _ project: StudioVaultIndex.Project?) -> some View {
        let candidates = copies.filter { $0.target(in: vault, appending: project) != nil }
        return Menu(project == nil ? "上传冻结版为新作品" : "追加一个冻结版") {
            ForEach(candidates) { copy in
                Button("\(copy.story.title) · 本机第 \(copy.version) 版") {
                    guard let id = copy.target(in: vault, appending: project),
                          let bytes = try? copy.story.encodedFile() else { message = "请检查本机版本格式和大小"; return }
                    let target = project.map { "追加至《\($0.title)》第 \($0.latestVersion + 1) 版" } ?? "另存为新作品"
                    let credit = copy.adaptation.map { "\n改编来源 " + $0.source.label } ?? ""
                    prompt = Confirmation(title: "上传至 TEST 云端？",
                        detail: "《\(copy.story.title)》本机第 \(copy.version) 版将\(target)，包含完整剧情、答案及提示。请勿上传个人信息。" + credit,
                        route: .change(.init(vaultId: vault.vaultId, projectId: id,
                                             expectedRevision: project?.revision ?? 0, id: UUID(), action: .save(bytes),
                                             adoptedProjectId: copy.adaptation?.projectId)),
                        origin: copy.adaptation)
                }
            }
        }
        .disabled(candidates.isEmpty)
        .accessibilityIdentifier(project == nil ? "studio.vault.create" : "studio.vault.append")
    }

    private func versions(_ vault: StudioVaultIndex, _ project: StudioVaultIndex.Project) -> some View {
        Section(project.title) {
            if project.latestVersion < 6 { uploadMenu(vault, project) }
            ForEach((1...project.latestVersion).reversed(), id: \.self) { number in
                Menu(number == project.currentVersion ? "第 \(number) 版 · 当前" : "第 \(number) 版") {
                    Button("送审与状态 · 功能测试（待 UI）") {
                        submission = .draft(vault, project, number)
                    }
                    .accessibilityIdentifier("studio.submission.open.\(number)")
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
                    detail: "将清除《\(project.title)》全部 \(project.latestVersion) 个云端版本，本机草稿和送审副本会保留。请先撤回待审申请。删除云稿不会下架已发布版本。",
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

    private func perform(_ route: StudioVaultRoute, origin: StudioAdaptationOrigin? = nil) {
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
                    if case .save = change.action {
                        guard change.adoptedProjectId == origin?.projectId else { throw APIError.invalidRequest }
                        if let origin {
                            guard origin.valid, origin.projectId == change.projectId else { throw APIError.invalidRequest }
                            let verified: StudioAdaptationOrigin = try await api.adaptation(.origin(change.projectId))
                            guard verified == origin else { throw APIError.malformedResponse }
                        }
                        if let target = previous.projects.first(where: { $0.id == change.projectId }) {
                            let copy: StudioVaultIndex.Copy = try await api.send(
                                .vault(.read(previous.vaultId, target.id, target.currentVersion)))
                            guard copy.projectId == target.id, copy.version == target.currentVersion,
                                  try copy.adaptation.checked(for: target.id) == origin else {
                                message = "改编来源不匹配，请选择对应的云项目。"
                                return
                            }
                        }
                        guard api.current, !Task.isCancelled else { return }
                    }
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
                    if verified, let origin, case .save(let bytes) = change.action {
                        let copy: StudioVaultIndex.Copy = try await api.send(
                            .vault(.read(fresh.vaultId, result.id, result.currentVersion)))
                        guard api.current, !Task.isCancelled else { return }
                        guard copy.version == result.currentVersion, copy.projectId == origin.projectId,
                              try copy.adaptation.checked(for: result.id) == origin,
                              Data(copy.document.utf8) == bytes else { throw APIError.malformedResponse }
                    }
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
                    retry = (change, origin)
                    message = "未能确认操作结果，请刷新或重试"
                } else {
                    message = "读取或校验失败，本机内容未变化"
                }
            }
        }
    }
}

private enum StudioReviewSelection: Identifiable {
    case draft(StudioVaultIndex, StudioVaultIndex.Project, Int)
    case historical(StudioReviewHistory.Item)

    var id: String {
        switch self {
        case .draft(let index, let project, let version): "\(index.vaultId)/\(project.id)/\(version)"
        case .historical(let item): item.receipt.submissionId.uuidString
        }
    }
}

@MainActor private struct StudioHistoryView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let store: (StudioProject) -> Bool
    @State private var items: [StudioReviewHistory.Item] = []
    @State private var selection: StudioReviewSelection?
    @State private var reference: StudioReviewHistory.Item?
    @State private var comparison = ""
    @State private var more = false
    @State private var operation: Task<Void, Never>?
    @State private var message = ""

    var body: some View {
        List {
            if api.current {
                Section("功能测试 · 待 UI 设计") {
                    Button("刷新送审记录") { reference = nil; comparison = ""; load(next: false) }
                    if let reference {
                        Text(verbatim: "参照 · 《\(reference.title)》#\(reference.id)")
                        Button("取消版本对照") { self.reference = nil; comparison = "" }
                        if !comparison.isEmpty { Text(verbatim: comparison) }
                    }
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(message) }
                }
                ForEach(items) { item in
                    HStack {
                        Button { selection = .historical(item) } label: {
                            Text(verbatim: "《\(item.title)》· 第 \(item.receipt.version) 版 · #\(item.id)")
                        }
                        Spacer()
                        if let reference {
                            if reference.id != item.id {
                                Button("比较玩法") { compare(reference, item) }
                            }
                        } else {
                            Button("作参照") { reference = item }
                        }
                    }.buttonStyle(.borderless)
                    NavigationLink("取回原稿或追加送审版") {
                        StudioRevisionPanel(session: session, api: api, item: item, store: store)
                    }.accessibilityIdentifier("studio.revision." + String(item.id))
                }
                if more { Button("加载下一页") { load(next: true) } }
            }
        }.cheinListSkin()
        .navigationTitle("TEST 送审记录")
        .privacySensitive()
        .disabled(operation != nil)
        .sheet(item: $selection) { target in
            StudioVaultSubmissionView(session: session, api: api, selection: target)
        }
        .onAppear { if items.isEmpty { load(next: false) } }
        .onDisappear { operation?.cancel(); operation = nil }
        .onChange(of: api.current) { _, active in
            if !active {
                operation?.cancel(); items = []; selection = nil; more = false; reference = nil; comparison = ""
            }
        }
    }

    private func compare(_ a: StudioReviewHistory.Item, _ b: StudioReviewHistory.Item) {
        guard operation == nil, api.current else { return }
        comparison = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let result: StudioLayoutComparison = try await api.send(.compare(a.receipt.submissionId, b.receipt.submissionId))
                guard api.current, !Task.isCancelled else { return }
                guard result.matches(a.receipt, b.receipt) else { throw APIError.malformedResponse }
                let changed = result.changedScenes.map(String.init).joined(separator: "、")
                let summary = result.sameDocument ? "文件完全相同" :
                    (result.sameLayout ? "玩法与分支顺序一致，难度待试玩" : "玩法或分支有差异的场次 · \(changed)")
                comparison = "《\(b.title)》#\(b.id) · \(summary)"
            } catch {
                if api.current && !Task.isCancelled { comparison = "无法核对两份版本，请刷新记录。" }
            }
        }
    }

    private func load(next: Bool) {
        guard operation == nil, api.current, !next || more else { return }
        let previous = next ? items : []
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let page: StudioReviewHistory = try await api.send(.submissionHistory(before: previous.last?.id))
                guard api.current, !Task.isCancelled else { return }
                guard page.valid(after: previous) else { throw APIError.malformedResponse }
                items = previous + page.items
                more = page.hasMore
                if items.isEmpty { message = "暂无送审记录。" }
            } catch {
                guard api.current, !Task.isCancelled else { return }
                message = "未能加载送审记录，请重试。"
            }
        }
    }
}

@MainActor private struct StudioVaultSubmissionView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let selection: StudioReviewSelection
    @Environment(\.dismiss) private var dismiss
    @State private var version: StudioReviewVersion?
    @State private var receipt: StudioReviewReceipt?
    @State private var checked = false
    @State private var confirming = false
    @State private var retry: StudioRemoteRoute?
    @State private var operation: Task<Void, Never>?
    @State private var message = ""

    var body: some View {
        NavigationStack {
            List {
                if api.current {
                    Section("功能测试 · 待 UI 设计") {
                        if let version {
                            Text(verbatim: "《\(version.title)》· 云端第 \(version.version) 版")
                        }
                        Text("仅供 TEST 审核。送审和审核通过都不会公开上架。")
                        if operation != nil { ProgressView() }
                        if !message.isEmpty { Text(message) }
                        Button("刷新审核状态") { perform() }
                            .accessibilityIdentifier("studio.submission.refresh")
                        if let retry {
                            Button("重试已确认的操作") { perform(retry) }
                                .accessibilityIdentifier("studio.submission.retry")
                        }
                    }
                    if checked, version != nil {
                        status
                        if let receipt, receipt.status == .approved {
                            StudioSiteBindingView(receipt: receipt, api: api, session: session)
                            StudioReleaseControls(submissionId: receipt.submissionId, digest: receipt.digest,
                                                  api: api, session: session, selectedVersion: receipt.version)
                        }
                    }
                }
            }.cheinListSkin()
            .disabled(operation != nil)
            .privacySensitive()
            .navigationTitle("TEST 版本送审")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .alert(receipt == nil ? "确认提交审核副本？" : "撤回待审副本？", isPresented: $confirming) {
                Button(receipt == nil ? "确认送审" : "确认撤回") { confirm() }
                Button("取消", role: .cancel) {}
            } message: {
                if api.current, let version {
                    Text(receipt == nil
                        ? "《\(version.title)》云端第 \(version.version) 版的完整剧情、答案和提示会提供给 TEST 审核人员。请确认不含个人信息。送审不会公开作品。"
                        : "撤回《\(version.title)》第 \(version.version) 版的审核申请，不影响尚未过期的云端版本。再次送审请修改并另存新版。")
                }
            }
            .onAppear { perform() }
            .onChange(of: api.current) { _, active in
                if !active { clear(); dismiss() }
            }
            .onDisappear {
                // Pushing an audit or publication screen must keep its navigation link mounted.
                if !api.current { clear() }
                else { operation?.cancel(); operation = nil; confirming = false }
            }
        }
    }

    private var status: some View {
        Section("本人审核状态") {
            if let receipt {
                switch receipt.status {
                case .pending:
                    Text("待审核")
                    Button("撤回送审", role: .destructive) { confirming = true }
                        .accessibilityIdentifier("studio.submission.withdraw")
                case .approved: Text("审核通过 · 查看下方 TEST 发布状态")
                case .rejected: Text("已退回，请修改后另存新版再送审。")
                case .withdrawn: Text("已撤回，请修改后另存新版再送审。")
                }
                if let note = receipt.feedback, !note.isEmpty { Text(verbatim: note) }
            } else {
                Text("该版本尚未送审")
                Button("提交云端版本审核") { confirming = true }
                    .accessibilityIdentifier("studio.submission.submit")
            }
        }
    }

    private func clear() {
        operation?.cancel()
        operation = nil
        confirming = false
        checked = false
        retry = nil
        version = nil
        receipt = nil
        message = ""
    }

    private func confirm() {
        guard api.current, checked, let version else { return }
        if let receipt {
            guard receipt.status == .pending, receipt.matches(version) else { return }
            perform(.withdraw(.init(submissionId: receipt.submissionId, requestId: UUID())))
        } else {
            perform(version.submit(requestId: UUID()))
        }
    }

    private func perform(_ mutation: StudioRemoteRoute? = nil) {
        guard operation == nil, api.current else { return }
        checked = false
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let target: StudioReviewVersion
                if let version {
                    target = version
                } else {
                    switch selection {
                    case .draft(let index, let project, let number):
                        let copy: StudioVaultIndex.Copy = try await api.send(.vault(.read(index.vaultId, project.id, number)))
                        guard api.current, !Task.isCancelled else { return }
                        target = try StudioReviewVersion(index: index, project: project, version: number, copy: copy)
                    case .historical(let item):
                        target = StudioReviewVersion(history: item)
                        receipt = item.receipt
                    }
                    version = target
                }
                if let mutation {
                    retry = mutation
                    let result: StudioReviewReceipt = try await api.send(mutation)
                    guard api.current, !Task.isCancelled else { return }
                    guard result.matches(target, previous: receipt) else { throw APIError.malformedResponse }
                    if case .withdraw(let input) = mutation {
                        guard input.submissionId == result.submissionId, result.status == .withdrawn
                        else { throw APIError.malformedResponse }
                    }
                    receipt = result
                    retry = nil
                }
                // Never show the mutation receipt as final. Read the server's current decision.
                do {
                    let latest: StudioReviewReceipt = try await api.send(target.statusRoute)
                    guard api.current, !Task.isCancelled else { return }
                    guard latest.matches(target, previous: receipt) else { throw APIError.malformedResponse }
                    receipt = latest
                } catch APIError.businessCode(404) where receipt == nil && mutation == nil {
                    // Only a successful vault read followed by a business 404 means unsubmitted.
                    guard api.current, !Task.isCancelled else { return }
                }
                retry = nil
                checked = true
            } catch {
                guard !Task.isCancelled else { return }
                guard api.current else { clear(); dismiss(); return }
                switch error {
                case APIError.unauthorized: clear(); dismiss()
                case APIError.businessCode(403), APIError.httpStatus(403), APIError.businessCode(404), APIError.httpStatus(404):
                    retry = nil
                    version = nil
                    message = "此版本或审核入口不可用，请返回刷新云端列表。"
                case APIError.businessCode(409), APIError.httpStatus(409):
                    retry = nil
                    message = "状态已变化，请刷新审核状态后核对。"
                case APIError.businessCode(429), APIError.httpStatus(429):
                    message = "操作过于频繁，请稍后重试。"
                default:
                    message = retry == nil ? "未能核实审核状态，请刷新重试。" : "未能确认操作结果，可重试原请求或刷新状态。"
                }
            }
        }
    }
}

/// Approved copies outlive the temporary vault. This directory never takes an owner ID from the user.
@MainActor struct StudioReleaseLibrary: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    var reportsOnly = false
    @State private var retest: RetestTarget?
    @Environment(\.dismiss) private var dismiss
    @State private var items: [StudioReleasePage.Item] = []
    @State private var more = false
    @State private var operation: Task<Void, Never>?
    @State private var message = ""

    var body: some View {
        List {
            if api.current {
                Section("功能测试 · 待 UI 设计") {
                    if !reportsOnly {
                        Text("切换或回滚默认邀请码时，打开目标版本。仅限同一项目已上架的审核版本。")
                    }
                    Button("刷新本人已审版本") { load(next: false) }
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(message) }
                }
                Section("已通过审核，含原云稿已过期的版本") {
                    if items.isEmpty && operation == nil && message.isEmpty {
                        Text("暂无已审版本。")
                    }
                    ForEach(items) { item in
                        NavigationLink {
                            List {
                                if api.current {
                                    Text(verbatim: "《\(item.title)》· 第 \(item.version) 版")
                                    if reportsOnly {
                                        StudioJourneyRows(session: session, api: api, submissionId: item.submissionId,
                                                          digest: item.digest, loading: true, retest: $retest)
                                    } else {
                                        if let owner = session.account?.id, owner > 0 {
                                            NavigationLink("管理本版现场站点") {
                                                StudioReleaseSiteEntry(session: session, api: api, item: item, owner: owner)
                                                    .id(item.submissionId)
                                            }
                                            .accessibilityIdentifier("studio.release.sites")
                                        }
                                        StudioReleaseControls(submissionId: item.submissionId, digest: item.digest,
                                                              api: api, session: session, selectedVersion: item.version)
                                    }
                                }
                            }.cheinListSkin()
                            .navigationTitle(reportsOnly ? "TEST 本版数据" : "TEST 版本管理")
                            .sheet(item: $retest) { target in
                                StudioRetestEditor(session: session, api: api, target: target) { retest = nil }
                            }
                            .privacySensitive()
                        } label: {
                            Text(verbatim: "《\(item.title)》· 第 \(item.version) 版 · #\(item.id)")
                        }
                    }
                    if more { Button("加载下一页") { load(next: true) } }
                }
            }
        }.cheinListSkin()
        .navigationTitle(reportsOnly ? "TEST 工作室数据" : "TEST 我的已审版本")
        .disabled(operation != nil)
        .privacySensitive()
        .onAppear { if items.isEmpty { load(next: false) } }
        .onChange(of: api.current) { _, current in
            if !current { operation?.cancel(); retest = nil; items = []; more = false; dismiss() }
        }
        .onDisappear { operation?.cancel(); operation = nil }
    }

    private func load(next: Bool) {
        guard api.current, operation == nil, !next || more else { return }
        let previous = next ? items : []
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                let page: StudioReleasePage = try await api.send(.releaseMine(before: previous.last?.id))
                guard api.current, !Task.isCancelled else { return }
                guard page.valid(after: previous) else { throw APIError.malformedResponse }
                items = previous + page.items
                more = page.hasMore
                if items.isEmpty { message = "暂无通过审核的版本。" }
            } catch {
                guard api.current, !Task.isCancelled else { return }
                items = []
                more = false
                message = "未能读取本人已审版本，请稍后刷新。"
            }
        }
    }
}

/// A reviewed version is not listed until the author explicitly opts in and the server confirms.
@MainActor private struct StudioJourneyRows: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let submissionId: UUID
    let digest: String
    @State var loading = false
    @State private var weeks: [StudioJourney.Week]?
    @State private var selected = 0
    @State private var failed = false
    @State private var reconciling = false
    @Binding var retest: RetestTarget?

    var body: some View {
        rows.onChange(of: api.current) { _, active in
            if !active { weeks = nil; loading = false; failed = false; reconciling = false; selected = 0 }
        }
    }

    @ViewBuilder private var rows: some View {
        if api.current {
            Button("读取各场通过情况") { loading = true }
                .disabled(loading)
                .accessibilityIdentifier("studio.release.journey")
                .task(id: loading) {
                    guard loading else { return }
                    failed = false
                    reconciling = false
                    weeks = nil
                    defer { loading = false }
                    do {
                        let result: StudioJourney = try await api.send(.journey(submissionId))
                        guard api.current, !Task.isCancelled else { return }
                        guard result.matches(submissionId, digest), let reports = result.weeks else {
                            throw APIError.malformedResponse
                        }
                        weeks = reports
                    } catch APIError.businessCode(409) {
                        if api.current && !Task.isCancelled { reconciling = true }
                    } catch {
                        if api.current && !Task.isCancelled { failed = true }
                    }
                }
            if failed { Text("未能读取本版场景统计。") }
            if reconciling { Text("该版本仍在核对场次，请稍后重新读取。") }
            if let weeks, weeks.indices.contains(selected) {
                let week = weeks[selected]
                StudioWeekPicker(dates: weeks.map(\.weekStart), selected: $selected)
                LabeledContent("本版开局房间", value: week.rooms.label)
                LabeledContent("完成比例", value: week.completion.label)
                ForEach(week.stages, id: \.scene) { row in
                    DisclosureGroup {
                        if let wrong = row.wrong, let slow = row.slow, let exit = row.reportedExit,
                           let deep = row.reportedDeepHint {
                            LabeledContent("服务端 · 曾答错", value: wrong.label)
                            LabeledContent("服务端 · 用时至少两分钟", value: slow.label)
                            LabeledContent("自报 · 离开页面意愿", value: exit.label)
                            LabeledContent("自报 · 二级提示", value: deep.label)
                        } else { Text("该周未采集分场明细。") }
                        Button("本版第 \(row.scene) 场复测计划") {
                            retest = RetestTarget(scope: .release(submissionId, digest, row.scene),
                                                  title: "已审版 · 第 \(row.scene) 场")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("studio.retest.scene.\(row.scene)")
                    } label: {
                        LabeledContent("第 \(row.scene) 场通过比例", value: row.pass.label)
                    }
                }
                DisclosureGroup("这些比例怎样计算") {
                    Text("按房间开局周统计。同局多人和重试只计一次，另开房间另计。")
                    Text("完成比例 = 完成全稿的房间 ÷ 本版开局房间")
                    Text("分场通过 = 通过该场的房间 ÷ 进入该场的房间")
                    Text("曾答错 = 有错答的房间 ÷ 有判题记录的房间")
                    Text("用时至少两分钟 = 用时满两分钟的房间 ÷ 有效计时且通过的房间。计时包含暂停，超过两小时不计。")
                    Text("离开意愿 = 报告想离开的房间 ÷ 报告过离开意愿或提示的房间。想离开不等于整队退出。")
                    Text("二级提示 = 报告过二级提示的房间 ÷ 报告过任一级提示的房间")
                    Text("分支未触发或报告太少时会显示“待积累”。缺少报告不算零次。")
                }
                .font(.callout)
                .accessibilityIdentifier("studio.journey.formulas")
            }
        }
    }
}

@MainActor private struct StudioReleaseControls: View {
    let submissionId: UUID
    let digest: String
    let api: StudioRemoteAPI
    @ObservedObject var session: AppSession
    let selectedVersion: Int
    @State private var pointer: StudioReleasePointer?
    @State private var verified = false
    @State private var reason = ""
    @State private var confirmDefault = false
    @State private var retryDefault: StudioReleasePointer.Change?
    @State private var retest: RetestTarget?
    @State private var info: StudioReleaseInfo?
    @State private var confirming = false
    @State private var message = ""
    @State private var operation: Task<Void, Never>?

    var body: some View {
        Section("TEST 分享发布 · 功能测试（待 UI）") {
            if api.current {
                if operation != nil { ProgressView() }
                if !message.isEmpty { Text(message) }
                Button("刷新发布状态") { refresh() }
                    .accessibilityIdentifier("studio.release.refresh")
                if let retryDefault {
                    Button("重试已确认的默认版本变更") { refresh(setting: retryDefault) }
                        .accessibilityIdentifier("studio.release.default.retry")
                }
                if let info {
                    Text(info.listed ? "已发布给持邀请码的 TEST 队长" : "当前未上架")
                    StudioJourneyRows(session: session, api: api, submissionId: submissionId, digest: digest,
                                      retest: $retest)
                    NavigationLink("本版独立评审与盲测") {
                        StudioTrialPanel(session: session, api: api, info: info)
                    }.accessibilityIdentifier("studio.trial.result")
                    if verified {
                        NavigationLink("个人公开发布与复审") {
                            StudioPublicPanel(session: session, api: api, info: info)
                        }.accessibilityIdentifier("studio.public.author")
                    }
                    if info.listed {
                        Button("复制本版邀请码") { refresh(copyCode: true) }
                            .accessibilityIdentifier("studio.release.copy")
                    }
                    Button(info.listed ? "从 TEST 下架" : "发布给受邀 TEST 队长",
                           role: info.listed ? .destructive : nil) { confirming = true }
                        .accessibilityIdentifier("studio.release.listing")
                    if verified, let pointer, retryDefault == nil { defaultActions(pointer, info: info) }
                    else if operation == nil {
                        Text("默认版本尚未核实，请刷新后再操作。")
                    }
                }
            }
        }
        .disabled(operation != nil)
        .sheet(item: $retest) { target in
            StudioRetestEditor(session: session, api: api, target: target) {
                retest = nil
                refresh()
            }
        }
        .alert(info?.listed == true ? "停止本版新开局？" : "发布这个 TEST 版本？",
               isPresented: $confirming, presenting: info) { previous in
            Button(previous.listed ? "确认下架" : "确认发布", role: previous.listed ? .destructive : nil) {
                refresh(change: previous)
            }
            Button("取消", role: .cancel) {}
        } message: { previous in
            Text(previous.listed
                 ? "下架后不能使用邀请码新开局，已经开始的队伍可以继续。"
                 : "持有邀请码的 TEST 队长将能邀请自己的队员试玩本版。请只把邀请码交给受邀队长。不会发布到正式目录。")
        }
        .alert(defaultTitle, isPresented: $confirmDefault, presenting: pointer) { previous in
            Button("确认变更") {
                guard previous == pointer, verified, info?.listed == true, previous.submissionId != submissionId else { return }
                refresh(setting: .init(submissionId: submissionId, expectedRevision: previous.revision,
                                       requestId: UUID(), reason: cleanedReason))
            }
            Button("取消", role: .cancel) {}
        } message: { _ in
            Text("项目默认邀请码将用于第 \(selectedVersion) 版的新开局。已开始的队伍和单版本邀请码不受影响。")
        }
        .onAppear { refresh() }
        .onChange(of: api.current) { _, current in if !current { clear() } }
        .onDisappear {
            if !api.current { clear() }
            else {
                operation?.cancel()
                operation = nil
                confirming = false
                confirmDefault = false
                reason = ""
            }
        }
    }

    private var cleanedReason: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var defaultTitle: String {
        (pointer?.version ?? 0) > selectedVersion
            ? "将项目默认码回滚至第 \(selectedVersion) 版"
            : "将第 \(selectedVersion) 版设为项目默认"
    }

    @ViewBuilder private func defaultActions(_ pointer: StudioReleasePointer, info: StudioReleaseInfo) -> some View {
        if pointer.revision == 0 {
            Text("此项目尚未指定默认版本")
        } else {
            Text("项目默认 · 第 \(pointer.version) 版 · 修订 \(pointer.revision)")
            Text(verbatim: "变更原因 · \(pointer.reason)")
            if !pointer.listed { Text("默认版本已下架，默认码暂停新开局。") }
        }
        if pointer.submissionId == submissionId {
            if info.listed && pointer.listed {
                Button("复制项目默认邀请码") { refresh(copyDefault: true) }
                    .accessibilityIdentifier("studio.release.default.copy")
                Text("默认码随作者切换版本，本版码始终指向第 \(selectedVersion) 版。")
            }
        } else if info.listed {
            TextField("变更原因（1–200 字，不填联系方式或链接）", text: $reason, axis: .vertical)
                .accessibilityIdentifier("studio.release.default.reason")
            Button(defaultTitle) { confirmDefault = true }
                .disabled(!StudioReleasePointer.validReason(cleanedReason))
                .accessibilityIdentifier("studio.release.default.set")
        }
    }

    private func clear() {
        operation?.cancel()
        operation = nil
        confirming = false
        confirmDefault = false
        retest = nil
        pointer = nil
        verified = false
        retryDefault = nil
        reason = ""
        info = nil
        message = ""
    }

    private func refresh(change: StudioReleaseInfo? = nil, copyCode: Bool = false,
                         setting: StudioReleasePointer.Change? = nil, copyDefault: Bool = false) {
        guard api.current, operation == nil, change == nil || change == info else { return }
        let previous = info
        let priorDefault = pointer
        verified = false
        info = nil
        message = ""
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            do {
                if let setting {
                    guard let priorDefault, setting.valid, setting.submissionId == submissionId,
                          setting.expectedRevision == priorDefault.revision,
                          priorDefault.submissionId != submissionId else { throw APIError.invalidRequest }
                    retryDefault = setting
                    let ack: StudioReleasePointer = try await api.send(.setDefault(setting))
                    guard api.current, !Task.isCancelled else { return }
                    // A duplicate request may return a later switch (or a recently delisted version).
                    guard ack.follows(priorDefault), ack.revision > setting.expectedRevision
                    else { throw APIError.malformedResponse }
                    pointer = ack
                    retryDefault = nil
                }
                var minimum = previous
                if let change {
                    let result: StudioReleaseInfo = try await api.send(.listing(submissionId, change.revision, !change.listed))
                    guard api.current, !Task.isCancelled else { return }
                    guard result.matches(id: submissionId, digest: digest, after: change), result.listed != change.listed
                    else { throw APIError.malformedResponse }
                    minimum = result
                }
                let fresh: StudioReleaseInfo = try await api.send(.releaseInfo(submissionId))
                guard api.current, !Task.isCancelled else { return }
                guard fresh.matches(id: submissionId, digest: digest, after: minimum)
                else { throw APIError.malformedResponse }
                info = fresh
                if copyCode, fresh.listed {
                    LocalPasteboard.copy(StudioReleaseInvitation.fixed(submissionId).code)
                    message = "已复制本版邀请码，本机剪贴板保留两分钟。"
                } else if copyCode {
                    message = "当前已下架，未复制邀请码。"
                } else if let change, change.listed == fresh.listed {
                    message = "另一台设备已更新发布状态，请核对当前结果。"
                }
                let latest: StudioReleasePointer = try await api.send(.releaseDefault(submissionId))
                guard api.current, !Task.isCancelled else { return }
                guard latest.follows(pointer), latest.submissionId != submissionId ||
                    (latest.version == selectedVersion && latest.listed == fresh.listed)
                else { throw APIError.malformedResponse }
                pointer = latest
                verified = true
                if let retryDefault, latest.revision > retryDefault.expectedRevision { self.retryDefault = nil }
                if copyDefault {
                    guard let code = latest.inviteId, latest == priorDefault, latest.listed,
                          latest.submissionId == submissionId else {
                        message = "默认版本已变化，请核对后重新复制。"
                        return
                    }
                    LocalPasteboard.copy(StudioReleaseInvitation.project(code).code)
                    message = "已复制项目默认邀请码，本机剪贴板保留两分钟。"
                } else if let setting, let priorDefault {
                    reason = ""
                    message = latest.confirms(setting, from: priorDefault, version: selectedVersion)
                        ? "已回读，默认邀请码指向第 \(selectedVersion) 版。"
                        : "默认版本或上架状态已有变化，请核对最新结果。"
                }
            } catch {
                guard api.current, !Task.isCancelled else { return }
                switch error {
                case APIError.businessCode(400), APIError.httpStatus(400):
                    retryDefault = nil
                    message = "请刷新后检查变更原因，勿填写个人信息、联系方式或链接。"
                case APIError.businessCode(409), APIError.httpStatus(409):
                    retryDefault = nil
                    message = "版本已变化，请刷新后重新确认。"
                case APIError.businessCode(403), APIError.businessCode(404), APIError.httpStatus(403), APIError.httpStatus(404):
                    retryDefault = nil
                    info = nil
                    pointer = nil
                    reason = ""
                    message = "当前版本不可用，请返回本人已审列表刷新。"
                case APIError.businessCode(429), APIError.httpStatus(429):
                    if message.isEmpty { message = "操作频繁，请稍后刷新或重试。" }
                default:
                    if message.isEmpty { message = "暂时无法核实发布结果，请刷新状态后再操作。" }
                }
            }
        }
    }
}
#endif
