import CheinRoute
import SwiftUI
import CheinDesign

enum L03Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }
}

enum L03Measure {
    /// Prototype lengths that have no CheinSpace step. Composed from the nearest tokens.
    /// mapBand ≈ 210 (prototype map card 220). hero ≈ 202 (photo 200).
    /// hudDrop ≈ 114 (HUD top 110). railDrop = 186 (side rail 200).
    /// dock corner uses CheinRadius.l (28) for the prototype's 32.
    static var mapBand: CGFloat { CheinSpace.sectionTop * 7 }
    /// Recap hero is 330 in the prototype: eleven section steps.
    static var recapMap: CGFloat { CheinSpace.sectionTop * 11 }
    static var hero: CGFloat { CheinSpace.rowHeight * 3 + CheinSpace.side }
    static var hudDrop: CGFloat { CheinSpace.rowHeight + CheinSpace.cta }
    static var railDrop: CGFloat { CheinSpace.rowHeight * 3 }
    static var tight: CGFloat { CheinRadius.xs }
    /// Prototype 64 pt picture tiles / avatars (featured dish, merchant face).
    static var tile: CGFloat { CheinSpace.side * 4 }
    /// Prototype 72 pt gallery thumbnails.
    static var thumb: CGFloat { CheinSpace.side * 4 + CheinRadius.xs }
    /// Prototype 3 pt avatar ring.
    static var ring: CGFloat { CheinRadius.xs * 3 / 8 }
}

enum L03Paint {
    static func color(_ tone: L03Tone) -> Color {
        switch tone {
        case .warning: CheinColor.warning
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .destructive: CheinColor.textSecondary
        }
    }
}

extension ToolbarItemPlacement {
    static var l03Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l03Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func l03LargeNav() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.large)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03InlineNav() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// Large title on state pages, inline (empty) where the page draws its own headline.
    @ViewBuilder
    func l03TitleMode(large: Bool) -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03HideBar() -> some View {
        #if os(iOS)
        self.toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03DetentLarge(_ large: Bool) -> some View {
        #if os(iOS)
        self
            .presentationDetents(large ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CheinColor.ground)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03SwipeDelete(_ label: String, action: @escaping () -> Void) -> some View {
        #if os(iOS)
        self.swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive, action: action) { Text(label) }
        }
        #else
        self
        #endif
    }
}

struct L03Dialog: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let destructive: Bool
    let action: () -> Void
}

struct L03MenuItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let destructive: Bool
    let action: () -> Void
}

struct L03Menu: Identifiable {
    let id = UUID()
    let title: CheinCopy?
    let items: [L03MenuItem]
}

struct L03UndoBox: Identifiable {
    let id = UUID()
    let message: CheinCopy
    let undo: () -> Void
    let commit: () -> Void
}

struct L03Hop: Equatable {
    var state: String
    var params: [String: String]
}

final class L03Chrome: ObservableObject {
    @Published var path: [String] = []
    /// State + params of each pushed page, parallel to `path` (prototype `data-pstate` / `data-params`).
    @Published var hops: [L03Hop] = []
    var canExit: Bool { CheinRoute.hasExit }
    @Published var popping = false
    @Published var notice: String?
    @Published var dialog: L03Dialog?
    @Published var menu: L03Menu?
    /// How many native sheets are stacked; the topmost one hosts the dialog and menu.
    @Published var sheetLevel = 0
    @Published var undo: L03UndoBox?
    @Published var preferredPick: Int?
    @Published var routeID: String?
    /// Seals collected into the roam passport (prototype P.data.sealCount starts at 12).
    @Published var seals = 12
    private var noticeTask: Task<Void, Never>?
    private var undoTask: Task<Void, Never>?

    func say(_ text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }

    func say(_ copy: CheinCopy, _ lang: CheinLang) {
        say(copy.text(lang))
    }

    func go(_ id: String, state: String = "normal", params: [String: String] = [:]) {
        popping = false
        hops.append(L03Hop(state: state, params: params))
        path.append(CheinLink.to(id))
    }

    func pop() {
        guard !path.isEmpty else { CheinRoute.exitRoute(); return }
        popping = true
        if hops.count == path.count { hops.removeLast() }
        path.removeLast()
    }

    func hop(_ index: Int) -> L03Hop {
        hops.indices.contains(index) ? hops[index] : L03Hop(state: "normal", params: [:])
    }

    func ask(_ dialog: L03Dialog) { self.dialog = dialog }

    func showMenu(_ menu: L03Menu) { self.menu = menu }

