import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// sc-collection drawn again (handoff/ui2-1222/r5-phones.html #co; HTML proto/pages/scan-collectible/zzzzzz-sc-collection.js).
// 1 A dark cabinet. One object stands under the lamp on the same stand as sc-find (L21ShopStand / L21ShopPedestal);
//   drag turns it. Under it the name (opens sc-item), then shop · 编号 N · day. Below one shelf per district with
//   found / total, objects standing on it. Tap one: the old object goes, the new one comes in, a white line marks it.
// 2 Not found: the lamp goes down, only the outline, 未收藏 and the shop. Hidden: the cloth, 隐藏收藏品 and the hint.
// 3 Nothing found: the lamp on an empty stand, 暂无收藏, one button 查找附近店铺.
// 4 The city name is a system menu with found / total; the i opens the about sheet. The shelves replace the chips.
// Black, white and grey: only a found object has colour, and the words always say the same.

/// sc-collection — the pushed page (or the lane's root).
struct L21CabinetScreen: View {
    let initial: String
    @StateObject private var flow: L21CabinetFlow
    private let review: Bool
    @State private var started = false
    @Environment(\.scenePhase) private var scenePhase

    init(initial: String) {
        let source = L21CabinetSources.resolve()
        self.initial = initial
        review = source.isSample
        _flow = StateObject(wrappedValue: L21CabinetFlow(source: source.source, shopSource: L21ShopSources.resolve(page: "sc-item").source))
    }

    var body: some View {
        L21CabinetPage(flow: flow, scrollToDistrict: initial == "district")
            .task {
                // The first appearance reads with the loading state; coming back reads quietly and keeps the page.
                guard started else {
                    started = true
                    flow.remember(account: L21ShopScreens.account())
                    #if DEBUG
                    if review { await flow.review(initial); return }
                    #endif
                    await flow.load()
                    return
                }
                guard !review else { return }
                if checkAccount() { return }
                await flow.refresh()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active, started, !review else { return }
                if checkAccount() { return }
                Task { await flow.refresh() }
            }
    }

    /// Another account signed in (or out) while the page was open or behind another page: start from nothing.
    /// Returns true when it restarted.
    @discardableResult private func checkAccount() -> Bool {
        let now = L21ShopScreens.account()
        guard now != flow.account else { return false }
        flow.restart(for: now)
        Task { await flow.load() }
        return true
    }
}

/// The page's black, white and grey (the player palette of the kit is warm; see the PR's kit list).
enum L21CabinetInk {
    static let ground = Color.black
    static let text = Color.white
    static let secondary = Color(white: 0.64)
    static let shelfTitle = Color(white: 0.84)
    static let outline = Color(white: 0.09)
    static let outlineEdge = Color(white: 0.66)
    static let skeleton = Color(white: 0.11)
}

