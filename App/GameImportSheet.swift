import PhotosUI
import RealityKit
import SceneKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Native import sheet for owner decisions #50 and #51.
/// Link, package and AR model each stay in this one sheet. Files uses `fileImporter`; a cover uses `PhotosPicker`.
@MainActor struct GameImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.externalGameSession) private var session
    let store: ExternalGameStore
    let review: ExternalGameReviewModel
    var onPackage: (Data, URL) -> Void

    @State private var pane = Pane.link
    @State private var kind: ExternalGameKind = .webglLink
    @State private var link = ""
    @State private var name = ""
    @State private var allowedHosts = ExternalGameLinkPolicy.defaultAllowedHosts
    @State private var linkIssue: String?
    @State private var previewLink: URL?
    @State private var pickingPackage = false
    @State private var pickingModel = false
    @State private var coverItem: PhotosPickerItem?
    @State private var coverImage: Image?
    @State private var htmlPackage: ExternalGameHtmlPackage?
    @State private var packageRoot: URL?
    @State private var packageEntry: URL?
    @State private var previewPackage = false
    @State private var packageMessage: String?
    @State private var modelBusy = false
    @State private var modelMessage: String?
    @State private var prepared: ArModelPreviewSupport.Prepared?
    @State private var previewModel = false
    @State private var publishing = false
    @State private var lastImportID: String?

    private enum Pane: String, CaseIterable, Identifiable {
        case link, pack, model
        var id: String { rawValue }
        var title: String {
            switch self {
            case .link: return W8Text.t("链接", "Link")
            case .pack: return W8Text.t("游戏包", "Package")
            case .model: return W8Text.t("AR 模型", "AR model")
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(W8Text.t("导入方式", "Import method"), selection: $pane) {
                        ForEach(Pane.allCases) { item in
                            Text(verbatim: item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("gameImport.pane")
                }

                switch pane {
                case .link: linkSection
                case .pack: packageSection
                case .model: modelSection
                }

                if let coverImage {
                    Section(W8Text.t("封面", "Cover")) {
                        coverImage
                            .resizable()
                            .scaledToFit()
                            .accessibilityLabel(W8Text.t("封面预览", "Cover preview"))
                    }
                }
            }
            .navigationTitle(W8Text.t("导入游戏", "Import Game"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(W8Text.t("取消", "Cancel"), role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(W8Text.t("提交", "Submit")) { Task { await publish() } }
                        .disabled(publishing || !canPublish)
                        .accessibilityIdentifier("gameImport.submit")
                }
            }
            .fileImporter(isPresented: $pickingPackage, allowedContentTypes: packageTypes, allowsMultipleSelection: false, onCompletion: readPackage)
            .fileImporter(isPresented: $pickingModel, allowedContentTypes: modelTypes, allowsMultipleSelection: false, onCompletion: readModel)
            .onChange(of: coverItem) { _, item in
                Task { await loadCover(item) }
            }
            .onChange(of: pane) { _, newPane in
                switch newPane {
                case .link:
                    if !kind.acceptsLink { kind = .webglLink }
                case .pack:
                    if !kind.acceptsPackage { kind = .htmlPackage }
                case .model:
                    break
                }
            }
            .task {
                allowedHosts = await review.allowedLinkHosts(session: session)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: Binding(get: { previewLink != nil }, set: { if !$0 { previewLink = nil } })) {
            if let previewLink {
                GameLinkSandboxCover(title: name.isEmpty ? (previewLink.host ?? "") : name, url: previewLink, kind: kind)
            }
        }
        .fullScreenCover(isPresented: $previewPackage) {
            if let packageEntry, let packageRoot {
                GamePackageSandboxCover(title: htmlPackage?.name ?? "", entry: packageEntry, root: packageRoot, kind: htmlPackage?.gameKind ?? .htmlPackage)
            }
        }
        .fullScreenCover(isPresented: $previewModel) {
            if let file = prepared?.previewFile {
                ArModelPreviewCover(file: file, title: prepared?.sourceName ?? "")
            }
        }
        .accessibilityIdentifier("gameImport.sheet")
    }

    @ViewBuilder private var linkSection: some View {
        Section {
            Picker(W8Text.t("类型", "Kind"), selection: $kind) {
                Text(verbatim: W8Text.t("HTML5 链接", "HTML5 link")).tag(ExternalGameKind.html5Link)
                Text(verbatim: W8Text.t("WebGL 链接", "WebGL link")).tag(ExternalGameKind.webglLink)
                Text(verbatim: W8Text.t("故事游戏", "Story game")).tag(ExternalGameKind.storyGame)
                Text(verbatim: W8Text.t("AR 场景", "AR scene")).tag(ExternalGameKind.arScene)
            }
            TextField(W8Text.t("https 游戏链接", "https game link"), text: $link)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("gameImport.linkField")
            TextField(W8Text.t("名称", "Name"), text: $name)
            PhotosPicker(selection: $coverItem, matching: .images) {
                Label(W8Text.t("选择封面", "Choose Cover"), systemImage: "photo")
            }
            .accessibilityIdentifier("gameImport.cover")
        }
        if let linkIssue {
            Section {
                Text(verbatim: linkIssue).foregroundStyle(.red)
                    .accessibilityIdentifier("gameImport.linkIssue")
            }
        }
        Section {
            Button(W8Text.t("预览", "Preview")) { openLinkPreview() }
                .accessibilityIdentifier("gameImport.previewLink")
        }
    }

    @ViewBuilder private var packageSection: some View {
        Section {
            Picker(W8Text.t("类型", "Kind"), selection: $kind) {
                Text(verbatim: W8Text.t("HTML 游戏包", "HTML package")).tag(ExternalGameKind.htmlPackage)
                Text(verbatim: W8Text.t("故事游戏", "Story game")).tag(ExternalGameKind.storyGame)
            }
            Button(W8Text.t("选择文件", "Choose File")) { pickingPackage = true }
                .accessibilityIdentifier("gameImport.choosePackage")
            Button(W8Text.t("示例 HTML 包", "Sample HTML Package")) { loadSampleHTML() }
                .accessibilityIdentifier("gameImport.sampleHTML")
            PhotosPicker(selection: $coverItem, matching: .images) {
                Label(W8Text.t("选择封面", "Choose Cover"), systemImage: "photo")
            }
        }
        if let htmlPackage {
            Section(W8Text.t("预览", "Preview")) {
                LabeledContent(W8Text.t("名称", "Name"), value: htmlPackage.name)
                LabeledContent(W8Text.t("入口", "Entry"), value: htmlPackage.entry)
                LabeledContent(W8Text.t("文件", "Files"), value: htmlPackage.files.count.formatted())
                Button(W8Text.t("预览游戏包", "Preview Package")) { previewPackage = true }
                    .disabled(packageEntry == nil)
                    .accessibilityIdentifier("gameImport.previewPackage")
            }
        }
        if let packageMessage {
            Section {
                Text(verbatim: packageMessage).foregroundStyle(.secondary)
                    .accessibilityIdentifier("gameImport.packageMessage")
            }
        }
    }

    @ViewBuilder private var modelSection: some View {
        Section {
            Button(W8Text.t("选择模型", "Choose Model")) { pickingModel = true }
                .accessibilityIdentifier("gameImport.chooseModel")
            Button(W8Text.t("示例立方体", "Sample Cube")) { Task { await loadSampleCube() } }
                .accessibilityIdentifier("gameImport.sampleCube")
            PhotosPicker(selection: $coverItem, matching: .images) {
                Label(W8Text.t("选择封面", "Choose Cover"), systemImage: "photo")
            }
        }
        if modelBusy {
            Section { ProgressView() }
        }
        if let prepared {
            Section(W8Text.t("预览", "Preview")) {
                LabeledContent(W8Text.t("文件", "File"), value: prepared.sourceName)
                LabeledContent(W8Text.t("格式", "Format"), value: prepared.format.rawValue.uppercased())
                LabeledContent(W8Text.t("体积", "Size"), value: ByteCountFormatter.string(fromByteCount: Int64(prepared.sourceData.count), countStyle: .file))
                LabeledContent(W8Text.t("面数", "Faces"), value: prepared.faceCount.formatted())
                if prepared.inspection.needsServerConversion {
                    Text(verbatim: W8Text.t("发布后由服务器转换", "Converted on the server after publishing"))
                        .foregroundStyle(.secondary)
                }
                Button(W8Text.t("在 AR 里预览", "Preview in AR")) { previewModel = true }
                    .disabled(prepared.previewFile == nil)
                    .accessibilityIdentifier("gameImport.previewAR")
            }
        }
        if let lastImportID {
            Section {
                LabeledContent(W8Text.t("导入编号", "Import"), value: lastImportID)
            }
        }
        if let modelMessage {
            Section {
                Text(verbatim: modelMessage)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("gameImport.modelMessage")
            }
        }
    }

    private var canPublish: Bool {
        switch pane {
        case .link:
            if kind == .arScene, lastImportID != nil, link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
            return ExternalGameLinkPolicy.check(link, allowedHosts: allowedHosts) == nil
        case .pack:
            return htmlPackage != nil
        case .model:
            return prepared != nil
        }
    }

    private var packageTypes: [UTType] {
        [.json, .html, .zip, .data]
    }

    private var modelTypes: [UTType] {
        ["usdz", "reality", "glb", "gltf", "obj", "fbx", "stl"].compactMap { UTType(filenameExtension: $0) } + [.data]
    }

    private func openLinkPreview() {
        if let issue = ExternalGameLinkPolicy.check(link, allowedHosts: allowedHosts) {
            linkIssue = message(for: issue)
            return
        }
        linkIssue = nil
        previewLink = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func publish() async {
        publishing = true
        defer { publishing = false }
        switch pane {
        case .link:
            if kind == .arScene, let lastImportID, link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let draft = ExternalGameLinkDraft(url: "", gameKind: .arScene, name: name, arModelID: lastImportID)
                await review.submitLink(draft, session: session)
                if review.notice.isEmpty { dismiss() } else { linkIssue = review.notice }
                return
            }
            if let issue = ExternalGameLinkPolicy.check(link, allowedHosts: allowedHosts) {
                linkIssue = message(for: issue)
                return
            }
            let draft = ExternalGameLinkDraft(url: link, gameKind: kind, name: name)
            await review.submitLink(draft, session: session)
            if review.notice.isEmpty { dismiss() } else { linkIssue = review.notice }
        case .pack:
            await submitPackage()
        case .model:
            await uploadModel()
        }
    }

    private func submitPackage() async {
        guard let htmlPackage, let archive = ExternalGameHtmlPackageLoader.reviewArchive(htmlPackage) else { return }
        await review.submit(archive: archive, session: session, gameKind: htmlPackage.gameKind)
        if review.notice.isEmpty {
            packageMessage = W8Text.t("游戏包已提交审核。", "The package was submitted for review.")
        } else {
            packageMessage = review.notice
        }
    }

    private func uploadModel() async {
        guard let prepared else { return }
        guard let session, let configuration = try? APIConfiguration(baseURL: session.baseURL) else {
            modelMessage = W8Text.t("已在本机预览。登录后才能发布。", "Previewed on this phone. Sign in to publish.")
            return
        }
        let client = ArModelImportClient(configuration: configuration, transport: session.transport)
        let requestID = "ar" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(16)
        switch await client.upload(data: prepared.sourceData, fileName: prepared.sourceName, requestID: String(requestID), token: session.token) {
        case .confirmed(let fact):
            lastImportID = fact.importID
            let draft = ExternalGameLinkDraft(url: "", gameKind: .arScene, name: name.isEmpty ? prepared.sourceName : name, arModelID: fact.importID)
            await review.submitLink(draft, session: session)
            if review.notice.isEmpty {
                modelMessage = W8Text.t("模型已提交，并作为 AR 场景送审。", "The model was submitted and sent for review as an AR scene.")
            } else {
                modelMessage = W8Text.t("模型已提交，状态 \(fact.status)。\(review.notice)", "Model submitted, status \(fact.status). \(review.notice)")
            }
        case .refused(let message):
            modelMessage = message
        case .unavailable:
            modelMessage = W8Text.t("模型已在本机预览，服务器暂时无法接收。", "The model was previewed on this phone. The server could not take it yet.")
        }
    }

    private func readPackage(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            packageMessage = W8Text.t("无法读取这个文件。", "This file could not be read.")
            return
        }
        if url.pathExtension.lowercased() == "json" {
            onPackage(data, url)
            dismiss()
            return
        }
        switch ExternalGameHtmlPackageLoader.load(fileName: url.lastPathComponent, data: data, gameKind: kind == .storyGame ? .storyGame : .htmlPackage) {
        case .success(let package):
            adopt(package)
        case .failure(let issue):
            packageMessage = message(for: issue)
        }
    }

    private func loadSampleHTML() {
        switch ExternalGameHtmlPackageLoader.load(fileName: "sample.html", data: Data(ExternalGameHtmlPackageLoader.sampleHTML.utf8), gameKind: kind == .storyGame ? .storyGame : .htmlPackage) {
        case .success(let package):
            adopt(package)
        case .failure(let issue):
            packageMessage = message(for: issue)
        }
    }

    private func adopt(_ package: ExternalGameHtmlPackage) {
        htmlPackage = package
        packageMessage = nil
        pane = .pack
        do {
            let staged = try ExternalGameHtmlPackageLoader.stage(package)
            packageRoot = staged.root
            packageEntry = staged.entry
        } catch {
            packageRoot = nil
            packageEntry = nil
            packageMessage = W8Text.t("无法展开这个游戏包。", "This package could not be unpacked.")
        }
    }

    private func readModel(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        Task { await importModel(url) }
    }

    private func importModel(_ url: URL) async {
        modelBusy = true
        defer { modelBusy = false }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            modelMessage = W8Text.t("无法读取这个文件。", "This file could not be read.")
            return
        }
        await prepareModel(name: url.lastPathComponent, data: data)
    }

    private func loadSampleCube() async {
        modelBusy = true
        defer { modelBusy = false }
        await prepareModel(name: "sample-cube.obj", data: Data(ArModelSample.cubeOBJ.utf8))
    }

    private func prepareModel(name: String, data: Data) async {
        do {
            prepared = try await ArModelPreviewSupport.prepare(fileName: name, data: data)
            modelMessage = nil
            pane = .model
        } catch ArModelPreviewSupport.Failure.tooManyFaces {
            modelMessage = W8Text.t("模型超过 30 万面，不能发布。", "The model is over 300,000 faces and cannot be published.")
        } catch ArModelPreviewSupport.Failure.issue(let issue) {
            modelMessage = message(for: issue)
        } catch {
            modelMessage = W8Text.t("无法打开这个模型。", "This model could not be opened.")
        }
    }

    private func loadCover(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
        coverImage = Image(uiImage: image)
    }

    private func message(for issue: ExternalGameLinkIssue) -> String {
        switch issue {
        case .empty: return W8Text.t("请输入游戏链接。", "Enter the game link.")
        case .scheme: return W8Text.t("只支持 https 链接。", "Only https links are supported.")
        case .host, .userInfo, .port, .path, .tooLong: return W8Text.t("这个链接不能导入。", "This link cannot be imported.")
        case .hostNotAllowed: return W8Text.t("这个站点不在允许名单里。", "This host is not on the allow list.")
        }
    }

    private func message(for issue: ArModelImportIssue) -> String {
        switch issue {
        case .unsupportedFormat: return W8Text.t("不支持这种模型格式。", "This model format is not supported.")
        case .fileTooLarge: return W8Text.t("模型超过 50 MB。", "The model is over 50 MB.")
        case .tooManyFaces: return W8Text.t("模型超过 30 万面。", "The model is over 300,000 faces.")
        case .externalResources: return W8Text.t("glTF 只能包含内嵌资源。", "glTF files must embed their resources.")
        case .malformed: return W8Text.t("模型文件无法识别。", "The model file could not be read.")
        }
    }

    private func message(for issue: ExternalGameHtmlPackageIssue) -> String {
        switch issue {
        case .unsupported: return W8Text.t("请选择 JSON、HTML 或 ZIP 游戏包。", "Choose a JSON, HTML or ZIP game package.")
        case .tooLarge: return W8Text.t("游戏包超过 10 MB。", "The package is over 10 MB.")
        case .tooManyFiles: return W8Text.t("游戏包文件太多。", "The package has too many files.")
        case .unsafePath: return W8Text.t("游戏包包含不安全的路径。", "The package contains an unsafe path.")
        case .missingEntry: return W8Text.t("游戏包缺少入口 HTML。", "The package is missing an entry HTML file.")
        case .malformed: return W8Text.t("游戏包无法识别。", "The package could not be read.")
        }
    }
}

@MainActor struct ArModelPreviewCover: View {
    @Environment(\.dismiss) private var dismiss
    let file: URL
    let title: String
    @State private var entity: Entity?
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Group {
                if entity != nil {
                    ArModelScenePreview(file: file)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if failed {
                    ContentUnavailableView(W8Text.t("无法预览这个模型", "This model cannot be previewed"), systemImage: "cube")
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(W8Text.t("关闭", "Close")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(W8Text.t("快速查看", "Quick Look")) {
                        ArModelPreviewSupport.presentQuickLook(file)
                    }
                    .accessibilityIdentifier("gameImport.quickLook")
                }
            }
            .task {
                do {
                    let loaded = try await PlayKitRealityModel.entity(file: file)
                    entity = try PlayKitRealityModel.fitted(loaded, longestSide: 0.4)
                } catch {
                    failed = true
                }
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("gameImport.arPreview")
    }
}

/// SceneKit preview of the converted USDZ. Quick Look is the AR check before publishing.
private struct ArModelScenePreview: UIViewRepresentable {
    let file: URL

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.backgroundColor = .black
        view.autoenablesDefaultLighting = true
        view.allowsCameraControl = true
        view.antialiasingMode = .multisampling4X
        let scene = (try? SCNScene(url: file, options: nil)) ?? SCNScene()
        paint(scene.rootNode)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(1.6, 1.2, 1.6)
        camera.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(camera)
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .omni
        key.position = SCNVector3(2, 3, 4)
        scene.rootNode.addChildNode(key)
        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .ambient
        fill.light?.intensity = 400
        scene.rootNode.addChildNode(fill)
        view.scene = scene
        view.pointOfView = camera
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    private func paint(_ node: SCNNode) {
        if let geometry = node.geometry {
            let blank = geometry.materials.isEmpty || geometry.materials.allSatisfy { $0.diffuse.contents == nil }
            if blank {
                let material = SCNMaterial()
                material.diffuse.contents = UIColor.lightGray
                material.lightingModel = .physicallyBased
                geometry.materials = [material]
            }
        }
        node.childNodes.forEach(paint)
    }
}
