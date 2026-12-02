import SwiftUI

/// Filter chip (G11 / Design System v2 Tier 3 — Apple Games style).
/// Selected = solid white capsule + black text (or theme look accent inside play);
/// Unselected = ZERO background fill, ZERO border — crisp plain text + optional icon, keeping lists airy and calm.
/// The touch target stays 44 pt.
public struct CYFilterChip: View {
    private let titleKey: LocalizedStringKey?
    private let verbatim: String?
    private let systemImage: String
    private let count: Int?
    private let isSelected: Bool
    private let action: () -> Void

    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        count: Int? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.titleKey = titleKey
        self.verbatim = nil
        self.systemImage = systemImage
        self.count = count
        self.isSelected = isSelected
        self.action = action
    }

    public init(
        verbatim title: String,
        systemImage: String,
        count: Int? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.titleKey = nil
        self.verbatim = title
        self.systemImage = systemImage
        self.count = count
        self.isSelected = isSelected
        self.action = action
    }

    static func tokens(
        isSelected: Bool,
        in palette: CYDomainPalette
    ) -> (foreground: Color, background: Color, countForeground: Color) {
        if isSelected {
            return (palette.actionPrimaryFg, palette.actionPrimaryBg, palette.actionPrimaryFg.opacity(0.85))
        }
        return (palette.textSecondary, .clear, palette.textTertiary)
    }

    public var body: some View {
        let surface = CYDSSurface(look: look)
        let shape = surface.controlShape
        return Button(action: action) {
            HStack(spacing: CYSpacing.xs) {
                if !systemImage.isEmpty {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .accessibilityHidden(true)
                }
                if let verbatim {
                    Text(verbatim: verbatim)
                } else if let titleKey {
                    Text(titleKey)
                }
                if let count {
                    Text(verbatim: "\(count)")
                        .monospacedDigit()
                        .opacity(isSelected ? 0.8 : 0.6)
                }
            }
            .cyText(.label, weight: isSelected ? .semibold : .medium)
            .foregroundStyle(isSelected ? surface.onAccent : surface.text2)
            .padding(.horizontal, isSelected ? CYDS.Space.x4 : CYDS.Space.x2)
            .frame(minHeight: 34)
            .background {
                if isSelected {
                    shape.fill(surface.accent)
                }
            }
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(CYListRowButtonStyle())
        .animation(reduceMotion ? nil : CYMotion.snappy, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Default chip symbols for call sites that had no icon before §6.5. Screen lanes replace them with the
/// mini-program filter's own icon.
enum CYChipIcons {
    static let all = "square.grid.2x2"
    static let generic = "tag"

    /// Home topic filter (`HomeTopicChip` raw values).
    static func homeTopic(_ rawValue: String) -> String {
        switch rawValue {
        case "light": return "figure.walk"
        case "movie": return "film"
        case "hardcore": return "puzzlepiece"
        case "solo": return "person"
        case "shanghai": return "building.2"
        default: return all
        }
    }
}

/// G11 name of the chip.
public typealias CYChip = CYFilterChip

/// Horizontal scrollable category/filter chip rail of `CYChip`s.
public struct CYChipRow<Item: Identifiable>: View where Item.ID == Int {
    private let allTitle: LocalizedStringKey
    private let items: [Item]
    private let name: (Item) -> String
    private let allSystemImage: String
    private let icon: (Item) -> String
    @Binding private var selection: Int?

    /// `icon` returns the SF Symbol of an item's chip; every chip carries one.
    public init(
        allTitle: LocalizedStringKey,
        allSystemImage: String = "square.grid.2x2",
        items: [Item],
        selection: Binding<Int?>,
        icon: @escaping (Item) -> String = { _ in "tag" },
        name: @escaping (Item) -> String
    ) {
        self.allTitle = allTitle
        self.allSystemImage = allSystemImage
        self.items = items
        self._selection = selection
        self.icon = icon
        self.name = name
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYSpacing.sm) {
                CYFilterChip(allTitle, systemImage: allSystemImage, isSelected: selection == nil) {
                    selection = nil
                }
                ForEach(items) { item in
                    CYFilterChip(verbatim: name(item), systemImage: icon(item), isSelected: selection == item.id) {
                        selection = item.id
                    }
                }
            }
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.vertical, CYSpacing.xs)
        }
    }
}

#if DEBUG
private struct CYChipRowPreviewItem: Identifiable { let id: Int; let name: String }

#Preview("CYChipRow dark") {
    CYChipRow(allTitle: "Recommended", items: [CYChipRowPreviewItem(id: 1, name: "Food"), CYChipRowPreviewItem(id: 2, name: "Art")],
              selection: .constant(1)) { $0.name }

}

#Preview("CYChipRow light") {
    CYChipRow(allTitle: "Recommended", items: [CYChipRowPreviewItem(id: 1, name: "Food")], selection: .constant(nil)) { $0.name }

}
#endif
