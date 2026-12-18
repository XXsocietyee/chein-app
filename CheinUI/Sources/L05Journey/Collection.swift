import SwiftUI
import CheinDesign

// Shared sheet / pop-up infrastructure of lane L05 (used by the album pages, journey-xmas and journey-settle).
// The album pages themselves live in Album*.swift.

enum L05SheetMath {
    static func rubber(_ raw: CGFloat, limit: CGFloat) -> CGFloat {
        L05Feel.resist(raw, range: 0...max(limit, 0))
    }

    static func fade(_ shift: CGFloat, _ travel: CGFloat) -> CGFloat {
        max(0, 1 - max(0, shift) / max(travel, 1))
    }
}

struct L05SheetHost<Content: View>: View {
    var full: Bool
    var token: String
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var presented = false
    @State private var drag: CGFloat = 0
    @State private var dismisses = 0
    @State private var seen = ""
    @State private var large = false
    @State private var expands = 0
    @State private var dismissIn = false
    @State private var dismissGave = false
    @State private var expandIn = false
    @State private var expandGave = false
    @State private var dismissTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let travel = full ? max(geo.size.height - CheinSpace.hit, 1) : geo.size.height * (large ? 0.92 : 0.62)
            let shift = presented ? L05SheetMath.rubber(drag, limit: travel) : travel
            let fade = L05SheetMath.fade(shift, travel)
            ZStack(alignment: .bottom) {
                CheinColor.primaryText.opacity(0.5 * fade)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close(travel) }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                L05SheetPanel(
                    full: full,
                    sunk: false,
                    shift: shift,
                    presented: presented,
                    travel: travel,
                    enabled: true,
                    onDrag: { follow($0, travel) },
                    onRelease: { release($0, $1, travel) },
                    large: large,
                    toggleHeight: { toggleHeight() },
                    content: { content().environment(\.l05DismissSheet, { close(travel) }) }
                )
            }
        }
        .ignoresSafeArea()
        .cheinHaptic(.light, trigger: dismisses)
        .cheinHaptic(.selection, trigger: expands)
        .onAppear { play(token) }
        .onChange(of: token) { _, value in play(value) }
    }

    private func follow(_ raw: CGFloat, _ travel: CGFloat) {
        dismissTask?.cancel()
        let cap = max(travel, 1)
        let dismissing = raw > cap * 0.45
        if dismissing && !dismissIn {
            dismissIn = true
            dismissGave = true
            dismisses += 1
        } else if !dismissing {
            dismissIn = false
        }
        let expandLine = -(CheinSpace.sectionTop + CheinRadius.s - 2)
        let expanding = raw < expandLine && !full && !large
        if expanding && !expandIn {
            expandIn = true
            expandGave = true
            expands += 1
        } else if !expanding {
            expandIn = false
        }
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            presented = true
            drag = raw
        }
    }

    /// Prototype sheet drag: a projected drop past 45 % dismisses; a fling up from the medium detent opens the large
    /// one (92 %, selection haptic); anything else springs back.
    private func release(_ predicted: CGFloat, _ velocity: CGFloat, _ travel: CGFloat) {
        dismissIn = false
        expandIn = false
        if predicted > travel * 0.45 {
            let tick = !dismissGave
            dismissGave = false
            expandGave = false
            close(travel, velocity: velocity, tick: tick)
        } else if predicted < -(CheinSpace.sectionTop + CheinRadius.s - 2), !full, !large {
            let tick = !expandGave
            dismissGave = false
            expandGave = false
            toggleHeight(velocity: velocity, tick: tick)
        } else {
            dismissGave = false
            expandGave = false
            withAnimation(curve(CheinMotion.pop, response: 0.36, damping: 0.78, velocity: velocity)) { drag = 0 }
        }
    }

    private func toggleHeight(velocity: CGFloat = 0, tick: Bool = true) {
        dismissTask?.cancel()
        if tick { expands += 1 }
        withAnimation(curve(CheinMotion.pop, response: 0.36, damping: 0.78, velocity: velocity)) {
            large.toggle()
            drag = 0
        }
    }

    private func curve(_ token: Animation, response: Double, damping: Double, velocity: CGFloat) -> Animation? {
        if reduce { return nil }
        if velocity == 0 { return token }
        return L05Feel.spring(response: response, dampingFraction: damping, velocity: velocity)
    }

    private func play(_ value: String) {
        guard seen != value else { return }
        seen = value
        dismissTask?.cancel()
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            presented = false
            drag = 0
            large = typeSize.isAccessibilitySize
        }
        withAnimation(reduce ? nil : CheinMotion.sheet) { presented = true }
    }

    private func close(_ travel: CGFloat, velocity: CGFloat = 0, tick: Bool = true) {
        dismissTask?.cancel()
        if tick { dismisses += 1 }
        withAnimation(curve(CheinMotion.sheet, response: 0.33, damping: 1, velocity: velocity)) {
            drag = travel
            presented = false
        }
        dismissTask = Task { @MainActor in
            if !reduce {
                try? await Task.sleep(for: .milliseconds(360))
            }
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}

struct L05SheetPanel<Content: View>: View {
    var full: Bool
    var sunk: Bool
    var shift: CGFloat
    var presented: Bool
    var travel: CGFloat
    var enabled: Bool
    var onDrag: (CGFloat) -> Void
    var onRelease: (CGFloat, CGFloat) -> Void
    var large = false
    var toggleHeight: (() -> Void)? = nil
    var hasLeadingClose = false
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        VStack(spacing: 0) {
            grabber
            content()
                .frame(maxWidth: .infinity, maxHeight: full ? .infinity : nil, alignment: .top)
                .overlay(alignment: .top) { headerStrip }
        }
        .frame(maxWidth: .infinity)
        .frame(height: full ? travel : nil, alignment: .top)
        .frame(maxHeight: full ? nil : travel, alignment: .top)
        .background { glass }
        .clipShape(shape)
        .overlay {
            // `.sheet.behind { filter: brightness(.62) }`
            shape.fill(CheinColor.primaryText.opacity(sunk ? 0.38 : 0)).allowsHitTesting(false)
        }
        .padding(.horizontal, full ? 0 : CheinRadius.xs)
        .padding(.bottom, full ? 0 : CheinRadius.xs)
        // `.sheet.behind { transform: translateY(-14px) scale(.95) }`
        .offset(y: sunk ? -(CheinRadius.s + 2) : shift)
        .scaleEffect(sunk ? 0.95 : 1, anchor: .top)
        .animation(reduce ? nil : CheinMotion.sheet, value: sunk)
        .allowsHitTesting(enabled && !sunk)
        .accessibilityHidden(!enabled || sunk)
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            cornerRadii: RectangleCornerRadii(
                topLeading: CheinRadius.sheet,
                bottomLeading: full ? 0 : CheinRadius.sheet,
                bottomTrailing: full ? 0 : CheinRadius.sheet,
                topTrailing: CheinRadius.sheet
            ),
            style: .continuous
        )
    }

    private var glass: some View {
        ZStack {
            CheinColor.ground.opacity(0.66)
            Rectangle().fill(.ultraThinMaterial)
        }
        .opacity(sunk || presented ? 1 : 0)
        .animation(reduce ? nil : CheinMotion.glass, value: presented)
    }

    @ViewBuilder
    private var grabber: some View {
        let handle = Capsule()
            .fill(CheinColor.textPrimary.opacity(0.3))
            .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinRadius.xs / 2)
            .frame(maxWidth: .infinity)
            .frame(height: CheinSpace.hit)
            .contentShape(Rectangle())
        if !full, let toggleHeight {
            let label = large ? CheinCopy(zh: "收起面板", en: "Collapse sheet") : CheinCopy(zh: "展开面板", en: "Expand sheet")
            Button(action: toggleHeight) { handle }
                .buttonStyle(L05PressStyle())
                .simultaneousGesture(pull)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(label.text(lang)))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { toggleHeight() }
        } else {
            handle.gesture(pull).accessibilityHidden(true)
        }
    }

    private var headerStrip: some View {
        HStack(spacing: 0) {
            if hasLeadingClose {
                Color.clear
                    .frame(width: CheinRadius.s + CheinSpace.hit, height: CheinSpace.hit)
                    .allowsHitTesting(false)
            }
            Color.clear
                .frame(height: CheinSpace.hit)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(pull)
            Color.clear
                .frame(width: CheinSpace.hit + (hasLeadingClose ? CheinRadius.s : 0), height: CheinSpace.hit)
                .allowsHitTesting(false)
        }
    }

    private var pull: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in onDrag(value.translation.height) }
            .onEnded { value in onRelease(value.predictedEndTranslation.height, value.velocity.height) }
    }
}

private struct L05PopAsk: ViewModifier {
    @Binding var ask: L05Ask?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    func body(content: Content) -> some View {
        content.overlay {
            if ask != nil {
                ZStack {
                    CheinColor.primaryText.opacity(shown ? 0.72 : 0)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { dismiss() }
                    if let item = ask {
                        L05AskCard(ask: item) { dismiss() }
                            .scaleEffect(shown ? 1 : 1.08)
                            .opacity(shown ? 1 : 0)
                    }
                }
                .onAppear {
                    var tx = Transaction()
                    tx.disablesAnimations = true
                    withTransaction(tx) { shown = false }
                    withAnimation(reduce ? nil : CheinMotion.pop) { shown = true }
                }
            }
        }
    }

    private func dismiss() {
        withAnimation(reduce ? nil : CheinMotion.pop, completionCriteria: .logicallyComplete) {
            shown = false
        } completion: {
            ask = nil
        }
    }
}

extension View {
    func l05PopAsk(_ ask: Binding<L05Ask?>) -> some View {
        modifier(L05PopAsk(ask: ask))
    }
}