    func offerUndo(_ box: L03UndoBox) {
        if let pending = undo { pending.commit() }
        undo = box
        undoTask?.cancel()
        undoTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            guard !Task.isCancelled else { return }
            guard let self, self.undo?.id == box.id else { return }
            box.commit()
            self.undo = nil
        }
    }

    func takeUndo() {
        undoTask?.cancel()
        undo?.undo()
        undo = nil
    }

    /// 导航 (std-poi-detail-1223, kit `CheinMapApp` of #1030): the map apps this phone has (all three of the HTML in
    /// previews and the review host); with one app only it opens at once. Every row opens the app; a refusal says so.
    /// `point` (#1062): every row opens that place itself (GCJ-02 as the server stores it); without it the rows search
    /// the address or name. `apple` may open Apple Maps its own way instead (poi-detail's walking directions).
    @MainActor func maps(for name: String, address: String = "", point: CheinMapPoint? = nil, lang: CheinLang, apple: (() -> Void)? = nil) {
        let apps: [CheinMapApp] = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed()
        if apps.count == 1, let only = apps.first {
            openMap(only, name: name, address: address, point: point, lang: lang, apple: apple)
            return
        }
        let title = CheinCopy(zh: "导航到\(name)", en: "Directions to \(name)")
        showMenu(L03Menu(title: title, items: apps.map { app in
            L03MenuItem(title: app.title, destructive: false) { [weak self] in
                self?.openMap(app, name: name, address: address, point: point, lang: lang, apple: apple)
            }
        }))
    }

    @MainActor private func openMap(_ app: CheinMapApp, name: String, address: String, point: CheinMapPoint?, lang: CheinLang, apple: (() -> Void)?) {
        if app == .apple, let apple {
            apple()
            return
        }
        Task { @MainActor [weak self] in
            guard await !app.open(name: name, address: address, point: point) else { return }
            self?.say(app.failure, lang)
        }
    }
}

struct L03PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L03SheetModifier<Item: Identifiable, Sheet: View>: ViewModifier where Item.ID: Equatable {
    @Binding var item: Item?
    var tall: (Item) -> Bool
    @ViewBuilder var sheet: (Item) -> Sheet
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.l03SheetLevel) private var level

    func body(content: Content) -> some View {
        content.sheet(item: $item) { held in
            L03SheetHost(tall: tall(held)) { sheet(held) }
                .overlay { L03Popups(level: level + 1) }
                .environment(\.l03SheetLevel, level + 1)
                .onAppear { chrome.sheetLevel = level + 1 }
                .onDisappear { chrome.sheetLevel = level }
                .environmentObject(chrome)
        }
    }
}

private struct L03SheetLevelKey: EnvironmentKey {
    static let defaultValue = 0
}

extension EnvironmentValues {
    var l03SheetLevel: Int {
        get { self[L03SheetLevelKey.self] }
        set { self[L03SheetLevelKey.self] = newValue }
    }
}

/// The chrome's alert (A) and menu (B), hosted by the topmost layer so they show over an open sheet.
struct L03Popups: View {
    let level: Int
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if chrome.sheetLevel == level {
            if let dialog = chrome.dialog {
                CheinAlertHost(
                    dialog.title.text(lang),
                    message: dialog.message?.text(lang),
                    actions: [CheinPopupAction(dialog.confirm.text(lang), role: dialog.destructive ? .destructive : .standard) {
                        chrome.dialog = nil
                        dialog.action()
                    }],
                    cancel: L03Text.cancel.text(lang),
                    onClose: { if chrome.dialog?.id == dialog.id { chrome.dialog = nil } }
                )
            }
            if let menu = chrome.menu {
                CheinActionsHost(
                    menu.title?.text(lang),
                    actions: menu.items.map { item in
                        CheinPopupAction(item.title.text(lang), role: item.destructive ? .destructive : .standard) {
                            chrome.menu = nil
                            item.action()
                        }
                    },
                    cancel: L03Text.cancel.text(lang),
                    onClose: { if chrome.menu?.id == menu.id { chrome.menu = nil } }
                )
            }
        }
    }
}

extension View {
    func l03Sheet<Item: Identifiable, Sheet: View>(
        item: Binding<Item?>,
        tall: @escaping (Item) -> Bool,
        @ViewBuilder content: @escaping (Item) -> Sheet
    ) -> some View where Item.ID: Equatable {
        modifier(L03SheetModifier(item: item, tall: tall, sheet: content))
    }
}

