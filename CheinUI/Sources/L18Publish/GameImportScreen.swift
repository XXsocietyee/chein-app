import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
import UniformTypeIdentifiers

// 导入游戏 (game-import) — proto/pages/topic-template/game-import.js, rebuilt in zzz-r2-1219f-b.js §5. Owner 12-17:
// importing an outside game is its own entry (模板 → ＋ → 导入游戏), separate from 发布玩法模板. Revolut layout: large
// left title, small grey group labels over dark grouped cards (游戏来源: 粘贴链接 / 扫描二维码 / 从「文件」选择),
// fine print under each card, 150 × 200 cover beside 72 × 128 screenshots, label · value rows, one white pill docked
// at the bottom. Owner #50: both linking an external game and uploading a package — 粘贴链接 opens an inline link
// field, 从「文件」选择 the system document picker. Category pop-up follows the mini-program choice sheet.
// Flow: 选来源 → 读取 / 安全检查 → 检查结果 → 信息 → 确认导入 → 已放进「我的游戏」→ 用它做玩法模板.
// Fixture-driven (no live import provider yet): nothing here writes to the server.

// MARK: - Fixtures

struct GameImportOption: Equatable {
    var icon: String
    var name: CheinCopy
    var note: CheinCopy?
}

struct GameImportGroup {
    var title: CheinCopy
    var icon: String
    var items: [GameImportOption]
}

/// 分类: one item of one group (`解谜 · 线索推理`).
struct GameImportCategory: Equatable {
    var group: Int
    var item: Int

    var groupTitle: CheinCopy { GameImportFixture.categories[group].title }

    var label: CheinCopy {
        let g = GameImportFixture.categories[group]
        let n = g.items[item].name
        return CheinCopy(zh: "\(g.title.zh) · \(n.zh)", en: "\(g.title.en) · \(n.en)")
    }
}

struct GameImportUpload: Equatable {
    enum Kind: Int, CaseIterable { case link, scan, file }
    enum Source: Equatable { case clipboard, typed, camera, files, icloud, recent }

    var kind: Kind
    var source: Source
    var value: String

    static let sample = GameImportUpload(kind: .link, source: .clipboard, value: "https://games.example.com/night-walk")
    static let broken = GameImportUpload(kind: .link, source: .clipboard, value: "https://games.example.com/broken")
}

struct GameImportDraft: Equatable {
    var name = ""
    var category: GameImportCategory?
    var desc = ""
    var cover: String?
    var shots: [String] = []
    var upload: GameImportUpload?

    /// Every field marked * (名称, 分类, 简介, 封面).
    var filled: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && category != nil
            && !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && cover != nil
    }
}

enum GameImportFixture {
    static let nameLimit = 20
    static let descLimit = 200
    static let shotLimit = 6
    static let cover = "fe-night.jpg"
    static let size = "4.2 MB"
    static let age = "12+"
    static let shots = ["gameplay/cover-9914301.jpg", "gameplay/cover-9914001.jpg", "shanghai-slice.jpg"]
    static let shotPool = shots + ["fe-night.jpg", "city-camera.jpg", "home-bg.jpg"]

    static let categories: [GameImportGroup] = [
        GameImportGroup(title: CheinCopy(zh: "解谜", en: "Puzzle"), icon: "sparkles", items: [
            GameImportOption(icon: "sparkles", name: CheinCopy(zh: "密室解谜", en: "Escape room"), note: CheinCopy(zh: "在场景里找机关、开锁", en: "Find switches and open locks")),
            GameImportOption(icon: "sparkles", name: CheinCopy(zh: "线索推理", en: "Clue deduction"), note: CheinCopy(zh: "收集线索推出答案", en: "Collect clues to work out the answer")),
            GameImportOption(icon: "sparkles", name: CheinCopy(zh: "拼图", en: "Jigsaw"), note: CheinCopy(zh: "拼出完整的画面", en: "Piece the picture together"))
        ]),
        GameImportGroup(title: CheinCopy(zh: "答题", en: "Answer"), icon: "info.circle", items: [
            GameImportOption(icon: "info.circle", name: CheinCopy(zh: "知识问答", en: "Trivia"), note: CheinCopy(zh: "回答和地点有关的问题", en: "Answer questions about the place")),
            GameImportOption(icon: "info.circle", name: CheinCopy(zh: "猜地点", en: "Guess the place"), note: CheinCopy(zh: "看图猜是城市哪里", en: "Guess where in the city a photo was taken"))
        ]),
        GameImportGroup(title: CheinCopy(zh: "寻宝", en: "Treasure hunt"), icon: "mappin", items: [
            GameImportOption(icon: "mappin", name: CheinCopy(zh: "定向寻宝", en: "Orienteering hunt"), note: CheinCopy(zh: "按地图走到点位", en: "Follow the map to each spot")),
            GameImportOption(icon: "mappin", name: CheinCopy(zh: "拍照打卡", en: "Photo check-in"), note: CheinCopy(zh: "在指定机位拍一张", en: "Take a shot from the marked spot"))
        ]),
        GameImportGroup(title: CheinCopy(zh: "剧情", en: "Story"), icon: "bubble.left", items: [
            GameImportOption(icon: "bubble.left", name: CheinCopy(zh: "互动剧情", en: "Interactive story"), note: CheinCopy(zh: "每个选择走向不同结局", en: "Each choice leads to a different ending")),
            GameImportOption(icon: "bubble.left", name: CheinCopy(zh: "角色扮演", en: "Role play"), note: CheinCopy(zh: "扮演角色完成任务", en: "Play a role to finish tasks"))
        ]),
        GameImportGroup(title: CheinCopy(zh: "休闲", en: "Casual"), icon: "play", items: [
            GameImportOption(icon: "play", name: CheinCopy(zh: "小游戏", en: "Mini game"), note: CheinCopy(zh: "一两分钟就能玩一局", en: "A round takes a minute or two")),
            GameImportOption(icon: "play", name: CheinCopy(zh: "节奏", en: "Rhythm"), note: CheinCopy(zh: "跟着节拍点击", en: "Tap to the beat"))
        ])
    ]

