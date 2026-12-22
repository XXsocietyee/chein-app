import SwiftUI
import CheinDesign
import UniformTypeIdentifiers

private typealias StudioReview = (UUID, Int, UUID?) -> AnyView

private struct StudioPlay: Identifiable {
    let id = UUID()
    let projectID: UUID
    let version: Int?
    let story: StudioStory
    let initial: StudioRun
}

/// Device library. TEST transfers use separate explicit actions and never publish a topic.
@MainActor struct LocalStoryStudioView: View {
    private struct ReviewTarget: Hashable {
        let project: UUID
        let version: Int
    }
    private let review: StudioReview?
    #if DEBUG
    @Environment(\.studioRemotePreview) private var remotePreview
    @Environment(\.studioVault) private var vaultAPI
    @State private var vaultVisit: StudioVaultVisit?
    @State private var remoteEdition: StudioProject.Edition?
    #endif
    private let file = StudioArchive.localFile
    @Environment(\.dismiss) private var dismiss
    @State private var library = StudioArchive()
    @State private var loaded = false
    @State private var unreadable = false
    @State private var creatingWithIdea = false
    @State private var suggestedDraft: StudioStory?
    @State private var importing = false
    @State private var importFailed = false
    @State private var editing: StudioProject?
    @State private var playing: StudioPlay?
    @State private var reviewing: ReviewTarget?
    @State private var deleting: StudioProject?
    @State private var restoring: StudioProject?
    @State private var failed = false

    init() { review = nil }
    init<Review: View>(@ViewBuilder review: @escaping (UUID, Int, UUID?) -> Review) {
        self.review = { AnyView(review($0, $1, $2)) }
    }

