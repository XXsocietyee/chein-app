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
            L18Label(copy: current.copy, style: .footnote, weight: .semibold, align: current.undo ? .leading : .center)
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

/// Back on the left, an optional ⋯ on the right. Over a hero the controls sit in glass circles and the bar turns
/// solid once the hero scrolls away. The inline title fades in when the large title leaves the screen.
struct L18TpmNav: View {
    var title: CheinCopy?
    var showTitle: Bool = true
    var clear: Bool = false
    var solid: Bool = false
    var onBack: () -> Void
    var onMore: (() -> Void)? = nil

    var body: some View {
        ZStack {
            HStack {
                glass(CheinBackButton(action: onBack))
                Spacer(minLength: CheinSpace.side)
                if let onMore {
                    glass(L18IconButton(system: "ellipsis", label: L18Copy.more, action: onMore))
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
            }
            if let title {
                L18Label(copy: title, style: .body, weight: .semibold, align: .center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                    .opacity(showTitle ? 1 : 0)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .frame(minHeight: CheinHit.minimum)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .top)
                .opacity(solid ? 1 : 0)
        }
        .animation(CheinMotion.glass, value: showTitle)
        .animation(CheinMotion.glass, value: solid)
    }

    @ViewBuilder
    private func glass<V: View>(_ view: V) -> some View {
        if clear && !solid {
            view.background(.ultraThinMaterial, in: Circle())
        } else {
            view
        }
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
            L18Label(copy: title, style: .title3, weight: .bold, align: .center)
            if let detail {
                L18Label(copy: detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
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

/// Centered alert over a dimmed page; it pops in with the prototype’s pop spring.
struct L18TpmDialog: View {
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var danger: Bool
    var onConfirm: () -> Void
    var onCancel: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(shown ? 0.72 : 0)
                .ignoresSafeArea()
                .onTapGesture { onCancel() }
            L18DialogCard(
                title: title,
                message: message,
                confirm: confirm,
                cancel: L18Copy.cancel,
                danger: danger,
                onConfirm: onConfirm,
                onCancel: onCancel
            )
            .scaleEffect(shown ? 1 : 1.08)
            .opacity(shown ? 1 : 0)
        }
        .animation(CheinMotion.pop, value: shown)
        .task { shown = true }
        .accessibilityAddTraits(.isModal)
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
            L18Label(copy: title, style: .footnote, weight: .semibold)
                .padding(.bottom, CheinRadius.xs / 2)
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs + 1) {
                    Circle()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs / 2 + 1, height: CheinRadius.xs / 2 + 1)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
                        .accessibilityHidden(true)
                    L18Label(copy: item, style: .footnote, color: CheinColor.textSecondary)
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

/// Key–value row with a hairline on top (`.topic-template-pr-kv`).
struct L18TpmKeyValue: View {
    var key: CheinCopy
    var value: CheinCopy
    var top: Bool = true
    var link: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            L18Label(copy: key, style: .footnote, color: CheinColor.textTertiary)
                .layoutPriority(1)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: value, style: .footnote, align: .trailing)
            if link {
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, CheinRadius.s - 1)
        .frame(minHeight: CheinHit.minimum)
        .overlay(alignment: .top) {
            if top { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
        }
        .contentShape(Rectangle())
    }
}
