import CheinDesign
import CheinRoute
import SwiftUI

// sc-find and sc-item drawn again (handoff/ui2-1222/r4-phones.html #fd; HTML proto/pages/scan-collectible/zzzzz-sc-find.js).
// 1 In the shop: the system's plane coaching, then the object stands on the table; drag to turn. One tick 记下在哪找到的,
//   off at every start. 收下 asks the server; only after its yes the camera goes dark and the same object stands on the
//   stand, the big number (collectorNo) behind it, the name, 你是第 N 个找到它的人 and the story.
// 2 sc-item for something found is that second form; ⋯ holds 在哪找到的 (only if kept), 导航过去, 删除找到记录, 举报.
// 3 Position unclear: the six characters on the counter; the dark object gets lighter with every character.
// 4 Not in the shop / not at this time / ended: only the outline with one or two lines.
// Nothing is for sale and nothing is drawn by chance: the page never shows a price, a draw or a rarity.

/// Where the page sits: the full-screen cover in the shop, or the pushed item page.
enum L21ShopPlace { case find, item }

/// sc-find — the full-screen cover.
struct L21ShopFindScreen: View {
    let initial: String
    let isRoot: Bool
    @StateObject private var flow: L21ShopFlow
    private let review: Bool
    /// The page loads once; coming back from 举报 or 登录 keeps what it shows (again only after signed-out).
    @State private var started = false
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var nav: L21Nav

    init(initial: String, itemID: String?, isRoot: Bool) {
        let source = L21ShopSources.resolve(page: "sc-find")
        self.initial = initial
        self.isRoot = isRoot
        review = source.isSample
        let id = L21ShopScreens.itemID(itemID, state: initial, page: .find, sample: source.isSample)
        _flow = StateObject(wrappedValue: L21ShopFlow(itemID: id ?? "", source: source.source, phase: id == nil ? .gone : .loading))
    }

    var body: some View {
        L21ShopPage(flow: flow, place: .find, review: review, close: { nav.close(rootCover: isRoot) })
            .task {
                guard L21ShopScreens.shouldLoad(started: started, flow: flow) else { return }
                started = true
                flow.remember(account: L21ShopScreens.account())
                if review, let item = await L21ShopScreens.sample(flow.itemID, state: initial, page: .find) {
                    flow.review(initial, item: item)
                } else {
                    await flow.load(arSupported: L21ShopDevice.arSupported)
                }
            }
            .onAppear { checkAccount() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { checkAccount() } }
    }

    /// Another account signed in (or out) while the page was open or behind another page: start again.
    private func checkAccount() {
        guard started, !review, L21ShopScreens.accountChanged(flow) else { return }
        flow.restart(for: L21ShopScreens.account())
        Task { await flow.load(arSupported: L21ShopDevice.arSupported) }
    }
}

/// sc-item — the pushed page.
struct L21ShopItemScreen: View {
    let initial: String
    @StateObject private var flow: L21ShopFlow
    private let review: Bool
    @State private var started = false
    @Environment(\.scenePhase) private var scenePhase

    init(state: String, itemID: String?) {
        let source = L21ShopSources.resolve(page: "sc-item")
        initial = state
        review = source.isSample
        let id = L21ShopScreens.itemID(itemID, state: state, page: .item, sample: source.isSample)
        _flow = StateObject(wrappedValue: L21ShopFlow(itemID: id ?? "", source: source.source, phase: id == nil ? .gone : .loading))
    }

    var body: some View {
        L21ShopPage(flow: flow, place: .item, review: review, close: {})
            .task {
                guard L21ShopScreens.shouldLoad(started: started, flow: flow) else { return }
                started = true
                flow.remember(account: L21ShopScreens.account())
                if review, let item = await L21ShopScreens.sample(flow.itemID, state: initial, page: .item) {
                    flow.reviewItem(initial, item: item)
                } else {
                    await flow.loadItem()
                }
            }
            .onAppear { checkAccount() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { checkAccount() } }
    }

    private func checkAccount() {
        guard started, !review, L21ShopScreens.accountChanged(flow) else { return }
        flow.restart(for: L21ShopScreens.account())
        Task { await flow.loadItem() }
    }
}

