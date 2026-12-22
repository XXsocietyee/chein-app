import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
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
    /// forms-1219g kit sample: only the group is named (`解谜`).
    var groupOnly = false

    var groupTitle: CheinCopy { GameImportFixture.categories[group].title }

    var label: CheinCopy {
        let g = GameImportFixture.categories[group]
        if groupOnly { return g.title }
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

    /// forms-1219g `W('game-import')` filled values: link, cover, 霓虹夜行 · 解谜 · its intro.
    static let kitLink = "https://game.example.cn/neon-walk"

    static func kitSample(_ lang: CheinLang) -> GameImportDraft {
        GameImportDraft(
            name: CheinCopy(zh: "霓虹夜行", en: "Neon Night Walk").text(lang),
            category: GameImportCategory(group: 0, item: 0, groupOnly: true),
            desc: CheinCopy(
                zh: "怎么玩：沿外滩找 8 个霓虹招牌，拍下就算过关。适合 2–4 人，约 40 分钟。",
                en: "How to play: find 8 neon signs along the Bund and photograph each one to clear it. For 2–4 people, about 40 minutes."
            ).text(lang),
            cover: cover,
            upload: GameImportUpload(kind: .link, source: .typed, value: kitLink)
        )
    }

    /// The prototype's per-state seed.
    static func seed(_ state: String, _ lang: CheinLang) -> GameImportDraft {
        switch state {
        case "f-filled", "f-loading":
            return kitSample(lang)
        case "f-error":
            var d = kitSample(lang)
            d.upload?.value = "neon-walk"
            return d
        case "f-focused":
            return GameImportDraft(upload: GameImportUpload(kind: .link, source: .typed, value: "https://game"))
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
    static let linkLabel = CheinCopy(zh: "游戏链接", en: "Game link")
    static let paste = CheinCopy(zh: "粘贴", en: "Paste")
    static let otherSources = CheinCopy(zh: "也可以扫码或从「文件」选择", en: "Or scan a code, or choose from Files")
    static let coverShort = CheinCopy(zh: "封面", en: "Cover")
    static let helpTitle = CheinCopy(zh: "怎么导入", en: "How to import")
    static let helpLink = CheinCopy(zh: "粘贴网页小游戏的地址，或扫电脑上导出页的二维码", en: "Paste the web game's address, or scan the QR code on the export page")
    static let helpFile = CheinCopy(zh: "也可以从「文件」选择压缩包，最大 50MB", en: "Or choose a zip from Files, up to 50 MB")
    static let gotIt = CheinCopy(zh: "知道了", en: "Got it")

    static func shotCount(_ count: Int, _ limit: Int) -> CheinCopy {
        CheinCopy(zh: "截图 \(count)/\(limit)", en: "Shots \(count)/\(limit)")
    }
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
    case help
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
    @FocusState private var linkFocused: Bool
    /// The link is checked after its first blur (forms-1219g validation), or at once for the f-error sample.
    @State private var linkTouched: Bool
    @State private var submitted = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _draft = State(initialValue: GameImportFixture.seed(state, .zh))
        _linkTouched = State(initialValue: state == "f-error")
    }

    private var busy: Bool { phase == "reading" || phase == "checking" }
    private var checked: Bool { phase == "ready" || phase == "confirm" }
    private var canImport: Bool { checked && draft.filled }
    private var typingLink: Bool {
        guard let up = draft.upload else { return false }
        return up.kind == .link && up.source == .typed && !busy && !checked
    }
    private var overlayShown: Bool { phase == "confirm" || phase == "failed" }
    /// The form before any check: the page's own normal / filled and the kit f-* states.
    private var formPhase: Bool { phase == "normal" || phase == "filled" || phase.hasPrefix("f-") }
    private var linkText: String { (draft.upload?.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
    private var linkError: CheinCopy? { CheinFieldRule(pattern: .url).error(for: linkText) }
    private var shownLinkError: String? { linkTouched && typingLink ? linkError?.text(lang) : nil }
    /// 导入游戏 on the typed-link form: valid link and every required field → 读取 (spinner) → 安全检查.
    private var canSubmit: Bool { formPhase && typingLink && linkError == nil && draft.filled }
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
                    // Prototype r2: the 导入游戏 large title over R.signedOut (登录后查看 · 登录).
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            heading(GameImportCopy.title)
                                .padding(.horizontal, CheinSpace.side)
                                .padding(.top, 6)
                            L18Cuv.signedOut {
                                opened = CheinLink.to("login")
                                pushed = L18Route("login")
                            }
                        }
                    }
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
            case .help:
                GameImportHelpSheet { sheet = nil }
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
            if phase == "f-focused" { focusLink() }
        }
        .onChange(of: state) { _, new in
            phase = new
            touched = false
            linkTouched = new == "f-error"
            submitted = false
            draft = GameImportFixture.seed(new, lang)
            if new == "f-focused" { focusLink() }
        }
        .onChange(of: linkFocused) { _, now in
            if !now, !linkText.isEmpty { linkTouched = true }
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
        case "f-loading" where !submitted:
            // The seeded f-loading only shows the spinner; 导入游戏 on a valid form runs the read.
            return
        case "reading", "f-loading": wait = reduceMotion ? 300_000_000 : 1_200_000_000
        case "checking": wait = reduceMotion ? 300_000_000 : 1_400_000_000
        default: return
        }
        try? await Task.sleep(nanoseconds: wait)
        guard !Task.isCancelled else { return }
        if phase == "reading" || phase == "f-loading" {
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

    private func focusLink() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            linkFocused = true
        }
    }

    /// 导入游戏: after the checks it confirms; on the form it reads the typed link (f-loading) once everything is valid.
    private func submit() {
        if canImport {
            go("confirm")
            return
        }
        linkTouched = true
        guard canSubmit else { return }
        focus = nil
        linkFocused = false
        submitted = true
        go("f-loading")
    }

    private func say(_ copy: CheinCopy) {
        toast = copy
        toastSeq += 1
    }

    private func leave() {
        opened = CheinLink.to("back")
        l18Leave(popAction, dismiss)
    }

    /// 粘贴 (游戏链接 field) / 粘贴链接 (source menu): the copied address goes into the link field and is read; with
    /// nothing copied the field takes focus so the keyboard's paste or typing can fill it.
    private func pasteLink() {
        taps += 1
        var copied: String?
        #if canImport(UIKit)
        if UIPasteboard.general.hasStrings {
            copied = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #endif
        if let copied, !copied.isEmpty {
            focus = nil
            linkFocused = false
            draft.upload = GameImportUpload(kind: .link, source: .clipboard, value: copied)
            touched = true
            say(GameImportCopy.pasted)
            go("reading")
            return
        }
        withAnimation(motion) {
            draft.upload = GameImportUpload(kind: .link, source: .typed, value: draft.upload?.value ?? "")
            touched = true
            if phase != "filled" { phase = "filled" }
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            linkFocused = true
        }
    }

    /// 扫描二维码: no camera scanner in this package yet; the fixture reads the sample export link.
    private func scanCode() {
        taps += 1
        focus = nil
        linkFocused = false
        draft.upload = GameImportUpload(kind: .scan, source: .camera, value: GameImportUpload.sample.value)
        touched = true
        say(GameImportCopy.scanned)
        go("reading")
    }

    private func chooseFile() {
        taps += 1
        focus = nil
        linkFocused = false
        importing = true
    }

    private func removeSource() {
        focus = nil
        linkFocused = false
        withAnimation(motion) {
            draft.upload = nil
            touched = true
            phase = "filled"
        }
    }

    // MARK: Chrome

    /// Back (only without the system back) and the reference's ⓘ help circle trailing. With the system bar the help
    /// sits in its trailing toolbar slot instead (see `form`).
    @ViewBuilder private var nav: some View {
        if !hasSystemBack {
            HStack {
                CheinBackButton { leave() }
                Spacer(minLength: 0)
                // The signed-out gate has no form to explain (prototype nav: back only).
                if phase != "signed-out" { L18IconButton(system: "questionmark.circle", label: CheinCopy(zh: "帮助", en: "Help")) { openHelp() } }
            }
            .padding(.horizontal, CheinRadius.xs)
            .frame(height: CheinHit.minimum)
        }
    }

    private func openHelp() {
        taps += 1
        focus = nil
        linkFocused = false
        sheet = .help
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
                // 12-20 reference: large title + one grey line, then the capsule fields (FORMS-REVOLUT kit).
                heading(GameImportCopy.title, GameImportCopy.rights)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 6)
                sourceSection
                    .padding(.top, CheinFormMetrics.titleToFirstField)
                if checked {
                    checksSection
                        .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
                }
                details
                    .padding(.top, checked ? CheinSpace.titleToContent : CheinRadius.s + 2)
            }
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            if hasSystemBack {
                ToolbarItem(placement: .l18Trail) {
                    L18IconButton(system: "questionmark.circle", label: CheinCopy(zh: "帮助", en: "Help")) { openHelp() }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameImportDock {
                VStack(spacing: CheinFormMetrics.buttonGap) {
                    CheinCapsuleButton(GameImportCopy.title.text(lang), isLoading: phase == "f-loading") { submit() }
                        .disabled(!(canImport || canSubmit))
                    if (draft.upload == nil || typingLink) && !busy {
                        CheinCapsuleButton(GameImportCopy.scanQR.text(lang), kind: .secondary, haptic: .light) {
                            // The reference keeps 扫描二维码 at full strength while the read runs; it waits for it.
                            if phase != "f-loading" { scanCode() }
                        }
                            .transition(.opacity)
                    }
                }
            }
        }
    }

    // MARK: 游戏来源

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let up = draft.upload, !typingLink {
                chosenSource(up)
                    .transition(.opacity)
                if phase == "failed" {
                    GameImportFootnote(text: Text(GameImportCopy.failFoot.text(lang)), bad: true)
                }
            } else {
                linkField
                    .transition(.opacity)
            }
        }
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

    /// 游戏链接 capsule field with the 粘贴 action inside; under it one grey line that also opens the other two sources
    /// (扫码 / 从「文件」选择, owner #50: link and package upload).
    private var linkField: some View {
        let link = Binding(
            get: { draft.upload?.value ?? "" },
            set: { value in
                if draft.upload == nil {
                    draft.upload = GameImportUpload(kind: .link, source: .typed, value: value)
                } else {
                    draft.upload?.value = value
                }
                touched = true
            }
        )
        let ready = !(draft.upload?.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            CheinTextField(
                GameImportCopy.linkLabel.text(lang),
                text: link,
                error: shownLinkError,
                keyboard: .url,
                submitLabel: .go,
                focus: $linkFocused,
                onSubmit: {
                    linkTouched = true
                    if ready, linkError == nil {
                        linkFocused = false
                        go("reading")
                    }
                }
            ) {
                // forms-1219g: 粘贴 sits in the empty or focused field; a filled field keeps only its value.
                if !ready || linkFocused {
                    CheinFieldAction(GameImportCopy.paste.text(lang)) { pasteLink() }
                }
            }
            .disabled(busy || phase == "f-loading")
            if shownLinkError == nil {
            Menu {
                Button { scanCode() } label: { Label(GameImportCopy.scanQR.text(lang), systemImage: "qrcode") }
                Button { chooseFile() } label: { Label(GameImportCopy.fromFiles.text(lang), systemImage: "doc") }
            } label: {
                Text(GameImportCopy.otherSources.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinFormMetrics.fieldInset)
                    .frame(minHeight: CheinRadius.s * 2)
                    .contentShape(Rectangle())
            }
            .menuIndicator(.hidden)
            .tint(CheinColor.textPrimary)
            .accessibilityHint(GameImportCopy.changeSource.text(lang))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: 游戏信息

    private var details: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
            HStack(spacing: CheinFormMetrics.fieldGap) {
                GameImportAddTile(
                    path: draft.cover,
                    title: GameImportCopy.coverShort,
                    label: draft.cover == nil ? GameImportCopy.addCover : GameImportCopy.changeCover
                ) {
                    draft.cover = GameImportFixture.cover
                    touched = true
                    taps += 1
                    say(GameImportCopy.coverUploaded)
                }
                GameImportAddTile(
                    path: nil,
                    title: draft.shots.isEmpty ? GameImportCopy.shot : GameImportCopy.shotCount(draft.shots.count, GameImportFixture.shotLimit),
                    label: GameImportCopy.addShot
                ) {
                    guard draft.shots.count < GameImportFixture.shotLimit else { return }
                    let pool = GameImportFixture.shotPool
                    withAnimation(motion) { draft.shots.append(pool[draft.shots.count % pool.count]) }
                    touched = true
                    taps += 1
                }
                .opacity(draft.shots.count < GameImportFixture.shotLimit ? 1 : 0.5)
            }
            .disabled(busy)
            if !draft.shots.isEmpty {
                shotStrip
                    .transition(.opacity)
            }
            CheinTextField(GameImportCopy.name.text(lang), text: $draft.name, limit: GameImportFixture.nameLimit, submitLabel: .next)
                .disabled(busy)
                .onChange(of: draft.name) { _, _ in touched = true }
            CheinPickerField(GameImportCopy.category.text(lang), value: draft.category?.label.text(lang)) {
                taps += 1
                focus = nil
                linkFocused = false
                sheet = .category
            }
            .disabled(busy)
            CheinTextField(GameImportCopy.desc.text(lang), text: $draft.desc, limit: GameImportFixture.descLimit, multiline: true, submitLabel: .return)
                .disabled(busy)
                .onChange(of: draft.desc) { _, _ in touched = true }
            if touched && !draft.filled {
                CheinFieldFooter(error: GameImportCopy.required.text(lang))
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .animation(motion, value: draft.shots.count)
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
            }
        }
        .disabled(busy)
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

/// 12-20 reference `封面` / `截图` tiles: two equal tiles side by side, ＋ over a 13 pt label; a chosen cover fills its
/// tile with the picture and a 更换 chip.
struct GameImportAddTile: View {
    @Environment(\.cheinLang) private var lang
    var path: String?
    var title: CheinCopy
    var label: CheinCopy
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                CheinColor.surface
                if let path {
                    // forms-1219g `.fk-media .has span`: the tile's own label on a dark chip, bottom left.
                    CheinPicture(path)
                    Text(title.text(lang))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, 2)
                        .background(CheinColor.ground.opacity(0.45), in: Capsule())
                        .padding(.leading, CheinRadius.s - 2)
                        .padding(.bottom, CheinRadius.xs)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "plus").font(.chein(.title2))
                        Text(title.text(lang)).font(.chein(.footnote, weight: .medium))
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 122)
            .clipShape(CheinRadius.continuous(CheinRadius.card + 4))
            .contentShape(CheinRadius.continuous(CheinRadius.card + 4))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .accessibilityLabel(label.text(lang))
    }
}

