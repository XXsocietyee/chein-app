import SwiftUI

// MP `components/playkit-barter` (以物换物) and `components/playkit-mixer` (调音台), drawn inside
// `NativeGameShell`. The server replays and judges both; the phone only rehearses and sends the plan.

// MARK: - Barter

@MainActor struct NativeGameBarterKit: View {
    let segment: PlayWireValue
    let enabled: Bool
    let busy: Bool
    /// MP `pk-cd`: seconds left on the wrong-answer cooldown (0 = none); the button reads Ns 后可重试 meanwhile.
    var cooldownLeft: Int = 0
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let publish: (NativeGameSubmit?) -> Void
    /// The rehearsed offer order (MP `_order`: component state, never sent until 就这样换).
    @State private var order: [String] = []
    @State private var restored = false
    /// MP `onPick` toast on a card that cannot be used: 这一步已经换过了 / 背包里还没有「X」.
    @State private var hint: Text?
    @Environment(\.locale) private var locale

    private var plan: PlayKitBarterPlan { PlayKitBarterPlan(segment) }
    private var locked: Bool { segment["passed"].bool == true || segment["finished"].bool == true || !enabled }
    private var view: PlayKitBarterPlan.View { plan.view(order: order, receipt: segment) }
    private var publishKey: String { "\(enabled)|\(busy)|\(locked)|\(cooldownLeft)|\(order.joined(separator: ","))" }

