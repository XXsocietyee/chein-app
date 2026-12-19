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
        case .destructive: CheinColor.destructive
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

    func maps(for name: String, lang: CheinLang) {
        let title = CheinCopy(zh: "导航到\(name)", en: "Navigate to \(name)")
        showMenu(L03Menu(title: title, items: [
            .init(title: L03Text.apple, destructive: false) { [weak self] in self?.say(L03Text.openApple, lang) },
            .init(title: L03Text.amap, destructive: false) { [weak self] in self?.say(L03Text.openAmap, lang) },
            .init(title: L03Text.tencent, destructive: false) { [weak self] in self?.say(L03Text.openTencent, lang) }
        ]))
    }
}

struct L03PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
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
            sheet(held)
                .cheinPresentation(tall(held) ? .tall : .medium)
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
    static func resolve(_ id: String, hosted: Bool, live: Bool = false, walk: Bool = false) -> Self {
        guard hosted else { return .local }
        switch id {
        case "roam-map", "roam-start", "official-routes": return live ? .local : .session(id)
        case "roam-session": return walk ? .local : .session("roam-start")
        case "poi-detail": return .missingPOI
        case "official-route": return live ? .local : .missingRoute
        default: return .local
        }
    }
}

struct L03Root: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    let pageID: String
    let state: String
    var params: [String: String] = [:]
    @StateObject private var chrome = L03Chrome()
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragX: CGFloat = 0
    @State private var trackingEdge = false
    @State private var popTask: Task<Void, Never>?
    @State private var edgeIn = false
    @State private var edgeTick = 0

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let progress = min(1, max(0, dragX / width))
            ZStack(alignment: .topLeading) {
                if chrome.path.count < 2 {
                    lane(pageID, state: state, params: params, root: true)
                        .allowsHitTesting(chrome.path.isEmpty)
                        .accessibilityHidden(!chrome.path.isEmpty)
                        .offset(x: chrome.path.isEmpty ? 0 : -width * 0.3 * (1 - progress))
                }
                // Keep the session and its recap alive while the record covers it.
                ForEach(Array(chrome.path.enumerated()).suffix(2), id: \.offset) { index, id in
                    let hop = chrome.hop(index)
                    let top = index == chrome.path.count - 1
                    lane(id, state: hop.state, params: hop.params, root: false)
                        .offset(x: top ? dragX : -width * 0.3 * (1 - progress))
                        .gesture(edgeSwipe(width: width), including: top ? .all : .none)
                        .allowsHitTesting(top)
                        .accessibilityHidden(!top)
                }
            }
            .animation(trackingEdge || reduceMotion ? nil : (chrome.popping ? CheinMotion.swipeBackFinish : CheinMotion.push), value: chrome.path.count)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .cheinHaptic(.selection, trigger: edgeTick)
        .overlay(alignment: .bottom) { notice.allowsHitTesting(false) }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: chrome.notice)
        .overlay { L03Popups(level: 0) }
        // Last, so the notice, dialog and menu layers above are inside it too.
        .environmentObject(chrome)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !chrome.path.isEmpty) }
    }

    @ViewBuilder
    private func lane(_ id: String, state: String, params: [String: String] = [:], root: Bool) -> some View {
        switch L03Entry.resolve(id, hosted: sessionPage != nil, live: L03Wire.data != nil, walk: L03WalkWire.native) {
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
                ToolbarItem(placement: .l03Lead) {
                    CheinBackButton { close(root) }
                }
            }
        }
    }

    private func edgeSwipe(width: CGFloat) -> some Gesture {
        let limit = max(width, 1)
        return DragGesture(minimumDistance: L03Measure.tight, coordinateSpace: .local)
            .onChanged { value in
                guard value.startLocation.x < CheinSpace.titleToContent else { return }
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                popTask?.cancel()
                let inside = value.translation.width > limit * 0.5
                if inside && !edgeIn {
                    edgeIn = true
                    edgeTick += 1
                } else if !inside {
                    edgeIn = false
                }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    trackingEdge = true
                    dragX = L03Feel.resist(value.translation.width, range: 0...limit)
                }
            }
            .onEnded { value in
                guard value.startLocation.x < CheinSpace.titleToContent else { return }
                let projected = value.predictedEndTranslation.width
                let velocity = value.velocity.width
                edgeIn = false
                if projected > limit * 0.5 || value.translation.width > limit * 0.5 {
                    trackingEdge = false
                    let curve: Animation? = reduceMotion ? nil : L03Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(curve) { dragX = limit }
                    popTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(340))
                        guard !Task.isCancelled else { return }
                        trackingEdge = true
                        dragX = 0
                        chrome.pop()
                        try? await Task.sleep(for: .milliseconds(32))
                        guard !Task.isCancelled else { return }
                        trackingEdge = false
                    }
                } else {
                    trackingEdge = false
                    let curve: Animation? = reduceMotion ? nil : L03Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(curve) { dragX = 0 }
                }
            }
    }

    @ViewBuilder private var notice: some View {
        if let notice = chrome.notice {
            // Prototype `.toast`: black capsule, min 124 × 40, 20 pt sides, rising to 168 pt above the bottom edge.
            Text(notice)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.vertical, L03Measure.tight)
                .frame(minWidth: 124, minHeight: 40)
                .background(CheinColor.primaryText, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 134)
                .transition(.offset(y: 240).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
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
                L03WalkLivePage(data: walk, isRoot: isRoot)
            } else {
                RoamSessionPage(state: state, isRoot: isRoot)
            }
        case "roam-map": RoamMapPage(state: state, isRoot: isRoot)
        case "roam-nearby": RoamNearbyPage(state: state, isRoot: isRoot)
        case "poi-detail": POIDetailPage(state: state, isRoot: isRoot, poiID: params["id"] ?? "p1")
        case "official-routes": OfficialRoutesPage(state: state, isRoot: isRoot)
        case "official-route": OfficialRoutePage(state: state, isRoot: isRoot, routeParam: params["id"])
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
                Text(title.text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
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
        .l03HideSystemBack()
        .toolbar {
            if !isRoot {
                ToolbarItem(placement: .l03Lead) {
                    CheinBackButton { chrome.pop() }
                }
            }
        }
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
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive, in: Capsule())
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
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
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
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .bold))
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