struct L03StampPop<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        content()
            .opacity(landed || reduceMotion ? 1 : 0)
            .rotationEffect(.degrees(reduceMotion || landed ? -12 : -30))
            .scaleEffect(reduceMotion || landed ? 1 : 3)
            .onAppear { withAnimation(reduceMotion ? nil : CheinMotion.pop) { landed = true } }
    }
}

struct L03Rise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .offset(y: shown || reduceMotion ? 0 : CheinSpace.side)
            .opacity(shown || reduceMotion ? 1 : 0)
            .onAppear { withAnimation(reduceMotion ? nil : CheinMotion.push) { shown = true } }
    }
}

struct L03GlassIn: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || shown ? 1 : 0.6)
            .onAppear { withAnimation(reduceMotion ? nil : CheinMotion.glass) { shown = true } }
    }
}

// Prototype parameters (including decimal IDs) do not prove a server selection.
enum L03Entry: Equatable {
    case local, session(String), missingPOI, missingRoute

    /// `live`: the app registered `L03RoamLiveData` (signed in). The native start / map / route pages then read
    /// live data themselves.
    /// `walk`: the app registered `L03RoamWalkData` and `L03WalkSwitch.useAppRecorder` is off: the walk itself
    /// (`roam-session`) is native too, on the app's `RoamLiveSessionController`. Otherwise it still opens the
    /// app's old walk recorder screen (the rollback path).
    /// `poi`: the app registered `L03PlaceDetailData`: poi-detail reads the node from its `id` param.
    static func resolve(_ id: String, hosted: Bool, live: Bool = false, walk: Bool = false, poi: Bool = false) -> Self {
        guard hosted else { return .local }
        switch id {
        case "roam-map", "roam-start", "official-routes": return live ? .local : .session(id)
        case "roam-session": return walk ? .local : .session("roam-start")
        case "poi-detail": return poi ? .local : .missingPOI
        case "official-route": return live ? .local : .missingRoute
        default: return .local
        }
    }
}

struct L03Root: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinPushedPage) private var pushedPage
    let pageID: String
    let state: String
    var params: [String: String] = [:]
    @StateObject private var chrome = L03Chrome()
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Each pushed page is a real navigation push: the system back and edge swipe pop exactly one.
        CheinLaneStack(path: pushes) {
            lane(pageID, state: state, params: params, root: true)
        } destination: { push in
            L03PushedPage(push: push, chrome: chrome) { id, hop in
                lane(id, state: hop.state, params: hop.params, root: false)
            }
        } chrome: { content in
            content
                .background(CheinColor.ground.ignoresSafeArea())
                .overlay(alignment: .bottom) { notice.allowsHitTesting(false) }
                .animation(reduceMotion ? nil : CheinMotion.pop, value: chrome.notice)
                .overlay { L03Popups(level: 0) }
                // Last, so the notice, dialog and menu layers above are inside it too.
                .environmentObject(chrome)
        }
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !chrome.path.isEmpty) }
    }

    /// The pushed pages as the lane path; a system pop drops them from the chrome.
    private var pushes: Binding<[L03Push]> {
        let chrome = chrome
        return Binding(
            get: { chrome.path.enumerated().map { L03Push(index: $0.offset, pageID: $0.element) } },
            set: { next in
                while chrome.path.count > next.count { chrome.pop() }
            }
        )
    }

    @ViewBuilder
    private func lane(_ id: String, state: String, params: [String: String] = [:], root: Bool) -> some View {
        switch L03Entry.resolve(id, hosted: sessionPage != nil, live: L03Wire.data != nil, walk: L03WalkWire.native, poi: L03PlaceDetailWire.data != nil) {
        case .local:
            CheinNavigationRoot {
                L03Page(pageID: id, state: state, params: params, isRoot: root)
            }
        case .session(let key):
            if let sessionPage, let path = CheinSessionPage.path(for: key) {
                sessionPage(path)
                    .environment(\.cheinLocalBack, { close(root) })
            } else {
                CheinBackButton { close(root) }
            }
        case .missingPOI:
            missing(root, isRoute: false)
        case .missingRoute:
            missing(root, isRoute: true)
        }
    }

    private func close(_ root: Bool) {
        if root, let localBack { localBack() } else { chrome.pop() }
    }

    // No preview share menu or route actions while the real object is unknown.
    private func missing(_ root: Bool, isRoute: Bool) -> some View {
        CheinNavigationRoot {
            ScrollView {
                L03StateBox(symbol: isRoute ? "tray" : "mappin",
                            title: (isRoute ? L03Text.gone : L03Text.missingNode).text(lang),
                            actionTitle: (isRoute ? L03Text.routes : L03Text.backMap).text(lang)) {
                    chrome.go(isRoute ? CheinLink.to("official-routes") : CheinLink.to("roam-map"))
                }
            }
            .background(L03Ambient())
            .navigationTitle((isRoute ? L03Text.routeDetail : L03Text.spot).text(lang))
            .l03LargeNav()
            .toolbar {
                // lane-back-1224: a lane root that another lane pushed has the system back already.
                if L03Back.drawsOwnBack(isRoot: root, pushed: pushedPage, enabled: true, canExit: true) {
                    ToolbarItem(placement: .l03Lead) {
                        CheinBackButton { close(root) }
                    }
                }
            }
        }
    }

    @ViewBuilder private var notice: some View {
        if let notice = chrome.notice {
            // Prototype `.toast`: black capsule, min 124 × 40, 20 pt sides, rising to 168 pt above the bottom edge. A long
            // line keeps every word: it wraps, and the corners stay those of the one-line capsule.
            Text(notice)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
                .padding(.vertical, L03Measure.tight)
                .frame(minWidth: 124, minHeight: 40)
                .background(CheinColor.primaryText, in: CheinRadius.continuous(20))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 134)
                .transition(.offset(y: 240).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
        }
    }
}