enum L21ShopScreens {
    private static let findItems = ["hidden": "c9", "ended": "c2"]
    private static let itemItems = ["normal": "c1", "hidden": "c9", "limited": "c2", "locked": "c8", "locked-hidden": "c9"]

    /// The signed-in account, as every page reads it (`Studio2Account`).
    @MainActor static func account() -> String? { CheinData.resolve(Studio2Account.self)?.id() }

    @MainActor static func accountChanged(_ flow: L21ShopFlow) -> Bool { account() != flow.account }

    /// Load on the first appearance, and again only when the page waits for a sign-in; never without an item id.
    @MainActor static func shouldLoad(started: Bool, flow: L21ShopFlow) -> Bool {
        guard !flow.itemID.isEmpty else { return false }
        return !started || flow.phase == .signedOut
    }

    /// The route's `id`. Only the Debug sample source falls back to a sample item for the review state; a live page
    /// without an id has no item (这件东西不在了).
    static func itemID(_ id: String?, state: String, page: L21ShopPlace, sample: Bool) -> String? {
        if let id, !id.isEmpty { return id }
        guard sample else { return nil }
        return (page == .find ? findItems[state] : itemItems[state]) ?? "c1"
    }

    /// Debug review only: the sample item as the server would send it for that state.
    @MainActor static func sample(_ id: String, state: String, page: L21ShopPlace) async -> L21ShopItem? {
        #if DEBUG
        guard let sample = L21Sample.item(id) else { return nil }
        let found = page == .find ? ["collected", "already"].contains(state) : ["normal", "hidden", "limited"].contains(state)
        return L21ShopSampleSource.item(sample, found: found)
        #else
        return nil
        #endif
    }
}

extension L21ShopSources {
    /// The source and whether it is the Debug sample one (then the route's state opens directly).
    @MainActor static func resolve(page: String) -> (source: any L21ShopSource, isSample: Bool) {
        switch CheinData.source((any L21ShopSource).self, page: page) {
        case let .live(source): return (source, false)
        case .sample:
            #if DEBUG
            return (L21ShopSampleSource(), true)
            #else
            return (L21ShopClosedSource(), false)
            #endif
        case .unavailable: return (L21ShopClosedSource(), false)
        }
    }
}

// MARK: - the page

private struct L21ShopPage: View {
    @ObservedObject var flow: L21ShopFlow
    let place: L21ShopPlace
    /// Debug samples: no account is registered, the position may be read without the agreement step.
    let review: Bool
    let close: () -> Void
    @State private var maps = false
    @State private var wherePlace = false
    @State private var toast: String?
    @State private var cameraAsked = false
    @State private var arFailed = false
    @State private var cameraDenied = false
    @State private var foundTick = 0
    @State private var taking = false
    #if canImport(CoreLocation)
    @State private var locator: L21ShopLocator?
    #endif
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var standHeight: CGFloat = 250

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var palette: CheinPalette { .player }

