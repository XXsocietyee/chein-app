import SwiftUI

// The motion pattern catalogue (docs/design-ref/DESIGN-MOTION-SPEC.md §6.3; list in docs/parity-g11/motion.md).
// Each pattern exists once, here or in the file named in that list. Pages call these; they do not rebuild them.
// Every pattern has a Reduce Motion version that keeps the end state, the focus and the feedback and drops the
// movement, the loop and the overshoot.

// MARK: - Shared transitions

/// Blur + fade as one animatable pair, for `AnyTransition.modifier(active:identity:)`.
private struct CYBlurFade: ViewModifier {
    let radius: CGFloat
    let opacity: Double
    func body(content: Content) -> some View {
        content.blur(radius: radius).opacity(opacity)
    }
}

extension AnyTransition {
    /// Content cross-switch: the old content leaves upward, the new one arrives from below, both through a short
    /// blur. `distance` 0 is a cross-blur in place (skeleton → content). Reduce Motion: a cross-fade.
    static func cyBlurSwap(distance: CGFloat = CYMotion.Distance.micro, blur: CGFloat = CYMotion.Blur.subtle,
                           reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        let hidden = CYBlurFade(radius: blur, opacity: 0)
        let shown = CYBlurFade(radius: 0, opacity: 1)
        let soft = AnyTransition.modifier(active: hidden, identity: shown)
        if distance == 0 { return soft }
        let arrive = soft.combined(with: .offset(y: distance))
        let leave = soft.combined(with: .offset(y: -distance))
        return .asymmetric(insertion: arrive, removal: leave)
    }

    /// Sideways content cross-switch (a tab or step inside a pop-up): the content arrives from `x` points to the
    /// side through the same short blur as `cyBlurSwap`. Reduce Motion: a fade.
    static func cyBlurSlide(x: CGFloat, blur: CGFloat = CYMotion.Blur.soft, reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        let hidden = CYBlurFade(radius: blur, opacity: 0)
        let shown = CYBlurFade(radius: 0, opacity: 1)
        let soft = AnyTransition.modifier(active: hidden, identity: shown)
        return soft.combined(with: .offset(x: x))
    }

    /// A card that grows out of the thing that opened it (a map pin, a chip). Reduce Motion: a fade.
    static func cyPopOut(from anchor: UnitPoint = .bottom, reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        return AnyTransition.scale(scale: 0.2, anchor: anchor).combined(with: .opacity)
    }

    /// The toast capsule growing out of the Dynamic Island area. Reduce Motion: a fade.
    static func cyIsland(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        let grow = AnyTransition.scale(scale: 0.6, anchor: .top)
        let drop = AnyTransition.offset(y: -CYMotion.Distance.medium)
        return grow.combined(with: drop).combined(with: .opacity)
    }
}

extension View {
    /// The other half of `cyBlurSlide`, for content that stays in the tree while it leaves: `away` moves it `x`
    /// points to the side through the blur and fades it out. Animate the change with a motion token.
    func cyBlurSlideAway(_ away: Bool, x: CGFloat, blur: CGFloat = CYMotion.Blur.soft) -> some View {
        modifier(CYBlurFade(radius: away ? blur : 0, opacity: away ? 0 : 1))
            .offset(x: away ? x : 0)
    }
}

// MARK: - 1. Submit morph (label → spinner → ✓)

/// Where a submit is. `failed` returns to the label after an error shake.
enum CYSubmitPhase: Equatable, Sendable {
    case idle, working, done, failed

    static func becameDone(_ old: CYSubmitPhase, _ new: CYSubmitPhase) -> Bool { old != .done && new == .done }
    static func becameFailed(_ old: CYSubmitPhase, _ new: CYSubmitPhase) -> Bool { old != .failed && new == .failed }
}

/// The primary button changing in place: label → spinner → ✓ and the done label. One element, one continuous
/// change; the width is fixed by the idle label so nothing jumps. A light tap on press, success or error at the
/// end. Reduce Motion: the three states cross-fade.
struct CYSubmitButton: View {
    private let title: LocalizedStringKey
    private let doneTitle: LocalizedStringKey?
    private let phase: CYSubmitPhase
    private let kind: CYButtonVariant
    private let size: CYButtonSize
    private let fullWidth: Bool
    private let action: () -> Void