    var body: some View {
        let current = view
        Group {
            // MP `bt__title` is the stage heading: the shell header already draws the server title, so it is not repeated here.
            Section {
                // MP `bt__goals`: ✓ green once met, ✗ grey while open, red only after the server judged this very plan.
                ForEach(current.goals) { goal in
                    Label {
                        Text(verbatim: goal.label).fontWeight(.bold)
                    } icon: {
                        Image(systemName: goal.met ? "checkmark" : "xmark")
                    }
                    .font(.subheadline)
                    .foregroundStyle(goal.met ? AnyShapeStyle(CYColor.successText)
                                     : goal.state == .failed ? AnyShapeStyle(CYColor.dangerText) : AnyShapeStyle(.secondary))
                    .listRowBackground(goal.met ? CYColor.successSoft : goal.state == .failed ? CYColor.dangerSoft : nil)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("playkit.barter.goalState \(goal.label) \(appLocalized(goal.met ? "playkit.barter.met" : "playkit.barter.notMet", locale: .current))"))
                }
            }
            Section {
                // MP `bt__bag`: the things wrap onto as many lines as they need (no heading on screen; 背包 is spoken).
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: CYSpacing.sm)], alignment: .leading, spacing: CYSpacing.sm) {
                    ForEach(current.bag) { thing in
                        VStack(spacing: 4) {
                            NativeBarterIcon(icon: thing.icon, glyph: thing.glyph)
                            Text(verbatim: thing.name).font(.caption).lineLimit(1)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: thing.name))
                    }
                }
                .frame(minHeight: 44)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("playkit.barter.bag"))
                if !current.lostKeep.isEmpty {
                    // MP `bt__lost`: a quiet --sub line.
                    Text("playkit.barter.lost \(current.lostKeep)").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section {
                ForEach(current.offers) { offer in
                    Button {
                        guard !locked else { return }
                        let next = plan.pick(order, offer.id)
                        if next != order {
                            order = next; hint = nil; onDirty()
                        } else {
                            hint = offer.used ? Text("playkit.barter.alreadyUsed")
                                : Text("playkit.barter.notInBag \(offer.giveName.isEmpty ? appLocalized("playkit.barter.neededItem", locale: .current) : offer.giveName)")
                        }
                    } label: {
                        offerRow(offer)
                    }
                    .disabled(locked)
                    .accessibilityLabel(offer.used
                        ? Text("playkit.barter.offerStep \(offer.key) \(offer.giveName) \(offer.getName) \(offer.step)")
                        : Text("playkit.barter.offer \(offer.key) \(offer.giveName) \(offer.getName)"))
                    .accessibilityIdentifier("playkit.barter.offer." + offer.id)
                }
                Button("playkit.barter.undo") { order = PlayKitBarterPlan.undo(order); hint = nil; onDirty() }
                    .buttonStyle(.cy(.secondary))
                    .disabled(!current.canUndo || segment["passed"].bool == true || locked)
                    .accessibilityIdentifier("playkit.barter.undo")
            } footer: {
                if let hint {
                    hint.accessibilityAddTraits(.updatesFrequently).accessibilityIdentifier("playkit.barter.hint")
                }
            }
            if !current.wrongFeedback.isEmpty || !current.wrongGoal.isEmpty {
                Section {
                    Group {
                        if !current.wrongFeedback.isEmpty { Text(verbatim: current.wrongFeedback) }
                        else { Text("playkit.barter.notYet \(current.wrongGoal)") }
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(CYColor.dangerText)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("playkit.barter.wrong")
                }
            }
        }
        .sensoryFeedback(.selection, trigger: order)
        .onAppear {
            // MP: re-entering shows the plan the server last judged (the winning one, or the one to fix).
            guard !restored else { return }
            restored = true
            let last = (segment["lastOrder"].array ?? []).compactMap(\.text)
            if (segment["attempts"].integer ?? 0) > 0, !last.isEmpty { order = last }
        }
        .onChange(of: publishKey, initial: true) { _, _ in publish(primaryAction) }
    }

    /// MP `bt__offer`: key in an ink ring (dashed with the step number once used), give → get with the small icons;
    /// a card you cannot use yet is dimmed to .38.
    private func offerRow(_ offer: PlayKitBarterPlan.OfferRow) -> some View {
        HStack(spacing: CYSpacing.md) {
            Text(verbatim: offer.used ? "\(offer.step)" : offer.key)
                .font(.subheadline.weight(.heavy).monospacedDigit())
                .foregroundStyle(offer.used ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                .frame(width: 28, height: 28)
                .overlay(Circle().strokeBorder(offer.used ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary),
                                               style: StrokeStyle(lineWidth: 1.5, dash: offer.used ? [3, 2] : [])))
            if let symbol = NativeBarterIcon.symbol(offer.giveIcon) { Image(systemName: symbol).accessibilityHidden(true) }
            Text(verbatim: offer.giveName)
            Image(systemName: "arrow.right").foregroundStyle(.secondary).accessibilityHidden(true)
            if let symbol = NativeBarterIcon.symbol(offer.getIcon) { Image(systemName: symbol).accessibilityHidden(true) }
            Text(verbatim: offer.getName)
            Spacer(minLength: 0)
        }
        .fontWeight(.semibold)
        .foregroundStyle(.primary)
        .opacity(offer.state == .off ? 0.38 : 1)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private var primaryAction: NativeGameSubmit? {
        guard segment["passed"].bool != true else { return nil }
        let payload: [String: PlayWireValue] = ["order": .array(order.map(PlayWireValue.string))]
        let cooling = cooldownLeft > 0
        // MP `submitting`: the button stays 提交中… and is spoken as 提交中. The shell's busy flag
        // would replace that title with a spinner and speak 正在判定….
        let submitting = busy
        return NativeGameSubmit(title: submitting ? Text(verbatim: locale.pick("提交中…", "Submitting…"))
                                    : (cooling ? Text("playkit.cooldown.retryShort \(cooldownLeft)") : Text("playkit.barter.submit")),
                                enabled: !locked && view.canSubmit && !cooling && !submitting, busy: false,
                                identifier: "playkit.submit.barter", action: { requestReview("SUBMIT_BARTER", payload, {}) },
                                accessibilityLabel: submitting ? Text(verbatim: locale.pick("提交中", "Submitting"))
                                    : (cooling ? Text("playkit.cooldown.a11ySubmit \(cooldownLeft)") : nil))
    }
}