    /// 游戏来源 kinds once chosen: the icon of the source row and its grey line (链接 · 二维码 · 文件).
    static let sourceKinds: [(kind: GameImportUpload.Kind, title: CheinCopy, icon: String)] = [
        (.link, CheinCopy(zh: "链接", en: "Link"), "link"),
        (.scan, CheinCopy(zh: "二维码", en: "QR code"), "qrcode"),
        (.file, CheinCopy(zh: "文件", en: "File"), "doc")
    ]

    static func sourceKind(_ kind: GameImportUpload.Kind) -> (title: CheinCopy, icon: String) {
        let hit = sourceKinds.first(where: { $0.kind == kind }) ?? sourceKinds[0]
        return (hit.title, hit.icon)
    }

    static func sample(_ lang: CheinLang) -> GameImportDraft {
        GameImportDraft(
            name: CheinCopy(zh: "夜行外滩", en: "Night on the Bund").text(lang),
            category: GameImportCategory(group: 0, item: 1),
            desc: CheinCopy(
                zh: "跟着线索走过外滩的夜色，在老建筑之间找出藏起来的钟声。适合 2–4 人边走边玩，大约 40 分钟。",
                en: "Follow the clues through the Bund at night and find the chime hidden among the old buildings. For 2–4 people on the move, about 40 minutes."
            ).text(lang),
            cover: cover,
            shots: shots
        )
    }

    /// The prototype's per-state seed.
    static func seed(_ state: String, _ lang: CheinLang) -> GameImportDraft {
        switch state {
        case "filled", "done":
            return sample(lang)
        case "reading", "checking", "ready", "confirm":
            var d = sample(lang)
            d.upload = .sample
            return d
        case "failed":
            var d = sample(lang)
            d.upload = .broken
            return d
        default:
            return GameImportDraft()
        }
    }
}

