import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
import UniformTypeIdentifiers

// 导入 AR 模型 (ar-import) — owner decisions 12-19 #16 / #51: AR model import is required in v1, as many model
// formats as feasible (USDZ, GLB / glTF and more, converted server-side), app limits 50 MB / 300k faces.
// No prototype page or reference exists for it; it is drawn exactly like the approved 导入游戏 (zzz-r2-1219f-b.js §5)
// and shares its grouped-row pieces (GameImportScreen.swift): large left title, small grey group labels over dark
// grouped cards (模型来源: 粘贴链接 / 从「文件」选择), fine print under each card, a 150 × 200 preview tile, label · value
// rows, the kit segmented choice (CheinSegmentedChoice) for 摆放方式, one white pill docked at the bottom. Pushed with the system back.
// Flow: 选来源 → 读取 / 检查大小和面数 → 检查结果 → 信息 → 确认导入 → 已放进「我的模型」→ 用它做玩法模板.
// Fixture-driven like 导入游戏 (no import endpoint yet): nothing here writes to the server; Release shows unavailable.

// MARK: - Fixtures

struct ARImportUpload: Equatable {
    enum Kind: Int, CaseIterable { case link, file }
    enum Source: Equatable { case clipboard, typed, files, icloud, recent }

    var kind: Kind
    var source: Source
    var value: String

    static let sample = ARImportUpload(kind: .file, source: .recent, value: "paper-lantern.usdz")
    static let heavy = ARImportUpload(kind: .file, source: .files, value: "city-gate-raw.glb")
}

struct ARImportDraft: Equatable {
    var name = ""
    var kind: Int?
    var placement = 0
    var preview: String?
    var upload: ARImportUpload?

    /// Every field marked * (名称, 类型, 预览图).
    var filled: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && kind != nil && preview != nil
    }
}

enum ARImportFixture {
    static let nameLimit = 20
    static let preview = "fe-night.jpg"
    static let size = "12.4 MB"
    static let faces = 180_000
    static let maxMB = 50
    static let maxFaces = 300_000

    /// 模型类型: one flat list (the 导入游戏 sheet's option rows).
    static let kinds: [GameImportOption] = [
        GameImportOption(icon: "seal", name: CheinCopy(zh: "藏品", en: "Collectible"), note: nil),
        GameImportOption(icon: "person", name: CheinCopy(zh: "角色", en: "Character"), note: nil),
        GameImportOption(icon: "wand.and.stars", name: CheinCopy(zh: "道具", en: "Prop"), note: nil),
        GameImportOption(icon: "building.columns", name: CheinCopy(zh: "地标", en: "Landmark"), note: nil),
        GameImportOption(icon: "sparkles", name: CheinCopy(zh: "装饰", en: "Decoration"), note: nil)
    ]

    static let placements: [CheinCopy] = [
        CheinCopy(zh: "地面", en: "Floor"),
        CheinCopy(zh: "墙面", en: "Wall"),
        CheinCopy(zh: "悬浮", en: "Floating")
    ]

    /// 模型来源 once chosen: the icon of the source row and its grey line (链接 · 文件).
    static func sourceKind(_ kind: ARImportUpload.Kind) -> (title: CheinCopy, icon: String) {
        switch kind {
        case .link: return (CheinCopy(zh: "链接", en: "Link"), "link")
        case .file: return (CheinCopy(zh: "文件", en: "File"), "cube")
        }
    }

    /// 从「文件」选择: USDZ plus the formats the server converts (GLB / glTF / OBJ / FBX).
    static var fileTypes: [UTType] {
        var types: [UTType] = [.usdz]
        types += ["glb", "gltf", "obj", "fbx"].compactMap { UTType(filenameExtension: $0) }
        return types
    }

    static func sample(_ lang: CheinLang) -> ARImportDraft {
        ARImportDraft(
            name: CheinCopy(zh: "纸灯笼", en: "Paper lantern").text(lang),
            kind: 0,
            placement: 2,
            preview: preview
        )
    }