struct L03Push: Hashable {
    let index: Int
    let pageID: String
}

/// A pushed page, read live from the chrome so its state and params follow it.
private struct L03PushedPage<Page: View>: View {
    let push: L03Push
    @ObservedObject var chrome: L03Chrome
    @ViewBuilder let page: (String, L03Hop) -> Page

    var body: some View {
        if chrome.path.indices.contains(push.index) {
            page(chrome.path[push.index], chrome.hop(push.index))
        }
    }
}

struct L03Page: View {
    let pageID: String
    let state: String
    var params: [String: String] = [:]
    let isRoot: Bool

    var body: some View {
        switch pageID {
        case "roam-start": RoamStartPage(state: state, isRoot: isRoot, topicID: params["id"])
        case "roam-session":
            if L03WalkWire.native, let walk = L03WalkWire.data {
                L03WalkLivePage(data: walk, isRoot: isRoot, routeID: params["route"])
            } else {
                RoamSessionPage(state: state, isRoot: isRoot)
            }
        case "roam-map": RoamMapPage(state: state, isRoot: isRoot)
        case "roam-nearby": RoamNearbyPage(state: state, isRoot: isRoot)
        case "poi-detail":
            if let data = L03PlaceDetailWire.data {
                POIDetailLivePage(data: data, poiParam: L03PlaceDetailWire.param(params),
                                  merchantParam: L03PlaceDetailWire.merchantParam(params), isRoot: isRoot)
            } else if CheinData.samplesAllowed {
                POIDetailPage(state: state, isRoot: isRoot, poiID: params["id"] ?? "p1")
            } else {
                POIDetailMissingPage(isRoot: isRoot)
            }
        case "official-routes": OfficialRoutesPage(state: state, isRoot: isRoot)
        case "official-route": OfficialRoutePage(state: state, isRoot: isRoot, routeParam: params["id"])
        case "place-card": PlaceCardHostPage(state: state, params: params)
        default: L03HandoffPage(pageID: pageID, state: state, params: params, isRoot: isRoot)
        }
    }
}

struct L03HandoffPage: View {
    let pageID: String
    var state: String = "normal"
    var params: [String: String] = [:]
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinRoutedPage(id: pageID, state: state, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(L03Text.handoffLead.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(title.text(lang))
        .l03LargeNav()
    }

    private var title: CheinCopy {
        L03Data.handoff[pageID] ?? CheinCopy(zh: "下一页", en: "Next page")
    }
}

struct L03DangerButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button {
            taps += 1
            action()
        }         label: {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive.opacity(0.16), in: Capsule())
        }
        .buttonStyle(L03PressStyle())
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L03GlassButton: View {
    let symbol: String
    let label: String
    var badge: String?
    var lit = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        }         label: {
            L03Glyph(symbol, .body, weight: .semibold)
                .foregroundStyle(lit ? CheinColor.success : CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    Circle().fill(lit ? AnyShapeStyle(CheinColor.success.opacity(0.22)) : AnyShapeStyle(.ultraThinMaterial))
                }
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text(badge)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, L03Measure.tight)
                            .background(CheinColor.accent, in: Capsule())
                    }
                }
        }
        .buttonStyle(L03PressStyle())
        .modifier(L03GlassIn())
        .accessibilityLabel(label)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L03RoundButton: View {
    let symbol: String
    let label: String
    var primary = false
    var danger = false
    var prominent = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            L03Glyph(symbol, .title3, weight: .bold)
                .foregroundStyle(icon)
                .frame(width: side, height: side)
                .background(fill, in: Circle())
        }
        .buttonStyle(L03PressStyle())
        .accessibilityLabel(label)
        .cheinHaptic(danger ? .light : .medium, trigger: taps)
    }

    private var side: CGFloat {
        if prominent { return CheinSpace.rowHeight + L03Measure.tight }
        if primary { return CheinSpace.rowHeight }
        return CheinSpace.fieldHeight
    }

    private var icon: Color {
        if danger { return CheinColor.destructive }
        if primary { return CheinColor.primaryText }
        return CheinColor.textPrimary
    }

    private var fill: Color {
        if primary { return CheinColor.primaryFill }
        if danger { return CheinColor.destructive.opacity(0.18) }
        return CheinColor.secondaryFill
    }
}

