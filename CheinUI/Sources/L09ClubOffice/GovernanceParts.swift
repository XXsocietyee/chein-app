import CheinDesign
import Foundation
import SwiftUI

// Governance-only building blocks. Shared lane chrome lives in OfficeChrome.swift and is reused, not edited.

/// Top-rounded sheet outline used by the full-screen form sheet.
private var l09GovernanceSheetShape: UnevenRoundedRectangle {
    UnevenRoundedRectangle(
        topLeadingRadius: CheinRadius.sheet,
        bottomLeadingRadius: 0,
        bottomTrailingRadius: 0,
        topTrailingRadius: CheinRadius.sheet,
        style: .continuous
    )
}

/// Prototype `openSheet`: any sheet holding a textarea opens full screen (owner 12-12, `.sheet.full`).
/// It rises on the sheet spring, follows the finger 1:1 from the grabber/header, rubber-bands upward
/// (`pow(raw, 0.7)`), dismisses past 45% of its height (projected) with a light tap, otherwise springs back.
struct L09GovernanceFormSheet<Item: Identifiable, Sheet: View>: ViewModifier where Item.ID: Equatable {
    @Binding var item: Item?
    let sheet: (Item) -> Sheet
    @State private var held: Item?
    @State private var shown = false
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var pulls = 0
    @State private var generation = 0
    @State private var snapArmed = false
    @State private var releaseVelocity: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    let height = max(geo.size.height, 1)
                    let travel = shown ? drag : height + geo.safeAreaInsets.bottom + CheinSpace.sectionTop
                    let fade = shown ? max(0, 1 - max(0, drag) / height) : 0
                    ZStack(alignment: .top) {
                        if let held {
                            CheinColor.ground
                                .opacity(0.72 * fade)
                                .ignoresSafeArea()
                                .contentShape(Rectangle())
                                .onTapGesture { requestDismiss() }
                            VStack(spacing: 0) {
                                Capsule()
                                    .fill(CheinColor.textTertiary)
                                    .frame(width: CheinSpace.rowHeight, height: CheinRadius.xs / 2)
                                    .frame(maxWidth: .infinity, minHeight: CheinRadius.l)
                                    .contentShape(Rectangle())
                                    .accessibilityHidden(true)
                                sheet(held)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .clipShape(l09GovernanceSheetShape)
                            .background {
                                l09GovernanceSheetShape
                                    .fill(CheinColor.ground)
                                    .ignoresSafeArea(edges: .bottom)
                            }
                            .padding(.top, CheinRadius.xs)
                            .offset(y: travel)
                            .simultaneousGesture(pull(height))
                            .scrollDismissesKeyboard(.interactively)
                            .id(held.id)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .allowsHitTesting(held != nil)
                .preference(key: OfficeSheetCoverKey.self, value: held != nil)
            }
            .onAppear { sync() }
            .onChange(of: item?.id) { _, _ in sync() }
            .cheinHaptic(.light, trigger: pulls)
    }

    private func pull(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                if !dragging {
                    let grabbing = shown && value.startLocation.y < CheinRadius.l + CheinSpace.rowHeight + CheinRadius.xs
                    let interrupting = shown == false && held != nil
                    guard grabbing || interrupting else { return }
                    dragging = true
                    if interrupting {
                        generation += 1
                        shown = true
                    }
                }
                let raw = value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = raw < 0 ? -pow(-raw, 0.7) : raw
                }
                let inZone = raw > height * 0.45
                if inZone, snapArmed == false {
                    snapArmed = true
                    pulls += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let projected = value.predictedEndTranslation.height
                if projected > height * 0.45 {
                    releaseVelocity = value.velocity.height
                    if item == nil {
                        finishHide(tick: snapArmed == false)
                    } else {
                        requestDismiss(tick: snapArmed == false)
                    }
                } else {
                    snapArmed = false
                    withAnimation(L09Feel.release(CheinMotion.swipeBackCancel, response: 0.36, dampingFraction: 0.84, velocity: value.velocity.height)) {
                        drag = 0
                    }
                }
            }
    }

    private func requestDismiss(tick: Bool = true) {
        guard item != nil else { return }
        if tick { pulls += 1 }
        snapArmed = false
        item = nil
    }

    private func finishHide(tick: Bool) {
        if tick { pulls += 1 }
        snapArmed = false
        generation += 1
        let token = generation
        let velocity = releaseVelocity
        releaseVelocity = 0
        withAnimation(L09Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: velocity)) {
            shown = false
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            guard Task.isCancelled == false, token == generation, item == nil else { return }
            held = nil
            drag = 0
        }
    }

    private func sync() {
        generation += 1
        let token = generation
        if let item {
            let fresh = held?.id != item.id || !shown
            held = item
            guard fresh else { return }
            drag = 0
            shown = false
            DispatchQueue.main.async {
                withAnimation(CheinMotion.sheet) { shown = true }
            }
        } else if held != nil {
            dragging = false
            let velocity = releaseVelocity
            releaseVelocity = 0
            withAnimation(L09Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: velocity)) {
                shown = false
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 360_000_000)
                guard Task.isCancelled == false, token == generation, self.item == nil else { return }
                held = nil
                drag = 0
            }
        }
    }
}

extension View {
    func l09GovernanceFormSheet<Item: Identifiable, V: View>(
        item: Binding<Item?>,
        @ViewBuilder content: @escaping (Item) -> V
    ) -> some View where Item.ID: Equatable {
        modifier(L09GovernanceFormSheet(item: item, sheet: content))
    }

    /// `.clubs-b-ins`: a record row rises in on the spring (opacity 0, 8pt up, 98% scale → rest).
    func l09GovernanceRise() -> some View {
        modifier(L09GovernanceRise())
    }
}

struct L09GovernanceRise: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.98, anchor: .top)
            .offset(y: shown ? 0 : -CheinRadius.xs)
            .onAppear {
                guard !shown else { return }
                withAnimation(CheinMotion.push) { shown = true }
            }
    }
}

/// `.clubs-b-row:active` / `.clubs-b-sheet-list>button:active`: rows light up under the finger instead of shrinking.
struct L09GovernanceRowPress: ButtonStyle {
    var radius: CGFloat = 0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                CheinColor.primaryFill.opacity(configuration.isPressed ? 0.06 : 0),
                in: CheinRadius.continuous(radius)
            )
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.clubs-b-row + .clubs-b-row::before`: 0.5pt hairline inset from the leading edge.
struct L09GovernanceHairline: View {
    var body: some View {
        Divider()
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

/// `B.row` / the custom governance rows: 15pt medium title, 13pt faint sub, trailing value, chevron only when it navigates.
struct L09GovernanceRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var valueColor: Color = CheinColor.textTertiary
    var chevron: Bool = true
    /// `aria-disabled`: dimmed to 45%, still tappable so it can say why.
    var dimmed: Bool = false
    var haptic: CheinHaptic = .selection
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinSpace.xsSpace / 4) {
                    OfficeText(copy: title, style: .body, weight: .medium)
                    if let subtitle {
                        OfficeText(copy: subtitle, style: .footnote, color: CheinColor.textTertiary)
                    }
                }
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(value.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(valueColor)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(dimmed ? 0.45 : 1)
        }
        .buttonStyle(L09GovernanceRowPress())
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityAddTraits(.isButton)
    }
}