    /// Per-state seed, as 导入游戏 does.
    static func seed(_ state: String, _ lang: CheinLang) -> ARImportDraft {
        switch state {
        case "filled", "done":
            return sample(lang)
        case "reading", "checking", "ready", "confirm":
            var d = sample(lang)
            d.upload = .sample
            return d
        case "failed":
            var d = sample(lang)
            d.upload = .heavy
            return d
        default:
            return ARImportDraft()
        }
    }
}

enum ARImportCopy {
    static let title = CheinCopy(zh: "导入 AR 模型", en: "Import AR model")
    static let source = CheinCopy(zh: "模型来源", en: "Source")
    static let pasteLink = CheinCopy(zh: "粘贴链接", en: "Paste a link")
    static let pasteLinkDetail = CheinCopy(zh: "模型文件的地址", en: "Model file address")
    static let fromFiles = CheinCopy(zh: "从「文件」选择", en: "Choose from Files")
    static let fromFilesDetail = CheinCopy(
        zh: "USDZ、GLB、glTF 等 · 最大 \(ARImportFixture.maxMB)MB",
        en: "USDZ, GLB, glTF and more · up to \(ARImportFixture.maxMB) MB"
    )
    static let rights = CheinCopy(zh: "只能导入你有权发布的模型", en: "Only import models you have the rights to")
    static let changeSource = CheinCopy(zh: "换一个来源", en: "Change source")
    static let removeSource = CheinCopy(zh: "移除来源", en: "Remove source")
    static let linkPrompt = CheinCopy(zh: "粘贴或输入模型链接", en: "Paste or type the model link")
    static let read = CheinCopy(zh: "读取模型", en: "Read the model")
    static let budget = CheinCopy(
        zh: "检查大小和面数",
        en: "Check size and faces"
    )
    static let convert = CheinCopy(zh: "转成手机能显示的格式", en: "Convert for phones")
    static let canImport = CheinCopy(zh: "可以导入", en: "Ready")
    static let tooBig = CheinCopy(zh: "超出限制", en: "Over the limit")
    static let failFoot = CheinCopy(
        zh: "文件超过 \(ARImportFixture.maxMB) MB，或面数超过 \(ARImportFixture.maxFaces / 10_000) 万",
        en: "Over \(ARImportFixture.maxMB) MB or more than \(ARImportFixture.maxFaces / 1000)k faces"
    )
    static let checks = CheinCopy(zh: "检查结果", en: "Checks")
    static let statSize = CheinCopy(zh: "模型大小", en: "Model size")
    static let statFaces = CheinCopy(zh: "面数", en: "Faces")
    static let statHeight = CheinCopy(zh: "真实高度", en: "Real height")
    static let quickLook = CheinCopy(zh: "在实景里看看", en: "View in your space")
    static let quickLookDetail = CheinCopy(zh: "和玩家看到的一样", en: "Exactly what players see")
    static let quickLookOpened = CheinCopy(zh: "打开实景预览", en: "Opening AR preview")
    static let facesDetail = CheinCopy(zh: "手机上能流畅显示", en: "Runs smoothly on phones")
    static let facesOK = CheinCopy(zh: "大小和面数没问题", en: "Size and faces are fine")
    static let camera = CheinCopy(zh: "会用到相机", en: "Uses the camera")
    static let cameraDetail = CheinCopy(zh: "玩家可以拒绝", en: "Players can say no")
    static let details = CheinCopy(zh: "模型信息", en: "Model info")
    static let addPreview = CheinCopy(zh: "添加预览图", en: "Add a preview")
    static let changePreview = CheinCopy(zh: "更换预览图", en: "Change preview")
    static let change = CheinCopy(zh: "更换", en: "Change")
    static let previewUploaded = CheinCopy(zh: "预览图已更新", en: "Preview updated")
    static let name = CheinCopy(zh: "名称", en: "Name")
    static let namePrompt = CheinCopy(zh: "给模型起个名字", en: "Name your model")
    static let kind = CheinCopy(zh: "类型", en: "Type")
    static let kindPrompt = CheinCopy(zh: "选择类型", en: "Choose a type")
    static let choose = CheinCopy(zh: "选择", en: "Choose")
    static let placement = CheinCopy(zh: "摆放方式", en: "Placement")
    static let required = CheinCopy(zh: "预览图、名称、类型必填", en: "Preview, name and type are required")
    static let confirmMessage = CheinCopy(zh: "审核通过前只有你能看到", en: "Only you can see it until it's approved")
    static let confirm = CheinCopy(zh: "导入", en: "Import")
    static let failTitle = CheinCopy(zh: "这个模型放不进来", en: "This model can't be imported")
    static let failMessage = CheinCopy(zh: "压缩后再试，或换一个文件", en: "Compress it and try again, or try another file")
    static let tryAnother = CheinCopy(zh: "换一个", en: "Try another")
    static let doneTitle = CheinCopy(zh: "已放进「我的模型」", en: "Added to My models")
    static let doneDetail = CheinCopy(zh: "审核通常在 1 个工作日内完成，通过后会通知你", en: "Review usually takes 1 working day. We'll let you know")
    static let inReview = CheinCopy(zh: "审核中 · 只有你能看到", en: "In review · Only you can see it")
    static let makeTemplate = CheinCopy(zh: "用它做玩法模板", en: "Make a gameplay template with it")
    static let signedOutTitle = CheinCopy(zh: "登录后查看", en: "Log in to view")
    static let signedOutDetail = CheinCopy(zh: "登录后导入你自己做的模型", en: "Sign in to import a model you made")
    static let login = CheinCopy(zh: "登录", en: "Log in")