/// A row that stands as a column at the accessibility sizes: beside a button or a badge a line of words would be so
/// narrow there that it breaks inside the words. Fill the row with `.frame(maxWidth: .infinity)`, never with a `Spacer`
/// (it would grow downwards in the column).
struct L03AdaptiveRow<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = CheinSpace.cardGap
    @ViewBuilder var content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    private var layout: AnyLayout {
        if typeSize.isAccessibilitySize {
            return AnyLayout(VStackLayout(alignment: .leading, spacing: L03Measure.tight))
        }
        return AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }

    var body: some View {
        layout { content() }
    }
}

struct L03Banner: View {
    enum Tone { case warning, info, error }

    let text: String
    var symbol = "location"
    var tone: Tone = .warning
    /// The whole banner is a button that opens a page: a chevron says so.
    var opens = false
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        L03AdaptiveRow {
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                L03Glyph(symbol, .body, weight: .semibold)
                    .foregroundStyle(ink)
                Text(text)
                    .font(.chein(.footnote))
                    .foregroundStyle(tone == .warning ? CheinColor.textPrimary : ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if opens, action == nil {
                    L03Glyph("chevron.right", .footnote, weight: .semibold)
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L03PressStyle())
            }
        }
        .padding(CheinSpace.side)
        .background(tone == .warning ? AnyShapeStyle(CheinColor.surface) : AnyShapeStyle(ink.opacity(0.14)), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var ink: Color {
        switch tone {
        case .warning: CheinColor.warning
        case .info: CheinColor.accent
        case .error: CheinColor.destructive
        }
    }
}

struct L03StateBox: View {
    let symbol: String
    let title: String
    var detail: String?
    var actionTitle: String?
    var enabled = true
    var disabledReason: String?
    /// The 12-20 error references (poi-detail, official-routes, official-route) show no icon above the title.
    var icon = true
    /// An auto-width capsule (`.state-box .btn{width:auto}`); the box with its tile always has it.
    var pill = false
    var action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// poi-detail@error alone: a 17 pt title, a 13 pt line and the full-width button.
    private var plain: Bool { !icon && !pill }

    var body: some View {
        VStack(spacing: plain ? CheinRadius.s : L03Measure.tight) {
            if icon {
                // `ui.empty`: the raised tile inside two faint rings.
                L03HaloTile(symbol: symbol)
            }
            Text(title)
                .font(.chein(plain ? .body : .title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(plain ? .footnote : .subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                if !plain {
                    Button(action: action) {
                        Text(actionTitle)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side + 6)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(L03PressStyle())
                    .disabled(!enabled)
                    .padding(.top, 14)
                } else {
                    CheinButton(actionTitle, enabled: enabled, disabledReason: disabledReason, action: action)
                }
            }
        }
        .padding(.horizontal, plain ? CheinSpace.titleToContent : CheinSpace.side)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        // RJ.error sits in the upper third of the page in the references, not under the title; at the accessibility
        // sizes the words need that room.
        .padding(.top, icon || typeSize.isAccessibilitySize ? 0 : CheinSpace.rowHeight * 1.8)
    }
}

/// A state that fills the page: it scrolls when the words outgrow a small phone, and a pull reads again where the page
/// is `refreshable`.
struct L03StatePage<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .frame(maxWidth: .infinity)
        }
    }
}

struct L03Skeleton: View {
    /// `rows`: plain bars. `routeCards`: the official-route card (170 pt cover, three lines, two chips) the 12-20
    /// loading references show. `detail`: proto.js `ui.skeleton('detail')` (260 pt hero, two lines, two blocks).
    enum Kind { case rows, routeCards, detail }
    var rows = 4
    var kind: Kind = .rows
    @Environment(\.cheinLang) private var lang

