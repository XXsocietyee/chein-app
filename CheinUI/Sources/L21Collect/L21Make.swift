import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// sc-make — the merchant's "make your signature item a collectible" flow, a full-screen cover (type E): intro →
// get ready → Object Capture (coaching capsule + dial) → flip → processing / error → or import → details (the
// forms-1219g kit form: f-empty … f-loading; `details` = f-filled) → AR preview → submitted (proto merchant.js and
// zzzzz-forms-1219g/10-forms.js). Merchant side: light; the capture viewfinder and the AR preview stay dark.
// Close is the system cancellation action (leading). The prototype's timed capture / processing hand-offs are not
// timers here: the shutter ends a pass, and the processing state shows progress until the model arrives.

struct L21MakePage: View {
    @State var state: String
    let isRoot: Bool
    @State var pass = 1
    @State var rarity = 1
    @State var importOpen = false
    @State var fromAppOpen = false
    @State var rulesOpen = false
    @State var rarityOpen = false
    @State var fileOpen = false
    @State var angle: Double = 0
    @State var dragStart: Double?
    @State var name: String
    @State var story: String
    @State var file: String?
    @State var onlyHere = true
    @State var submitTick = 0
    @FocusState private var nameFocused: Bool
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang

    init(initial: String, isRoot: Bool = false) {
        // The host and deep links open a page on "normal"; for this flow that is its first step (the prototype's
        // normal render is the intro).
        _state = State(initialValue: initial == "normal" ? "intro" : initial)
        self.isRoot = isRoot
        let filled = !["f-empty", "f-focused"].contains(initial)
        _name = State(initialValue: initial == "f-error" ? "招" : initial == "f-focused" ? "拾光" : (filled ? "拾光招牌" : ""))
        _story = State(initialValue: initial == "rejected" ? "每天第一壶用它冲，周三全场饮品 8 折！" : (filled ? "1998 年开张时手写的第一块招牌" : ""))
        _file = State(initialValue: filled ? "shiguang-sign.usdz" : nil)
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L21Live.samples("sc-make") }

    /// The capture viewfinder, processing and the AR preview are camera surfaces: always dark.
    private var camera: Bool {
        ["ready", "capturing", "low-light", "flip", "processing", "process-error", "preview"].contains(state)
    }

    private var palette: CheinPalette { camera ? .player : .merchant }