    @Environment(\.cyThemeLook) private var look
    @QuestifyReduceMotion private var reduceMotion
    @State private var shakes = 0

    init(_ title: LocalizedStringKey, doneTitle: LocalizedStringKey? = nil, phase: CYSubmitPhase,
         kind: CYButtonVariant = .primary, size: CYButtonSize = .l, fullWidth: Bool = true,
         action: @escaping () -> Void) {
        self.title = title
        self.doneTitle = doneTitle
        self.phase = phase
        self.kind = kind
        self.size = size
        self.fullWidth = fullWidth
        self.action = action
    }

    private var isIdle: Bool { phase == .idle || phase == .failed }

    var body: some View {
        Button(action: press) { label }
            .buttonStyle(CYDSButtonStyle(kind: kind, size: size, fullWidth: fullWidth))
            .allowsHitTesting(isIdle)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: phase)
            .cyErrorShake(trigger: shakes)
            .cyFeedback(.success, trigger: phase, where: CYSubmitPhase.becameDone)
            .onChange(of: phase) { (old: CYSubmitPhase, new: CYSubmitPhase) in
                if CYSubmitPhase.becameFailed(old, new) { shakes += 1 }
            }
            .accessibilityAddTraits(phase == .working ? .updatesFrequently : [])
    }

    private func press() {
        guard isIdle else { return }
        CYHaptic.primaryPress()
        action()
    }

    private var spinnerTint: Color {
        CYDSButtonColors(kind: kind, surface: CYDSSurface(look: look)).label
    }

    private var label: some View {
        let swap = AnyTransition.cyBlurSwap(reduceMotion: reduceMotion)
        return ZStack {
            // The idle label stays in the layout in every phase: it fixes the width.
            Text(title).opacity(isIdle ? 1 : 0)
            if phase == .working {
                ProgressView().tint(spinnerTint).transition(swap)
            }
            if phase == .done {
                doneLabel.transition(swap)
            }
        }
    }

    private var doneLabel: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "checkmark")
                .symbolEffect(.bounce, options: .nonRepeating, value: phase == .done && !reduceMotion)
                .accessibilityHidden(true)
            if let doneTitle { Text(doneTitle) }
        }
    }
}

// MARK: - 2. Error shake

private struct CYErrorShake<T: Equatable>: ViewModifier {
    let trigger: T
    @QuestifyReduceMotion private var reduceMotion

    @ViewBuilder func body(content: Content) -> some View {
        if reduceMotion {
            content.cyFeedback(.error, trigger: trigger)
        } else {
            content
                .keyframeAnimator(initialValue: 0.0, trigger: trigger) { view, shift in
                    view.offset(x: CGFloat(shift))
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(8.0, duration: 0.06)
                        CubicKeyframe(-8.0, duration: 0.08)
                        CubicKeyframe(6.0, duration: 0.08)
                        CubicKeyframe(-6.0, duration: 0.08)
                        CubicKeyframe(4.0, duration: 0.07)
                        CubicKeyframe(0.0, duration: 0.07)
                    }
                }
                .cyFeedback(.error, trigger: trigger)
        }
    }
}

extension View {
    /// Wrong answer / rejected input: a horizontal shake of 8 / 6 / 4 pt and the error haptic each time `trigger`
    /// changes. Put the red explanation next to it. Reduce Motion: no movement, the haptic stays.
    func cyErrorShake<T: Equatable>(trigger: T) -> some View {
        modifier(CYErrorShake(trigger: trigger))
    }
}

// MARK: - 3. Success check

/// The success mark: an SF Symbol that bounces once when it appears, with the success haptic.
/// Reduce Motion: the mark appears still; the haptic stays.
struct CYSuccessCheck: View {
    var systemImage: String = "checkmark.circle.fill"
    var tint: Color = CYDS.Tone.success
    @State private var tick = 0
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        Image(systemName: systemImage)
            .foregroundStyle(tint)
            .symbolEffect(.bounce, options: .nonRepeating, value: tick)
            .onAppear(perform: land)
            .accessibilityHidden(true)
    }

    private func land() {
        CYHaptic.success()
        if !reduceMotion { tick += 1 }
    }
}

