import SwiftUI

// Native r2 games, template C (design backlog P1 · L6 G-001 / G-002 / G-003).
// The five kinds that still fell back to the legacy forms (true/false, image guess, jigsaw,
// scratch card, compare) and the UG-03 accusation now draw inside `NativeGameShell`.
// Same write paths and payloads as `PlayKitNewGameForms`, `PlayCompareView` and
// `PlayKitAccusationView` (SUBMIT_TRUE_FALSE, SUBMIT_IMAGE_GUESS, SUBMIT_JIGSAW,
// SUBMIT_SCRATCH_CARD, SUBMIT_COMPARE, SUBMIT_QA accusation); only the drawing changes.
// Apple references: Settings selection lists (true/false, compare), Photos grid (jigsaw),
// Wallet pass reveal (scratch), Contacts card + confirmation dialog (accusation).
enum NativeGameKitsC {
    static let kinds: Set<PlayKitScreenKind> = [.trueFalse, .imageGuess, .jigsaw, .scratchCard, .compare]
}

extension PlayKitScreen {
    // MARK: Dispatch (NativeGameScreenHost.nativeControls routes these kinds here)

    @ViewBuilder var nativeControlsC: some View {
        switch kind {
        case .trueFalse: nativeTrueFalse
        case .imageGuess: nativeImageGuess
        case .jigsaw:
            NativeGameJigsawKit(segment: raw, approvedHosts: approvedArtworkHosts, enabled: enabled,
                busy: model.phase == "submitting", onDirty: { dirty = true }, requestReview: nativePrepare,
                publish: { nativeChildSubmit = $0 })
                .id(runtimeIdentity)
        case .scratchCard:
            NativeGameScratchKit(segment: raw, revealed: projection.complete, enabled: enabled,
                busy: model.phase == "submitting", approvedHosts: approvedArtworkHosts, requestReview: nativePrepare,
                publish: { nativeChildSubmit = $0 })
                .id(runtimeIdentity)
        case .compare:
            NativeGameCompareKit(segment: raw, revision: runtimeIdentity, enabled: enabled,
                busy: model.phase == "submitting", currentRevision: { runtimeIdentity },
                onDirty: { dirty = true }, requestReview: nativePrepare,
                publish: { nativeChildSubmit = $0 })
                .id(childReset)
        case .barter:
            NativeGameBarterKit(segment: raw, enabled: enabled, busy: model.phase == "submitting",
                cooldownLeft: cooldownBlocksSubmit ? cooldown.left : 0,
                onDirty: { dirty = true }, requestReview: nativePrepare, publish: { nativeChildSubmit = $0 })
                .id(childReset)
        case .mixer:
            NativeGameMixerKit(segment: raw, enabled: enabled, busy: model.phase == "submitting", mediaScope: mediaScope,
                cooldownLeft: cooldownBlocksSubmit ? cooldown.left : 0,
                makeAudio: makeAudio, onDirty: { dirty = true }, requestReview: nativePrepare, publish: { nativeChildSubmit = $0 })
                .id(childReset)
        default: EmptyView()
        }
    }

    /// Bottom-bar action for the template C kits whose draft lives on the screen.
    var nativeKitSubmitC: NativeGameSubmit? {
        guard !projection.complete else { return nil }
        switch kind {
        case .trueFalse:
            return nativeSubmit("SUBMIT_TRUE_FALSE", ["answer": .bool(selected.contains("true"))],
                                valid: selected.contains("true") || selected.contains("false"))
        case .imageGuess:
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return nativeSubmit("SUBMIT_IMAGE_GUESS", ["guess": .string(trimmed)], valid: !trimmed.isEmpty)
        default:
            return nil
        }
    }

    // MARK: true / false (Settings-style two-row selection)

    @ViewBuilder var nativeTrueFalse: some View {
        if let image = raw["imageUrl"].text, !image.isEmpty {
            Section { PlayKitArtwork(source: image, approvedHosts: approvedArtworkHosts).frame(maxWidth: .infinity) }
        }
        Section {
            nativeTrueFalseRow(id: "true", key: "playkit.trueFalse.true", systemImage: "checkmark.circle")
            nativeTrueFalseRow(id: "false", key: "playkit.trueFalse.false", systemImage: "xmark.circle")
        }
        .cyHaptic(.selection, trigger: selected)
        if projection.complete, let explanation = raw["explanation"].text, !explanation.isEmpty {
            Section {
                Text(verbatim: explanation).fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("playkit.trueFalse.explanation")
            }
            .accessibilityIdentifier("playkit.trueFalse.explanation")
        }
    }

