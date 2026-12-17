import SwiftUI

// Kits lane (12-17) — mail-style category tabs (iOS Mail categories; Apple Design Resources iOS 26 kit).
// - Only the selected tab shows its label; the others shrink to icons (full title stays the VoiceOver label).
// - The selection pill moves with CheinMotion.glass via matched geometry.
// - `.selection` haptic when the selection changes.
// - With `allID`, tapping the selected tab again switches to "all" (that tab may or may not be in the row).
// - Reduce Motion: the pill and the label width change without travelling (short fade).

/// One tab: a stable id, its title (shown when selected, and the accessibility label) and an SF Symbol.
public struct CheinSegmentedTab<ID: Hashable>: Identifiable {
    public let id: ID
    public let title: String
    public let systemImage: String

    public init(id: ID, title: String, systemImage: String) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
    }
}

/// Mail-style segmented tabs. `selection` is the selected tab's id; `allID` (optional) is what a second tap on the
/// selected tab switches to.
public struct CheinSegmentedTabs<ID: Hashable>: View {
    private let tabs: [CheinSegmentedTab<ID>]
    @Binding private var selection: ID
    private let allID: ID?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pill

    public init(_ tabs: [CheinSegmentedTab<ID>], selection: Binding<ID>, allID: ID? = nil) {
        self.tabs = tabs
        self._selection = selection
        self.allID = allID
    }

    private var motion: Animation {
        reduceMotion ? Animation.easeOut(duration: 0.15) : CheinMotion.glass
    }

    public var body: some View {
        HStack(spacing: 6) {
            ForEach(tabs) { tab in
                tabButton(tab)
            }
        }
        .padding(4)
        .background(CheinColor.secondaryFill.opacity(0.6), in: Capsule())
        .animation(motion, value: selection)
        .cheinHaptic(.selection, trigger: selection)
    }

    @ViewBuilder
    private func tabButton(_ tab: CheinSegmentedTab<ID>) -> some View {
        let isSelected: Bool = tab.id == selection
        Button {
            if isSelected {
                if let allID, allID != tab.id {
                    selection = allID
                }
            } else {
                selection = tab.id
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 15, weight: .semibold))
                if isSelected {
                    Text(tab.title)
                        .font(.chein(.subhead, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize()
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
            .foregroundStyle(isSelected ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, isSelected ? 14 : 12)
            .frame(minWidth: CheinHit.minimum, minHeight: 36)
            .background {
                if isSelected {
                    Capsule()
                        .fill(CheinColor.primaryFill)
                        .matchedGeometryEffect(id: "chein.segmented.pill", in: pill)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(CheinPressStyle(.pill, haptic: false))
        .accessibilityLabel(Text(tab.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Previews

private enum CheinMailDemoTab: Hashable {
    case all
    case primary
    case transactions
    case updates
    case promotions
}

private struct CheinSegmentedDemo: View {
    @State private var selection: CheinMailDemoTab

    init(selection: CheinMailDemoTab) {
        _selection = State(initialValue: selection)
    }

    private let tabs: [CheinSegmentedTab<CheinMailDemoTab>] = [
        CheinSegmentedTab(id: .primary, title: "Primary", systemImage: "person.fill"),
        CheinSegmentedTab(id: .transactions, title: "Transactions", systemImage: "cart.fill"),
        CheinSegmentedTab(id: .updates, title: "Updates", systemImage: "text.bubble.fill"),
        CheinSegmentedTab(id: .promotions, title: "Promotions", systemImage: "megaphone.fill"),
    ]

    var body: some View {
        VStack(spacing: 16) {
            CheinSegmentedTabs(tabs, selection: $selection, allID: .all)
            Text(selection == .all ? "All" : "\(String(describing: selection))")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
    }
}

#Preview("Segmented tabs · primary") {
    CheinSegmentedDemo(selection: .primary)
}

#Preview("Segmented tabs · all (none highlighted)") {
    CheinSegmentedDemo(selection: .all)
}

#Preview("Segmented tabs · last") {
    CheinSegmentedDemo(selection: .promotions)
}