private struct CYSuccessBounce<T: Equatable>: ViewModifier {
    let trigger: T
    @QuestifyReduceMotion private var reduceMotion

    @ViewBuilder func body(content: Content) -> some View {
        if reduceMotion {
            content.cyFeedback(.success, trigger: trigger)
        } else {
            content
                .symbolEffect(.bounce, options: .nonRepeating, value: trigger)
                .cyFeedback(.success, trigger: trigger)
        }
    }
}

extension View {
    /// A symbol already on screen bounces once and plays the success haptic when `trigger` changes.
    func cySuccessBounce<T: Equatable>(trigger: T) -> some View {
        modifier(CYSuccessBounce(trigger: trigger))
    }
}

// MARK: - 4. Numeric roll (see also `cyNumericRoll` in CYMotion.swift)

private struct CYMilestoneRoll: ViewModifier {
    let value: Double
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content
            .monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText(value: value))
            .animation(CYMotion.token(.celebrate, reduceMotion: reduceMotion), value: value)
            .cyFeedback(.success, trigger: value)
    }
}

extension View {
    /// A number reaching a milestone (a new rank, a full set): the digits roll on `celebrate` with the success
    /// haptic. Ordinary changes use `cyNumericRoll`. Reduce Motion: the digits cross-fade.
    func cyMilestoneRoll(_ value: Double) -> some View {
        modifier(CYMilestoneRoll(value: value))
    }
}

// MARK: - 5. Text state swap

/// A label that changes state in place (发送中 → 已发送): the old text leaves 4 pt up through a 2 pt blur while the
/// new one arrives from 4 pt below. Reduce Motion: a cross-fade.
struct CYTextSwap<Value: Hashable, Label: View>: View {
    let value: Value
    @ViewBuilder var label: (Value) -> Label
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        ZStack {
            label(value)
                .id(value)
                .transition(.cyBlurSwap(reduceMotion: reduceMotion))
        }
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: value)
    }
}

private struct CYTextInterpolate<V: Equatable>: ViewModifier {
    let value: V
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .opacity : .interpolate)
            .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: value)
    }
}

extension View {
    /// One `Text` whose string changes with `value`: the glyphs interpolate instead of snapping.
    func cyTextSwap<V: Equatable>(value: V) -> some View {
        modifier(CYTextInterpolate(value: value))
    }
}

// MARK: - 6. Icon swap

private struct CYIconSwap<V: Equatable>: ViewModifier {
    let value: V
    @QuestifyReduceMotion private var reduceMotion

    @ViewBuilder func body(content: Content) -> some View {
        if reduceMotion {
            content
                .contentTransition(.opacity)
                .animation(CYMotion.token(.snappy, reduceMotion: true), value: value)
        } else {
            content
                .contentTransition(.symbolEffect(.replace))
                .animation(CYMotion.snappy, value: value)
        }
    }
}

extension View {
    /// An SF Symbol that turns into another (play / pause, copy / ✓) when `value` changes.
    /// Reduce Motion: the two symbols cross-fade.
    func cyIconSwap<V: Equatable>(value: V) -> some View {
        modifier(CYIconSwap(value: value))
    }
}

// MARK: - 7. Skeleton → content: `CYContentSwap` in CYMotion.swift (cross-blur of 2 pt on `smooth`)

// MARK: - 8. Shimmer text

private struct CYShimmerBand: View {
    @State private var phase: CGFloat = -0.6

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            LinearGradient(colors: [.clear, .white.opacity(0.7), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: width * 0.6)
                .offset(x: phase * width)
        }
        .onAppear {
            withAnimation(CYMotion.shimmer) { phase = 1 }
        }
    }
}