    var body: some View {
        ZStack {
            ground
            content
        }
        .overlay(alignment: .top) { if place == .find { topBar } }
        .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.9), value: flow.phase.stateID)
        .environment(\.cheinPalette, .player)
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
        .navigationTitle("")
        .l21LargeTitle(false)
        .toolbar {
            if place == .item {
                ToolbarItem(placement: .navigation) { L21RootBackButton() }
                if !menuItems.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Menu { menuContent } label: {
                            Image(systemName: "ellipsis").foregroundStyle(palette.textPrimary)
                        }
                        .accessibilityLabel(Text(t("更多", "More")))
                    }
                }
            }
        }
        .cheinHaptic(.success, trigger: foundTick)
        .onChange(of: flow.phase) { old, new in
            if case .found = new, old != new, old != .loading { foundTick += 1 }
            if case .seeking = new { askCamera() }
        }
        .onChange(of: flow.deleted) { _, gone in
            // zzzzz-sc-find.js: 已删除记录, only once the server confirmed the delete.
            if gone { toast = t("已删除记录", "Record deleted") }
        }
        .onChange(of: flow.deleteFailed) { _, failed in
            if failed { toast = t("删除失败，请重试", "Couldn't delete. Try again"); flow.deleteFailed = false }
        }
        .cheinAlert(t("删除收藏记录？", "Delete this record?"),
                    message: t("这条记录和记下的地点都会删掉", "The record and the kept place are deleted."),
                    isPresented: $flow.confirmingDelete,
                    actions: [CheinPopupAction(t("删除", "Delete"), role: .destructive) { Task { await flow.deleteNow() } }])
        .cheinSheet(isPresented: $wherePlace) { L21ShopWhereSheet(item: flow.item) }
        .l21MapsSheet(isPresented: $maps, title: flow.item?.shopName ?? "", query: flow.item?.address ?? "", lang: lang) { openURL($0) }
        .l21Toast($toast)
    }

    // MARK: ground

    @ViewBuilder private var ground: some View {
        switch flow.phase {
        case .seeking, .placed, .tooDark:
            camera
        default:
            palette.ground.ignoresSafeArea()
        }
    }

    @ViewBuilder private var camera: some View {
        #if canImport(ARKit) && os(iOS) && !targetEnvironment(simulator)
        if arActive, let file = flow.item?.modelFile {
            L21ShopARScene(file: file,
                           onPlaced: { flow.placedOnTable() },
                           onLight: { flow.tracking(lowLight: $0) },
                           onDark: { flow.lostInTheDark() },
                           onFailed: { arFailed = true; flow.showNoAR() },
                           onTapObject: { flow.showStand() })
                .ignoresSafeArea()
                .accessibilityElement()
                .accessibilityLabel(Text(t("镜头", "Camera")))
                .accessibilityAction(named: Text(t("看看它", "Look at it"))) { flow.showStand() }
        } else {
            L21CameraGround(dim: flow.phase == .tooDark || flow.phase == .seeking(lowLight: true))
        }
        #else
        L21CameraGround(dim: flow.phase == .tooDark || flow.phase == .seeking(lowLight: true))
        #endif
    }

    /// The real camera runs (a device with world tracking and a model file).
    private var arActive: Bool {
        #if canImport(ARKit) && os(iOS) && !targetEnvironment(simulator)
        return flow.item?.modelFile != nil && L21ShopDevice.arSupported && !arFailed
        #else
        return false
        #endif
    }

    private func askCamera() {
        guard place == .find, !cameraAsked else { return }
        cameraAsked = true
        Task {
            if await L21ShopDevice.cameraAccess() == .denied {
                cameraDenied = true
                flow.cameraRefused()
            }
        }
    }

    // MARK: top bar (cover only; the item page uses the system bar)

    private var topBar: some View {
        HStack {
            CheinGlassClose { close() }
            Spacer(minLength: 8)
            if !menuItems.isEmpty {
                Menu { menuContent } label: {
                    Image(systemName: "ellipsis")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel(Text(t("更多", "More")))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
    }

    enum MenuItem: Hashable { case code, wherePlace, directions, delete, report }

    private var menuItems: [MenuItem] {
        switch flow.phase {
        case let .found(found):
            let go = flow.item?.canGo == true
            return (found.locationRecorded && go ? [.wherePlace] : []) + (go ? [.directions] : []) + [.delete, .report]
        case .seeking, .placed, .stand, .tooDark:
            return [.code, .report]
        default:
            return []
        }
    }

    @ViewBuilder private var menuContent: some View {
        ForEach(menuItems, id: \.self) { entry in
            switch entry {
            case .code: Button(t("输入店铺码", "Enter shop code")) { flow.openCode() }
            case .wherePlace: Button(t("收藏地点", "Location")) { wherePlace = true }
            case .directions: Button(t("导航", "Directions")) { maps = true }
            case .delete: Button(t("删除记录", "Delete record"), role: .destructive) { flow.askDelete() }
            case .report: Button(t("举报", "Report")) { nav.open("report", params: ["id": flow.itemID]) }
            }
        }
    }

    // MARK: content per phase

    @ViewBuilder private var content: some View {
        switch flow.phase {
        case .loading:
            ProgressView().accessibilityLabel(Text(t("正在载入", "Loading")))
        case .notOpen:
            outline(nil, title: t("暂未开放", "Not available yet"), line: nil) {
                if place == .find { primary(t("返回", "Back")) { close() } }
            }
        case .signedOut:
            outline(nil, title: t("未登录", "Not signed in"), line: nil) {
                primary(t("登录", "Sign in")) { nav.open("login") }
            }
        case .offline:
            outline(nil, title: t("网络异常", "No connection"), line: nil) { retryButton }
        case .noAnswer:
            outline(nil, title: t("未确认", "Not confirmed"), line: nil) { retryButton }
        case .gone:
            outline(nil, title: t("已下架", "No longer available"), line: nil) {
                if place == .find { primary(t("返回", "Back")) { close() } }
            }
        case .noCamera:
            outline(flow.item, title: t("无相机权限", "No camera access"), line: nil) {
                primary(t("输入店铺码", "Enter shop code")) { flow.openCode() }
                textButton(t("设置", "Settings")) { openSettings() }
            }
        case .notHere:
            outline(flow.item, title: flow.item?.shopName ?? hiddenTitle, line: flow.item?.address) {
                if flow.item?.canGo == true { primary(t("前往店铺", "Go to shop")) { maps = true } }
            }
        case .notNow:
            outline(flow.item, title: hiddenTitle, line: nil) { EmptyView() }
        case .ended:
            outline(flow.item, title: flow.item?.name ?? flow.item?.shopName ?? hiddenTitle, line: endedLine) { EmptyView() }
        case .seeking, .placed, .tooDark:
            shop
        case .stand:
            stand
        case let .code(why):
            codePage(why)
        case let .found(found):
            second(found)
        }
    }

    /// Never an empty title: the hint, 藏在<district> or 未发现.
    private var hiddenTitle: String {
        flow.item?.hiddenTitle(english: lang == .en) ?? t("未发现", "Undiscovered")
    }

    private var endedLine: String? {
        guard let end = flow.item?.endsAt else { return t("已结束", "Ended") }
        let format = DateFormatter()
        format.timeZone = flow.item?.timeZone
        format.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        format.setLocalizedDateFormatFromTemplate("MMMd")
        return lang == .en ? "Ended \(format.string(from: end))" : "已于\(format.string(from: end))结束"
    }

    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }

    // MARK: pieces

    private func primary(_ title: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(!enabled)
    }

    private func textButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.cheinText)
            .frame(minHeight: CheinHit.minimum)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.chein(.title1, weight: .bold))
            .foregroundStyle(palette.textPrimary)
            .multilineTextAlignment(.center)
            .l21Wrap()
            .accessibilityAddTraits(.isHeader)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(.chein(.body))
            .foregroundStyle(palette.textSecondary)
            .multilineTextAlignment(.center)
            .l21Wrap()
    }

    private func page<Main: View, Bottom: View>(@ViewBuilder main: () -> Main, @ViewBuilder bottom: () -> Bottom) -> some View {
        ScrollView {
            VStack(spacing: 0) { main() }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, place == .find ? 72 : 8)
                .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 6) { bottom() }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 12)
                .cheinBottomFade()
        }
    }

    private func outline<Bottom: View>(_ item: L21ShopItem?, title: String, line text: String?, @ViewBuilder bottom: () -> Bottom) -> some View {
        page {
            if let item {
                L21ShopStand(item: item, outline: true, turnable: false)
                    .frame(height: standHeight)
                    .padding(.top, 40)
            } else {
                Color.clear.frame(height: 120).accessibilityHidden(true)
            }
            heading(title).padding(.top, 20)
            if let text, !text.isEmpty { line(text).padding(.top, 6) }
        } bottom: {
            bottom()
        }
    }

    /// The tick: off at every start, never stored.
    private var tick: some View {
        Button {
            flow.recordPlace.toggle()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: flow.recordPlace ? "checkmark.square.fill" : "square")
                    .font(.chein(.title3))
                    .accessibilityHidden(true)
                Text(t("记录地点", "Save location"))
                    .font(.chein(.subhead))
            }
            .foregroundStyle(palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(Text(flow.recordPlace ? t("已勾选", "On") : t("未勾选", "Off")))
        .cheinHaptic(.selection, trigger: flow.recordPlace)
    }

    private func take() {
        guard !taking else { return }
        taking = true
        Task {
            defer { taking = false }
            await flow.take(with: await readPosition())
        }
    }

    /// One position, asked the same way as the rest of the app: the user agreement first (`Studio2Account`), then the
    /// system. A no at either step is `.denied`, and the code page says why.
    private func readPosition() async -> L21ShopFix {
        if let gate = CheinData.resolve(Studio2Account.self) {
            guard await gate.askForLocation() else { return .denied }
        } else if !review {
            return .denied
        }
        #if canImport(CoreLocation)
        let current = locator ?? L21ShopLocator()
        locator = current
        return await current.fix()
        #else
        return .unavailable
        #endif
    }

    private var retryButton: some View {
        primary(flow.busy ? t("重试中", "Retrying") : t("重试", "Try again"), enabled: !flow.busy) {
            Task { await flow.retryNow(arSupported: L21ShopDevice.arSupported, position: { await readPosition() }) }
        }
    }

    private var takeButton: some View {
        primary(flow.busy ? t("收藏中", "Collecting") : t("收藏", "Collect"), enabled: flow.phase.canTake && !flow.busy && !taking) { take() }
    }

    // In the shop: the camera with the tip, the tick and 收下.
    private var shop: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            if flow.phase == .placed, !arActive, let item = flow.item {
                // Without the real camera (review, simulator) the object stands over the picture.
                L21ShopStand(item: item)
                    .frame(height: standHeight)
                    .simultaneousGesture(TapGesture().onEnded { flow.showStand() })
                    .accessibilityAction(named: Text(t("看看它", "Look at it"))) { flow.showStand() }
                Spacer(minLength: 0)
            }
            VStack(spacing: 4) {
                // While seeking the system's coaching says what to do; no line of our own.
                if !shopTip.isEmpty {
                    Text(shopTip)
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.center)
                        .l21Wrap()
                        .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                if flow.phase == .tooDark {
                    primary(t("输入店铺码", "Enter shop code")) { flow.openCode() }.padding(.top, 12)
                    textButton(t("重试", "Try again")) { flow.seekAgain() }
                } else {
                    tick
                    takeButton
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 12)
        }
    }

    private var shopTip: String {
        switch flow.phase {
        case .seeking(lowLight: false): ""
        case .seeking(lowLight: true): t("光线不足", "Too dark")
        case .tooDark: t("光线不足", "Too dark")
        default: flow.item?.name ?? ""
        }
    }

    // On the stand before taking it (object / no AR).
    private var stand: some View {
        page {
            if let item = flow.item {
                onStand(item).padding(.top, 60)
                heading(item.name ?? "").padding(.top, 24)
                if let shop = item.shopName, !shop.isEmpty { line(shop).padding(.top, 6) }
            }
        } bottom: {
            tick
            takeButton
            if flow.phase == .stand(noAR: true) {
                textButton(t("输入店铺码", "Enter shop code")) { flow.openCode() }
            } else {
                textButton(t("返回相机", "Back to camera")) { flow.backToShop() }
            }
        }
    }

    /// The object on its stand: the disc behind, the object in front.
    private func onStand(_ item: L21ShopItem) -> some View {
        ZStack(alignment: .bottom) {
            L21ShopPedestal().offset(y: 28)
            L21ShopStand(item: item).frame(height: standHeight)
        }
        .padding(.bottom, 28)
    }

    // The six characters.
    private func codePage(_ why: L21ShopCodeWhy) -> some View {
        page {
            if let item = flow.item {
                L21ShopStand(item: item, light: 0.08 + 0.92 * flow.codeLight, turnable: false)
                    .frame(height: standHeight * 0.7)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.26), value: flow.codeLight)
            }
            heading(t("店铺码", "Shop code")).padding(.top, 12)
            L21ShopCodeField(code: $flow.code, wrong: why == .wrong).padding(.top, 18)
            switch why {
            case .wrong:
                line(t("店铺码不正确", "Wrong shop code")).padding(.top, 12)
            case .noLocation:
                line(t("无法确认位置", "Can't confirm location")).padding(.top, 12)
            case .asked:
                EmptyView()
            }
        } bottom: {
            primary(flow.busy ? t("收藏中", "Collecting") : t("收藏", "Collect"), enabled: flow.codeReady) {
                Task { await flow.takeWithCode() }
            }
            // A way back for someone who opened the code by mistake, while the camera can still be used.
            if place == .find, arActive, !cameraDenied {
                textButton(t("使用相机", "Use camera")) { flow.useCamera() }
            }
        }
    }

    // The second form: only from the server's answer.
    private func second(_ found: L21ShopFound) -> some View {
        page {
            if let item = flow.item {
                ZStack(alignment: .top) {
                    Text(verbatim: "\(found.collectorNo)")
                        .font(.cheinFigure(200, weight: .heavy, relativeTo: .largeTitle))
                        .monospacedDigit()
                        .foregroundStyle(palette.raised)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .accessibilityHidden(true)
                    onStand(item).padding(.top, 110)
                }
                heading(item.name ?? "").padding(.top, 20)
                line(t("第 \(found.collectorNo) 位收藏者", "Collector no. \(found.collectorNo)")).padding(.top, 6)
                if let story = item.story, !story.isEmpty {
                    Text(story)
                        .font(.chein(.body))
                        .foregroundStyle(palette.textPrimary.opacity(0.86))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .l21Wrap()
                        .padding(.top, 12)
                }
                if place == .item {
                    // The one place this rule is written (owner copy rule, 22 Dec).
                    Text(t("收藏品不能买卖或转让", "Collectibles can't be bought, sold or traded"))
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .l21Wrap()
                        .padding(.top, 20)
                }
            }
        } bottom: {
            if place == .find {
                primary(t("我的收藏", "My collection")) { nav.show("sc-collection") }
            }
        }
    }
}