    var body: some View {
        NavigationStack {
            List {
                if unreadable {
                    Text("本机草稿暂时无法读取，原文件已保留。请解锁设备后重新打开。")
                } else if loaded {
                    Section("功能测试 · 待 UI 设计") {
                        #if DEBUG
                        if let vaultAPI, vaultAPI.current {
                            Button("TEST 我的云端版本") { vaultVisit = StudioVaultVisit(api: vaultAPI) }
                                .accessibilityIdentifier("studio.vault.open")
                            NavigationLink("TEST 创作格式核对") {
                                StudioSchemaView(session: vaultAPI.session, api: vaultAPI)
                                    .id(vaultAPI.revision)
                            }
                            .accessibilityIdentifier("studio.schema.open")
                            NavigationLink("TEST 我的主题数据") {
                                StudioPublisherView(session: vaultAPI.session, api: vaultAPI)
                                    .id(vaultAPI.revision)
                            }
                            .accessibilityIdentifier("studio.publisher.open")
                            NavigationLink("TEST 我的通关凭证") {
                                StudioCompletionCards(session: vaultAPI.session, api: vaultAPI)
                                    .id(vaultAPI.revision)
                            }
                            .accessibilityIdentifier("studio.cards.open")
                            NavigationLink("TEST 我的地点挑战") {
                                StudioSeasonHistory(session: vaultAPI.session, api: vaultAPI)
                                    .id(vaultAPI.revision)
                            }
                            .accessibilityIdentifier("studio.season.history")
                            NavigationLink("TEST 我的作品举报") {
                                StudioReleaseReportHistory(session: vaultAPI.session, api: vaultAPI)
                                    .id(vaultAPI.revision)
                            }
                            .accessibilityIdentifier("studio.editionReport.history")
                        }
                        #endif
                        Button("从一句想法生成草稿") { creatingWithIdea = true }
                            .accessibilityIdentifier("studio.idea")
                        Button("导入 JSON 草稿") { importing = true }.accessibilityIdentifier("studio.import")
                        ForEach(Array(StudioStory.examples.enumerated()), id: \.offset) { index, example in
                            Button(example.title) { importDraft(example) }
                                .accessibilityIdentifier("studio.example.\(index)")
                        }
                    }
                    Section {
                        Button("渡口的蓝信封 · 纸笺") { editing = StudioProject(draft: .ferry()) }
                            .accessibilityIdentifier("studio.ferry")
                        Button("温室断讯 · 霓虹") { editing = StudioProject(draft: .greenhouse()) }
                            .accessibilityIdentifier("studio.greenhouse")
                    } header: { Text("用模板新建") }
                    footer: { Text("仅供本机试玩，不会发布。能使用这台设备的人可以打开草稿。") }
                    if library.isolatedCount > 0 {
                        Section("已隔离的本机旧稿") {
                            Text("部分旧稿包含音视频私有引用。原稿和书签仍在本机，另存时只保留玩法结构和来源。")
                            ForEach(0..<library.isolatedCount, id: \.self) { index in
                                Button("另存第 \(index + 1) 份旧稿的空结构") {
                                    guard let copy = try? library.isolatedStructure(at: index), store(copy)
                                    else { failed = true; return }
                                    editing = copy
                                }
                            }
                        }
                    }
                    ForEach(library.projects) { project in
                        projectSection(project)
                    }
                }
            }.cheinListSkin()
            .accessibilityIdentifier("studio.list")
            .navigationDestination(item: $reviewing) { target in
                if let review {
                    ScrollView { review(target.project, target.version, nil).padding() }
                }
            }
            .navigationTitle("本机创作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("关闭") { dismiss() }.accessibilityIdentifier("studio.close") }
        }
        #if DEBUG
        .sheet(item: $remoteEdition) { edition in
            if let remotePreview { remotePreview(edition.story) }
        }
        .sheet(item: $vaultVisit) { visit in
            StudioVaultView(session: visit.api.session, api: visit.api, store: store)
        }
        .onChange(of: vaultAPI?.revision) { _, _ in
            remoteEdition = nil
            vaultVisit = nil
        }
        #endif
        .task {
            do { library = try StudioArchive.read(from: file); loaded = true }
            catch { unreadable = true }
        }
        .sheet(isPresented: $creatingWithIdea, onDismiss: {
            if let suggestedDraft { editing = StudioProject(draft: suggestedDraft) }
            suggestedDraft = nil
        }) {
            StudioIdeaStudio { story in
                suggestedDraft = story
                creatingWithIdea = false
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                importDraft(try StudioStory.readFile(url))
            } catch { importFailed = true }
        }
        .alert("文件无法导入，请核对主题格式、场景与分支。", isPresented: $importFailed) {}
        .sheet(item: $editing) { project in
            StudioEditor(project: project, references: library.frozenEditions) { updated in store(updated) }
        }
        .fullScreenCover(item: $playing) { play in
            StudioPlayer(play: play, review: review) { run in
                guard let version = play.version,
                      var project = library.projects.first(where: { $0.id == play.projectID }),
                      (try? project.bookmark(run, version: version)) != nil else { return false }
                return store(project)
            }
        }
        .confirmationDialog("清除全部本机版本和书签？", isPresented: pending($deleting), presenting: deleting) { project in
            Button("删除主题", role: .destructive) {
                var updated = library
                updated.projects.removeAll { $0.id == project.id }
                failed = !write(updated)
            }
        }
        .confirmationDialog("恢复此版本并替换当前草稿？已有试玩版本和各自的书签都会保留。",
                            isPresented: pending($restoring), presenting: restoring) { project in
            Button("恢复为当前版") { failed = !store(project) }.accessibilityIdentifier("studio.restore.confirm")
        }
        .alert("保存失败，原文件已保留。", isPresented: $failed) {}
    }

    @ViewBuilder private func projectSection(_ project: StudioProject) -> some View {
        Section {
            if let credit = project.adaptation?.source {
                LabeledContent("改编来源", value: credit.label)
            }
            Button("编辑草稿") { editing = project }.accessibilityIdentifier("studio.edit.\(project.id)")
            ForEach(project.editions.reversed()) { edition in
                let current = project.current == edition.id
                let repair = edition.story.kitPromptIssue
                let resume = edition.run != StudioRun() && edition.run.index < edition.story.scenes.count
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: "\(edition.story.title) · v\(edition.id)" + (current ? " · 当前" : ""))
                        .accessibilityIdentifier("studio.edition.\(edition.id).\(project.id)")
                    if let repair {
                        Text(verbatim: repair)
                        Text("请在草稿中修正后另存新版。旧版和书签会保留。").font(.footnote)
                    }
                    if edition.story != project.draft {
                        let delta = StudioRevisionDiff(old: edition.story, new: project.draft)
                        Text(verbatim: "草稿相对本版　新增 \(delta.added)　移除 \(delta.removed)　修改 \(delta.modified)　移动 \(delta.moved)"
                             + (delta.titleChanged ? "　标题已改" : "") + (delta.styleChanged ? "　风格已改" : ""))
                            .font(.footnote)
                            .accessibilityIdentifier("studio.diff.\(edition.id).\(project.id)")
                    }
                    HStack {
                        Button(resume ? "继续试玩" : "试玩") {
                            if edition.run.index == edition.story.scenes.count, let first = edition.story.scenes.first {
                                PlayReviewEvent.note(storyID: project.id, version: edition.id, sceneID: first.id, action: .replay)
                            }
                            playing = StudioPlay(projectID: project.id, version: edition.id, story: edition.story,
                                                 initial: resume ? edition.run : StudioRun())
                        }
                        .disabled(repair != nil)
                        .accessibilityIdentifier("studio.play.\(edition.id).\(project.id)")
                        if !current || edition.story != project.draft {
                            Button("恢复版本") {
                                var next = project
                                next.restore(edition.id)
                                restoring = next
                            }
                            .accessibilityIdentifier("studio.restore.\(edition.id).\(project.id)")
                        }
                    }
                    .buttonStyle(.borderless)
                    if review != nil {
                        // A NavigationLink inside this List cell would also intercept the edition's other actions.
                        Button("查看本版试玩记录") {
                            reviewing = ReviewTarget(project: project.id, version: edition.id)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("studio.review.\(edition.id).\(project.id)")
                    }
                    if project.adaptation == nil {
                        Button("只用玩法和路线新建主题") {
                            let fresh = StudioProject(draft: edition.story.emptyAdaptation())
                            guard store(fresh) else { failed = true; return }
                            editing = fresh
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("studio.adapt.\(edition.id).\(project.id)")
                        StudioExportButton(story: edition.story, version: edition.id)
                            .disabled(repair != nil)
                            .buttonStyle(.borderless)
                    }
                    #if DEBUG
                    if remotePreview != nil {
                        Button("TEST 预览") { remoteEdition = edition }
                            .disabled(repair != nil)
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("studio.test.\(edition.id).\(project.id)")
                    }
                    #endif
                }
            }
            Button("删除主题", role: .destructive) { deleting = project }
        } header: {
            Text(verbatim: project.draft.title.isEmpty ? "未命名草稿" : project.draft.title)
        }
    }

    private func pending(_ value: Binding<StudioProject?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }

    private func importDraft(_ story: StudioStory) {
        guard story.storedIssue == nil else { importFailed = true; return }
        var copy = story
        copy.reidentify()
        let project = StudioProject(draft: copy)
        guard store(project) else { failed = true; return }
        editing = project
    }

    private func store(_ project: StudioProject) -> Bool {
        var next = library
        if let i = next.projects.firstIndex(where: { $0.id == project.id }) {
            next.projects[i] = project
        } else {
            next.projects.insert(project, at: 0)
        }
        return write(next)
    }

    private func write(_ updated: StudioArchive) -> Bool {
        do {
            try updated.save(to: file)
            library = updated
            return true
        } catch { return false }
    }
}


/// Only story content crosses the export boundary. An explicit Save in Files chooses
/// the destination. The document never receives a project, revision, run or event log.
private struct StudioDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data
    init(story: StudioStory) throws { data = try story.encodedFile() }
    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor private struct StudioExportButton: View {
    let story: StudioStory
    let version: Int?
    @State private var document: StudioDocument?
    @State private var presenting = false
    @State private var failed = false

    var body: some View {
        Button("导出 JSON（含谜底）") {
            do {
                document = try StudioDocument(story: story)
                presenting = true
            } catch { failed = true }
        }
        .accessibilityIdentifier(version.map { "studio.export.\($0)" } ?? "studio.export")
        .fileExporter(isPresented: $presenting, document: document, contentType: .json,
                      defaultFilename: version.map { "story-v\($0)" } ?? "story-draft") { result in
            document = nil
            if case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled {
                failed = true
            }
        }
        .alert("未导出，请检查主题内容和存储空间。", isPresented: $failed) {}
    }
}

@MainActor private struct StudioEditor: View {
    let project: StudioProject
    let store: (StudioProject) -> Bool
    @State private var draft: StudioStory
    @Environment(\.dismiss) private var dismiss
    @State private var preview: StudioPlay?
    @State private var failed = false
    @State private var discarding = false