private struct CYShimmer: ViewModifier {
    let active: Bool
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        let live = active && !reduceMotion
        return content
            .opacity(live ? 0.6 : 1)
            .overlay {
                if live {
                    CYShimmerBand()
                        .mask { content }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}

extension View {
    /// An in-progress label (定位中, 同步中): a light sweeps across the text while `active`, linear and looping,
    /// because the state is live. Reduce Motion: plain text.
    func cyShimmer(active: Bool = true) -> some View {
        modifier(CYShimmer(active: active))
    }
}

// MARK: - 9. Toast from the Dynamic Island: `cyToast` in CYSharedStates.swift (enter slow, exit fast, undo)
// MARK: - 10. Edge glow: `cyEdgeGlow` in CYEdgeGlow.swift

extension View {
    /// The edge glow in the colour of the route's look (the accent of the look; the success tone outside a look).
    func cyEdgeGlow(trigger: Int, look: CYThemeLook?) -> some View {
        let color = look?.colors.a.swiftUIColor ?? CYDS.Tone.success
        return cyEdgeGlow(trigger: trigger, color: color)
    }
}

// MARK: - 11. 3D badge drag-flip

/// A medal or pass the finger turns: it follows the drag around its vertical axis, a highlight moves with the
/// angle, and on release it settles on the nearer side (`morph`, with the snap haptic). Reduce Motion: no turning;
/// a horizontal swipe cross-fades to the other side.
struct CYFlipBadge<Front: View, Back: View>: View {
    var cornerRadius: CGFloat = CYDS.Radius.card
    @ViewBuilder var front: () -> Front
    @ViewBuilder var back: () -> Back

    @State private var resting: Double = 0
    @State private var yaw: Double = 0
    @State private var pitch: Double = 0
    @State private var snaps = 0
    @QuestifyReduceMotion private var reduceMotion

    private static var degreesPerPoint: Double { 0.6 }

    private var showsBack: Bool {
        let turn = abs(yaw).truncatingRemainder(dividingBy: 360)
        return turn > 90 && turn < 270
    }

    var body: some View {
        ZStack {
            front().opacity(showsBack ? 0 : 1)
            back()
                .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(showsBack ? 1 : 0)
        }
        .overlay { sheen }
        .rotation3DEffect(.degrees(reduceMotion ? 0 : yaw), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : pitch), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .contentShape(Rectangle())
        .gesture(drag)
        .cyFeedback(.snap, trigger: snaps)
    }

    @ViewBuilder private var sheen: some View {
        if !reduceMotion {
            let turn = yaw.truncatingRemainder(dividingBy: 180) / 180
            let shift = CGFloat(turn)
            LinearGradient(colors: [.clear, .white.opacity(0.35), .clear],
                           startPoint: UnitPoint(x: shift - 0.3, y: 0),
                           endPoint: UnitPoint(x: shift + 0.7, y: 1))
                .blendMode(.overlay)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard !reduceMotion else { return }
                yaw = resting + Double(value.translation.width) * Self.degreesPerPoint
                let lean = Double(-value.translation.height) * 0.2
                pitch = min(18, max(-18, lean))
            }
            .onEnded { value in
                let projected = resting + Double(value.predictedEndTranslation.width) * Self.degreesPerPoint
                let side = (projected / 180).rounded() * 180
                let changed = side != resting
                withAnimation(CYMotion.token(.morph, reduceMotion: reduceMotion)) {
                    yaw = side
                    pitch = 0
                }
                resting = side
                if changed { snaps += 1 }
            }
    }
}

// MARK: - 12. Spoiler dust

enum CYDust {
    /// A stable pseudo-random number in 0..<1 for a seed.
    static func unit(_ seed: Double) -> Double {
        let value = sin(seed) * 43758.5453
        return value - floor(value)
    }
}

private struct CYDustField: View {
    let animated: Bool
    let color: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animated)) { timeline in
            let time = animated ? timeline.date.timeIntervalSinceReferenceDate : 0
            Canvas { context, size in
                Self.draw(in: &context, size: size, time: time, color: color)
            }
        }
    }

    private static func draw(in context: inout GraphicsContext, size: CGSize, time: Double, color: Color) {
        let area = Double(size.width * size.height)
        let count = min(420, max(24, Int(area / 90)))
        for index in 0..<count {
            let seed = Double(index)
            let speed = 0.15 + CYDust.unit(seed * 3.7) * 0.25
            let drift = time * speed
            let baseX = CYDust.unit(seed * 12.9898) + drift * 0.08
            let unitX = baseX - floor(baseX)
            let unitY = CYDust.unit(seed * 78.233) + sin(drift + seed) * 0.03
            let twinkle = CYDust.unit(seed * 5.1 + floor(drift * 2))
            let alpha = 0.25 + 0.6 * twinkle
            let side = 1 + CYDust.unit(seed * 9.3) * 1.4
            let x = CGFloat(unitX) * size.width
            let y = CGFloat(unitY) * size.height
            let rect = CGRect(x: x, y: y, width: CGFloat(side), height: CGFloat(side))
            context.fill(Path(ellipseIn: rect), with: .color(color.opacity(alpha)))
        }
    }
}

