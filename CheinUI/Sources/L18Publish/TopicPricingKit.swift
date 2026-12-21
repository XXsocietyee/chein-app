import SwiftUI
import CheinDesign

/// Shared pieces for the topic pricing and merchant pages (prototype: topic-template/topic.js, _common.js, proto.js).
/// Toasts rise from the bottom for 1.6 s; undo toasts stay 4 s. Segments slide a thumb; tabs slide an underline.

enum L18TpmCopy {
    static let undo = CheinCopy(zh: "撤销", en: "Undo")
    static let restored = CheinCopy(zh: "已恢复", en: "Restored")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let backPrevious = CheinCopy(zh: "返回上一页", en: "Back to previous page")
    static let login = CheinCopy(zh: "登录", en: "Log in")
}

// MARK: - Merchant side (light)

/// Merchant side is always light (OWNER-DECISIONS #12; proto zzz-r2-1219f-a.js marks topic-pricing,
/// topic-pricing-partner, topic-merchant-info and topic-merchant-apply "merchant, light"). The pricing and merchant
/// files alias `CheinColor` to this, so every role below is the light merchant value of the one palette.
enum L18TpmInk {
    private static let m = CheinPalette.merchant
    static let accent = m.accent
    static let destructive = m.destructive
    static let ground = m.ground
    static let surface = m.surface
    static let sheet = m.sheet
    static let raised = m.raised
    static let strong = m.strong
    static let fieldError = m.fieldError
    static let separator = m.separator
    static let placeholder = m.placeholder
    static let primaryFill = m.primaryFill
    static let primaryText = m.primaryText
    static let secondaryFill = m.systemFillStrong
    static let systemFill = m.systemFill
    static let success = m.success
    static let warning = m.warning
    static let sealInk = m.seal
    static let textPrimary = m.textPrimary
    static let textSecondary = m.textSecondary
    static let textTertiary = m.textTertiary
    /// r2 split bar partner part (`--r2-gold` on light): the merchant amber.
    static let gold = m.warning
}

private typealias CheinColor = L18TpmInk

extension View {
    /// The merchant page root: light palette, light system chrome, light ground.
    func l18TpmMerchant() -> some View {
        // 12-20 parity: a page pushed inside the player stack kept the stack's dark appearance (white large title,
        // white status bar, dark-skinned segmented control and slider on the light ground). Pin this page's own
        // environment and its navigation bar to light as well; the preferred scheme alone loses to the dark root.
        cheinMerchantSide()
            .environment(\.colorScheme, .light)
            .l18TpmLightBar()
    }

