import SwiftUI

private func corridorText(_ key: String) -> LocalizedStringResource {
    LocalizedStringResource(String.LocalizationValue(stringLiteral: key), table: "CorridorVoice")
}

/// r17-L10 #15 cast moment, outside the story text. One view, one style set per look
/// (stardust / paper / survival / cyber, matching the mini program's `cm--*` classes).
/// Deliberately not a phone-call screen: no full-screen takeover, no green/red round buttons, no phone glyphs.
@MainActor struct CastMomentCard: View {
    let moment: CastMoment
    let answered: Bool
    var onAnswer: () -> Void
    var onClose: () -> Void

    private var background: AnyShapeStyle {
        switch moment.look {
        case .stardust: return AnyShapeStyle(.ultraThinMaterial)
        case .paper: return AnyShapeStyle(Color(red: 0.914, green: 0.863, blue: 0.753)) // native-ok: fixed per-look palette of the mini program cast moment (cm--paper / cm--survival / cm--cyber)
        case .survival: return AnyShapeStyle(Color(red: 0.122, green: 0.137, blue: 0.094)) // native-ok: fixed per-look palette of the mini program cast moment (cm--paper / cm--survival / cm--cyber)
        case .cyber: return AnyShapeStyle(Color(red: 0.03, green: 0.04, blue: 0.094).opacity(0.92)) // native-ok: fixed per-look palette of the mini program cast moment (cm--paper / cm--survival / cm--cyber)
        }
    }
    private var ink: Color { moment.look == .paper ? Color(red: 0.227, green: 0.18, blue: 0.122) : .white } // native-ok: fixed per-look palette of the mini program cast moment (cm--paper / cm--survival / cm--cyber)

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: moment.look == .paper ? 6 : 22, style: .continuous).fill(CYCastSwatch.color(hex: moment.colorHex))
                Text(verbatim: moment.initial).cyText(.label, weight: .semibold).foregroundStyle(.white)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: moment.name).cyText(.caption, weight: .semibold).foregroundStyle(moment.look == .cyber ? Color.yellow : ink.opacity(0.72))
                if moment.kind == .message || answered {
                    Text(verbatim: moment.text).cyText(.body).fontDesign(moment.look == .survival ? .monospaced : (moment.look == .paper ? .serif : .default)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
                    if moment.ai { Text(corridorText("corridor.aiVoice")).cyText(.micro).foregroundStyle(ink.opacity(0.5)) }
                }
            }
            Spacer(minLength: 0)
            if moment.kind == .call && !answered {
                Button(action: onClose) { Text(corridorText("corridor.later")) }.buttonStyle(.borderless).foregroundStyle(ink.opacity(0.7))
                Button(action: onAnswer) { Text(corridorText("corridor.listen")).bold() }.buttonStyle(.borderless).foregroundStyle(ink)
            }
        }
        .padding(14)
        .background(background, in: RoundedRectangle(cornerRadius: moment.look == .paper ? 4 : 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: moment.look == .paper ? 4 : 16, style: .continuous)
                .strokeBorder(moment.look == .cyber ? Color.cyan : (moment.look == .survival ? Color.white.opacity(0.3) : .clear),
                              style: StrokeStyle(lineWidth: 1, dash: moment.look == .survival ? [4, 3] : []))
        }
        .shadow(color: moment.look == .cyber ? .cyan.opacity(0.35) : .black.opacity(0.3), radius: 10, y: 4)
        .contentShape(Rectangle())
        .onTapGesture { if moment.kind == .message { onClose() } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(moment.kind == .message ? .isButton : [])
        .accessibilityIdentifier("castMoment.\(moment.kind.rawValue)")
    }
}

/// r17-L10 #11 route-voice subtitle; the speaker uses the Cast name and colour.
@MainActor struct CorridorCueCapsule: View {
    let cue: CorridorVoiceController.Cue
    var onClose: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !cue.speaker.isEmpty {
                Text(verbatim: cue.speaker).cyText(.caption, weight: .bold)
                    .foregroundStyle(cue.colorHex.isEmpty ? Color.secondary : CYCastSwatch.color(hex: cue.colorHex))
            }
            Text(verbatim: cue.text).cyText(.body)
            if cue.ai { Text(corridorText("corridor.aiVoice")).cyText(.micro).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: onClose)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("corridor.cue")
    }
}

/// Overlay for the play / navigation screen: subtitle at the top, cast moment as a strip (message)
/// or a bottom card (call). Stops location and audio when the scene leaves the foreground (D2).
@MainActor struct CorridorVoiceOverlay: ViewModifier {
    @ObservedObject var controller: CorridorVoiceController
    var navigating: Bool
    @Environment(\.scenePhase) private var scenePhase
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    if let cue = controller.cue { CorridorCueCapsule(cue: cue) { controller.dismissCue() } }
                    if let m = controller.moment, m.kind == .message {
                        CastMomentCard(moment: m, answered: false, onAnswer: {}, onClose: { controller.dismissMoment() })
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8)
            }
            .overlay(alignment: .bottom) {
                if let m = controller.moment, m.kind == .call {
                    CastMomentCard(moment: m, answered: controller.momentAnswered,
                                   onAnswer: { controller.answerMoment() }, onClose: { controller.dismissMoment() })
                        .padding(.horizontal, 16).padding(.bottom, 24)
                }
            }
            .onAppear { if navigating && scenePhase == .active { controller.startNavigation() } }
            .onChange(of: navigating) { _, on in if on && scenePhase == .active { controller.startNavigation() } else { controller.stopNavigation() } }
            .onChange(of: scenePhase) { _, phase in if phase == .active && navigating { controller.startNavigation() } else if phase != .active { controller.stopNavigation() } }
            .onDisappear { controller.stopNavigation() }
    }
}

/// Applies the overlay only when a controller exists, so screens without route voice are unchanged.
@MainActor struct OptionalCorridorVoice: ViewModifier {
    let controller: CorridorVoiceController?
    let navigating: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if let controller { content.corridorVoice(controller, navigating: navigating) } else { content }
    }
}

extension View {
    /// Attach route voice + cast moments. `navigating` mirrors the mini program's nav state (keepAwake on).
    func corridorVoice(_ controller: CorridorVoiceController, navigating: Bool) -> some View {
        modifier(CorridorVoiceOverlay(controller: controller, navigating: navigating))
    }
}
