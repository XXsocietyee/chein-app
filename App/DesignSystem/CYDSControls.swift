import SwiftUI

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

/// Segmented control: equal-width options in one raised track, the selected one on the accent fill.
/// The track is 44 pt tall; inside theme play it takes the look's radius, cut and colours.
struct CYSegmented<ID: Hashable>: View {
    private let segments: [CYSegment<ID>]
    @Binding private var selection: ID

    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb

    init(_ segments: [CYSegment<ID>], selection: Binding<ID>) {
        self.segments = segments
        self._selection = selection
    }

    var body: some View {
        let surface = CYDSSurface(look: look)
        let shape = surface.controlShape
        return HStack(spacing: 0) {
            ForEach(segments) { segment in
                cell(segment, surface: surface)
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
                .background {
                    if isOn {
                        shape.fill(surface.accent).matchedGeometryEffect(id: "thumb", in: thumb)
                    }
                }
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

    private var barHeight: CGFloat { isMinimized ? 46 : 60 }
    private var itemHeight: CGFloat { isMinimized ? 38 : 52 }
    private var combinedScale: CGFloat {
        let minimizeScale: CGFloat = isMinimized ? 0.86 : 1.0
        let pressScale: CGFloat = (isPressed && !reduceMotion) ? 0.96 : 1.0
        return minimizeScale * pressScale
    }

    var body: some View {
        glassContainer {
            barRow
                .padding(4)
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
        .scaleEffect(combinedScale)
        .simultaneousGesture(scrubGesture)
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.bottom, CYDS.Space.x2)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: selection)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: isMinimized)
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
        HStack(spacing: CYDS.Space.x1) {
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
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.66))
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
                .fill(Color.white.opacity(0.18))
                .glassEffect(.regular.interactive(), in: Capsule())
                .glassEffectID("glassTabThumb", in: glassThumb)
                .matchedGeometryEffect(id: "glassTabThumb", in: glassThumb)
        } else {
            Capsule()
                .fill(Color.white.opacity(0.18))
                .matchedGeometryEffect(id: "glassTabThumb", in: glassThumb)
        }
        #else
        Capsule()
            .fill(Color.white.opacity(0.18))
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
    @Namespace private var underline