private struct CYSpoiler: ViewModifier {
    @Binding var revealed: Bool
    let hint: LocalizedStringKey
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content
            .blur(radius: revealed ? 0 : CYMotion.Blur.text)
            .opacity(revealed ? 1 : 0)
            .accessibilityHidden(!revealed)
            .overlay {
                if !revealed {
                    cover.transition(leave)
                }
            }
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: revealed)
    }

    private var leave: AnyTransition {
        if reduceMotion { return .opacity }
        return AnyTransition.scale(scale: 1.15).combined(with: .opacity)
    }

    private var cover: some View {
        Button(action: blow) {
            CYDustField(animated: !reduceMotion, color: CYDS.Tone.text)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(hint))
    }

    private func blow() {
        CYHaptic.select()
        revealed = true
    }
}

extension View {
    /// A clue or hint kept from spoiling: the content sits under drifting dust; a tap blows the dust away and the
    /// content sharpens in. `hint` is the VoiceOver label of the cover (for example "显示提示").
    /// Reduce Motion: the dust is still and the swap is a cross-fade.
    func cySpoiler(revealed: Binding<Bool>, hint: LocalizedStringKey) -> some View {
        modifier(CYSpoiler(revealed: revealed, hint: hint))
    }
}

// MARK: - 13. Pin → card pop-out

private struct CYPinPopOut<Item: Identifiable, Card: View>: ViewModifier {
    @Binding var item: Item?
    let anchor: UnitPoint
    let alignment: Alignment
    @ViewBuilder var card: (Item) -> Card
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: alignment) {
                if let item {
                    card(item)
                        .id(item.id)
                        .transition(.cyPopOut(from: anchor, reduceMotion: reduceMotion))
                }
            }
            .animation(animation, value: item?.id)
            .cyFeedback(.select, trigger: item?.id)
    }

    private var animation: Animation {
        let token: CYMotion.Token = item == nil ? .exit : .morph
        return CYMotion.token(token, reduceMotion: reduceMotion)
    }
}

extension View {
    /// The place card growing out of the tapped map pin and shrinking back into it. `anchor` is where the pin
    /// sits relative to the card (`.bottom` when the card opens above its pin). Opens on `morph`, closes on `exit`.
    /// Reduce Motion: the card fades.
    func cyPinPopOut<Item: Identifiable, Card: View>(item: Binding<Item?>, anchor: UnitPoint = .bottom,
                                                      alignment: Alignment = .bottom,
                                                      @ViewBuilder card: @escaping (Item) -> Card) -> some View {
        modifier(CYPinPopOut(item: item, anchor: anchor, alignment: alignment, card: card))
    }
}

// MARK: - 14. Checklist progress ring

/// The station checklist ring: one arc per item with a small gap, filled arcs for the done ones. When an item is
/// completed its arc fills on `smooth` (no overshoot: it reports progress); when all are done the ring closes into
/// a ✓ with the success haptic. Reduce Motion: the arcs cross-fade.
struct CYChecklistRing: View {
    let done: Int
    let total: Int
    var diameter: CGFloat = 36
    var lineWidth: CGFloat = 4
    var tint: Color = CYDS.Tone.success
    @QuestifyReduceMotion private var reduceMotion

    private var count: Int { max(1, total) }
    private var filled: Int { min(count, max(0, done)) }
    private var isComplete: Bool { total > 0 && filled >= count }