    static func confirmTitle(_ name: String) -> CheinCopy {
        CheinCopy(zh: "导入「\(name)」？", en: "Import \"\(name)\"?")
    }
}

// MARK: - Screen

private enum ARImportSheet: String, Identifiable {
    case kind
    var id: String { rawValue }
}

private enum ARImportField: Hashable { case name, link }

struct ARModelImportScreen: View {
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @State private var phase: String
    @State private var draft: ARImportDraft
    @State private var touched = false
    @State private var sheet: ARImportSheet?
    @State private var importing = false
    @State private var toast: CheinCopy?
    @State private var toastSeq = 0
    @State private var passed = 0
    @State private var failures = 0
    @State private var taps = 0
    @State private var pushed: L18Route?
    @State private var opened: String?
    @FocusState private var focus: ARImportField?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _draft = State(initialValue: ARImportFixture.seed(state, .zh))
    }

    private var busy: Bool { phase == "reading" || phase == "checking" }
    private var checked: Bool { phase == "ready" || phase == "confirm" }
    private var canImport: Bool { checked && draft.filled }
    private var typingLink: Bool {
        guard let up = draft.upload else { return false }
        return up.kind == .link && up.source == .typed && !busy && !checked
    }
    private var motion: Animation? { reduceMotion ? nil : CheinMotion.push }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                // Pushed from 我的模板 (system back); opened as a root page it gets the same top-leading back.
                nav
                if !CheinData.showsSample("ar-import") {
                    // Reading, checking and importing are fixture timers; there is no model import endpoint yet.
                    CheinUnavailable(actionTitle: L18Copy.back) { leave() }
                    Spacer(minLength: 0)
                } else if phase == "signed-out" {
                    L18TopicEdStateBox(
                        icon: "person",
                        title: ARImportCopy.signedOutTitle,
                        detail: ARImportCopy.signedOutDetail,
                        button: ARImportCopy.login
                    ) {
                        opened = CheinLink.to("login")
                        pushed = L18Route("login")
                    }
                    Spacer(minLength: 0)
                } else if phase == "done" {
                    donePage
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: CheinRadius.s)))
                } else {
                    form
                }
            }
            if phase == "confirm" {
                L18DialogCard(
                    title: ARImportCopy.confirmTitle(draft.name),
                    message: ARImportCopy.confirmMessage,
                    confirm: ARImportCopy.confirm,
                    cancel: L18Copy.cancel,
                    danger: false,
                    onConfirm: { go("done") },
                    onCancel: { go("ready") }
                )
            }
            if phase == "failed" {
                CheinAlertHost(
                    ARImportCopy.failTitle.text(lang),
                    message: ARImportCopy.failMessage.text(lang),
                    actions: [CheinPopupAction(ARImportCopy.tryAnother.text(lang)) { removeSource() }],
                    cancel: L18Copy.cancel.text(lang),
                    onClose: { go("filled") }
                )
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                L18Toast(copy: toast)
                    .padding(.top, CheinHit.minimum + CheinRadius.xs)
                    .transition(.opacity.combined(with: .offset(y: -CheinRadius.xs)))
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: toast?.zh)
        .animation(motion, value: phase)
        .sheet(item: $sheet) { kind in
            switch kind {
            case .kind:
                ARImportKindSheet(initial: draft.kind) { pick in
                    draft.kind = pick
                    touched = true
                    sheet = nil
                }
            }
        }
        // 从「文件」选择: the system document picker (Files, iCloud Drive, recents).
        .fileImporter(isPresented: $importing, allowedContentTypes: ARImportFixture.fileTypes) { result in
            guard case .success(let url) = result else { return }
            draft.upload = ARImportUpload(kind: .file, source: .files, value: url.lastPathComponent)
            touched = true
            go("reading")
        }
        .l18SwipeGuard(sheet == nil && phase != "confirm" && phase != "failed")
        .onAppear {
            if !touched { draft = ARImportFixture.seed(phase, lang) }
        }
        .onChange(of: state) { _, new in
            phase = new
            touched = false
            draft = ARImportFixture.seed(new, lang)
        }
        .onChange(of: draft.name) { _, value in
            if value.count > ARImportFixture.nameLimit { draft.name = String(value.prefix(ARImportFixture.nameLimit)) }
        }
        .task {
            // Live: guests see sign-in, not an import form they cannot save.
            guard state == "normal", phase == "normal", let data = CheinData.resolve(L18PublishData.self) else { return }
            if !data.l18SignedIn { phase = "signed-out" }
        }
        .task(id: phase) { await advance() }
        .task(id: toastSeq) {
            guard toast != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.glass) { toast = nil }
        }
        .cheinHaptic(.success, trigger: passed)
        .cheinHaptic(.error, trigger: failures)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityIdentifier(opened ?? "ar-import")
        .l18Push($pushed)
    }

    // MARK: Flow

    /// 正在读取 → 正在检查 → 可以导入 (or the failure alert for a model over the limits).
    private func advance() async {
        let wait: UInt64
        switch phase {
        case "reading": wait = reduceMotion ? 300_000_000 : 1_200_000_000
        case "checking": wait = reduceMotion ? 300_000_000 : 1_400_000_000
        default: return
        }
        try? await Task.sleep(nanoseconds: wait)
        guard !Task.isCancelled else { return }
        if phase == "reading" {
            let heavy = draft.upload?.value == ARImportUpload.heavy.value
            if heavy { failures += 1 }
            go(heavy ? "failed" : "checking")
        } else if phase == "checking" {
            passed += 1
            go("ready")
        }
    }

    private func go(_ next: String) {
        withAnimation(motion) { phase = next }
    }

    private func say(_ copy: CheinCopy) {
        toast = copy
        toastSeq += 1
    }

    private func leave() {
        opened = CheinLink.to("back")
        l18Leave(popAction, dismiss)
    }

    /// 粘贴链接: an inline link field (the keyboard's paste puts the copied address in).
    private func pasteLink() {
        taps += 1
        withAnimation(motion) {
            draft.upload = ARImportUpload(kind: .link, source: .typed, value: "")
            touched = true
            phase = "filled"
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            focus = .link
        }
    }

    private func chooseFile() {
        taps += 1
        focus = nil
        importing = true
    }

    private func removeSource() {
        focus = nil
        withAnimation(motion) {
            draft.upload = nil
            touched = true
            phase = "filled"
        }
    }

    // MARK: Chrome

    private var nav: some View {
        HStack {
            if !hasSystemBack { CheinBackButton { leave() } }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinRadius.xs)
        .frame(height: CheinHit.minimum)
    }

    private func heading(_ title: CheinCopy, _ subtitle: CheinCopy? = nil, center: Bool = false) -> some View {
        VStack(alignment: center ? .center : .leading, spacing: 6) {
            L18Label(copy: title, style: .largeTitle, weight: .bold, align: center ? .center : .leading)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                L18Label(copy: subtitle, style: .subhead, color: CheinColor.textSecondary, align: center ? .center : .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: center ? .center : .leading)
    }

    private func prompt(_ copy: CheinCopy) -> Text {
        Text(copy.text(lang)).foregroundStyle(CheinColor.textTertiary)
    }

    // MARK: Form

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heading(ARImportCopy.title)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 6)
                sourceSection
                if checked {
                    checksSection
                        .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
                }
                details
            }
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameImportDock {
                VStack(spacing: CheinRadius.xs) {
                    // What is still missing sits on the dock, above the button it holds back, never under it.
                    if !draft.filled {
                        Text(ARImportCopy.required.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                    }
                    GameImportPill(title: ARImportCopy.title, primary: true, enabled: canImport, haptic: .medium) {
                        if canImport { go("confirm") }
                    }
                }
            }
        }
    }

    // MARK: 模型来源

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            GameImportGroupLabel(copy: ARImportCopy.source, first: true)
            if let up = draft.upload, typingLink {
                linkEntry(up)
                    .transition(.opacity)
            } else if let up = draft.upload {
                chosenSource(up)
                    .transition(.opacity)
                if phase == "failed" {
                    GameImportFootnote(text: Text(ARImportCopy.failFoot.text(lang)), bad: true)
                }
            } else {
                GameImportGroupCard {
                    Button { pasteLink() } label: {
                        GameImportRowLabel(icon: "link", tint: CheinColor.accent, title: Text(ARImportCopy.pasteLink.text(lang)), subtitle: Text(ARImportCopy.pasteLinkDetail.text(lang)), chevron: true)
                    }
                    .buttonStyle(GameImportRowStyle())
                    GameImportRowDivider(inset: GameImportRowLabel.textInset)
                    Button { chooseFile() } label: {
                        GameImportRowLabel(icon: "cube", tint: nil, title: Text(ARImportCopy.fromFiles.text(lang)), subtitle: Text(ARImportCopy.fromFilesDetail.text(lang)), chevron: true)
                    }
                    .buttonStyle(GameImportRowStyle())
                }
                .transition(.opacity)
                GameImportFootnote(text: Text(ARImportCopy.rights.text(lang)))
            }
        }
    }

    /// The chosen source as one row (tap → 换一个来源), with the reading steps below it while busy.
    private func chosenSource(_ up: ARImportUpload) -> some View {
        let kind = ARImportFixture.sourceKind(up.kind)
        let shown = up.value.replacingOccurrences(of: #"^https?://"#, with: "", options: .regularExpression)
        let status: GameImportStatus? = phase == "failed"
            ? GameImportStatus(color: CheinColor.destructive, copy: ARImportCopy.tooBig)
            : checked ? GameImportStatus(color: CheinColor.success, copy: ARImportCopy.canImport) : nil
        let reading = phase == "reading"
        return GameImportGroupCard {
            Menu {
                Button { pasteLink() } label: { Label(ARImportCopy.pasteLink.text(lang), systemImage: "link") }
                Button { chooseFile() } label: { Label(ARImportCopy.fromFiles.text(lang), systemImage: "cube") }
                Button(role: .destructive) { removeSource() } label: { Label(ARImportCopy.removeSource.text(lang), systemImage: "trash") }
            } label: {
                GameImportRowLabel(icon: kind.icon, tint: nil, title: Text(verbatim: shown), subtitle: Text(kind.title.text(lang)), chevron: !busy, status: status)
            }
            .menuIndicator(.hidden)
            .tint(CheinColor.textPrimary)
            .disabled(busy)
            .accessibilityHint(ARImportCopy.changeSource.text(lang))
            if busy {
                GameImportRowDivider(inset: GameImportRowLabel.textInset)
                GameImportStepRow(step: reading ? .running : .done, title: ARImportCopy.read)
                GameImportRowDivider(inset: GameImportStepRow.textInset)
                GameImportStepRow(step: reading ? .waiting : .running, title: ARImportCopy.budget)
                GameImportRowDivider(inset: GameImportStepRow.textInset)
                GameImportStepRow(step: .waiting, title: ARImportCopy.convert)
            }
        }
        .animation(motion, value: phase)
    }

    private func linkEntry(_ up: ARImportUpload) -> some View {
        let link = Binding(
            get: { draft.upload?.value ?? "" },
            set: { draft.upload?.value = $0 }
        )
        let ready = !up.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            GameImportGroupCard {
                HStack(spacing: CheinRadius.s) {
                    GameImportIconTile(icon: "link", tint: CheinColor.accent)
                        .accessibilityHidden(true)
                    TextField("", text: link, prompt: prompt(ARImportCopy.linkPrompt))
                        .focused($focus, equals: .link)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        #endif
                        .submitLabel(.go)
                        .onSubmit { if ready { go("reading") } }
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .tint(CheinColor.textPrimary)
                        .accessibilityLabel(ARImportCopy.linkPrompt.text(lang))
                    Button(L18Copy.cancel.text(lang)) { removeSource() }
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .buttonStyle(.plain)
                        .frame(minHeight: CheinHit.minimum)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight + 8)
            }
            GameImportPill(title: ARImportCopy.read, primary: false, enabled: ready, haptic: .light) {
                focus = nil
                go("reading")
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s - 2)
            GameImportFootnote(text: Text(ARImportCopy.rights.text(lang)))
        }
    }

    // MARK: 检查结果

    private var checksSection: some View {
        let faces = lang == .zh ? "\(ARImportFixture.faces / 10_000)" : "\(ARImportFixture.faces / 1000)"
        return VStack(alignment: .leading, spacing: 0) {
            GameImportGroupLabel(copy: ARImportCopy.checks)
            GameImportStats(items: [
                GameImportStat(value: "12.4", unit: "MB", label: ARImportCopy.statSize),
                GameImportStat(value: faces, unit: lang == .zh ? "万" : "k", label: ARImportCopy.statFaces),
                GameImportStat(value: "0.6", unit: "m", label: ARImportCopy.statHeight)
            ])
            GameImportGroupCard {
                GameImportRowLabel(icon: "checkmark.shield", tint: CheinColor.success, title: Text(ARImportCopy.facesOK.text(lang)), subtitle: Text(ARImportCopy.facesDetail.text(lang)))
                    .accessibilityElement(children: .combine)
                GameImportRowDivider(inset: GameImportRowLabel.textInset)
                GameImportRowLabel(icon: "camera", tint: nil, title: Text(ARImportCopy.camera.text(lang)), subtitle: Text(ARImportCopy.cameraDetail.text(lang)))
                    .accessibilityElement(children: .combine)
                GameImportRowDivider(inset: GameImportRowLabel.textInset)
                Button {
                    taps += 1
                    say(ARImportCopy.quickLookOpened)
                } label: {
                    GameImportRowLabel(icon: "arkit", tint: nil, title: Text(ARImportCopy.quickLook.text(lang)), subtitle: Text(ARImportCopy.quickLookDetail.text(lang)), chevron: true)
                }
                .buttonStyle(GameImportRowStyle())
            }
            .padding(.top, CheinSpace.side)
        }
    }

    // MARK: 模型信息

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            GameImportGroupLabel(copy: ARImportCopy.details)
            GameImportCoverTile(
                path: draft.preview,
                icon: "cube",
                add: ARImportCopy.addPreview,
                change: ARImportCopy.change,
                label: draft.preview == nil ? ARImportCopy.addPreview : ARImportCopy.changePreview
            ) {
                draft.preview = ARImportFixture.preview
                touched = true
                taps += 1
                say(ARImportCopy.previewUploaded)
            }
            .disabled(busy)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
            GameImportGroupCard {
                HStack(spacing: CheinRadius.s) {
                    GameImportRowTitle(copy: ARImportCopy.name)
                    TextField("", text: $draft.name, prompt: prompt(ARImportCopy.namePrompt))
                        .focused($focus, equals: .name)
                        .submitLabel(.done)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .tint(CheinColor.textPrimary)
                        .accessibilityLabel(ARImportCopy.name.text(lang))
                        .onChange(of: draft.name) { _, _ in touched = true }
                    Text(verbatim: "\(draft.name.count)/\(ARImportFixture.nameLimit)")
                        .font(.chein(.footnote).monospacedDigit())
                        .foregroundStyle(CheinColor.textTertiary)
                        .contentTransition(.numericText())
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight + 8)
                .disabled(busy)
                GameImportRowDivider()
                Button {
                    taps += 1
                    focus = nil
                    sheet = .kind
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        GameImportRowTitle(copy: ARImportCopy.kind)
                        Spacer(minLength: CheinRadius.xs)
                        Text((draft.kind.map { ARImportFixture.kinds[$0].name } ?? ARImportCopy.choose).text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(draft.kind == nil ? CheinColor.textTertiary : CheinColor.textSecondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight + 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(GameImportRowStyle())
                .disabled(busy)
                .accessibilityLabel(ARImportCopy.kind.text(lang))
                .accessibilityValue((draft.kind.map { ARImportFixture.kinds[$0].name } ?? ARImportCopy.kindPrompt).text(lang))
            }
            GameImportGroupLabel(copy: ARImportCopy.placement)
            CheinSegmentedChoice(
                ARImportCopy.placement.text(lang),
                selection: $draft.placement,
                options: ARImportFixture.placements.indices.map { ($0, ARImportFixture.placements[$0].text(lang)) }
            )
            .padding(.horizontal, CheinSpace.side)
            .disabled(busy)
            .onChange(of: draft.placement) { _, _ in touched = true }
        }
    }

    // MARK: Done

    private var donePage: some View {
        let kind = ARImportFixture.kinds[draft.kind ?? 0].name
        let name = draft.name.isEmpty ? ARImportFixture.sample(lang).name : draft.name
        return ScrollView {
            VStack(spacing: 0) {
                Image(systemName: "checkmark")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.accent)
                    .frame(width: 84, height: 84)
                    .background(CheinColor.surface, in: Circle())
                    .padding(.bottom, CheinSpace.side + 6)
                    .accessibilityHidden(true)
                heading(ARImportCopy.doneTitle, ARImportCopy.doneDetail, center: true)
                HStack(spacing: CheinRadius.s + 2) {
                    CheinPicture(draft.preview ?? ARImportFixture.preview)
                        .frame(width: 64, height: 64)
                        .clipShape(CheinRadius.continuous(CheinRadius.m))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(kind.text(lang) + " · " + ARImportCopy.inReview.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(CheinRadius.s)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.top, CheinSpace.side + 10)
                .accessibilityElement(children: .combine)
            }
            .padding(.top, 56)
            .padding(.horizontal, CheinSpace.side)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameImportDock {
                VStack(spacing: CheinRadius.s - 2) {
                    GameImportPill(title: ARImportCopy.makeTemplate, primary: true, enabled: true, haptic: .medium) {
                        opened = CheinLink.to("template-editor")
                        pushed = L18Route("template-editor", params: ["model": "import"])
                    }
                    GameImportPill(title: L18Copy.done, primary: false, enabled: true, haptic: .light) { leave() }
                }
            }
        }
    }
}

// MARK: - Choice sheets (导入游戏 pattern)

private struct ARImportKindSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onDone: (Int?) -> Void
    @State private var pick: Int?

    init(initial: Int?, onDone: @escaping (Int?) -> Void) {
        self.onDone = onDone
        _pick = State(initialValue: initial)
    }

    var body: some View {
        GameImportFittedSheet {
            GameImportSheetHeader(title: ARImportCopy.kindPrompt, canFinish: pick != nil, onLeave: { dismiss() }) {
                onDone(pick)
            }
            GameImportOptionList(
                options: ARImportFixture.kinds,
                isOn: { pick == $0 },
                onPick: { index in
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { pick = index }
                }
            )
        }
    }
}

#Preview("导入 AR 模型 · ready") {
    NavigationStack { ARModelImportScreen(state: "ready") }
        .preferredColorScheme(.dark)
}

#Preview("导入 AR 模型 · normal") {
    NavigationStack { ARModelImportScreen(state: "normal") }
        .preferredColorScheme(.dark)
}
