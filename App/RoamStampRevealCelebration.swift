import SwiftUI

// OWNER RULE 3 (11-28) celebration feedback, owner mp-roam (stamp collected): one warm burst over the stamp the moment
// it is collected (city-stamp slip revealed, created stamp read back). CYBurst draws nothing under Reduce Motion,
// Low Power or thermal pressure (CYLightBudget), never takes touches and is hidden from VoiceOver; the caller keeps
// its own success haptic, so this adds light only.

struct RoamStampRevealCelebration: ViewModifier {
    let collected: Bool

    func body(content: Content) -> some View {
        content.overlay {
            if collected {
                CYBurst(origin: .center, count: 42, duration: CYMotion.Duration.burst, style: .dust, reach: 140)
            }
        }
    }
}

extension View {
    /// Burst once when `collected` turns true (it never turns back on the stamp screens).
    func roamStampCollectedBurst(_ collected: Bool) -> some View {
        modifier(RoamStampRevealCelebration(collected: collected))
    }
}

/// Cinematic city-roam opening overlay: concentric radar / fog-parting pulse rings,
/// city coordinate & title reveal, and smooth fade-out or tap-to-enter.
@MainActor struct CYRoamOpeningIntroOverlay: View {
    /// nil shows the translated 城市漫游 / "City roam" title.
    var cityName: String? = nil
    var coordinateText: String = "31.2304° N · 121.4737° E"
    /// nil shows the translated default line.
    var subtitle: String? = nil
    var autoDismiss: Bool = false
    private var cityTitle: Text { cityName.map { Text(verbatim: $0) } ?? Text("roam.opening.cityFallback") }
    private var subtitleText: Text { subtitle.map { Text(verbatim: $0) } ?? Text("roam.opening.subtitle") }
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false
    @State private var revealed = false
    @State private var dismissing = false

    private var enterAnimation: Animation {
        CYMotion.Token.enter.resolved(reduceMotion: reduceMotion)
    }

    private var exitAnimation: Animation {
        CYMotion.Token.exit.resolved(reduceMotion: reduceMotion)
    }

    var body: some View {
        ZStack {
            CYDS.Tone.bg.ignoresSafeArea()
            fogPartingGlow
            radarPulseRings
            VStack(spacing: CYDS.Space.x6) {
                Spacer()
                titleCluster
                Spacer()
                enterActionCluster
            }
            .padding(.horizontal, CYDS.Space.x6)
            .padding(.bottom, CYDS.Space.x8)
        }
        .opacity(dismissing ? 0 : 1)
        .contentShape(Rectangle())
        .onTapGesture { triggerDismiss() }
        .onAppear { startIntro() }
        .task(id: autoDismiss) {
            guard autoDismiss else { return }
            try? await Task.sleep(for: .seconds(CYMotion.Duration.toast))
            if !Task.isCancelled { triggerDismiss() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.opening.intro")
    }

    private var fogPartingGlow: some View {
        CYNight.glow(radius: 150)
            .opacity(revealed ? 0.42 : 0.08)
            .scaleEffect(reduceMotion ? 1 : (revealed ? 1.12 : 0.72))
            .animation(enterAnimation, value: revealed)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var radarPulseRings: some View {
        ZStack {
            pulseRing(diameter: 280, stroke: CYDS.Tone.hairline, delay: CYMotion.Delay.afterEnter)
            pulseRing(diameter: 204, stroke: CYNight.lantern, delay: CYMotion.Delay.beat)
            pulseRing(diameter: 128, stroke: CYNight.lanternHot, delay: 0)
            Circle()
                .fill(CYNight.lanternHot)
                .frame(width: 10, height: 10)
                .scaleEffect(reduceMotion ? 1 : (revealed ? 1 : 0.4))
                .opacity(revealed ? 1 : 0)
                .animation(enterAnimation, value: revealed)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pulseRing(diameter: CGFloat, stroke: Color, delay: Double) -> some View {
        let expanded = !reduceMotion && pulsing
        return Circle()
            .strokeBorder(stroke.opacity(reduceMotion ? 0.28 : (expanded ? 0.06 : 0.48)), lineWidth: 1)
            .frame(width: diameter, height: diameter)
            .scaleEffect(reduceMotion ? 1 : (expanded ? 1.42 : 0.62))
            .animation(reduceMotion ? nil : CYMotion.pulse.delay(delay), value: pulsing)
    }

    private var titleCluster: some View {
        VStack(spacing: CYDS.Space.x3) {
            Text(verbatim: coordinateText)
                .cyText(.caption, monospacedDigit: true)
                .foregroundStyle(CYNight.lantern)
            cityTitle
                .cyText(.display)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
            subtitleText
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
        }
        .opacity(revealed ? 1 : 0)
        .offset(y: reduceMotion ? 0 : (revealed ? 0 : CYMotion.Distance.medium))
        .animation(enterAnimation, value: revealed)
    }

    private var enterActionCluster: some View {
        VStack(spacing: CYDS.Space.x3) {
            Button {
                triggerDismiss()
            } label: {
                Text("roam.opening.enter")
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("roam.opening.enter")

            Text("roam.opening.tapHint")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text3)
        }
        .opacity(revealed ? 1 : 0)
        .animation(enterAnimation, value: revealed)
    }

    private func startIntro() {
        revealed = true
        if !reduceMotion {
            pulsing = true
        }
    }

    private func triggerDismiss() {
        guard !dismissing else { return }
        CYHaptics.selection.play()
        withAnimation(exitAnimation) {
            dismissing = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CYMotion.Duration.exit))
            onDismiss()
        }
    }
}
