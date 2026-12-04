import SwiftUI

/// The map home's bottom panel (P-034). A system `.sheet` is presented above the `TabView` and hides the
/// tab bar, so the panel lives inside the 漫游 tab, as in Find My: the Apple Maps detents
/// (`RoamMapHomeModel.detents`), a drag indicator, and the map stays interactive above it. The tab bar
/// is never covered and the other tabs stay one tap away.
/// No custom look: system background, system drag-indicator shape, system spring.
@MainActor struct RoamMapHomePanel<Content: View>: View {
    @Binding var detent: PresentationDetent
    /// Height of the tab's safe area (status bar to tab bar).
    let available: CGFloat
    /// P-035: the peek height already scaled for the current Dynamic Type size.
    var peekHeight: CGFloat = RoamMapHomeModel.peekHeight
    @ViewBuilder let content: () -> Content

    @State private var dragTranslation: CGFloat = 0
    @State private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Detent change: the system spring, or a short ease under Reduce Motion (no overshoot).
    private var settle: Animation { reduceMotion ? CYMotion.fade : .snappy }

    private var restingHeight: CGFloat { RoamMapHomePanelMetrics.height(of: detent, available: available, peek: peekHeight) }
    private var currentHeight: CGFloat {
        let full = RoamMapHomePanelMetrics.height(of: .large, available: available, peek: peekHeight)
        return min(full, max(RoamMapHomePanelMetrics.height(of: RoamMapHomeModel.peek, available: available, peek: peekHeight), restingHeight - dragTranslation))
    }

    var body: some View {
        VStack(spacing: 0) {
            dragIndicator
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: currentHeight, alignment: .top)
        .frame(maxWidth: .infinity)
        .background {
            let shape = UnevenRoundedRectangle(topLeadingRadius: CYDS.Radius.sheet, topTrailingRadius: CYDS.Radius.sheet, style: .continuous)
            shape
                .fill(CYDS.Tone.bg)
                .overlay(shape.strokeBorder(CYDS.Tone.hairline.opacity(0.4), lineWidth: CYDS.Size.hairline))
                .ignoresSafeArea(edges: .bottom)
        }
        .animation(isDragging ? nil : settle, value: detent)
    }

    /// The sheet grabber: drag between detents; VoiceOver swipes up / down to change the detent.
    private var dragIndicator: some View {
        Capsule()
            .fill(.tertiary)
            .frame(width: 36, height: 5)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        isDragging = true
                        dragTranslation = value.translation.height
                    }
                    .onEnded { value in
                        let target = restingHeight - value.predictedEndTranslation.height
                        let next = nearestDetent(to: target)
                        isDragging = false
                        withAnimation(settle) {
                            dragTranslation = 0
                            detent = next
                        }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(Text("nativeR2.mapHome.panel.handle"))
            .accessibilityValue(Text(detentValueKey))
            .accessibilityAdjustableAction { direction in
                if direction == .increment { step(by: 1) } else if direction == .decrement { step(by: -1) }
            }
            .accessibilityIdentifier("roam.mapHome.panel.handle")
    }

    private var detentValueKey: LocalizedStringKey {
        if detent == .large { return "nativeR2.mapHome.panel.large" }
        if detent == .medium { return "nativeR2.mapHome.panel.medium" }
        return "nativeR2.mapHome.panel.peek"
    }

    private func nearestDetent(to height: CGFloat) -> PresentationDetent {
        RoamMapHomeModel.detents.min { lhs, rhs in
            abs(RoamMapHomePanelMetrics.height(of: lhs, available: available, peek: peekHeight) - height)
                < abs(RoamMapHomePanelMetrics.height(of: rhs, available: available, peek: peekHeight) - height)
        } ?? RoamMapHomeModel.peek
    }

    private func step(by offset: Int) {
        let detents = RoamMapHomeModel.detents
        let index = detents.firstIndex(of: detent) ?? 0
        let next = min(detents.count - 1, max(0, index + offset))
        withAnimation(settle) { detent = detents[next] }
    }
}

/// Detent heights of `RoamMapHomePanel`, outside the generic type so callers need no `Content`.
@MainActor enum RoamMapHomePanelMetrics {
    /// Height of the panel at `detent` inside `available` points. P-035: `peek` is the Dynamic Type scaled peek;
    /// at the largest sizes it is capped at 40% of the space so the map stays visible above the search field.
    static func height(of detent: PresentationDetent, available: CGFloat, peek: CGFloat = RoamMapHomeModel.peekHeight) -> CGFloat {
        let peekLine = min(max(peek, RoamMapHomeModel.peekHeight), max(RoamMapHomeModel.peekHeight, available * 0.4))
        let full = max(available, peekLine)
        if detent == .large { return full }
        if detent == .medium { return max(peekLine, full * 0.5) }
        return min(peekLine, full)
    }

    /// Bottom inset for the map so its controls and the user location stay above the panel.
    /// Past `.medium` the map no longer moves.
    static func mapInset(detent: PresentationDetent, available: CGFloat, peek: CGFloat = RoamMapHomeModel.peekHeight) -> CGFloat {
        min(height(of: detent, available: available, peek: peek), height(of: .medium, available: available, peek: peek))
    }
}