    private func bar(_ height: CGFloat, share: CGFloat = 1, radius: CGFloat = CheinRadius.xs) -> some View {
        GeometryReader { geo in
            CheinRadius.continuous(radius)
                .fill(CheinColor.surface)
                .frame(width: geo.size.width * share, height: height)
        }
        .frame(height: height)
    }

    var body: some View {
        Group {
            switch kind {
            case .rows:
                VStack(spacing: CheinSpace.cardGap) {
                    ForEach(0..<rows, id: \.self) { _ in
                        CheinRadius.continuous(CheinRadius.m)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.fieldHeight)
                    }
                }
                .padding(CheinSpace.side)
            case .routeCards:
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<rows, id: \.self) { _ in
                        VStack(alignment: .leading, spacing: CheinRadius.s) {
                            Rectangle().fill(CheinColor.surface.opacity(0.7)).frame(height: CheinSpace.rowHeight * 2.75)
                            VStack(alignment: .leading, spacing: CheinRadius.s) {
                                bar(CheinRadius.s + 2, share: 0.55)
                                bar(CheinRadius.s + 2)
                                bar(CheinRadius.s + 2, share: 0.85)
                                HStack(spacing: CheinRadius.xs) {
                                    Capsule().fill(CheinColor.surface).frame(width: 60, height: 22)
                                    Capsule().fill(CheinColor.surface).frame(width: 40, height: 22)
                                }
                            }
                            .padding(.horizontal, CheinRadius.l)
                            .padding(.bottom, CheinRadius.l)
                        }
                        .background(CheinColor.surface.opacity(0.35))
                        .clipShape(CheinRadius.continuous(CheinRadius.card))
                    }
                }
                .padding(CheinSpace.side)
            case .detail:
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Rectangle().fill(CheinColor.surface.opacity(0.7)).frame(height: 260)
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        bar(28, share: 0.7, radius: CheinRadius.s)
                        bar(16, share: 0.5)
                        CheinRadius.continuous(CheinRadius.m).fill(CheinColor.surface).frame(height: 120)
                        CheinRadius.continuous(CheinRadius.m).fill(CheinColor.surface).frame(height: 120)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side - CheinRadius.s)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L03Text.loading.text(lang))
    }
}

struct L03SectionTitle: View {
    let text: String
    var prominent = false

    var body: some View {
        Text(text)
            .font(.chein(prominent ? .title3 : .subhead, weight: prominent ? .bold : .semibold))
            .foregroundStyle(prominent ? CheinColor.textPrimary : CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, prominent ? CheinSpace.side : 20)
            .padding(.top, CheinSpace.sectionTop)
    }
}

/// Grouped-cell icon: 40 pt grey circle with a 20 pt glyph (prototype `.cell .ic` override).
struct L03CellIcon: View {
    let symbol: String

    var body: some View {
        L03Glyph(symbol, .title3)
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: 40, height: 40)
            .background(CheinColor.primaryFill.opacity(0.08), in: Circle())
            .accessibilityHidden(true)
    }
}

struct L03Tag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
    }
}


struct L03UndoBar: View {
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let undo = chrome.undo {
            L03AdaptiveRow {
                Text(undo.message.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { chrome.takeUndo() } label: {
                    Text(L03Text.undo.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L03PressStyle())
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

/// One L03 sheet: the navigation container at the kit's height. A short body (`l03SheetBody`) makes a medium sheet
/// exactly as tall as its content.
struct L03SheetHost<Content: View>: View {
    let tall: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        L03SheetNav(content: content)
            .cheinPresentation(tall ? .tall : .medium)
    }
}

/// The bar of an L03 picker whose primary action closes: title in the middle, Done trailing (UI-STANDARD §4.2).
private struct L03SheetDoneBar: ViewModifier {
    let title: String
    let close: () -> Void
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: close) {
                        Text(L03Text.done.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(l03ConfirmInk)
                    }
                }
            }
    }
}

extension View {
    /// Title, Close or Done, and the sheet colour, for a sheet body that scrolls by itself.
    @ViewBuilder
    func l03SheetBar(_ title: String, done: Bool = false, close: @escaping () -> Void) -> some View {
        if done {
            modifier(L03SheetDoneBar(title: title, close: close))
        } else {
            cheinSheetBar(title, close: close)
        }
    }