    private func nativeTrueFalseRow(id: String, key: String, systemImage: String) -> some View {
        let on = selected.contains(id)
        return Button {
            selected = [id]
            dirty = true
        } label: {
            HStack {
                Label(LocalizedStringKey(key), systemImage: systemImage).foregroundStyle(.primary)
                Spacer(minLength: 0)
                if on { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint).accessibilityHidden(true) }
            }
            .contentShape(Rectangle())
        }
        .disabled(!enabled)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("playkit.trueFalse." + id)
    }

    // MARK: image guess (picture, reveal gauge, clue list, one text field)

    @ViewBuilder var nativeImageGuess: some View {
        let revealPercent = max(0, min(100, raw["revealPercent"].integer ?? (projection.complete ? 100 : 35)))
        let revealLevel = raw["revealLevel"].integer ?? 0
        let totalClues = raw["totalClues"].integer ?? 0
        // The blur is the game itself (the picture clears as clues are revealed), not decoration.
        let blurRadius: CGFloat = projection.complete ? 0 : CGFloat(max(0, 100 - revealPercent)) * 0.16
        Section {
            PlayKitArtwork(source: raw["imageUrl"].text, approvedHosts: approvedArtworkHosts)
                .blur(radius: blurRadius)
                .clipped()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text("playkit.imageGuess.artworkLabel"))
                .accessibilityIdentifier("playkit.imageGuess.artwork")
            ProgressView(value: Double(revealPercent), total: 100) {
                Text(verbatim: appLocalized("playkit.imageGuess.revealPct \(revealPercent)", locale: .current))
                    .contentTransition(.numericText())
            }
            .accessibilityIdentifier("playkit.imageGuess.revealPct")
            if totalClues > 0 {
                Text("playkit.imageGuess.cluesCount \(revealLevel) \(totalClues)")
                    .accessibilityLabel(Text("playkit.imageGuess.cluesCount.a11y \(revealLevel) \(totalClues)"))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("playkit.imageGuess.cluesCount")
            }
        }
        let clues = (raw["revealedClues"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        if !clues.isEmpty || (totalClues > revealLevel && enabled) {
            Section {
                ForEach(Array(clues.enumerated()), id: \.offset) { index, clue in
                    Label {
                        Text(verbatim: clue).fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "\(min(index + 1, 50)).circle")
                    }
                }
                if totalClues > revealLevel && enabled {
                    Button {
                        prepare("SUBMIT_IMAGE_GUESS", ["action": .string("REVEAL_STEP")])
                    } label: {
                        Label("playkit.imageGuess.revealNext", systemImage: "eye")
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.imageGuess.revealNext")
                }
            } header: {
                Text("nativeGames.imageGuess.clues")
            }
            .accessibilityIdentifier("playkit.imageGuess.clues")
        }
        if !projection.complete {
            Section {
                TextField("playkit.imageGuess.guessPlaceholder", text: textBinding(limit: 200))
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit {
                        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard enabled, !trimmed.isEmpty else { return }
                        nativePrepare("SUBMIT_IMAGE_GUESS", ["guess": .string(trimmed)])
                    }
                    .disabled(!enabled)
                    .accessibilityIdentifier("playkit.imageGuess.input")
            }
        } else if let answer = raw["answer"].text, !answer.isEmpty {
            Section {
                LabeledContent {
                    Text(verbatim: answer)
                } label: {
                    Text("playkit.qa.revealedAnswer")
                }
                .accessibilityIdentifier("playkit.imageGuess.answer")
            }
        }
    }

    // MARK: UG-03 accusation (G-002: inside the shell instead of its own full-screen layout)

    @ViewBuilder var nativeAccusation: some View {
        if let accusation = accusationProjection {
            NativeGameAccusationKit(projection: accusation, approvedHosts: approvedArtworkHosts, enabled: enabled,
                busy: model.phase == "submitting", accuse: accusationWrite,
                close: presentation == .inline ? nil : { dismiss() },
                publish: { nativeChildSubmit = $0 })
        }
    }
}

// MARK: - Jigsaw (tap two tiles to swap; Photos-style grid)

@MainActor struct NativeGameJigsawKit: View {
    let segment: PlayWireValue
    let approvedHosts: Set<String>
    let enabled: Bool
    let busy: Bool
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let publish: (NativeGameSubmit?) -> Void
    @State private var order: [Int] = []
    @State private var pickedIndex: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rows: Int { max(2, min(4, segment["rows"].integer ?? 2)) }
    private var cols: Int { max(2, min(4, segment["cols"].integer ?? 2)) }
    private var total: Int { rows * cols }
    private var serverOrder: [Int] {
        let incoming = (segment["order"].array ?? []).compactMap(\.integer)
        if incoming.count == total && Set(incoming) == Set(0..<total) { return incoming }
        return Array(0..<total)
    }
    private var isValidOrder: Bool { order.count == total && Set(order) == Set(0..<total) }
    private var solved: Bool { segment["solved"].bool == true }
    private var publishKey: String { "\(enabled)|\(busy)|\(isValidOrder)|\(solved)" }

