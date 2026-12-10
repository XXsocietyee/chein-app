import SwiftUI

/// Copy for String-typed design-system defaults and model labels, which have no view locale:
/// it follows the in-app language choice (`AppLanguageRuntime`), falling back to the system.
func cyDSDefaultCopy(_ key: StaticString, _ english: String.LocalizationValue) -> String {
    String(localized: LocalizedStringResource(key, defaultValue: english, locale: AppLanguageRuntime.active?.locale ?? .current))
}

// G11 design system: segmented control and the row / toast names.
// Chips are `CYChip` (CYChipRow.swift); tabs with an indicator are `CYTabs`.

/// G11 name of the list row: label / value with chevron, optional leading icon and meta line.
typealias CYRow<Leading: View> = CYListRow<Leading>

/// G11 name of the toast pill. Present it with `.cyToast(message:)`; `undoTitle:` + `onUndo:` is `toast.undo`.
public typealias CYToast = CYToastPill

/// One option of a `CYSegmented`.
struct CYSegment<ID: Hashable>: Identifiable {
    let id: ID
    let title: LocalizedStringKey?
    let verbatim: String?

    init(_ id: ID, _ title: LocalizedStringKey) {
        self.id = id
        self.title = title
        self.verbatim = nil
    }

    init(_ id: ID, verbatim: String) {
        self.id = id
        self.title = nil
        self.verbatim = verbatim
    }
}

// MARK: - Travelling selection indicator (cloud-1205 wallet-springs)

/// The two edges of a selection indicator, in the caller's coordinate space.
struct CYSpanEdges: Equatable {
    var lower: CGFloat
    var upper: CGFloat
}

/// Frames of the options a travelling indicator can sit under, by option index.
struct CYSpanFramesKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// A selection indicator that travels between options on two springs (motion-components prototype §4): the edge in
/// front moves on the standard spring and the edge behind on the soft spring, so it stretches in transit and closes
/// up on arrival. Interruptible: a new selection starts both edges from where they are, at their velocity.
/// Reduce Motion: the indicator jumps and fades in. `content(lower, upper)` draws it between the two edges.
struct CYTravellingSpan<Content: View>: View {
    let edges: CYSpanEdges
    @ViewBuilder let content: (CGFloat, CGFloat) -> Content

    @State private var lowerRun: CYSpringRun?
    @State private var upperRun: CYSpringRun?
    @State private var runID = 0
    @State private var fade: Double = 1
    @QuestifyReduceMotion private var reduceMotion

    private static var epsilon: Double { 0.05 }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: lowerRun == nil && upperRun == nil)) { context in
            let lower = lowerRun.map { CGFloat($0.value(at: context.date)) } ?? edges.lower
            let upper = upperRun.map { CGFloat($0.value(at: context.date)) } ?? edges.upper
            content(lower, max(upper, lower))
        }
        .opacity(fade)
        .onChange(of: edges) { old, new in move(from: old, to: new) }
        .task(id: runID) { await finishWhenSettled() }
    }

    private func move(from old: CYSpanEdges, to new: CYSpanEdges) {
        // First measurement, or Reduce Motion: no travel.
        guard old.upper > old.lower, !reduceMotion else {
            lowerRun = nil
            upperRun = nil
            if reduceMotion && old != new {
                fade = 0
                withAnimation(CYMotion.Token.exit.reduced) { fade = 1 }
            }
            return
        }
        let now = Date()
        let lower = lowerRun ?? .rest(Double(old.lower))
        let upper = upperRun ?? .rest(Double(old.upper))
        // Moving towards the upper end: the upper edge leads.
        let forward = Double(new.lower) > lower.value(at: now)
        lowerRun = lower.retargeted(to: Double(new.lower), strength: forward ? .soft : .standard, at: now)
        upperRun = upper.retargeted(to: Double(new.upper), strength: forward ? .standard : .soft, at: now)
        runID += 1
    }

    private func finishWhenSettled() async {
        guard let lower = lowerRun, let upper = upperRun else { return }
        let id = runID
        let remaining = max(lower.settleTime(epsilon: Self.epsilon), upper.settleTime(epsilon: Self.epsilon))
            - Date().timeIntervalSince(lower.start)
        if remaining > 0 { try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
        guard !Task.isCancelled, id == runID else { return }
        lowerRun = nil
        upperRun = nil
    }
}

/// Segmented control: equal-width options in one raised track, the selected one on the accent fill.
/// The track is 44 pt tall; inside theme play it takes the look's radius, cut and colours. The fill travels between
/// options on the two-spring indicator.
struct CYSegmented<ID: Hashable>: View {
    private let segments: [CYSegment<ID>]
    @Binding private var selection: ID

    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ segments: [CYSegment<ID>], selection: Binding<ID>) {
        self.segments = segments
        self._selection = selection
    }

    var body: some View {
        let surface = CYDSSurface(look: look)
        let shape = surface.controlShape
        let selectedIndex = CGFloat(segments.firstIndex(where: { $0.id == selection }) ?? 0)
        return HStack(spacing: 0) {
            ForEach(segments) { segment in
                cell(segment, surface: surface)
            }
        }
        .background {
            GeometryReader { proxy in
                let cellWidth = proxy.size.width / CGFloat(max(segments.count, 1))
                CYTravellingSpan(edges: CYSpanEdges(lower: selectedIndex * cellWidth, upper: (selectedIndex + 1) * cellWidth)) { lower, upper in
                    shape.fill(surface.accent)
                        .frame(width: upper - lower, height: proxy.size.height)
                        .offset(x: lower)
                }
            }
        }
        .padding(CYDS.Space.x1)
        .frame(minHeight: CYDS.Size.control)
        .background(surface.raised, in: shape)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func cell(_ segment: CYSegment<ID>, surface: CYDSSurface) -> some View {
        let isOn = segment.id == selection
        let shape = surface.controlShape
        return Button {
            selection = segment.id
        } label: {
            title(segment)
                .cyText(.label, weight: .semibold)
                .multilineTextAlignment(.center)
                .foregroundStyle(isOn ? surface.onAccent : surface.text2)
                .padding(.horizontal, CYDS.Space.x2)
                .frame(maxWidth: .infinity)
                .frame(minHeight: CYDS.Size.control - CYDS.Space.x2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder
    private func title(_ segment: CYSegment<ID>) -> some View {
        if let verbatim = segment.verbatim {
            Text(verbatim: verbatim)
        } else if let key = segment.title {
            Text(key)
        }
    }
}

// MARK: - Design System v2: 3-Tier Tab Architecture & Revolut Zero-Gravity Action Rail

/// One tab item for `CYFloatingGlassTabBar` (Tier 1) or `CYTextTabBar` (Tier 2).
struct CYTabBarItem<ID: Hashable>: Identifiable {
    let id: ID
    let title: LocalizedStringKey?
    let verbatim: String?
    let systemImage: String?

    init(_ id: ID, _ title: LocalizedStringKey, systemImage: String? = nil) {
        self.id = id
        self.title = title
        self.verbatim = nil
        self.systemImage = systemImage
    }

    init(_ id: ID, verbatim: String, systemImage: String? = nil) {
        self.id = id
        self.title = nil
        self.verbatim = verbatim
        self.systemImage = systemImage
    }
}

/// Tier 1 — Apple Games / Moonly iOS 26 tall native Liquid Glass floating bottom tab bar (60 pt, compacts to 46 pt on scroll).
/// Supports iOS 26 `GlassEffectContainer` + `.glassEffect(.regular.interactive(), in: Capsule())` + `.glassEffectID` fluid morphing,
/// scroll-driven minimize/expand (`isMinimized`), and finger-scrubbing `DragGesture` across tab items with haptic feedback.
struct CYFloatingGlassTabBar<ID: Hashable>: View {
    private let items: [CYTabBarItem<ID>]
    @Binding private var selection: ID
    private let isMinimized: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Namespace private var glassThumb
    @State private var barWidth: CGFloat = 0
    @State private var isPressed = false

    init(_ items: [CYTabBarItem<ID>], selection: Binding<ID>, isMinimized: Bool = false) {
        self.items = items
        self._selection = selection
        self.isMinimized = isMinimized
    }

    private var barHeight: CGFloat { isMinimized ? 44 : 60 }
    private var itemHeight: CGFloat { isMinimized ? 36 : 52 }
    private var outerHorizontalPadding: CGFloat {
        isMinimized ? (CYDS.Space.x8 + CYDS.Space.x4) : CYDS.Space.pageX
    }
    private var outerBottomPadding: CGFloat { isMinimized ? CYDS.Space.x1 : CYDS.Space.x2 }
    private var rowSpacing: CGFloat { isMinimized ? 2 : CYDS.Space.x1 }
    private var pressScale: CGFloat { (isPressed && !reduceMotion) ? 0.96 : 1.0 }

    var body: some View {
        glassContainer {
            barRow
                .padding(CYDS.Space.x1)
                .frame(height: barHeight)
                .modifier(CYFloatingGlassBarSurface(reduceTransparency: reduceTransparency))
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { barWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, width in barWidth = width }
            }
        }
        .scaleEffect(pressScale)
        .simultaneousGesture(scrubGesture)
        .padding(.horizontal, outerHorizontalPadding)
        .padding(.bottom, outerBottomPadding)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: selection)
        .animation(reduceMotion ? nil : CYFluidSpring.bubble, value: isMinimized)
        .animation(reduceMotion ? nil : CYMotion.press, value: isPressed)
        .sensoryFeedback(.selection, trigger: selection)
    }

    @ViewBuilder
    private func glassContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), !reduceTransparency {
            GlassEffectContainer(spacing: CYDS.Space.x2) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }

    private var barRow: some View {
        HStack(spacing: rowSpacing) {
            ForEach(items) { item in
                tabCell(item)
            }
        }
    }

    private func tabCell(_ item: CYTabBarItem<ID>) -> some View {
        let isSelected = item.id == selection
        let showsLabel = !isMinimized || item.systemImage == nil
        return Button {
            selection = item.id
        } label: {
            VStack(spacing: isMinimized ? 0 : 3) {
                if let systemImage = item.systemImage {
                    Image(systemName: systemImage)
                        .cyText(.cardTitle, weight: isSelected ? .semibold : .regular)
                        .accessibilityHidden(true)
                }
                if showsLabel {
                    labelText(item)
                        .cyText(.caption, weight: isSelected ? .semibold : .medium)
                        .lineLimit(1)
                        .transition(.opacity.combined(with: .scale(scale: 0.88, anchor: .top)))
                }
            }
            .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
            .padding(.horizontal, isMinimized ? CYDS.Space.x1 : CYDS.Space.x2)
            .frame(maxWidth: .infinity)
            .frame(height: itemHeight)
            .background {
                if isSelected {
                    selectedIndicator
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var selectedIndicator: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), !reduceTransparency {
            Capsule()
                .fill(CYDS.Tone.text.opacity(0.18))
                .glassEffect(.regular.interactive(), in: Capsule())
                .glassEffectID("glassTabThumb", in: glassThumb)
                .matchedGeometryEffect(id: "glassTabThumb", in: glassThumb)
        } else {
            Capsule()
                .fill(CYDS.Tone.text.opacity(0.18))
                .matchedGeometryEffect(id: "glassTabThumb", in: glassThumb)
        }
        #else
        Capsule()
            .fill(CYDS.Tone.text.opacity(0.18))
            .matchedGeometryEffect(id: "glassTabThumb", in: glassThumb)
        #endif
    }

    private var scrubGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isPressed { isPressed = true }
                guard barWidth > 0, !items.isEmpty else { return }
                let fraction = min(max(value.location.x / barWidth, 0), 0.9999)
                let index = Int(fraction * CGFloat(items.count))
                if items.indices.contains(index) {
                    let target = items[index].id
                    if target != selection {
                        selection = target
                    }
                }
            }
            .onEnded { _ in
                isPressed = false
            }
    }

    @ViewBuilder
    private func labelText(_ item: CYTabBarItem<ID>) -> some View {
        if let verbatim = item.verbatim {
            Text(verbatim: verbatim)
        } else if let key = item.title {
            Text(key)
        }
    }
}

