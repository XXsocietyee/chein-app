import CheinAssets
import CheinDesign
import CheinRoute
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

// MARK: - station-reveal · 显形 (creator: template editor → station → 扫码 · 显形)

enum RevealMetric {
    static let radius = CheinPaperMetric.listRadius
    static let row: CGFloat = 64
    static let well: CGFloat = 40
    static let stage: CGFloat = 230
    static let seal: CGFloat = 40
    static let limitBytes = 10 * 1024 * 1024
}

struct StationRevealPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var config: L20RevealConfig?
    @State private var loadFailed = false
    @State private var busy: String?
    @State private var tooBig: String?
    @State private var privacyOK = false
    @State private var points = "20"
    @State private var saving = false
    @State private var saved = 0
    @State private var angle: Double = 0
    @State private var modeSheet = false
    @State private var howto = false
    @State private var fromApp = false
    @State private var privacy = false
    @State private var shared = false
    @State private var importing = false
    @State private var confirmDelete = false
    @State private var whyRejected = false
    @State private var trying = false
    @State private var picture: PhotosPickerItem?
    @State private var marker: PhotosPickerItem?
    @State private var pictureData: Data?
    @State private var markerData: Data?
    // f-* import form (forms-1219g)
    @State private var modelName = ""
    @State private var formMode: L20RevealMode = .plane
    @State private var widthMeters = ""
    @State private var heightMeters = ""
    @State private var fallbackOn = true

    private var state: String { session.state }
    private var source: CheinSource<L20RevealData> { L20RevealSource.source("station-reveal") }
    private var isForm: Bool { state.hasPrefix("f-") }
    private func t(_ zh: String, _ en: String) -> String { L20Copy.both(zh, en).text(lang) }

    var body: some View {
        VStack(spacing: 0) {
            PlayNav(title: nil)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(isForm ? t("导入 3D 模型", "Import a 3D model") : t("显形", "Reveal"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, isForm ? CheinFormMetrics.titleToSubtitle : CheinSpace.side)
                    content
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.interactively)
            .cheinFormDock { dock }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .task(id: state) { await load() }
        .cheinHaptic(.success, trigger: saved)
        .sheet(isPresented: $modeSheet) { modePicker }
        .sheet(isPresented: $howto) { howtoSheet }
        .sheet(isPresented: $fromApp) { fromAppSheet }
        .sheet(isPresented: $privacy) { privacySheet }
        .sheet(isPresented: $shared) { sharedSheet }
        .fileImporter(isPresented: $importing, allowedContentTypes: Self.modelTypes) { result in
            if case .success(let url) = result { upload(url) }
        }
        .alert(t("删除 3D 模型？", "Delete 3D model?"), isPresented: $confirmDelete) {
            Button(t("删除", "Delete"), role: .destructive) { config?.model = nil; session.pulse(.warning) }
            Button(t("取消", "Cancel"), role: .cancel) {}
        } message: { Text(t("玩家会看到显形图立牌", "Players will see the stand-up card")) }
        .alert(t("未通过", "Not approved"), isPresented: $whyRejected) {
            Button(t("知道了", "OK"), role: .cancel) {}
        } message: { Text(config?.model?.reason ?? t("第一版只收实物扫描的模型，请换成扫描模型后重新提审", "Only scans of real objects for now; replace it and resubmit")) }
        .cheinCover(isPresented: $trying) {
            ARRevealView(start: config?.mode == .marker ? "marker-find" : "plane-find", config: config, previewOnly: true)
                .environment(\.cheinLang, lang)
        }
        .onChange(of: picture) { _, item in load(item) { pictureData = $0 } }
        .onChange(of: marker) { _, item in load(item) { markerData = $0 } }
    }

    static var modelTypes: [UTType] {
        [UTType(filenameExtension: "glb"), UTType(filenameExtension: "usdz") ?? .usdz].compactMap { $0 }
    }

    // MARK: load

    private func load() async {
        switch source {
        case .unavailable:
            config = nil
        case .sample:
            config = L20RevealSample.config(for: state)
            busy = state == "uploading" ? "upload" : state == "converting" ? "convert" : nil
            tooBig = state == "too-big" ? "stone-lion.glb · 14.8 MB" : nil
            privacyOK = state != "privacy"
            if state == "privacy" { privacy = true }
            if state == "shared" { shared = true }
            if ["f-filled", "f-error", "f-loading", "f-focused"].contains(state) {
                modelName = state == "f-focused" ? "信号塔" : "信号塔灯笼"
                widthMeters = "1.2"
                heightMeters = "2.4"
            }
            if let busy {
                try? await Task.sleep(for: .seconds(1.4))
                guard session.pageID == "station-reveal", self.busy == busy else { return }
                self.busy = nil
                config?.model = busy == "convert"
                    ? L20RevealModel(name: "xinhao-lantern.usdz", size: "7.1 MB", faces: "5.2 万", texture: "2048²", convertedFromUSDZ: true)
                    : L20RevealModel(name: "xinhao-lantern.glb", size: "6.4 MB", faces: "4.8 万", texture: "2048²")
                session.pulse(.success)
            }
        case .live(let data):
            switch await data.revealConfig(params: session.params) {
            case .loaded(let value):
                config = value
                points = "\(value.points)"
                loadFailed = false
            case .failed, .empty:
                loadFailed = true
            case .loading:
                break
            }
        }
    }

    private func load(_ item: PhotosPickerItem?, into: @escaping (Data) -> Void) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                into(data)
                session.pulse(.selection)
            }
        }
    }

    // MARK: content

    @ViewBuilder private var content: some View {
        if case .unavailable = source {
            CheinUnavailable(actionTitle: L20Copy.both("返回", "Back")) { session.back() }
        } else if loadFailed {
            StateBox(system: "exclamationmark.triangle", title: "显形设置没加载出来", action: "重试") {
                loadFailed = false
                Task { await load() }
            }
        } else if let config {
            if isForm { importForm(config) } else { editor(config) }
        } else {
            VStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { _ in
                    CheinRadius.continuous(RevealMetric.radius).fill(CheinColor.surface).frame(minHeight: RevealMetric.row)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder private func editor(_ config: L20RevealConfig) -> some View {
        RevealCard {
            HStack(spacing: 14) {
                CheinSeal("\(config.stationNumber)", size: RevealMetric.seal, rotation: -4)
                VStack(alignment: .leading, spacing: 3) {
                    Text(config.stationName)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(t("第 \(config.stationNumber) 站 · 扫码 · 显形", "Stop \(config.stationNumber) · Scan · reveal"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: RevealMetric.row)
            .accessibilityElement(children: .combine)
        }
        RevealHeader(t("显形图", "Reveal picture"))
        PhotosPicker(selection: $picture, matching: .images) {
            RevealPicture(url: config.pictureURL, sample: sample ? L20RevealSample.picture : nil, data: pictureData, ratio: 16 / 9, chip: t("更换", "Change"))
        }
        .buttonStyle(RevealPress())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(t("更换显形图", "Change picture")))
        RevealCard {
            HStack(spacing: 14) {
                Text(t("图片宽度", "Width"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Slider(value: Binding(get: { Double(self.config?.width ?? 60) }, set: { self.config?.width = Int($0) }), in: 20...100, step: 5)
                    .tint(CheinColor.primaryFill)
                    .accessibilityLabel(Text(t("图片宽度", "Width")))
                Text("\(config.width)%")
                    .font(.chein(.body))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: RevealMetric.row)
        }
        .padding(.top, 12)
        RevealHeader(t("出现方式", "How it appears"))
        RevealCard {
            RevealRow(symbol: "sparkles", title: config.mode.label.text(lang), sub: config.mode.sub.text(lang)) { modeSheet = true }
        }
        RevealFoot(t("手机跑不动时自动改成叠图", "Falls back to a picture on older phones"))
        if config.mode == .marker {
            RevealHeader(t("识别图", "Marker photo"))
            PhotosPicker(selection: $marker, matching: .images) {
                RevealPicture(url: config.markerURL, sample: sample ? L20RevealSample.marker : nil, data: markerData, ratio: 4 / 3, chip: t("更换", "Change"))
            }
            .buttonStyle(RevealPress())
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(t("更换识别图", "Change marker")))
            RevealFoot(t("现场实物的正面照片", "A front photo of the real object"))
        }
        if config.mode != .none {
            RevealHeader(t("3D 模型", "3D model"), trailing: t("选填", "Optional"))
            modelSection(config)
        }
        RevealHeader(t("奖励", "Reward"))
        CheinTextField(t("奖励分", "Points"), text: $points, helper: "0–200", keyboard: .number)
            .padding(.horizontal, CheinSpace.side)
        RevealCard {
            RevealRow(symbol: "camera.viewfinder", title: t("在镜头里试一下", "Try it in the camera"), sub: t("只有你能看到", "Only you see it")) { trying = true }
        }
        .padding(.top, CheinSpace.titleToContent)
    }

    @ViewBuilder private func modelSection(_ config: L20RevealConfig) -> some View {
        if let busy {
            RevealCard {
                HStack(spacing: 14) {
                    RevealWell(symbol: "cube")
                    VStack(alignment: .leading, spacing: 6) {
                        Text(busy == "convert" ? t("正在转成 GLB", "Converting to GLB") : t("上传中", "Uploading"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(busy == "convert" ? "xinhao-lantern.usdz · 7.1 MB" : "xinhao-lantern.glb · 6.4 MB")
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                        ProgressView()
                            .progressViewStyle(.linear)
                            .tint(CheinColor.primaryFill)
                    }
                    ProgressView().tint(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 12)
            }
        } else if let model = config.model {
            RevealCard {
                RevealStage(angle: $angle, approved: model.review == .approved, label: t("本人预览", "Only you"), hint: t("左右拖动转动", "Drag to turn"))
            }
            RevealCard {
                RevealStatusRow(review: model.review, detail: statusDetail(model), lang: lang) {
                    if model.review == .rejected { whyRejected = true }
                }
            }
            .padding(.top, 12)
            if model.heavy {
                RevealCard {
                    RevealStatusRow(tone: CheinColor.warning, title: t("模型偏大", "Heavy model"), detail: t("建议 10 万面、2048² 以内", "Keep under 100K faces, 2048²"))
                }
                .padding(.top, 12)
            }
            RevealCard {
                RevealKV(t("文件", "File"), model.name)
                RevealKV(t("大小", "Size"), model.size, divider: true)
                RevealKV(t("面数", "Faces"), model.faces, warn: model.heavy, divider: true)
                RevealKV(t("贴图", "Texture"), model.texture, warn: model.heavy, divider: true)
                if model.convertedFromUSDZ { RevealKV(t("格式", "Format"), "USDZ → GLB", divider: true) }
            }
            .padding(.top, 12)
            RevealCard {
                if model.review == .rejected {
                    RevealRow(symbol: "arrow.clockwise", title: t("重新提审", "Resubmit")) { resubmit() }
                } else {
                    RevealRow(symbol: "arrow.triangle.2.circlepath", title: t("转动模型", "Turn the model"), chevron: false) {
                        withAnimation(CheinMotion.pop) { angle += 45 }
                    }
                }
                RevealRow(symbol: "doc", title: t("替换", "Replace"), divider: true) { pickFile() }
                RevealRow(symbol: nil, title: t("删除模型", "Delete model"), destructive: true, chevron: false, divider: true) { confirmDelete = true }
            }
            .padding(.top, 12)
        } else {
            if let tooBig {
                RevealCard {
                    RevealStatusRow(tone: CheinColor.destructive, title: t("文件太大", "File too large"), detail: tooBig)
                }
                .padding(.bottom, 12)
            }
            importRows
            RevealFoot(tooBig != nil ? t("单个文件最大 10MB，压缩后再试", "Max 10 MB per file; compress and retry") : t("没有模型时显示显形图立牌", "Without a model players see a stand-up card"), error: tooBig != nil)
        }
    }

    private var importRows: some View {
        RevealCard {
            RevealRow(symbol: "doc.fill", tint: CheinColor.accent, title: t("从「文件」导入", "Import from Files"), sub: t("GLB 或 USDZ · 最大 10MB", "GLB or USDZ · up to 10 MB")) { pickFile() }
            RevealRow(symbol: "square.and.arrow.up", title: t("从扫描 App 导入", "From a scanning app"), sub: "Scaniverse · Polycam", divider: true) { fromApp = true }
            RevealRow(symbol: "info.circle", title: t("怎么做 3D 模型", "How to make a 3D model"), divider: true) { howto = true }
        }
    }

    private func statusDetail(_ model: L20RevealModel) -> String {
        switch model.review {
        case .rejected: model.reason ?? t("像是 AI 生成的模型", "Looks AI-generated")
        case .approved: t("玩家扫中这一站就能看到", "Players see it when they scan here")
        case .hold: t("通过前玩家看到立牌", "Players see the card until approved")
        }
    }

    // MARK: f-* import form (forms-1219g `W('station-reveal')`)

    @ViewBuilder private func importForm(_ config: L20RevealConfig) -> some View {
        let filled = state != "f-empty"
        let error = state == "f-error"
        Text(t("第 \(config.stationNumber) 站 · \(config.stationName)", "Stop \(config.stationNumber) · \(config.stationName)"))
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinFormMetrics.titleToFirstField)
        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
            CheinPickerField(
                t("模型文件", "Model file"),
                value: filled ? (error ? "xinhao-tower-full.usdz" : "xinhao-lantern.glb") : nil,
                code: filled ? (error ? "48 MB" : "6.4 MB") : nil,
                error: error ? t("超过 10 MB，请压缩后再导入", "Over 10 MB; compress it and try again") : nil
            ) { pickFile() }
            CheinTextField(t("模型名称", "Model name"), text: $modelName, limit: 20)
            CheinFormGroupTitle(t("出现方式", "How it appears"))
            CheinSegmentedChoice(t("出现方式", "How it appears"), selection: $formMode, options: [(L20RevealMode.plane, t("放在地上", "On the ground")), (L20RevealMode.marker, t("认一张图", "On a picture"))])
            CheinSplitFields {
                CheinTextField(t("宽度（米）", "Width (m)"), text: $widthMeters, keyboard: .decimal, compact: true)
                CheinTextField(t("高度（米）", "Height (m)"), text: $heightMeters, keyboard: .decimal, compact: true)
            }
            CheinToggleField(t("手机跑不动时改成叠图", "Use a picture on older phones"), isOn: $fallbackOn)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: dock

    @ViewBuilder private var dock: some View {
        if source.isLive || sample, config != nil {
            if isForm {
                CheinCapsuleButton(t("上传并提交审核", "Upload and submit"), isLoading: state == "f-loading") { session.setState("review") }
                    .disabled(state == "f-empty" || state == "f-error" || modelName.trimmingCharacters(in: .whitespaces).isEmpty)
            } else if config?.model?.review == .rejected {
                CheinCapsuleButton(t("重新提审", "Resubmit")) { resubmit() }
            } else {
                CheinCapsuleButton(t("保存", "Save"), isLoading: saving, haptic: .success) { save() }
                    .disabled(busy != nil)
            }
        }
    }

    private var sample: Bool { if case .sample = source { return true } else { return false } }

    // MARK: actions

    private func pickFile() {
        guard privacyOK else { privacy = true; return }
        importing = true
    }

    private func upload(_ url: URL) {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= RevealMetric.limitBytes else {
            tooBig = "\(url.lastPathComponent) · \(String(format: "%.1f", Double(size) / 1_048_576)) MB"
            config?.model = nil
            session.pulse(.error)
            return
        }
        tooBig = nil
        let converts = url.pathExtension.lowercased() == "usdz"
        busy = converts ? "convert" : "upload"
        Task {
            defer { busy = nil }
            if let data = L20RevealSource.data {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                switch await data.revealUpload(file: url, params: session.params) {
                case .loaded(let model): config?.model = model; session.pulse(.success)
                default: session.report(L20Copy.both("没上传成功，请重试", "Upload failed. Please try again"), haptic: .error)
                }
            } else {
                try? await Task.sleep(for: .seconds(1.4))
                config?.model = L20RevealModel(name: url.lastPathComponent, size: String(format: "%.1f MB", Double(size) / 1_048_576), faces: "4.8 万", texture: "2048²", convertedFromUSDZ: converts)
                session.pulse(.success)
            }
        }
    }

    private func resubmit() {
        config?.model?.review = .hold
        config?.model?.reason = nil
        session.report(L20Copy.both("已重新提审", "Resubmitted"), haptic: .success)
    }

    private func save() {
        guard var current = config, !saving else { return }
        current.points = min(200, max(0, Int(points) ?? 0))
        saving = true
        Task {
            defer { saving = false }
            if let data = L20RevealSource.data {
                guard await data.revealSave(current, params: session.params) else {
                    session.report(L20Copy.both("没保存成功，请重试", "Couldn’t save. Please try again"), haptic: .error)
                    return
                }
            } else {
                try? await Task.sleep(for: .seconds(0.9))
            }
            config = current
            saved += 1
            session.report(L20Copy.both("已保存", "Saved"))
        }
    }

    // MARK: sheets

    private var modePicker: some View {
        RevealSheet(title: t("出现方式", "How it appears")) {
            RevealCard {
                ForEach(Array(L20RevealMode.allCases.enumerated()), id: \.offset) { index, mode in
                    RevealOption(title: mode.label.text(lang), sub: mode.sub.text(lang), on: config?.mode == mode, divider: index > 0) {
                        config?.mode = mode
                        session.pulse(.selection)
                        modeSheet = false
                    }
                }
            }
            RevealFoot(t("放在地上、认一张图可以加 3D 模型", "On the ground / on a picture can use a 3D model"))
        }
        .presentationDetents([.medium])
    }

    private var howtoSheet: some View {
        RevealSheet(title: t("导入 3D 模型", "Import a 3D model")) {
            RevealHeader(t("用 iPhone 扫", "Scan with iPhone"), top: 0)
            RevealSteps(steps: [t("实物放在光线均匀处", "Even light around the object"), t("绕一圈，高中低三个角度", "Walk around it at three heights"), t("导出 USDZ", "Export as USDZ")])
            RevealFoot(t("物体扫描需要带激光雷达的 iPhone Pro", "Object Capture needs an iPhone Pro with LiDAR"))
            RevealHeader(t("用扫描 App", "With a scanning app"))
            RevealSteps(steps: [t("打开扫好的模型", "Open the scanned model"), t("分享，格式选 GLB / USDZ", "Share as GLB or USDZ"), t("选「城瘾」或存到「文件」", "Pick Chein or save to Files")])
            RevealHeader(t("文件要求", "File rules"))
            RevealCard {
                RevealKV(t("格式", "Format"), "GLB / USDZ")
                RevealKV(t("大小", "Size"), t("最大 10MB", "Up to 10 MB"), divider: true)
                RevealKV(t("面数", "Faces"), t("10 万以内", "Under 100K"), divider: true)
                RevealKV(t("贴图", "Texture"), "2048²", divider: true)
            }
            RevealHeader(t("暂不接受", "Not accepted yet"))
            RevealCard {
                RevealStatusRow(tone: CheinColor.destructive, title: t("AI 从图片生成的模型", "AI-generated from photos"), detail: t("备案后再开放", "After registration"))
            }
            RevealFoot(t("上传后进入审核，通过前只有你能看到。只上传你有权使用的东西。", "Uploads are reviewed and only you can see them until approved. Only upload things you have the right to use."))
            CheinCapsuleButton(t("从「文件」导入", "Import from Files")) { howto = false; pickFile() }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
        }
        .presentationDetents([.large])
    }

    private var fromAppSheet: some View {
        RevealSheet(title: t("从扫描 App 导入", "From a scanning app")) {
            RevealSteps(steps: [t("打开扫好的模型", "Open the scanned model"), t("点「分享」，选 GLB 或 USDZ", "Tap Share, pick GLB or USDZ"), t("在分享面板里选「城瘾」", "Pick Chein in the share sheet")])
            CheinCapsuleButton(t("知道了", "Got it"), haptic: .light) { fromApp = false }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
        .presentationDetents([.medium])
    }

    private var privacySheet: some View {
        RevealSheet(title: t("隐私保护", "Privacy")) {
            RevealCard {
                RevealRow(symbol: "lock.shield", title: t("只在用到时收集", "Only collected when used"))
                RevealRow(symbol: "gearshape", title: t("随时可以撤回", "Withdraw any time"), sub: t("设置 · 隐私与定位", "Settings · Privacy"), divider: true)
            }
            VStack(spacing: CheinFormMetrics.buttonGap) {
                CheinLegalLine(t("继续即表示同意《用户服务协议》《隐私保护指引》", "By continuing you agree to the Terms and Privacy Policy"))
                CheinCapsuleButton(t("同意并继续", "Agree and continue")) {
                    privacyOK = true
                    privacy = false
                    Task { try? await Task.sleep(for: .seconds(0.35)); importing = true }
                }
                CheinCapsuleButton(t("暂不同意", "Not now"), kind: .secondary, haptic: .light) { privacy = false }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
        }
        .presentationDetents([.medium])
    }

    private var sharedSheet: some View {
        RevealSheet(title: t("收到一个 3D 模型", "A 3D model arrived")) {
            RevealCard {
                RevealRow(symbol: "cube", title: "xinhao-lantern.usdz", sub: t("来自 Polycam · 7.1 MB", "From Polycam · 7.1 MB"))
            }
            RevealHeader(t("用在哪一站", "Use at"))
            RevealCard {
                RevealOption(title: t("第 3 站 · 外滩信号塔", "Stop 3 · Bund Signal Tower"), sub: t("放在地上", "On the ground"), on: true) {}
                RevealOption(title: t("第 5 站 · 和平饭店", "Stop 5 · Peace Hotel"), sub: t("认一张图", "On a picture"), on: false, divider: true) {}
            }
            RevealFoot(t("USDZ 会自动转成 GLB", "USDZ converts to GLB"))
            CheinCapsuleButton(t("用在这一站", "Use here")) {
                shared = false
                privacyOK = true
                busy = "convert"
                Task {
                    try? await Task.sleep(for: .seconds(1.4))
                    busy = nil
                    config?.model = L20RevealModel(name: "xinhao-lantern.usdz", size: "7.1 MB", faces: "5.2 万", texture: "2048²", convertedFromUSDZ: true)
                    session.pulse(.success)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
        .presentationDetents([.large])
    }
}

extension CheinSource {
    var isLive: Bool {
        if case .live = self { return true }
        return false
    }
}

// MARK: - lane-private pieces (kit requests: picture well with a change chip, radio option row, status row)

struct RevealPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct RevealCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(RevealMetric.radius))
            .clipShape(CheinRadius.continuous(RevealMetric.radius))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct RevealHeader: View {
    let title: String
    var trailing: String?
    var top: CGFloat

    init(_ title: String, trailing: String? = nil, top: CGFloat = CheinSpace.titleToContent) {
        self.title = title
        self.trailing = trailing
        self.top = top
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            if let trailing { Text(trailing) }
        }
        .font(.chein(.footnote))
        .foregroundStyle(CheinColor.textSecondary)
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, top)
        .padding(.bottom, 8)
        .accessibilityAddTraits(.isHeader)
    }
}

struct RevealFoot: View {
    let text: String
    var error = false

    init(_ text: String, error: Bool = false) {
        self.text = text
        self.error = error
    }

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(error ? CheinColor.destructive : CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, 8)
    }
}

struct RevealWell: View {
    let symbol: String
    var tint: Color = CheinColor.textPrimary

    var body: some View {
        Image(systemName: symbol)
            .font(.chein(.body, weight: .semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(tint)
            .frame(width: RevealMetric.well, height: RevealMetric.well)
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityHidden(true)
    }
}

struct RevealRow: View {
    let symbol: String?
    var tint: Color = CheinColor.textPrimary
    let title: String
    var sub: String?
    var destructive = false
    var chevron = true
    var divider = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if divider {
                Rectangle().fill(CheinColor.separator).frame(height: 0.5)
                    .padding(.leading, symbol == nil ? CheinSpace.side : CheinSpace.side + RevealMetric.well + 14)
            }
            if let action {
                Button(action: action) { row }.buttonStyle(RevealPress())
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
    }

    private var row: some View {
        HStack(spacing: 14) {
            if let symbol { RevealWell(symbol: symbol, tint: tint) }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                if let sub {
                    Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if action != nil, chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 12)
        .frame(minHeight: RevealMetric.row)
        .contentShape(Rectangle())
    }
}

struct RevealOption: View {
    let title: String
    var sub: String?
    let on: Bool
    var divider = false
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if divider { Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, CheinSpace.side) }
            Button(action: action) {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        if let sub { Text(sub).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                        .font(.chein(.title3))
                        .foregroundStyle(on ? CheinColor.primaryFill : CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 12)
                .frame(minHeight: RevealMetric.row)
                .contentShape(Rectangle())
            }
            .buttonStyle(RevealPress())
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}

struct RevealKV: View {
    let label: String
    let value: String
    var warn = false
    var divider = false

    init(_ label: String, _ value: String, warn: Bool = false, divider: Bool = false) {
        self.label = label
        self.value = value
        self.warn = warn
        self.divider = divider
    }

    var body: some View {
        VStack(spacing: 0) {
            if divider { Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, CheinSpace.side) }
            HStack {
                Text(label).foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: 8)
                Text(value).foregroundStyle(warn ? CheinColor.warning : CheinColor.textSecondary)
            }
            .font(.chein(.body))
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 12)
            .frame(minHeight: 52)
            .accessibilityElement(children: .combine)
        }
    }
}

struct RevealStatusRow: View {
    let tone: Color
    let title: String
    let detail: String
    var action: (() -> Void)?

    init(tone: Color, title: String, detail: String, action: (() -> Void)? = nil) {
        self.tone = tone
        self.title = title
        self.detail = detail
        self.action = action
    }

    init(review: L20RevealReview, detail: String, lang: CheinLang, action: (() -> Void)? = nil) {
        switch review {
        case .hold: self.init(tone: CheinColor.warning, title: L20Copy.both("待审核", "In review").text(lang), detail: detail, action: nil)
        case .approved: self.init(tone: CheinColor.success, title: L20Copy.both("已通过", "Approved").text(lang), detail: detail, action: nil)
        case .rejected: self.init(tone: CheinColor.destructive, title: L20Copy.both("未通过", "Not approved").text(lang), detail: detail, action: action)
        }
    }

    var body: some View {
        let row = HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(tone).frame(width: 8, height: 8).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(detail).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if action != nil {
                Image(systemName: "info.circle").foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        if let action {
            Button(action: action) { row }.buttonStyle(RevealPress())
        } else {
            row.accessibilityElement(children: .combine)
        }
    }
}

struct RevealSteps: View {
    let steps: [String]

    var body: some View {
        RevealCard {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                VStack(spacing: 0) {
                    if index > 0 { Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, CheinSpace.side + 40) }
                    HStack(spacing: 14) {
                        Circle()
                            .fill(CheinColor.strong)
                            .frame(width: 26, height: 26)
                            .overlay {
                                Text("\(index + 1)")
                                    .font(.chein(.footnote, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                        Text(step)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// System sheet: Close leading (`.cancellationAction`), inline title, our sheet ground.
struct RevealSheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content() }
                    .padding(.top, 8)
                    .padding(.bottom, CheinSpace.titleToContent)
            }
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L20Copy.both("关闭", "Close").text(lang)) { dismiss() }
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.sheet)
        .presentationCornerRadius(CheinRadius.sheet)
    }
}

/// 显形图 / 识别图 well: the picked photo, the live URL, or (previews) the prototype picture, with a 更换 chip.
struct RevealPicture: View {
    let url: URL?
    let sample: String?
    let data: Data?
    let ratio: CGFloat
    let chip: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Color.clear
            .aspectRatio(ratio, contentMode: .fit)
            .overlay { picture }
            .background(CheinColor.raised)
            .clipShape(CheinRadius.continuous(RevealMetric.radius))
            .overlay(alignment: .bottomLeading) {
                Label(chip, systemImage: "camera.fill")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(12)
            }
    }

    @ViewBuilder private var picture: some View {
        #if canImport(UIKit)
        if let data, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            remote
        }
        #else
        remote
        #endif
    }

    @ViewBuilder private var remote: some View {
        if let url {
            CheinRemotePicture(url: url, title: L20Copy.both("图片没有加载出来", "Couldn't load the picture").text(lang), fill: CheinColor.raised, ink: CheinColor.textSecondary)
        } else if let sample {
            CheinPicture(sample)
        } else {
            Image(systemName: "photo")
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textTertiary)
        }
    }
}

/// 本人预览: the stand-in model turns with the finger (1:1, interruptible) — the signature element of this page.
struct RevealStage: View {
    @Binding var angle: Double
    let approved: Bool
    let label: String
    let hint: String
    @State private var start: Double?

    var body: some View {
        ZStack {
            RadialGradient(colors: [CheinColor.raised, CheinColor.ground], center: UnitPoint(x: 0.5, y: 0.3), startRadius: 0, endRadius: 220)
            Image(systemName: "lamp.table.fill")
                .font(.chein(.largeTitle))
                .imageScale(.large)
                .foregroundStyle(CheinColor.warning)
                .rotation3DEffect(.degrees(angle + 30), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .shadow(color: CheinColor.ground.opacity(0.6), radius: 10, y: 14)
                .accessibilityHidden(true)
            if approved {
                CheinSeal("显", size: 58, rotation: -8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(12)
            }
        }
        .frame(maxWidth: .infinity, minHeight: RevealMetric.stage)
        .overlay(alignment: .topLeading) {
            Text(label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(CheinColor.ground.opacity(0.45), in: Capsule())
                .padding(12)
        }
        .overlay(alignment: .bottom) {
            Text(hint).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary).padding(.bottom, 10)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    if start == nil { start = angle }
                    angle = (start ?? 0) + Double(value.translation.width) * 0.8
                }
                .onEnded { _ in start = nil }
        )
        .accessibilityElement()
        .accessibilityLabel(Text(label))
        .accessibilityAdjustableAction { direction in
            angle += direction == .increment ? 45 : -45
        }
    }
}