    let references: [StudioArchive.FrozenCopy]
    @State private var compareID = ""

    init(project: StudioProject, references: [StudioArchive.FrozenCopy], store: @escaping (StudioProject) -> Bool) {
        self.references = references
        self.project = project
        self.store = store
        _draft = State(initialValue: project.draft)
    }

    var body: some View {
        let issue = draft.issue
        let unfinished = draft.writingIssues
        NavigationStack {
            Form {
                Section("草稿") {
                    if let credit = project.adaptation?.source {
                        LabeledContent("改编来源", value: credit.label)
                    }
                    TextField("主题名", text: $draft.title).accessibilityIdentifier("studio.title.\(project.id)")
                    Picker("风格", selection: $draft.style) {
                        Text("纸笺").tag(StudioStory.Style.paper)
                        Text("霓虹").tag(StudioStory.Style.cyber)
                        Text("星尘").tag(StudioStory.Style.stardust)
                        Text("生存").tag(StudioStory.Style.survival)
                    }
                    #if DEBUG
                    if let next = unfinished.first {
                        NavigationLink(value: next.id) {
                            VStack(alignment: .leading) {
                                Text("继续填写第 \(next.number) 场")
                                Text(LocalizedStringKey(next.reason)).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("studio.nextUnfinished")
                    }
                    #endif
                }
                Section("场景") {
                    ForEach($draft.scenes) { $scene in
                        NavigationLink {
                            StudioSceneEditor(scene: $scene, previous: draft.scenes.prefix { $0.id != scene.id })
                        } label: {
                            VStack(alignment: .leading) {
                                Text(verbatim: scene.game.label + routeName(scene)).font(.headline)
                                Text(verbatim: scene.prompt).lineLimit(2).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { draft.scenes.remove(atOffsets: $0) }
                    .onMove { draft.scenes.move(fromOffsets: $0, toOffset: $1) }
                    Menu("添加游戏") {
                        ForEach(StudioStory.Game.allCases, id: \.self) { kind in
                            Button(kind.label) {
                                draft.scenes.append(.init(game: kind, prompt: "", payoff: ""))
                            }
                            .disabled(kind == .fork && forkCount >= StudioStory.maximumForks)
                        }
                    }
                }
                if !draft.scenes.isEmpty {
                    Section("路线排练") {
                        NavigationLink("剧情分支与负担检查") { StudioBranchMap(story: $draft) }
                            .accessibilityIdentifier("studio.route.graph")
                        NavigationLink("路线与实测") { StudioRouteSurvey(story: draft) }
                            .accessibilityIdentifier("studio.route.survey")
                        if !references.isEmpty {
                            Picker("对照已冻结的版本", selection: $compareID) {
                                Text("不对照").tag("")
                                ForEach(references) { item in
                                    Text(verbatim: "\(item.story.title) · v\(item.version)").tag(item.id)
                                }
                            }
                            .accessibilityIdentifier("studio.compare")
                            if let base = references.first(where: { $0.id == compareID }) {
                                let changes = draft.differentSteps(from: base.story)
                                Text(verbatim: changes.isEmpty ? "逐场玩法和路线一致" :
                                     "玩法或路线不同的场次　" + changes.map(String.init).joined(separator: "、"))
                                    .accessibilityIdentifier("studio.compare.result")
                            }
                        }
                        if !unfinished.isEmpty {
                            Text(verbatim: "待填写　" + unfinished.map { String($0.number) }.joined(separator: "、"))
                        }
                        if forkCount > 0 {
                            Text("每段从共同选择开始。路线一、二只看最近的选择，共同场景两路都会经过。")
                                .font(.footnote)
                        }
                        ForEach(StudioRehearsalPlan(story: draft).routes) { route in
                            DisclosureGroup {
                                Text(verbatim: route.numbers.map(String.init).joined(separator: " → "))
                                    .font(.subheadline).foregroundStyle(.secondary)
                                LabeledContent("合作", value: "\(route.cooperative.count) 场")
                                LabeledContent("可选实地观察", value: "\(route.fieldCandidates.count) 场")
                                LabeledContent("仅查档", value: "\(route.archiveOnly.count) 场")
                                LabeledContent("空间信标", value: "\(route.spatial.count) 场")
                            } label: {
                                Text(verbatim: "\(route.name) · \(route.numbers.count) 场").lineLimit(2)
                            }
                            .accessibilityIdentifier("studio.rehearsal.\(route.id.rawValue)")
                        }
                    }
                }
                Section {
                    if let issue { Text(verbatim: issue).foregroundStyle(.secondary) }
                    Button("预览草稿") {
                        preview = StudioPlay(projectID: project.id, version: nil, story: draft, initial: StudioRun())
                    }
                    .disabled(issue != nil).accessibilityIdentifier("studio.preview")
                    Button("保存为本机试玩版") { save(freeze: true) }
                        .disabled(issue != nil).accessibilityIdentifier("studio.freeze")
                    if project.adaptation == nil {
                        StudioExportButton(story: draft, version: nil).disabled(issue != nil)
                    }
                }
            }.cheinListSkin()
            #if DEBUG
            .navigationDestination(for: UUID.self) { id in
                if let scene = Binding($draft[editing: id]) {
                    StudioSceneEditor(scene: scene, previous: draft.scenes.prefix { $0.id != id })
                        .id(id)
                }
            }
            #endif
            .navigationTitle("编辑主题")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") {
                    if draft != project.draft { discarding = true } else { dismiss() }
                } }
                ToolbarItem(placement: .primaryAction) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("存草稿") { save(freeze: false) }.accessibilityIdentifier("studio.save")
                }
            }
        }
        .interactiveDismissDisabled(draft != project.draft)
        .fullScreenCover(item: $preview) { StudioPlayer(play: $0, review: nil, save: { _ in true }) }
        .confirmationDialog("放弃尚未保存的修改？", isPresented: $discarding, titleVisibility: .visible) {
            Button("放弃修改", role: .destructive) { dismiss() }
        }
        .alert("未保存。请检查设备空间，或缩短草稿后再试。", isPresented: $failed) {}
    }

    private var forkCount: Int { draft.scenes.filter { $0.game == .fork }.count }

    private func routeName(_ scene: StudioStory.Scene) -> String {
        let before = draft.scenes.prefix { $0.id != scene.id }.filter { $0.game == .fork }.count
        if scene.game == .fork { return " · 第 \(before + 1) 段起点" }
        let prefix = before == 0 ? "" : " · 第 \(before) 段"
        switch scene.route {
        case .both: return before == 0 ? "" : prefix + " · 共同"
        case .first: return prefix + " · 路线一"
        case .second: return prefix + " · 路线二"
        }
    }

    private func save(freeze: Bool) {
        var next = project
        next.draft = draft
        if freeze {
            do { try next.freeze() } catch { failed = true; return }
        }
        if store(next) { dismiss() } else { failed = true }
    }
}

@MainActor private struct StudioSceneEditor: View {
    @Binding var scene: StudioStory.Scene
    @Environment(\.dismiss) private var dismiss
    let previous: ArraySlice<StudioStory.Scene>
    @State private var editor = StudioSceneEditorState()
    @State private var removingEcho = false
    @State private var changingClip: StudioStory.Scene?
    #if DEBUG
    @Environment(\.studioVault) private var clipAPI
    #endif

