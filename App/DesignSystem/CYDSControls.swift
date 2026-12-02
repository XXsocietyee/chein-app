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
                                .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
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
        .shadow(color: Color.black.opacity(0.32), radius: 18, y: 8)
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
                            .font(.system(size: 20, weight: .medium))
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
