import SwiftUI

/// Mini `square/components/cy/popover` (T5 capsule): anchored next to the trigger, never centred,
/// never full width, no dimming, no title, no close button; a tap outside dismisses.
/// Native: a compact-adapted popover anchored to the trigger's bounds, so it stays a capsule on iPhone.
struct CYAnchoredMenuItem: Identifiable, Equatable {
    let id: String
    let title: LocalizedStringKey
    var tableName: String? = nil
    var systemImage: String? = nil
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

private struct CYAnchoredMenuModifier: ViewModifier {
    @Binding var isPresented: Bool
    let items: [CYAnchoredMenuItem]
    let onPick: (String) -> Void

    func body(content: Content) -> some View {
        content.popover(isPresented: $isPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Divider().overlay(CYColor.borderSubtle) }
                    Button {
                        isPresented = false
                        onPick(item.id)
                    } label: {
                        HStack(spacing: CYSpacing.sm) {
                            if let symbol = item.systemImage { Image(systemName: symbol).font(CYTypography.label) }
                            Text(item.title, tableName: item.tableName).cyText(.bodyMedium)
                        }
                        .foregroundStyle(CYColor.textPrimary)
                        .padding(.horizontal, CYSpacing.lg)
                        .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cyPressable)
                    .accessibilityIdentifier("cy.anchoredMenu.\(item.id)")
                }
            }
            .padding(.vertical, CYSpacing.xs)
            .fixedSize()
            .background(CYDomainPalette(.player).sheetGlass)
            .modifier(CYDropdownGrow())
            .presentationCompactAdaptation(.popover)
            .cyPlayerSheetGlass()
        }
    }
}

/// cloud-1209 springs item 6: the menu grows out of its trigger, 0.9 wide by 0.6 tall to full size from the top edge
/// (the arrow side, where the trigger is), on the standard spring. Leaving is the popover's own fade.
/// Reduce Motion: it shows at full size.
private struct CYDropdownGrow: ViewModifier {
    @QuestifyReduceMotion private var reduceMotion
    @State private var grown = false

    func body(content: Content) -> some View {
        let full = grown || reduceMotion
        content
            .scaleEffect(x: full ? 1 : 0.9, y: full ? 1 : 0.6, anchor: .top)
            .onAppear {
                guard !grown, !reduceMotion else { return }
                withAnimation(CYMotion.Strength.standard.animation) { grown = true }
            }
    }
}

extension View {
    /// Attach to the trigger itself (the avatar), not to the page; with no items nothing is shown.
    func cyAnchoredMenu(isPresented: Binding<Bool>, items: [CYAnchoredMenuItem], onPick: @escaping (String) -> Void) -> some View {
        modifier(CYAnchoredMenuModifier(isPresented: isPresented, items: items, onPick: onPick))
    }
}