    init(_ items: [CYTabBarItem<ID>], selection: Binding<ID>) {
        self.items = items
        self._selection = selection
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x5) {
            ForEach(items) { item in
                let isSelected = item.id == selection
                Button {
                    selection = item.id
                } label: {
                    VStack(spacing: CYDS.Space.x1) {
                        labelText(item)
                            .cyText(.bodyMedium, weight: isSelected ? .semibold : .regular)
                            .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text3)
                            .lineLimit(1)
                        ZStack {
                            Color.clear.frame(height: 2)
                            if isSelected {
                                Capsule()
                                    .fill(CYDS.Tone.text)
                                    .frame(height: 2)
                                    .matchedGeometryEffect(id: "textTabUnderline", in: underline)
                            }
                        }
                    }
                    .padding(.vertical, CYDS.Space.x2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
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

/// Revolut-style dark rounded input capsule:
/// - Floating label when focused or non-empty
/// - Brightens from `CYDS.Tone.card` to `CYDS.Tone.raised` on focus
/// - Crimson danger tint + inline `! error` caption on validation error
/// - Trailing clear `×` button & optional character counter (`11/50`)
struct CYRevolutField: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var helper: String? = nil
    var errorMessage: String? = nil
    var maxLength: Int? = nil
    var keyboard: UIKeyboardType = .default

    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasError: Bool {
        if let errorMessage, !errorMessage.isEmpty { return true }
        return false
    }

    private var fieldFill: Color {
        if hasError { return CYDS.Tone.danger.opacity(0.20) }
        return isFocused ? CYDS.Tone.raised : CYDS.Tone.card
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(spacing: CYDS.Space.x2) {
                VStack(alignment: .leading, spacing: 2) {
                    if isFocused || !text.isEmpty {
                        Text(verbatim: label)
                            .cyText(.caption)
                            .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text3)
                            .transition(.opacity)
                    }
                    TextField(
                        "",
                        text: $text,
                        prompt: Text(verbatim: (isFocused || !text.isEmpty) ? placeholder : label)
                            .foregroundStyle(CYDS.Tone.text3)
                    )
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .keyboardType(keyboard)
                    .focused($isFocused)
                }
                if isFocused && !text.isEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text3)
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

            HStack(spacing: CYDS.Space.x2) {
                if let errorMessage, !errorMessage.isEmpty {
                    Label {
                        Text(verbatim: errorMessage)
                    } icon: {
                        Image(systemName: "exclamationmark.circle")
                            .accessibilityHidden(true)
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                } else if let helper, !helper.isEmpty {
                    Text(verbatim: helper)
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

/// Revolut-style multi-line 4-state text area (empty dark → focused bright + floating label → crimson error + char count).
struct CYRevolutTextArea: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var helper: String? = nil
    var errorMessage: String? = nil
    var maxLength: Int? = nil
    var minHeight: CGFloat = 112

    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasError: Bool {
        if let errorMessage, !errorMessage.isEmpty { return true }
        if let maxLength, text.count > maxLength { return true }
        return false
    }

    private var fieldFill: Color {
        if hasError { return CYDS.Tone.danger.opacity(0.20) }
        return isFocused ? CYDS.Tone.raised : CYDS.Tone.card
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: label)
                    .cyText(.caption)
                    .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text3)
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

            HStack(spacing: CYDS.Space.x2) {
                if let errorMessage, !errorMessage.isEmpty {
                    Label {
                        Text(verbatim: errorMessage)
                    } icon: {
                        Image(systemName: "exclamationmark.circle")
                            .accessibilityHidden(true)
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                } else if let helper, !helper.isEmpty {
                    Text(verbatim: helper)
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

/// Tactile avatar-bubble participant / invite picker (`@trymarked`):
/// - Animated horizontal Selected Avatar Tray at top (`.scale.combined(with: .opacity)` spring, tap to remove)
/// - Dark `CYRevolutField` search bar filtering candidates
/// - Selectable dark candidate rows (`CYDS.Tone.card`) with animated checkmark circle
/// - Floating bottom 52 pt solid white pill CTA (`发送邀请 (N)` / `确认选择`)
struct CYParticipantInvitePicker: View {
    let candidates: [CYInviteCandidate]
    @Binding var selectedIDs: Set<String>
    var searchLabel: String = "搜索参与者"
    var searchPlaceholder: String = "输入姓名或角色"
    var confirmTitle: String = "发送邀请"
    var emptyConfirmTitle: String = "确认选择"
    let onConfirm: ([CYInviteCandidate]) -> Void

    @State private var query = ""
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

    var body: some View {
        VStack(spacing: 0) {
            if !selectedCandidates.isEmpty {
                selectedAvatarTray
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            CYRevolutField(
                label: searchLabel,
                text: $query,
                placeholder: searchPlaceholder
            )
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x3)

            ScrollView {
                LazyVStack(spacing: CYDS.Space.x2) {
                    ForEach(filteredCandidates) { candidate in
                        candidateRow(candidate)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Size.button + CYDS.Space.x8)
            }
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider()
                    .overlay(CYDS.Tone.hairline)
                Button {
                    onConfirm(selectedCandidates)
                } label: {
                    Text(verbatim: ctaTitle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
                .disabled(selectedIDs.isEmpty)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x3)
            }
            .background(CYDS.Tone.bg)
        }
        .animation(reduceMotion ? nil : CYMotion.snappy, value: selectedIDs)
        .sensoryFeedback(.selection, trigger: selectedIDs.count)
    }

    private var selectedAvatarTray: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x3) {
                ForEach(selectedCandidates) { candidate in
                    selectedBubble(candidate)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
    }

    private func selectedBubble(_ candidate: CYInviteCandidate) -> some View {
        Button {
            toggle(candidate.id)
        } label: {
            VStack(spacing: CYDS.Space.x1) {
                ZStack(alignment: .topTrailing) {
                    avatarCircle(candidate, size: 48)
                    Image(systemName: "xmark")
                        .cyText(.micro, weight: .bold)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .frame(width: 18, height: 18)
                        .background(CYDS.Tone.accent, in: Circle())
                        .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: 1.5))
                        .offset(x: 3, y: -3)
                        .accessibilityHidden(true)
                }
                Text(verbatim: candidate.name)
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
                    .frame(maxWidth: 56)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(candidate.name)"))
    }

    private func candidateRow(_ candidate: CYInviteCandidate) -> some View {
        let isSelected = selectedIDs.contains(candidate.id)
        return Button {
            toggle(candidate.id)
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                avatarCircle(candidate, size: 44)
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
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .background(
                isSelected ? CYDS.Tone.raised : CYDS.Tone.card,
                in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(CYListRowButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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

    private func toggle(_ id: String) {
        withAnimation(reduceMotion ? nil : CYMotion.snappy) {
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
    var tint: Color = Color.white.opacity(0.08)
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
            shape.strokeBorder(borderColor ?? Color.white.opacity(0.18), lineWidth: borderColor == nil ? 1 : 1.5)
        )
    }
}

/// Tinted glass capsule action pill used inside `CYGlassConfigRow` and `CYGlassTimelineNode`.
struct CYGlassActionPill: View {
    let title: LocalizedStringKey?
    let verbatim: String?
    var systemImage: String? = nil
    var tint: Color = Color.white.opacity(0.16)
    var foreground: Color = CYDS.Tone.text

    init(_ title: LocalizedStringKey, systemImage: String? = nil, tint: Color = Color.white.opacity(0.16), foreground: Color = CYDS.Tone.text) {
        self.title = title
        self.verbatim = nil
        self.systemImage = systemImage
        self.tint = tint
        self.foreground = foreground
    }

    init(verbatim: String, systemImage: String? = nil, tint: Color = Color.white.opacity(0.16), foreground: Color = CYDS.Tone.text) {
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
            Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
        )
    }
}

/// Trip Way pill-capsule configuration row (`[Icon + Label | Tinted Action Pill]`, `minHeight: 54`).
struct CYGlassConfigRow<Trailing: View>: View {
    let systemImage: String
    let title: LocalizedStringKey?
    let verbatimTitle: String?
    var subtitle: String? = nil
    var tint: Color = Color.white.opacity(0.08)
    @ViewBuilder let trailing: () -> Trailing

    init(
        systemImage: String,
        title: LocalizedStringKey,
        subtitle: String? = nil,
        tint: Color = Color.white.opacity(0.08),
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
        tint: Color = Color.white.opacity(0.08),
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
            Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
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
    var tint: Color = Color.white.opacity(0.10)
    var actionTitle: String? = nil
    var actionID: String? = nil
    var onAction: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    init(
        ordinal: Int,
        title: String,
        subtitle: String? = nil,
        isLast: Bool = false,
        tint: Color = Color.white.opacity(0.10),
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
        tint: Color = Color.white.opacity(0.10),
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
                        .fill(Color.white.opacity(0.18))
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
            Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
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
                                    .fill(Color.white.opacity(0.20))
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
            Capsule().strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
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
                    Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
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