/// The stand under the object: a dark disc.
struct L21ShopPedestal: View {
    var body: some View {
        Ellipse()
            .fill(RadialGradient(colors: [CheinPalette.player.strong, CheinPalette.player.raised, CheinPalette.player.ground],
                                 center: .init(x: 0.5, y: 0.3), startRadius: 0, endRadius: 160))
            .frame(width: 300, height: 64)
            .shadow(color: .black.opacity(0.8), radius: 30, y: 30)
            .accessibilityHidden(true)
    }
}

/// One system text field drawn as six cells. The system keyboard, ASCII capitals, no one-time-code fill;
/// spaces and dashes are dropped, paste works, VoiceOver reads one field.
struct L21ShopCodeField: View {
    @Binding var code: String
    var wrong: Bool
    @FocusState private var focused: Bool
    @ScaledMetric(relativeTo: .title2) private var cell: CGFloat = 56
    @Environment(\.cheinLang) private var lang

    init(code: Binding<String>, wrong: Bool = false) {
        _code = code
        self.wrong = wrong
    }

    var body: some View {
        ZStack {
            HStack(spacing: 8) {
                ForEach(0..<L21ShopCode.length, id: \.self) { index in
                    let chars = Array(code)
                    let char = index < chars.count ? String(chars[index]) : ""
                    Text(verbatim: char)
                        .font(.chein(.title2, weight: .bold))
                        .monospaced()
                        .foregroundStyle(char.isEmpty ? CheinPalette.player.textPrimary : (wrong ? CheinPalette.player.textPrimary : CheinPalette.player.primaryText))
                        .frame(maxWidth: .infinity, minHeight: cell)
                        .background(char.isEmpty ? CheinPalette.player.raised : (wrong ? CheinPalette.player.strong : CheinPalette.player.primaryFill),
                                    in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay {
                            if focused && index == min(chars.count, L21ShopCode.length - 1) && chars.count < L21ShopCode.length {
                                RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(CheinPalette.player.textPrimary, lineWidth: 2)
                            }
                        }
                }
            }
            .accessibilityHidden(true)
            TextField("", text: $code)
                .focused($focused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.characters)
                .keyboardType(.asciiCapable)
                .textContentType(nil)
                #endif
                .accessibilityLabel(Text(lang == .en ? "Shop code" : "店铺码"))
                .accessibilityValue(Text(code.map(String.init).joined(separator: " ")))
        }
        .contentShape(Rectangle())
        .onAppear { focused = true }
    }
}

/// 在哪找到的: the shop and its address (shown only when the place was kept).
private struct L21ShopWhereSheet: View {
    let item: L21ShopItem?
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(lang == .en ? "Location" : "收藏地点")
                .font(.chein(.title2, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            if let item {
                L21Group {
                    L21Row(title: item.shopName ?? "", subtitle: item.address) { L21RowIcon(symbol: "mappin") }
                }
            }
            Button(lang == .en ? "Done" : "完成") { dismiss() }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 28)
        .padding(.bottom, 14)
        .background(CheinPalette.player.sheet.ignoresSafeArea())
    }
}