    var body: some View {
        NavigationStack {
            page
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { close() } label: {
                            Image(systemName: "xmark").foregroundStyle(palette.textPrimary)
                        }
                        .accessibilityLabel(Text(t("关闭", "Close")))
                    }
                    if let title = header {
                        ToolbarItem(placement: .principal) {
                            VStack(spacing: 1) {
                                Text(title.0).font(.chein(.body, weight: .semibold)).foregroundStyle(palette.textPrimary)
                                if let step = title.1 {
                                    Text(step).font(.chein(.caption)).foregroundStyle(palette.textSecondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    if state == "capturing" || state == "low-light" {
                        ToolbarItem(placement: .primaryAction) {
                            Button { rulesOpen = true } label: {
                                Image(systemName: "info").foregroundStyle(palette.textPrimary)
                            }
                            .accessibilityLabel(Text(t("帮助", "Help")))
                        }
                    }
                }
                .l21LargeTitle(false)
                .l21ClearBar(camera)
        }
        .environment(\.cheinPalette, palette)
        .tint(palette.accent)
        .preferredColorScheme(palette.colorScheme)
        // U10d: the cover's role root decides the presentation's scheme; declare this page's role to it (merchant light,
        // camera states dark).
        .cheinPageColorScheme(palette.colorScheme)
        .cheinHaptic(.success, trigger: submitTick)
        .cheinActions(t("导入已有模型", "Import a model"), isPresented: $importOpen, actions: [
            CheinPopupAction(t("从「文件」导入", "From Files")) { state = "import" },
            CheinPopupAction(t("从扫描 App 导入", "From a scanning app")) { fromAppOpen = true },
            CheinPopupAction(t("收藏品怎么运作", "How collectibles work")) { rulesOpen = true }
        ])
        // S2: every sheet takes the role of the state that opens it (U10d): light from the merchant form and import
        // steps, dark from the camera steps (capturing, process-error); palette, status bar and keyboard together.
        .cheinSheet(isPresented: $fromAppOpen) { L21FromAppSheet().l21SheetRole(palette) }
        .cheinSheet(isPresented: $rarityOpen) {
            L21RaritySheet(selection: $rarity).l21SheetRole(palette)
        }
        .cheinSheet(isPresented: $fileOpen, kind: .tall) {
            CheinSearchSheet(title: t("从「文件」选择", "Choose from Files"), options: [
                CheinPickerOption(title: "shiguang-sign.usdz", code: "7.8 MB"),
                CheinPickerOption(title: "shiguang-sign.glb", code: "5.2 MB")
            ], selectedID: file, searchable: false) { option in
                file = option.title
                fileOpen = false
            }
            .l21SheetRole(palette)
        }
        .cheinSheet(isPresented: $rulesOpen, kind: .tall) {
            // The kit tall sheet (CheinTallSheet) draws the player surface and ink only, so the merchant side gets the
            // same layout on its own paper (L21RulesSheet); the camera steps keep the kit sheet, dark.
            if palette.side == .merchant {
                L21RulesSheet { rulesOpen = false }
                    .l21SheetRole(palette)
            } else {
                CheinTallSheet(title: t("收藏品怎么运作", "How collectibles work"),
                               subtitle: t("给商家看的规则，玩家看到的只有收藏品本身", "Rules for merchants; players only see the collectible"),
                               legal: Text(t("提交即表示你有权使用这件东西的样子", "Submitting means you have the right to use how it looks"))) {
                    L21RulesBody()
                } dock: {
                    CheinCapsuleButton(t("知道了", "Got it"), haptic: .light) { rulesOpen = false }
                }
                .l21SheetRole(palette)
            }
        }
    }

    private func close() {
        if state == "preview" { state = "details"; return }
        nav.close(rootCover: isRoot)
    }

    private var header: (String, String?)? {
        switch state {
        case "intro", "no-lidar": return (t("招牌收藏品", "Signature collectible"), nil)
        case "import", "heavy", "blocked": return (t("导入模型", "Import model"), t("第 3 步，共 4 步", "Step 3 of 4"))
        case "rejected": return (t("修改后重新提交", "Edit and resubmit"), t("第 4 步，共 4 步", "Step 4 of 4"))
        default: return nil
        }
    }

    @ViewBuilder private var page: some View {
        if !samples {
            ScrollView { L21Unavailable() }
                .background(palette.ground.ignoresSafeArea())
        } else {
            switch state {
            case "intro", "no-lidar": intro(noLidar: state == "no-lidar")
            case "ready": ready
            case "capturing", "low-light": capturing(low: state == "low-light")
            case "flip": flip
            case "processing": processing
            case "process-error": processError
            case "import", "heavy", "blocked": importStep
            case "preview": preview
            case "submitted": submitted
            default: form
            }
        }
    }

    // MARK: intro

    private func intro(noLidar: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        RadialGradient(colors: [palette.textTertiary, palette.surface], center: .center, startRadius: 0, endRadius: 190)
                        L21Sticker(art: "kettle", size: 150)
                    }
                    .frame(height: 250)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(t("把招牌做成收藏品", "Make your signature item a collectible"))
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                            .l21Wrap()
                            .accessibilityAddTraits(.isHeader)
                        Text(t("扫一件店里的东西，玩家到店用 AR 收下", "Scan one thing in your shop; players collect it in AR on site"))
                            .font(.chein(.subhead))
                            .foregroundStyle(palette.textSecondary)
                            .l21Wrap()
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 20)
                }
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                VStack(alignment: .leading, spacing: 12) {
                    point("mappin.and.ellipse", t("只在你店里能收下，玩家得真的走进来", "Only collectible in your shop — players have to walk in"))
                    point("lock.fill", t("不能买卖、不能转让，也不靠抽奖", "Can't be sold or traded, and never a lottery"))
                    point("checkmark", t("审核通过后上线，商家首页能看到每周被找到几次", "Goes live after review; your home shows weekly finds"))
                }
                .padding(.top, 18)
                if noLidar {
                    L21Banner(tone: .warn, title: t("这台 iPhone 不能直接扫物体", "This iPhone can't scan objects"),
                              lines: [t("需要带激光雷达的 Pro 机型 · 也可以导入模型", "Needs a Pro iPhone with LiDAR · or import a model")])
                        .padding(.top, 14)
                }
                HStack(spacing: 4) {
                    Text(t("想先了解规则？", "Rules first?")).foregroundStyle(palette.textSecondary)
                    Button(t("收藏品怎么运作", "How collectibles work")) { rulesOpen = true }
                        .foregroundStyle(palette.accent)
                }
                .font(.chein(.subhead))
                .padding(.horizontal, 4)
                .padding(.top, 20)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(palette.ground.ignoresSafeArea())
        .cheinFormDock {
            if noLidar {
                CheinCapsuleButton(t("导入已有模型", "Import a model")) { importOpen = true }
            } else {
                CheinCapsuleButton(t("开始扫描", "Start scanning")) { state = "ready" }
                CheinCapsuleButton(t("导入已有模型", "Import a model"), kind: .secondary, haptic: .light) { importOpen = true }
            }
        }
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .frame(width: 30, height: 30)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.subhead))
                .foregroundStyle(palette.textPrimary)
                .l21Wrap()
                .padding(.top, 5)
        }
    }

    // MARK: capture (dark)

    private var ready: some View {
        ZStack(alignment: .bottom) {
            L21CameraGround(dim: true)
            L21CameraCard(kicker: t("第 1 步，共 4 步", "Step 1 of 4"), title: t("准备好", "Get ready"), bullets: [
                t("把它放在桌上，四周留出一圈空地", "Put it on a table with space all around"),
                t("光线要均匀，别对着窗户逆光", "Even light — don't shoot against a window"),
                t("镜头里别拍到客人的脸", "Keep customers' faces out of frame"),
                t("绕着它慢慢走一圈，大概 2 分钟", "Walk slowly around it, about 2 minutes")
            ]) {
                CheinCapsuleButton(t("下一步", "Next")) { state = "capturing" }
            }
        }
    }

    private func capturing(low: Bool) -> some View {
        let lit = low ? 14 : (pass == 2 ? 60 : 38)
        return ZStack {
            L21CameraGround()
            VStack(spacing: 0) {
                Text(low ? t("需要更多光线", "More light needed") : (pass == 2 ? t("第 2 圈 · 翻过来以后", "Pass 2 · flipped") : t("第 1 圈", "Pass 1")))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.top, 12)
                Spacer(minLength: 0)
                L21CaptureDial(lit: lit) { L21Sticker(art: "kettle", size: 118) }
                Spacer(minLength: 0)
                VStack(spacing: 3) {
                    Text(low ? t("先停一下，开灯或者挪到亮一点的地方", "Pause — turn on a light or move somewhere brighter") : t("绕着它慢慢走一圈", "Walk slowly around it"))
                        .font(.chein(.subhead, weight: .semibold))
                    Text(t("\(low ? 14 : (pass == 2 ? 96 : 61)) 张照片", "\(low ? 14 : (pass == 2 ? 96 : 61)) photos"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .shadow(color: .black.opacity(0.6), radius: 4, y: 1)
                .padding(.horizontal, CheinSpace.side)
                L21Shutter(label: t("停止扫描", "Stop scanning")) {
                    if low { state = "capturing" } else { state = pass == 2 ? "processing" : "flip" }
                }
                .padding(.top, 18)
                .padding(.bottom, 30)
            }
        }
    }

    private var flip: some View {
        ZStack(alignment: .bottom) {
            L21CameraGround(dim: true)
            VStack {
                L21Sticker(art: "kettle", size: 130).padding(.top, 120)
                Spacer()
            }
            L21CameraCard(kicker: t("第 2 步完成", "Step 2 done"), title: t("要不要翻过来再扫一圈？", "Flip it and scan once more?"),
                          message: t("翻过来再扫一圈，补上底部", "Flip it and scan once more to capture the base")) {
                HStack(spacing: 10) {
                    CheinCapsuleButton(t("跳过", "Skip"), kind: .secondary, haptic: .light) { state = "processing" }
                    CheinCapsuleButton(t("翻过来再扫", "Flip and scan")) {
                        pass = 2
                        state = "capturing"
                    }
                }
            }
        }
    }

    private var processing: some View {
        ZStack {
            L21CameraGround(stage: true)
            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(CheinColor.textPrimary)
                    .accessibilityLabel(Text(t("正在生成", "Generating")))
                Text(t("正在 iPhone 上生成模型", "Generating the model on iPhone"))
                    .font(.chein(.body, weight: .semibold))
                ProgressView(value: 0.6)
                    .tint(CheinColor.textPrimary)
                    .frame(width: 200)
                    .accessibilityHidden(true)
                Text(t("大约 2 分钟。可以离开这一页，好了会通知你", "About 2 minutes. You can leave — we'll notify you when it's ready"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .l21Wrap()
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 28)
        }
    }

    private var processError: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            L21CameraCard(kicker: t("第 3 步", "Step 3"), kickerTone: CheinPalette.merchant.destructive, title: t("没能生成模型", "Couldn't make the model"),
                          message: t("光线太暗 · 开灯后重扫，或导入模型", "Too dark · turn on a light and rescan, or import a model")) {
                HStack(spacing: 10) {
                    CheinCapsuleButton(t("导入已有模型", "Import a model"), kind: .secondary, haptic: .light) { importOpen = true }
                    CheinCapsuleButton(t("重新扫描", "Scan again")) { state = "ready" }
                }
            }
        }
    }

    // MARK: import (light)

    private var importKind: String { state == "import" ? "glb" : state }

    private var importStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L21ModelCard(kind: importKind, angle: $angle, dragStart: $dragStart)
                L21Foot(text: (importKind == "glb" ? t("已转成 USDZ · ", "Converted to USDZ · ") : "") + t("USDZ / GLB · 最大 50 MB · 30 万面以内", "USDZ / GLB · up to 50 MB · under 300k faces"))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(palette.ground.ignoresSafeArea())
        .cheinFormDock {
            CheinCapsuleButton(t("下一步", "Next")) { state = "f-filled" }
                .disabled(state == "blocked")
            CheinCapsuleButton(t("换一个文件", "Choose another file"), kind: .secondary, haptic: .light) { importOpen = true }
        }
    }

    // MARK: details — the kit form (f-empty · f-focused · f-filled · f-error · f-loading; details = f-filled)

    private var nameError: String? {
        state == "f-error" ? t("至少 2 个字", "At least 2 characters") : nil
    }

    private var form: some View {
        CheinFormPage(t("收藏品信息", "Collectible details"), subtitle: t("玩家在店里找到它时看到", "What players see when they find it in your shop")) {
            if state == "rejected" {
                L21Banner(tone: .error, title: t("未通过", "Not approved"), lines: [t("故事里不能写价格和优惠", "No prices or offers in the story")])
            }
            CheinPickerField(t("模型文件", "Model file"), value: file, code: file == nil ? nil : "7.8 MB") { fileOpen = true }
            CheinTextField(t("名字", "Name"), text: $name, limit: 12, rule: CheinFieldRule(minLength: 2, maxLength: 12, message: CheinCopy(zh: "至少 2 个字", en: "At least 2 characters")), error: nameError, focus: $nameFocused)
            CheinTextField(t("一句故事", "One-line story"), text: $story, limit: 60, rule: .optional, multiline: true)
            CheinFormGroupTitle(t("稀有度", "Rarity"))
            CheinSegmentedChoice(t("稀有度", "Rarity"), selection: $rarity, options: [(0, t("普通", "Common")), (1, t("稀有", "Rare")), (2, t("隐藏款", "Hidden"))])
            CheinToggleField(t("只在本店出现", "Only in my shop"), isOn: $onlyHere)
        } dock: {
            CheinCapsuleButton(t("提交审核", "Submit for review"), isLoading: state == "f-loading") { state = "preview" }
                .disabled(name.count < 2 || file == nil)
        }
        .onAppear { if state == "f-focused" { nameFocused = true } }
    }

    // MARK: preview (dark camera)

    private var preview: some View {
        ZStack {
            L21CameraGround()
            VStack(spacing: 0) {
                Text(t("这是玩家在店里看到的样子", "This is what players see in your shop"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.top, 12)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    L21Sticker(art: "kettle", size: 26)
                    Text(t("河畔铜壶 · ", "Riverside Kettle · ") + [t("常驻", "Always"), t("限时", "Limited"), t("隐藏款", "Hidden")][min(2, max(0, rarity))])
                        .font(.chein(.subhead, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.leading, 8)
                .padding(.trailing, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 12)
                L21Sticker(art: "kettle", size: 170)
                Spacer(minLength: 0)
                Text(t("提交即表示这件东西是你店里的，你有权使用它的样子", "Submitting confirms it is yours and you may use how it looks"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .l21Wrap()
                    .padding(.horizontal, CheinSpace.side + 8)
                HStack(spacing: 10) {
                    CheinCapsuleButton(t("返回修改", "Back to edit"), kind: .secondary, haptic: .light) { state = "f-filled" }
                    CheinCapsuleButton(t("提交审核", "Submit for review")) {
                        submitTick += 1
                        state = "submitted"
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
        }
    }

    // MARK: submitted (light)

    private var submitted: some View {
        VStack(spacing: 10) {
            Spacer(minLength: 0)
            ZStack {
                L21Glow()
                L21Sticker(art: "kettle", size: 150)
            }
            .frame(height: 200)
            Text(t("河畔铜壶", "Riverside Kettle"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .padding(.top, 34)
                .accessibilityAddTraits(.isHeader)
            L21Chip(title: t("待审核", "In review"), tone: .orange)
            Text(t("1 个工作日内出结果", "Result within 1 working day"))
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .background(palette.ground.ignoresSafeArea())
        .cheinFormDock {
            CheinCapsuleButton(t("回到商家首页", "Back to merchant home")) {
                nav.merchantRow = "review"
                if nav.rootPage == "sc-merchant-home" { nav.show("sc-merchant-home") } else { nav.close(rootCover: isRoot) }
            }
        }
    }
}

extension View {
    /// A camera surface: the navigation bar has no background of its own, so the viewfinder runs under it.
    @ViewBuilder func l21ClearBar(_ clear: Bool) -> some View {
        #if os(iOS)
        if clear {
            toolbarBackground(.hidden, for: .navigationBar)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// `.sc-dial`: 60 ticks around the object; the first `lit` are white.
struct L21CaptureDial<Center: View>: View {
    let lit: Int
    @ViewBuilder let center: Center

    var body: some View {
        ZStack {
            ForEach(0..<60, id: \.self) { index in
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(index < lit ? 1 : 0.35))
                    .frame(width: 3, height: index < lit ? 12 : 8)
                    .offset(y: -118)
                    .rotationEffect(.degrees(Double(index) * 6))
            }
            center
        }
        .frame(width: 250, height: 250)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Int(Double(lit) / 60 * 100))%"))
    }
}

/// `.sc-shutter.rec`: the record shutter (ring + red square).
struct L21Shutter: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(CheinColor.swipeDelete)
                .frame(width: 28, height: 28)
                .frame(width: 72, height: 72)
                .overlay(Circle().strokeBorder(CheinColor.textPrimary, lineWidth: 4))
                .contentShape(Circle())
        }
        .buttonStyle(.cheinPill)
        .accessibilityLabel(Text(label))
    }
}

/// `.scf-pv`: the 3D preview stage (drag to turn) with the file line and its size check.
struct L21ModelCard: View {
    let kind: String
    @Binding var angle: Double
    @Binding var dragStart: Double?
    @Environment(\.cheinLang) private var lang
    private var palette: CheinPalette { .merchant }
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    private var model: (String, String, String, L21Chip.Tone) {
        switch kind {
        case "heavy": return ("riverside-kettle-hd.usdz", t("USDZ · 31.6 MB · 16.4 万个面 · 贴图 3072", "USDZ · 31.6 MB · 164k faces · 3072 texture"), t("偏大", "Large"), .orange)
        case "blocked": return ("riverside-kettle-raw.usdz", t("USDZ · 58.3 MB · 34.0 万个面 · 贴图 4096", "USDZ · 58.3 MB · 340k faces · 4096 texture"), t("不能用", "Can't use"), .red)
        default: return ("riverside-kettle.glb", t("USDZ · 12.4 MB · 8.7 万个面 · 贴图 2048", "USDZ · 12.4 MB · 87k faces · 2048 texture"), t("已从 GLB 转成 USDZ", "Converted from GLB"), .green)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.0).font(.chein(.body, weight: .semibold)).foregroundStyle(palette.textPrimary).lineLimit(1).truncationMode(.middle)
                    Text(model.1).font(.chein(.footnote)).foregroundStyle(palette.textSecondary).l21Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                L21Chip(title: model.2, tone: model.3)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            if kind == "heavy" {
                L21Banner(tone: .warn, title: t("模型偏大，部分手机会卡", "Large model — some phones will lag"), lines: [
                    t("16.4 万个面，建议 10 万个面以内", "164k faces; under 100k is best"),
                    t("贴图 3072，建议 2048 以内", "3072 texture; 2048 or less is best"),
                    t("可以继续；跑不动的手机会改成镜头叠图", "You can continue; slow phones get a camera overlay instead")
                ])
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
            } else if kind == "blocked" {
                L21Banner(tone: .error, title: t("这个模型太大，不能用", "This model is too large to use"), lines: [
                    t("34.0 万个面，最多 30 万", "340k faces; at most 300k"),
                    t("贴图 4096，要小于 4096", "4096 texture; must be under 4096"),
                    t("58.3 MB，最大 50 MB", "58.3 MB; at most 50 MB"),
                    t("在扫描 App 里降低精度后重新导出", "Lower the detail in the scanning app and export again")
                ])
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
            }
        }
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var stage: some View {
        ZStack(alignment: .topLeading) {
            RadialGradient(colors: [CheinPalette.player.raised, CheinPalette.player.ground], center: .init(x: 0.5, y: 0.4), startRadius: 0, endRadius: 260)
            L21Sticker(art: "kettle", size: 150)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(t("只有你能看到", "Only you can see this"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(.black.opacity(0.45), in: Capsule())
                .padding(12)
        }
        .frame(height: 240)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let start = dragStart ?? angle
                    if dragStart == nil { dragStart = angle }
                    angle = max(-70, min(70, start + value.translation.width * 0.6))
                }
                .onEnded { _ in dragStart = nil }
        )
        .accessibilityElement()
        .accessibilityLabel(Text(t("3D 模型预览，左右拖动可转动", "3D preview — drag left or right to turn")))
    }
}

/// `scm-rarity`: three options with a check; selecting closes the sheet.
struct L21RaritySheet: View {
    @Binding var selection: Int
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        let options = [
            (t("常驻", "Always"), t("一直都在，营业时间里到店就能收下", "Always there; collect it in the shop during opening hours")),
            (t("限时", "Limited"), t("只在你定的日子里出现，过了就收不到了", "Only on the days you set; gone after that")),
            (t("隐藏款", "Hidden"), t("满足一个条件才出现，例如晚上 8 点以后。所有到店玩家机会一样，不靠抽奖", "Appears when a condition is met, e.g. after 8 pm. Same chance for every visitor — never a lottery"))
        ]
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(t("稀有度", "Rarity")).font(.chein(.title2, weight: .bold)).foregroundStyle(palette.textPrimary).padding(.bottom, 16)
                L21Group {
                    ForEach(options.indices, id: \.self) { index in
                        if index > 0 { L21Hairline() }
                        Button {
                            selection = index
                            dismiss()
                        } label: {
                            HStack(spacing: 14) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(options[index].0).font(.chein(.body, weight: .semibold)).foregroundStyle(palette.textPrimary)
                                    Text(options[index].1).font(.chein(.footnote)).foregroundStyle(palette.textSecondary).l21Wrap()
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: selection == index ? "checkmark.circle.fill" : "circle")
                                    .font(.chein(.title3))
                                    .foregroundStyle(selection == index ? palette.accent : palette.textTertiary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .frame(minHeight: 64)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.cheinRow)
                        .accessibilityAddTraits(selection == index ? .isSelected : [])
                    }
                }
                L21Foot(text: t("不卖、不抽：没有付费抽取，也没有花钱提高机会", "Not sold, not drawn: no paid draws and no paying for better odds"))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(palette.sheet.ignoresSafeArea())
        .cheinHaptic(.selection, trigger: selection)
    }
}

/// `scm-fromapp`: three steps for importing from a scanning app's share sheet.
struct L21FromAppSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        L21RowsSheet(title: t("从扫描 App 导入", "Import from a scanning app"), rows: [
            ("1.circle", t("在 Scaniverse、Polycam 或 KIRI Engine 里打开扫好的模型", "Open the scan in Scaniverse, Polycam or KIRI Engine"), ""),
            ("2.circle", t("点「分享」或「导出」，格式选 USDZ 或 GLB", "Tap Share or Export and choose USDZ or GLB"), ""),
            ("3.circle", t("在分享面板里选「城瘾」，回到这里就能继续", "Pick Chein in the share sheet and continue here"), "")
        ], button: t("知道了", "Got it")) { dismiss() }
    }
}

extension View {
    /// S2: a sheet opened from sc-make in the role of the step that opened it (U10d role appearance): the merchant
    /// steps present light (`cheinMerchantSide()`: palette, light presentation, dark status bar and keyboard), the camera
    /// steps dark.
    @ViewBuilder func l21SheetRole(_ palette: CheinPalette) -> some View {
        if palette.side == .merchant {
            cheinMerchantSide()
        } else {
            environment(\.cheinPalette, .player)
                .cheinPageColorScheme(.dark)
                .preferredColorScheme(.dark)
        }
    }
}

/// `scm-rules` on the merchant side: the D tall sheet layout (large title, scrolling body, pinned legal + Got it) on
/// the merchant paper, Close leading in the system bar.
struct L21RulesSheet: View {
    let done: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t("收藏品怎么运作", "How collectibles work"))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(t("给商家看的规则，玩家看到的只有收藏品本身", "Rules for merchants; players only see the collectible"))
                        .font(.chein(.subhead))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 14)
                L21RulesBody()
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    Text(t("提交即表示你有权使用这件东西的样子", "Submitting means you have the right to use how it looks"))
                        .font(.chein(.caption))
                        // textSecondary, not textTertiary: merchant tertiary on the paper is 4.1:1 (< 4.5:1 for caption).
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    CheinCapsuleButton(t("知道了", "Got it"), haptic: .light) { done() }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 10)
                .padding(.bottom, 4)
                // The rules sheet is drawn on the palette's sheet ground.
                .cheinBottomFade(overlapping: 10, ground: palette.sheet)
            }
            .background(palette.sheet.ignoresSafeArea())
            .l21LargeTitle(false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { done() } label: {
                        Image(systemName: "xmark").foregroundStyle(palette.textPrimary)
                    }
                    .accessibilityLabel(Text(t("关闭", "Close")))
                }
            }
        }
    }
}

