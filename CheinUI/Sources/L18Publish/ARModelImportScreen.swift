import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// 导入 AR 模型 (ar-import) — owner decisions 12-19 #16 / #51: AR model import is required in v1, as many model
// formats as feasible (USDZ, GLB / glTF and more, converted server-side), app limits 50 MB / 300k faces.
// No prototype page exists for it; it is drawn in the approved 导入游戏 language (proto/pages/topic-template/
// game-import.js): large left title + grey line, rounded dark fields, grouped dark card of icon rows, fine print and
// one white pill docked at the bottom; confirm = centred card; failure = system alert. Pop-ups reuse the 导入游戏
// choice sheet (退出 · title · 完成, sideways tags, option rows with icon tile + name + note + check).
// Flow: 填信息 → 选来源 (链接 / 文件) → 正在读取 → 正在检查 → 可以导入 → 确认导入 → 已放进「我的模型」→ 用它做玩法模板.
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
        GameImportOption(icon: "seal", name: CheinCopy(zh: "藏品", en: "Collectible"), note: CheinCopy(zh: "玩家走到点位后可以收进背包", en: "Players collect it when they reach the spot")),
        GameImportOption(icon: "person", name: CheinCopy(zh: "角色", en: "Character"), note: CheinCopy(zh: "站在实景里和玩家说话", en: "Stands in the scene and talks to players")),
        GameImportOption(icon: "wand.and.stars", name: CheinCopy(zh: "道具", en: "Prop"), note: CheinCopy(zh: "解谜时要找到或用上的东西", en: "Something to find or use in a puzzle")),
        GameImportOption(icon: "building.columns", name: CheinCopy(zh: "地标", en: "Landmark"), note: CheinCopy(zh: "叠在建筑或街角上的大模型", en: "A large model over a building or corner")),
        GameImportOption(icon: "sparkles", name: CheinCopy(zh: "装饰", en: "Decoration"), note: CheinCopy(zh: "只用来好看，不参与玩法", en: "Just for looks, not part of play"))
    ]

    static let placements: [CheinCopy] = [
        CheinCopy(zh: "地面", en: "Floor"),
        CheinCopy(zh: "墙面", en: "Wall"),
        CheinCopy(zh: "悬浮", en: "Floating")
    ]

    /// 来源 tabs: 链接 · 文件.
    static let uploadTabs: [(kind: ARImportUpload.Kind, title: CheinCopy, icon: String)] = [
        (.link, CheinCopy(zh: "链接", en: "Link"), "link"),
        (.file, CheinCopy(zh: "文件", en: "File"), "cube")
    ]

    static func uploadOptions(_ kind: ARImportUpload.Kind) -> [(source: ARImportUpload.Source, option: GameImportOption)] {
        switch kind {
        case .link:
            return [
                (.clipboard, GameImportOption(icon: "doc.on.clipboard", name: CheinCopy(zh: "从剪贴板粘贴", en: "Paste from clipboard"), note: CheinCopy(zh: "复制了模型链接就点这里", en: "Tap here if you copied the model link"))),
                (.typed, GameImportOption(icon: "pencil", name: CheinCopy(zh: "手动输入", en: "Enter manually"), note: CheinCopy(zh: "回到表单里填写链接", en: "Enter the link in the form")))
            ]
        case .file:
            return [
                (.files, GameImportOption(icon: "folder", name: CheinCopy(zh: "从“文件”App 选择", en: "Choose from Files"), note: CheinCopy(zh: "USDZ、GLB、glTF 等常见格式", en: "USDZ, GLB, glTF and other common formats"))),
                (.icloud, GameImportOption(icon: "icloud", name: CheinCopy(zh: "iCloud 云盘", en: "iCloud Drive"), note: nil)),
                (.recent, GameImportOption(icon: "clock", name: CheinCopy(zh: "paper-lantern.usdz", en: "paper-lantern.usdz"), note: CheinCopy(zh: "最近使用 · \(size)", en: "Recent · \(size)")))
            ]
        }
    }

    static func pick(_ kind: ARImportUpload.Kind, _ source: ARImportUpload.Source) -> ARImportUpload {
        let value: String
        switch (kind, source) {
        case (.link, .typed): value = ""
        case (.link, _): value = "https://models.example.com/paper-lantern.usdz"
        default: value = ARImportUpload.sample.value
        }
        return ARImportUpload(kind: kind, source: source, value: value)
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
    static let subtitle = CheinCopy(zh: "把你做好的 3D 模型放进城瘾，玩家在实景里就能看到", en: "Bring a 3D model you made into Chein for players to see in the real world")
    static let details = CheinCopy(zh: "模型信息", en: "Model details")
    static let preview = CheinCopy(zh: "预览图", en: "Preview")
    static let uploadPreview = CheinCopy(zh: "上传预览图", en: "Upload preview")
    static let changePreview = CheinCopy(zh: "更换预览图", en: "Change preview")
    static let previewUploaded = CheinCopy(zh: "预览图已上传", en: "Preview uploaded")
    static let name = CheinCopy(zh: "模型名称", en: "Model name")
    static let namePrompt = CheinCopy(zh: "给模型起个名字", en: "Name your model")
    static let kind = CheinCopy(zh: "类型", en: "Type")
    static let kindPrompt = CheinCopy(zh: "选择类型", en: "Choose a type")
    static let placement = CheinCopy(zh: "摆放方式", en: "Placement")
    static let upload = CheinCopy(zh: "模型文件", en: "Model file")
    static let uploadPrompt = CheinCopy(zh: "选择模型来源", en: "Choose where the model is")
    static let typed = CheinCopy(zh: "手动输入", en: "Enter manually")
    static let linkPrompt = CheinCopy(zh: "粘贴或输入模型链接", en: "Paste or type the model link")
    static let read = CheinCopy(zh: "读取模型", en: "Read model")
    static let reading = CheinCopy(zh: "正在读取模型", en: "Reading the model")
    static let readDone = CheinCopy(zh: "读取完成", en: "Read")
    static let budget = CheinCopy(zh: "检查大小和面数", en: "Checking size and faces")
    static let budgetDetail = CheinCopy(
        zh: "不超过 \(ARImportFixture.maxMB) MB、\(ARImportFixture.maxFaces / 10_000) 万面",
        en: "Up to \(ARImportFixture.maxMB) MB and \(ARImportFixture.maxFaces / 1000)k faces"
    )
    static let convert = CheinCopy(zh: "转成手机能显示的格式", en: "Converting for phones")
    static let inProgress = CheinCopy(zh: "进行中", en: "In progress")
    static let canImport = CheinCopy(zh: "可以导入", en: "Ready to import")
    static let fileLine = CheinCopy(zh: "USDZ · \(ARImportFixture.size)", en: "USDZ · \(ARImportFixture.size)")
    static let quickLook = CheinCopy(zh: "在实景里看看", en: "View in your space")
    static let quickLookDetail = CheinCopy(zh: "和玩家看到的一样", en: "Exactly what players will see")
    static let quickLookOpened = CheinCopy(zh: "打开实景预览", en: "Opening AR preview")
    static let faces = CheinCopy(
        zh: "\(ARImportFixture.faces / 10_000) 万面",
        en: "\(ARImportFixture.faces / 1000)k faces"
    )
    static let facesDetail = CheinCopy(zh: "手机上能流畅显示", en: "Runs smoothly on phones")
    static let realSize = CheinCopy(zh: "真实大小约 0.6 米", en: "About 0.6 m tall")
    static let realSizeDetail = CheinCopy(zh: "玩家可以双指缩放", en: "Players can pinch to resize")
    static let camera = CheinCopy(zh: "会用到相机", en: "Uses the camera")
    static let cameraDetail = CheinCopy(zh: "用来把模型放进实景，玩家可以拒绝", en: "To place the model in the scene. Players can decline")
    static let fineMissing = CheinCopy(zh: "填好带 * 的信息就可以导入", en: "Fill in the fields marked * to import")
    static let fine = CheinCopy(
        zh: "只能导入你有权发布的模型。导入后只有你能看到，审核通过后就能在玩法模板里选它",
        en: "Only import models you have the right to publish. Only you can see it until it's approved, then you can pick it in gameplay templates"
    )
    static let confirmMessage = CheinCopy(zh: "会放进「我的模型」，审核通过前只有你能看到", en: "It goes into My models. Only you can see it until it's approved")
    static let confirm = CheinCopy(zh: "确认导入", en: "Import")
    static let failTitle = CheinCopy(zh: "这个模型放不进来", en: "This model can't be imported")
    static let failMessage = CheinCopy(
        zh: "文件超过 \(ARImportFixture.maxMB) MB，或者面数超过 \(ARImportFixture.maxFaces / 10_000) 万。压缩后再试试",
        en: "The file is over \(ARImportFixture.maxMB) MB or has more than \(ARImportFixture.maxFaces / 1000)k faces. Compress it and try again"
    )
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
    case upload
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
            if !CheinData.showsSample("ar-import") {
                // Reading, checking and importing are fixture timers; there is no model import endpoint yet.
                CheinUnavailable(actionTitle: L18Copy.back) { leave() }
            } else if phase == "signed-out" {
                VStack(spacing: 0) {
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
                }
            } else if phase == "done" {
                donePage
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: CheinRadius.s)))
            } else {
                form
            }
            if phase == "confirm" {
                L18DialogCard(
                    title: ARImportCopy.confirmTitle(draft.name),
                    message: ARImportCopy.confirmMessage,
                    confirm: ARImportCopy.confirm,
                    cancel: L18Copy.back,
                    danger: false,
                    onConfirm: { go("done") },
                    onCancel: { go("ready") }
                )
            }
            if phase == "failed" {
                CheinAlertHost(
                    ARImportCopy.failTitle.text(lang),
                    message: ARImportCopy.failMessage.text(lang),
                    actions: [CheinPopupAction(L18Copy.gotIt.text(lang)) { go("filled") }],
                    showsCancel: false,
                    onClose: { go("filled") }
                )
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                L18Toast(copy: toast)
                    .padding(.top, CheinRadius.xs)
                    .transition(.opacity.combined(with: .offset(y: -CheinRadius.xs)))
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: toast?.zh)
        .animation(motion, value: phase)
        .navigationTitle("")
        .l18TitleMode(large: false)
        .toolbar {
            if !hasSystemBack {
                // Opened as a root page: the system close at the leading edge (NATIVE-RULES R1 / R3).
                ToolbarItem(placement: .cancellationAction) {
                    Button { leave() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(L18Copy.close.text(lang))
                }
            }
        }
        .sheet(item: $sheet) { kind in
            switch kind {
            case .kind:
                ARImportKindSheet(initial: draft.kind) { pick in
                    draft.kind = pick
                    touched = true
                    sheet = nil
                }
            case .upload:
                ARImportUploadSheet(initial: draft.upload) { pick in
                    draft.upload = pick
                    touched = true
                    sheet = nil
                    if let pick, !pick.value.isEmpty {
                        go("reading")
                    } else {
                        go("filled")
                        if pick?.source == .typed {
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 450_000_000)
                                focus = .link
                            }
                        }
                    }
                }
            }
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
            let heavy = draft.upload == .heavy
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

    private func heading(_ title: CheinCopy, _ subtitle: CheinCopy, center: Bool = false) -> some View {
        VStack(alignment: center ? .center : .leading, spacing: 6) {
            L18Label(copy: title, style: .largeTitle, weight: .bold, align: center ? .center : .leading)
                .accessibilityAddTraits(.isHeader)
            L18Label(copy: subtitle, style: .subhead, color: CheinColor.textSecondary, align: center ? .center : .leading)
        }
        .frame(maxWidth: .infinity, alignment: center ? .center : .leading)
    }

    // MARK: Form

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heading(ARImportCopy.title, ARImportCopy.subtitle)
                    .padding(.top, 6)
                details
                uploadSection
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar(fine: checked && !draft.filled ? ARImportCopy.fineMissing : ARImportCopy.fine) {
                GameImportPill(title: ARImportCopy.title, primary: true, enabled: canImport, haptic: .medium) {
                    if canImport { go("confirm") }
                }
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            L18Label(copy: ARImportCopy.details, style: .title3, weight: .bold)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, CheinSpace.sectionTop - 4)
                .padding(.bottom, CheinRadius.xs + 2)
            previewTile
            fieldLabel(ARImportCopy.name, counter: "\(draft.name.count)/\(ARImportFixture.nameLimit)")
            TextField("", text: $draft.name, prompt: prompt(ARImportCopy.namePrompt))
                .focused($focus, equals: .name)
                .submitLabel(.done)
                .modifier(GameImportFieldStyle())
                .accessibilityLabel(ARImportCopy.name.text(lang))
                .disabled(busy)
                .onChange(of: draft.name) { _, _ in touched = true }
            fieldLabel(ARImportCopy.kind)
            selectRow(
                icon: draft.kind.map { ARImportFixture.kinds[$0].icon },
                value: draft.kind.map { Text(ARImportFixture.kinds[$0].name.text(lang)) },
                placeholder: ARImportCopy.kindPrompt
            ) {
                focus = nil
                sheet = .kind
            }
            .disabled(busy)
            .accessibilityLabel(ARImportCopy.kind.text(lang))
            .accessibilityValue(draft.kind.map { ARImportFixture.kinds[$0].name.text(lang) } ?? ARImportCopy.kindPrompt.text(lang))
            fieldLabel(ARImportCopy.placement, required: false)
            Picker(ARImportCopy.placement.text(lang), selection: $draft.placement) {
                ForEach(ARImportFixture.placements.indices, id: \.self) { index in
                    Text(ARImportFixture.placements[index].text(lang)).tag(index)
                }
            }
            .pickerStyle(.segmented)
            .disabled(busy)
            .onChange(of: draft.placement) { _, _ in
                touched = true
                taps += 1
            }
        }
    }

    private var previewTile: some View {
        Button {
            draft.preview = ARImportFixture.preview
            touched = true
            taps += 1
            say(ARImportCopy.previewUploaded)
        } label: {
            ZStack(alignment: .bottomLeading) {
                CheinColor.surface
                if let preview = draft.preview {
                    CheinPicture(preview)
                    Label(ARImportCopy.preview.text(lang), systemImage: "cube")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s - 2)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
                        .padding(CheinRadius.s)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "cube").font(.chein(.title2))
                        Text(ARImportCopy.uploadPreview.text(lang)).font(.chein(.subhead))
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .disabled(busy)
        .accessibilityLabel((draft.preview == nil ? ARImportCopy.uploadPreview : ARImportCopy.changePreview).text(lang))
    }

    private func prompt(_ copy: CheinCopy) -> Text {
        Text(copy.text(lang)).foregroundStyle(CheinColor.textTertiary)
    }

    /// `.gi-lbl`: grey label with a red * on the left, a counter on the right.
    private func fieldLabel(_ copy: CheinCopy, counter: String? = nil, required: Bool = true) -> some View {
        HStack {
            (Text(copy.text(lang)) + Text(verbatim: required ? "*" : "").foregroundStyle(CheinColor.destructive))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            if let counter {
                Text(verbatim: counter)
                    .font(.chein(.footnote).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs)
    }

    /// `.gi-sel`: a rounded dark row that opens a pop-up.
    private func selectRow(icon: String?, value: Text?, placeholder: CheinCopy, action: @escaping () -> Void) -> some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s - 2) {
                if let icon {
                    Image(systemName: icon)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityHidden(true)
                }
                if let value {
                    value
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .truncationMode(.middle)
                } else {
                    Text(placeholder.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m + 2))
            .contentShape(CheinRadius.continuous(CheinRadius.m + 2))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
    }

    // MARK: Upload

    private var uploadSummary: Text? {
        guard let up = draft.upload,
              let tab = ARImportFixture.uploadTabs.first(where: { $0.kind == up.kind }) else { return nil }
        let summary: String
        if up.kind == .file {
            summary = up.value
        } else if up.source == .typed && up.value.isEmpty {
            summary = ARImportCopy.typed.text(lang)
        } else {
            summary = up.value.replacingOccurrences(of: #"^https?://"#, with: "", options: .regularExpression)
        }
        return Text(tab.title.text(lang) + " · ") + Text(summary).foregroundStyle(CheinColor.textSecondary)
    }

    private var uploadSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            fieldLabel(ARImportCopy.upload)
            selectRow(
                icon: draft.upload.flatMap { up in ARImportFixture.uploadTabs.first(where: { $0.kind == up.kind })?.icon },
                value: uploadSummary,
                placeholder: ARImportCopy.uploadPrompt
            ) {
                focus = nil
                sheet = .upload
            }
            .disabled(busy)
            .accessibilityLabel(ARImportCopy.upload.text(lang))
            if typingLink {
                linkEntry
                    .transition(.opacity.combined(with: .offset(y: -CheinRadius.xs)))
            }
            if busy {
                progressCard
                    .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
            } else if checked {
                resultCard
                    .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
            }
        }
    }

    private var linkEntry: some View {
        let link = Binding(
            get: { draft.upload?.value ?? "" },
            set: { draft.upload?.value = $0 }
        )
        let ready = !(draft.upload?.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: CheinRadius.s - 2) {
            TextField("", text: link, prompt: prompt(ARImportCopy.linkPrompt))
                .focused($focus, equals: .link)
                .autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                #endif
                .submitLabel(.go)
                .onSubmit { if ready { go("reading") } }
                .modifier(GameImportFieldStyle())
                .accessibilityLabel(ARImportCopy.linkPrompt.text(lang))
            GameImportPill(title: ARImportCopy.read, primary: false, enabled: ready, haptic: .light) {
                focus = nil
                go("reading")
            }
        }
        .padding(.top, CheinRadius.s - 2)
    }

    private var progressCard: some View {
        let reading = phase == "reading"
        return VStack(spacing: 0) {
            stepRow(done: !reading, active: reading, title: reading ? ARImportCopy.reading : ARImportCopy.readDone, detail: nil)
            stepRow(done: false, active: !reading, title: ARImportCopy.budget, detail: ARImportCopy.budgetDetail)
            stepRow(done: false, active: false, title: ARImportCopy.convert, detail: nil)
        }
        .padding(.vertical, 6)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.top, CheinRadius.s - 2)
    }

    private func stepRow(done: Bool, active: Bool, title: CheinCopy, detail: CheinCopy?) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Group {
                if done {
                    Image(systemName: "checkmark").foregroundStyle(CheinColor.accent)
                } else if active {
                    GameImportSpinner()
                        .accessibilityLabel(ARImportCopy.inProgress.text(lang))
                } else {
                    Image(systemName: "clock").foregroundStyle(CheinColor.textPrimary)
                }
            }
            .font(.chein(.body, weight: .semibold))
            .frame(width: 28, height: 22)
            .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                L18Label(copy: title, style: .body, weight: .semibold, color: done || active ? CheinColor.textPrimary : CheinColor.textSecondary)
                if let detail {
                    L18Label(copy: detail, style: .subhead, color: CheinColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s + 2)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
        .animation(motion, value: done)
    }

    private var resultCard: some View {
        VStack(spacing: 0) {
            infoRow("checkmark", ARImportCopy.canImport, ARImportCopy.fileLine)
            Button {
                taps += 1
                say(ARImportCopy.quickLookOpened)
            } label: {
                infoRow("arkit", ARImportCopy.quickLook, ARImportCopy.quickLookDetail, chevron: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(GameImportRowStyle())
            infoRow("triangle", ARImportCopy.faces, ARImportCopy.facesDetail)
            infoRow("ruler", ARImportCopy.realSize, ARImportCopy.realSizeDetail)
            infoRow("camera", ARImportCopy.camera, ARImportCopy.cameraDetail)
        }
        .padding(.vertical, 6)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.top, CheinRadius.s - 2)
    }

    private func infoRow(_ icon: String, _ title: CheinCopy, _ detail: CheinCopy, chevron: Bool = false) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: icon)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 28, height: 22)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L18Label(copy: title, style: .body, weight: .semibold)
                L18Label(copy: detail, style: .subhead, color: CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.top, CheinRadius.s)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s + 2)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }

    // MARK: Bottom bar

    private func bottomBar<Buttons: View>(fine: CheinCopy?, @ViewBuilder buttons: () -> Buttons) -> some View {
        VStack(spacing: CheinRadius.s) {
            if let fine {
                L18Label(copy: fine, style: .footnote, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 6)
                    .animation(nil, value: fine.zh)
            }
            buttons()
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, CheinRadius.xs)
        .background {
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0), location: 0),
                    .init(color: CheinColor.ground.opacity(0.92), location: 0.15),
                    .init(color: CheinColor.ground, location: 0.3)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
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
            bottomBar(fine: nil) {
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

private struct ARImportUploadSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onDone: (ARImportUpload?) -> Void
    @State private var tab: Int
    @State private var pick: ARImportUpload?

    init(initial: ARImportUpload?, onDone: @escaping (ARImportUpload?) -> Void) {
        self.onDone = onDone
        _tab = State(initialValue: initial.flatMap { up in ARImportFixture.uploadTabs.firstIndex(where: { $0.kind == up.kind }) } ?? 1)
        _pick = State(initialValue: initial)
    }

    var body: some View {
        let kind = ARImportFixture.uploadTabs[tab].kind
        let options = ARImportFixture.uploadOptions(kind)
        GameImportFittedSheet {
            GameImportSheetHeader(title: ARImportCopy.upload, canFinish: pick != nil, onLeave: { dismiss() }) {
                onDone(pick)
            }
            GameImportTags(tabs: ARImportFixture.uploadTabs.map { ($0.title, $0.icon) }, selection: $tab)
            GameImportOptionList(
                options: options.map(\.option),
                isOn: { index in pick?.kind == kind && pick?.source == options[index].source },
                onPick: { index in
                    let next = ARImportFixture.pick(kind, options[index].source)
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { pick = next }
                }
            )
            .id(tab)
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