enum GameImportCopy {
    static let title = CheinCopy(zh: "导入游戏", en: "Import game")
    static let source = CheinCopy(zh: "游戏来源", en: "Source")
    static let pasteLink = CheinCopy(zh: "粘贴链接", en: "Paste a link")
    static let pasteLinkDetail = CheinCopy(zh: "网页小游戏的地址", en: "Web game address")
    static let scanQR = CheinCopy(zh: "扫描二维码", en: "Scan a QR code")
    static let scanQRDetail = CheinCopy(zh: "扫电脑上的导出页", en: "From the export page on your computer")
    static let fromFiles = CheinCopy(zh: "从「文件」选择", en: "Choose from Files")
    static let fromFilesDetail = CheinCopy(zh: "压缩包 · 最大 50MB", en: "Zip · up to 50 MB")
    static let rights = CheinCopy(zh: "只能导入你有权发布的游戏", en: "Only import games you have the rights to")
    static let changeSource = CheinCopy(zh: "换一个来源", en: "Change source")
    static let removeSource = CheinCopy(zh: "移除来源", en: "Remove source")
    static let linkPrompt = CheinCopy(zh: "粘贴或输入游戏链接", en: "Paste or type the game link")
    static let read = CheinCopy(zh: "读取游戏", en: "Read the game")
    static let safety = CheinCopy(zh: "安全检查", en: "Safety check")
    static let phone = CheinCopy(zh: "适配手机", en: "Fit to phone")
    static let inProgress = CheinCopy(zh: "进行中", en: "In progress")
    static let canImport = CheinCopy(zh: "可以导入", en: "Ready")
    static let unreadable = CheinCopy(zh: "读不出来", en: "Unreadable")
    static let failFoot = CheinCopy(zh: "链接打不开，或文件已损坏", en: "The link won't open or the file is damaged")
    static let checks = CheinCopy(zh: "检查结果", en: "Checks")
    static let statGame = CheinCopy(zh: "网页游戏", en: "Web game")
    static let statAge = CheinCopy(zh: "适合年龄", en: "Age")
    static let statLinks = CheinCopy(zh: "外部跳转", en: "Outside links")
    static let safetyPassed = CheinCopy(zh: "安全检查通过", en: "Safety check passed")
    static let safetyPassedDetail = CheinCopy(zh: "没有外部跳转和付费入口", en: "No outside links or payments")
    static let location = CheinCopy(zh: "会用到定位", en: "Uses location")
    static let locationDetail = CheinCopy(zh: "玩家可以拒绝", en: "Players can say no")
    static let trial = CheinCopy(zh: "试玩一下", en: "Try it")
    static let trialDetail = CheinCopy(zh: "和玩家看到的一样", en: "Exactly what players see")
    static let trialOpened = CheinCopy(zh: "打开试玩", en: "Opening the trial")
    static let details = CheinCopy(zh: "游戏信息", en: "Game info")
    static let addCover = CheinCopy(zh: "添加封面", en: "Add a cover")
    static let changeCover = CheinCopy(zh: "更换封面", en: "Change cover")
    static let change = CheinCopy(zh: "更换", en: "Change")
    static let coverUploaded = CheinCopy(zh: "封面已更新", en: "Cover updated")
    static let shot = CheinCopy(zh: "截图", en: "Shot")
    static let addShot = CheinCopy(zh: "添加截图", en: "Add a screenshot")
    static let shotDeleted = CheinCopy(zh: "已删除截图", en: "Screenshot removed")
    static let name = CheinCopy(zh: "名称", en: "Name")
    static let namePrompt = CheinCopy(zh: "给游戏起个名字", en: "Name your game")
    static let category = CheinCopy(zh: "分类", en: "Category")
    static let categoryPrompt = CheinCopy(zh: "选择分类", en: "Category")
    static let choose = CheinCopy(zh: "选择", en: "Choose")
    static let desc = CheinCopy(zh: "简介", en: "Description")
    static let descPrompt = CheinCopy(zh: "怎么玩、适合谁、玩多久", en: "How to play, who it's for, how long")
    static let required = CheinCopy(zh: "封面、名称、分类、简介必填", en: "Cover, name, category and description are required")
    static let confirmMessage = CheinCopy(zh: "审核通过前只有你能看到", en: "Only you can see it until it's approved")
    static let confirm = CheinCopy(zh: "导入", en: "Import")
    static let failTitle = CheinCopy(zh: "这个游戏读不出来", en: "Couldn't read this game")
    static let failMessage = CheinCopy(zh: "换一个链接或文件再试", en: "Try another link or file")
    static let tryAnother = CheinCopy(zh: "换一个", en: "Try another")
    static let doneTitle = CheinCopy(zh: "已放进「我的游戏」", en: "Added to My games")
    static let doneDetail = CheinCopy(zh: "审核通常在 1 个工作日内完成，通过后会通知你", en: "Review usually takes 1 working day. We'll let you know")
    static let inReview = CheinCopy(zh: "审核中 · 只有你能看到", en: "In review · Only you can see it")
    static let makeTemplate = CheinCopy(zh: "用它做玩法模板", en: "Make a gameplay template with it")
    static let leave = CheinCopy(zh: "退出", en: "Leave")
    static let pasted = CheinCopy(zh: "已粘贴链接", en: "Link pasted")
    static let scanned = CheinCopy(zh: "已识别二维码", en: "QR code recognised")
    static let signedOutTitle = CheinCopy(zh: "登录后查看", en: "Log in to view")
    static let signedOutDetail = CheinCopy(zh: "登录后导入你自己做的游戏", en: "Sign in to import a game you made")
    static let login = CheinCopy(zh: "登录", en: "Log in")

    static func confirmTitle(_ name: String) -> CheinCopy {
        CheinCopy(zh: "导入「\(name)」？", en: "Import \"\(name)\"?")
    }

    static func deleteShot(_ index: Int) -> CheinCopy {
        CheinCopy(zh: "删除截图 \(index)", en: "Remove screenshot \(index)")
    }
}

// MARK: - Screen

private enum GameImportSheet: String, Identifiable {
    case category
    var id: String { rawValue }
}

private enum GameImportField: Hashable { case name, desc, link }

