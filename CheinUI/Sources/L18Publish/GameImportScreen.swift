import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// 导入游戏 (game-import) — proto/pages/topic-template/game-import.js. Owner 12-17: importing an outside game is its
// own entry (模板 → ＋ → 导入游戏), separate from 发布玩法模板. Revolut layout: large left title + grey line, rounded
// dark fields, grouped dark card of icon rows, fine print and one white pill pinned at the bottom; confirm = centred
// card (white + grey pills); failure = bottom card with a red ×. Pop-ups follow the mini-program choice sheet
// (退出 · title · 完成, sideways category tags with an icon, option rows with icon tile + name + note + check).
// Flow: 填信息 → 选上传方式 → 正在读取 → 正在检查 → 可以导入 → 确认导入 → 已放进「我的游戏」→ 用它做玩法模板.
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

    /// 上传方式 tabs: 链接 · 扫码 · 文件.
    static let uploadTabs: [(kind: GameImportUpload.Kind, title: CheinCopy, icon: String)] = [
        (.link, CheinCopy(zh: "链接", en: "Link"), "link"),
        (.scan, CheinCopy(zh: "扫码", en: "Scan"), "qrcode"),
        (.file, CheinCopy(zh: "文件", en: "File"), "doc.badge.plus")
    ]

    static func uploadOptions(_ kind: GameImportUpload.Kind) -> [(source: GameImportUpload.Source, option: GameImportOption)] {
        switch kind {
        case .link:
            return [
                (.clipboard, GameImportOption(icon: "doc.badge.plus", name: CheinCopy(zh: "从剪贴板粘贴", en: "Paste from clipboard"), note: CheinCopy(zh: "复制了链接就点这里", en: "Tap here if you copied the link"))),
                (.typed, GameImportOption(icon: "pencil", name: CheinCopy(zh: "手动输入", en: "Enter manually"), note: CheinCopy(zh: "回到表单里填写链接", en: "Enter the link in the form")))
            ]
        case .scan:
            return [
                (.camera, GameImportOption(icon: "qrcode", name: CheinCopy(zh: "扫描二维码", en: "Scan QR code"), note: CheinCopy(zh: "扫电脑上导出页面显示的二维码", en: "Scan the QR code on your computer's export page")))
            ]
        case .file:
            return [
                (.files, GameImportOption(icon: "doc.badge.plus", name: CheinCopy(zh: "从“文件”App 选择", en: "Choose from Files"), note: CheinCopy(zh: "支持压缩包", en: "Zip files supported"))),
                (.icloud, GameImportOption(icon: "tray", name: CheinCopy(zh: "iCloud 云盘", en: "iCloud Drive"), note: nil)),
                (.recent, GameImportOption(icon: "clock", name: CheinCopy(zh: "night-walk.zip", en: "night-walk.zip"), note: CheinCopy(zh: "最近使用 · 4.2 MB", en: "Recent · 4.2 MB")))
            ]
        }
    }

    static func pick(_ kind: GameImportUpload.Kind, _ source: GameImportUpload.Source) -> GameImportUpload {
        let value: String
        switch kind {
        case .file: value = "night-walk.zip"
        case .link where source == .typed: value = ""
        default: value = GameImportUpload.sample.value
        }
        return GameImportUpload(kind: kind, source: source, value: value)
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
    static let subtitle = CheinCopy(zh: "把你做好的网页小游戏放进城瘾", en: "Bring a web game you made into Chein")
    static let details = CheinCopy(zh: "游戏信息", en: "Game details")
    static let cover = CheinCopy(zh: "封面", en: "Cover")
    static let uploadCover = CheinCopy(zh: "上传封面", en: "Upload cover")
    static let changeCover = CheinCopy(zh: "更换封面", en: "Change cover")
    static let coverUploaded = CheinCopy(zh: "封面已上传", en: "Cover uploaded")
    static let shot = CheinCopy(zh: "截图", en: "Screenshot")
    static let shotDeleted = CheinCopy(zh: "已删除截图", en: "Screenshot deleted")
    static let name = CheinCopy(zh: "游戏名称", en: "Game name")
    static let namePrompt = CheinCopy(zh: "给游戏起个名字", en: "Name your game")
    static let category = CheinCopy(zh: "分类", en: "Category")
    static let categoryPrompt = CheinCopy(zh: "选择分类", en: "Choose a category")
    static let desc = CheinCopy(zh: "简介", en: "Intro")
    static let descPrompt = CheinCopy(zh: "介绍一下怎么玩、适合谁、大概玩多久", en: "How to play, who it's for, about how long it takes")
    static let upload = CheinCopy(zh: "上传方式", en: "Upload method")
    static let uploadPrompt = CheinCopy(zh: "选择上传方式", en: "Choose upload method")
    static let typed = CheinCopy(zh: "手动输入", en: "Enter manually")
    static let linkPrompt = CheinCopy(zh: "粘贴或输入游戏链接", en: "Paste or type the game link")
    static let read = CheinCopy(zh: "读取游戏", en: "Read game")
    static let reading = CheinCopy(zh: "正在读取游戏", en: "Reading the game")
    static let readDone = CheinCopy(zh: "读取完成", en: "Read")
    static let safety = CheinCopy(zh: "安全检查", en: "Safety check")
    static let safetyDetail = CheinCopy(zh: "确认没有外部跳转和付费入口", en: "Making sure there are no outside links or payments")
    static let phone = CheinCopy(zh: "适配手机", en: "Fitting to phone")
    static let inProgress = CheinCopy(zh: "进行中", en: "In progress")
    static let canImport = CheinCopy(zh: "可以导入", en: "Ready to import")
    static let webGame = CheinCopy(zh: "网页游戏 · \(GameImportFixture.size)", en: "Web game · \(GameImportFixture.size)")
    static let trial = CheinCopy(zh: "试玩一下", en: "Try it out")
    static let trialDetail = CheinCopy(zh: "和玩家看到的一样", en: "Exactly what players will see")
    static let trialOpened = CheinCopy(zh: "打开试玩", en: "Opening the trial")
    static let safetyPassed = CheinCopy(zh: "安全检查通过", en: "Safety check passed")
    static let safetyPassedDetail = CheinCopy(zh: "没有发现外部跳转和付费入口", en: "No outside links or payments found")
    static let location = CheinCopy(zh: "会用到定位", en: "Uses location")
    static let locationDetail = CheinCopy(zh: "用来判断玩家是否走到点位，玩家可以拒绝", en: "To tell when players reach a spot. Players can decline")
    static let age = CheinCopy(zh: "适合 \(GameImportFixture.age) 玩家", en: "For \(GameImportFixture.age) players")
    static let ageDetail = CheinCopy(zh: "审核时会再确认一次", en: "Confirmed again during review")
    static let fineMissing = CheinCopy(zh: "填好带 * 的信息就可以导入", en: "Fill in the fields marked * to import")
    static let fine = CheinCopy(
        zh: "只能导入你有权发布的游戏。导入后只有你能看到，审核通过后就能在玩法模板里选它",
        en: "Only import games you have the right to publish. Only you can see it until it's approved, then you can pick it in gameplay templates"
    )
    static let confirmMessage = CheinCopy(zh: "会放进「我的游戏」，审核通过前只有你能看到", en: "It goes into My games. Only you can see it until it's approved")
    static let confirm = CheinCopy(zh: "确认导入", en: "Import")
    static let failTitle = CheinCopy(zh: "这个游戏读不出来", en: "We couldn't read this game")
    static let failMessage = CheinCopy(zh: "链接打不开，或者文件已经损坏。换一个再试试", en: "The link won't open or the file is damaged. Try another one")
    static let doneTitle = CheinCopy(zh: "已放进「我的游戏」", en: "Added to My games")
    static let doneDetail = CheinCopy(zh: "审核通常在 1 个工作日内完成，通过后会通知你", en: "Review usually takes 1 working day. We'll let you know")
    static let inReview = CheinCopy(zh: "审核中 · 只有你能看到", en: "In review · Only you can see it")
    static let makeTemplate = CheinCopy(zh: "用它做玩法模板", en: "Make a gameplay template with it")
    static let leave = CheinCopy(zh: "退出", en: "Leave")
    static let scanned = CheinCopy(zh: "已识别二维码", en: "QR code recognised")
    static let signedOutTitle = CheinCopy(zh: "登录后查看", en: "Log in to view")
    static let signedOutDetail = CheinCopy(zh: "登录后导入你自己做的游戏", en: "Sign in to import a game you made")
    static let login = CheinCopy(zh: "登录", en: "Log in")

    static func confirmTitle(_ name: String) -> CheinCopy {
        CheinCopy(zh: "导入「\(name)」？", en: "Import \"\(name)\"?")
    }

    static func deleteShot(_ index: Int) -> CheinCopy {
        CheinCopy(zh: "删除截图 \(index)", en: "Delete screenshot \(index)")
    }
}

