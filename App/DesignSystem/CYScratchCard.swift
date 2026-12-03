import SwiftUI

/// Interactive scratch-off card (`cy-scratch` port) with haptics, Reduce Motion bypass, and accessible fallback reveal button.
@MainActor struct CYScratchCard<Content: View>: View {
    let coverLabel: String?
    /// MP `cover-color` (dailysign passes `#C9CDD3`); nil = the component's neutral `#8C8C8C`.
    let coverColor: Color?
    let threshold: Double
    let enabled: Bool
    let externallyRevealed: Bool
    let onReveal: (Double) -> Void
    @ViewBuilder let content: () -> Content

    @State private var tracker: CYScratchProgressTracker
    @State private var lastDragPoint: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        coverLabel: String? = nil,
        coverColor: Color? = nil,
        threshold: Double = 0.55, // MP `cy-scratch` property default; `clampThreshold` keeps the 0.45 fallback for bad values
        enabled: Bool = true,
        revealed: Bool = false,
        onReveal: @escaping (Double) -> Void = { _ in },
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.coverLabel = coverLabel
        self.coverColor = coverColor
        self.threshold = CYScratchProgressTracker.clampThreshold(threshold)
        self.enabled = enabled
        self.externallyRevealed = revealed
        self.onReveal = onReveal
        self.content = content
        self._tracker = State(initialValue: CYScratchProgressTracker(threshold: threshold))
    }

    /// MP `ctx.fillStyle = coverColor || '#8C8C8C'` (scratch/index.js `_prepare`).
    static var defaultCover: Color { CYRGB(hex: 0x8C8C8C).swiftUIColor }

    private var trimmedLabel: String? {
        let value = coverLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? nil : value
    }

    /// MP `scr__a11y`: 擦开看看：<label> (擦开看看 without a label).
    private var coverAccessibilityLabel: Text {
        trimmedLabel.map { Text("playkit.scratch.peekLabel \($0)") } ?? Text("playkit.scratch.peek")
    }

    /// MP `scr__direct`: 直接揭示：<label>.
    private var revealAccessibilityLabel: Text {
        trimmedLabel.map { Text("playkit.scratch.revealDirectLabel \($0)") } ?? Text("playkit.scratch.revealDirect")
    }

    private var isRevealed: Bool {
        externallyRevealed || tracker.revealed || reduceMotion
    }

    /// Brushed iridescent pearl-silver / champagne-gold / soft-lilac foil palette.
    private static var foilStops: [Gradient.Stop] {
        [
            .init(color: CYRGB(hex: 0xD8DCE4).swiftUIColor, location: 0.00),
            .init(color: CYRGB(hex: 0xEAE0CE).swiftUIColor, location: 0.22),
            .init(color: CYRGB(hex: 0xCECBE0).swiftUIColor, location: 0.44),
            .init(color: CYRGB(hex: 0xB6BBC6).swiftUIColor, location: 0.64),
            .init(color: CYRGB(hex: 0xF0E8D6).swiftUIColor, location: 0.82),
            .init(color: CYRGB(hex: 0xA8ADB8).swiftUIColor, location: 1.00),
        ]
    }

    var body: some View {
        let ticketShape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        let foilShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let promptOpacity = max(0.0, 1.0 - tracker.progress * 7.0)

        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            ZStack {
                // Revealed clue chamber inside the collector ticket frame.
                ZStack {
                    foilShape
                        .fill(
                            LinearGradient(
                                colors: [CYDS.Tone.card, CYNight.ink1],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    foilShape
                        .strokeBorder(CYNight.glassEdgeTop, lineWidth: 0.5)
                    content()
                        .frame(maxWidth: .infinity, minHeight: 172)
                        .padding(CYSpacing.lg)
                }

                if !isRevealed {
                    GeometryReader { proxy in
                        ZStack {
                            Canvas { context, size in
                                let rect = CGRect(origin: .zero, size: size)
                                let foilPath = Path(roundedRect: rect, cornerRadius: CYDS.Radius.card)
                                context.fill(
                                    foilPath,
                                    with: .linearGradient(
                                        Gradient(stops: Self.foilStops),
                                        startPoint: .zero,
                                        endPoint: CGPoint(x: size.width, y: size.height)
                                    )
                                )
                                if let coverColor {
                                    context.fill(foilPath, with: .color(coverColor.opacity(0.32)))
                                }
                                // Broad diagonal iridescent reflection bands.
                                context.drawLayer { layer in
                                    layer.clip(to: foilPath)
                                    var bandA = Path()
                                    bandA.move(to: CGPoint(x: size.width * 0.14, y: 0))
                                    bandA.addLine(to: CGPoint(x: size.width * 0.34, y: 0))
                                    bandA.addLine(to: CGPoint(x: size.width * 0.10, y: size.height))
                                    bandA.addLine(to: CGPoint(x: -size.width * 0.08, y: size.height))
                                    bandA.closeSubpath()
                                    layer.fill(bandA, with: .color(Color.white.opacity(0.24)))

                                    var bandB = Path()
                                    bandB.move(to: CGPoint(x: size.width * 0.66, y: 0))
                                    bandB.addLine(to: CGPoint(x: size.width * 0.80, y: 0))
                                    bandB.addLine(to: CGPoint(x: size.width * 0.54, y: size.height))
                                    bandB.addLine(to: CGPoint(x: size.width * 0.40, y: size.height))
                                    bandB.closeSubpath()
                                    layer.fill(bandB, with: .color(CYNight.lanternHot.opacity(0.20)))

                                    // Fine procedural diagonal brushed metallic grain.
                                    var x: CGFloat = -size.height
                                    var step = 0
                                    while x < size.width + size.height {
                                        var grain = Path()
                                        grain.move(to: CGPoint(x: x, y: 0))
                                        grain.addLine(to: CGPoint(x: x - size.height * 0.72, y: size.height))
                                        layer.stroke(
                                            grain,
                                            with: .color(step.isMultiple(of: 2) ? Color.white.opacity(0.10) : Color.black.opacity(0.05)),
                                            lineWidth: 0.75
                                        )
                                        x += 5.5
                                        step += 1
                                    }
                                }
                                // Finger-scratch reveal mask.
                                context.blendMode = .destinationOut
                                let scaleX = size.width / max(1, tracker.width)
                                let scaleY = size.height / max(1, tracker.height)
                                for segment in tracker.segments {
                                    var path = Path()
                                    path.move(to: CGPoint(x: segment.from.x * scaleX, y: segment.from.y * scaleY))
                                    path.addLine(to: CGPoint(x: segment.to.x * scaleX, y: segment.to.y * scaleY))
                                    context.stroke(
                                        path,
                                        with: .color(.black),
                                        style: StrokeStyle(
                                            lineWidth: segment.radius * 2 * max(scaleX, scaleY),
                                            lineCap: .round,
                                            lineJoin: .round
                                        )
                                    )
                                }
                            }
                            .compositingGroup()
                            .clipShape(foilShape)
                            .overlay(
                                foilShape.strokeBorder(Color.white.opacity(0.35), lineWidth: 0.5)
                            )

                            if promptOpacity > 0.02 {
                                foilPromptBadge
                                    .opacity(promptOpacity)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(foilShape)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    guard enabled else { return }
                                    let from = lastDragPoint ?? value.startLocation
                                    let to = value.location
                                    lastDragPoint = to
                                    let scaleX = tracker.width / max(1, proxy.size.width)
                                    let scaleY = tracker.height / max(1, proxy.size.height)
                                    let p1 = CYScratchProgressTracker.Point(x: from.x * scaleX, y: from.y * scaleY)
                                    let p2 = CYScratchProgressTracker.Point(x: to.x * scaleX, y: to.y * scaleY)
                                    UIKitHapticsDriver.ensureInstalled()
                                    if tracker.stamp(from: p1, to: p2, radius: 16) { // MP `brush: 16`
                                        HapticsService.shared.play(.scratchReveal)
                                        onReveal(max(threshold, tracker.progress))
                                    } else {
                                        CYHaptics.selection.play()
                                    }
                                }
                                .onEnded { _ in
                                    lastDragPoint = nil
                                }
                        )
                    }
                    .frame(minHeight: 172)
                    .accessibilityHidden(true)
                }
            }
            .padding(8)
            .background {
                ticketShape.fill(CYDS.Tone.card)
                ticketShape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.06), Color.clear, Color.black.opacity(0.28)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            .overlay(
                ticketShape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.38), Color.white.opacity(0.08), Color.white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.5
                )
            )
            .background {
                RadialGradient(
                    stops: [
                        .init(color: CYNight.lanternHot.opacity(0.14), location: 0.0),
                        .init(color: Color.white.opacity(0.07), location: 0.45),
                        .init(color: .clear, location: 1.0),
                    ],
                    center: .center,
                    startRadius: 24,
                    endRadius: 210
                )
                .padding(-24)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(isRevealed ? Text(verbatim: "") : coverAccessibilityLabel)
            .accessibilityIdentifier("playkit.scratchCard.surface")

            if !isRevealed {
                CYPillButton("playkit.scratch.revealDirect", style: .primary) {
                    UIKitHapticsDriver.ensureInstalled()
                    if tracker.revealAll() {
                        HapticsService.shared.play(.scratchReveal)
                        onReveal(1.0)
                    }
                }
                .disabled(!enabled)
                .accessibilityLabel(revealAccessibilityLabel)
                .accessibilityHint(Text("playkit.scratch.revealDirect.hint"))
                .accessibilityIdentifier("playkit.scratchCard.revealDirect")
            }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced && !externallyRevealed && !tracker.revealed && enabled {
                if tracker.revealAll() {
                    onReveal(1.0)
                }
            }
        }
    }

    private var foilPromptBadge: some View {
        HStack(spacing: CYSpacing.xs) {
            Image(systemName: "hand.draw.fill")
                .cyText(.label, weight: .semibold)
            if let label = trimmedLabel {
                Text(verbatim: label)
                    .cyText(.label, weight: .semibold)
            } else {
                Text("playkit.scratch.peek")
                    .cyText(.label, weight: .semibold)
            }
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, CYSpacing.md)
        .padding(.vertical, CYSpacing.sm)
        .background(Color.black.opacity(0.52), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.5))
    }
}