struct GameImportScreen: View {
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @State private var phase: String
    @State private var draft: GameImportDraft
    @State private var touched = false
    @State private var sheet: GameImportSheet?
    @State private var importing = false
    @State private var toast: CheinCopy?
    @State private var toastSeq = 0
    @State private var passed = 0
    @State private var failures = 0
    @State private var taps = 0
    @State private var pushed: L18Route?
    @State private var opened: String?
    @FocusState private var focus: GameImportField?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _draft = State(initialValue: GameImportFixture.seed(state, .zh))
    }

    private var busy: Bool { phase == "reading" || phase == "checking" }
    private var checked: Bool { phase == "ready" || phase == "confirm" }
    private var canImport: Bool { checked && draft.filled }
    private var typingLink: Bool {
        guard let up = draft.upload else { return false }
        return up.kind == .link && up.source == .typed && !busy && !checked
    }
    private var overlayShown: Bool { phase == "confirm" || phase == "failed" }
    private var motion: Animation? { reduceMotion ? nil : CheinMotion.push }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                nav
                if !CheinData.showsSample("game-import") {
                    // Reading, checking and importing are prototype timers; there is no import endpoint yet.
                    CheinUnavailable(actionTitle: L18Copy.back) { leave() }
                    Spacer(minLength: 0)
                } else if phase == "signed-out" {
                    L18TopicEdStateBox(
                        icon: "person",
                        title: GameImportCopy.signedOutTitle,
                        detail: GameImportCopy.signedOutDetail,
                        button: GameImportCopy.login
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
                    title: GameImportCopy.confirmTitle(draft.name),
                    message: GameImportCopy.confirmMessage,
                    confirm: GameImportCopy.confirm,
                    cancel: L18Copy.cancel,
                    danger: false,
                    onConfirm: { go("done") },
                    onCancel: { go("ready") }
                )
            }
            if phase == "failed" {
                CheinAlertHost(
                    GameImportCopy.failTitle.text(lang),
                    message: GameImportCopy.failMessage.text(lang),
                    actions: [CheinPopupAction(GameImportCopy.tryAnother.text(lang)) { removeSource() }],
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
            case .category:
                GameImportCategorySheet(initial: draft.category) { pick in
                    draft.category = pick
                    touched = true
                    sheet = nil
                }
            }
        }
        // 从「文件」选择: the system document picker (Files, iCloud Drive, recents).
        .fileImporter(isPresented: $importing, allowedContentTypes: [.zip, .archive]) { result in
            guard case .success(let url) = result else { return }
            draft.upload = GameImportUpload(kind: .file, source: .files, value: url.lastPathComponent)
            touched = true
            go("reading")
        }
        .l18SwipeGuard(sheet == nil && !overlayShown)
        .onAppear {
            if !touched { draft = GameImportFixture.seed(phase, lang) }
        }
        .onChange(of: state) { _, new in
            phase = new
            touched = false
            draft = GameImportFixture.seed(new, lang)
        }
        .onChange(of: draft.name) { _, value in
            if value.count > GameImportFixture.nameLimit { draft.name = String(value.prefix(GameImportFixture.nameLimit)) }
        }
        .onChange(of: draft.desc) { _, value in
            if value.count > GameImportFixture.descLimit { draft.desc = String(value.prefix(GameImportFixture.descLimit)) }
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
        .accessibilityIdentifier(opened ?? "game-import")
        .l18Push($pushed)
    }

    // MARK: Flow

    /// 正在读取 → 正在检查 → 可以导入 (or the failure alert for a link that cannot be read).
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
            let broken = draft.upload?.value.contains("broken") == true
            if broken { failures += 1 }
            go(broken ? "failed" : "checking")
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
            draft.upload = GameImportUpload(kind: .link, source: .typed, value: "")
            touched = true
            phase = "filled"
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            focus = .link
        }
    }

    /// 扫描二维码: no camera scanner in this package yet; the fixture reads the sample export link.
    private func scanCode() {
        taps += 1
        focus = nil
        draft.upload = GameImportUpload(kind: .scan, source: .camera, value: GameImportUpload.sample.value)
        touched = true
        say(GameImportCopy.scanned)
        go("reading")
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

    // MARK: Form

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heading(GameImportCopy.title)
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
                GameImportPill(title: GameImportCopy.title, primary: true, enabled: canImport, haptic: .medium) {
                    if canImport { go("confirm") }
                }
            }
        }
    }

    // MARK: 游戏来源

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            GameImportGroupLabel(copy: GameImportCopy.source, first: true)
            if let up = draft.upload, typingLink {
                linkEntry(up)
                    .transition(.opacity)
            } else if let up = draft.upload {
                chosenSource(up)
                    .transition(.opacity)
                if phase == "failed" {
                    GameImportFootnote(text: Text(GameImportCopy.failFoot.text(lang)), bad: true)
                }
            } else {
                GameImportGroupCard {
                    sourceOption("link", tint: CheinColor.accent, GameImportCopy.pasteLink, GameImportCopy.pasteLinkDetail) { pasteLink() }
                    GameImportRowDivider(inset: GameImportRowLabel.textInset)
                    sourceOption("qrcode", tint: nil, GameImportCopy.scanQR, GameImportCopy.scanQRDetail) { scanCode() }
                    GameImportRowDivider(inset: GameImportRowLabel.textInset)
                    sourceOption("doc", tint: nil, GameImportCopy.fromFiles, GameImportCopy.fromFilesDetail) { chooseFile() }
                }
                .transition(.opacity)
                GameImportFootnote(text: Text(GameImportCopy.rights.text(lang)))
            }
        }
    }

    private func sourceOption(_ icon: String, tint: Color?, _ title: CheinCopy, _ detail: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            GameImportRowLabel(icon: icon, tint: tint, title: Text(title.text(lang)), subtitle: Text(detail.text(lang)), chevron: true)
        }
        .buttonStyle(GameImportRowStyle())
    }

    /// The chosen source as one row (tap → 换一个来源), with the reading steps below it while busy.
    private func chosenSource(_ up: GameImportUpload) -> some View {
        let kind = GameImportFixture.sourceKind(up.kind)
        let shown = up.value.replacingOccurrences(of: #"^https?://"#, with: "", options: .regularExpression)
        let status: GameImportStatus? = phase == "failed"
            ? GameImportStatus(color: CheinColor.destructive, copy: GameImportCopy.unreadable)
            : checked ? GameImportStatus(color: CheinColor.success, copy: GameImportCopy.canImport) : nil
        let reading = phase == "reading"
        return GameImportGroupCard {
            Menu {
                Button { pasteLink() } label: { Label(GameImportCopy.pasteLink.text(lang), systemImage: "link") }
                Button { scanCode() } label: { Label(GameImportCopy.scanQR.text(lang), systemImage: "qrcode") }
                Button { chooseFile() } label: { Label(GameImportCopy.fromFiles.text(lang), systemImage: "doc") }
                Button(role: .destructive) { removeSource() } label: { Label(GameImportCopy.removeSource.text(lang), systemImage: "trash") }
            } label: {
                GameImportRowLabel(icon: kind.icon, tint: nil, title: Text(verbatim: shown), subtitle: Text(kind.title.text(lang)), chevron: !busy, status: status)
            }
            .menuIndicator(.hidden)
            .tint(CheinColor.textPrimary)
            .disabled(busy)
            .accessibilityHint(GameImportCopy.changeSource.text(lang))
            if busy {
                GameImportRowDivider(inset: GameImportRowLabel.textInset)
                GameImportStepRow(step: reading ? .running : .done, title: GameImportCopy.read)
                GameImportRowDivider(inset: GameImportStepRow.textInset)
                GameImportStepRow(step: reading ? .waiting : .running, title: GameImportCopy.safety)
                GameImportRowDivider(inset: GameImportStepRow.textInset)
                GameImportStepRow(step: .waiting, title: GameImportCopy.phone)
            }
        }
        .animation(motion, value: phase)
    }

    private func linkEntry(_ up: GameImportUpload) -> some View {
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
                    TextField("", text: link, prompt: prompt(GameImportCopy.linkPrompt))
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
                        .accessibilityLabel(GameImportCopy.linkPrompt.text(lang))
                    Button(L18Copy.cancel.text(lang)) { removeSource() }
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .buttonStyle(.plain)
                        .frame(minHeight: CheinHit.minimum)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight + 8)
            }
            GameImportPill(title: GameImportCopy.read, primary: false, enabled: ready, haptic: .light) {
                focus = nil
                go("reading")
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s - 2)
            GameImportFootnote(text: Text(GameImportCopy.rights.text(lang)))
        }
    }

    // MARK: 检查结果

    private var checksSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            GameImportGroupLabel(copy: GameImportCopy.checks)
            GameImportStats(items: [
                GameImportStat(value: "4.2", unit: "MB", label: GameImportCopy.statGame),
                GameImportStat(value: GameImportFixture.age, unit: nil, label: GameImportCopy.statAge),
                GameImportStat(value: "0", unit: nil, label: GameImportCopy.statLinks)
            ])
            GameImportGroupCard {
                GameImportRowLabel(icon: "checkmark.shield", tint: CheinColor.success, title: Text(GameImportCopy.safetyPassed.text(lang)), subtitle: Text(GameImportCopy.safetyPassedDetail.text(lang)))
                    .accessibilityElement(children: .combine)
                GameImportRowDivider(inset: GameImportRowLabel.textInset)
                GameImportRowLabel(icon: "mappin", tint: nil, title: Text(GameImportCopy.location.text(lang)), subtitle: Text(GameImportCopy.locationDetail.text(lang)))
                    .accessibilityElement(children: .combine)
                GameImportRowDivider(inset: GameImportRowLabel.textInset)
                Button {
                    taps += 1
                    say(GameImportCopy.trialOpened)
                } label: {
                    GameImportRowLabel(icon: "play", tint: nil, title: Text(GameImportCopy.trial.text(lang)), subtitle: Text(GameImportCopy.trialDetail.text(lang)), chevron: true)
                }
                .buttonStyle(GameImportRowStyle())
            }
            .padding(.top, CheinSpace.side)
        }
    }

    // MARK: 游戏信息

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            GameImportGroupLabel(copy: GameImportCopy.details)
            HStack(alignment: .center, spacing: CheinRadius.s - 2) {
                GameImportCoverTile(
                    path: draft.cover,
                    icon: "camera.fill",
                    add: GameImportCopy.addCover,
                    change: GameImportCopy.change,
                    label: draft.cover == nil ? GameImportCopy.addCover : GameImportCopy.changeCover
                ) {
                    draft.cover = GameImportFixture.cover
                    touched = true
                    taps += 1
                    say(GameImportCopy.coverUploaded)
                }
                .disabled(busy)
                shotStrip
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
            GameImportGroupCard {
                HStack(spacing: CheinRadius.s) {
                    GameImportRowTitle(copy: GameImportCopy.name)
                    TextField("", text: $draft.name, prompt: prompt(GameImportCopy.namePrompt))
                        .focused($focus, equals: .name)
                        .submitLabel(.next)
                        .onSubmit { focus = .desc }
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .tint(CheinColor.textPrimary)
                        .accessibilityLabel(GameImportCopy.name.text(lang))
                        .onChange(of: draft.name) { _, _ in touched = true }
                    Text(verbatim: "\(draft.name.count)/\(GameImportFixture.nameLimit)")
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
                    sheet = .category
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        GameImportRowTitle(copy: GameImportCopy.category)
                        Spacer(minLength: CheinRadius.xs)
                        Text((draft.category?.label ?? GameImportCopy.choose).text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(draft.category == nil ? CheinColor.textTertiary : CheinColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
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
                .accessibilityLabel(GameImportCopy.category.text(lang))
                .accessibilityValue((draft.category?.label ?? GameImportCopy.choose).text(lang))
                GameImportRowDivider()
                ZStack(alignment: .topLeading) {
                    if draft.desc.isEmpty {
                        Text(GameImportCopy.descPrompt.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textTertiary)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.vertical, CheinRadius.s + 2)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    TextEditor(text: $draft.desc)
                        .focused($focus, equals: .desc)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .tint(CheinColor.textPrimary)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, CheinSpace.side - 5)
                        .padding(.vertical, CheinRadius.xs - 2)
                        .accessibilityLabel(GameImportCopy.desc.text(lang))
                        .onChange(of: draft.desc) { _, _ in touched = true }
                }
                .frame(minHeight: 96, alignment: .topLeading)
                .disabled(busy)
            }
            GameImportFootnote(text: detailsFoot)
        }
    }

    /// `0/200 · 封面、名称、分类、简介必填` (the red half only while something is missing).
    private var detailsFoot: Text {
        let count = Text(verbatim: "\(draft.desc.count)/\(GameImportFixture.descLimit)")
        guard !draft.filled else { return count }
        return count + Text(verbatim: " · ") + Text(GameImportCopy.required.text(lang)).foregroundStyle(CheinColor.destructive)
    }

    private var shotStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(Array(draft.shots.enumerated()), id: \.offset) { index, path in
                    Button {
                        _ = withAnimation(motion) { draft.shots.remove(at: index) }
                        touched = true
                        taps += 1
                        say(GameImportCopy.shotDeleted)
                    } label: {
                        CheinPicture(path)
                            .frame(width: 72, height: 128)
                            .clipShape(CheinRadius.continuous(CheinRadius.s + 2))
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: "xmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: 20, height: 20)
                                    .background(CheinColor.primaryText.opacity(0.6), in: Circle())
                                    .padding(6)
                            }
                    }
                    .buttonStyle(L18PressStyle())
                    .accessibilityLabel(GameImportCopy.deleteShot(index + 1).text(lang))
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
                if draft.shots.count < GameImportFixture.shotLimit {
                    Button {
                        let pool = GameImportFixture.shotPool
                        withAnimation(motion) { draft.shots.append(pool[draft.shots.count % pool.count]) }
                        touched = true
                        taps += 1
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "plus").font(.chein(.title3))
                            Text(GameImportCopy.shot.text(lang)).font(.chein(.caption, weight: .medium))
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: 72, height: 128)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s + 2))
                    }
                    .buttonStyle(L18PressStyle())
                    .accessibilityLabel(GameImportCopy.addShot.text(lang))
                }
            }
        }
        .disabled(busy)
    }

    private func prompt(_ copy: CheinCopy) -> Text {
        Text(copy.text(lang)).foregroundStyle(CheinColor.textTertiary)
    }

    // MARK: Done

    private var donePage: some View {
        let category = draft.category ?? GameImportCategory(group: 0, item: 1)
        let name = draft.name.isEmpty ? GameImportFixture.sample(lang).name : draft.name
        return ScrollView {
            VStack(spacing: 0) {
                Image(systemName: "checkmark")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.accent)
                    .frame(width: 84, height: 84)
                    .background(CheinColor.surface, in: Circle())
                    .padding(.bottom, CheinSpace.side + 6)
                    .accessibilityHidden(true)
                heading(GameImportCopy.doneTitle, GameImportCopy.doneDetail, center: true)
                HStack(spacing: CheinRadius.s + 2) {
                    CheinPicture(draft.cover ?? GameImportFixture.cover)
                        .frame(width: 64, height: 64)
                        .clipShape(CheinRadius.continuous(CheinRadius.m))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(1)
                        Text(category.groupTitle.text(lang) + " · " + GameImportCopy.inReview.text(lang))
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
                    GameImportPill(title: GameImportCopy.makeTemplate, primary: true, enabled: true, haptic: .medium) {
                        opened = CheinLink.to("template-editor")
                        pushed = L18Route("template-editor", params: ["game": "import"])
                    }
                    GameImportPill(title: L18Copy.done, primary: false, enabled: true, haptic: .light) { leave() }
                }
            }
        }
    }
}