    var body: some View {
        ZStack {
            if isComplete {
                Circle().fill(tint)
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                ForEach(0..<count, id: \.self) { index in
                    arc(index)
                }
            }
        }
        .frame(width: diameter, height: diameter)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: filled)
        .cyFeedback(.success, trigger: isComplete, where: CYHapticTransition.turnedOn)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(filled)/\(total)"))
    }

    private func arc(_ index: Int) -> some View {
        let slot = 1.0 / Double(count)
        let gap = count > 1 ? slot * 0.14 : 0
        let start = Double(index) * slot + gap / 2
        let end = Double(index + 1) * slot - gap / 2
        let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        let color = index < filled ? tint : CYDS.Tone.raised
        return Circle()
            .trim(from: CGFloat(start), to: CGFloat(end))
            .stroke(color, style: style)
            .rotationEffect(.degrees(-90))
            .padding(lineWidth / 2)
    }
}

/// A checklist row title that is struck through and dimmed when its item is done.
struct CYChecklistTitle: View {
    let title: Text
    let done: Bool
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        title
            .strikethrough(done)
            .foregroundStyle(done ? CYDS.Tone.text2 : CYDS.Tone.text)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: done)
    }
}

// MARK: - 15. Avatar-group lift

/// An overlapping group of avatars or tiles (the team gathering, connected sources). The `lifted` one rises out of
/// the pile, tilts and comes to the front on `morph`; newcomers arrive one after another on `enter`.
/// Reduce Motion: no rise and no tilt; the lifted one only comes to the front.
struct CYAvatarGroup<Item: Identifiable, Avatar: View>: View {
    let items: [Item]
    var lifted: Item.ID? = nil
    var size: CGFloat = 36
    var overlap: CGFloat = 12
    @ViewBuilder var avatar: (Item) -> Avatar
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        HStack(spacing: -overlap) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                tile(item, index: index)
            }
        }
        .animation(CYMotion.token(.morph, reduceMotion: reduceMotion), value: lifted)
        .animation(CYMotion.token(.enter, reduceMotion: reduceMotion), value: items.count)
    }

    private func tile(_ item: Item, index: Int) -> some View {
        let isUp = item.id == lifted
        let moves = isUp && !reduceMotion
        let lean: Double = index.isMultiple(of: 2) ? -6 : 6
        return avatar(item)
            .frame(width: size, height: size)
            .scaleEffect(moves ? 1.08 : 1)
            .rotationEffect(.degrees(moves ? lean : 0))
            .offset(y: moves ? -CYMotion.Distance.medium : 0)
            .zIndex(isUp ? 1 : 0)
            .transition(.cyEnter(distance: CYMotion.Distance.base, reduceMotion: reduceMotion))
    }
}

// MARK: - 16. Route progress (mini-program `cy-route-progress`)

/// The route progress line: it fills once, the first time it is 35% on screen, and each stop's dot pops as the fill
/// reaches it (MP `pages/topic/components/cy/route-progress`: 2.2 s, ease-out, one pass, never loops). The fill only
/// ever runs to the real `done / total`. No chest and no confetti here.
/// Reduce Motion: the line is at its value and the dots are lit, with no movement.
struct CYRouteProgress: View {
    let done: Int
    let total: Int
    /// MP `tone`: city orienteering is orange, free exploration green.
    var free = false

    /// MP `DUR`.
    static let duration: Double = 2.2
    /// MP `thresholds: [0.35]`.
    static let visibleShare: CGFloat = 0.35

    @QuestifyReduceMotion private var reduceMotion
    @State private var played = false

    private var target: CGFloat { CYRouteProgress.target(done: done, total: total) }