    var body: some View {
        Form {
            Picker("游戏", selection: gameSelection) {
                ForEach(StudioStory.Game.allCases, id: \.self) { Text(verbatim: $0.label).tag($0) }
            }
            .pickerStyle(.menu)
            if scene.game == .fork {
                Text("共同选择 · 最多四段。下一次选择前，两条路线各需至少一场独有剧情。")
                if scene.route != .both {
                    Button("改为共同场景") { scene.route = .both }
                }
            } else {
                Picker("本段出现场合", selection: $scene.route) {
                    Text("共同").tag(StudioStory.Route.both)
                    Text("路线一").tag(StudioStory.Route.first)
                    Text("路线二").tag(StudioStory.Route.second)
                }
            }
            Section("剧情与任务") {
                TextField("玩家要做什么？", text: $scene.prompt, axis: .vertical).accessibilityIdentifier("studio.prompt")
                TextField("提示（可选）", text: $scene.hint, axis: .vertical)
            }
            if scene.game == .partners {
                Section("各自阅读，合起来解题") {
                    TextField("甲的线索", text: $scene.clueA, axis: .vertical)
                    TextField("乙的线索", text: $scene.clueB, axis: .vertical)
                }
            }
            if scene.game == .kit {
                StudioKitEditor(scene: $scene, working: $editor.working)
            } else if scene.game == .field {
                Picker("场景互动", selection: Binding(
                    get: { scene.items },
                    set: { changeInteraction(scene.replacingInteraction(with: .field, field: $0)) }
                )) {
                    if !StudioField.keys.contains(scene.items) { Text("请选择").tag(scene.items) }
                    ForEach(availableFields, id: \.self) { Text(verbatim: fieldLabel($0)).tag($0) }
                }
                if scene.usesClip {
                    #if DEBUG
                    if let api = clipAPI, api.current {
                        StudioClipPicker(current: { api.current },
                            fetch: { try await api.directory(.myClips) }, key: $scene.clueA)
                            .id(api.revision)
                    } else {
                        Text("仅登录 TEST 后可选取本人的已审音视频")
                    }
                    #else
                    Text("此版本仅显示等价文字")
                    #endif
                    TextField("无法播放时也能独立使用的文字线索", text: $scene.clueB, axis: .vertical)
                } else if scene.items == "site" {
                    TextField("城市和可搜索的地点", text: $scene.clueA, axis: .vertical)
                    Text("地名以“仅查档”或“虚构”开头时不提供导航。").font(.caption)
                    TextField("档案证据，最后一行写答案", text: $scene.clueB, axis: .vertical)
                    Text("最后一行示例「答案：3|三|三座」").font(.footnote)
                } else if scene.items == "director" {
                    TextField("人物线提示", text: $scene.clueA, axis: .vertical)
                    TextField("物证线提示", text: $scene.clueB, axis: .vertical)
                } else {
                    TextField("场景线索 A（选填）", text: $scene.clueA, axis: .vertical)
                    TextField("场景线索 B（选填）", text: $scene.clueB, axis: .vertical)
                }
            } else if scene.game != .shake {
                Section {
                    if scene.game == .fork && (scene.suggestsRoute || (scene.clueA.isEmpty && scene.clueB.isEmpty)) {
                        Toggle("按天气和时间推荐路线", isOn: Binding(
                            get: { scene.suggestsRoute },
                            set: { scene.clueA = $0 ? StudioStory.Scene.directedFork : "" }
                        )).toggleStyle(.chein)
                        if scene.suggestsRoute {
                            Text("第一行写短时人物线，第二行写室内物证线。玩家最后选择。")
                        }
                    }
                    TextField("填写内容", text: $scene.items, axis: .vertical).lineLimit(3...12)
                        .accessibilityIdentifier("studio.items")
                } header: { Text(verbatim: instruction) }
            }
            Section("完成后") {
                TextField("剧情回应", text: $scene.payoff, axis: .vertical)
                if let issue = scene.issue { Text(verbatim: issue).foregroundStyle(.secondary) }
            }
            echoEditor
        }.cheinListSkin()
        .navigationTitle("编辑场景")
        .navigationBarBackButtonHidden(editor.hasUnappliedChanges)
        .interactiveDismissDisabled(editor.hasUnappliedChanges)
        .confirmationDialog("切换会清除本场原有的线索设置", isPresented: Binding(
            get: { changingClip != nil }, set: { if !$0 { changingClip = nil } }
        ), titleVisibility: .visible, presenting: changingClip) { proposed in
            Button("确认切换", role: .destructive) { scene = proposed }
            Button("取消", role: .cancel) {}
        }
        .toolbar {
            if editor.hasUnappliedChanges {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        leave(.back)
                    } label: {
                        Label("返回", systemImage: "chevron.backward") // native-ok: unsaved-changes guard replaces the system back only while edits are pending (city-play port)
                            .labelStyle(.titleAndIcon)
                    }
                }
            }
        }
        .accessibilityAction(.escape) { leave(.back) }
        .alert(
            "放弃未应用的玩法修改？",
            isPresented: Binding(
                get: { editor.pendingExit != nil },
                set: { if !$0 { editor.cancelExit() } }
            ),
            presenting: editor.pendingExit
        ) { exit in
            Button(exit == .back ? "放弃并返回" : "放弃并切换", role: .destructive) {
                leave(exit, discarding: true)
            }
            Button("继续编辑", role: .cancel) {}
        } message: { _ in
            Text("如需保留填写内容，请继续编辑并点击“应用玩法设置”。")
        }
    }