private struct CYFloatingGlassBarSurface: ViewModifier {
    let reduceTransparency: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(CYDS.Tone.raised, in: Capsule())
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                content.glassEffect(.regular.interactive(), in: Capsule())
            } else {
                content.background(.ultraThinMaterial, in: Capsule())
            }
            #else
            content.background(.ultraThinMaterial, in: Capsule())
            #endif
        }
    }
}

/// Tier 2 — Bare text-only tab bar with zero glass/capsule chrome.
/// Selected tab is pure white semibold with a crisp 2 pt white underline; unselected is muted text.
/// Used for Template Detail (详情 / 能力), Topic Preview, and Club Detail (帖文 / 活动 / 概览).
struct CYTextTabBar<ID: Hashable>: View {
    private let items: [CYTabBarItem<ID>]
    @Binding private var selection: ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where each label's underline sits; the one underline travels between them on the two-spring indicator.
    @State private var underlineFrames: [Int: CGRect] = [:]
    private static var space: String { "cy.textTabBar" }

    init(_ items: [CYTabBarItem<ID>], selection: Binding<ID>) {
        self.items = items
        self._selection = selection
    }

    var body: some View {
        HStack(spacing: items.count >= 4 ? CYDS.Space.x4 : CYDS.Space.x5) {
            ForEach(items) { item in
                let isSelected = item.id == selection
                let index = items.firstIndex(where: { $0.id == item.id }) ?? 0
                Button {
                    selection = item.id
                } label: {
                    VStack(spacing: CYDS.Space.x1) {
                        labelText(item)
                            .cyText(.bodyMedium, weight: isSelected ? .semibold : .regular)
                            .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text3)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Color.clear
                            .frame(height: 2)
                            .background(GeometryReader { proxy in
                                Color.clear.preference(key: CYSpanFramesKey.self,
                                                       value: [index: proxy.frame(in: .named(Self.space))])
                            })
                    }
                    .padding(.vertical, CYDS.Space.x2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .background(alignment: .topLeading) {
            if let frame = underlineFrames[items.firstIndex(where: { $0.id == selection }) ?? 0] {
                CYTravellingSpan(edges: CYSpanEdges(lower: frame.minX, upper: frame.maxX)) { lower, upper in
                    Capsule()
                        .fill(CYDS.Tone.text)
                        .frame(width: upper - lower, height: 2)
                        .offset(x: lower, y: frame.minY)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .coordinateSpace(name: Self.space)
        .onPreferenceChange(CYSpanFramesKey.self) { underlineFrames = $0 }
        .animation(reduceMotion ? nil : CYMotion.snappy, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }

    @ViewBuilder
    private func labelText(_ item: CYTabBarItem<ID>) -> some View {
        if let verbatim = item.verbatim {
            Text(verbatim: verbatim)
        } else if let key = item.title {
            Text(key)
        }
    }
}

/// C8 — Revolut Business zero-gravity circular quick-action button floating directly on the dark canvas (no outer grey box).
struct CYQuickActionItem: Identifiable {
    let id: String
    let title: LocalizedStringKey
    let systemImage: String
    let accessibilityID: String?
    let action: () -> Void

    init(id: String, title: LocalizedStringKey, systemImage: String, accessibilityID: String? = nil, action: @escaping () -> Void) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.accessibilityID = accessibilityID
        self.action = action
    }
}

struct CYQuickActionRail: View {
    let items: [CYQuickActionItem]
    @State private var tapTick = 0

    var body: some View {
        HStack(spacing: CYDS.Space.x4) {
            ForEach(items) { item in
                Button {
                    tapTick += 1
                    item.action()
                } label: {
                    VStack(spacing: CYDS.Space.x2) {
                        Image(systemName: item.systemImage)
                            .cyText(.sectionTitle, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(width: 52, height: 52)
                            .background(CYDS.Tone.card, in: Circle())
                            .accessibilityHidden(true)
                        Text(item.title)
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CYListRowButtonStyle())
                .modifier(OptionalAccessibilityID(id: item.accessibilityID))
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }
}

private struct OptionalAccessibilityID: ViewModifier {
    let id: String?
    func body(content: Content) -> some View {
        if let id { content.accessibilityIdentifier(id) } else { content }
    }
}

// MARK: - Revolut iOS 26 Form Field & Compact Info Sheet

/// Revolut-style 4-state dark rounded input capsule (`IMG_1694/1696/1701/1710`):
/// 1. Unfocused empty: `CYDS.Tone.card` (`#1C1C1E`)
/// 2. Focused active: `CYDS.Tone.fieldFocused` (`#3A3A3C`), floating top-left inline label, trailing circular `×` clear button
/// 3. Filled unfocused: `CYDS.Tone.card` (`#1C1C1E`) + bottom-right `N/max` character counter
/// 4. Error state: `CYDS.Tone.fieldError` (`#451412`) + trailing red-tinted `×` + bottom-left `ⓘ <errorMessage>`
struct CYRevolutField: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var helper: String? = nil
    var errorMessage: String? = nil
    var maxLength: Int? = nil
    var helperText: String? = nil
    var keyboard: UIKeyboardType = .default

    @FocusState private var isFocused: Bool
    @State private var clearTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasError: Bool {
        if let errorMessage, !errorMessage.isEmpty { return true }
        if let maxLength, text.count > maxLength { return true }
        return false
    }

    private var resolvedHelper: String? {
        if let helper, !helper.isEmpty { return helper }
        if let helperText, !helperText.isEmpty { return helperText }
        return nil
    }

    private var showsFloatingLabel: Bool {
        isFocused || !text.isEmpty
    }

    private var showsClearButton: Bool {
        (isFocused || hasError) && !text.isEmpty
    }

    private var fieldFill: Color {
        if hasError { return CYDS.Tone.fieldError }
        return isFocused ? CYDS.Tone.fieldFocused : CYDS.Tone.card
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(spacing: CYDS.Space.x2) {
                VStack(alignment: .leading, spacing: 2) {
                    if showsFloatingLabel {
                        Text(verbatim: label)
                            .cyText(.caption)
                            .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text2)
                            .transition(.opacity)
                    }
                    TextField(
                        "",
                        text: $text,
                        prompt: Text(verbatim: showsFloatingLabel ? placeholder : label)
                            .foregroundStyle(CYDS.Tone.text3)
                    )
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .keyboardType(keyboard)
                    .focused($isFocused)
                }
                if showsClearButton {
                    Button {
                        clearTick += 1
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .cyText(.body)
                            .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text3)
                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("action.close"))
                }
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .frame(minHeight: 58)
            .background(fieldFill, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .animation(reduceMotion ? nil : CYMotion.snappy, value: isFocused)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: hasError)
            .sensoryFeedback(.selection, trigger: clearTick)

            footerRow
        }
    }

    private var footerRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            if let errorMessage, !errorMessage.isEmpty {
                Label {
                    Text(verbatim: errorMessage)
                } icon: {
                    Image(systemName: "info.circle")
                        .accessibilityHidden(true)
                }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.danger)
            } else if let resolvedHelper {
                Text(verbatim: resolvedHelper)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            Spacer(minLength: 0)
            if let maxLength {
                Text(verbatim: "\(text.count)/\(maxLength)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(text.count > maxLength ? CYDS.Tone.danger : CYDS.Tone.text3)
            }
        }
        .padding(.horizontal, CYDS.Space.x1)
    }
}

/// Revolut iOS 26 compact bottom info sheet (`IMG_1711`):
/// Centered bold title + concise body + single 52pt solid white pill CTA (`Got it` / `知道了`).
struct CYRevolutInfoSheet: View {
    let title: String
    let message: String
    let confirmTitle: String
    let onConfirm: () -> Void

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            Text(verbatim: title)
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: message)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onConfirm) {
                Text(verbatim: confirmTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true))
            .padding(.top, CYDS.Space.x2)
        }
        .padding(.horizontal, CYDS.Space.x5)
        .padding(.top, CYDS.Space.x5)
        .padding(.bottom, CYDS.Space.x6)
        .presentationDetents([.height(250), .medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(CYDS.Tone.card)
    }
}

/// Revolut-style multi-line 4-state text area:
/// empty dark (`#1C1C1E`) → focused bright (`#3A3A3C`) + floating label + clear `×` → deep-red error (`#451412`) + `ⓘ` + char count.
struct CYRevolutTextArea: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var helper: String? = nil
    var errorMessage: String? = nil
    var maxLength: Int? = nil
    var helperText: String? = nil
    var minHeight: CGFloat = 112

    @FocusState private var isFocused: Bool
    @State private var clearTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasError: Bool {
        if let errorMessage, !errorMessage.isEmpty { return true }
        if let maxLength, text.count > maxLength { return true }
        return false
    }

    private var resolvedHelper: String? {
        if let helper, !helper.isEmpty { return helper }
        if let helperText, !helperText.isEmpty { return helperText }
        return nil
    }

    private var showsClearButton: Bool {
        (isFocused || hasError) && !text.isEmpty
    }

    private var fieldFill: Color {
        if hasError { return CYDS.Tone.fieldError }
        return isFocused ? CYDS.Tone.fieldFocused : CYDS.Tone.card
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(spacing: CYDS.Space.x2) {
                    Text(verbatim: label)
                        .cyText(.caption)
                        .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text2)
                    Spacer(minLength: 0)
                    if showsClearButton {
                        Button {
                            clearTick += 1
                            text = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .cyText(.bodyCompact)
                                .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text3)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("action.close"))
                    }
                }
                ZStack(alignment: .topLeading) {
                    if text.isEmpty && !placeholder.isEmpty {
                        Text(verbatim: placeholder)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text3)
                            .padding(.top, 8)
                            .padding(.leading, 4)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: minHeight)
                        .focused($isFocused)
                }
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .background(fieldFill, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .animation(reduceMotion ? nil : CYMotion.snappy, value: isFocused)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: hasError)
            .sensoryFeedback(.selection, trigger: clearTick)

            footerRow
        }
    }

    private var footerRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            if let errorMessage, !errorMessage.isEmpty {
                Label {
                    Text(verbatim: errorMessage)
                } icon: {
                    Image(systemName: "info.circle")
                        .accessibilityHidden(true)
                }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.danger)
            } else if let resolvedHelper {
                Text(verbatim: resolvedHelper)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            Spacer(minLength: 0)
            if let maxLength {
                Text(verbatim: "\(text.count)/\(maxLength)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(text.count > maxLength ? CYDS.Tone.danger : CYDS.Tone.text3)
            }
        }
        .padding(.horizontal, CYDS.Space.x1)
    }
}

/// Revolut iOS 26 6-digit OTP input (`IMG_1687`):
/// 3+3 split rounded boxes with centered `–` separator and `#3A3A3C` active highlight (`CYDS.Tone.fieldFocused`).
struct CYRevolutOTPField: View {
    @Binding var code: String
    var length: Int = 6
    var errorMessage: String? = nil
    var helperText: String? = nil
    var onComplete: ((String) -> Void)? = nil

    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var digits: [Character] { Array(code.prefix(length)) }

    private var hasError: Bool {
        if let errorMessage, !errorMessage.isEmpty { return true }
        return false
    }

    private var activeIndex: Int {
        min(digits.count, max(length - 1, 0))
    }

