import SwiftUI

/// r17 L02 own-sheet kits. Same behaviour as the mini-program:
/// - mixer (pages/playkit/components/playkit-mixer): tapping a fader names that track as the silenced one
///   and sends `{trackId, unmuted:[trackId]}` at once; the server answers right or wrong.
/// - barter (pages/playkit/components/playkit-barter): the player rehearses trades locally against the public
///   offers, then sends the whole plan once as `{order}`. The server replays it and judges the goals.
/// Neither view stores or infers an answer.
typealias PlayKitOwnSheetWrite = ([String: PlayWireValue]) -> Void

// MARK: - Mixer

@MainActor struct PlayKitMixerView: View {
    let projection: PlayKitMixerProjection
    var enabled = true
    var submit: PlayKitOwnSheetWrite? = nil
    var close: (() -> Void)? = nil
    @State private var pendingTrack: String?
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        VStack(spacing: CYSpacing.xl) {
            if !projection.title.isEmpty {
                Text(verbatim: projection.title).cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playkit.mixer.title")
            }
            let caption = projection.passed ? projection.captionAfter : projection.captionBefore
            if !caption.isEmpty {
                Text(verbatim: caption).cyText(.body).foregroundStyle(CYColor.textSecondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            board
            status
            if projection.passed || projection.finished, let close {
                CYPillButton("playkit.kit.continue", action: close).accessibilityIdentifier("playkit.mixer.continue")
            } else if !projection.passed {
                Text("playkit.mixer.tapHint").cyText(.meta).foregroundStyle(CYColor.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: projection.attempts) { _, _ in pendingTrack = nil }
        .onChange(of: projection.passed) { _, _ in pendingTrack = nil }
    }

    private var board: some View {
        HStack(alignment: .bottom, spacing: CYSpacing.md) {
            ForEach(projection.tracks) { track in
                Button { tap(track) } label: { fader(track) }
                    .buttonStyle(.plain)
                    .disabled(!enabled || !projection.playable)
                    .accessibilityLabel(Text(verbatim: track.label))
                    .accessibilityValue(Text(LocalizedStringKey(track.muted ? "playkit.mixer.mutedState" : "playkit.mixer.playingState")))
                    .accessibilityAddTraits(isPicked(track) ? .isSelected : [])
                    .accessibilityIdentifier("playkit.mixer.track." + track.id)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYSpacing.lg)
        .padding(.horizontal, CYSpacing.md)
        .background(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).fill(CYColor.bgElevated))
    }

    private func fader(_ track: PlayKitMixerTrack) -> some View {
        let picked = isPicked(track)
        let tint: Color = picked && projection.passed ? CYColor.successText
            : (picked && !projection.lastCorrect ? CYColor.dangerText : CYColor.brand)
        return VStack(spacing: CYSpacing.sm) {
            Image(systemName: track.muted && !(picked && projection.passed) ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.footnote).foregroundStyle(track.muted ? CYColor.textTertiary : tint)
                .accessibilityHidden(true)
            ZStack(alignment: .bottom) {
                Capsule().fill(CYColor.borderSubtle).frame(width: 10, height: 120)
                Capsule().fill(tint.opacity(track.muted && !(picked && projection.passed) ? 0.25 : 0.9))
                    .frame(width: 10, height: track.muted && !(picked && projection.passed) ? 24 : 84)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: projection.passed)
            Text(verbatim: track.label).cyText(.meta).foregroundStyle(CYColor.textPrimary).lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
        .opacity(picked && !projection.lastCorrect && !projection.passed ? 0.6 : 1)
    }

    @ViewBuilder private var status: some View {
        if projection.passed {
            Label("playkit.mixer.passed", systemImage: "checkmark.circle.fill")
                .cyText(.body).foregroundStyle(CYColor.successText)
                .accessibilityIdentifier("playkit.mixer.passed")
        } else if projection.attempts > 0, !projection.lastCorrect {
            Group {
                if projection.lastFeedback.isEmpty { Text("playkit.mixer.wrong") }
                else { Text(verbatim: projection.lastFeedback) }
            }
            .cyText(.body).foregroundStyle(CYColor.dangerText)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("playkit.mixer.feedback")
        }
        if let left = projection.remainingTries, !projection.passed {
            Text("playkit.mixer.remaining \(left)").cyText(.meta).foregroundStyle(CYColor.textSecondary)
        }
    }

    private func isPicked(_ track: PlayKitMixerTrack) -> Bool {
        pendingTrack == track.id || (pendingTrack == nil && projection.attempts > 0 && projection.lastTrackID == track.id)
    }

    private func tap(_ track: PlayKitMixerTrack) {
        guard enabled, let submit, let payload = projection.payload(trackID: track.id) else { return }
        pendingTrack = track.id
        submit(payload)
    }
}

// MARK: - Barter

@MainActor struct PlayKitBarterView: View {
    let projection: PlayKitBarterProjection
    var enabled = true
    var submit: PlayKitOwnSheetWrite? = nil
    var close: (() -> Void)? = nil
    @State private var order: [String] = []
    /// The plan changed after the last server reply, so that reply's feedback no longer describes it.
    @State private var edited = false

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xl) {
            if !projection.title.isEmpty {
                Text(verbatim: projection.title).cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playkit.barter.title")
            }
            section("playkit.barter.bag") { chips(bag) }
            section("playkit.barter.goals") {
                ForEach(projection.goals) { goal in
                    let met = bag.contains(goal.item)
                    Label {
                        Text(verbatim: goal.label).cyText(.body).foregroundStyle(CYColor.textPrimary)
                    } icon: {
                        Image(systemName: met ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(met ? CYColor.successText : CYColor.textTertiary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(Text(LocalizedStringKey(met ? "playkit.barter.goalMet" : "playkit.barter.goalOpen")))
                }
            }
            if !projection.passed {
                section("playkit.barter.offers") {
                    ForEach(projection.offers) { offer in offerRow(offer) }
                }
                if !order.isEmpty {
                    section("playkit.barter.plan") {
                        Text(verbatim: order.compactMap { id in projection.offers.first { $0.id == id }?.key }.joined(separator: " → "))
                            .cyText(.body).foregroundStyle(CYColor.textPrimary)
                            .accessibilityIdentifier("playkit.barter.plan")
                        HStack(spacing: CYSpacing.lg) {
                            Button("playkit.barter.undo") { order.removeLast(); edited = true }
                                .accessibilityIdentifier("playkit.barter.undo")
                            Button("playkit.barter.reset") { order = []; edited = true }
                                .accessibilityIdentifier("playkit.barter.reset")
                        }
                        .cyText(.meta).disabled(!enabled)
                    }
                }
            }
            feedback
            cta
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bag: [String] { projection.bag(after: order) ?? projection.start }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(title).cyText(.meta).foregroundStyle(CYColor.textSecondary).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func chips(_ ids: [String]) -> some View {
        PlayKitCenteredFlow(spacing: CYSpacing.sm) {
            ForEach(Array(ids.enumerated()), id: \.offset) { _, id in
                Text(verbatim: projection.name(of: id)).cyText(.body)
                    .padding(.horizontal, CYSpacing.md).padding(.vertical, CYSpacing.xs)
                    .background(Capsule().fill(CYColor.bgElevated))
                    .overlay(Capsule().strokeBorder(CYColor.borderSubtle))
            }
        }
        .accessibilityIdentifier("playkit.barter.bag")
    }

    private func offerRow(_ offer: PlayKitBarterOffer) -> some View {
        let open = projection.available(after: order).contains(offer.id)
        let used = order.contains(offer.id)
        return Button {
            order.append(offer.id); edited = true
        } label: {
            HStack(spacing: CYSpacing.md) {
                Text(verbatim: offer.key).cyText(.cardTitle).frame(minWidth: 36)
                Text(verbatim: projection.name(of: offer.give) + " → " + projection.name(of: offer.get)).cyText(.body)
                Spacer(minLength: CYSpacing.sm)
                if used { Image(systemName: "checkmark").foregroundStyle(CYColor.brand).accessibilityHidden(true) }
            }
            .foregroundStyle(open || used ? CYColor.textPrimary : CYColor.textTertiary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled || !open || !projection.playable)
        .accessibilityAddTraits(used ? .isSelected : [])
        .accessibilityIdentifier("playkit.barter.offer." + offer.id)
    }

    @ViewBuilder private var feedback: some View {
        if projection.passed {
            Label("playkit.barter.passed", systemImage: "checkmark.circle.fill")
                .cyText(.body).foregroundStyle(CYColor.successText)
                .accessibilityIdentifier("playkit.barter.passed")
        } else if projection.attempts > 0, !projection.lastCorrect, !edited {
            Group {
                if projection.lastFeedback.isEmpty { Text("playkit.barter.wrong") }
                else { Text(verbatim: projection.lastFeedback) }
            }
            .cyText(.body).foregroundStyle(CYColor.dangerText).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("playkit.barter.feedback")
        }
    }

    @ViewBuilder private var cta: some View {
        if projection.passed || projection.finished {
            if let close { CYPillButton("playkit.kit.continue", action: close).accessibilityIdentifier("playkit.barter.continue") }
        } else {
            CYPillButton("playkit.barter.submit") {
                guard let submit, let payload = projection.payload(order: order) else { return }
                edited = false
                submit(payload)
            }
            .disabled(!enabled || projection.payload(order: order) == nil)
            .accessibilityIdentifier("playkit.submit.barter")
        }
    }
}