    @ViewBuilder private var echoEditor: some View {
        let forks = previous.indices.filter { previous[$0].game == .fork && previous[$0].route == .both }
        let available = scene.game != .fork && scene.route == .both && !forks.isEmpty
        if available || scene.echo != nil {
            Section("回应之前的选择") {
                if available {
                    Menu("选择要回应的分支") {
                        ForEach(forks, id: \.self) { i in
                            Button {
                                let id = previous[i].id
                                if scene.echo == nil { scene.echo = .init(source: id, first: "", second: "") }
                                else { scene.echo?.source = id }
                            } label: {
                                Text("第 \(i + 1) 场 · \(String(previous[i].prompt.prefix(40)))")
                            }
                        }
                    }
                    .accessibilityIdentifier("studio.echo.source")
                }
                if let echo = Binding($scene.echo) {
                    if let i = forks.first(where: { previous[$0].id == echo.wrappedValue.source }) {
                        Text("第 \(i + 1) 场")
                        Text(verbatim: previous[i].items)
                    } else {
                        Text("请选择前面共同场景中的分支")
                    }
                    TextField("选第一项后的回应", text: echo.first)
                        .accessibilityIdentifier("studio.echo.first")
                    TextField("选第二项后的回应", text: echo.second)
                        .accessibilityIdentifier("studio.echo.second")
                    Button("移除选择回应", role: .destructive) { removingEcho = true }
                        .confirmationDialog("移除这两段回应？", isPresented: $removingEcho, titleVisibility: .visible) {
                            Button("移除选择回应", role: .destructive) { scene.echo = nil }
                        }
                }
            }
        }
    }