// MARK: - Grouped rows (shared with 导入 AR 模型)

/// `.tb-h`: small grey group label above a card (16 pt in from the card edge).
struct GameImportGroupLabel: View {
    var copy: CheinCopy
    var first = false

    var body: some View {
        L18Label(copy: copy, style: .footnote, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, first ? CheinSpace.side + 4 : 28)
            .padding(.bottom, CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.tb-f`: fine print under a card; `bad` turns it red.
struct GameImportFootnote: View {
    var text: Text
    var bad = false

    var body: some View {
        text
            .font(.chein(.footnote))
            .foregroundStyle(bad ? CheinColor.destructive : CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinRadius.xs)
    }
}

/// `.r2-list`: one dark grouped card, 16 pt side margins.
struct GameImportGroupCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// Hairline between rows of a grouped card, inset to the row text.
struct GameImportRowDivider: View {
    var inset: CGFloat = CheinSpace.side

    var body: some View {
        Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, inset)
    }
}

/// `.r2-lead.ic`: 40 pt rounded icon tile; a tint colours the glyph and washes the tile.
struct GameImportIconTile: View {
    var icon: String
    var tint: Color?

    var body: some View {
        Image(systemName: icon)
            .font(.chein(.body, weight: .medium))
            .foregroundStyle(tint ?? CheinColor.textPrimary)
            .frame(width: 40, height: 40)
            .background((tint ?? CheinColor.textPrimary).opacity(tint == nil ? 0.1 : 0.18), in: CheinRadius.continuous(CheinRadius.s - 2))
    }
}

/// Coloured dot + word at the trailing edge of a row (`R.dot`).
struct GameImportStatus {
    var color: Color
    var copy: CheinCopy
}

/// `.r2-row`: icon tile, bold title over a grey line, optional status and chevron.
struct GameImportRowLabel: View {
    @Environment(\.cheinLang) private var lang
    var icon: String?
    var tint: Color?
    var title: Text
    var subtitle: Text?
    var chevron = false
    var status: GameImportStatus?

    /// Leading inset of the hairline under an icon row (side + tile + gap).
    static let textInset: CGFloat = CheinSpace.side + 40 + CheinRadius.s

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            if let icon {
                GameImportIconTile(icon: icon, tint: tint)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                title
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let subtitle {
                    subtitle
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            if let status {
                HStack(spacing: 6) {
                    Circle().fill(status.color).frame(width: 8, height: 8)
                    Text(status.copy.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 8, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// `.tb-tfl`: the left label of a label · value row (17 pt regular, 72 pt column).
struct GameImportRowTitle: View {
    var copy: CheinCopy

    var body: some View {
        L18Label(copy: copy, style: .body)
            .lineLimit(1)
            .frame(minWidth: 72, alignment: .leading)
    }
}

/// `.tb-step`: check / spinner / clock + bold title, 56 pt tall.
struct GameImportStepRow: View {
    @Environment(\.cheinLang) private var lang
    enum Step { case done, running, waiting }
    var step: Step
    var title: CheinCopy

    static let textInset: CGFloat = CheinSpace.side + 28 + CheinRadius.s

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Group {
                switch step {
                case .done:
                    Image(systemName: "checkmark").foregroundStyle(CheinColor.success)
                case .running:
                    GameImportSpinner()
                        .accessibilityLabel(GameImportCopy.inProgress.text(lang))
                case .waiting:
                    Image(systemName: "clock").foregroundStyle(CheinColor.textTertiary)
                }
            }
            .font(.chein(.body, weight: .semibold))
            .frame(width: 28, height: 28)
            L18Label(copy: title, style: .body, weight: .semibold, color: step == .waiting ? CheinColor.textSecondary : CheinColor.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }
}

/// One tile of `R.stats`: big value (+ unit) over a grey label.
struct GameImportStat {
    var value: String
    var unit: String?
    var label: CheinCopy
}

/// `R.stats(cols: 3)`: equal tiles side by side.
struct GameImportStats: View {
    @Environment(\.cheinLang) private var lang
    var items: [GameImportStat]

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(verbatim: item.value)
                            .font(.chein(.title2, weight: .bold).monospacedDigit())
                            .foregroundStyle(CheinColor.textPrimary)
                        if let unit = item.unit {
                            Text(verbatim: unit)
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    Text(item.label.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinRadius.s + 2)
                .padding(.vertical, CheinRadius.s + 2)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.tb-covb`: 150 × 200 cover tile — camera + 添加封面 when empty, the picture with a 更换 chip when set.
struct GameImportCoverTile: View {
    @Environment(\.cheinLang) private var lang
    var path: String?
    var icon: String
    var add: CheinCopy
    var change: CheinCopy
    var label: CheinCopy
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                CheinColor.surface
                if let path {
                    CheinPicture(path)
                    Label(change.text(lang), systemImage: "camera")
                        .font(.chein(.caption, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s - 2)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
                        .padding(CheinRadius.s + 2)
                } else {
                    VStack(spacing: CheinRadius.xs) {
                        Image(systemName: icon).font(.chein(.title2))
                        Text(add.text(lang)).font(.chein(.subhead, weight: .medium))
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 150, height: 200)
            .clipShape(CheinRadius.continuous(CheinRadius.card + 2))
            .contentShape(CheinRadius.continuous(CheinRadius.card + 2))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .accessibilityLabel(label.text(lang))
    }
}

/// Bottom dock: one action pinned over the page with a fade behind it (`R.cta`).
struct GameImportDock<Buttons: View>: View {
    @ViewBuilder var buttons: () -> Buttons

    var body: some View {
        buttons()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs)
            .background {
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground.opacity(0), location: 0),
                        .init(color: CheinColor.ground.opacity(0.92), location: 0.3),
                        .init(color: CheinColor.ground, location: 0.55)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
    }
}

// MARK: - Pieces

/// Row highlight for tappable grouped rows (`.r2-row.tap:active`).
struct GameImportRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.secondaryFill.opacity(configuration.isPressed ? 0.4 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// White (primary) or grey (secondary) pill; disabled = grey with tertiary text (`.gi-bar .btn:disabled`).
struct GameImportPill: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var primary: Bool
    var enabled: Bool
    var haptic: CheinHaptic
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(enabled ? (primary ? CheinColor.primaryText : CheinColor.textPrimary) : CheinColor.textTertiary)
                .frame(maxWidth: .infinity, minHeight: primary ? 56 : CheinSpace.cta)
                .background(enabled && primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L18PressStyle())
        .disabled(!enabled)
        .animation(CheinMotion.glass, value: enabled)
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.gi-row .spin`: 20 pt ring with a white head; holds still under Reduce Motion.
struct GameImportSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turning = false

    var body: some View {
        ZStack {
            Circle().stroke(CheinColor.secondaryFill, lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: 0.25)
                .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(turning ? 360 : 0))
        }
        .frame(width: 20, height: 20)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) { turning = true }
        }
    }
}

// MARK: - Choice sheets (mini-program 选择玩法 pattern)

/// 退出 · title · 完成.
struct GameImportSheetHeader: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var canFinish: Bool
    var onLeave: () -> Void
    var onDone: () -> Void

    var body: some View {
        ZStack {
            L18Label(copy: title, style: .body, weight: .bold, align: .center)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button(GameImportCopy.leave.text(lang), action: onLeave)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                Spacer(minLength: 0)
                Button(L18Copy.done.text(lang), action: onDone)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(canFinish ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .frame(minHeight: CheinHit.minimum)
                    .disabled(!canFinish)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs)
    }
}

/// Category tags that scroll sideways, an icon before each label; the chosen tag is white.
struct GameImportTags: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var tabs: [(title: CheinCopy, icon: String)]
    @Binding var selection: Int

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(tabs.indices, id: \.self) { index in
                        let on = index == selection
                        Button {
                            withAnimation(reduceMotion ? nil : CheinMotion.glass) { selection = index }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tabs[index].icon).font(.chein(.footnote, weight: .semibold))
                                Text(tabs[index].title.text(lang)).font(.chein(.subhead, weight: .semibold))
                            }
                            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                            .padding(.horizontal, CheinRadius.s + 2)
                            .frame(minHeight: 38)
                            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(L18PressStyle())
                        .id(index)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, CheinSpace.side + 2)
            }
            .onAppear { reader.scrollTo(selection, anchor: .center) }
        }
        .padding(.bottom, CheinRadius.s + 2)
        .cheinHaptic(.selection, trigger: selection)
    }
}

/// Option rows: icon tile + name + note + check circle.
struct GameImportOptionList: View {
    @Environment(\.cheinLang) private var lang
    var options: [GameImportOption]
    var isOn: (Int) -> Bool
    var onPick: (Int) -> Void
    @State private var picks = 0

    var body: some View {
        VStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let on = isOn(index)
                if index > 0 {
                    Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5).padding(.leading, 70)
                }
                Button {
                    picks += 1
                    onPick(index)
                } label: {
                    HStack(spacing: CheinRadius.s + 2) {
                        Image(systemName: option.icon)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: 40, height: 40)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            L18Label(copy: option.name, style: .body, weight: .semibold)
                            if let note = option.note {
                                L18Label(copy: note, style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        Spacer(minLength: 0)
                        ZStack {
                            Circle().strokeBorder(on ? CheinColor.primaryFill : CheinColor.textTertiary, lineWidth: 1.5)
                            if on {
                                Circle().fill(CheinColor.primaryFill)
                                Image(systemName: "checkmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: 22, height: 22)
                        .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.s)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(GameImportRowStyle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card - 2))
        .clipShape(CheinRadius.continuous(CheinRadius.card - 2))
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: picks)
    }
}

/// Native sheet whose detent follows its content's height (also while switching tabs).
struct GameImportFittedSheet<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder var content: () -> Content
    @State private var height: CGFloat = 360

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .padding(.bottom, CheinSpace.side + 2)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { new in
            guard new > 0, abs(new - height) > 0.5 else { return }
            withAnimation(reduceMotion ? nil : CheinMotion.sheet) { height = new }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(CheinColor.ground)
    }
}

private struct GameImportCategorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onDone: (GameImportCategory?) -> Void
    @State private var tab: Int
    @State private var pick: GameImportCategory?

    init(initial: GameImportCategory?, onDone: @escaping (GameImportCategory?) -> Void) {
        self.onDone = onDone
        _tab = State(initialValue: initial?.group ?? 0)
        _pick = State(initialValue: initial)
    }

    var body: some View {
        GameImportFittedSheet {
            GameImportSheetHeader(title: GameImportCopy.categoryPrompt, canFinish: pick != nil, onLeave: { dismiss() }) {
                onDone(pick)
            }
            GameImportTags(tabs: GameImportFixture.categories.map { ($0.title, $0.icon) }, selection: $tab)
            GameImportOptionList(
                options: GameImportFixture.categories[tab].items,
                isOn: { pick == GameImportCategory(group: tab, item: $0) },
                onPick: { index in
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { pick = GameImportCategory(group: tab, item: index) }
                }
            )
            .id(tab)
        }
    }
}