    var body: some View {
        Section {
            Text("playkit.jigsaw.instructions").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: cols), spacing: 4) {
                ForEach(Array(order.enumerated()), id: \.element) { position, piece in
                    tile(piece: piece, position: position)
                }
            }
            .padding(.vertical, 4)
            .accessibilityIdentifier("playkit.jigsaw.grid")
            if let moves = segment["moves"].integer, moves > 0 {
                LabeledContent {
                    Text(verbatim: String(moves)).monospacedDigit().contentTransition(.numericText())
                } label: {
                    Text("playkit.attempts")
                }
            }
        }
        .cyHaptic(.selection, trigger: pickedIndex)
        .cyHaptic(.impactLight, trigger: order)
        .cyHaptic(.success, trigger: solved, where: CYHapticTransition.turnedOn)
        .onAppear { if order.isEmpty { order = serverOrder } }
        .onChange(of: serverOrder) { _, incoming in order = incoming; pickedIndex = nil }
        .onChange(of: publishKey, initial: true) { _, _ in publish(primaryAction) }
    }

    private func tile(piece: Int, position: Int) -> some View {
        let picked = pickedIndex == position
        return Button { tap(position) } label: {
            tileArtwork(piece: piece)
                .frame(maxWidth: .infinity, minHeight: 72)
                .background(.fill.tertiary)
                .overlay(alignment: .topLeading) {
                    Text(verbatim: "\(piece + 1)")
                        .font(.caption.monospacedDigit())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.background, in: Capsule())
                        .padding(4)
                        .accessibilityHidden(true)
                }
                .overlay {
                    if picked { Rectangle().strokeBorder(.tint, lineWidth: 3).accessibilityHidden(true) }
                }
                .clipped()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text("playkit.jigsaw.tileLabel \(piece + 1) \(position + 1)"))
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier("playkit.jigsaw.tile.\(position)")
    }

    @ViewBuilder private func tileArtwork(piece: Int) -> some View {
        if let url = segment["imageUrl"].text, !url.isEmpty {
            let srcRow = piece / cols
            let srcCol = piece % cols
            GeometryReader { proxy in
                PlayKitArtwork(source: url, approvedHosts: approvedHosts)
                    .frame(width: proxy.size.width * CGFloat(cols), height: proxy.size.height * CGFloat(rows))
                    .offset(x: -CGFloat(srcCol) * proxy.size.width, y: -CGFloat(srcRow) * proxy.size.height)
            }
            .clipped()
        } else {
            Text(verbatim: "\(piece + 1)").font(.title2.monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    private func tap(_ index: Int) {
        guard enabled, order.indices.contains(index) else { return }
        if let first = pickedIndex, first != index, order.indices.contains(first) {
            withAnimation(reduceMotion ? nil : .snappy) { order.swapAt(first, index) }
            pickedIndex = nil
            onDirty()
        } else {
            pickedIndex = pickedIndex == index ? nil : index
        }
    }

    private var primaryAction: NativeGameSubmit? {
        guard !solved else { return nil }
        let submitted = order
        return NativeGameSubmit(title: Text("playkit.jigsaw.submit"), enabled: enabled && isValidOrder, busy: busy,
                                identifier: "playkit.submit.jigsaw",
                                action: { requestReview("SUBMIT_JIGSAW", ["order": .array(submitted.map(PlayWireValue.int))], {}) })
    }
}

// MARK: - Scratch card (Wallet-style reveal; the bottom bar reveals without scratching)

/// Motion r2 R3: one selection tick per quarter scratched, only with the motion flag on.
enum NativeScratchQuarter {
    static func ticks(_ old: Int, _ next: Int) -> Bool { NativeR2Flags.motion2 && next > old }
}

@MainActor struct NativeGameScratchKit: View {
    let segment: PlayWireValue
    let revealed: Bool
    let enabled: Bool
    let busy: Bool
    let approvedHosts: Set<String>
    let requestReview: PlayKitReviewRequest
    let publish: (NativeGameSubmit?) -> Void
    @State private var tracker: CYScratchProgressTracker
    @State private var lastDragPoint: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(segment: PlayWireValue, revealed: Bool, enabled: Bool, busy: Bool, approvedHosts: Set<String>,
         requestReview: @escaping PlayKitReviewRequest, publish: @escaping (NativeGameSubmit?) -> Void) {
        self.segment = segment; self.revealed = revealed; self.enabled = enabled; self.busy = busy
        self.approvedHosts = approvedHosts; self.requestReview = requestReview; self.publish = publish
        _tracker = State(initialValue: CYScratchProgressTracker(threshold: CYScratchProgressTracker.clampThreshold(segment["threshold"].double)))
    }

    private var threshold: Double { CYScratchProgressTracker.clampThreshold(segment["threshold"].double) }
    private var isRevealed: Bool { revealed || tracker.revealed }
    private var coverLabel: String? { segment["coverLabel"].text.flatMap { $0.isEmpty ? nil : $0 } }
    private var publishKey: String { "\(enabled)|\(busy)|\(isRevealed)" }

    /// Brushed iridescent pearl-silver / champagne-gold metallic foil palette using DesignSystem tokens.
    private static var foilStops: [Gradient.Stop] {
        [
            .init(color: CYChanceKitPalette.coinConic[3].0, location: 0.00),
            .init(color: CYNight.lanternHot.opacity(0.92), location: 0.22),
            .init(color: CYChanceKitPalette.coinConic[1].0, location: 0.44),
            .init(color: CYChanceKitPalette.coinConic[0].0, location: 0.64),
            .init(color: CYNight.lanternHot.opacity(0.88), location: 0.82),
            .init(color: CYChanceKitPalette.coinConic[2].0, location: 1.00),
        ]
    }

    var body: some View {
        let ticketShape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        let foilShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        Section {
            ZStack {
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
                    prize
                        .frame(maxWidth: .infinity, minHeight: 168)
                        .padding(CYSpacing.lg)
                }
                if !isRevealed {
                    cover.transition(.opacity)
                }
            }
            .padding(CYSpacing.sm)
            .background {
                ticketShape.fill(CYDS.Tone.card)
                ticketShape.fill(
                    LinearGradient(
                        colors: [CYDS.Tone.text.opacity(0.06), Color.clear, CYDS.Tone.bg.opacity(0.28)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            .overlay(
                ticketShape.strokeBorder(
                    LinearGradient(
                        colors: [CYDS.Tone.text.opacity(0.38), CYDS.Tone.text.opacity(0.08), CYDS.Tone.text.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.5
                )
            )
            .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
            .listRowBackground(Color.clear)
            .animation(reduceMotion ? nil : .smooth, value: isRevealed)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(isRevealed ? Text("playkit.scratch.revealedPlaceholder")
                                : Text(verbatim: coverLabel ?? appLocalized("playkit.scratch.coverPrompt", locale: .current)))
            .accessibilityIdentifier("playkit.scratchCard.surface")
        }
        .cyHaptic(.success, trigger: isRevealed, where: CYHapticTransition.turnedOn)
        // Motion r2 R3: a selection tick per quarter scratched.
        .cyHaptic(.selection, trigger: Int(tracker.progress * 4), where: NativeScratchQuarter.ticks)
        .onChange(of: publishKey, initial: true) { _, _ in publish(primaryAction) }
    }

    @ViewBuilder private var prize: some View {
        VStack(spacing: 8) {
            if let prizeText = segment["prizeText"].text, !prizeText.isEmpty {
                Text(verbatim: prizeText).font(.title3.bold()).multilineTextAlignment(.center)
                    .accessibilityIdentifier("playkit.scratchCard.prize")
            } else {
                Text("playkit.scratch.revealedPlaceholder").foregroundStyle(.secondary)
                    .accessibilityIdentifier("playkit.scratchCard.placeholder")
            }
            if let url = segment["revealImageUrl"].text, !url.isEmpty {
                PlayKitArtwork(source: url, approvedHosts: approvedHosts)
            }
        }
        .motionR2HoloSheen(active: isRevealed, cornerRadius: CYDS.Radius.card) // motion r2 R2: the prize shines once revealed
        .accessibilityHidden(!isRevealed)
    }

    private var cover: some View {
        let foilShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let promptOpacity = max(0.0, 1.0 - tracker.progress * 7.0)
        return GeometryReader { proxy in
            ZStack {
                Canvas { context, size in
                    drawFoil(in: &context, size: size)
                    context.blendMode = .destinationOut
                    let scaleX = size.width / max(1, tracker.width)
                    let scaleY = size.height / max(1, tracker.height)
                    for stroke in tracker.segments {
                        var path = Path()
                        path.move(to: CGPoint(x: stroke.from.x * scaleX, y: stroke.from.y * scaleY))
                        path.addLine(to: CGPoint(x: stroke.to.x * scaleX, y: stroke.to.y * scaleY))
                        context.stroke(path, with: .color(.black),
                                       style: StrokeStyle(lineWidth: stroke.radius * 2 * max(scaleX, scaleY), lineCap: .round, lineJoin: .round))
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
                        lastDragPoint = value.location
                        let scaleX = tracker.width / max(1, proxy.size.width)
                        let scaleY = tracker.height / max(1, proxy.size.height)
                        let p1 = CYScratchProgressTracker.Point(x: from.x * scaleX, y: from.y * scaleY)
                        let p2 = CYScratchProgressTracker.Point(x: value.location.x * scaleX, y: value.location.y * scaleY)
                        if tracker.stamp(from: p1, to: p2, radius: 22) {
                            requestReview("SUBMIT_SCRATCH_CARD", ["progress": .number(max(threshold, tracker.progress))], {})
                        } else {
                            CYHaptics.selection.play()
                        }
                    }
                    .onEnded { _ in lastDragPoint = nil }
            )
        }
        .frame(minHeight: 168)
        .accessibilityHidden(true)
    }

    private func drawFoil(in context: inout GraphicsContext, size: CGSize) {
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
        context.fill(
            foilPath,
            with: .linearGradient(
                Gradient(colors: [Color.clear, CYNight.foilC.opacity(0.08), Color.clear]),
                startPoint: CGPoint(x: size.width, y: 0),
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )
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
    }

    private var foilPromptBadge: some View {
        HStack(spacing: CYSpacing.xs) {
            Image(systemName: "hand.draw.fill")
                .cyText(.label, weight: .semibold)
            Text(verbatim: coverLabel ?? appLocalized("playkit.scratch.coverPrompt", locale: .current))
                .cyText(.label, weight: .semibold)
        }
        .foregroundStyle(CYDS.Tone.onMedia)
        .padding(.horizontal, CYSpacing.md)
        .padding(.vertical, CYSpacing.sm)
        .background(Color.black.opacity(0.52), in: Capsule())
        .cyGlass(in: Capsule())
        .overlay(Capsule().strokeBorder(CYDS.Tone.onMedia.opacity(0.32), lineWidth: 0.5))
    }

    private var primaryAction: NativeGameSubmit? {
        guard !isRevealed else { return nil }
        return NativeGameSubmit(title: Text("playkit.scratch.revealDirect"), enabled: enabled, busy: busy,
                                identifier: "playkit.scratchCard.revealDirect",
                                action: {
                                    if tracker.revealAll() {
                                        requestReview("SUBMIT_SCRATCH_CARD", ["progress": .number(1.0)], {})
                                    }
                                })
    }
}

// MARK: - Compare (two timelines as Settings-style selection lists)

@MainActor struct NativeGameCompareKit: View {
    let segment: PlayWireValue
    let revision: String
    let enabled: Bool
    let busy: Bool
    let currentRevision: () -> String
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let publish: (NativeGameSubmit?) -> Void
    @State private var selection = PlayCompareSelection()
    @State private var confirmReload = false
    @State private var issue: PlayExperienceError?
    /// MP `onToggle` clears the verdict line: once the player changes a mark, the last 还没标对 line goes away.
    @State private var editedSinceVerdict = false

    private var question: PlayCompareQuestion? { try? PlayCompareQuestion(segment) }
    private var stale: Bool { selection.revision != revision }
    private var publishKey: String { "\(enabled)|\(busy)|\(stale)|\(question?.finished ?? true)|\(selection.marked.count)" }

    var body: some View {
        Group {
            // MP `playkit-compare`: prompt (shell header) → both timelines in order → one feedback line → 就标这些 / 继续.
            if let question {
                side(question.left, question: question)
                side(question.right, question: question)
                statusSection(question)
            } else {
                Section { Text("playkit.compare.invalid") }
            }
        }
        .onAppear { if selection.revision == nil, let question { selection.restore(question, revision: revision) } }
        .onChange(of: question?.attempts) { _, _ in editedSinceVerdict = false }
        .onChange(of: publishKey, initial: true) { _, _ in publish(primaryAction) }
        .cyHaptic(.selection, trigger: selection.marked)
        .modifier(PlayKitConfirmSheet(isPresented: $confirmReload, title: "playkit.compare.reloadQuestion",
                                      confirmTitle: "playkit.compare.reload",
                                      cancelTitle: "playkit.cancel", destructive: true,
                                      confirmIdentifier: "playkit.compare.reload.confirm") {
            if let question { selection.restore(question, revision: revision); issue = nil }
        })
    }

    /// MP `so__fb`: 全标对了 / 次数用完了，这次不扣生命 / 还没标对，再对照一遍 once judged; a changed question and a write
    /// issue stay here too (native recovery).
    @ViewBuilder private func statusSection(_ question: PlayCompareQuestion) -> some View {
        let judged = question.finished || (question.attempts > 0 && !editedSinceVerdict)
        let recover = !question.finished && stale
        if judged || recover || issue != nil {
            Section {
                if judged {
                    let ok = question.passed || question.lastCorrect
                    Label(ok ? LocalizedStringKey("playkit.compare.correct")
                              : (question.finished ? LocalizedStringKey("playkit.compare.outOfTries") : LocalizedStringKey("playkit.compare.incorrect")),
                          systemImage: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.headline)
                        .cyVerdictStyle(ok, success: CYColor.successText, danger: CYColor.dangerText)
                        .accessibilityIdentifier("playkit.compare.receipt")
                }
                if let issue {
                    Label { PlayExperienceIssueView(issue: issue) } icon: { Image(systemName: "exclamationmark.triangle") }
                }
            } footer: {
                if recover {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("playkit.compare.changed")
                        Button("playkit.compare.reload") { confirmReload = true }
                            .buttonStyle(.cy(.text))
                            .disabled(!enabled)
                            .accessibilityIdentifier("playkit.compare.reload")
                    }
                }
            }
        }
    }

    private func side(_ side: PlayCompareQuestion.Side, question: PlayCompareQuestion) -> some View {
        Section {
            ForEach(side.items) { item in
                let on = selection.marked.contains(item.id)
                Button {
                    selection.toggle(item.id, question: question, revision: currentRevision())
                    editedSinceVerdict = true
                    onDirty()
                } label: {
                    // MP `cp__row`: the year in the sort row's italic numeral column (ink while marked), the event beside it.
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        if !item.time.isEmpty {
                            Text(verbatim: item.time)
                                .font(.body.weight(.heavy).italic())
                                .monospacedDigit()
                                .foregroundStyle(question.passed && on ? AnyShapeStyle(CYColor.successText)
                                                 : (on ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)))
                                .frame(minWidth: 48, alignment: .leading)
                        }
                        Text(verbatim: item.text).fontWeight(.semibold).foregroundStyle(.primary).lineLimit(2)
                        Spacer(minLength: 0)
                        if on {
                            Image(systemName: "checkmark").fontWeight(.semibold)
                                .foregroundStyle(question.passed ? AnyShapeStyle(CYColor.successText) : AnyShapeStyle(.tint))
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                // MP: marked rows take the sort row's `is-pick` ink ring; after a pass they turn success-soft (`is-right`).
                .listRowBackground(on ? (question.passed
                    ? AnyView(CYColor.successSoft)
                    : AnyView(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).strokeBorder(.primary, lineWidth: 2))) : nil)
                .disabled(!enabled || stale || question.finished)
                .accessibilityLabel(Text(verbatim: [side.label, item.time, item.text].filter { !$0.isEmpty }.joined(separator: ", ")))
                .accessibilityValue(Text(on ? LocalizedStringKey("playkit.compare.selected") : LocalizedStringKey("playkit.compare.unselected")))
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("playkit.compare.item." + item.id)
            }
        } header: {
            if !side.label.isEmpty { Text(verbatim: side.label) }
        }
    }

    private var primaryAction: NativeGameSubmit? {
        guard let question, !question.finished else { return nil }
        // MP: 就标这些 stays grey until at least one row is marked.
        return NativeGameSubmit(title: Text("playkit.compare.submit"), enabled: enabled && !stale && !selection.marked.isEmpty, busy: busy,
                                identifier: "playkit.submit.compare",
                                action: {
                                    do {
                                        let payload = try selection.payload(question, revision: currentRevision())
                                        requestReview("SUBMIT_COMPARE", payload, {})
                                        issue = nil
                                    } catch { issue = error as? PlayExperienceError ?? .invalidAction }
                                })
    }
}

// MARK: - Accusation (clue board, one suspect at a time, accuse with a confirmation dialog)

@MainActor struct NativeGameAccusationKit: View {
    let projection: PlayKitAccusationProjection
    let approvedHosts: Set<String>
    let enabled: Bool
    let busy: Bool
    let accuse: PlayKitAccusationWrite?
    let close: (() -> Void)?
    let publish: (NativeGameSubmit?) -> Void
    @State private var current = 0
    @State private var confirmOpen = false
    @State private var openClue: PlayKitAccusationProjection.Clue?
    @State private var unavailable = false
    /// r17 #12: how / why picks; the accuse button waits until every slot has one.
    @State private var picks: [String: String] = [:]
    /// r17 L15: set only in a team; the leader can send the server's suspects to a team vote.
    @Environment(\.teamSocial) private var team
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var suspect: PlayKitAccusationProjection.Suspect? {
        projection.suspects.indices.contains(current) ? projection.suspects[current] : nil
    }
    private var publishKey: String {
        "\(enabled)|\(busy)|\(current)|\(projection.showsEnding)|\(projection.pending)|\(projection.suspects.count)|\(projection.statementsComplete(picks))"
    }
    private var won: Bool { projection.outcome == .solved || projection.outcome == .early }

    var body: some View {
        Group {
            if projection.showsEnding { ending } else { investigation }
        }
        .onChange(of: projection.suspects.count) { _, count in current = min(current, max(0, count - 1)) }
        .onChange(of: team?.state.teamAccusationPick, initial: true) { _, pick in
            if let pick, let index = projection.suspects.firstIndex(where: { $0.id == pick }) { current = index }
        }
        .onChange(of: publishKey, initial: true) { _, _ in publish(primaryAction) }
        .cyHaptic(.error, trigger: projection.wrongAttempt, where: CYHapticTransition.turnedOn)
        .cyHaptic(.success, trigger: won, where: CYHapticTransition.turnedOn)
        // G11: 这是最终指认 is confirmed in a `CYSheet` with 确认指认 / 再想想 pinned at the bottom.
        .cySheet(isPresented: $confirmOpen) {
            if let target = suspect { confirmSheet(target) }
        }
        .cySheet(item: $openClue) { clue in clueSheet(clue) }
    }

    private var confirmTitle: String {
        let name = (suspect?.name).flatMap { $0.isEmpty ? nil : $0 } ?? appLocalized("playkit.accusation.someone", locale: locale)
        return appLocalized("playkit.accusation.confirmTitle \(name)", locale: locale)
    }

    private func confirmMessage(_ target: PlayKitAccusationProjection.Suspect) -> String {
        let lead = target.identity.isEmpty ? "" : target.identity + " · "
        return lead + appLocalized("playkit.accusation.final", locale: locale)
    }

    private func confirmSheet(_ target: PlayKitAccusationProjection.Suspect) -> some View {
        CYSheet(verbatim: confirmTitle) {
            Text(verbatim: confirmMessage(target))
                .cyText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYButton("playkit.accusation.confirm") { confirmAccusation(target) }
                    .accessibilityIdentifier("playkit.accusation.confirm")
                CYButton("playkit.accusation.thinkAgain", variant: .secondary) { confirmOpen = false }
                    .accessibilityIdentifier("playkit.accusation.cancel")
            }
        }
        .accessibilityIdentifier("playkit.accusation.confirmPanel")
    }

    private func confirmAccusation(_ target: PlayKitAccusationProjection.Suspect) {
        confirmOpen = false
        guard let accuse else {
            unavailable = true
            IslandCenter.shared.status(.key("playkit.questo.unavailable"), tone: .warning)
            return
        }
        accuse(target.id, projection.slots.isEmpty ? [:] : picks.filter { key, _ in projection.slots.contains { $0.id == key } })
    }

    // MARK: Investigation

    @ViewBuilder private var investigation: some View {
        if projection.boardImage != nil || !projection.clues.isEmpty {
            Section {
                if let image = projection.boardImage {
                    PlayKitArtwork(source: image, approvedHosts: approvedHosts)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(projection.boardAlt.isEmpty ? Text("playkit.accusation.board") : Text(verbatim: projection.boardAlt))
                }
                ForEach(Array(projection.clues.enumerated()), id: \.element.id) { index, clue in
                    let name = clue.name.isEmpty ? appLocalized("playkit.accusation.clue", locale: locale) : clue.name
                    Button { openClue = clue } label: {
                        Label(name, systemImage: "pin")
                    }
                    .accessibilityLabel(Text("playkit.accusation.clueLabel \(name)"))
                    .accessibilityIdentifier("playkit.accusation.clue.\(index)")
                }
            } header: {
                Text("playkit.accusation.board")
            }
            .accessibilityIdentifier("playkit.accusation.board")
        }
        let introTexts: [String] = projection.intro.compactMap { block in
            if case .text(let value) = block { return value }
            return nil
        }
        if !introTexts.isEmpty {
            Section {
                ForEach(Array(introTexts.enumerated()), id: \.offset) { _, value in
                    Text(verbatim: value).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        if projection.wrongAttempt {
            Section {
                Label {
                    Text(verbatim: projection.retryNote.isEmpty
                         ? appLocalized(projection.slots.isEmpty ? "playkit.accusation.wrong" : "playkit.accusation.statementsWrong", locale: locale)
                         : projection.retryNote)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "xmark.circle")
                }
                .foregroundStyle(CYColor.dangerText)
                .accessibilityIdentifier("playkit.accusation.wrong")
                PlayKitCloseHintLine(count: projection.closeHint)
            }
        }
        if !projection.slots.isEmpty {
            Section {
                PlayKitStatementPickers(slots: projection.slots, picks: $picks)
            } header: {
                Text("playkit.accusation.statements")
            }
            .accessibilityIdentifier("playkit.accusation.statements")
        }
        if unavailable {
            Section {
                Label("playkit.questo.unavailable", systemImage: "exclamationmark.triangle")
                    .accessibilityIdentifier("playkit.accusation.unavailable")
            }
        }
        if let suspect {
            Section {
                // Tap the card (or 再想想) for the next suspect. No swipe (owner rule: buttons, not swipes).
                suspectCard(suspect)
                    .id(suspect.id)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.push(from: .trailing))
                    .contentShape(Rectangle())
                    .onTapGesture { next() }
                if projection.suspects.count > 1 {
                    // MP ghost button 再想想 next to 指认 X: look at the next suspect.
                    Button(action: next) {
                        Label("playkit.accusation.thinkAgain", systemImage: "chevron.right")
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.accusation.next")
                }
                if let team, team.state.isLeader, projection.suspects.count > 1 {
                    Button {
                        let options = projection.suspects.map { TeamSocialState.Option(id: $0.id, label: $0.name) }
                        Task { await team.openAccusation(options: options, nodeID: nil) }
                    } label: {
                        Label("teamSocial.teamVote", systemImage: "person.3")
                    }
                    .disabled(team.busy)
                    .accessibilityIdentifier("playkit.accusation.teamVote")
                }
            } header: {
                Text("playkit.accusation.position \(current + 1) \(projection.suspects.count)")
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .accessibilityIdentifier("playkit.accusation.deck")
        }
    }

    private func suspectCard(_ suspect: PlayKitAccusationProjection.Suspect) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let avatar = suspect.avatar {
                PlayKitArtwork(source: avatar, approvedHosts: approvedHosts)
                    .frame(maxWidth: .infinity, maxHeight: 180)
                    .accessibilityHidden(true)
            }
            LabeledContent {
                EmptyView()
            } label: {
                Text(verbatim: suspect.name).font(.headline)
                if !suspect.identity.isEmpty { Text(verbatim: suspect.identity) }
            }
            ForEach(Array(suspect.testimony.enumerated()), id: \.offset) { _, line in
                Label {
                    Text(verbatim: appQuoted(line, locale: locale)).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "quote.opening")
                }
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        // G6-a11y: the label keeps the testimony (a bare name override dropped it), and swipe up / down is the
        // VoiceOver twin of the card's tap / horizontal swipe, so the previous suspect is reachable without a drag.
        .accessibilityLabel(Text(verbatim: suspectSpoken(suspect)))
        .accessibilityValue(Text("playkit.accusation.position \(current + 1) \(projection.suspects.count)"))
        .accessibilityHint(projection.suspects.count > 1 ? Text("g6a11y.accusation.flip.hint") : Text(verbatim: ""))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: flip(by: 1)
            case .decrement: flip(by: -1)
            @unknown default: break
            }
        }
    }

    /// Name, identity and each testimony line, joined with the locale's list comma (G6-a11y).
    private func suspectSpoken(_ suspect: PlayKitAccusationProjection.Suspect) -> String {
        let lines: [String] = suspect.testimony.filter { !$0.isEmpty }.map { appQuoted($0, locale: locale) }
        return appJoinedList([suspect.name, suspect.identity] + lines, locale: locale)
    }

    private func next() { flip(by: 1) }

    /// MP `_flipBy(±1)`: wraps both ways; blocked while the confirmation is open.
    private func flip(by step: Int) {
        let count = projection.suspects.count
        guard count > 1, !confirmOpen else { return }
        withAnimation(reduceMotion ? nil : .smooth) { current = ((current + step) % count + count) % count }
    }

    private func clueSheet(_ clue: PlayKitAccusationProjection.Clue) -> some View {
        // MP clue popup: 线索 heading, then image, name, text, 收起. G11: the one `CYSheet`, 收起 pinned at the bottom.
        let title = clue.name.isEmpty ? appLocalized("playkit.accusation.clue", locale: locale) : clue.name
        return CYSheet(verbatim: title, detents: [.half, .full]) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                CYSectionHeader("playkit.accusation.clue")
                if let image = clue.image {
                    PlayKitArtwork(source: image, approvedHosts: approvedHosts)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
                if !clue.text.isEmpty {
                    Text(verbatim: clue.text)
                        .cyText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, CYDS.Space.x4)
        } footer: {
            CYButton("playkit.accusation.collapse", variant: .secondary) { openClue = nil }
                .accessibilityIdentifier("playkit.accusation.clueClose")
        }
        .accessibilityIdentifier("playkit.accusation.cluePanel")
    }

    // MARK: Ending (reads the server verdict only)

    @ViewBuilder private var ending: some View {
        Section {
            VStack(spacing: 12) {
                Image(systemName: endingSymbol)
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(projection.outcome == .failed ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                    .symbolEffect(.bounce, value: reduceMotion ? nil : projection.outcome)
                    .symbolEffect(.pulse, isActive: projection.pending && !reduceMotion)
                    .accessibilityHidden(true)
                Text(endingLabel).font(.title2.bold()).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("playkit.accusation.verdict")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            ForEach(Array(projection.screen.enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let value):
                    Text(verbatim: value).fixedSize(horizontal: false, vertical: true)
                case .image(let url, let alt):
                    PlayKitArtwork(source: url, approvedHosts: approvedHosts)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(alt.isEmpty ? Text("playkit.accusation.endingImage") : Text(verbatim: alt))
                }
            }
        }
        .accessibilityIdentifier("playkit.accusation.ending")
    }

    private var endingSymbol: String {
        switch projection.outcome {
        case .solved, .early: return "checkmark.seal"
        case .failed: return "xmark.seal"
        default: return "hourglass"
        }
    }

    private var endingLabel: LocalizedStringKey {
        if projection.pending { return "playkit.accusation.pending" }
        switch projection.outcome {
        case .solved: return "playkit.accusation.solved"
        case .early: return "playkit.accusation.early"
        case .failed: return "playkit.accusation.failed"
        default: return "playkit.accusation.pending"
        }
    }

    // MARK: Bottom bar

    private var primaryAction: NativeGameSubmit? {
        if projection.showsEnding {
            guard !projection.pending, let close else { return nil }
            return NativeGameSubmit(title: Text("playkit.hangman.continue"), enabled: true,
                                    identifier: "playkit.accusation.continue", action: close)
        }
        guard let suspect else { return nil }
        let name = suspect.name.isEmpty ? "—" : suspect.name
        return NativeGameSubmit(title: Text(verbatim: appLocalized("playkit.accusation.accuse \(name)", locale: locale)),
                                enabled: enabled && projection.statementsComplete(picks), busy: busy, identifier: "playkit.accusation.accuse",
                                action: { unavailable = false; openClue = nil; confirmOpen = true })
    }
}