    private var splitPoint: Int {
        length / 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ZStack {
                hiddenInput
                HStack(spacing: CYDS.Space.x1 + 2) {
                    ForEach(0..<splitPoint, id: \.self) { index in
                        otpBox(at: index)
                    }
                    Text(verbatim: "–")
                        .cyText(.sectionTitle, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                    ForEach(splitPoint..<length, id: \.self) { index in
                        otpBox(at: index)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .animation(reduceMotion ? nil : CYMotion.snappy, value: isFocused)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: code)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: hasError)
            .sensoryFeedback(.selection, trigger: code.count)

            if let errorMessage, !errorMessage.isEmpty {
                Label {
                    Text(verbatim: errorMessage)
                } icon: {
                    Image(systemName: "info.circle")
                        .accessibilityHidden(true)
                }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.danger)
                .padding(.horizontal, CYDS.Space.x1)
            } else if let helperText, !helperText.isEmpty {
                Text(verbatim: helperText)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .padding(.horizontal, CYDS.Space.x1)
            }
        }
    }

    private var hiddenInput: some View {
        TextField("", text: $code)
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .focused($isFocused)
            .frame(width: 1, height: 1)
            .opacity(0.01)
            .onChange(of: code) { _, newValue in
                let cleaned = String(newValue.filter(\.isNumber).prefix(length))
                if cleaned != newValue {
                    code = cleaned
                }
                if cleaned.count == length {
                    onComplete?(cleaned)
                }
            }
    }

    private func otpBox(at index: Int) -> some View {
        let isActive = isFocused && index == activeIndex
        let fill: Color = hasError
            ? CYDS.Tone.fieldError
            : (isActive ? CYDS.Tone.fieldFocused : CYDS.Tone.card)
        let digitText = index < digits.count ? String(digits[index]) : ""
        return ZStack {
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .fill(fill)
            Text(verbatim: digitText)
                .cyText(.sectionTitle, weight: .semibold, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 56)
    }
}

/// Revolut iOS 26 floating 44pt pure-white circular scroll-down button (`IMG_1700–1703`)
/// positioned above the keyboard on long forms.
struct CYRevolutScrollDownPill: View {
    var accessibilityLabel: String = cyDSDefaultCopy("cy.ds.scrollDown", "Scroll down")
    let action: () -> Void

    @State private var tapTick = 0

    var body: some View {
        Button {
            tapTick += 1
            action()
        } label: {
            Image(systemName: "arrow.down")
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYDS.Tone.onAccent)
                .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                .background(CYDS.Tone.accent, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(CYRevolutPillPressStyle())
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }
}

private struct CYRevolutPillPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .animation(reduceMotion ? nil : CYMotion.press, value: configuration.isPressed)
    }
}

/// Revolut-style rounded selector row (`IMG_1698` `Alaska ⌄`) that opens a `CYRevolutPickerSheet`.
struct CYRevolutPickerRow: View {
    let label: String
    let value: String?
    var placeholder: String = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CYDS.Space.x2) {
                VStack(alignment: .leading, spacing: 2) {
                    if let value, !value.isEmpty {
                        Text(verbatim: label)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                        Text(verbatim: value)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    } else {
                        Text(verbatim: placeholder.isEmpty ? label : placeholder)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .frame(minHeight: 58)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(CYListRowButtonStyle())
    }
}

/// Revolut iOS 26 full-height searchable dark picker sheet (`IMG_1699` / `IMG_1697`):
/// Top search pill + trailing circular close button + clean un-divided dark list rows.
struct CYRevolutPickerOption<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    let trailing: String?

    init(id: ID, title: String, trailing: String? = nil) {
        self.id = id
        self.title = title
        self.trailing = trailing
    }
}

struct CYRevolutPickerSheet<ID: Hashable>: View {
    let searchPrompt: String
    let options: [CYRevolutPickerOption<ID>]
    let selectedID: ID?
    let onSelect: (CYRevolutPickerOption<ID>) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var pickTick = 0

    private var filtered: [CYRevolutPickerOption<ID>] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return options }
        return options.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || ($0.trailing?.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            HStack(spacing: CYDS.Space.x3) {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "magnifyingglass")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                    TextField(
                        "",
                        text: $query,
                        prompt: Text(verbatim: searchPrompt).foregroundStyle(CYDS.Tone.text3)
                    )
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                }
                .padding(.horizontal, CYDS.Space.x4)
                .frame(height: 44)
                .background(CYDS.Tone.card, in: Capsule())

                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(width: 44, height: 44)
                        .background(CYDS.Tone.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.close"))
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x4)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filtered) { option in
                        let isSelected = option.id == selectedID
                        Button {
                            pickTick += 1
                            onSelect(option)
                            dismiss()
                        } label: {
                            HStack(spacing: CYDS.Space.x3) {
                                Text(verbatim: option.title)
                                    .cyText(.body, weight: isSelected ? .semibold : .regular)
                                    .foregroundStyle(CYDS.Tone.text)
                                Spacer(minLength: 0)
                                if let trailing = option.trailing, !trailing.isEmpty {
                                    Text(verbatim: trailing)
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text3)
                                }
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .cyText(.meta, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .accessibilityHidden(true)
                                }
                            }
                            .padding(.horizontal, CYDS.Space.x4)
                            .frame(minHeight: 54)
                            .background(isSelected ? CYDS.Tone.raised : Color.clear, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(CYListRowButtonStyle())
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x6)
            }
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: pickTick)
    }
}

// MARK: - Tactile Avatar-Bubble Participant / Invite Picker (@trymarked)

/// One selectable participant or friend candidate for `CYParticipantInvitePicker`.
struct CYInviteCandidate: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String?
    let avatarURL: URL?
    let accentIndex: Int

    init(
        id: String,
        name: String,
        subtitle: String? = nil,
        avatarURL: URL? = nil,
        accentIndex: Int = 0
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.avatarURL = avatarURL
        self.accentIndex = accentIndex
    }
}

/// Tactile avatar-bubble participant / invite picker (`@trymarked` / `@desdivj`):
/// - Header row with title + live `.contentTransition(.numericText())` participant count (`3 人` → `4 人`)
/// - Overlapping horizontal circular avatar capsule (`.cyGlass(in: Capsule())`, `-10 pt` overlap, `CYDS.Tone.bg` rings)
///   ending with a morphing circular `+` / `×` toggle (`rotationEffect` 0° → 45°)
/// - Frosted dark glass blur dropdown card (`CYFluidSpring.popover`) where tapping a candidate spring-slides
///   their circular avatar into/out of the overlapping capsule (`matchedGeometryEffect`) with light impact haptics
/// - Floating bottom 52 pt primary pill CTA (`发送邀请 (N)` / `确认选择`)
struct CYParticipantInvitePicker: View {
    let candidates: [CYInviteCandidate]
    @Binding var selectedIDs: Set<String>
    var searchLabel: String = cyDSDefaultCopy("cy.ds.invite.search", "Search participants")
    var searchPlaceholder: String = cyDSDefaultCopy("cy.ds.invite.placeholder", "Name or role")
    var confirmTitle: String = cyDSDefaultCopy("cy.ds.invite.send", "Send invites")
    var emptyConfirmTitle: String = cyDSDefaultCopy("cy.ds.invite.confirm", "Confirm choice")
    let onConfirm: ([CYInviteCandidate]) -> Void

    @Environment(\.locale) private var locale
    @State private var query = ""
    @State private var isDropdownOpen = false
    @State private var impactTick = 0
    @Namespace private var avatarNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var selectedCandidates: [CYInviteCandidate] {
        candidates.filter { selectedIDs.contains($0.id) }
    }

    private var filteredCandidates: [CYInviteCandidate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return candidates }
        return candidates.filter { candidate in
            candidate.name.localizedCaseInsensitiveContains(trimmed)
                || (candidate.subtitle?.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }

    private var ctaTitle: String {
        selectedIDs.isEmpty ? emptyConfirmTitle : "\(confirmTitle) (\(selectedIDs.count))"
    }

    private var countLabel: String {
        appLocalized("cy.ds.invite.count \(selectedIDs.count)", locale: locale)
    }

    private var springAnimation: Animation? {
        reduceMotion ? nil : CYFluidSpring.popover
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            headerRow
            avatarCapsuleRow
            if isDropdownOpen {
                dropdownCard
                    .transition(
                        .opacity
                            .combined(with: .scale(scale: 0.94, anchor: .top))
                            .combined(with: .move(edge: .top))
                    )
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x4)
        .padding(.bottom, CYDS.Size.button + CYDS.Space.x6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                onConfirm(selectedCandidates)
            } label: {
                Text(verbatim: ctaTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true))
            .disabled(selectedIDs.isEmpty)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x3)
        }
        .animation(springAnimation, value: isDropdownOpen)
        .animation(springAnimation, value: selectedIDs)
        .sensoryFeedback(.impact(weight: .light), trigger: impactTick)
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(verbatim: searchLabel)
                .cyText(.cardTitle, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            Text(verbatim: countLabel)
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(selectedIDs.isEmpty ? CYDS.Tone.text2 : CYDS.Tone.text)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
    }

