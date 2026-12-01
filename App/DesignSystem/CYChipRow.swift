import SwiftUI

/// Standalone chip (G11: 32 pt pill drawn by the one button implementation). Also named `CYChip`.
public struct CYFilterChip: View {
    private let titleKey: LocalizedStringKey?
    private let verbatim: String?
    private let systemImage: String?
    private let count: Int?
    private let isSelected: Bool
    private let action: () -> Void

    public init(
        _ titleKey: LocalizedStringKey,
        systemImage: String? = nil,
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
        systemImage: String? = nil,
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
        return (palette.textSecondary, palette.bgElevated, palette.textTertiary)
    }

    /// G11 chip: an S-height (32 pt) pill. Selected = accent fill, unselected = raised fill. Inside theme play
    /// it takes the look's radius, cut and colours. The touch target stays 44 pt.
    public var body: some View {
        Button(action: action) {
            HStack(spacing: CYSpacing.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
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
                }
            }
        }
        .buttonStyle(CYDSButtonStyle(kind: isSelected ? .primary : .secondary, size: .s, fullWidth: false))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// G11 name of the chip.
public typealias CYChip = CYFilterChip

/// Horizontal scrollable category/filter chip rail of `CYChip`s.
public struct CYChipRow<Item: Identifiable>: View where Item.ID == Int {
    private let allTitle: LocalizedStringKey
    private let items: [Item]
    private let name: (Item) -> String
    @Binding private var selection: Int?

    public init(allTitle: LocalizedStringKey, items: [Item], selection: Binding<Int?>, name: @escaping (Item) -> String) {
        self.allTitle = allTitle
        self.items = items
        self._selection = selection
        self.name = name
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYSpacing.sm) {
                CYFilterChip(allTitle, isSelected: selection == nil) {
                    selection = nil
                }
                ForEach(items) { item in
                    CYFilterChip(verbatim: name(item), isSelected: selection == item.id) {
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