    /// The real share done, 0...1; an unknown or empty total is 0, never a made-up value.
    static func target(done: Int, total: Int) -> CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(min(max(done, 0), total)) / CGFloat(total)
    }

    /// The dots the fill has reached: stop `k` sits at `k / total`, and the last stop has no dot (MP `lit`).
    static func litCount(fill: CGFloat, total: Int) -> Int {
        guard total > 1 else { return 0 }
        return min(total - 1, max(0, Int((fill * CGFloat(total) + 0.0001).rounded(.down))))
    }

    var body: some View {
        CYRouteProgressTrack(fill: played || reduceMotion ? target : 0, total: total, deep: played || reduceMotion,
                             free: free, still: reduceMotion)
            .frame(height: 28)
            .background {
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .scrollView)
                    let viewport = proxy.bounds(of: .scrollView)?.height ?? 800
                    let shown = min(frame.maxY, viewport) - max(frame.minY, 0)
                    let visible = frame.height > 0 && shown / frame.height >= Self.visibleShare
                    Color.clear
                        .onAppear { if visible { play() } }
                        .onChange(of: visible) { _, now in if now { play() } }
                }
            }
            .accessibilityHidden(true)
    }

    private func play() {
        guard !played else { return }
        if reduceMotion { played = true } else { withAnimation(CYMotion.settle(Self.duration)) { played = true } }
    }
}

/// The drawn line. `fill` is animatable, so the dots light exactly when the moving fill passes them, whatever the curve.
private struct CYRouteProgressTrack: View, Animatable {
    var fill: CGFloat
    let total: Int
    /// The fill colour runs from light to deep during the pass (MP `.is-run`).
    let deep: Bool
    let free: Bool
    let still: Bool

    var animatableData: CGFloat {
        get { fill }
        set { fill = newValue }
    }

    private static let dot: CGFloat = 20
    private static let rail: CGFloat = 6

    // MP v13: city orange #FFE1C2 → #A8360A, free-exploration green #D9FBE3 → #0F6B39.
    private var light: Color {
        free ? Color(red: 0.851, green: 0.984, blue: 0.890) : Color(red: 1.0, green: 0.882, blue: 0.761)
    }
    private var strong: Color {
        free ? Color(red: 0.059, green: 0.420, blue: 0.224) : Color(red: 0.659, green: 0.212, blue: 0.039)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let lit = CYRouteProgress.litCount(fill: fill, total: total)
            // Dots only while they have room; a long route keeps the line alone.
            let showsDots = total > 1 && width / CGFloat(total) >= Self.dot + 4
            ZStack(alignment: .leading) {
                Capsule().fill(CYDS.Tone.raised).frame(height: Self.rail)
                Capsule()
                    .fill(deep ? strong : light)
                    .overlay {
                        LinearGradient(colors: [Color.white.opacity(0.5), Color.white.opacity(0)], startPoint: .leading, endPoint: .trailing)
                            .clipShape(Capsule())
                    }
                    .frame(width: max(0, width * min(max(fill, 0), 1)), height: Self.rail)
                    .shadow(color: strong.opacity(deep ? 0.6 : 0), radius: 6)
                if showsDots {
                    ForEach(1..<total, id: \.self) { stop in
                        CYRouteProgressDot(lit: stop <= lit, color: strong, still: still)
                            .frame(width: Self.dot, height: Self.dot)
                            .offset(x: width * CGFloat(stop) / CGFloat(total) - Self.dot / 2)
                    }
                }
            }
            .frame(width: width, height: proxy.size.height, alignment: .leading)
        }
    }
}

/// One stop on the line: a quiet ring, and a lit disc that pops in over it once (MP `rp-pop`, from 0.6 with one
/// overshoot), on the celebrate spring.
private struct CYRouteProgressDot: View {
    let lit: Bool
    let color: Color
    let still: Bool

    var body: some View {
        ZStack {
            Circle().fill(CYDS.Tone.card)
            Circle().strokeBorder(CYDS.Tone.raised, lineWidth: 2)
            Circle()
                .fill(color)
                .overlay { CYRouteProgressCheck().stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)) }
                .shadow(color: color.opacity(lit ? 0.7 : 0), radius: 7)
                .scaleEffect(lit || still ? 1 : 0.6)
                .opacity(lit ? 1 : 0)
                .animation(still ? nil : CYMotion.celebrate, value: lit)
        }
    }
}

/// The tick inside a lit dot.
private struct CYRouteProgressCheck: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.30, y: rect.minY + rect.height * 0.52))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.44, y: rect.minY + rect.height * 0.66))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.70, y: rect.minY + rect.height * 0.36))
        return path
    }
}
