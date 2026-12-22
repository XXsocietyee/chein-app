import CheinRoute
import SwiftUI
import CheinDesign

// u3 · search-area (搜这一片), a state of search-map. handoff/u3b/search-area.md, drawing u3b/search-area.html.
// The white 42 pt button under the search field, and the modifier that hangs it on L02SearchMap (one line, see the PR).

enum U3SearchAreaCopy {
    static let title = CheinCopy(zh: "搜这一片", en: "Search this area")
    static let ready = CheinCopy(zh: "可以搜这一片", en: "You can search this area")
    static let nothing = CheinCopy(zh: "这一片还没有", en: "Nothing here yet")
}

enum U3SearchAreaCapability {
    /// The live read (`L02LiveSearchQuery`) has no centre or radius yet, so a live page would search the chosen area and
    /// not the visible one. Until it has, neither this button nor the older pill shows there.
    static var visibleArea: Bool { CheinData.samplesAllowed }
}

enum U3SearchAreaMetric {
    /// Drawing `.b-here`: 42 pt tall, 20 pt sides, 7 pt gap, 17 pt icon.
    static let height: CGFloat = CheinHit.minimum - 2
    static let side: CGFloat = CheinRadius.xs + CheinRadius.s
    static let gap: CGFloat = CheinRadius.xs - 1
    /// Top of the button below the safe area: the search row (6 + 46 pt) and a 24 pt gap.
    static let top: CGFloat = (CheinRadius.xs - 2) + (CheinHit.minimum + 2) + CheinSpace.titleToContent
}

struct U3SearchAreaButton: View {
    let loading: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turn = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: U3SearchAreaMetric.gap) {
                Image(systemName: "magnifyingglass")
                    .rotationEffect(.degrees(loading && !reduceMotion && turn ? 360 : 0))
                    .opacity(loading && reduceMotion ? 0.4 : 1)
                    .accessibilityHidden(true)
                Text(U3SearchAreaCopy.title.l02(lang))
                    .lineLimit(1)
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.primaryText)
            .padding(.horizontal, U3SearchAreaMetric.side)
            .frame(minHeight: U3SearchAreaMetric.height)
            .background(CheinColor.primaryFill, in: Capsule())
            .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinRadius.s, y: CheinRadius.xs)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .accessibilityLabel(Text(U3SearchAreaCopy.title.l02(lang)))
        .accessibilityAddTraits(loading ? [.isButton, .updatesFrequently] : .isButton)
        .onChange(of: loading) { _, now in spin(now) }
        .onAppear { spin(loading) }
    }

    /// The icon turns while the area loads (handoff: "the icon turns while loading"); Reduce Motion dims it instead.
    private func spin(_ on: Bool) {
        guard on, !reduceMotion else {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) { turn = false }
            return
        }
        withAnimation(.linear(duration: 0.7).repeatForever(autoreverses: false)) { turn = true }
    }
}