    private var avatarCapsuleRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            if selectedCandidates.isEmpty {
                Text(verbatim: searchPlaceholder)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
                    .padding(.leading, CYDS.Space.x3)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    overlappingAvatarStack
                        .padding(.leading, CYDS.Space.x1)
                        .padding(.trailing, CYDS.Space.x2)
                        .padding(.vertical, 2)
                }
                .scrollClipDisabled()
            }

            Spacer(minLength: 0)

            morphToggleButton
        }
        .padding(.vertical, CYDS.Space.x1 + 2)
        .padding(.horizontal, CYDS.Space.x1 + 2)
        .frame(minHeight: CYDS.Size.button)
        .cyGlass(in: Capsule())
    }

    private var overlappingAvatarStack: some View {
        HStack(spacing: -10) {
            ForEach(Array(selectedCandidates.enumerated()), id: \.element.id) { index, candidate in
                Button {
                    toggleCandidate(candidate.id)
                } label: {
                    avatarCircle(candidate, size: 38)
                        .overlay(
                            Circle()
                                .strokeBorder(CYDS.Tone.bg, lineWidth: 2)
                        )
                        .matchedGeometryEffect(id: candidate.id, in: avatarNamespace)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .zIndex(Double(index))
                .transition(.scale(scale: 0.45).combined(with: .opacity))
                .accessibilityLabel(Text(verbatim: candidate.name))
            }
        }
    }

    private var morphToggleButton: some View {
        Button {
            impactTick += 1
            withAnimation(springAnimation) {
                isDropdownOpen.toggle()
            }
        } label: {
            Image(systemName: "plus")
                .cyText(.cardTitle, weight: .semibold)
                .foregroundStyle(isDropdownOpen ? CYDS.Tone.onAccent : CYDS.Tone.text)
                .rotationEffect(.degrees(isDropdownOpen ? 45 : 0))
                .frame(width: 38, height: 38)
                .background(
                    isDropdownOpen ? CYDS.Tone.accent : CYDS.Tone.raised,
                    in: Circle()
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: searchLabel))
    }

    private var dropdownCard: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        return VStack(spacing: CYDS.Space.x2) {
            if candidates.count > 4 {
                CYRevolutField(
                    label: searchLabel,
                    text: $query,
                    placeholder: searchPlaceholder
                )
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.top, CYDS.Space.x3)
            }

            ScrollView {
                LazyVStack(spacing: CYDS.Space.x1) {
                    ForEach(filteredCandidates) { candidate in
                        candidateRow(candidate)
                    }
                }
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.vertical, CYDS.Space.x2)
            }
            .frame(maxHeight: 320)
        }
        .background(CYDS.Tone.card.opacity(0.65), in: shape)
        .cyGlass(in: shape)
        .overlay(shape.strokeBorder(CYDS.Tone.hairline.opacity(0.5), lineWidth: 0.5))
    }

    private func candidateRow(_ candidate: CYInviteCandidate) -> some View {
        let isSelected = selectedIDs.contains(candidate.id)
        return Button {
            toggleCandidate(candidate.id)
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                candidateRowAvatar(candidate, isSelected: isSelected)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: candidate.name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                    if let subtitle = candidate.subtitle, !subtitle.isEmpty {
                        Text(verbatim: subtitle)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                checkmarkCircle(isSelected: isSelected)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2 + 2)
            .background(
                isSelected ? CYDS.Tone.raised.opacity(0.85) : Color.clear,
                in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(CYListRowButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func candidateRowAvatar(_ candidate: CYInviteCandidate, isSelected: Bool) -> some View {
        if isSelected {
            avatarCircle(candidate, size: 38)
                .opacity(0.55)
        } else {
            avatarCircle(candidate, size: 38)
                .matchedGeometryEffect(id: candidate.id, in: avatarNamespace)
        }
    }

    private func checkmarkCircle(isSelected: Bool) -> some View {
        ZStack {
            Circle()
                .fill(isSelected ? CYDS.Tone.accent : Color.clear)
                .frame(width: 24, height: 24)
            Circle()
                .strokeBorder(isSelected ? CYDS.Tone.accent : CYDS.Tone.hairline, lineWidth: 1.5)
                .frame(width: 24, height: 24)
            if isSelected {
                Image(systemName: "checkmark")
                    .cyText(.caption, weight: .bold)
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityHidden(true)
    }

    private func avatarCircle(_ candidate: CYInviteCandidate, size: CGFloat) -> some View {
        let accent = CYCollectiblePalette.accent(at: candidate.accentIndex)
        let initial = String(candidate.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1)).uppercased()
        return Group {
            if let url = candidate.avatarURL {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        avatarPlaceholder(initial: initial, accent: accent)
                    }
                }
            } else {
                avatarPlaceholder(initial: initial, accent: accent)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private func avatarPlaceholder(initial: String, accent: Color) -> some View {
        ZStack {
            Circle().fill(accent.opacity(0.24))
            if initial.isEmpty {
                Image(systemName: "person.fill")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            } else {
                Text(verbatim: initial)
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            }
        }
    }

    private func toggleCandidate(_ id: String) {
        impactTick += 1
        withAnimation(springAnimation) {
            if selectedIDs.contains(id) {
                selectedIDs.remove(id)
            } else {
                selectedIDs.insert(id)
            }
        }
    }
}

// MARK: - Trip Way iOS 26 Liquid Glass Authoring Primitives

/// Live ambient color tokens for Trip Way Liquid Glass authoring surfaces, driven by the topic's 4-theme look.
struct CYGlassAuthoringPalette: Equatable {
    let base: Color
    let topGlow: Color
    let bottomGlow: Color
    let glassTint: Color
    let accent: Color
    let onAccent: Color

    static func forLook(_ look: CYThemeLook) -> CYGlassAuthoringPalette {
        switch look.style {
        case .stardust:
            return CYGlassAuthoringPalette(
                base: CYRGB(hex: 0x0A0B14).swiftUIColor,
                topGlow: CYRGB(hex: 0x4F46E5).swiftUIColor.opacity(0.42),
                bottomGlow: CYRGB(hex: 0x312E81).swiftUIColor.opacity(0.32),
                glassTint: CYRGB(hex: 0x6366F1).swiftUIColor.opacity(0.14),
                accent: CYRGB(hex: 0xE9E2D0).swiftUIColor,
                onAccent: CYRGB(hex: 0x0A0B14).swiftUIColor
            )
        case .paper:
            return CYGlassAuthoringPalette(
                base: CYRGB(hex: 0x16120E).swiftUIColor,
                topGlow: CYRGB(hex: 0xB46A3C).swiftUIColor.opacity(0.40),
                bottomGlow: CYRGB(hex: 0x784421).swiftUIColor.opacity(0.30),
                glassTint: CYRGB(hex: 0xD99B66).swiftUIColor.opacity(0.14),
                accent: CYRGB(hex: 0xE8C66A).swiftUIColor,
                onAccent: CYRGB(hex: 0x1D1B18).swiftUIColor
            )
        case .survival:
            return CYGlassAuthoringPalette(
                base: CYRGB(hex: 0x0B1210).swiftUIColor,
                topGlow: CYRGB(hex: 0x1F5C44).swiftUIColor.opacity(0.44),
                bottomGlow: CYRGB(hex: 0x7C431C).swiftUIColor.opacity(0.28),
                glassTint: CYRGB(hex: 0x347D5E).swiftUIColor.opacity(0.15),
                accent: CYRGB(hex: 0xFF8A3D).swiftUIColor,
                onAccent: CYRGB(hex: 0x0E1012).swiftUIColor
            )
        case .cyber:
            return CYGlassAuthoringPalette(
                base: CYRGB(hex: 0x090A14).swiftUIColor,
                topGlow: CYRGB(hex: 0x06B6D4).swiftUIColor.opacity(0.34),
                bottomGlow: CYRGB(hex: 0xEC4899).swiftUIColor.opacity(0.30),
                glassTint: CYRGB(hex: 0x22D3EE).swiftUIColor.opacity(0.13),
                accent: CYRGB(hex: 0x2DE2E6).swiftUIColor,
                onAccent: CYRGB(hex: 0x090A14).swiftUIColor
            )
        }
    }
}

/// Full-screen tinted atmospheric ambient backdrop driven by the topic's active `CYThemeLook`.
struct CYGlassAuthoringBackdrop: View {
    let look: CYThemeLook
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = CYGlassAuthoringPalette.forLook(look)
        ZStack {
            palette.base
            RadialGradient(
                colors: [palette.topGlow, Color.clear],
                center: .topLeading,
                startRadius: 24,
                endRadius: 420
            )
            RadialGradient(
                colors: [palette.bottomGlow, Color.clear],
                center: .bottomTrailing,
                startRadius: 24,
                endRadius: 440
            )
        }
        .ignoresSafeArea()
        .animation(reduceMotion ? nil : CYMotion.smooth, value: look.style)
    }
}

/// Trip Way Liquid Glass rounded 24pt module card with subtle tinted fill and crisp 1pt luminous rim.
struct CYGlassModuleCard<Content: View>: View {
    var tint: Color = CYDS.Tone.text.opacity(0.08)
    var padding: CGFloat = CYDS.Space.x4
    var minHeight: CGFloat? = nil
    var borderColor: Color? = nil
    var clipsContent: Bool = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let card = content()
            .padding(padding)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(tint, in: shape)
            .cyGlass(in: shape)
        Group {
            if clipsContent {
                card.clipShape(shape)
            } else {
                card
            }
        }
        .overlay(
            shape.strokeBorder(borderColor ?? CYDS.Tone.text.opacity(0.18), lineWidth: borderColor == nil ? 1 : 1.5)
        )
    }
}

/// Tinted glass capsule action pill used inside `CYGlassConfigRow` and `CYGlassTimelineNode`.
struct CYGlassActionPill: View {
    let title: LocalizedStringKey?
    let verbatim: String?
    var systemImage: String? = nil
    var tint: Color = CYDS.Tone.text.opacity(0.16)
    var foreground: Color = CYDS.Tone.text

    init(_ title: LocalizedStringKey, systemImage: String? = nil, tint: Color = CYDS.Tone.text.opacity(0.16), foreground: Color = CYDS.Tone.text) {
        self.title = title
        self.verbatim = nil
        self.systemImage = systemImage
        self.tint = tint
        self.foreground = foreground
    }

    init(verbatim: String, systemImage: String? = nil, tint: Color = CYDS.Tone.text.opacity(0.16), foreground: Color = CYDS.Tone.text) {
        self.title = nil
        self.verbatim = verbatim
        self.systemImage = systemImage
        self.tint = tint
        self.foreground = foreground
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x1) {
            if let systemImage {
                Image(systemName: systemImage)
                    .cyText(.caption, weight: .semibold)
                    .accessibilityHidden(true)
            }
            if let verbatim {
                Text(verbatim: verbatim)
                    .cyText(.caption, weight: .semibold)
                    .lineLimit(1)
            } else if let title {
                Text(title)
                    .cyText(.caption, weight: .semibold)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x2)
        .background(tint, in: Capsule())
        .cyGlass(in: Capsule())
        .overlay(
            Capsule().strokeBorder(CYDS.Tone.text.opacity(0.22), lineWidth: 1)
        )
    }
}

/// Trip Way pill-capsule configuration row (`[Icon + Label | Tinted Action Pill]`, `minHeight: 54`).
struct CYGlassConfigRow<Trailing: View>: View {
    let systemImage: String
    let title: LocalizedStringKey?
    let verbatimTitle: String?
    var subtitle: String? = nil
    var tint: Color = CYDS.Tone.text.opacity(0.08)
    @ViewBuilder let trailing: () -> Trailing

    init(
        systemImage: String,
        title: LocalizedStringKey,
        subtitle: String? = nil,
        tint: Color = CYDS.Tone.text.opacity(0.08),
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.systemImage = systemImage
        self.title = title
        self.verbatimTitle = nil
        self.subtitle = subtitle
        self.tint = tint
        self.trailing = trailing
    }

    init(
        systemImage: String,
        verbatimTitle: String,
        subtitle: String? = nil,
        tint: Color = CYDS.Tone.text.opacity(0.08),
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.systemImage = systemImage
        self.title = nil
        self.verbatimTitle = verbatimTitle
        self.subtitle = subtitle
        self.tint = tint
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            Image(systemName: systemImage)
                .cyText(.bodyMedium, weight: .medium)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(width: 24, alignment: .center)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                if let verbatimTitle {
                    Text(verbatim: verbatimTitle)
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                } else if let title {
                    Text(title)
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                }
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing()
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x2)
        .frame(minHeight: 54)
        .background(tint, in: Capsule())
        .cyGlass(in: Capsule())
        .overlay(
            Capsule().strokeBorder(CYDS.Tone.text.opacity(0.18), lineWidth: 1)
        )
    }
}

/// Vertical glass pin timeline node with circular frosted glass badge, connecting line, and inline action slot.
struct CYGlassTimelineNode<Content: View>: View {
    let badgeText: String?
    let badgeIcon: String?
    let title: String
    var subtitle: String? = nil
    var isLast: Bool = false
    var tint: Color = CYDS.Tone.text.opacity(0.10)
    var actionTitle: String? = nil
    var actionID: String? = nil
    var onAction: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    init(
        ordinal: Int,
        title: String,
        subtitle: String? = nil,
        isLast: Bool = false,
        tint: Color = CYDS.Tone.text.opacity(0.10),
        actionTitle: String? = nil,
        actionID: String? = nil,
        onAction: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content = { EmptyView() }
    ) {
        self.badgeText = "\(ordinal)"
        self.badgeIcon = nil
        self.title = title
        self.subtitle = subtitle
        self.isLast = isLast
        self.tint = tint
        self.actionTitle = actionTitle
        self.actionID = actionID
        self.onAction = onAction
        self.content = content
    }

    init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        isLast: Bool = false,
        tint: Color = CYDS.Tone.text.opacity(0.10),
        actionTitle: String? = nil,
        actionID: String? = nil,
        onAction: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content = { EmptyView() }
    ) {
        self.badgeText = nil
        self.badgeIcon = icon
        self.title = title
        self.subtitle = subtitle
        self.isLast = isLast
        self.tint = tint
        self.actionTitle = actionTitle
        self.actionID = actionID
        self.onAction = onAction
        self.content = content
    }

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            VStack(spacing: CYDS.Space.x1) {
                badgeView
                if !isLast {
                    Capsule()
                        .fill(CYDS.Tone.text.opacity(0.18))
                        .frame(width: 1.5)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, CYDS.Space.x1)
                }
            }
            .frame(width: 36)

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack(alignment: .center, spacing: CYDS.Space.x2) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: title)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(2)
                        if let subtitle, !subtitle.isEmpty {
                            Text(verbatim: subtitle)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                                .lineLimit(2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let actionTitle, let onAction {
                        Button(action: onAction) {
                            CYGlassActionPill(verbatim: actionTitle, systemImage: "plus", tint: tint)
                        }
                        .buttonStyle(.plain)
                        .modifier(OptionalAccessibilityID(id: actionID))
                    }
                }

                content()
            }
            .padding(.bottom, isLast ? CYDS.Space.x1 : CYDS.Space.x4)
        }
    }

    private var badgeView: some View {
        ZStack {
            if let badgeIcon {
                Image(systemName: badgeIcon)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            } else if let badgeText {
                Text(verbatim: badgeText)
                    .cyText(.caption, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
            }
        }
        .frame(width: 36, height: 36)
        .background(tint, in: Circle())
        .cyGlass(in: Circle())
        .overlay(
            Circle().strokeBorder(CYDS.Tone.text.opacity(0.22), lineWidth: 1)
        )
        .accessibilityHidden(true)
    }
}