/// `scm-rules`: the rules, content-heavy (D tall sheet body).
struct L21RulesBody: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L21Label(text: t("玩家怎么拿到", "How players get it"))
            L21Group {
                L21Row(title: t("到店，在 AR 里找到它", "In the shop, found in AR"), subtitle: t("营业时间内、人在店里才能收下，每人每件一次", "Only in the shop during opening hours, once per person")) { L21RowIcon(symbol: "mappin.and.ellipse") }
                L21Hairline(inset: 60)
                L21Row(title: t("不能买卖，不能转让", "Can't be sold or traded"), subtitle: t("不是数字藏品，没有区块链，也没有二手市场", "Not an NFT, no blockchain, no resale market")) { L21RowIcon(symbol: "lock") }
                L21Hairline(inset: 60)
                L21Row(title: t("没有付费抽取", "No paid draws"), subtitle: t("隐藏款靠条件出现，不靠抽奖，也不能花钱提高机会", "Hidden ones appear by condition, never by lottery or payment")) { L21RowIcon(symbol: "gift") }
            }
            L21Label(text: t("模型要求", "Model requirements"))
            L21Group {
                L21Row(title: t("用 iPhone 直接扫", "Scan with iPhone"), subtitle: t("需要带激光雷达（LiDAR）的 Pro 机型，在 iPhone 上生成，大约 2 分钟", "Needs a Pro iPhone with LiDAR; made on the phone in about 2 minutes")) { L21RowIcon(symbol: "camera") }
                L21Hairline(inset: 60)
                L21Row(title: t("或导入 USDZ / GLB", "Or import USDZ / GLB"), subtitle: t("GLB 会自动转成 USDZ。Scaniverse、Polycam、KIRI Engine 扫好后都能导出", "GLB is converted to USDZ. Scaniverse, Polycam and KIRI Engine can all export")) { L21RowIcon(symbol: "arrow.down.circle") }
                L21Hairline(inset: 60)
                L21Row(title: t("超过 10 万个面或 2048 贴图会提醒", "Over 100k faces or 2048 textures: a warning"), subtitle: t("可以继续，跑不动的手机会改成镜头叠图", "You can continue; slow phones get a camera overlay")) { L21RowIcon(symbol: "exclamationmark.triangle") }
                L21Hairline(inset: 60)
                L21Row(title: t("超过 30 万个面、4096 贴图或 50 MB 不能用", "Over 300k faces, 4096 textures or 50 MB: blocked"), subtitle: t("在扫描 App 里降低精度后重新导出", "Lower the detail in the scanning app and export again")) { L21RowIcon(symbol: "xmark.octagon") }
            }
            L21Label(text: t("暂不接受", "Not accepted yet"))
            L21Banner(tone: .error, title: t("用 AI 从图片生成的 3D 模型", "3D models generated from photos by AI"), lines: [t("第一版只收实物扫描的模型", "The first version only takes scans of real objects")])
            L21Label(text: t("审核", "Review"))
            Text(t("通常 1 个工作日。名字和故事里不写价格、优惠和联系方式；扫的必须是你店里的东西，别人的作品、带商标或人像的东西要先取得授权。", "Usually 1 working day. No prices, offers or contact details in the name or story; it must be something in your shop — other people's work, trademarks or portraits need permission first."))
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
                .l21Wrap()
                .padding(.horizontal, 6)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 12)
    }
}