    @ViewBuilder fileprivate func l18TpmLightBar() -> some View {
        #if os(iOS)
        // 12-21 parity: the bar's scheme only takes effect with a visible bar background (the round-1 shots still
        // had a white large title, white back chevron and white status bar). The bar is painted in the page's own
        // ground, so it reads as the same paper while the title, back button and status bar switch to dark ink.
        toolbarBackground(L18TpmInk.ground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
        #else
        self
        #endif
    }

    /// A merchant sheet's own light ground (the lane stage host paints the player ground underneath).
    /// The fill runs past the content's bottom so a fitted or medium sheet shows no player ground below it.
    func l18TpmSheetGround() -> some View {
        frame(maxWidth: .infinity, alignment: .top)
            .background(alignment: .top) {
                L18TpmInk.ground
                    .frame(height: 2400)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            }
            .cheinMerchantSide()
    }
}

/// `L18Label` with the merchant ink as its default colour.
struct L18TpmLabel: View {
    @Environment(\.cheinLang) private var lang
    var copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight? = nil
    var color: Color = L18TpmInk.textPrimary
    var align: TextAlignment = .leading

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `L18Req` in merchant ink: label plus a red asterisk.
struct L18TpmReq: View {
    var copy: CheinCopy
    var style: CheinTextStyle = .footnote
    var weight: Font.Weight? = .semibold
    var color: Color = L18TpmInk.textSecondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            L18TpmLabel(copy: copy, style: style, weight: weight, color: color)
            Text("*")
                .font(.chein(style, weight: .bold))
                .foregroundStyle(L18TpmInk.destructive)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// r2 `R.sec`: a bold section title with an optional accent action on the right.
struct L18TpmSection: View {
    var title: CheinCopy
    var trailing: CheinCopy? = nil
    var trailingInk: Color = L18TpmInk.accent
    var onTrailing: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            L18TpmLabel(copy: title, style: .title3, weight: .bold)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                if let onTrailing {
                    Button(action: onTrailing) {
                        L18TpmLabel(copy: trailing, style: .subhead, weight: .semibold, color: trailingInk)
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L18PressStyle())
                } else {
                    L18TpmLabel(copy: trailing, style: .subhead, weight: .semibold, color: trailingInk)
                }
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }
}

/// r2 `R.kv` / `R.list` container: one white card, rows separated by inset hairlines.
struct L18TpmGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(L18TpmInk.surface, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// Hairline between rows of an `L18TpmGroup`, inset to the row text.
struct L18TpmRule: View {
    var inset: CGFloat = CheinSpace.side

    var body: some View {
        Rectangle()
            .fill(L18TpmInk.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// r2 `R.list` row: icon square or picture, title, grey sub, chevron.
struct L18TpmListRow<Leading: View>: View {
    var title: CheinCopy
    var sub: CheinCopy? = nil
    var chevron: Bool = true
    @ViewBuilder var leading: () -> Leading

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            leading()
            VStack(alignment: .leading, spacing: 2) {
                L18TpmLabel(copy: title, style: .body, weight: .semibold)
                if let sub {
                    L18TpmLabel(copy: sub, style: .subhead, color: L18TpmInk.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L18TpmInk.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 6, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// r2 row icon: a 40 pt rounded square on the system fill.
struct L18TpmRowIcon: View {
    var system: String

    var body: some View {
        Image(systemName: system)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(L18TpmInk.textPrimary)
            .frame(width: 40, height: 40)
            .background(L18TpmInk.raised, in: CheinRadius.continuous(CheinRadius.xs + 2))
            .accessibilityHidden(true)
    }
}

/// `L18GateButton` on the merchant capsule: dims until ready; a tap while not ready reports what is missing.
struct L18TpmGateButton: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var ready: Bool
    var missing: CheinCopy
    var action: () -> Void
    var onMissing: (CheinCopy) -> Void

    var body: some View {
        CheinCapsuleButton(title.text(lang), haptic: ready ? .success : .warning) {
            if ready { action() } else { onMissing(missing) }
        }
        .opacity(ready ? 1 : 0.4)
        .accessibilityHint(ready ? Text(title.text(lang)) : Text(missing.text(lang)))
    }
}

/// `L18Stepper` in merchant ink.
struct L18TpmStepper: View {
    @Environment(\.cheinLang) private var lang
    @Binding var value: Int
    var range: ClosedRange<Int>
    var label: CheinCopy
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            step(down: true)
            Text("\(value)")
                .font(.chein(.subhead, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(L18TpmInk.textPrimary)
                .frame(minWidth: 36)
                .multilineTextAlignment(.center)
                .contentTransition(.numericText(value: Double(value)))
            step(down: false)
        }
        .background(L18TpmInk.raised, in: CheinRadius.continuous(CheinRadius.xs))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(.selection, trigger: taps)
    }

    private func step(down: Bool) -> some View {
        let atEnd = down ? value <= range.lowerBound : value >= range.upperBound
        return Button {
            guard !atEnd else { return }
            value += down ? -1 : 1
            taps += 1
        } label: {
            Text(down ? "−" : "+")
                .font(.chein(.title3, weight: .medium))
                .frame(minWidth: 36, minHeight: 32)
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(L18PressStyle())
        .foregroundStyle(L18TpmInk.textPrimary)
        .disabled(atEnd)
        .opacity(atEnd ? 0.3 : 1)
        .accessibilityLabel(Text(down
            ? CheinCopy(zh: "减少\(label.zh)", en: "Reduce \(label.en)").text(lang)
            : CheinCopy(zh: "增加\(label.zh)", en: "Increase \(label.en)").text(lang)))
    }
}

/// `L18SheetHeader` in merchant ink: Close leading (UI-STANDARD §4.2), the title after it.
struct L18TpmSheetHeader: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button(action: onClose) {
                L18TpmLabel(copy: L18Copy.close, style: .body, weight: .medium, color: L18TpmInk.accent)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle())
            L18TpmLabel(copy: title, style: .title3, weight: .bold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
    }
}

// MARK: - Toast

struct L18TpmToastItem: Identifiable, Equatable {
    let id = UUID()
    var copy: CheinCopy
    var undo: Bool = false
}

struct L18TpmToastHost: ViewModifier {
    @Binding var item: L18TpmToastItem?
    var bottom: CGFloat
    var onUndo: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var undoTaps = 0

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                ZStack {
                    if let current = item {
                        toast(current)
                            .id(current.id)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.bottom, bottom)
                .animation(CheinMotion.pop, value: item?.id)
            }
            .task(id: item?.id) {
                guard let current = item else { return }
                let wait: UInt64 = current.undo ? UInt64(CheinUndo.window * 1_000_000_000) : 1_600_000_000
                try? await Task.sleep(nanoseconds: wait)
                guard !Task.isCancelled, item?.id == current.id else { return }
                item = nil
            }
            .cheinHaptic(.light, trigger: undoTaps)
    }

    private func toast(_ current: L18TpmToastItem) -> some View {
        HStack(spacing: CheinRadius.s) {
            L18TpmLabel(copy: current.copy, style: .footnote, weight: .semibold, align: current.undo ? .leading : .center)
            if current.undo {
                Button {
                    undoTaps += 1
                    onUndo()
                    item = L18TpmToastItem(copy: L18TpmCopy.restored)
                } label: {
                    Text(L18TpmCopy.undo.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum - CheinRadius.s)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18PressStyle())
            }
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, current.undo ? CheinRadius.xs : CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

extension View {
    func l18TpmToast(_ item: Binding<L18TpmToastItem?>, bottom: CGFloat = CheinSpace.sectionTop, onUndo: @escaping () -> Void = {}) -> some View {
        modifier(L18TpmToastHost(item: item, bottom: bottom, onUndo: onUndo))
    }

    /// Reports this view's top edge inside a named scroll space.
    func l18TpmTrackOffset(in space: String) -> some View {
        background(
            GeometryReader { geo in
                Color.clear.preference(key: L18TpmOffsetKey.self, value: geo.frame(in: .named(space)).minY)
            }
        )
    }
}

struct L18TpmOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

extension AnyTransition {
    /// `.topic-template-insert`: rise 10 pt and grow from 0.97. `.topic-template-out`: slide 24 pt left and fade.
    static var l18TpmInsert: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: CheinRadius.xs)).combined(with: .scale(scale: 0.97)),
            removal: .opacity.combined(with: .offset(x: -CheinSpace.titleToContent))
        )
    }
}

// MARK: - Navigation bar

/// The pricing pages' chrome on the system bar: the title (inline unless `large`), the lane back only where there is
/// no system back, and the ellipsis menu.
struct L18TpmNavBar: ViewModifier {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    var title: CheinCopy?
    var large = false
    var onBack: () -> Void
    var onMore: (() -> Void)?

    func body(content: Content) -> some View {
        content
            // 12-21 pairs: under the app's dark root the system large title of a merchant (light) page rendered in the
            // player ink — invisible on the light ground. The heading is drawn in the page's own ink under the bar
            // (same 34 pt bold position as the large title); the bar keeps only back / ··· and an empty title.
            .safeAreaInset(edge: .top, spacing: 0) {
                if large, let title {
                    L18TpmLabel(copy: title, style: .largeTitle, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.xs)
                        .background(L18TpmInk.ground)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .navigationTitle(large ? "" : (title?.text(lang) ?? ""))
            .l18TitleMode(large: false)
            .toolbar {
                if !hasSystemBack {
                    ToolbarItem(placement: .l18Lead) { L18TpmBackButton(action: onBack) }
                }
                if let onMore {
                    ToolbarItem(placement: .l18Trail) {
                        L18IconButton(system: "ellipsis", label: L18Copy.more, action: onMore)
                    }
                }
            }
    }
}

/// The kit back chevron (`CheinBackButton`) in merchant ink: the kit button is fixed to the player ink, which drew a
/// pale chevron on the light bar. Same toolbar item, hit target, label and haptic.
struct L18TpmBackButton: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSystemBack) private var systemBack
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        if !systemBack {
            Button {
                taps += 1
                action()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.chein(.body, weight: .semibold))
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(L18TpmInk.textPrimary)
            .accessibilityLabel(Text(CheinCopy(zh: "返回", en: "Back").text(lang)))
            .accessibilityIdentifier("nav.back")
            .cheinHaptic(.selection, trigger: taps)
        }
    }
}

extension View {
    func l18TpmNav(_ title: CheinCopy?, large: Bool = false, onBack: @escaping () -> Void, onMore: (() -> Void)? = nil) -> some View {
        modifier(L18TpmNavBar(title: title, large: large, onBack: onBack, onMore: onMore))
    }
}

// MARK: - Controls

/// iOS segmented control (native.js `.topic-template-pr-seg`): 8 pt track, grey thumb that slides between items.
struct L18TpmSegment: View {
    var items: [CheinCopy]
    @Binding var selection: Int
    var enabled: Bool = true
    @Environment(\.cheinLang) private var lang
    @Namespace private var thumb
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                Button {
                    guard enabled, selection != index else { return }
                    taps += 1
                    withAnimation(CheinMotion.glass) { selection = index }
                } label: {
                    Text(items[index].text(lang))
                        .font(.chein(.footnote, weight: selection == index ? .semibold : .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum - CheinRadius.xs)
                        .background {
                            if selection == index {
                                CheinRadius.continuous(CheinRadius.xs)
                                    .fill(CheinColor.textTertiary)
                                    .padding(.horizontal, CheinRadius.xs / 4)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .padding(.vertical, CheinRadius.xs / 2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == index ? .isSelected : [])
            }
        }
        .background {
            CheinRadius.continuous(CheinRadius.xs)
                .fill(CheinColor.secondaryFill)
                .padding(.vertical, CheinRadius.xs / 4)
        }
        // Prototype: the saved state locks the control but does not dim it.
        .allowsHitTesting(enabled)
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `tt.tabs`: equal-width labels over a hairline with a 2 pt underline that slides to the chosen tab.
struct L18TpmTabs: View {
    var items: [CheinCopy]
    @Binding var selection: Int
    @Environment(\.cheinLang) private var lang
    @Namespace private var line
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let on = selection == index
                Button {
                    guard !on else { return }
                    taps += 1
                    withAnimation(CheinMotion.glass) { selection = index }
                } label: {
                    Text(items[index].text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if on {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(height: CheinRadius.xs / 4)
                                    .padding(.horizontal, CheinSpace.side)
                                    .matchedGeometryEffect(id: "line", in: line)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(CheinColor.secondaryFill).frame(height: 1)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `tt.bar`: sticky glass bar along the bottom with a hairline on top.
struct L18TpmBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            content()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(CheinColor.secondaryFill).frame(height: 1)
        }
    }
}

/// A white pill whose label turns into a spinner while the request runs (`.btn.primary.busy`).
struct L18TpmBusyPill: View {
    var label: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ProgressView()
            .tint(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .accessibilityLabel(label.text(lang))
            .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Small pill used for card actions (`.btn.small`). Primary is white; secondary is grey; `on` shows a check.
struct L18TpmSmallButton: View {
    var title: CheinCopy
    var primary: Bool = false
    var on: Bool = false
    var fill: Bool = false
    var haptic: CheinHaptic = .medium
    var action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs / 2) {
                if on {
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .accessibilityHidden(true)
                }
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: !fill, vertical: true)
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: CheinHit.minimum)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .overlay {
                if on { Capsule().strokeBorder(CheinColor.textPrimary, lineWidth: 1) }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(L18PressStyle(scale: 0.97))
        .accessibilityAddTraits(on ? .isSelected : [])
        .cheinHaptic(haptic, trigger: taps)
    }
}

// MARK: - States

/// `P.ui.stateBox`: icon disc, title, detail and one pill. A retry pill spins for 0.9 s before it reloads.
struct L18TpmStateBox: View {
    var icon: String
    var title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var busyRetry: Bool = false
    var secondary: CheinCopy? = nil
    var onAction: () -> Void = {}
    var onSecondary: () -> Void = {}
    @Environment(\.cheinLang) private var lang
    @State private var busy = false
    @State private var taps = 0
    @State private var done = 0

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: icon)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            L18TpmLabel(copy: title, style: .title3, weight: .bold, align: .center)
            if let detail {
                L18TpmLabel(copy: detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
            }
            if let action {
                Button {
                    guard !busy else { return }
                    taps += 1
                    if busyRetry {
                        busy = true
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 900_000_000)
                            busy = false
                            done += 1
                            onAction()
                        }
                    } else {
                        onAction()
                    }
                } label: {
                    ZStack {
                        Text(action.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView().tint(CheinColor.primaryText)
                        }
                    }
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.titleToContent)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L18PressStyle())
                .padding(.top, CheinRadius.xs)
                .cheinHaptic(.medium, trigger: taps)
                .cheinHaptic(.success, trigger: done)
            }
            if let secondary {
                L18TpmSmallButton(title: secondary, haptic: .selection, action: onSecondary)
            }
        }
        .padding(.vertical, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinSpace.sectionTop + CheinRadius.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .transition(.l18TpmInsert)
    }
}

/// `.sk` block. `ratio` is the share of the row's width.
struct L18TpmSkeletonBlock: View {
    var height: CGFloat
    var ratio: CGFloat = 1
    var radius: CGFloat = CheinRadius.card

    var body: some View {
        GeometryReader { geo in
            CheinRadius.continuous(radius)
                .fill(CheinColor.surface)
                .frame(width: geo.size.width * ratio, height: height)
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Dialog

/// System alert (A).
struct L18TpmDialog: View {
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var danger: Bool
    var onConfirm: () -> Void
    var onCancel: () -> Void

    var body: some View {
        L18DialogCard(
            title: title,
            message: message,
            confirm: confirm,
            cancel: L18Copy.cancel,
            danger: danger,
            onConfirm: onConfirm,
            onCancel: onCancel
        )
    }
}

// MARK: - Sheet heading

/// Wrapping row. Unlike a plain flow it offers each item the full width, so a long chip wraps its text.
struct L18TpmWrap: Layout {
    var spacing: CGFloat = CheinRadius.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            row = max(row, size.height)
            x += size.width + spacing
            widest = max(widest, x - spacing)
        }
        let finite = proposal.width.map { $0.isFinite ? $0 : widest } ?? widest
        return CGSize(width: finite, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

/// `.topic-template-tpd-inc`: a bold line over dotted items in a raised box.
struct L18TpmBullets: View {
    var title: CheinCopy
    var items: [CheinCopy]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L18TpmLabel(copy: title, style: .footnote, weight: .semibold)
                .padding(.bottom, CheinRadius.xs / 2)
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs + 1) {
                    Circle()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs / 2 + 1, height: CheinRadius.xs / 2 + 1)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
                        .accessibilityHidden(true)
                    L18TpmLabel(copy: item, style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.vertical, CheinRadius.xs / 2 + 1)
            }
        }
        .padding(.vertical, CheinRadius.s + 2)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }
}

/// r2 `R.kv` row: key left in ink, value right in grey, an inset hairline on top. Lives inside an `L18TpmGroup`.
struct L18TpmKeyValue: View {
    var key: CheinCopy
    var value: CheinCopy
    var top: Bool = true
    var link: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            L18TpmLabel(copy: key, style: .body)
                .layoutPriority(1)
            Spacer(minLength: CheinSpace.side)
            L18TpmLabel(copy: value, style: .body, color: L18TpmInk.textSecondary, align: .trailing)
            if link {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L18TpmInk.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.fieldHeight - 6)
        .overlay(alignment: .top) {
            if top { L18TpmRule() }
        }
        .contentShape(Rectangle())
    }
}
