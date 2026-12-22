import CheinDesign
import CheinRoute
import ImageIO
import SceneKit
import SwiftUI

// MARK: - sc-make (L21Studio): the page
//
// Three pages, as in handoff/ui2-1222/r4-phones.html #mk: walk around it (camera, dark) → two sentences (light) → on
// the counter (light). The HTML decides what is shown and in what order; the system gives the components: the capture
// view, navigation bar with Close leading, menus, confirmation dialogs, the file importer, date pickers, the
// segmented control, the print panel and the share sheet.

struct L21StudioPage: View {
    let initial: String
    let isRoot: Bool

    @StateObject private var flow: L21StudioFlow
    @ObservedObject private var builder = L21StudioBuilder.shared
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var importing = false
    @State private var confirmCode = false
    @State private var confirmRetire = false
    @State private var confirmClear = false
    @State private var picture: CGImage?
    @State private var shareFile: L21StudioCardFile?
    @State private var sentTick = 0
    @FocusState private var focus: Field?

    enum Field: Hashable { case name, story, hint }

    static let cameraStates: Set<String> = ["intro", "ready", "capturing", "low-light", "flip", "processing", "process-error"]
    static let writeStates: Set<String> = ["details", "rejected", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
    static let counterStates: Set<String> = ["submitted", "counter", "paused", "retired"]
    static let checkStates: Set<String> = ["import", "heavy", "blocked", "preview"]

    init(initial: String, isRoot: Bool) {
        self.initial = initial
        self.isRoot = isRoot
        _flow = StateObject(wrappedValue: L21StudioFlow(initial: initial, source: L21StudioSources.current(), canScan: L21StudioCaptureSupport.canScan))
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    /// A live session follows the server; the review host (samples) keeps the state it was opened on.
    private var routeByServer: Bool {
        CheinData.resolve(L21StudioSource.self) != nil || initial == "normal"
    }

    var body: some View {
        Group {
            if Self.cameraStates.contains(flow.state) {
                camera
            } else {
                light
            }
        }
        .task {
            flow.setLanguage { zh, en in lang == .en ? en : zh }
            seedReviewSample()
            await flow.load(routeByServer: routeByServer)
            flow.showReviewSample(initial)
            if initial == "f-focused" { focus = .name }
            await loadPicture()
        }
        .onChange(of: builder.phase) { _, phase in
            // Someone else's build (another account or shop on this phone) is not this page's.
            guard flow.ownsBuild else { return }
            switch phase {
            case .done:
                flow.takeBuilt()
                if flow.state == "processing" { flow.state = "preview" }
            case .failed:
                if flow.state == "processing" { flow.state = "process-error" }
            default:
                break
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: L21StudioModelTypes.all) { result in
            guard case .success(let url) = result else { return }
            switch L21StudioImport.take(url, sessions: flow.filesRoot) {
            case .ready(let file):
                flow.dropCandidate()
                flow.candidate = file
                flow.state = file.bytes > L21StudioFiles.uploadLimit * 8 / 10 ? "heavy" : "import"
            case .refused(let name, let check):
                flow.refused = (name, check)
                flow.state = "blocked"
            case .unreadable:
                flow.note = t("这个文件打不开", "This file can't be opened")
            }
        }
        .cheinHaptic(.success, trigger: sentTick)
        .onChange(of: flow.item?.status) { _, status in
            // The merchant home row under the cover follows the item (kept from the old page).
            guard let status else { return }
            switch status {
            case .review: nav.merchantRow = "review"
            case .live: nav.merchantRow = "live"
            case .paused: nav.merchantRow = "paused"
            case .rejected: nav.merchantRow = "rejected"
            case .retired: nav.merchantRow = "none"
            case .draft: break
            }
        }
    }

    private func leave() {
        nav.close(rootCover: isRoot)
    }

    // MARK: 1 · walk around it (dark)

    @ViewBuilder private var camera: some View {
        switch flow.state {
        case "processing": processing
        case "process-error": processError
        default: capture
        }
    }

    @ViewBuilder private var capture: some View {
        #if os(iOS) && canImport(RealityKit) && !targetEnvironment(simulator)
        if flow.canScan {
            L21StudioCaptureView(title: t("招牌收藏品", "Signature collectible"), sessions: flow.filesRoot, leave: { leave() }, finished: { folder in
                builder.build(folder: folder, key: flow.storeKey)
                flow.state = "processing"
            }, report: { flow.state = $0 }, importFile: { importing = true })
        } else {
            standIn
        }
        #else
        standIn
        #endif
    }

    /// Builds without Object Capture (simulator, Mac, review host): the same words over a still picture. A live
    /// session never lands here; it starts at the file picker (no-lidar).
    private var standIn: some View {
        darkFrame(title: flow.state == "intro" || flow.state == "ready" ? t("招牌收藏品", "Signature collectible") : nil) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ZStack {
                    L21StudioRing(lit: flow.state == "capturing" ? 33 : flow.state == "low-light" ? 20 : 0, dim: flow.state == "low-light")
                        .opacity(flow.state == "capturing" || flow.state == "low-light" ? 1 : 0)
                    L21Sticker(art: "kettle", size: 130)
                        .rotationEffect(.degrees(flow.state == "flip" ? 180 : 0))
                }
                .frame(maxWidth: 340, maxHeight: 340)
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                darkCopy
            }
        }
    }

    private var darkCopy: some View {
        let words: (String, String) = {
            switch flow.state {
            case "ready": return (t("框住它", "Fit the box to it"), t("框要贴着它的边", "Keep the box close to its edges"))
            case "capturing": return (t("绕着它走一圈", "Walk around it"), t("33 张照片", "33 pictures"))
            case "low-light": return (t("太暗了", "Too dark"), t("开一盏灯再继续", "Turn on a light, then go on"))
            case "flip": return (t("翻过来", "Turn it over"), t("底朝外放好", "Underside facing out"))
            default: return (t("放在桌上", "Put it on a table"), t("四周留出走一圈的地方", "Leave room to walk around it"))
            }
        }()
        return VStack(spacing: 6) {
            Text(words.0)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text(words.1)
                .font(.chein(.subhead))
                .foregroundStyle(.white.opacity(0.65))
            Group {
                switch flow.state {
                case "intro":
                    Button(t("开始", "Start")) { flow.state = "ready" }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    Button(t("导入模型文件", "Import a model file")) { importing = true }
                        .buttonStyle(.cheinText)
                case "ready":
                    Button(t("开始绕圈", "Start walking around")) { flow.state = "capturing" }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                case "capturing", "low-light":
                    Button(t("翻过来，扫底下", "Turn it over")) { flow.state = "flip" }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                        .disabled(true)
                case "flip":
                    Button(t("翻好了", "It's turned over")) { flow.state = "capturing" }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    Button(t("底下不用扫", "Skip the underside")) { flow.state = "processing" }
                        .buttonStyle(.cheinText)
                default:
                    EmptyView()
                }
            }
            .padding(.top, 10)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 24)
    }

    private var processing: some View {
        darkFrame(title: nil) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                L21StudioRing(lit: Int((builder.progress * 72).rounded()), dim: false)
                    .frame(maxWidth: 340, maxHeight: 340)
                    .accessibilityElement()
                    .accessibilityLabel(Text(t("正在做模型", "Building the model")))
                    .accessibilityValue(Text("\(Int((builder.progress * 100).rounded()))%"))
                Spacer(minLength: 0)
                VStack(spacing: 6) {
                    Text(t("正在做模型", "Building the model"))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(.white)
                    Text(t("\(Int((builder.progress * 100).rounded()))% · 可以先去别的页面", "\(Int((builder.progress * 100).rounded()))% · you can go to other pages"))
                        .font(.chein(.subhead).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.65))
                    Button(t("先离开", "Leave for now")) { leave() }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                        .padding(.top, 10)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 24)
            }
        }
    }

    private var processError: some View {
        darkFrame(title: nil) {
            VStack(spacing: 6) {
                Spacer(minLength: 0)
                Text(t("没做成", "It didn't work"))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(.white)
                Text(t("照片不够清楚", "The pictures weren't clear enough"))
                    .font(.chein(.subhead))
                    .foregroundStyle(.white.opacity(0.65))
                Button(t("再扫一次", "Scan again")) {
                    flow.discardBuild()  // only the failed scan; the draft's model stays
                    flow.state = flow.canScan ? "intro" : "no-lidar"
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .padding(.top, 10)
                Button(t("导入模型文件", "Import a model file")) { importing = true }
                    .buttonStyle(.cheinText)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 24)
        }
    }

    private func darkFrame<Content: View>(title: String?, @ViewBuilder content: () -> Content) -> some View {
        CheinNavigationRoot {
            ZStack {
                Color.black.ignoresSafeArea()
                content()
            }
            .navigationTitle(title ?? "")
            .l21InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { leave() } label: { Label(t("离开", "Leave"), systemImage: "xmark") }
                        .labelStyle(.iconOnly)
                }
            }
        }
        .environment(\.cheinPalette, .player)
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
    }

    // MARK: light pages

    private var light: some View {
        CheinNavigationRoot {
            lightContent
                .background(L21StudioInk.ground.ignoresSafeArea())
                .navigationTitle("")
                .l21InlineTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) { leave() } label: { Label(t("关闭", "Close"), systemImage: "xmark") }
                            .labelStyle(.iconOnly)
                    }
                    if Self.writeStates.contains(flow.state) {
                        ToolbarItem(placement: .primaryAction) { writeMenu }
                    }
                    if flow.state == "counter" || flow.state == "paused" {
                        ToolbarItem(placement: .primaryAction) { counterMenu }
                    }
                }
        }
        .cheinMerchantSide()
        .confirmationDialog(t("换一个码？", "Change the code?"), isPresented: $confirmCode, titleVisibility: .visible) {
            Button(t("换码", "Change code")) { Task { await flow.newCode() } }
        } message: {
            Text(t("打印出来的卡会马上不能用", "The printed card stops working at once"))
        }
        .confirmationDialog(t("下架它？", "Take it down?"), isPresented: $confirmRetire, titleVisibility: .visible) {
            Button(t("下架", "Take down"), role: .destructive) { Task { await flow.retire() } }
        } message: {
            Text(t("下架后不能恢复。已经收下的人还留着", "This can't be undone. People who have it keep it"))
        }
        .confirmationDialog(t("清空这份草稿？", "Clear this draft?"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(t("清空", "Clear"), role: .destructive) {
                flow.clearDraft()
                flow.state = "f-empty"
            }
        }
    }

    @ViewBuilder private var lightContent: some View {
        let state = flow.state
        if Self.writeStates.contains(state) {
            L21StudioWrite(flow: flow, focus: $focus, state: state, send: send)
        } else if Self.counterStates.contains(state) {
            counter
        } else if Self.checkStates.contains(state) {
            check
        } else if state == "no-lidar" {
            honest(t("选一个模型文件", "Choose a model file"), t("这台手机没有激光雷达，扫不了", "This phone has no LiDAR, so it can't scan"),
                   button: t("选择文件", "Choose a file"), footnote: t("USDZ 或 GLB · 最大 10 MB", "USDZ or GLB · up to 10 MB")) { importing = true }
        } else if state == "signed-out" {
            honest(t("先登录", "Sign in first"), nil, button: t("登录", "Sign in")) { nav.open("login") }
        } else if state == "no-permission" {
            honest(t("只有店主和店长能做", "Only the owner or a manager can do this"), nil, button: t("返回", "Back")) { leave() }
        } else if state == "limit" {
            // COLLECTIBLE_LIMIT_REACHED: six per shop that are not taken down. The items are on the merchant home.
            honest(t("一家店最多 6 个", "Six per shop at most"), nil, button: t("去下架一个", "Take one down")) { leave() }
        } else if state == "loading" {
            loading
        } else {
            honest(t("招牌收藏品", "Signature collectible"), t("还没开放", "Not open yet"), button: t("返回", "Back")) { leave() }
        }
    }

    private func honest(_ title: String, _ line: String?, button: String, footnote: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            Text(title)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(L21StudioInk.ink)
                .accessibilityAddTraits(.isHeader)
            if let line {
                Text(line)
                    .font(.chein(.subhead))
                    .foregroundStyle(L21StudioInk.soft)
            }
            Button(button, action: action)
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .padding(.top, 18)
            if let footnote {
                Text(footnote)
                    .font(.chein(.footnote))
                    .foregroundStyle(L21StudioInk.soft)
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, CheinSpace.side + 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loading: some View {
        ScrollView {
            VStack(spacing: 20) {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(L21StudioInk.track).frame(width: 238, height: 312)
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(L21StudioInk.track).frame(height: 60)
            }
            .padding(CheinSpace.side)
            .redacted(reason: .placeholder)
        }
        .accessibilityLabel(Text(t("正在读取", "Loading")))
    }

    // MARK: model check (import · heavy · blocked · preview)

    private var check: some View {
        let state = flow.state
        let model = flow.candidate ?? flow.draft.model
        let name = state == "blocked" ? (flow.refused?.name ?? "") : (model?.displayName ?? "")
        let meta: String = {
            if state == "blocked", let check = flow.refused?.check {
                switch check {
                case .wrongType: return t("只收 USDZ 和 GLB", "USDZ and GLB only")
                case .tooLarge(let bytes): return L21StudioFiles.megabytes(bytes)
                case .fine: return ""
                }
            }
            guard let model else { return "" }
            return model.format + " · " + L21StudioFiles.megabytes(model.bytes)
        }()
        return ScrollView {
            VStack(spacing: 6) {
                if state == "blocked" {
                    Image(systemName: "doc")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(L21StudioInk.soft)
                        .padding(.vertical, 60)
                        .accessibilityHidden(true)
                } else {
                    L21StudioModelView(file: model.map { L21StudioFiles.url(for: $0.relativePath) }, label: t("模型，可以转", "The model; it turns"))
                        .frame(height: 230)
                }
                Text(name)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(L21StudioInk.ink)
                Text(meta)
                    .font(.chein(.subhead).monospacedDigit())
                    .foregroundStyle(L21StudioInk.soft)
                if state == "heavy" {
                    Text(t("文件偏大，有些手机转起来会慢", "A large file; some phones will turn it slowly"))
                        .font(.chein(.subhead))
                        .foregroundStyle(L21StudioInk.ink)
                        .padding(.top, 8)
                } else if state == "blocked" {
                    Text(t("超过 10 MB 或不是 USDZ / GLB，换一个文件", "Over 10 MB or not USDZ / GLB; choose another file"))
                        .font(.chein(.subhead))
                        .foregroundStyle(L21StudioInk.ink)
                        .padding(.top, 8)
                }
                if let note = flow.note {
                    Text(note).font(.chein(.footnote)).foregroundStyle(L21StudioInk.soft)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinFormDock {
            if state == "blocked" {
                CheinCapsuleButton(t("换一个文件", "Choose another file")) { importing = true }
            } else {
                CheinCapsuleButton(t("用这个", "Use this")) { flow.useCandidate(); flow.state = "details" }
                    .disabled(model == nil)
                if state == "preview" {
                    CheinCapsuleButton(t("再扫一次", "Scan again"), kind: .secondary, haptic: .light) {
                        flow.dropCandidate()  // only the new scan; the draft's model stays until 用这个
                        flow.state = flow.canScan ? "intro" : "no-lidar"
                    }
                } else {
                    CheinCapsuleButton(t("换一个文件", "Choose another file"), kind: .secondary, haptic: .light) { importing = true }
                }
            }
        }
    }

    // MARK: 2 · send

    private func send() {
        Task {
            await flow.send {
                guard let model = flow.draft.model else { return nil }
                let url = L21StudioFiles.url(for: model.relativePath)
                return await L21StudioThumbnail.make(model: url, into: url.deletingLastPathComponent())
            }
            if Self.counterStates.contains(flow.state) { sentTick += 1 }
        }
    }

    // MARK: 3 · on the counter

    private var counter: some View {
        let state = flow.state
        let item = flow.item
        let status = item?.status ?? L21StudioStatus.allCases.first { $0.page == state } ?? .review
        let face: L21StudioCard.Face = {
            if status.showsCode, let code = item?.shopCode, code.count == 6 { return .code(code) }
            if status == .review { return .review }
            return .off
        }()
        return ScrollView {
            VStack(spacing: 9) {
                L21StudioCard(name: item?.name ?? flow.draft.name, picture: picture, face: face)
                    .grayscale(status == .paused ? 1 : 0)
                    .opacity(status == .paused ? 0.45 : 1)
                    .padding(.vertical, 16)
                switch status {
                case .review:
                    row(t("审核中", "In review"), detail: nil)
                case .retired:
                    row(t("已下架", "Taken down"), detail: t("收下的人还留着", "People who have it keep it"))
                case .live, .paused:
                    Toggle(isOn: Binding(get: { flow.item?.status == .live }, set: { on in Task { await flow.show(on) } })) {
                        Text(status == .live ? t("正在店里展示", "On show in the shop") : t("先收起来了", "Put away for now"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(L21StudioInk.ink)
                    }
                    .toggleStyle(.switch)
                    .tint(L21StudioInk.ink)
                    .disabled(flow.busy)
                    .accessibilityLabel(Text(t("在店里展示", "On show in the shop")))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(L21StudioInk.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                default:
                    EmptyView()
                }
                if status.showsNumbers, let item {
                    Grid(horizontalSpacing: 9) {
                        GridRow {
                            number(item.weekFinds, t("这周找到它的人", "Found it this week"))
                            number(item.collectors, t("一共", "In all"))
                        }
                    }
                }
                if let note = flow.note {
                    Text(note).font(.chein(.footnote)).foregroundStyle(L21StudioInk.soft)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinFormDock {
            if case .code(let code) = face {
                CheinCapsuleButton(t("打印这张卡", "Print this card"), systemImage: "printer") { printCard(code) }
                if let shareFile {
                    ShareLink(item: shareFile, preview: SharePreview(item?.name ?? "", image: Image(systemName: "doc.richtext"))) {
                        Label(t("分享", "Share"), systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.cheinText)
                }
            } else if status == .retired {
                CheinCapsuleButton(t("再做一个", "Make another")) { flow.startAgain() }
            }
        }
        // The shared card is drawn again whenever the code (换一个码), the picture or the language changes, so a
        // shared PDF never carries a dead code; 分享 is there without printing first.
        .task(id: L21StudioPrint.key(face: face, hasPicture: picture != nil, lang: lang)) {
            if case .code(let code) = face {
                let name = item?.name ?? flow.draft.name
                shareFile = L21StudioPrint.pdf(name: name, picture: picture, code: code, lang: lang).map { L21StudioCardFile(pdf: $0, name: name) }
            } else {
                shareFile = nil
            }
        }
    }

    private func row(_ title: String, detail: String?) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(L21StudioInk.ink)
                Spacer(minLength: 8)
                if let detail { Text(detail).font(.chein(.subhead)).foregroundStyle(L21StudioInk.soft) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(L21StudioInk.ink)
                if let detail { Text(detail).font(.chein(.subhead)).foregroundStyle(L21StudioInk.soft) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(L21StudioInk.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Exactly what the server says; a missing number shows a dash, never a guess.
    private func number(_ value: Int?, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.map(String.init) ?? "–")
                .font(.chein(.title1, weight: .bold).monospacedDigit())
                .foregroundStyle(L21StudioInk.ink)
                .contentTransition(.numericText())
            Text(label).font(.chein(.subhead)).foregroundStyle(L21StudioInk.soft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(L21StudioInk.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var counterMenu: some View {
        Menu {
            Button(t("换一个码", "Change the code"), systemImage: "arrow.triangle.2.circlepath") { confirmCode = true }
            Button(t("下架", "Take down"), systemImage: "archivebox", role: .destructive) { confirmRetire = true }
        } label: {
            Label(t("更多", "More"), systemImage: "ellipsis")
                .labelStyle(.iconOnly)
        }
        .disabled(flow.busy)
    }

    private var writeMenu: some View {
        Menu {
            if flow.canScan {
                Button(t("重扫", "Scan again"), systemImage: "camera.viewfinder") { flow.state = "intro" }
            }
            Button(t("换一个模型文件", "Choose another model file"), systemImage: "doc") { importing = true }
            Button(t("清空", "Clear"), systemImage: "trash", role: .destructive) { confirmClear = true }
        } label: {
            Label(t("更多", "More"), systemImage: "ellipsis")
                .labelStyle(.iconOnly)
        }
    }

    private func printCard(_ code: String) {
        let name = flow.item?.name ?? flow.draft.name
        guard let pdf = L21StudioPrint.pdf(name: name, picture: picture, code: code, lang: lang) else {
            flow.note = t("这张卡没做出来，再试一次", "The card couldn't be made; try again")
            return
        }
        shareFile = L21StudioCardFile(pdf: pdf, name: name)
        if !L21StudioPrint.present(pdf, jobName: name) {
            flow.note = t("这台设备不能打印，用分享存成 PDF", "This device can't print; share it as a PDF")
        }
    }

    // MARK: pictures

    /// The card's picture: the server's small picture of the model (or the review host's sticker).
    private func loadPicture() async {
        if let url = flow.item?.thumbnailURL, let answer = try? await URLSession.shared.data(from: url),
           let source = CGImageSourceCreateWithData(answer.0 as CFData, nil) {
            picture = CGImageSourceCreateImageAtIndex(source, 0, nil)
            return
        }
        #if DEBUG
        if CheinData.samplesAllowed {
            picture = L21StudioThumbnail.image(at: Bundle.module.url(forResource: "kettle", withExtension: "png", subdirectory: "Stickers"))
        }
        #endif
    }

    /// Review host only: the sample source starts in the status the state needs.
    private func seedReviewSample() {
        #if DEBUG
        guard CheinData.resolve(L21StudioSource.self) == nil, CheinData.samplesAllowed else { return }
        let status: L21StudioStatus? = {
            switch initial {
            case "submitted": return .review
            case "counter": return .live
            case "paused": return .paused
            case "retired": return .retired
            case "rejected": return .rejected
            default: return nil
            }
        }()
        L21StudioSample.shared.items = status.map { [L21StudioSample.item($0)] } ?? []
        #endif
    }
}

// MARK: - the ring of ticks (capture stand-in and building progress)

struct L21StudioRing: View {
    let lit: Int
    let dim: Bool
    static let ticks = 72

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = side / 2 * 0.97
            let inner = outer * 0.905
            for i in 0..<Self.ticks {
                let a = Double(i) / Double(Self.ticks) * 2 * .pi
                var path = Path()
                path.move(to: CGPoint(x: center.x + sin(a) * inner, y: center.y - cos(a) * inner))
                path.addLine(to: CGPoint(x: center.x + sin(a) * outer, y: center.y - cos(a) * outer))
                let on = i < lit
                context.stroke(path, with: .color(.white.opacity(on ? (dim ? 0.55 : 1) : 0.34)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - the model, turned with a finger

/// SceneKit shows a USDZ and turns it with a finger (draw on change only); VoiceOver turns it with swipes up and down.
/// A file SceneKit cannot read (GLB) shows a plain symbol instead.
struct L21StudioModelView: View {
    let file: URL?
    let label: String
    @State private var scene: SCNScene?

    var body: some View {
        Group {
            if let scene {
                SceneView(scene: scene, options: [.allowsCameraControl, .autoenablesDefaultLighting])
            } else {
                #if DEBUG
                if CheinData.samplesAllowed && file == nil {
                    L21Sticker(art: "kettle", size: 150)
                } else {
                    placeholder
                }
                #else
                placeholder
                #endif
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel(Text(label))
        .accessibilityAdjustableAction { direction in
            guard let node = scene?.rootNode else { return }
            switch direction {
            case .increment: node.eulerAngles.y += 0.3
            case .decrement: node.eulerAngles.y -= 0.3
            @unknown default: break
            }
        }
        .task(id: file) {
            guard let file, file.pathExtension.lowercased() == "usdz" else { scene = nil; return }
            scene = try? SCNScene(url: file, options: nil)
            scene?.background.contents = nil
        }
    }

    private var placeholder: some View {
        Image(systemName: "cube")
            .font(.chein(.largeTitle))
            .foregroundStyle(L21StudioInk.soft)
    }
}