// MARK: - Screen

private enum GameImportSheet: String, Identifiable {
    case category
    case upload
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
            .accessibilityHidden(overlayShown)
            if overlayShown {
                CheinColor.primaryText.opacity(0.5)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
            if phase == "confirm" {
                L18DialogCard(
                    title: GameImportCopy.confirmTitle(draft.name),
                    message: GameImportCopy.confirmMessage,
                    confirm: GameImportCopy.confirm,
                    cancel: L18Copy.back,
                    danger: false,
                    onConfirm: { go("done") },
                    onCancel: { go("ready") }
                )
                .l18Pop()
                .accessibilityAddTraits(.isModal)
            }
            if phase == "failed" {
                failureCard
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .accessibilityAddTraits(.isModal)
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
            case .upload:
                GameImportUploadSheet(initial: draft.upload) { pick in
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

    /// 正在读取 → 正在检查 → 可以导入 (or the failure card for a link that cannot be read).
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

    // MARK: Chrome

    private var nav: some View {
        HStack {
            if !hasSystemBack { CheinBackButton { leave() } }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinRadius.xs)
        .frame(height: CheinHit.minimum)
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
                heading(GameImportCopy.title, GameImportCopy.subtitle)
                    .padding(.top, 6)
                details
                uploadSection
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar(fine: checked && !draft.filled ? GameImportCopy.fineMissing : GameImportCopy.fine) {
                pill(GameImportCopy.title, primary: true, enabled: canImport, haptic: .medium) {
                    if canImport { go("confirm") }
                }
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            L18Label(copy: GameImportCopy.details, style: .title3, weight: .bold)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, CheinSpace.sectionTop - 4)
                .padding(.bottom, CheinRadius.xs + 2)
            coverTile
            shotStrip
                .padding(.top, CheinRadius.xs)
            fieldLabel(GameImportCopy.name, counter: "\(draft.name.count)/\(GameImportFixture.nameLimit)")
            TextField("", text: $draft.name, prompt: prompt(GameImportCopy.namePrompt))
                .focused($focus, equals: .name)
                .submitLabel(.next)
                .onSubmit { focus = .desc }
                .modifier(GameImportFieldStyle())
                .accessibilityLabel(GameImportCopy.name.text(lang))
                .disabled(busy)
                .onChange(of: draft.name) { _, _ in touched = true }
            fieldLabel(GameImportCopy.category)
            selectRow(icon: nil, value: draft.category.map { Text($0.label.text(lang)) }, placeholder: GameImportCopy.categoryPrompt) {
                focus = nil
                sheet = .category
            }
            .disabled(busy)
            .accessibilityLabel(GameImportCopy.category.text(lang))
            .accessibilityValue(draft.category?.label.text(lang) ?? GameImportCopy.categoryPrompt.text(lang))
            fieldLabel(GameImportCopy.desc, counter: "\(draft.desc.count)/\(GameImportFixture.descLimit)")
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
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, CheinSpace.side - 5)
                    .padding(.vertical, CheinRadius.xs - 2)
                    .accessibilityLabel(GameImportCopy.desc.text(lang))
                    .disabled(busy)
                    .onChange(of: draft.desc) { _, _ in touched = true }
            }
            .frame(minHeight: 112, alignment: .topLeading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m + 2))
        }
    }

    private var coverTile: some View {
        Button {
            draft.cover = GameImportFixture.cover
            touched = true
            taps += 1
            say(GameImportCopy.coverUploaded)
        } label: {
            ZStack(alignment: .bottomLeading) {
                CheinColor.surface
                if let cover = draft.cover {
                    CheinPicture(cover)
                    Label(GameImportCopy.cover.text(lang), systemImage: "camera")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s - 2)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
                        .padding(CheinRadius.s)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "camera").font(.chein(.title2))
                        Text(GameImportCopy.uploadCover.text(lang)).font(.chein(.subhead))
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
        .accessibilityLabel((draft.cover == nil ? GameImportCopy.uploadCover : GameImportCopy.changeCover).text(lang))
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
                            .frame(width: 84, height: 112)
                            .clipShape(CheinRadius.continuous(CheinRadius.m))
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: 22, height: 22)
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
                        VStack(spacing: 6) {
                            Image(systemName: "plus").font(.chein(.title3))
                            Text(GameImportCopy.shot.text(lang)).font(.chein(.caption))
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: 84, height: 112)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L18PressStyle())
                }
            }
            .padding(.bottom, 2)
        }
        .disabled(busy)
    }

    private func prompt(_ copy: CheinCopy) -> Text {
        Text(copy.text(lang)).foregroundStyle(CheinColor.textTertiary)
    }

    /// `.gi-lbl`: grey label with a red * on the left, a counter on the right.
    private func fieldLabel(_ copy: CheinCopy, counter: String? = nil) -> some View {
        HStack {
            (Text(copy.text(lang)) + Text(verbatim: "*").foregroundStyle(CheinColor.destructive))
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
                        .lineLimit(1)
                        .truncationMode(.tail)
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
              let tab = GameImportFixture.uploadTabs.first(where: { $0.kind == up.kind }) else { return nil }
        let summary: String
        if up.kind == .file {
            summary = up.value
        } else if up.source == .typed && up.value.isEmpty {
            summary = GameImportCopy.typed.text(lang)
        } else {
            summary = up.value.replacingOccurrences(of: #"^https?://"#, with: "", options: .regularExpression)
        }
        return Text(tab.title.text(lang) + " · ") + Text(summary).foregroundStyle(CheinColor.textSecondary)
    }

    private var uploadSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            fieldLabel(GameImportCopy.upload)
            selectRow(
                icon: draft.upload.flatMap { up in GameImportFixture.uploadTabs.first(where: { $0.kind == up.kind })?.icon },
                value: uploadSummary,
                placeholder: GameImportCopy.uploadPrompt
            ) {
                focus = nil
                sheet = .upload
            }
            .disabled(busy)
            .accessibilityLabel(GameImportCopy.upload.text(lang))
            if typingLink, let up = draft.upload {
                linkEntry(up)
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

    private func linkEntry(_ up: GameImportUpload) -> some View {
        let link = Binding(
            get: { draft.upload?.value ?? "" },
            set: { draft.upload?.value = $0 }
        )
        let ready = !up.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: CheinRadius.s - 2) {
            TextField("", text: link, prompt: prompt(GameImportCopy.linkPrompt))
                .focused($focus, equals: .link)
                .autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                #endif
                .submitLabel(.go)
                .onSubmit { if ready { go("reading") } }
                .modifier(GameImportFieldStyle())
                .accessibilityLabel(GameImportCopy.linkPrompt.text(lang))
            pill(GameImportCopy.read, primary: false, enabled: ready, haptic: .light) {
                focus = nil
                go("reading")
            }
        }
        .padding(.top, CheinRadius.s - 2)
    }

    private var progressCard: some View {
        let reading = phase == "reading"
        return VStack(spacing: 0) {
            stepRow(done: !reading, active: reading, title: reading ? GameImportCopy.reading : GameImportCopy.readDone, detail: nil)
            stepRow(done: false, active: !reading, title: GameImportCopy.safety, detail: GameImportCopy.safetyDetail)
            stepRow(done: false, active: false, title: GameImportCopy.phone, detail: nil)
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
                        .accessibilityLabel(GameImportCopy.inProgress.text(lang))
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
            infoRow("checkmark", GameImportCopy.canImport, GameImportCopy.webGame)
            Button {
                taps += 1
                say(GameImportCopy.trialOpened)
            } label: {
                infoRow("play", GameImportCopy.trial, GameImportCopy.trialDetail, chevron: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(GameImportRowStyle())
            infoRow("lock", GameImportCopy.safetyPassed, GameImportCopy.safetyPassedDetail)
            infoRow("mappin", GameImportCopy.location, GameImportCopy.locationDetail)
            infoRow("person", GameImportCopy.age, GameImportCopy.ageDetail)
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

    // MARK: Bottom bar + pills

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

    private func pill(_ title: CheinCopy, primary: Bool, enabled: Bool = true, haptic: CheinHaptic, action: @escaping () -> Void) -> some View {
        GameImportPill(title: title, primary: primary, enabled: enabled, haptic: haptic, action: action)
    }

    // MARK: Failure + done

    private var failureCard: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: "xmark")
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 56, height: 56)
                .background(CheinColor.destructive, in: Circle())
                .accessibilityHidden(true)
                .padding(.top, CheinRadius.xs)
            L18Label(copy: GameImportCopy.failTitle, style: .title3, weight: .bold, align: .center)
                .accessibilityAddTraits(.isHeader)
            L18Label(copy: GameImportCopy.failMessage, style: .subhead, color: CheinColor.textSecondary, align: .center)
            pill(L18Copy.gotIt, primary: true, haptic: .light) { go("filled") }
                .padding(.top, CheinRadius.xs)
        }
        .padding(CheinSpace.side + 4)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs)
    }

    private var donePage: some View {
        let category = draft.category ?? GameImportCategory(group: 0, item: 1)
        let name = draft.name.isEmpty ? GameImportFixture.sample(lang).name : draft.name
        return ScrollView {
            VStack(spacing: 0) {
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .bold))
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
            bottomBar(fine: nil) {
                VStack(spacing: CheinRadius.s - 2) {
                    pill(GameImportCopy.makeTemplate, primary: true, haptic: .medium) {
                        opened = CheinLink.to("template-editor")
                        pushed = L18Route("template-editor", params: ["game": "import"])
                    }
                    pill(L18Copy.done, primary: false, haptic: .light) { leave() }
                }
            }
        }
    }
}