    private var gameSelection: Binding<StudioStory.Game> {
        Binding(
            get: { scene.game },
            set: { leave(.game($0)) }
        )
    }

    private func leave(_ exit: StudioSceneEditorState.Exit, discarding: Bool = false) {
        guard editor.requestExit(exit, from: scene.game, discarding: discarding) else { return }
        switch exit {
        case .back:
            dismiss()
        case .game(let game):
            changeInteraction(scene.replacingInteraction(with: game))
        }
    }

    private func changeInteraction(_ proposed: StudioStory.Scene) {
        if proposed.usesClip != scene.usesClip && (!scene.clueA.isEmpty || !scene.clueB.isEmpty) {
            changingClip = proposed
        } else {
            scene = proposed
        }
    }

    private var availableFields: [String] {
        #if DEBUG
        if clipAPI?.current == true { return StudioField.keys }
        #endif
        return StudioField.keys.filter { $0 != "clip" || scene.usesClip }
    }

    private func fieldLabel(_ key: String) -> String {
        ["beacon": "空间信标", "dial": "旋钮调频", "walk": "行走观察", "filter": "滤波调试",
         "tape": "录像线索", "clip": "本人已审音视频", "duet": "双人联机", "site": "地点证据", "director": "意图与天气",
         "sound": "17 秒声音"][key] ?? key
    }

    private var instruction: String {
        switch scene.game {
        case .fork: return "每行一个选择，按顺序对应路线一和路线二"
        case .order: return "按正确顺序填写，每行一项"
        case .find: return "第一行是目标，其余是干扰物，每行一项"
        case .scratch: return "刮开后看到的内容"
        default: return "第一行是正确答案，其余是干扰项，每行一项"
        }
    }
}

@MainActor private struct StudioPlayer: View {
    let play: StudioPlay
    let review: StudioReview?
    let save: (StudioRun) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var run: StudioRun
    #if DEBUG
    @State private var directorMemory: StudioDirector.Memory?
    #endif
    @State private var failed = false
    @State private var reviewing = false