    /// The same for a short body: the sheet is as tall as its content.
    func l03SheetBody(_ title: String, done: Bool = false, close: @escaping () -> Void) -> some View {
        cheinSheetBody().l03SheetBar(title, done: done, close: close)
    }
}

/// The navigation container of every L03 sheet: the kit's, with a transparent inline bar.
typealias L03SheetNav = CheinSheetRoot

struct L03BackToolbar: ViewModifier {
    var isRoot: Bool
    var enabled: Bool
    @EnvironmentObject private var chrome: L03Chrome
    /// The lane root itself was pushed by another lane (the frame): the system back is already in the bar.
    @Environment(\.cheinPushedPage) private var pushed

    func body(content: Content) -> some View {
        content
            // A pushed page keeps the system back (lane-back-1224: the lane's first page too, when another lane pushed
            // it); a lane root at the bottom of its stack draws one only when it can exit.
            .l03HideSystemBack(L03Back.hidesSystemBack(isRoot: isRoot, pushed: pushed, enabled: enabled))
            .toolbar {
                if L03Back.drawsOwnBack(isRoot: isRoot, pushed: pushed, enabled: enabled, canExit: chrome.canExit) {
                    ToolbarItem(placement: .l03Lead) {
                        CheinBackButton { chrome.pop() }
                    }
                }
            }
    }
}

/// One back on a lane page: the system back on every pushed page, the lane's own only on a root nothing pushed.
enum L03Back {
    static func hidesSystemBack(isRoot: Bool, pushed: Bool, enabled: Bool) -> Bool {
        (isRoot && !pushed) || !enabled
    }

    static func drawsOwnBack(isRoot: Bool, pushed: Bool, enabled: Bool, canExit: Bool) -> Bool {
        enabled && isRoot && !pushed && canExit
    }

    /// The edge swipe of a page that hides the bar (full-screen maps, the walk): on whenever a system back would pop
    /// the page (pushed by this lane, or the lane's first page pushed by another lane), held where the page's own back
    /// asks first (`asks`), UIKit's rule (nil) at the bottom of a stack.
    static func swipe(isRoot: Bool, pushed: Bool, asks: Bool = false) -> Bool? {
        if asks { return false }
        return !isRoot || pushed ? true : nil
    }

    /// roam-session: the back asks (离开) on the live walk; signed out and on the recap it pops at once.
    static func sessionAsks(_ shown: String) -> Bool {
        shown != "signed-out" && shown != "recap"
    }
}

extension View {
    func l03Back(isRoot: Bool, enabled: Bool = true) -> some View {
        modifier(L03BackToolbar(isRoot: isRoot, enabled: enabled))
    }

    @ViewBuilder
    func l03HideSystemBack(_ hidden: Bool = true) -> some View {
        #if os(iOS)
        self.navigationBarBackButtonHidden(hidden)
        #else
        self
        #endif
    }
}

struct L03ShareButton: View {
    let title: String
    let item: String
    var primary = false

    var body: some View {
        ShareLink(item: item) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L03PressStyle())
        .tint(CheinColor.textPrimary)
    }
}

/// A CheinButton with the prototype's line icon beside the title.
struct L03IconButton: View {
    let title: String
    var symbol: String
    var kind: CheinButton.Kind = .primary
    var enabled = true
    var disabledReason: String? = nil
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    private var filled: Bool {
        if case .primary = kind { return true }
        return false
    }

