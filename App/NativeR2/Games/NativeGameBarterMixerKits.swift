import SwiftUI

// MP `components/playkit-barter` (以物换物) and `components/playkit-mixer` (调音台), drawn inside
// `NativeGameShell`. The server replays and judges both; the phone only rehearses and sends the plan.

// MARK: - Barter

@MainActor struct NativeGameBarterKit: View {
    let segment: PlayWireValue
    let enabled: Bool
    let busy: Bool
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let publish: (NativeGameSubmit?) -> Void
    /// The rehearsed offer order (MP `_order`: component state, never sent until 就这样换).
    @State private var order: [String] = []
    @State private var restored = false

    private var plan: PlayKitBarterPlan { PlayKitBarterPlan(segment) }
    private var locked: Bool { segment["passed"].bool == true || segment["finished"].bool == true || !enabled }
    private var view: PlayKitBarterPlan.View { plan.view(order: order, receipt: segment) }
    private var publishKey: String { "\(enabled)|\(busy)|\(locked)|\(order.joined(separator: ","))" }

    var body: some View {
        let current = view
        Group {
            if !plan.title.isEmpty {
                Section { Text(verbatim: plan.title).font(.headline).accessibilityAddTraits(.isHeader) }
            }
            Section {
                ForEach(current.goals) { goal in
                    Label {
                        Text(verbatim: goal.label)
                    } icon: {
                        Image(systemName: goal.met ? "checkmark.circle.fill" : goal.state == .failed ? "xmark.circle.fill" : "circle")
                    }
                    .foregroundStyle(goal.met ? CYColor.successText : goal.state == .failed ? CYColor.dangerText : Color.secondary)
                    .accessibilityLabel(Text("playkit.barter.goalState \(goal.label) \(appLocalized(goal.met ? "playkit.barter.met" : "playkit.barter.notMet", locale: .current))"))
                }
            }
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYSpacing.sm) {
                        ForEach(current.bag) { thing in
                            VStack(spacing: 4) {
                                NativeBarterIcon(icon: thing.icon, glyph: thing.glyph)
                                Text(verbatim: thing.name).font(.caption).lineLimit(1)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(verbatim: thing.name))
                        }
                    }
                }
                if !current.lostKeep.isEmpty {
                    Text("playkit.barter.lost \(current.lostKeep)").font(.footnote).foregroundStyle(CYColor.warningText)
                }
            } header: {
                Text("playkit.barter.bag")
            }
            Section {
                ForEach(current.offers) { offer in
                    Button {
                        guard !locked else { return }
                        let next = plan.pick(order, offer.id)
                        if next != order { order = next; onDirty() }
                    } label: {
                        HStack(spacing: CYSpacing.sm) {
                            Text(verbatim: offer.used ? "\(offer.step)" : offer.key)
                                .font(.headline.monospacedDigit())
                                .frame(minWidth: 28)
                            Text(verbatim: offer.giveName)
                            Image(systemName: "arrow.right").accessibilityHidden(true)
                            Text(verbatim: offer.getName)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(offer.state == .off ? Color.secondary : Color.primary)
                    }
                    .disabled(locked || offer.state != .ready)
                    .accessibilityLabel(offer.used
                        ? Text("playkit.barter.offerStep \(offer.key) \(offer.giveName) \(offer.getName) \(offer.step)")
                        : Text("playkit.barter.offer \(offer.key) \(offer.giveName) \(offer.getName)"))
                    .accessibilityIdentifier("playkit.barter.offer." + offer.id)
                }
                Button("playkit.barter.undo") { order = PlayKitBarterPlan.undo(order); onDirty() }
                    .disabled(!current.canUndo || segment["passed"].bool == true || locked)
                    .accessibilityIdentifier("playkit.barter.undo")
            }
            if !current.wrongFeedback.isEmpty || !current.wrongGoal.isEmpty {
                Section {
                    Group {
                        if !current.wrongFeedback.isEmpty { Text(verbatim: current.wrongFeedback) }
                        else { Text("playkit.barter.notYet \(current.wrongGoal)") }
                    }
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

    private var primaryAction: NativeGameSubmit? {
        guard segment["passed"].bool != true else { return nil }
        let payload: [String: PlayWireValue] = ["order": .array(order.map(PlayWireValue.string))]
        return NativeGameSubmit(title: Text("playkit.barter.submit"), enabled: !locked && view.canSubmit, busy: busy,
                                identifier: "playkit.submit.barter", action: { requestReview("SUBMIT_BARTER", payload, {}) })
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

    private var passed: Bool { segment["passed"].bool == true }
    private var locked: Bool { passed || segment["finished"].bool == true || !enabled }
    private var publishKey: String { "\(enabled)|\(busy)|\(locked)|\(selected)|\(mixer.canConfirm(selected))|\(passed)" }
    private var feedback: String? {
        guard !passed, !edited, (segment["attempts"].integer ?? 0) > 0,
              let line = segment["lastFeedback"].text, !line.isEmpty else { return nil }
        return line
    }

    var body: some View {
        Group {
            if !mixer.title.isEmpty {
                Section { Text(verbatim: mixer.title).font(.headline).accessibilityAddTraits(.isHeader) }
            }
            if passed { comparison } else { board }
        }
        .onAppear(perform: load)
        .onChange(of: segment["tracks"]) { _, _ in load() }
        .onChange(of: segment["attempts"].integer) { _, _ in edited = false; if !passed { wrongPulse += 1 } }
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
        Section {
            ForEach(mixer.tracks) { track in
                HStack(spacing: CYSpacing.sm) {
                    Button {
                        guard !locked else { return }
                        selected = track.id
                    } label: {
                        HStack(spacing: CYSpacing.sm) {
                            Image(systemName: selected == track.id ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(.tint)
                                .accessibilityHidden(true)
                            Text(verbatim: track.label)
                            NativeMixerWave(bars: track.bars, muted: !track.on)
                        }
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
                    .accessibilityLabel(Text(verbatim: track.label))
                }
                .accessibilityIdentifier("playkit.mixer.track." + track.id)
            }
        }
        if let feedback {
            Section {
                Text(verbatim: feedback).foregroundStyle(CYColor.dangerText)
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
        return NativeGameSubmit(title: Text("playkit.mixer.submit"), enabled: !locked && mixer.canConfirm(selected), busy: busy,
                                identifier: "playkit.submit.mixer", action: { requestReview("SUBMIT_MIXER", payload, {}) })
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
        .foregroundStyle(muted ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint))
        .overlay { if muted { Rectangle().frame(height: 1.5).foregroundStyle(.secondary) } }
        .accessibilityHidden(true)
    }
}