    init(play: StudioPlay, review: StudioReview?, save: @escaping (StudioRun) -> Bool) {
        self.play = play
        self.review = review
        self.save = save
        _run = State(initialValue: play.initial)
    }

    private var look: CYThemeLook { play.story.style.studioLook }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(verbatim: play.story.title).font(.title.bold()).cyLookTitle()
                        .accessibilityIdentifier("studio.play.title")
                    if play.story.scenes.indices.contains(run.index) {
                        let scene = play.story.scenes[run.index]
                        Text(verbatim: scene.prompt).font(.body).cyLookCard()
                            .accessibilityIdentifier("studio.play.prompt")
                        if run.solved {
                            if scene.game == .scratch { Text(verbatim: scene.items).font(.headline) }
                            Text(verbatim: scene.payoff).font(.headline)
                            if let echo = run.echoText(in: play.story) {
                                Text(verbatim: echo).font(.headline).accessibilityIdentifier("studio.echo.feedback")
                            }
                            if let extra = run.consequence, !extra.isEmpty { Text(verbatim: extra).font(.headline) }
                            Button("继续") { advance(scene) }
                                .buttonStyle(CYLookButtonStyle(kind: .primary)).accessibilityIdentifier("studio.next")
                        } else {
                            StudioInteraction(scene: scene, board: run.kit, hint: {
                                if let version = play.version {
                                    PlayReviewEvent.note(storyID: play.projectID, version: version, sceneID: scene.id, action: .hint)
                                }
                            }, respond: { answer in submit(answer, scene: scene) })
                            .id(scene.id)
                            #if DEBUG
                            .environment(\.studioDirector, StudioDirector.Visit(
                                scope: .init(room: play.id, slot: nil), scene: run.index + 1,
                                confirmed: run.routeHistory.last, memory: $directorMemory
                            ))
                            #endif
                        }
                        if let version = play.version, let review {
                            Button("本场评测") { reviewing = true }
                                .sheet(isPresented: $reviewing) { review(play.projectID, version, scene.id) }
                        }
                    } else {
                        Text("故事结束").font(.headline).accessibilityIdentifier("studio.finished")
                        if let recap = run.recap(in: play.story) {
                            StudioRecapView(recap: recap, remote: false)
                        }
                        Button("完成") { dismiss() }
                    }
                }
                .frame(maxWidth: 620, alignment: .leading)
                .padding(22)
            }
            #if DEBUG
            .safeAreaInset(edge: .bottom, alignment: .trailing) {
                let current = play.story.scenes.indices.contains(run.index) ? play.story.scenes[run.index] : nil
                StudioPerformanceMeter(scene: StudioPerformanceMeter.label(game: current?.game.rawValue, field: current?.items))
            }
            #endif
            .background(look.colors.bg.swiftUIColor)
            .cyThemeLook(look)
            .navigationTitle(play.version.map { "本机试玩 · v\($0)" } ?? "草稿预览")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("关闭") {
                    if let version = play.version, play.story.scenes.indices.contains(run.index) {
                        PlayReviewEvent.note(storyID: play.projectID, version: version,
                                             sceneID: play.story.scenes[run.index].id, action: .exit)
                    }
                    dismiss()
                }.accessibilityIdentifier("studio.play.close")
            }
            .onChange(of: run.index, initial: true) { _, index in
                var next = run
                next.prepareKit(in: play.story)
                if next != run {
                    guard save(next) else { failed = true; return }
                    run = next
                }
                guard let version = play.version, play.story.scenes.indices.contains(index) else { return }
                PlayReviewEvent.note(storyID: play.projectID, version: version,
                                     sceneID: play.story.scenes[index].id, action: .visit)
            }
            .alert("保存书签失败，原进度已保留。", isPresented: $failed) {}
        }
    }

    private func submit(_ answer: StudioRun.Answer, scene: StudioStory.Scene) -> Bool {
        guard !run.solved, play.story.scenes.indices.contains(run.index),
              play.story.scenes[run.index].id == scene.id else { return false }
        var next = run
        let success = next.submit(answer, for: scene.id, in: play.story)
        if success {
            guard save(next) else { failed = true; return false }
            run = next
        }
        if let version = play.version {
            PlayReviewEvent.note(storyID: play.projectID, version: version,
                                 sceneID: scene.id, action: success ? .solve : .wrong)
        }
        return success
    }

    private func advance(_ scene: StudioStory.Scene) {
        var next = run
        next.advance(from: scene.id, in: play.story)
        next.prepareKit(in: play.story)
        guard next != run else { return }
        guard save(next) else { failed = true; return }
        run = next
        if let version = play.version, next.index == play.story.scenes.count {
            PlayReviewEvent.note(storyID: play.projectID, version: version, sceneID: scene.id, action: .finish)
        }
    }
}

struct StudioRecapView: View {
    let recap: StudioRecap
    let remote: Bool