/// The ⓘ help: a small fitted sheet — title, two lines, one 知道了 (FORMS-REVOLUT info sheet).
private struct GameImportHelpSheet: View {
    @Environment(\.cheinLang) private var lang
    var onClose: () -> Void

    var body: some View {
        GameImportFittedSheet {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L18Label(copy: GameImportCopy.helpTitle, style: .title3, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                L18Label(copy: GameImportCopy.helpLink, style: .body, color: CheinColor.textSecondary)
                L18Label(copy: GameImportCopy.helpFile, style: .body, color: CheinColor.textSecondary)
                L18Label(copy: GameImportCopy.rights, style: .body, color: CheinColor.textSecondary)
                GameImportPill(title: GameImportCopy.gotIt, primary: true, enabled: true, haptic: .light, action: onClose)
                    .padding(.top, CheinRadius.s)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent + 4)
        }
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

#Preview("game-import · f-empty") {
    NavigationStack { GameImportScreen(state: "f-empty") }
        .preferredColorScheme(.dark)
}

#Preview("game-import · f-focused") {
    NavigationStack { GameImportScreen(state: "f-focused") }
        .preferredColorScheme(.dark)
}

#Preview("game-import · f-filled") {
    NavigationStack { GameImportScreen(state: "f-filled") }
        .preferredColorScheme(.dark)
}

#Preview("game-import · f-error") {
    NavigationStack { GameImportScreen(state: "f-error") }
        .preferredColorScheme(.dark)
}

#Preview("game-import · f-loading") {
    NavigationStack { GameImportScreen(state: "f-loading") }
        .preferredColorScheme(.dark)
}