/// Trip Way floating bottom glass dock: `[清单/地图]` segmented frosted glass pill + `[✨ 风格]` circular glass button + solid accent `[+]` pill.
struct CYGlassAuthoringDock<ID: Hashable>: View {
    let segments: [CYSegment<ID>]
    @Binding var selection: ID
    let look: CYThemeLook
    let addTitle: String
    var addEnabled: Bool = true
    var canvasAccessibilityID: String = "projectEdit.canvas"
    var themeAccessibilityID: String = "projectEdit.dock.themeLook"
    var addAccessibilityID: String = "projectEdit.dock.add"
    let onThemeLook: () -> Void
    let onAdd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var dockThumb
    @State private var themeTapTick = 0
    @State private var addTapTick = 0

    var body: some View {
        let palette = CYGlassAuthoringPalette.forLook(look)
        CYGlassMorphContainer {
            HStack(spacing: CYDS.Space.x2) {
                segmentedPill(palette: palette)
                Spacer(minLength: CYDS.Space.x1)
                themeButton(palette: palette)
                addButton(palette: palette)
            }
        }
        .animation(reduceMotion ? nil : CYMotion.snappy, value: selection)
        .animation(reduceMotion ? nil : CYMotion.standard, value: look.style)
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: themeTapTick)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: addTapTick)
    }

    private func segmentedPill(palette: CYGlassAuthoringPalette) -> some View {
        HStack(spacing: CYDS.Space.x1) {
            ForEach(segments) { segment in
                let isSelected = segment.id == selection
                Button {
                    selection = segment.id
                } label: {
                    segmentLabel(segment)
                        .cyText(.label, weight: isSelected ? .semibold : .medium)
                        .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(height: 40)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(CYDS.Tone.text.opacity(0.20))
                                    .matchedGeometryEffect(id: "dockSegmentThumb", in: dockThumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(palette.glassTint, in: Capsule())
        .cyGlass(in: Capsule())
        .overlay(
            Capsule().strokeBorder(CYDS.Tone.text.opacity(0.20), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(canvasAccessibilityID)
    }

    private func themeButton(palette: CYGlassAuthoringPalette) -> some View {
        Button {
            themeTapTick += 1
            onThemeLook()
        } label: {
            Image(systemName: "sparkles")
                .cyText(.bodyMedium, weight: .semibold)
                .foregroundStyle(palette.accent)
                .frame(width: 48, height: 48)
                .background(palette.glassTint, in: Circle())
                .cyGlass(in: Circle())
                .overlay(
                    Circle().strokeBorder(CYDS.Tone.text.opacity(0.22), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(themeAccessibilityID)
    }

    private func addButton(palette: CYGlassAuthoringPalette) -> some View {
        Button {
            addTapTick += 1
            onAdd()
        } label: {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "plus")
                    .cyText(.bodyMedium, weight: .bold)
                Text(verbatim: addTitle)
                    .cyText(.label, weight: .semibold)
                    .lineLimit(1)
            }
            .foregroundStyle(palette.onAccent)
            .padding(.horizontal, CYDS.Space.x4)
            .frame(height: 48)
            .background(palette.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!addEnabled)
        .opacity(addEnabled ? 1 : 0.45)
        .accessibilityIdentifier(addAccessibilityID)
    }

    @ViewBuilder
    private func segmentLabel(_ segment: CYSegment<ID>) -> some View {
        if let verbatim = segment.verbatim {
            Text(verbatim: verbatim)
        } else if let title = segment.title {
            Text(title)
        }
    }
}

// MARK: - V15 Fluid Liquid Glass Physics (F = -kx - cv)

/// Shared real-spring-physics (`F = -kx - cv`) curves for the 7 Liquid Glass micro-interaction primitives.
/// All raw spring parameters live inside `App/DesignSystem` so screen files stay at 0 motion-lint violations.
enum CYFluidSpring {
    /// 00:00–00:02 Select · Stretch — "A neck thins, then snaps. Like a drop leaving a tap."
    static func selectStretch(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .interpolatingSpring(stiffness: 320, damping: 22)
    }

    /// 00:03–00:05 Dropdown Menu · Open — "Small, it pulls itself round. Like every drop of water."
    static func menuMorph(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .interpolatingSpring(stiffness: 340, damping: 22)
    }

    /// 00:06–00:08 Popover · Unfold — "It lands past its size, then settles. Like jelly set on a plate."
    static let popover: Animation = .interpolatingSpring(stiffness: 260, damping: 17)

    static func popoverUnfold(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : popover
    }

    /// 00:09–00:11 Accordion · Expand — "It grows, and the others make room. Like a bubble among bubbles."
    static let bubble: Animation = .spring(response: 0.45, dampingFraction: 0.82)

    static func bubbleExpand(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : bubble
    }

    /// 00:12–00:14 Accordion · Part as tiles — "A little past, then home. Like a weight on a spring."
    static func tilePart(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .interpolatingSpring(stiffness: 300, damping: 20)
    }

    /// 00:15–00:17 Dialog · Rise — "It rises a touch past its place. Like a float coming up."
    static func dialogRise(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .interpolatingSpring(stiffness: 280, damping: 20)
    }

    /// 00:18–00:23 Search · Find — "A thread breaks into beads. Like dew on a spider's silk."
    static func searchBead(index: Int, reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        let clamped = min(max(index, 0), 8)
        return .interpolatingSpring(stiffness: 290, damping: 21)
            .delay(Double(clamped) * 0.035)
    }
}

// MARK: 1. CYFluidSelect (Select · Stretch)

struct CYFluidSelectOption<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
}

/// 00:00–00:02 Select · Stretch — OLED dark glass capsule trigger that stretches a brief translucent
/// connecting neck before snapping open into a detached rounded glass dropdown card.
struct CYFluidSelect<ID: Hashable>: View {
    let label: String
    @Binding var selection: ID
    let options: [CYFluidSelectOption<ID>]
    var accessibilityID: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false
    @State private var neckStretching = false
    @State private var tapTick = 0

    private var selectedOption: CYFluidSelectOption<ID>? {
        options.first(where: { $0.id == selection }) ?? options.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            triggerCapsule
            if isExpanded {
                connectingNeck
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
                dropdownCard
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .top)))
            }
        }
        .animation(CYFluidSpring.selectStretch(reduceMotion: reduceMotion), value: isExpanded)
        .animation(CYFluidSpring.selectStretch(reduceMotion: reduceMotion), value: neckStretching)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }

    private var triggerCapsule: some View {
        Button {
            toggleExpanded()
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                if !label.isEmpty {
                    Text(verbatim: label)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                if let icon = selectedOption?.systemImage {
                    Image(systemName: icon)
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                }
                Text(verbatim: selectedOption?.title ?? "")
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Spacer(minLength: CYDS.Space.x1)
                Image(systemName: "chevron.down")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CYDS.Space.x4)
            .frame(minHeight: CYDS.Size.touch)
            .background(CYDS.Tone.card, in: Capsule())
            .cyGlass(in: Capsule())
            .overlay(
                Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(OptionalAccessibilityID(id: accessibilityID))
    }

    private var connectingNeck: some View {
        HStack {
            Spacer()
            Capsule()
                .fill(CYDS.Tone.raised.opacity(neckStretching ? 0.65 : 0.16))
                .cyGlass(in: Capsule())
                .frame(width: neckStretching ? 26 : 10, height: neckStretching ? 10 : 5)
            Spacer()
        }
        .padding(.vertical, CYDS.Space.x1)
        .accessibilityHidden(true)
    }

    private var dropdownCard: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return VStack(spacing: CYDS.Space.x1) {
            ForEach(options) { option in
                optionRow(option)
            }
        }
        .padding(CYDS.Space.x2)
        .background(CYDS.Tone.card, in: shape)
        .cyGlass(in: shape)
        .overlay(
            shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private func optionRow(_ option: CYFluidSelectOption<ID>) -> some View {
        let isSelected = option.id == selection
        let rowShape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return Button {
            selection = option.id
            tapTick += 1
            withAnimation(CYFluidSpring.selectStretch(reduceMotion: reduceMotion)) {
                neckStretching = false
                isExpanded = false
            }
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                if let icon = option.systemImage {
                    Image(systemName: icon)
                        .cyText(.bodyCompact)
                        .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
                        .frame(width: 20)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: option.title)
                        .cyText(.bodyCompact, weight: isSelected ? .semibold : .regular)
                        .foregroundStyle(CYDS.Tone.text)
                    if let subtitle = option.subtitle, !subtitle.isEmpty {
                        Text(verbatim: subtitle)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                Spacer(minLength: CYDS.Space.x2)
                if isSelected {
                    Image(systemName: "checkmark")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.accent)
                }
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .frame(minHeight: CYDS.Size.touch)
            .background(isSelected ? CYDS.Tone.raised : Color.clear, in: rowShape)
            .contentShape(rowShape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func toggleExpanded() {
        tapTick += 1
        let opening = !isExpanded
        if opening {
            neckStretching = true
            isExpanded = true
            if !reduceMotion {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 140_000_000)
                    neckStretching = false
                }
            } else {
                neckStretching = false
            }
        } else {
            neckStretching = false
            isExpanded = false
        }
    }
}

// MARK: 2. CYFluidMenu (Dropdown Menu · Open)

struct CYFluidMenuItem: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    var role: ButtonRole? = nil
    let action: () -> Void
}

/// 00:03–00:05 Dropdown Menu · Open — Compact glass capsule trigger that pulls round and morphs
/// with spring overshoot (`matchedGeometryEffect`) into a floating glass action menu.
struct CYFluidMenu: View {
    var title: String? = nil
    var systemImage: String = "ellipsis"
    let items: [CYFluidMenuItem]
    var accessibilityID: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var menuShell
    @State private var isExpanded = false
    @State private var tapTick = 0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if isExpanded {
                expandedMenu
                    .transition(.opacity.combined(with: .scale(scale: 0.90, anchor: .topTrailing)))
            } else {
                compactTrigger
                    .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .topTrailing)))
            }
        }
        .animation(CYFluidSpring.menuMorph(reduceMotion: reduceMotion), value: isExpanded)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }

    private var compactTrigger: some View {
        Button {
            tapTick += 1
            isExpanded = true
        } label: {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: systemImage)
                    .cyText(.label, weight: .semibold)
                if let title, !title.isEmpty {
                    Text(verbatim: title)
                        .cyText(.label, weight: .semibold)
                }
            }
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, title == nil ? CYDS.Space.x3 : CYDS.Space.x4)
            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
            .background(CYDS.Tone.card, in: Capsule())
            .cyGlass(in: Capsule())
            .overlay(
                Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
            .matchedGeometryEffect(id: "cyFluidMenuShell", in: menuShell)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(OptionalAccessibilityID(id: accessibilityID))
    }

    private var expandedMenu: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            ForEach(items) { item in
                menuRow(item)
            }
        }
        .padding(CYDS.Space.x2)
        .frame(minWidth: 196)
        .background(CYDS.Tone.card, in: shape)
        .cyGlass(in: shape)
        .overlay(
            shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .matchedGeometryEffect(id: "cyFluidMenuShell", in: menuShell)
    }

    private func menuRow(_ item: CYFluidMenuItem) -> some View {
        let isDestructive = item.role == .destructive
        let tint = isDestructive ? CYDS.Tone.danger : CYDS.Tone.text
        let rowShape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return Button(role: item.role) {
            tapTick += 1
            isExpanded = false
            item.action()
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: item.systemImage)
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(tint)
                    .frame(width: 20)
                Text(verbatim: item.title)
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(tint)
                Spacer(minLength: CYDS.Space.x2)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(rowShape)
        }
        .buttonStyle(.plain)
    }
}

