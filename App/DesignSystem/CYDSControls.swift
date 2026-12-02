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

/// Tier 1 — Apple Games / Moonly iOS 26 tall native Liquid Glass floating bottom tab bar (60 pt).
/// Used for primary section switching on rich detail pages (e.g. Topic Detail: 详情 / 故事 / 路线).
struct CYFloatingGlassTabBar<ID: Hashable>: View {
    private let items: [CYTabBarItem<ID>]
    @Binding private var selection: ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var glassThumb

    init(_ items: [CYTabBarItem<ID>], selection: Binding<ID>) {
        self.items = items
        self._selection = selection
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x1) {
            ForEach(items) { item in
                let isSelected = item.id == selection
                Button {
                    selection = item.id
                } label: {
                    VStack(spacing: 3) {
                        if let systemImage = item.systemImage {
                            Image(systemName: systemImage)
                                .cyText(.cardTitle, weight: isSelected ? .semibold : .regular)
                                .accessibilityHidden(true)
                        }
                        labelText(item)
                            .cyText(.caption, weight: isSelected ? .semibold : .medium)
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.66))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white.opacity(0.18))
                                .matchedGeometryEffect(id: "glassTabThumb", in: glassThumb)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .frame(height: 60)
        .cyGlass(in: Capsule())
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.bottom, CYDS.Space.x2)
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