// MARK: - Pieces

/// `.gi-in`: 56 pt rounded dark field.
private struct GameImportFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .tint(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: 56)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m + 2))
    }
}

/// Row highlight for the tappable 试玩一下 row (`.gi-row.tap:active`).
private struct GameImportRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.secondaryFill.opacity(configuration.isPressed ? 0.4 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// White (primary) or grey (secondary) pill; disabled = grey with tertiary text (`.gi-bar .btn:disabled`).
private struct GameImportPill: View {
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
private struct GameImportSpinner: View {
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
private struct GameImportSheetHeader: View {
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
private struct GameImportTags: View {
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
private struct GameImportOptionList: View {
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
                                    .font(.system(size: 11, weight: .bold))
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
private struct GameImportFittedSheet<Content: View>: View {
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
        .presentationDragIndicator(.hidden)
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

private struct GameImportUploadSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    var onDone: (GameImportUpload?) -> Void
    @State private var tab: Int
    @State private var pick: GameImportUpload?
    @State private var note: CheinCopy?

    init(initial: GameImportUpload?, onDone: @escaping (GameImportUpload?) -> Void) {
        self.onDone = onDone
        _tab = State(initialValue: initial.flatMap { up in GameImportFixture.uploadTabs.firstIndex(where: { $0.kind == up.kind }) } ?? 0)
        _pick = State(initialValue: initial)
    }

    var body: some View {
        let kind = GameImportFixture.uploadTabs[tab].kind
        let options = GameImportFixture.uploadOptions(kind)
        GameImportFittedSheet {
            GameImportSheetHeader(title: GameImportCopy.upload, canFinish: pick != nil, onLeave: { dismiss() }) {
                onDone(pick)
            }
            GameImportTags(tabs: GameImportFixture.uploadTabs.map { ($0.title, $0.icon) }, selection: $tab)
            GameImportOptionList(
                options: options.map(\.option),
                isOn: { index in pick?.kind == kind && pick?.source == options[index].source },
                onPick: { index in
                    let next = GameImportFixture.pick(kind, options[index].source)
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { pick = next }
                    if kind == .scan { note = GameImportCopy.scanned }
                }
            )
            .id(tab)
        }
        .overlay(alignment: .bottom) {
            if let note {
                L18Toast(copy: note)
                    .padding(.bottom, CheinSpace.side)
                    .transition(.opacity)
                    .task {
                        try? await Task.sleep(nanoseconds: 1_600_000_000)
                        withAnimation(CheinMotion.glass) { self.note = nil }
                    }
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: note?.zh)
    }
}