    var body: some View {
        VStack(spacing: L03Measure.tight) {
            Button {
                taps += 1
                action()
            } label: {
                HStack(spacing: L03Measure.tight) {
                    L03Glyph(symbol, .body, weight: .semibold)
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Disabled reads as the grey `.btn[disabled]` (roam-start@no-permission reference), not a cream fill.
                .foregroundStyle(!enabled ? CheinColor.textSecondary : filled ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(filled && enabled ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L03PressStyle())
            .disabled(!enabled)
            .cheinHaptic(haptic, trigger: taps)
            if !enabled, let disabledReason, !disabledReason.isEmpty {
                Text(disabledReason)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct L03SpotSheet: View {
    let poi: L03POI
    var session = false
    var arrived = false
    var checked = false
    var approximate = false
    var meters = 0
    var onCheckIn: (() -> Void)?
    var onClose: (() -> Void)?
    var onLeave: (() -> Void)?
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03AdaptiveRow {
                Text(poi.kind.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L03Paint.color(poi.tone))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(L03Paint.color(poi.tone).opacity(0.2), in: Capsule())
                Text(status)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if session {
                sessionActions
                L03AdaptiveRow {
                    CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                        leave()
                        chrome.go(CheinLink.to("poi-detail"), params: ["id": poi.id])
                    }
                    // std-poi-detail-1223: with the app's live code source (`L04CityCodeData`) and a real node id the
                    // entry opens the server's code; otherwise it shows only in previews and the review host.
                    if L03PlaceDetailPartsWire.codeEntry(poi.id) {
                        CheinButton(L03Text.code.text(lang), kind: .secondary) {
                            leave()
                            chrome.go(CheinLink.to("citynode-code"), params: ["poiId": poi.id])
                        }
                    }
                }
            } else {
                L03AdaptiveRow {
                    CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                        leave()
                        chrome.go(CheinLink.to("poi-detail"), params: ["id": poi.id])
                    }
                    CheinButton(L03Text.navigate.text(lang)) {
                        leave()
                        chrome.maps(for: poi.name.text(lang), lang: lang)
                    }
                }
                if CheinCityStampGate.isOpen {
                    L03IconButton(title: L03Text.cast.text(lang), symbol: "camera", kind: .secondary) {
                        leave()
                        chrome.go(CheinLink.to("city-stamp"))
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .l03SheetBody(poi.name.text(lang)) { close() }
    }

    @ViewBuilder private var sessionActions: some View {
        if checked {
            CheinButton(L03Text.checked.text(lang), enabled: false, disabledReason: L03Text.stampIn.text(lang)) {}
        } else if arrived && approximate {
            CheinButton(L03Text.checkIn.text(lang), enabled: false, disabledReason: L03Text.approxMsg.text(lang)) {}
        } else if arrived {
            L03SealHoldButton(title: L03Text.checkIn.text(lang)) {
                close()
                onCheckIn?()
            }
        } else {
            CheinButton(L03Text.notYet.text(lang), kind: .secondary) {
                chrome.say(L03Text.within, lang)
            }
        }
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    private func leave() {
        if let onLeave { onLeave() } else { close() }
    }

    private var status: String {
        if !session { return poi.sub.text(lang) }
        if checked { return L03Text.stampIn.text(lang) }
        if arrived { return L03Text.arrivedHere.text(lang) }
        return L03Text.about.text(lang) + "\(meters)" + L03Text.metersUnit.text(lang)
    }
}

/// Left-aligned wrapping row (prototype `display:flex;flex-wrap:wrap;gap:8px`).
struct L03FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var line: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                y += line + spacing
                x = 0
                line = 0
            }
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX
        var y: CGFloat = bounds.minY
        var line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += line + spacing
                x = bounds.minX
                line = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}

/// The proto.js state icon: a 64 pt raised tile with a hairline edge and a drop shadow, inside two faint rings.
struct L03HaloTile: View {
    let symbol: String
    private static let tile: CGFloat = 64
    private static let inner: CGFloat = 104
    private static let outer: CGFloat = 148

    var body: some View {
        L03Glyph(symbol, .title3, weight: .semibold)
            .symbolVariant(.fill)
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: Self.tile, height: Self.tile)
            .background(
                LinearGradient(colors: [CheinColor.raised, CheinColor.sheet], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.4), radius: 12, y: 8)
            .background {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.07), lineWidth: 1)
                        .frame(width: Self.inner, height: Self.inner)
                    Circle().stroke(Color.white.opacity(0.035), lineWidth: 1)
                        .frame(width: Self.outer, height: Self.outer)
                }
                .allowsHitTesting(false)
            }
            .padding(.bottom, CheinRadius.xs)
            .accessibilityHidden(true)
    }
}

/// iOS 26 draws a `.confirmationAction` toolbar button filled with the inherited tint, which is white on the player
/// side (`cheinAccentTint`), so its label takes `primaryText` there and stays `textPrimary` below iOS 26.
private var l03ConfirmInk: Color {
    if #available(iOS 26.0, macOS 26.0, *) { return CheinColor.primaryText }
    return CheinColor.textPrimary
}

/// A lane symbol by its SF name, at a text style. `mappin` is the HTML's drop pin (`ic('pin')`), drawn by the kit's
/// `CheinPin`: the prototype has no needle pin. Takes the foreground style like the symbol it stands for.
struct L03Glyph: View {
    let symbol: String
    let style: CheinTextStyle
    var weight: Font.Weight? = nil

    init(_ symbol: String, _ style: CheinTextStyle, weight: Font.Weight? = nil) {
        self.symbol = symbol
        self.style = style
        self.weight = weight
    }

    var body: some View {
        if symbol == "mappin" {
            CheinPin(style: style)
        } else {
            Image(systemName: symbol)
                .font(.chein(style, weight: weight))
        }
    }
}