private struct L21CabinetPage: View {
    @ObservedObject var flow: L21CabinetFlow
    let scrollToDistrict: Bool
    @State private var about = false
    @State private var pickingCity = false
    @State private var scrolled = false
    @EnvironmentObject private var nav: L21Nav
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var standScaled: CGFloat = 250

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var english: Bool { lang == .en }
    /// The stand grows with the text a little, never past a third of a tall phone.
    private var standHeight: CGFloat { min(standScaled, 330) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    stage
                    words
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 4)
                    shelves
                        .padding(.top, 22)
                }
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: flow.collection?.cityName) { _, _ in scrollIfAsked(proxy) }
            .onAppear { scrollIfAsked(proxy) }
        }
        .background(L21CabinetInk.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // QA-150: inside a stack the empty bar (loading, a city with shops) takes no height.
            VStack(spacing: 0) { bottom }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9), value: flow.selectedID)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: flow.phase)
        .environment(\.cheinPalette, .player)
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
        .navigationTitle(flow.currentCity?.name ?? "")
        .l21LargeTitle(false)
        .toolbar {
            ToolbarItem(placement: .navigation) { L21RootBackButton() }
            ToolbarItem(placement: .principal) { cityTitle }
            ToolbarItem(placement: .primaryAction) {
                Button { about = true } label: {
                    Image(systemName: "info.circle").foregroundStyle(L21CabinetInk.text)
                }
                .accessibilityLabel(Text(t("收藏品是什么", "What are collectibles?")))
            }
        }
        .cheinSheet(isPresented: $about) { L21CabinetAboutSheet() }
        .confirmationDialog(t("切换城市", "Change city"), isPresented: $pickingCity, titleVisibility: .visible) {
            cityButtons
        }
        .cheinHaptic(.selection, trigger: flow.selectedID)
    }

    private func scrollIfAsked(_ proxy: ScrollViewProxy) {
        // The old `district` state: open at the second shelf (the first stands right under the lamp).
        guard scrollToDistrict, !scrolled, flow.shelves.count > 1 else { return }
        scrolled = true
        let target = flow.shelves[1].id
        DispatchQueue.main.async { proxy.scrollTo(target, anchor: .top) }
    }

    // MARK: title: the city and its count, a system menu

    @ViewBuilder private var cityTitle: some View {
        if let city = flow.currentCity {
            if flow.cities.count > 1 {
                Menu { cityButtons } label: { cityLabel(city, menu: true) }
                    .disabled(flow.phase == .loading)
                    .accessibilityLabel(Text(cityAccessibility(city) + t("，切换城市", ", change city")))
            } else {
                cityLabel(city, menu: false)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(cityAccessibility(city)))
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private func cityLabel(_ city: L21CabinetCity, menu: Bool) -> some View {
        HStack(spacing: 6) {
            Text(city.name)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(L21CabinetInk.text)
            Text(verbatim: "\(city.found) / \(city.total)")
                .font(.chein(.body))
                .monospacedDigit()
                .foregroundStyle(L21CabinetInk.secondary)
            if menu {
                Image(systemName: "chevron.down")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(L21CabinetInk.secondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: CheinHit.minimum)
    }

    private func cityAccessibility(_ city: L21CabinetCity) -> String {
        english ? "\(city.name), \(city.found) of \(city.total) found" : "\(city.name)，找到 \(city.found) 件，一共 \(city.total) 件"
    }

    @ViewBuilder private var cityButtons: some View {
        ForEach(flow.menuCities) { city in
            Button {
                Task { await flow.choose(city: city.name) }
            } label: {
                if city.name == flow.currentCity?.name {
                    Label("\(city.name)  \(city.found) / \(city.total)", systemImage: "checkmark")
                } else {
                    Text(verbatim: "\(city.name)  \(city.found) / \(city.total)")
                }
            }
        }
    }

    // MARK: the lamp and the stand

    private var stage: some View {
        ZStack(alignment: .bottom) {
            L21ShopPedestal()
                .offset(y: 28)
                .brightness(lampUp ? 0 : -0.25)
            object
                .frame(maxWidth: .infinity)
                .frame(height: standHeight, alignment: .bottom)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, 40)
        .background(alignment: .bottom) {
            L21CabinetLamp(up: lampUp)
                .frame(height: standHeight + 200)
                .padding(.horizontal, 30)
                .offset(y: -10)
        }
    }

    private var lampUp: Bool {
        switch flow.phase {
        case .loaded: L21Cabinet.lampUp(flow.selected)
        case .loading, .signedOut: true
        case .failed, .offline, .notOpen: false
        }
    }

    private var swapTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(insertion: .opacity.combined(with: .offset(y: 18)).combined(with: .scale(scale: 0.96, anchor: .bottom)),
                          removal: .opacity.combined(with: .offset(y: -16)))
    }

    @ViewBuilder private var object: some View {
        if case .loading = flow.phase {
            ProgressView()
                .tint(L21CabinetInk.text)
                .padding(.bottom, standHeight * 0.3)
                .accessibilityLabel(Text(t("正在加载", "Loading")))
        } else if let entry = flow.selected {
            Group {
                if entry.isFound, let item = flow.lampItem {
                    // The item view arrived: its model (or, in review, its flat picture) on the stand, drag to turn.
                    L21ShopStand(item: item)
                } else {
                    // The small picture of the list until the model is there; the outline; the cloth.
                    L21CabinetPicture(entry: entry, size: standHeight * 0.78)
                }
            }
            .id(entry.id)
            .transition(swapTransition)
        } else {
            Color.clear.accessibilityHidden(true)
        }
    }

    // MARK: the words under the stand

    @ViewBuilder private var words: some View {
        VStack(spacing: 4) {
            switch flow.phase {
            case .loading:
                Color.clear.frame(height: 1).accessibilityHidden(true)
            case .failed:
                heading(t("加载失败", "Couldn't load"))
            case .offline:
                heading(t("网络异常", "No connection"))
            case .signedOut:
                heading(t("登录后查看收藏", "Sign in to view your collection"))
            case .notOpen:
                heading(t("暂未开放", "Not available yet"))
            case let .loaded(collection):
                if L21Cabinet.hasNoShops(collection) {
                    heading(t("该城市暂无收藏品", "No collectibles in this city"))
                } else if let entry = flow.selected {
                    entryWords(entry)
                } else {
                    heading(t("暂无收藏", "No collectibles yet"))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private func entryWords(_ entry: L21CabinetEntry) -> some View {
        switch entry.look {
        case .found:
            Button {
                nav.open("sc-item", state: "normal", params: ["id": entry.id])
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(entry.name ?? "")
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(L21CabinetInk.text)
                        .l21Wrap()
                    Image(systemName: "chevron.right")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(L21CabinetInk.secondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cheinCard)
            .accessibilityLabel(Text(entry.name ?? ""))
            .accessibilityAddTraits(.isHeader)
            if let found = L21Cabinet.foundLine(entry, english: english) {
                line(found).monospacedDigit()
            }
        case .outline:
            heading(t("未收藏", "Not collected"))
            if let shop = entry.shopName {
                if let merchant = entry.merchantID {
                    Button {
                        nav.open("poi-detail", params: ["merchantId": merchant])
                    } label: {
                        HStack(spacing: 4) {
                            Text(shop)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(L21CabinetInk.text)
                                .l21Wrap()
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(L21CabinetInk.text)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cheinCard)
                } else {
                    line(shop)
                }
            }
        case .covered:
            heading(t("隐藏收藏品", "Hidden collectible"))
            if let hint = entry.hint, !hint.isEmpty { line(hint) }
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.chein(.title1, weight: .bold))
            .foregroundStyle(L21CabinetInk.text)
            .l21Wrap()
            .frame(minHeight: CheinHit.minimum)
            .accessibilityAddTraits(.isHeader)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(.chein(.body))
            .foregroundStyle(L21CabinetInk.secondary)
            .l21Wrap()
    }

    // MARK: shelves

    @ViewBuilder private var shelves: some View {
        switch flow.phase {
        case .loading:
            L21CabinetSkeleton()
        case .loaded:
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(flow.shelves) { shelf in
                    L21CabinetShelfView(shelf: shelf, selectedID: flow.selectedID, english: english) { id in
                        flow.select(id)
                    }
                    .id(shelf.id)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        default:
            EmptyView()
        }
    }

    // MARK: the one button at the bottom

    @ViewBuilder private var bottom: some View {
        switch flow.phase {
        case .failed, .offline:
            primary(t("重试", "Try again")) { Task { await flow.load() } }
        case .signedOut:
            primary(t("登录", "Sign in")) { nav.open("login") }
        case .notOpen:
            primary(t("返回", "Back")) { nav.back() }
        case let .loaded(collection):
            if L21Cabinet.hasNoShops(collection) {
                if flow.cities.count > 1 {
                    primary(t("切换城市", "Change city")) { pickingCity = true }
                }
            } else if collection.found == 0 && flow.selectedID == nil {
                primary(t("查找附近店铺", "Find nearby shops")) { nav.open("search-map") }
            }
        case .loading:
            EmptyView()
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 12)
            // The cabinet is drawn on black, so the fade ends in black; the button carries it, so no band is left
            // when there is no button.
            .cheinBottomFade(ground: L21CabinetInk.ground)
    }
}

// MARK: - pieces

/// The i: what a collectible is. Short labels only (owner copy rule, 22 Dec); kept here because the lane's shared
/// about sheet left with #778's copy pass.
struct L21CabinetAboutSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        L21RowsSheet(title: t("关于收藏品", "About collectibles"), rows: [
            ("mappin.and.ellipse", t("店内实物", "Real objects in shops"), ""),
            ("lock", t("不可买卖、不可转让", "Not for sale or transfer"), ""),
            ("storefront", t("仅限到店收藏", "Collect in the shop only"), "")
        ], button: t("好", "OK")) { dismiss() }
    }
}

/// The light from above: a soft cone and a glow on the stand. Down to a fifth when the object is not found.
struct L21CabinetLamp: View {
    let up: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            L21CabinetBeam()
                .fill(LinearGradient(stops: [.init(color: .white.opacity(0.20), location: 0),
                                             .init(color: .white.opacity(0.05), location: 0.62),
                                             .init(color: .white.opacity(0), location: 0.94)],
                                     startPoint: .top, endPoint: .bottom))
            Ellipse()
                .fill(RadialGradient(colors: [.white.opacity(0.17), .white.opacity(0)], center: .center, startRadius: 0, endRadius: 170))
                .scaleEffect(x: 1, y: 0.55, anchor: .bottom)
        }
        .blur(radius: 11)
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.22)], startPoint: .top, endPoint: .bottom))
        .opacity(up ? 1 : 0.22)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The cone: narrow at the top, the full width at the bottom.
struct L21CabinetBeam: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.41, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.59, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The small picture of the list: its own colours when found, a dark shape with a light edge when not, the cloth when
/// hidden. A picture only: VoiceOver reads the button around it.
struct L21CabinetPicture: View {
    let entry: L21CabinetEntry
    let size: CGFloat

    var body: some View {
        content
            .frame(width: size, height: size, alignment: .bottom)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        switch entry.look {
        case .covered:
            art("cloth", outline: false)
        case .found, .outline:
            if let name = entry.sampleArt {
                art(name, outline: entry.look == .outline)
            } else if let url = entry.thumbnailURL {
                L21CabinetRemotePicture(url: url, outline: entry.look == .outline, size: size)
            } else {
                L21CabinetDraw.blank(size: size, outline: entry.look == .outline)
            }
        }
    }

    @ViewBuilder private func art(_ name: String, outline: Bool) -> some View {
        #if canImport(UIKit)
        if let picture = L21Art.image(name) {
            L21CabinetDraw.styled(Image(uiImage: picture), outline: outline)
        } else {
            L21CabinetDraw.blank(size: size, outline: outline)
        }
        #else
        L21CabinetDraw.blank(size: size, outline: outline)
        #endif
    }
}

/// How a picture is drawn on the shelf and under the lamp.
enum L21CabinetDraw {
    @ViewBuilder static func styled(_ image: Image, outline: Bool) -> some View {
        if outline {
            image.renderingMode(.template).resizable().scaledToFit()
                .foregroundStyle(L21CabinetInk.outline)
                .shadow(color: L21CabinetInk.outlineEdge, radius: 0.7)
                .shadow(color: L21CabinetInk.outlineEdge.opacity(0.5), radius: 0.7)
        } else {
            image.resizable().scaledToFit()
                .shadow(color: .black.opacity(0.45), radius: 5, x: 0, y: 6)
        }
    }

    /// The neutral shape: while a picture loads, when it cannot, and for an outline whose picture has no clear ground
    /// (drawn as a template it would be a black square).
    static func blank(size: CGFloat, outline: Bool) -> some View {
        Ellipse()
            .fill(outline ? L21CabinetInk.outline : L21CabinetInk.skeleton)
            .overlay { if outline { Ellipse().stroke(L21CabinetInk.outlineEdge, lineWidth: 1) } }
            .frame(width: size * 0.5, height: size * 0.6)
    }
}

/// The list's `thumbnailUrl` through the shared image reader (`CheinImagePipeline`): decoded off the main thread at the
/// size it is shown and kept in its cache. A not-found picture is drawn as a template only when the decoded picture
/// has an alpha channel; otherwise the neutral shape stands in.
struct L21CabinetRemotePicture: View {
    let url: URL
    let outline: Bool
    let size: CGFloat
    @State private var picture: CGImage?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Group {
            if let picture, !outline || L21CabinetAlpha.hasAlpha(picture.alphaInfo) {
                L21CabinetDraw.styled(Image(decorative: picture, scale: displayScale), outline: outline)
            } else {
                L21CabinetDraw.blank(size: size, outline: outline)
            }
        }
        .task(id: url) {
            picture = CheinImagePipeline.shared.latest(.remote(url))
            picture = await CheinImagePipeline.shared.image(.remote(url), points: CGSize(width: size, height: size), scale: displayScale)
                ?? picture
        }
    }
}

/// One district: its name and found / total as sent, the objects five to a row, each row standing on a board.
struct L21CabinetShelfView: View {
    let shelf: L21CabinetShelf
    let selectedID: String?
    let english: Bool
    let select: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var cell: CGFloat = 64

    private var pictureSize: CGFloat { min(cell, 72) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            ForEach(shelf.rows.indices, id: \.self) { index in
                row(shelf.rows[index])
            }
        }
    }

    @ViewBuilder private var header: some View {
        let count = L21Cabinet.count(found: shelf.found, total: shelf.total)
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        layout {
            Text(shelf.title(english: english))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(L21CabinetInk.shelfTitle)
                .l21Wrap()
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            if let count {
                Text(verbatim: count)
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(L21CabinetInk.secondary)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(headerLabel))
        .accessibilityAddTraits(.isHeader)
    }

    private var headerLabel: String {
        let title = shelf.title(english: english)
        guard let found = shelf.found, let total = shelf.total else { return title }
        return english ? "\(title), \(found) of \(total) found" : "\(title)，找到 \(found) 件，一共 \(total) 件"
    }

    private func row(_ entries: [L21CabinetEntry]) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(entries) { entry in
                cellButton(entry)
            }
            ForEach(0..<max(0, L21Cabinet.perRow - entries.count), id: \.self) { _ in
                Color.clear.frame(maxWidth: .infinity, minHeight: CheinHit.minimum).accessibilityHidden(true)
            }
        }
        .padding(.bottom, 6)
        .background(alignment: .bottom) { L21CabinetBoard() }
    }

    private func cellButton(_ entry: L21CabinetEntry) -> some View {
        let on = entry.id == selectedID
        return Button {
            select(entry.id)
        } label: {
            L21CabinetPicture(entry: entry, size: pictureSize)
                .offset(y: on ? -6 : 0)
                .frame(maxWidth: .infinity, minHeight: max(CheinHit.minimum, pictureSize + 18), alignment: .bottom)
                .background(alignment: .bottom) {
                    if entry.isFound {
                        Ellipse()
                            .fill(RadialGradient(colors: [.white.opacity(0.15), .white.opacity(0)], center: .bottom, startRadius: 0, endRadius: pictureSize * 0.6))
                            .frame(height: pictureSize * 0.7)
                            .accessibilityHidden(true)
                    }
                }
                .overlay(alignment: .bottom) {
                    if on {
                        Capsule()
                            .fill(Color.white)
                            .frame(height: 4)
                            .padding(.horizontal, 14)
                            .shadow(color: .white.opacity(0.75), radius: 7)
                            .offset(y: 4)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.cheinCard)
        .accessibilityLabel(Text(L21Cabinet.label(entry, english: english)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The shelf board under a row.
struct L21CabinetBoard: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(LinearGradient(stops: [.init(color: Color(white: 0.55), location: 0), .init(color: Color(white: 0.23), location: 0.18),
                                         .init(color: Color(white: 0.10), location: 0.6), .init(color: Color(white: 0.05), location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .frame(maxWidth: .infinity, minHeight: 8, maxHeight: 8)
            .shadow(color: .black.opacity(0.9), radius: 10, y: 10)
            .accessibilityHidden(true)
    }
}

/// Two grey shelves while the list loads.
struct L21CabinetSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach([5, 3], id: \.self) { count in
                VStack(alignment: .leading, spacing: 8) {
                    Capsule().fill(L21CabinetInk.skeleton).frame(width: 52, height: 14)
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(0..<L21Cabinet.perRow, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(index < count ? L21CabinetInk.skeleton : Color.clear)
                                .frame(width: 44, height: 52)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.bottom, 6)
                    .background(alignment: .bottom) { L21CabinetBoard() }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityHidden(true)
    }
}

#if DEBUG
private struct L21CabinetPreview: View {
    let state: String
    var body: some View {
        NavigationStack { L21CabinetScreen(initial: state) }
            .environmentObject(L21Nav())
            .preferredColorScheme(.dark)
    }
}

#Preview("sc-collection normal") { L21CabinetPreview(state: "normal") }
#Preview("sc-collection silhouette") { L21CabinetPreview(state: "silhouette") }
#Preview("sc-collection covered") { L21CabinetPreview(state: "covered") }
#Preview("sc-collection empty") { L21CabinetPreview(state: "empty") }
#Preview("sc-collection district") { L21CabinetPreview(state: "district") }
#Preview("sc-collection no-shops") { L21CabinetPreview(state: "no-shops") }
#Preview("sc-collection loading") { L21CabinetPreview(state: "loading") }
#Preview("sc-collection error") { L21CabinetPreview(state: "error") }
#Preview("sc-collection offline") { L21CabinetPreview(state: "offline") }
#Preview("sc-collection signed-out") { L21CabinetPreview(state: "signed-out") }
#Preview("sc-collection not-open") { L21CabinetPreview(state: "not-open") }
#endif