// MARK: 3. CYFluidPopover (Popover · Unfold)

struct CYFluidPopoverOption<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    var detail: String? = nil
    var systemImage: String? = nil
}

/// 00:06–00:08 Popover · Unfold — Dark glass pill trigger that unfolds with jelly-like overshoot
/// (`stiffness: 260, damping: 17`) into a dark glass popover panel with header + selectable option rows.
struct CYFluidPopover<ID: Hashable>: View {
    let icon: String
    let title: String
    let headerTitle: String
    let options: [CYFluidPopoverOption<ID>]
    @Binding var selection: ID
    var accessibilityID: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false
    @State private var tapTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            triggerPill
            if isOpen {
                popoverPanel
                    .transition(.opacity.combined(with: .scale(scale: 0.86, anchor: .topLeading)))
            }
        }
        .animation(CYFluidSpring.popoverUnfold(reduceMotion: reduceMotion), value: isOpen)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }

    private var triggerPill: some View {
        Button {
            tapTick += 1
            isOpen.toggle()
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: icon)
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Text(verbatim: title)
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.chip + CYDS.Space.x2)
            .background(CYDS.Tone.card, in: Capsule())
            .cyGlass(in: Capsule())
            .overlay(
                Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(OptionalAccessibilityID(id: accessibilityID))
    }

    private var popoverPanel: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: icon)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: headerTitle)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CYDS.Space.x2)
            .padding(.top, CYDS.Space.x1)

            Divider().overlay(CYDS.Tone.hairline)

            VStack(spacing: CYDS.Space.x1) {
                ForEach(options) { option in
                    popoverOptionRow(option)
                }
            }
        }
        .padding(CYDS.Space.x2)
        .background(CYDS.Tone.card, in: shape)
        .cyGlass(in: shape)
        .overlay(
            shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private func popoverOptionRow(_ option: CYFluidPopoverOption<ID>) -> some View {
        let isSelected = option.id == selection
        let rowShape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return Button {
            selection = option.id
            tapTick += 1
            isOpen = false
        } label: {
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                if let icon = option.systemImage {
                    Image(systemName: icon)
                        .cyText(.bodyCompact)
                        .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
                        .frame(width: 20)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: option.title)
                        .cyText(.bodyCompact, weight: isSelected ? .semibold : .regular)
                        .foregroundStyle(CYDS.Tone.text)
                    if let detail = option.detail, !detail.isEmpty {
                        Text(verbatim: detail)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: CYDS.Space.x2)
                if isSelected {
                    Image(systemName: "checkmark")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.accent)
                }
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .frame(minHeight: CYDS.Size.touch)
            .background(isSelected ? CYDS.Tone.raised : Color.clear, in: rowShape)
            .contentShape(rowShape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: 4. CYFluidBubbleAccordion (Accordion · Expand)

struct CYFluidBubbleItem: Identifiable {
    let id: String
    let title: String
    var subtitle: String? = nil
    let detail: String
    var systemImage: String? = nil
}

/// 00:09–00:11 Accordion · Expand — Stacked glass capsule pills (`+ Title`) where tapping one organically
/// expands it into a rounded glass card while adjacent pills smoothly push apart, with up/down stepper arrows.
struct CYFluidBubbleAccordion: View {
    let items: [CYFluidBubbleItem]
    var showsStepper: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedID: String?
    @State private var tapTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                bubbleRow(item, index: index)
            }
        }
        .animation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion), value: expandedID)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }

    private func bubbleRow(_ item: CYFluidBubbleItem, index: Int) -> some View {
        let isExpanded = expandedID == item.id
        let radius: CGFloat = isExpanded ? CYDS.Radius.card : CYDS.Radius.pill
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        return VStack(alignment: .leading, spacing: isExpanded ? CYDS.Space.x3 : 0) {
            HStack(spacing: CYDS.Space.x2) {
                Button {
                    tapTick += 1
                    expandedID = isExpanded ? nil : item.id
                } label: {
                    HStack(spacing: CYDS.Space.x2) {
                        Image(systemName: isExpanded ? (item.systemImage ?? "minus") : "plus")
                            .cyText(.label, weight: .semibold)
                            .foregroundStyle(isExpanded ? CYDS.Tone.accent : CYDS.Tone.text2)
                            .frame(width: 20)
                        Text(verbatim: item.title)
                            .cyText(isExpanded ? .cardTitle : .label, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                        if !isExpanded, let subtitle = item.subtitle, !subtitle.isEmpty {
                            Text(verbatim: "· \(subtitle)")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isExpanded && showsStepper && items.count > 1 {
                    stepperControls(for: index)
                }
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    if let subtitle = item.subtitle, !subtitle.isEmpty {
                        Text(verbatim: subtitle)
                            .cyText(.meta, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    Text(verbatim: item.detail)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, isExpanded ? CYDS.Space.x4 : CYDS.Space.x1)
        .frame(maxWidth: isExpanded ? .infinity : nil, alignment: .leading)
        .background(isExpanded ? CYDS.Tone.card : CYDS.Tone.raised, in: shape)
        .cyGlass(in: shape)
        .overlay(
            shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .accessibilityIdentifier("fluidBubble.\(item.id)")
    }

    private func stepperControls(for index: Int) -> some View {
        let canUp = index > 0
        let canDown = index + 1 < items.count
        return HStack(spacing: CYDS.Space.x1) {
            Button {
                guard canUp else { return }
                tapTick += 1
                expandedID = items[index - 1].id
            } label: {
                Image(systemName: "chevron.up")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(canUp ? CYDS.Tone.text : CYDS.Tone.text3)
                    .frame(width: 32, height: 32)
                    .background(CYDS.Tone.raised, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canUp)
            .accessibilityLabel(Text("cy.ds.previous"))

            Button {
                guard canDown else { return }
                tapTick += 1
                expandedID = items[index + 1].id
            } label: {
                Image(systemName: "chevron.down")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(canDown ? CYDS.Tone.text : CYDS.Tone.text3)
                    .frame(width: 32, height: 32)
                    .background(CYDS.Tone.raised, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canDown)
            .accessibilityLabel(Text("cy.ds.next"))
        }
    }
}

// MARK: 5. CYFluidTileAccordion (Accordion · Part as tiles)

struct CYFluidTileItem: Identifiable {
    let id: String
    let title: String
    let answer: String
    var systemImage: String? = nil
}

/// 00:12–00:14 Accordion · Part as tiles — Stacked rounded tiles that physically split apart with an
/// animated gap around the expanded tile using `interpolatingSpring(stiffness: 300, damping: 20)`.
struct CYFluidTileAccordion: View {
    let items: [CYFluidTileItem]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedID: String?
    @State private var tapTick = 0

    var body: some View {
        VStack(spacing: CYDS.Space.x2) {
            ForEach(items) { item in
                tileRow(item)
            }
        }
        .animation(CYFluidSpring.tilePart(reduceMotion: reduceMotion), value: expandedID)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }

    private func tileRow(_ item: CYFluidTileItem) -> some View {
        let isExpanded = expandedID == item.id
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)

        return VStack(alignment: .leading, spacing: isExpanded ? CYDS.Space.x3 : 0) {
            Button {
                tapTick += 1
                expandedID = isExpanded ? nil : item.id
            } label: {
                HStack(spacing: CYDS.Space.x3) {
                    if let icon = item.systemImage {
                        Image(systemName: icon)
                            .cyText(.bodyCompact, weight: .semibold)
                            .foregroundStyle(isExpanded ? CYDS.Tone.accent : CYDS.Tone.text2)
                            .frame(width: 24)
                    }
                    Text(verbatim: item.title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: CYDS.Space.x2)
                    Image(systemName: "chevron.down")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider().overlay(CYDS.Tone.hairline)
                Text(verbatim: item.answer)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: shape)
        .cyGlass(in: shape)
        .overlay(
            shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .padding(.vertical, isExpanded ? CYDS.Space.x2 : 0)
        .accessibilityIdentifier("fluidTile.\(item.id)")
    }
}

// MARK: 6. CYFluidDialog (Dialog · Rise)

/// 00:15–00:17 Dialog · Rise — Dark glass modal dialog rising from `scaleEffect(0.92)` + `offset(y: 18)`
/// with spring overshoot (`stiffness: 280, damping: 20`) into a crisp dark glass card. No ✕ close button.
struct CYFluidDialog<Content: View>: View {
    @Binding var isPresented: Bool
    let title: String
    var subtitle: String? = nil
    var cancelTitle: String = cyDSDefaultCopy("action.cancel", "Cancel")
    var confirmTitle: String = cyDSDefaultCopy("cy.ds.confirm", "Confirm")
    var confirmRole: ButtonRole? = nil
    let onConfirm: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var hapticTick = 0

    var body: some View {
        ZStack {
            if isPresented {
                CYDS.Tone.scrim
                    .ignoresSafeArea()
                    .onTapGesture { dismiss() }
                    .transition(.opacity)

                dialogCard
                    .scaleEffect(appeared ? 1 : 0.92)
                    .offset(y: appeared ? 0 : 18)
                    .opacity(appeared ? 1 : 0)
                    .padding(.horizontal, CYDS.Space.x6)
                    .onAppear {
                        withAnimation(CYFluidSpring.dialogRise(reduceMotion: reduceMotion)) {
                            appeared = true
                        }
                    }
                    .onDisappear {
                        appeared = false
                    }
            }
        }
        .animation(CYFluidSpring.dialogRise(reduceMotion: reduceMotion), value: isPresented)
        .sensoryFeedback(.impact(weight: .light), trigger: hapticTick)
    }

    private var dialogCard: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        return VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: title)
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }

            content()

            HStack(spacing: CYDS.Space.x3) {
                Button {
                    dismiss()
                } label: {
                    Text(verbatim: cancelTitle)
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(maxWidth: .infinity)
                        .frame(height: CYDS.Size.button)
                        .background(CYDS.Tone.raised, in: Capsule())
                        .cyGlass(in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                        )
                }
                .buttonStyle(.plain)

                Button(role: confirmRole) {
                    hapticTick += 1
                    isPresented = false
                    onConfirm()
                } label: {
                    Text(verbatim: confirmTitle)
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(confirmRole == .destructive ? CYDS.Tone.text : CYDS.Tone.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: CYDS.Size.button)
                        .background(confirmRole == .destructive ? CYDS.Tone.danger : CYDS.Tone.accent, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(CYDS.Space.x5)
        .frame(maxWidth: CYDS.Size.modalMaxWidth + CYDS.Space.x6)
        .background(CYDS.Tone.card, in: shape)
        .cyGlass(in: shape)
        .overlay(
            shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private func dismiss() {
        hapticTick += 1
        isPresented = false
    }
}

extension View {
    func cyFluidDialog<Content: View>(
        isPresented: Binding<Bool>,
        title: String,
        subtitle: String? = nil,
        cancelTitle: String = cyDSDefaultCopy("action.cancel", "Cancel"),
        confirmTitle: String = cyDSDefaultCopy("cy.ds.confirm", "Confirm"),
        confirmRole: ButtonRole? = nil,
        onConfirm: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content = { EmptyView() }
    ) -> some View {
        overlay {
            CYFluidDialog(
                isPresented: isPresented,
                title: title,
                subtitle: subtitle,
                cancelTitle: cancelTitle,
                confirmTitle: confirmTitle,
                confirmRole: confirmRole,
                onConfirm: onConfirm,
                content: content
            )
        }
    }
}

// MARK: 7. CYFluidSearchBeadModifier (Search · Find)

/// 00:18–00:23 Search · Find — "A thread breaks into beads. Like dew on a spider's silk."
/// Staggered spring-cascade modifier (`stiffness: 290, damping: 21`, per-index delay `min(index, 8) * 0.035s`).
struct CYFluidSearchBeadModifier: ViewModifier {
    let index: Int
    let isVisible: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false

    private var active: Bool { isVisible && settled }

    func body(content: Content) -> some View {
        content
            .scaleEffect(active ? 1 : 0.88)
            .offset(y: active ? 0 : 10)
            .opacity(active ? 1 : 0)
            .animation(CYFluidSpring.searchBead(index: index, reduceMotion: reduceMotion), value: active)
            .onAppear {
                guard isVisible else { return }
                if reduceMotion {
                    settled = true
                } else {
                    settled = false
                    Task { @MainActor in
                        settled = true
                    }
                }
            }
            .onChange(of: isVisible) { _, visible in
                if visible {
                    settled = true
                } else {
                    settled = false
                }
            }
    }
}

extension View {
    /// Cascades search filter chips and result cards into view like dew beads forming along a silk thread.
    func cyFluidSearchBead(index: Int, isVisible: Bool = true) -> some View {
        modifier(CYFluidSearchBeadModifier(index: index, isVisible: isVisible))
    }
}

// MARK: - V17 Expandable Profile Tab Bar (01_appllamaio_tabbar.mp4)

/// Live presence status selectable from the expanded profile pill's frosted glass popover menu.
enum CYProfilePresenceStatus: String, CaseIterable, Identifiable, Equatable, Sendable {
    case online
    case exploring
    case busy
    case invisible

    var id: String { rawValue }

    var title: String {
        switch self {
        case .online: return cyDSDefaultCopy("cy.ds.presence.online", "Online")
        case .exploring: return cyDSDefaultCopy("cy.ds.presence.exploring", "Exploring")
        case .busy: return cyDSDefaultCopy("cy.ds.presence.busy", "Do not disturb")
        case .invisible: return cyDSDefaultCopy("cy.ds.presence.invisible", "Invisible")
        }
    }

    var systemImage: String {
        switch self {
        case .online: return "circle.fill"
        case .exploring: return "location.fill"
        case .busy: return "moon.fill"
        case .invisible: return "eye.slash.fill"
        }
    }

    var dotColor: Color {
        switch self {
        case .online: return CYDS.Tone.success
        case .exploring: return CYDS.Tone.link
        case .busy: return CYDS.Tone.danger
        case .invisible: return CYDS.Tone.text3
        }
    }
}

/// V17 Expandable Profile Tab Bar (`01_appllamaio_tabbar.mp4`, owner spec):
/// - Default state: floating OLED dark Liquid Glass main tab bar on the left (`CYGlassMorphContainer` +
///   `.cyGlass(in: Capsule())` with fluid active thumb) + trailing circular profile avatar button with live status dot.
/// - Expanded state (on avatar tap): morphs (`CYFluidSpring.bubble` + `matchedGeometryEffect`) into 3 controls:
///   1. Leftmost circular glass button: 「频道」 (`bubble.left.and.bubble.right.fill`) → `onOpenChannels()`
///   2. Second circular glass button: 「发布」 (`plus.circle.fill`) → `onOpenPublish()`
///   3. Right expanded profile pill: Avatar + 「我的」 + status subtitle + trailing status indicator dot.
///      Tapping the pill invokes `onOpenProfile()`; tapping the status dot unfolds a frosted dark glass status menu
///      (`在线 / 探索中 / 勿扰 / 隐身`) directly above the pill (`CYFluidSpring.popover`).
/// - Tapping outside or swiping down smoothly collapses back to the default main tab bar.
struct CYExpandableProfileTabBar<ID: Hashable>: View {
    private let items: [CYTabBarItem<ID>]
    @Binding private var selection: ID
    private let profileTitle: String
    private let avatarURL: URL?
    private let avatarInitial: String
    private let externalStatus: Binding<CYProfilePresenceStatus>?
    private let externalExpanded: Binding<Bool>?
    private let isMinimized: Bool
    private let onOpenChannels: () -> Void
    private let onOpenPublish: () -> Void
    private let onOpenProfile: () -> Void
    private let onStatusChange: ((CYProfilePresenceStatus) -> Void)?

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabThumb
    @Namespace private var morphNamespace
    @State private var internalStatus: CYProfilePresenceStatus
    @State private var internalExpanded = false
    @State private var isStatusMenuOpen = false
    @State private var morphTick = 0
    @State private var statusTick = 0

    init(
        _ items: [CYTabBarItem<ID>],
        selection: Binding<ID>,
        profileTitle: String = cyDSDefaultCopy("cy.ds.tabBar.profile", "Me"),
        avatarURL: URL? = nil,
        avatarInitial: String = cyDSDefaultCopy("cy.ds.tabBar.avatarInitial", "Me"),
        status: Binding<CYProfilePresenceStatus>,
        isExpanded: Binding<Bool>? = nil,
        isMinimized: Bool = false,
        onOpenChannels: @escaping () -> Void,
        onOpenPublish: @escaping () -> Void,
        onOpenProfile: @escaping () -> Void,
        onStatusChange: ((CYProfilePresenceStatus) -> Void)? = nil
    ) {
        self.items = items
        self._selection = selection
        self.profileTitle = profileTitle
        self.avatarURL = avatarURL
        self.avatarInitial = avatarInitial
        self.externalStatus = status
        self.externalExpanded = isExpanded
        self.isMinimized = isMinimized
        self.onOpenChannels = onOpenChannels
        self.onOpenPublish = onOpenPublish
        self.onOpenProfile = onOpenProfile
        self.onStatusChange = onStatusChange
        self._internalStatus = State(initialValue: status.wrappedValue)
    }

    init(
        _ items: [CYTabBarItem<ID>],
        selection: Binding<ID>,
        profileTitle: String = cyDSDefaultCopy("cy.ds.tabBar.profile", "Me"),
        avatarURL: URL? = nil,
        avatarInitial: String = cyDSDefaultCopy("cy.ds.tabBar.avatarInitial", "Me"),
        initialStatus: CYProfilePresenceStatus = .online,
        isExpanded: Binding<Bool>? = nil,
        isMinimized: Bool = false,
        onOpenChannels: @escaping () -> Void,
        onOpenPublish: @escaping () -> Void,
        onOpenProfile: @escaping () -> Void,
        onStatusChange: ((CYProfilePresenceStatus) -> Void)? = nil
    ) {
        self.items = items
        self._selection = selection
        self.profileTitle = profileTitle
        self.avatarURL = avatarURL
        self.avatarInitial = avatarInitial
        self.externalStatus = nil
        self.externalExpanded = isExpanded
        self.isMinimized = isMinimized
        self.onOpenChannels = onOpenChannels
        self.onOpenPublish = onOpenPublish
        self.onOpenProfile = onOpenProfile
        self.onStatusChange = onStatusChange
        self._internalStatus = State(initialValue: initialStatus)
    }

    private var currentStatus: CYProfilePresenceStatus {
        externalStatus?.wrappedValue ?? internalStatus
    }

    private var isProfileExpanded: Bool {
        externalExpanded?.wrappedValue ?? internalExpanded
    }

    private var barHeight: CGFloat { isMinimized ? 48 : 60 }
    private var itemHeight: CGFloat { isMinimized ? 40 : 52 }
    private var avatarSize: CGFloat { isMinimized ? 34 : 40 }
    private var outerHorizontalPadding: CGFloat { isMinimized ? CYDS.Space.x6 : CYDS.Space.pageX }
    private var outerBottomPadding: CGFloat { isMinimized ? CYDS.Space.x1 : CYDS.Space.x2 }

    var body: some View {
        ZStack(alignment: .bottom) {
            if isProfileExpanded || isStatusMenuOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .onTapGesture { handleOutsideTap() }
                    .accessibilityHidden(true)
            }

            VStack(alignment: .trailing, spacing: CYDS.Space.x2) {
                if isProfileExpanded && isStatusMenuOpen {
                    statusMenuPopover
                        .transition(
                            .opacity
                                .combined(with: .scale(scale: 0.90, anchor: .bottomTrailing))
                                .combined(with: .offset(y: 8))
                        )
                }

                CYGlassMorphContainer {
                    barRow
                }
                .gesture(collapseDragGesture)
            }
            .padding(.horizontal, outerHorizontalPadding)
            .padding(.bottom, outerBottomPadding)
        }
        .animation(reduceMotion ? nil : CYMotion.snappy, value: selection)
        .animation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion), value: isProfileExpanded)
        .animation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion), value: isMinimized)
        .animation(CYFluidSpring.popoverUnfold(reduceMotion: reduceMotion), value: isStatusMenuOpen)
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.impact(weight: .light), trigger: morphTick)
        .sensoryFeedback(.selection, trigger: statusTick)
    }

    @ViewBuilder
    private var barRow: some View {
        if isProfileExpanded {
            expandedBarRow
        } else {
            defaultBarRow
        }
    }

    // MARK: Default State

    private var defaultBarRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            mainTabCapsule
            collapsedProfileButton
        }
    }

    private var mainTabCapsule: some View {
        HStack(spacing: isMinimized ? 2 : CYDS.Space.x1) {
            ForEach(items) { item in
                mainTabCell(item)
            }
        }
        .padding(CYDS.Space.x1)
        .frame(maxWidth: .infinity)
        .frame(height: barHeight)
        .background(CYDS.Tone.card.opacity(0.72), in: Capsule())
        .cyGlass(in: Capsule(), id: "expandableBar.main", namespace: morphNamespace)
        .overlay(
            Capsule().strokeBorder(CYDS.Tone.hairline.opacity(0.5), lineWidth: CYDS.Size.hairline)
        )
        .matchedGeometryEffect(id: "expandableBar.leftGroup", in: morphNamespace)
    }

    private func mainTabCell(_ item: CYTabBarItem<ID>) -> some View {
        let isSelected = item.id == selection
        let showsLabel = !isMinimized || item.systemImage == nil
        return Button {
            selection = item.id
        } label: {
            VStack(spacing: isMinimized ? 0 : 2) {
                if let systemImage = item.systemImage {
                    Image(systemName: systemImage)
                        .cyText(.cardTitle, weight: isSelected ? .semibold : .regular)
                        .accessibilityHidden(true)
                }
                if showsLabel {
                    tabLabelText(item)
                        .cyText(.caption, weight: isSelected ? .semibold : .medium)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
            .padding(.horizontal, isMinimized ? CYDS.Space.x1 : CYDS.Space.x2)
            .frame(maxWidth: .infinity)
            .frame(height: itemHeight)
            .background {
                if isSelected {
                    Capsule()
                        .fill(CYDS.Tone.text.opacity(0.18))
                        .matchedGeometryEffect(id: "expandableTabThumb", in: tabThumb)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var collapsedProfileButton: some View {
        Button {
            expandProfile()
        } label: {
            ZStack(alignment: .bottomTrailing) {
                profileAvatar(size: avatarSize)
                    .matchedGeometryEffect(id: "expandableBar.avatar", in: morphNamespace)
                statusIndicatorDot(size: 11)
                    .offset(x: 1, y: 1)
                    .matchedGeometryEffect(id: "expandableBar.statusDot", in: morphNamespace)
            }
            .frame(width: barHeight, height: barHeight)
            .background(CYDS.Tone.card.opacity(0.72), in: Circle())
            .cyGlass(in: Circle(), id: "expandableBar.profile", namespace: morphNamespace)
            .overlay(
                Circle().strokeBorder(CYDS.Tone.hairline.opacity(0.5), lineWidth: CYDS.Size.hairline)
            )
            .matchedGeometryEffect(id: "expandableBar.profileSurface", in: morphNamespace)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: profileTitle))
        .accessibilityValue(Text(verbatim: currentStatus.title))
        .accessibilityIdentifier("expandableTabBar.avatarTrigger")
    }

    // MARK: Expanded State (3 Controls: 频道 · 发布 · 我的 Pill)

    private var expandedBarRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            expandedActionCircle(
                title: appLocalized("cy.ds.tabBar.channels", locale: locale),
                systemImage: "bubble.left.and.bubble.right.fill",
                glassID: "expandableBar.channels",
                accessibilityID: "expandableTabBar.channels"
            ) {
                collapseAll()
                onOpenChannels()
            }

            expandedActionCircle(
                title: appLocalized("cy.ds.tabBar.publish", locale: locale),
                systemImage: "plus.circle.fill",
                glassID: "expandableBar.publish",
                accessibilityID: "expandableTabBar.publish"
            ) {
                collapseAll()
                onOpenPublish()
            }

            expandedProfilePill
        }
    }

    private func expandedActionCircle(
        title: String,
        systemImage: String,
        glassID: String,
        accessibilityID: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            morphTick += 1
            action()
        } label: {
            VStack(spacing: isMinimized ? 0 : 2) {
                Image(systemName: systemImage)
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
                if !isMinimized {
                    Text(verbatim: title)
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
            }
            .frame(width: barHeight, height: barHeight)
            .background(CYDS.Tone.card.opacity(0.72), in: Circle())
            .cyGlass(in: Circle(), id: glassID, namespace: morphNamespace)
            .overlay(
                Circle().strokeBorder(CYDS.Tone.hairline.opacity(0.5), lineWidth: CYDS.Size.hairline)
            )
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .transition(.scale(scale: 0.68).combined(with: .opacity))
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(accessibilityID)
    }

    private var expandedProfilePill: some View {
        HStack(spacing: CYDS.Space.x2) {
            Button {
                morphTick += 1
                collapseAll()
                onOpenProfile()
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    profileAvatar(size: avatarSize)
                        .matchedGeometryEffect(id: "expandableBar.avatar", in: morphNamespace)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: profileTitle)
                            .cyText(.label, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                        Text(verbatim: currentStatus.title)
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(1)
                            .contentTransition(.opacity)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: profileTitle))
            .accessibilityValue(Text(verbatim: currentStatus.title))
            .accessibilityIdentifier("expandableTabBar.profilePill")

            Button {
                toggleStatusMenu()
            } label: {
                ZStack {
                    Circle()
                        .fill(isStatusMenuOpen ? CYDS.Tone.raised : CYDS.Tone.raised.opacity(0.55))
                        .frame(width: 32, height: 32)
                    statusIndicatorDot(size: 11)
                        .matchedGeometryEffect(id: "expandableBar.statusDot", in: morphNamespace)
                }
                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("cy.ds.tabBar.switchStatus"))
            .accessibilityValue(Text(verbatim: currentStatus.title))
            .accessibilityIdentifier("expandableTabBar.statusTrigger")
        }
        .padding(.leading, CYDS.Space.x2 + 2)
        .padding(.trailing, CYDS.Space.x1)
        .frame(maxWidth: .infinity)
        .frame(height: barHeight)
        .background(CYDS.Tone.card.opacity(0.72), in: Capsule())
        .cyGlass(in: Capsule(), id: "expandableBar.profile", namespace: morphNamespace)
        .overlay(
            Capsule().strokeBorder(CYDS.Tone.hairline.opacity(0.5), lineWidth: CYDS.Size.hairline)
        )
        .matchedGeometryEffect(id: "expandableBar.profileSurface", in: morphNamespace)
    }

    // MARK: Status Popover Menu

    private var statusMenuPopover: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        return VStack(spacing: CYDS.Space.x1) {
            ForEach(CYProfilePresenceStatus.allCases) { option in
                statusOptionRow(option)
            }
        }
        .padding(CYDS.Space.x2)
        .frame(width: 176)
        .background(CYDS.Tone.card.opacity(0.88), in: shape)
        .cyGlass(in: shape)
        .overlay(
            shape.strokeBorder(CYDS.Tone.hairline.opacity(0.55), lineWidth: CYDS.Size.hairline)
        )
        .accessibilityIdentifier("expandableTabBar.statusMenu")
    }

    private func statusOptionRow(_ option: CYProfilePresenceStatus) -> some View {
        let isSelected = option == currentStatus
        return Button {
            selectStatus(option)
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                Circle()
                    .fill(option.dotColor)
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(verbatim: option.title)
                    .cyText(.label, weight: isSelected ? .semibold : .regular)
                    .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.control)
            .background(
                isSelected ? CYDS.Tone.raised.opacity(0.85) : Color.clear,
                in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("expandableTabBar.status.\(option.rawValue)")
    }

    // MARK: Avatar & Status Dot Helpers

    private func profileAvatar(size: CGFloat) -> some View {
        Group {
            if let avatarURL {
                CYAsyncImage(url: avatarURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        avatarFallback
                    }
                }
            } else {
                avatarFallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(CYDS.Tone.hairline.opacity(0.6), lineWidth: CYDS.Size.hairline))
        .accessibilityHidden(true)
    }

    private var avatarFallback: some View {
        let initial = String(avatarInitial.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1))
        return ZStack {
            Circle().fill(CYDS.Tone.raised)
            if initial.isEmpty {
                Image(systemName: "person.fill")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            } else {
                Text(verbatim: initial)
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            }
        }
    }

    private func statusIndicatorDot(size: CGFloat) -> some View {
        Circle()
            .fill(currentStatus.dotColor)
            .frame(width: size, height: size)
            .overlay(
                Circle().strokeBorder(CYDS.Tone.bg, lineWidth: 2)
            )
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func tabLabelText(_ item: CYTabBarItem<ID>) -> some View {
        if let verbatim = item.verbatim {
            Text(verbatim: verbatim)
        } else if let key = item.title {
            Text(key)
        }
    }

    // MARK: State Transitions

    private var collapseDragGesture: some Gesture {
        DragGesture(minimumDistance: 16)
            .onEnded { value in
                guard isProfileExpanded else { return }
                if value.translation.height > 20 {
                    collapseAll()
                }
            }
    }

    private func setExpanded(_ expanded: Bool) {
        if let externalExpanded {
            externalExpanded.wrappedValue = expanded
        } else {
            internalExpanded = expanded
        }
    }

    private func expandProfile() {
        morphTick += 1
        withAnimation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion)) {
            setExpanded(true)
        }
    }

    private func toggleStatusMenu() {
        morphTick += 1
        withAnimation(CYFluidSpring.popoverUnfold(reduceMotion: reduceMotion)) {
            isStatusMenuOpen.toggle()
        }
    }

    private func selectStatus(_ newStatus: CYProfilePresenceStatus) {
        statusTick += 1
        if let externalStatus {
            externalStatus.wrappedValue = newStatus
        } else {
            internalStatus = newStatus
        }
        onStatusChange?(newStatus)
        withAnimation(CYFluidSpring.popoverUnfold(reduceMotion: reduceMotion)) {
            isStatusMenuOpen = false
        }
    }

    private func handleOutsideTap() {
        if isStatusMenuOpen {
            withAnimation(CYFluidSpring.popoverUnfold(reduceMotion: reduceMotion)) {
                isStatusMenuOpen = false
            }
        } else if isProfileExpanded {
            collapseAll()
        }
    }

    private func collapseAll() {
        morphTick += 1
        withAnimation(CYFluidSpring.popoverUnfold(reduceMotion: reduceMotion)) {
            isStatusMenuOpen = false
        }
        withAnimation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion)) {
            setExpanded(false)
        }
    }
}

// MARK: - Master Design System v3.0: Unified Semantic Status Tag & Native Green Toggle Row

/// Five-color business status semantics unified across Mini-Program `tokens.wxss`,
/// Revolut Dark standards, and Chengyin iOS (`CYDS.Tone`).
enum CYStatusKind: String, CaseIterable, Hashable, Sendable {
    /// 已通过 / 已核销 / 在线 / 可用 — 翠绿 (`CYDS.Tone.success`)
    case approved
    /// 已完成 / 已购买 / 进行中 — 克莱因蓝 (`CYDS.Tone.info`)
    case completed
    /// 未通过 / 待审核 / 审核中 / 即将过期 — 琥珀橘黄 (`CYDS.Tone.warning`)
    case pending
    /// 已取消 / 已驳回 / 失败 / 危险 — 警示红 (`CYDS.Tone.danger`)
    case canceled
    /// 已结束 / 草稿 / 已过期 — 中性灰 (`CYDS.Tone.neutral`)
    case neutral

    var foregroundColor: Color {
        switch self {
        case .approved: return CYDS.Tone.success
        case .completed: return CYDS.Tone.info
        case .pending: return CYDS.Tone.warning
        case .canceled: return CYDS.Tone.danger
        case .neutral: return CYDS.Tone.neutral
        }
    }

    var defaultLabel: String {
        switch self {
        case .approved: return cyDSDefaultCopy("cy.ds.status.approved", "Approved")
        case .completed: return cyDSDefaultCopy("cy.ds.status.completed", "Completed")
        case .pending: return cyDSDefaultCopy("cy.ds.status.pending", "Not approved")
        case .canceled: return cyDSDefaultCopy("cy.ds.status.canceled", "Canceled")
        case .neutral: return cyDSDefaultCopy("cy.ds.status.neutral", "Ended")
        }
    }
}

/// Unified semantic status badge (`CYStatusKind`) rendered on an inner rounded chip
/// (`CYDS.Radius.inner`, 14% tinted fill + crisp semantic ink + leading status dot).
struct CYSemanticStatusBadge: View {
    let kind: CYStatusKind
    let title: String

    init(_ kind: CYStatusKind, title: String? = nil) {
        self.kind = kind
        self.title = title ?? kind.defaultLabel
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x1 + 2) {
            Circle()
                .fill(kind.foregroundColor)
                .frame(width: 6, height: 6)
            Text(verbatim: title)
                .cyText(.label)
                .foregroundStyle(kind.foregroundColor)
        }
        .padding(.horizontal, CYDS.Space.x2 + 2)
        .padding(.vertical, CYDS.Space.x1)
        .background(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .fill(kind.foregroundColor.opacity(0.14))
        )
    }
}

/// Revolut-style dark grouped switch row that strictly preserves Apple's native green `Toggle`
/// without overriding `.tint(...)`.
struct CYNativeToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: title)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
        }
        .frame(minHeight: CYDS.Size.row)
    }
}