    var body: some View {
        if recap.valid {
            VStack(alignment: .leading, spacing: 10) {
                if remote {
                    Text("本队回顾").font(.headline)
                } else {
                    Text("本机独自试演回顾").font(.headline)
                }
                Text("走完 \(recap.stages) 场 · 分路 \(recap.decisions.count) 次 · 双席合作 \(recap.partners.count) 场")
                ForEach(recap.decisions, id: \.scene) { decision in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("第 \(decision.scene) 场").font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: decision.text)
                    }
                }
                if !recap.partners.isEmpty {
                    Text("双席合作场次").font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: recap.partners.map(String.init).joined(separator: "、"))
                }
                if remote {
                    ShareLink(item: recap.shareSummary) {
                        Label("分享无剧透统计", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("studio.recap.share")
                }
            }
            .privacySensitive()
            .accessibilityIdentifier("studio.recap")
        }
    }
}

@MainActor private struct StudioInteraction: View {
    let scene: StudioStory.Scene
    let board: StudioKitBoard?
    let hint: () -> Void
    let respond: (StudioRun.Answer) -> Bool
    @State private var sequence: [String] = []
    @State private var pulses = 0
    @State private var reading: Int?
    @State private var read: Set<Int> = []
    @State private var options: [String]
    @State private var wrong = false
    @State private var showingHint = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(scene: StudioStory.Scene, board: StudioKitBoard?, hint: @escaping () -> Void, respond: @escaping (StudioRun.Answer) -> Bool) {
        self.scene = scene
        self.board = board
        self.hint = hint
        self.respond = respond
        let values = scene.choices
        var choices = scene.game == .find ? scene.findBoard : values
        if scene.game != .fork && scene.game != .find { choices.shuffle() }
        if scene.game == .order && choices == values, !choices.isEmpty { choices.append(choices.removeFirst()) }
        _options = State(initialValue: choices)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch scene.game {
            case .kit:
                if let board {
                    StudioKitPlayer(board: board) { submit(.kit(board.challengeId, $0)) }.id(board.challengeId)
                } else {
                    Text("未能打开本场互动，请重试。")
                }
            case .field:
                StudioFieldView(scene: scene) { _ in submit(.field) }
            case .scratch:
                CYScratchCard(coverLabel: "线索", onReveal: { _ in submit(.reveal) }) {
                    Text(verbatim: scene.items).font(.headline)
                }
                if reduced { Button("已读线索") { submit(.reveal) }.accessibilityIdentifier("studio.scratch.read") }
            case .shake:
                Button("点按或轻摇  \(pulses) / 3") { pulse() }
                    .buttonStyle(CYLookButtonStyle(kind: .primary))
                    .cyOnShake(enabled: !reduced) { pulse() }
            case .partners:
                partners
            case .order:
                if !sequence.isEmpty {
                    Text(verbatim: sequence.joined(separator: " → "))
                    Button("重排") { sequence = []; wrong = false }
                }
                ForEach(options, id: \.self) { item in
                    Button(item) {
                        sequence.append(item)
                        if sequence.count == options.count {
                            submit(.order(sequence))
                            sequence = []
                        }
                    }
                    .buttonStyle(.cheinSecondary)
                    .disabled(sequence.contains(item))
                }
            case .find:
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                    ForEach(options.indices, id: \.self) { index in
                        Button { submit(.pick(options[index])) } label: {
                            Text(verbatim: options[index]).frame(maxWidth: .infinity, minHeight: 58)
                        }.buttonStyle(.cheinSecondary)
                    }
                }
            case .quiz, .fork:
                if scene.suggestsRoute, options.count == 2 {
                    StudioDirectionView(person: options[0], evidence: options[1], recommending: true)
                }
                answers
            }
            if wrong { Text("再对照一下线索，换个答案试试。").font(.callout) }
            if !scene.hint.isEmpty {
                if showingHint { Text(verbatim: scene.hint) }
                else { Button("提示") { hint(); showingHint = true } }
            }
        }
    }

    @ViewBuilder private var partners: some View {
        if let reading {
            Text(verbatim: reading == 1 ? scene.clueA : scene.clueB).cyLookCard()
            Button("收起并交给搭档") { read.insert(reading); self.reading = nil }
        } else {
            ForEach([1, 2], id: \.self) { person in
                Button { reading = person } label: {
                    Label(person == 1 ? "甲的线索" : "乙的线索", systemImage: read.contains(person) ? "checkmark.circle" : "envelope")
                }
            }
            if read.count == 2 { answers }
        }
    }

    private var answers: some View {
        ForEach(options, id: \.self) { option in
            Button(option) {
                submit(scene.game == .partners ? .partners(option, read: read) : .pick(option))
            }
            .buttonStyle(.cheinSecondary)
        }
    }

    private func pulse() {
        pulses += 1
        if pulses == 3 { submit(.pulses(pulses)); pulses = 0 }
    }

    private func submit(_ answer: StudioRun.Answer) { wrong = !respond(answer) }
}