/// The contract's twelve item icons as SF Symbols; anything else shows the name's first character.
@MainActor struct NativeBarterIcon: View {
    let icon: String
    let glyph: String
    private static let symbols: [String: String] = [
        "clip": "paperclip", "coaster": "circle.circle", "labels": "tag", "strap": "link",
        "parcel": "shippingbox", "tape": "scroll", "book": "book.closed", "key": "key",
        "ticket": "ticket", "bag": "bag", "cup": "cup.and.saucer", "letter": "envelope"
    ]
    static func symbol(_ icon: String) -> String? { symbols[icon] }
    var body: some View {
        Group {
            if let symbol = Self.symbols[icon] { Image(systemName: symbol).font(.title2) }
            else { Text(verbatim: glyph).font(.title3.bold()) }
        }
        .frame(width: 44, height: 44)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Mixer

@MainActor struct NativeGameMixerKit: View {
    let segment: PlayWireValue
    let enabled: Bool
    let busy: Bool
    let mediaScope: UUID
    /// MP `pk-cd`: seconds left on the wrong-answer cooldown (0 = none).
    var cooldownLeft: Int = 0
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let publish: (NativeGameSubmit?) -> Void
    @State private var mixer = PlayKitMixer(.null)
    @State private var selected = ""
    @State private var loadedSignature = ""
    /// MP: the red line goes away once a switch moves (that is a new mix).
    @State private var edited = false
    @State private var side = "before"
    /// One error haptic per wrong answer (MP nudge + red edge).
    @State private var wrongPulse = 0
    /// MP `mx__edge`: a soft red glow for half a second after a wrong answer (opacity only, no shake).
    @State private var edgeOn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var passed: Bool { segment["passed"].bool == true }
    private var locked: Bool { passed || segment["finished"].bool == true || !enabled }
    private var publishKey: String { "\(enabled)|\(busy)|\(locked)|\(cooldownLeft)|\(selected)|\(mixer.canConfirm(selected))|\(passed)" }
    private var feedback: String? {
        guard !passed, !edited, (segment["attempts"].integer ?? 0) > 0,
              let line = segment["lastFeedback"].text, !line.isEmpty else { return nil }
        return line
    }

    var body: some View {
        Group {
            // MP `mx__title` is the stage heading: the shell header already draws the server title.
            if passed { comparison } else { board }
        }
        .onAppear(perform: load)
        .onChange(of: segment["tracks"]) { _, _ in load() }
        .onChange(of: segment["attempts"].integer) { _, _ in edited = false; if !passed { wrongPulse += 1; flashEdge() } }
        .onChange(of: publishKey, initial: true) { _, _ in publish(primaryAction) }
        .sensoryFeedback(.error, trigger: wrongPulse)
    }

    private func load() {
        let signature = "\(segment["tracks"])"
        guard signature != loadedSignature else { return }
        loadedSignature = signature
        mixer = PlayKitMixer(segment)
        // MP re-entry: the last submitted track stays picked.
        let last = segment["lastTrackId"].text ?? ""
        selected = (segment["attempts"].integer ?? 0) > 0 && mixer.tracks.contains { $0.id == last } ? last : ""
    }

    @ViewBuilder private var board: some View {
        if !mixer.audioBefore.isEmpty {
            // r17 L02, MP playkit-mixer 「播放这一段」: the clip with the missing track is what the player judges by.
            Section { PlatformAudioHost(rawURL: mixer.audioBefore, scope: mediaScope, makeModel: makeAudio) }
                .accessibilityIdentifier("playkit.mixer.play")
        }
        Section {
            ForEach(mixer.tracks) { track in
                HStack(spacing: CYSpacing.sm) {
                    Button {
                        guard !locked else { return }
                        selected = track.id
                    } label: {
                        // MP `mx__pick`: small square dot (filled when picked), name, decorative wave; the picked row is bold ink.
                        HStack(spacing: CYSpacing.sm) {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .strokeBorder(lineWidth: 1)
                                .background(selected == track.id ? RoundedRectangle(cornerRadius: 2, style: .continuous).fill(.primary) : nil)
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            Text(verbatim: track.label).fontWeight(selected == track.id ? .bold : .medium).lineLimit(1)
                            NativeMixerWave(bars: track.bars, muted: !track.on)
                        }
                        .foregroundStyle(selected == track.id ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(locked)
                    .accessibilityLabel(Text(verbatim: track.label + (track.on ? "" : appLocalized("playkit.mixer.mutedSuffix", locale: .current))))
                    .accessibilityAddTraits(selected == track.id ? [.isSelected] : [])
                    Spacer(minLength: 0)
                    if !track.on { Text("playkit.mixer.muted").font(.caption).foregroundStyle(.secondary) }
                    Toggle(isOn: Binding(get: { track.on }, set: { _ in
                        guard !locked else { return }
                        mixer.toggle(track.id); selected = track.id; edited = true; onDirty()
                    })) {
                        Text(verbatim: track.label)
                    }
                    .labelsHidden()
                    .disabled(locked)
                    // MP switch aria: the track name plus ，开着 or ，静音.
                    .accessibilityLabel(Text(verbatim: track.label + (track.on ? locale.pick("，开着", ", on") : locale.pick("，静音", ", muted"))))
                }
                .listRowBackground(edgeOn ? CYColor.dangerSoft : (selected == track.id ? Color.primary.opacity(0.08) : nil))
                .accessibilityIdentifier("playkit.mixer.track." + track.id)
            }
        }
        if let feedback {
            Section {
                // MP `mx__fb`: the server's reply in the stage accent (`--accent`), not the danger red.
                Text(verbatim: feedback).fontWeight(.semibold).foregroundStyle(.tint)
                    .accessibilityIdentifier("playkit.mixer.feedback")
            }
        }
    }

    /// MP `ab`: 复原前 / 复原后 — play one, the caption under it stays readable with the sound off.
    @ViewBuilder private var comparison: some View {
        Section {
            Picker(selection: $side) {
                Text("playkit.mixer.before").tag("before")
                Text("playkit.mixer.after").tag("after")
            } label: {
                Text("playkit.mixer.compare")
            }
            .cyAdaptiveSegmented()
            PlatformAudioHost(rawURL: side == "after" ? mixer.audioAfter : mixer.audioBefore, scope: mediaScope, makeModel: makeAudio)
                .id(side)
            let caption = side == "after" ? mixer.captionAfter : mixer.captionBefore
            if !caption.isEmpty { Text(verbatim: caption).accessibilityAddTraits(.updatesFrequently) }
        }
        .accessibilityIdentifier("playkit.mixer.compare")
    }

    private var primaryAction: NativeGameSubmit? {
        guard !passed, segment["finished"].bool != true else { return nil }
        let payload: [String: PlayWireValue] = ["trackId": .string(selected), "unmuted": .array(mixer.unmuted.map(PlayWireValue.string))]
        let cooling = cooldownLeft > 0
        // MP submitting: the button stays 就是这一轨 and is spoken 提交中. The shell's busy flag
        // would replace that title with a spinner and speak 正在判定….
        let submitting = busy
        return NativeGameSubmit(title: cooling ? Text("playkit.cooldown.retryShort \(cooldownLeft)") : Text("playkit.mixer.submit"),
                                enabled: !locked && mixer.canConfirm(selected) && !cooling && !submitting, busy: false,
                                identifier: "playkit.submit.mixer", action: { requestReview("SUBMIT_MIXER", payload, {}) },
                                accessibilityLabel: submitting ? Text(verbatim: locale.pick("提交中", "Submitting"))
                                    : (cooling ? Text("playkit.cooldown.a11ySubmit \(cooldownLeft)") : nil))
    }

    private func flashEdge() {
        edgeOn = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(reduceMotion ? nil : CYMotion.fade) { edgeOn = false }
        }
    }
}

/// MP `mx__wave`: decorative bars fixed by the track id; a muted track is struck through.
@MainActor struct NativeMixerWave: View {
    let bars: [Int]
    let muted: Bool
    var body: some View {
        HStack(alignment: .center, spacing: 1.5) {
            ForEach(Array(bars.enumerated()), id: \.offset) { _, height in
                Capsule().frame(width: 2, height: CGFloat(height) / 100 * 22)
            }
        }
        .frame(height: 24)
        // MP `mx__bar`: ink bars at .82, .22 when muted with a dashed --sub strike through the middle.
        .foregroundStyle(.primary)
        .opacity(muted ? 0.22 : 0.82)
        .overlay {
            if muted {
                NativeMixerStrikeLine().stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 2])).foregroundStyle(.secondary).frame(height: 1)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A horizontal line through the middle of its frame (the muted track's dashed strike).
private struct NativeMixerStrikeLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