/// Hangs 搜这一片 on search-map. The drawn map stops at a pan limit, so the finger's real travel counts as the
/// camera move; `pan` returning to zero without a drag (回到我的位置, a page reload) counts as moving too.
struct U3SearchAreaModifier: ViewModifier {
    let pan: CGSize
    /// False while the first results load.
    let ready: Bool
    /// The older 搜索这片区域 pill of the page: kept off, this button replaces it.
    @Binding var legacyButton: Bool
    let search: @MainActor () async -> U3SearchAreaOutcome

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model = U3SearchAreaModel()
    @State private var size: CGSize = .zero
    /// The camera centre in points; the drawn map's own pan is clamped, this is not.
    @State private var center: CGPoint = .zero
    @State private var dragStart: CGPoint?
    /// The finger moves the map, not a card list or the filter: the page's own `pan` changed during this drag.
    @State private var dragsMap = false
    @State private var clock = Date.timeIntervalSinceReferenceDate
    @State private var taps = 0

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(drag)
            .overlay(alignment: .top) {
                if model.showsButton(at: clock) {
                    U3SearchAreaButton(loading: model.isSearching, action: tap)
                        .padding(.top, U3SearchAreaMetric.top)
                        .transition(reduceMotion ? .opacity : .offset(y: -14).combined(with: .scale(scale: 0.9)).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : CheinMotion.pop, value: model.showsButton(at: clock))
            .cheinHaptic(.light, trigger: taps)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .onChange(of: ready) { _, on in if on { firstLoad() } }
            .onAppear { if ready { firstLoad() } }
            .onChange(of: legacyButton) { _, on in if on { legacyButton = false } }
            .onChange(of: pan) { _, now in
                if dragStart != nil {
                    dragsMap = true
                    return
                }
                guard !model.isSearching, now == .zero else { return }
                center = .zero
                report(moving: false)
            }
            .task(id: model.nextChange(after: clock)) { await wait() }
    }

    private var viewport: U3SearchAreaViewport? {
        U3SearchAreaViewport(x: center.x, y: center.y, width: max(size.width, 1), height: max(size.height, 1))
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs)
            .onChanged { value in
                let start = dragStart ?? center
                if dragStart == nil {
                    dragStart = center
                    dragsMap = false
                }
                guard dragsMap else { return }
                center = CGPoint(x: start.x - value.translation.width, y: start.y - value.translation.height)
                report(moving: true)
            }
            .onEnded { value in
                let start = dragStart ?? center
                dragStart = nil
                guard dragsMap else { return }
                dragsMap = false
                center = CGPoint(x: start.x - value.translation.width, y: start.y - value.translation.height)
                report(moving: false)
            }
    }

    private func now() -> TimeInterval { Date.timeIntervalSinceReferenceDate }

    private func firstLoad() {
        guard let viewport else { return }
        model.firstLoadFinished(viewport)
    }

    private func report(moving: Bool) {
        guard U3SearchAreaCapability.visibleArea, let viewport else { return }
        let t = now()
        model.camera(viewport, moving: moving, now: t)
        clock = t
    }

    /// Wakes the view when the 0.3 s settle or the 2 s empty notice ends.
    private func wait() async {
        guard let next = model.nextChange(after: clock) else { return }
        let delay = max(0, next - now())
        try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        guard !Task.isCancelled else { return }
        clock = now()
        if model.takeAnnouncement(at: clock) { U3SearchAreaSpeak.say(U3SearchAreaCopy.ready.l02(lang)) }
    }

    private func tap() {
        guard model.tap(at: now()) != nil else { return }
        taps += 1
        Task { @MainActor in
            let outcome = await search()
            let t = now()
            model.finish(outcome, at: t)
            clock = t
            if outcome == .empty { U3SearchAreaSpeak.say(U3SearchAreaCopy.nothing.l02(lang)) }
        }
    }
}

@MainActor
enum U3SearchAreaSpeak {
    static func say(_ text: String) {
        #if os(iOS)
        guard UIAccessibility.isVoiceOverRunning else { return }
        UIAccessibility.post(notification: .announcement, argument: text)
        #endif
    }
}

extension View {
    /// search-map hook: `.u3SearchArea(pan:ready:legacyButton:search:)`.
    func u3SearchArea(
        pan: CGSize,
        ready: Bool,
        legacyButton: Binding<Bool>,
        search: @escaping @MainActor () async -> U3SearchAreaOutcome
    ) -> some View {
        modifier(U3SearchAreaModifier(pan: pan, ready: ready, legacyButton: legacyButton, search: search))
    }
}

#if DEBUG
private struct U3SearchAreaButtonPreview: View {
    let loading: Bool
    var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            U3SearchAreaButton(loading: loading) {}
                .padding(.top, U3SearchAreaMetric.top)
        }
    }
}

#Preview("moved") { U3SearchAreaButtonPreview(loading: false) }
#Preview("searching-area") { U3SearchAreaButtonPreview(loading: true) }
#Preview("area-empty") {
    ZStack(alignment: .bottom) {
        U3SearchAreaButtonPreview(loading: false)
        Text(U3SearchAreaCopy.nothing.zh)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side + 4)
            .frame(minHeight: CheinSpace.cta - 4)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.bottom, CheinSpace.side)
    }
}
#Preview("search-map · 搜这一片") { L02DiscoverScreen(pageID: "search-map") }
#endif