#if DEBUG
private struct L21MakePreview: View {
    let state: String
    var body: some View { L21MakePage(initial: state).environmentObject(L21Nav()) }
}

#Preview("sc-make intro") { L21MakePreview(state: "intro") }
#Preview("sc-make no-lidar") { L21MakePreview(state: "no-lidar") }
#Preview("sc-make ready") { L21MakePreview(state: "ready") }
#Preview("sc-make capturing") { L21MakePreview(state: "capturing") }
#Preview("sc-make low-light") { L21MakePreview(state: "low-light") }
#Preview("sc-make flip") { L21MakePreview(state: "flip") }
#Preview("sc-make processing") { L21MakePreview(state: "processing") }
#Preview("sc-make process-error") { L21MakePreview(state: "process-error") }
#Preview("sc-make import") { L21MakePreview(state: "import") }
#Preview("sc-make heavy") { L21MakePreview(state: "heavy") }
#Preview("sc-make blocked") { L21MakePreview(state: "blocked") }
#Preview("sc-make details") { L21MakePreview(state: "details") }
#Preview("sc-make rejected") { L21MakePreview(state: "rejected") }
#Preview("sc-make preview") { L21MakePreview(state: "preview") }
#Preview("sc-make submitted") { L21MakePreview(state: "submitted") }
#Preview("sc-make f-empty") { L21MakePreview(state: "f-empty") }
#Preview("sc-make f-focused") { L21MakePreview(state: "f-focused") }
#Preview("sc-make f-filled") { L21MakePreview(state: "f-filled") }
#Preview("sc-make f-error") { L21MakePreview(state: "f-error") }
#Preview("sc-make f-loading") { L21MakePreview(state: "f-loading") }
#endif