struct L03Banner: View {
    enum Tone { case warning, info, error }

    let text: String
    var symbol = "location"
    var tone: Tone = .warning
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
            Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(tone == .warning ? CheinColor.textPrimary : ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: L03Measure.tight)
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
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: Circle())
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle, enabled: enabled, disabledReason: disabledReason, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
    }
}

struct L03Skeleton: View {
    var rows = 4
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.m)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.fieldHeight)
            }
        }
        .padding(CheinSpace.side)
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
        Image(systemName: symbol)
            .font(.chein(.title3))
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
            HStack(spacing: CheinSpace.cardGap) {
                Text(undo.message.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: L03Measure.tight)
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

struct L03SheetHeader: View {
    let title: String
    // Only pickers whose primary action is data-close share the close handler.
    var showsDone = false
    let close: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            CheinRoundButton(
                systemName: showsDone ? "checkmark" : "xmark",
                label: (showsDone ? L03Text.done : CheinCopy(zh: "关闭", en: "Close")).text(lang),
                action: close
            )
        }
    }
}

struct L03BackToolbar: ViewModifier {
    var isRoot: Bool
    var enabled: Bool
    @EnvironmentObject private var chrome: L03Chrome

    func body(content: Content) -> some View {
        content
            .l03HideSystemBack()
            .toolbar {
                if enabled && (!isRoot || chrome.canExit) {
                    ToolbarItem(placement: .l03Lead) {
                        CheinBackButton { chrome.pop() }
                    }
                }
            }
    }
}

extension View {
    func l03Back(isRoot: Bool, enabled: Bool = true) -> some View {
        modifier(L03BackToolbar(isRoot: isRoot, enabled: enabled))
    }

    @ViewBuilder
    func l03HideSystemBack() -> some View {
        #if os(iOS)
        self.navigationBarBackButtonHidden(true)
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
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(filled ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(filled ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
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
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: poi.name.text(lang)) { close() }
                HStack(spacing: CheinSpace.cardGap) {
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
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                            leave()
                            chrome.go(CheinLink.to("poi-detail"), params: ["id": poi.id])
                        }
                        CheinButton(L03Text.code.text(lang), kind: .secondary) {
                            leave()
                            chrome.go(CheinLink.to("citynode-code"), params: ["poiId": poi.id])
                        }
                    }
                } else {
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                            leave()
                            chrome.go(CheinLink.to("poi-detail"), params: ["id": poi.id])
                        }
                        CheinButton(L03Text.navigate.text(lang)) {
                            leave()
                            chrome.maps(for: poi.name.text(lang), lang: lang)
                        }
                    }
                    L03IconButton(title: L03Text.cast.text(lang), symbol: "camera", kind: .secondary) {
                        leave()
                        chrome.go(CheinLink.to("city-stamp"))
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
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
