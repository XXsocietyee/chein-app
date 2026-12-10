import SwiftUI

extension PlayKitScreen {
    // G-003: the flag-off path also draws with system controls (no CYChoiceRow / CYPillButton / glass).
    @ViewBuilder var trueFalseForm: some View {
        artwork(raw["imageUrl"].text)
        HStack(spacing: CYSpacing.sm) {
            legacyTrueFalseButton(id: "true", key: "playkit.trueFalse.true", systemImage: "checkmark")
            legacyTrueFalseButton(id: "false", key: "playkit.trueFalse.false", systemImage: "xmark")
        }
        .sensoryFeedback(.selection, trigger: selected)
        submitButton(
            "SUBMIT_TRUE_FALSE",
            payload: ["answer": .bool(selected.contains("true"))],
            valid: selected.contains("true") || selected.contains("false")
        )
        if projection.complete, let explanation = raw["explanation"].text, !explanation.isEmpty {
            GroupBox {
                Text(verbatim: explanation).frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            } label: {
                Text("playkit.trueFalse.explanation")
            }
            .accessibilityIdentifier("playkit.trueFalse.explanation")
        }
        attempts
    }

    @ViewBuilder private func legacyTrueFalseButton(id: String, key: String, systemImage: String) -> some View {
        let on = selected.contains(id)
        let button = Button {
            selected = [id]
            dirty = true
        } label: {
            Label(LocalizedStringKey(key), systemImage: systemImage)
        }
        .disabled(!enabled)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("playkit.trueFalse." + id)
        button.buttonStyle(.cy(on ? .primary : .secondary))
    }

    @ViewBuilder var imageGuessForm: some View {
        let revealPercent = max(0, min(100, raw["revealPercent"].integer ?? (projection.complete ? 100 : 35)))
        let revealLevel = raw["revealLevel"].integer ?? 0
        let totalClues = raw["totalClues"].integer ?? 0
        let blurRadius: CGFloat = projection.complete ? 0 : CGFloat(max(0, 100 - revealPercent)) * 0.16

        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            artwork(raw["imageUrl"].text)
                .blur(radius: blurRadius)
                .clipped()
                .accessibilityLabel(Text("playkit.imageGuess.artworkLabel"))
                .accessibilityIdentifier("playkit.imageGuess.artwork")

            ProgressView(value: Double(revealPercent), total: 100) {
                Text(verbatim: appLocalized("playkit.imageGuess.revealPct \(revealPercent)", locale: .current))
            }
            .accessibilityIdentifier("playkit.imageGuess.revealPct")
            if totalClues > 0 {
                Text("playkit.imageGuess.cluesCount \(revealLevel) \(totalClues)")
                    .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                    .accessibilityLabel(Text("playkit.imageGuess.cluesCount.a11y \(revealLevel) \(totalClues)"))
                    .accessibilityIdentifier("playkit.imageGuess.cluesCount")
            }
        }

        let clues = (raw["revealedClues"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        if !clues.isEmpty {
            GroupBox {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    ForEach(Array(clues.enumerated()), id: \.offset) { index, clue in
                        Text(verbatim: "\(index + 1). \(clue)").frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .accessibilityIdentifier("playkit.imageGuess.clues")
        }

        if totalClues > revealLevel && enabled {
            Button {
                prepare("SUBMIT_IMAGE_GUESS", ["action": .string("REVEAL_STEP")], {})
            } label: {
                Label("playkit.imageGuess.revealNext", systemImage: "eye")
            }
            .buttonStyle(.cy(.secondary))
            .sensoryFeedback(.selection, trigger: revealLevel)
            .accessibilityIdentifier("playkit.imageGuess.revealNext")
        }

        TextField("playkit.imageGuess.guessPlaceholder", text: textBinding(limit: 200))
            .textFieldStyle(.roundedBorder)
            .autocorrectionDisabled()
            .submitLabel(.send)
            .disabled(!enabled)
            .accessibilityIdentifier("playkit.imageGuess.input")

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        submitButton("SUBMIT_IMAGE_GUESS", payload: ["guess": .string(trimmed)], valid: !trimmed.isEmpty)

        if projection.complete, let answer = raw["answer"].text, !answer.isEmpty {
            LabeledContent("playkit.qa.revealedAnswer") {
                Text(verbatim: answer)
            }
            .accessibilityIdentifier("playkit.imageGuess.answer")
        }
        attempts
    }

    @ViewBuilder var jigsawForm: some View {
        PlayKitJigsawBoardView(
            segment: raw,
            approvedHosts: approvedArtworkHosts,
            enabled: enabled,
            onDirty: { dirty = true },
            requestReview: prepare
        )
        .id(runtimeIdentity)
    }

    @ViewBuilder var scratchCardForm: some View {
        let threshold = CYScratchProgressTracker.clampThreshold(raw["threshold"].double)
        CYScratchCard(
            coverLabel: raw["coverLabel"].text,
            threshold: threshold,
            enabled: enabled,
            revealed: projection.complete
        ) { progress in
            prepare("SUBMIT_SCRATCH_CARD", ["progress": .number(progress)], {})
        } content: {
            VStack(spacing: CYSpacing.md) {
                if let prize = raw["prizeText"].text, !prize.isEmpty {
                    Text(verbatim: prize)
                        .cyText(.sheetTitle)
                        .foregroundStyle(CYNight.lanternHot)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("playkit.scratchCard.prize")
                } else {
                    Text("playkit.scratch.revealedPlaceholder")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("playkit.scratchCard.placeholder")
                }
                if let url = raw["revealImageUrl"].text, !url.isEmpty {
                    artwork(url)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Ambient or standalone woodfish mini-game bridge (MP `ambient === 'woodfish'` / `playKit.woodfish`).
    @ViewBuilder var ambientWoodfishSection: some View {
        let woodfishNode = model.state?.playKit["woodfish"] ?? .null
        let isWoodfish = raw["ambient"].text?.lowercased() == "woodfish"
            || raw["mode"].text?.lowercased() == "woodfish"
            || raw["gameCode"].text?.lowercased() == "woodfish"
            || woodfishNode.object != nil
        if isWoodfish {
            let caption = woodfishNode["caption"].text ?? raw["caption"].text ?? CYPlayKitWoodfishView.defaultCaption
            let floatText = woodfishNode["floatingText"].text ?? raw["floatingText"].text ?? CYPlayKitWoodfishView.defaultFloatingText
            let target = woodfishNode["targetCount"].integer ?? raw["targetCount"].integer ?? 10
            CYPlayKitWoodfishView(caption: caption, floatingText: floatText, targetCount: max(1, target))
        }
    }

    /// Ambient or standalone collectible sticker book bridge (`ambient === 'stickerBook'` / `playKit.stickerBook`).
    @ViewBuilder var ambientStickerBookSection: some View {
        let stickerNode = model.state?.playKit["stickerBook"] ?? .null
        let isStickerBook = raw["ambient"].text?.lowercased() == "stickerbook"
            || raw["mode"].text?.lowercased() == "stickerbook"
            || raw["gameCode"].text?.lowercased() == "stickerbook"
            || stickerNode.object != nil
        if isStickerBook {
            let titleText = stickerNode["title"].text ?? raw["title"].text ?? PlayKitFallbackCopy.text("playkit.sticker.defaultTitle")
            let rawStickers = stickerNode["stickers"].array ?? raw["stickers"].array ?? []
            let parsed: [CYPlayKitStickerBookView.StickerItem] = rawStickers.enumerated().compactMap { idx, item in
                let label = item["title"].text ?? item["label"].text ?? item.text ?? ""
                guard !label.isEmpty else { return nil }
                let id = item["id"].text ?? "sticker-\(idx)"
                let symbol = item["symbol"].text ?? "sparkles"
                let sub = item["subtitle"].text ?? ""
                return CYPlayKitStickerBookView.StickerItem(id: id, title: label, symbol: symbol, subtitle: sub)
            }
            CYPlayKitStickerBookView(
                title: titleText,
                stickers: parsed.isEmpty ? CYPlayKitStickerBookView.defaultStickers : parsed
            ) { _ in
                dirty = true
            }
        }
    }

    /// Interactive OLED-dark 3x3 Bingo grid wired to `PlayKitBingoBoard` cells and line reward.
    @ViewBuilder var interactiveBingoForm: some View {
        let board = PlayKitBingoBoard(raw)
        let customCells = (0..<9).map { board.title(at: $0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let hasCustom = customCells.contains { !$0.isEmpty }
        let titleText = projection.title.isEmpty ? PlayKitFallbackCopy.text("playkit.bingo.defaultTitle") : projection.title
        let reward = (raw["lineReward"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let lineReward = reward.isEmpty ? PlayKitFallbackCopy.text("playkit.bingo.defaultLineReward") : reward
        if hasCustom {
            CYPlayKitBingoView(
                title: titleText,
                cells: customCells.enumerated().map { $1.isEmpty ? PlayKitFallbackCopy.text("playkit.bingo.cellDefault \($0 + 1)") : $1 },
                lineReward: lineReward
            ) { _ in
                dirty = true
            }
        } else {
            CYPlayKitBingoView(
                title: titleText,
                lineReward: lineReward
            ) { _ in
                dirty = true
            }
        }
    }

    /// High-contrast OLED-dark silent ordering display card for café/bar gameplay.
    @ViewBuilder var interactiveSilentOrderForm: some View {
        let eyebrow = raw["eyebrow"].text ?? PlayKitFallbackCopy.text("playkit.silent.eyebrow")
        let orderTitle = raw["orderTitle"].text ?? (projection.title.isEmpty ? PlayKitFallbackCopy.text("playkit.silent.defaultOrder") : projection.title)
        let detail = raw["rule"].text ?? raw["orderDetail"].text ?? PlayKitFallbackCopy.text("playkit.silent.defaultDetail")
        let presets = (raw["presetOrders"].array ?? raw["presets"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        if presets.isEmpty {
            CYPlayKitSilentOrderView(
                eyebrow: eyebrow,
                orderTitle: orderTitle,
                orderDetail: detail
            ) { _ in
                dirty = true
            }
        } else {
            CYPlayKitSilentOrderView(
                eyebrow: eyebrow,
                orderTitle: orderTitle,
                orderDetail: detail,
                presetOrders: presets
            ) { _ in
                dirty = true
            }
        }
    }

    /// OLED-dark sensory blind-taste note picker wired to `SUBMIT_BLIND_TASTE`.
    @ViewBuilder var interactiveBlindTasteForm: some View {
        let eyebrow = raw["eyebrow"].text ?? PlayKitFallbackCopy.text("playkit.blind.defaultEyebrow")
        let titleText = projection.title.isEmpty ? PlayKitFallbackCopy.text("playkit.blind.defaultTitle") : projection.title
        let optionLabels = projection.options.map(\.label).filter { !$0.isEmpty }
        let rawNotes = (raw["notes"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        let notes = !rawNotes.isEmpty ? rawNotes : optionLabels
        let mystery = raw["mysteryAnswer"].text ?? raw["answer"].text ?? PlayKitFallbackCopy.text("playkit.blind.defaultMystery")
        let options = projection.options
        let handleComplete: (String) -> Void = { summary in
            dirty = true
            // U+3001 is the separator CYPlayKitBlindTasteView joins the picked notes with (data, not copy).
            let firstChoice = summary.split(separator: "\u{3001}").first.map(String.init) ?? summary
            let matchedKey = options.first(where: { $0.label == firstChoice || $0.id == firstChoice })?.id ?? firstChoice
            guard enabled else { return }
            prepare("SUBMIT_BLIND_TASTE", ["key": .string(matchedKey)])
        }
        if notes.isEmpty {
            CYPlayKitBlindTasteView(
                eyebrow: eyebrow,
                title: titleText,
                mysteryAnswer: mystery,
                onComplete: handleComplete
            )
        } else {
            CYPlayKitBlindTasteView(
                eyebrow: eyebrow,
                title: titleText,
                notes: notes,
                mysteryAnswer: mystery,
                onComplete: handleComplete
            )
        }
    }

    /// OLED-dark ambient audio / vinyl mood card for music corner stations.
    @ViewBuilder var interactiveMusicCornerForm: some View {
        let eyebrow = raw["eyebrow"].text ?? PlayKitFallbackCopy.text("playkit.music.eyebrow")
        let track = raw["trackName"].text ?? raw["trackTitle"].text ?? (projection.title.isEmpty ? PlayKitFallbackCopy.text("playkit.music.defaultStation") : projection.title)
        let artist = raw["artist"].text ?? raw["artistLine"].text ?? PlayKitFallbackCopy.text("playkit.music.defaultArtist")
        let lyric = raw["lyricPrompt"].text ?? raw["prompt"].text ?? PlayKitFallbackCopy.text("playkit.music.defaultLyric")
        let duration = raw["durationSeconds"].integer ?? 168
        CYPlayKitMusicCornerView(
            eyebrow: eyebrow,
            trackTitle: track,
            artistLine: artist,
            lyricPrompt: lyric,
            durationSeconds: max(15, duration)
        ) { _ in
            dirty = true
        }
    }

    /// OLED-dark Liquid Glass fortune shaker mini-game wired to `SUBMIT_BALL_SHAKE`.
    @ViewBuilder var interactiveBallShakeForm: some View {
        let titleText = projection.title.isEmpty ? PlayKitFallbackCopy.text("playkit.v11.ballShake.title") : projection.title
        let subtitle = raw["subtitle"].text ?? raw["prompt"].text ?? PlayKitFallbackCopy.text("playkit.v11.ballShake.subtitle")
        let fortunes = (raw["fortunes"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        let goal = max(1, raw["goal"].integer ?? raw["targetShakes"].integer ?? 3)
        let handleComplete: (String) -> Void = { _ in
            dirty = true
            guard enabled else { return }
            prepare("SUBMIT_BALL_SHAKE", ["hits": .int(goal)])
        }
        if fortunes.isEmpty {
            CYPlayKitBallShakeView(
                title: titleText,
                subtitle: subtitle,
                targetShakes: goal,
                onComplete: handleComplete
            )
        } else {
            CYPlayKitBallShakeView(
                title: titleText,
                subtitle: subtitle,
                fortunes: fortunes,
                targetShakes: goal,
                onComplete: handleComplete
            )
        }
    }

    /// OLED-dark zen press-and-hold quiet progress ring mini-game wired to `SUBMIT_QUIET_HOLD`.
    @ViewBuilder var interactiveQuietHoldForm: some View {
        let titleText = projection.title.isEmpty ? PlayKitFallbackCopy.text("playkit.v11.quietHold.title") : projection.title
        let subtitle = raw["subtitle"].text ?? raw["prompt"].text ?? PlayKitFallbackCopy.text("playkit.v11.quietHold.subtitle")
        let rawSeconds = raw["seconds"].double ?? 0
        let duration = rawSeconds > 0 ? rawSeconds : 8
        CYPlayKitQuietHoldView(
            title: titleText,
            subtitle: subtitle,
            durationSeconds: duration
        ) { _ in
            dirty = true
            guard enabled else { return }
            prepare("SUBMIT_QUIET_HOLD", ["heldSeconds": .number(max(3, duration))])
        }
    }

    /// OLED-dark 3-state reflex test mini-game wired to `SUBMIT_REACTION`.
    @ViewBuilder var interactiveReactionForm: some View {
        let titleText = projection.title.isEmpty ? PlayKitFallbackCopy.text("playkit.reaction.kicker") : projection.title
        let rounds = max(1, raw["rounds"].integer ?? raw["totalRounds"].integer ?? 3)
        CYPlayKitReactionView(
            title: titleText,
            totalRounds: rounds
        ) { result in
            dirty = true
            guard enabled else { return }
            let digits = result.filter(\.isNumber)
            let bestMs = max(1, Int(digits) ?? 250)
            prepare("SUBMIT_REACTION", ["times": .array([.int(bestMs)])])
        }
    }

    /// Tactile 3D coin flip form wired to `FLIP_COIN` action and server-authoritative side.
    @ViewBuilder var tactileCoinFlipForm: some View {
        let side = (raw["side"].text ?? "").uppercased()
        // Server side tokens (data): 正面 heads, 反面 tails.
        let key = ["HEADS", "H", "\u{6B63}\u{9762}"].contains(side) ? "heads" : ["TAILS", "T", "\u{53CD}\u{9762}"].contains(side) ? "tails" : ""
        CYPlayKitCoinFlipView(
            eyebrow: raw["eyebrow"].text ?? PlayKitFallbackCopy.text("playkit.coin.kicker"),
            headsLabel: raw["heads"]["label"].text ?? PlayKitFallbackCopy.text("playkit.coin.heads"),
            headsAction: raw["heads"]["action"].text ?? "",
            tailsLabel: raw["tails"]["label"].text ?? PlayKitFallbackCopy.text("playkit.coin.tails"),
            tailsAction: raw["tails"]["action"].text ?? "",
            settledSide: key,
            enabled: enabled
        ) {
            prepare("FLIP_COIN")
        }
    }

    /// Tactile 3D dice roll form wired to `ROLL_DICE` action, history pills, and target-check feedback.
    @ViewBuilder var tactileDiceRollForm: some View {
        let values = (raw["pips"].array ?? []).compactMap(\.integer)
        let isD20 = raw["mode"].text?.lowercased() == "d20"
        let faces = (raw["faces"].array ?? []).compactMap(\.text)
        let targetDC = raw["dc"].integer ?? raw["target"].integer
        let passed: Bool? = projection.complete ? raw["success"].bool : nil
        CYPlayKitDiceRollView(
            eyebrow: raw["eyebrow"].text ?? (isD20 ? PlayKitFallbackCopy.text("playkit.dice.d20Kicker") : PlayKitFallbackCopy.text("playkit.dice.kicker")),
            values: values,
            isD20: isD20,
            targetDC: targetDC,
            passed: passed,
            faces: faces,
            actionText: raw["action"].text,
            keptValue: raw["kept"].integer,
            enabled: enabled
        ) {
            prepare("ROLL_DICE")
        }
    }
}

@MainActor private struct PlayKitJigsawBoardView: View {
    let segment: PlayWireValue
    let approvedHosts: Set<String>
    let enabled: Bool
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest

    @State private var order: [Int] = []
    @State private var pickedIndex: Int? = nil

    private var rows: Int { max(2, min(4, segment["rows"].integer ?? 2)) }
    private var cols: Int { max(2, min(4, segment["cols"].integer ?? 2)) }
    private var total: Int { rows * cols }
    private var serverOrder: [Int] {
        let raw = (segment["order"].array ?? []).compactMap(\.integer)
        if raw.count == total && Set(raw) == Set(0..<total) { return raw }
        return Array(0..<total)
    }
    private var isValidOrder: Bool {
        order.count == total && Set(order) == Set(0..<total)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text("playkit.jigsaw.instructions").cyText(.bodyCompact).foregroundStyle(.secondary)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: CYSpacing.xs), count: cols),
                spacing: CYSpacing.xs
            ) {
                ForEach(Array(order.enumerated()), id: \.offset) { position, piece in
                    let isSelected = pickedIndex == position
                    Button {
                        tapTile(at: position)
                    } label: {
                        ZStack(alignment: .topLeading) {
                            tileArtwork(piece: piece)
                            Text(verbatim: "#\(piece + 1)")
                                .cyText(.caption).monospacedDigit()
                                .padding(.horizontal, CYSpacing.xs)
                                .padding(.vertical, 2)
                                .cyGlass(in: Capsule())
                                .foregroundStyle(CYColor.textPrimary)
                                .padding(CYSpacing.xs)
                        }
                        .frame(maxWidth: .infinity, minHeight: 72)
                        .background(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).fill(CYNight.glassFill))
                        .overlay(
                            RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                                .strokeBorder(isSelected ? CYNight.lantern : CYNight.glassEdgeTop, lineWidth: isSelected ? 2 : 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!enabled)
                    .accessibilityLabel(Text("playkit.jigsaw.tileLabel \(piece + 1) \(position + 1)"))
                    .accessibilityIdentifier("playkit.jigsaw.tile.\(position)")
                }
            }
            .accessibilityIdentifier("playkit.jigsaw.grid")

            if let moves = segment["moves"].integer, moves > 0 {
                LabeledContent("playkit.attempts") { Text(verbatim: String(moves)) }
            }

            CYPillButton("playkit.jigsaw.submit") {
                requestReview("SUBMIT_JIGSAW", ["order": .array(order.map(PlayWireValue.int))], {})
            }
            .disabled(!enabled || !isValidOrder)
            .accessibilityIdentifier("playkit.submit.jigsaw")
        }
        .onAppear {
            if order.isEmpty { order = serverOrder }
        }
        .onChange(of: serverOrder) { _, incoming in
            order = incoming
            pickedIndex = nil
        }
        .onChange(of: segment["solved"].bool == true) { wasSolved, nowSolved in
            if !wasSolved && nowSolved {
                UIKitHapticsDriver.ensureInstalled()
                HapticsService.shared.play(.jigsawSolved)
            }
        }
    }

    @ViewBuilder private func tileArtwork(piece: Int) -> some View {
        if let url = segment["imageUrl"].text, !url.isEmpty {
            let srcRow = piece / cols
            let srcCol = piece % cols
            GeometryReader { proxy in
                let fullW = proxy.size.width * CGFloat(cols)
                let fullH = proxy.size.height * CGFloat(rows)
                PlayKitArtwork(source: url, approvedHosts: approvedHosts)
                    .frame(width: fullW, height: fullH)
                    .offset(x: -CGFloat(srcCol) * proxy.size.width, y: -CGFloat(srcRow) * proxy.size.height)
            }
            .clipped()
        } else {
            Color.clear
        }
    }

    private func tapTile(at index: Int) {
        guard enabled, order.indices.contains(index) else { return }
        UIKitHapticsDriver.ensureInstalled()
        if let first = pickedIndex, first != index, order.indices.contains(first) {
            order.swapAt(first, index)
            pickedIndex = nil
            onDirty()
            HapticsService.shared.play(.jigsawSwap)
        } else {
            pickedIndex = pickedIndex == index ? nil : index
            HapticsService.shared.play(.selection)
        }
    }
}

// MARK: - Tactile Interactive Mini-Games (Woodfish / Coin Flip / Dice Roll)

private struct CYWoodfishParticle: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let driftX: CGFloat
    var risen = false
}

/// Electronic woodfish mini-game (`cy-playkit-woodfish`): tap-to-merit stage with animated mallet,
/// floating "+1" / custom text particles, counter progress bar, and crisp haptic feedback.
@MainActor struct CYPlayKitWoodfishView: View {
    nonisolated static var defaultCaption: String { PlayKitFallbackCopy.text("playkit.woodfish.defaultCaption") }
    nonisolated static var defaultFloatingText: String { PlayKitFallbackCopy.text("playkit.woodfish.defaultFloatingText") }

    var caption: String = defaultCaption
    var floatingText: String = defaultFloatingText
    var targetCount: Int = 10
    var externalCount: Int? = nil
    var onKnock: ((Int) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var localCount = 0
    @State private var knocking = false
    @State private var particles: [CYWoodfishParticle] = []
    @State private var knockTick = 0
    @State private var milestoneTick = 0

    private var displayedCount: Int { externalCount ?? localCount }

    private var cycleGoal: Int { max(1, targetCount) }

    private var cycleProgress: Int {
        guard displayedCount > 0 else { return 0 }
        let rem = displayedCount % cycleGoal
        return rem == 0 ? cycleGoal : rem
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x4) {
                woodfishStage
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text(verbatim: "×\(displayedCount)")
                        .cyText(.dataXL, monospacedDigit: true)
                        .foregroundStyle(CYNight.lantern)
                        .cyNumericRoll(Double(displayedCount))
                        .accessibilityIdentifier("playkit.woodfish.count")
                    Text(verbatim: caption)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("playkit.woodfish.ambientNote")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack {
                    Text("playkit.woodfish.progressLabel")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                    Spacer(minLength: 0)
                    Text(verbatim: "\(cycleProgress) / \(cycleGoal)")
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYNight.lantern)
                        .cyNumericRoll(Double(cycleProgress))
                }
                ProgressView(value: Double(cycleProgress), total: Double(cycleGoal))
                    .tint(CYNight.lantern)
                    .cyMotion(.smooth, value: cycleProgress)
                    .accessibilityIdentifier("playkit.woodfish.progress")
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYNight.lantern.opacity(0.28), lineWidth: 1)
        )
        .cyHaptic(.impactLight, trigger: knockTick)
        .cyHaptic(.success, trigger: milestoneTick)
        .accessibilityIdentifier("playkit.woodfish.root")
    }

    private var woodfishStage: some View {
        Button(action: performKnock) {
            ZStack {
                // Woodfish body (elliptical shell)
                Ellipse()
                    .fill(CYDS.Tone.text.opacity(0.92))
                    .overlay(
                        Ellipse()
                            .strokeBorder(CYDS.Tone.bg, lineWidth: 3)
                    )
                    .frame(width: 84, height: 72)
                    .scaleEffect(knocking && !reduceMotion ? 0.94 : 1.0)
                    .offset(x: -18, y: 12)

                // Woodfish mouth slit
                Capsule()
                    .fill(CYDS.Tone.bg)
                    .frame(width: 44, height: 6)
                    .offset(x: -18, y: 24)

                // Mallet rotating around left anchor (-36° resting → -8° knock)
                Capsule()
                    .fill(CYDS.Tone.bg)
                    .frame(width: 52, height: 7)
                    .rotationEffect(.degrees(knocking ? -8 : -36), anchor: .leading)
                    .offset(x: 24, y: 4)

                // Red knock accent dot
                Circle()
                    .fill(CYDS.Tone.danger)
                    .frame(width: 10, height: 10)
                    .offset(x: 52, y: -38)

                // Floating "+1" / custom text particles
                ForEach(particles) { particle in
                    Text(verbatim: particle.text)
                        .cyText(.label)
                        .foregroundStyle(CYNight.lantern)
                        .rotationEffect(.degrees(4))
                        .offset(
                            x: particle.driftX,
                            y: particle.risen ? -44 : -14
                        )
                        .opacity(particle.risen ? 0 : 1)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: 144, height: 104)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("playkit.woodfish.knockA11y \(displayedCount)"))
        .accessibilityIdentifier("playkit.woodfish.stage")
    }

    private func performKnock() {
        let nextCount = displayedCount + 1
        if externalCount == nil {
            localCount = nextCount
        }
        knockTick += 1
        if nextCount % cycleGoal == 0 {
            milestoneTick += 1
        }
        onKnock?(nextCount)

        let drifts: [CGFloat] = [-16, -6, 6, 16]
        let particle = CYWoodfishParticle(
            text: floatingText,
            driftX: drifts[nextCount % drifts.count],
            risen: false
        )
        particles.append(particle)
        if particles.count > 6 {
            particles.removeFirst(particles.count - 6)
        }

        if reduceMotion {
            knocking = true
        } else {
            withAnimation(CYMotion.snappy) { knocking = true }
            withAnimation(CYMotion.celebrate) {
                if let idx = particles.firstIndex(where: { $0.id == particle.id }) {
                    particles[idx].risen = true
                }
            }
        }

        let particleID = particle.id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            if reduceMotion {
                knocking = false
            } else {
                withAnimation(CYMotion.snappy) { knocking = false }
            }
            try? await Task.sleep(for: .milliseconds(500))
            particles.removeAll { $0.id == particleID }
        }
    }
}

/// Tactile 3D metallic coin flip (`cy-playkit-coinflip`): horizontal-axis `rotation3DEffect`,
/// burst landing ring, heads/tails outcome card, shake-to-flip, and haptic landing.
@MainActor struct CYPlayKitCoinFlipView: View {
    var eyebrow: String = PlayKitFallbackCopy.text("playkit.coin.kicker")
    var headsLabel: String = PlayKitFallbackCopy.text("playkit.coin.heads")
    var headsAction: String = ""
    var tailsLabel: String = PlayKitFallbackCopy.text("playkit.coin.tails")
    var tailsAction: String = ""
    var settledSide: String = ""
    var enabled: Bool = true
    var onFlip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var flipDegrees: Double = 0
    @State private var isSpinning = false
    @State private var burstActive = false
    @State private var launchTick = 0
    @State private var landTick = 0

    private var showsHeadsFace: Bool {
        let mod = ((flipDegrees.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        return mod <= 90 || mod >= 270
    }

    private var outcomeTitle: String {
        if isSpinning { return appLocalized("playkit.coin.waiting", locale: locale) }
        if settledSide == "heads" { return headsLabel }
        if settledSide == "tails" { return tailsLabel }
        return appLocalized("playkit.coin.idle", locale: locale)
    }

    private var outcomeDetail: String {
        if isSpinning { return "" }
        if settledSide == "heads" { return headsAction }
        if settledSide == "tails" { return tailsAction }
        return ""
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            Text(verbatim: eyebrow)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity)

            coinStage

            VStack(spacing: CYDS.Space.x2) {
                Text(verbatim: outcomeTitle)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("playkit.coin.result")
                if !outcomeDetail.isEmpty {
                    Text(verbatim: outcomeDetail)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(settledSide.isEmpty ? CYDS.Tone.hairline : CYDS.Tone.accent.opacity(0.45), lineWidth: 1)
            )

            HStack(spacing: CYDS.Space.x2) {
                sidePreviewCard(title: headsLabel, detail: headsAction, highlighted: settledSide == "heads")
                sidePreviewCard(title: tailsLabel, detail: tailsAction, highlighted: settledSide == "tails")
            }

            CYButton("playkit.coin.flip", variant: .primary) {
                triggerFlip()
            }
            .disabled(!enabled || isSpinning)
            .accessibilityIdentifier("playkit.coin.flip")

            if enabled {
                Label("playkit.coin.shakeHint", systemImage: "iphone.gen3.radiowaves.left.and.right")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .cyOnShake(enabled: enabled && !isSpinning) {
            triggerFlip()
        }
        .cyHaptic(.impactLight, trigger: launchTick)
        .cyHaptic(.impactMedium, trigger: landTick)
        .onChange(of: settledSide, initial: true) { _, next in
            settleCoin(to: next)
        }
    }

    private var coinStage: some View {
        Button(action: triggerFlip) {
            ZStack {
                if burstActive && !reduceMotion {
                    Circle()
                        .strokeBorder(CYDS.Tone.text.opacity(0.45), lineWidth: 2)
                        .frame(width: 176, height: 176)
                        .scaleEffect(burstActive ? 1.24 : 1.0)
                        .opacity(burstActive ? 0 : 0.6)
                }

                metallicCoinGraphic(heads: showsHeadsFace)
                    .frame(width: 168, height: 168)
                    .rotation3DEffect(
                        .degrees(showsHeadsFace ? 0 : 180),
                        axis: (x: 1, y: 0, z: 0)
                    )
                    .rotation3DEffect(
                        .degrees(flipDegrees),
                        axis: (x: 1, y: 0, z: 0),
                        perspective: 0.45
                    )
            }
            .frame(maxWidth: .infinity)
            .frame(height: 204)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled || isSpinning)
        .accessibilityLabel(Text(verbatim: outcomeTitle))
        .accessibilityIdentifier("playkit.coin.face")
    }

    private func metallicCoinGraphic(heads: Bool) -> some View {
        ZStack {
            Circle()
                .fill(
                    AngularGradient(
                        colors: [
                            CYDS.Tone.text2,
                            CYDS.Tone.text,
                            CYDS.Tone.text3,
                            CYDS.Tone.text.opacity(0.85),
                            CYDS.Tone.text2,
                            CYDS.Tone.text,
                            CYDS.Tone.text3,
                            CYDS.Tone.text2
                        ],
                        center: .center
                    )
                )
            Circle()
                .fill(
                    RadialGradient(
                        colors: [CYDS.Tone.text.opacity(0.65), Color.clear],
                        center: .topLeading,
                        startRadius: 4,
                        endRadius: 96
                    )
                )
            Circle()
                .strokeBorder(CYDS.Tone.bg.opacity(0.35), lineWidth: 4)
            Circle()
                .inset(by: 10)
                .strokeBorder(CYDS.Tone.bg.opacity(0.28), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            Circle()
                .inset(by: 20)
                .strokeBorder(CYDS.Tone.text.opacity(0.45), lineWidth: 1)

            if heads {
                VStack(spacing: CYDS.Space.x1) {
                    Text(verbatim: headsLabel)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.bg.opacity(0.72))
                    Text("playkit.coin.headsMark")
                        .cyText(.display)
                        .foregroundStyle(CYDS.Tone.bg.opacity(0.82))
                }
            } else {
                VStack(spacing: CYDS.Space.x1) {
                    Image(systemName: "qrcode")
                        .cyText(.display)
                        .foregroundStyle(CYDS.Tone.bg.opacity(0.75))
                        .accessibilityHidden(true)
                    Text(verbatim: tailsLabel)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.bg.opacity(0.72))
                }
            }
        }
    }

    private func sidePreviewCard(title: String, detail: String, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: title)
                .cyText(.cardTitle)
                .foregroundStyle(highlighted ? CYDS.Tone.text : CYDS.Tone.text2)
            if !detail.isEmpty {
                Text(verbatim: detail)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x3)
        .background(highlighted ? CYDS.Tone.raised : CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .strokeBorder(highlighted ? CYDS.Tone.accent : CYDS.Tone.hairline, lineWidth: highlighted ? 1.5 : CYDS.Size.hairline)
        )
    }

    private func triggerFlip() {
        guard enabled, !isSpinning else { return }
        launchTick += 1
        if !reduceMotion {
            isSpinning = true
            withAnimation(CYMotion.celebrate) {
                flipDegrees += 720
            }
        }
        onFlip()
        if !reduceMotion {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(550))
                isSpinning = false
            }
        }
    }

    private func settleCoin(to side: String) {
        guard !side.isEmpty else { return }
        let baseTurns = floor(flipDegrees / 360) * 360
        let target = baseTurns + (reduceMotion ? 0 : 720) + (side == "tails" ? 180 : 0)
        if reduceMotion {
            flipDegrees = side == "tails" ? 180 : 0
            isSpinning = false
        } else {
            withAnimation(CYMotion.celebrate) {
                flipDegrees = target
            }
            isSpinning = false
            burstActive = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                burstActive = false
            }
        }
        landTick += 1
    }
}

/// Tactile 3D tumbling pip die (`cy-playkit-diceroll`): 1...6 pip grid with 3D tumble animation,
/// roll history pills, and target-check feedback.
@MainActor struct CYPlayKitDiceRollView: View {
    var eyebrow: String = PlayKitFallbackCopy.text("playkit.dice.kicker")
    var values: [Int]
    var isD20: Bool = false
    var targetDC: Int? = nil
    var passed: Bool? = nil
    var faces: [String] = []
    var actionText: String? = nil
    var keptValue: Int? = nil
    var enabled: Bool = true
    var onRoll: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tumbleDegrees: Double = 0
    @State private var hopOffset: CGFloat = 0
    @State private var isRolling = false
    @State private var history: [[Int]] = []
    @State private var rollTick = 0
    @State private var landTick = 0

    private var total: Int {
        values.reduce(0, +)
    }

    private var matchedFaceTask: String? {
        guard !isD20, values.count == 1, let pip = values.first, faces.indices.contains(pip - 1) else { return nil }
        let task = faces[pip - 1].trimmingCharacters(in: .whitespacesAndNewlines)
        return task.isEmpty ? nil : task
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            if !isD20 {
                Text(verbatim: eyebrow)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(maxWidth: .infinity)
            }

            diceStage

            if !values.isEmpty {
                outcomeSummaryCard
            }

            if let targetDC {
                targetCheckCard(dc: targetDC)
            }

            if let keptValue {
                LabeledContent("playkit.dice.kept") {
                    Text(verbatim: String(keptValue))
                        .cyText(.numericBody, monospacedDigit: true)
                }
            }

            if !history.isEmpty {
                historyPillsRow
            }

            CYButton("playkit.dice.roll", variant: .primary) {
                triggerRoll()
            }
            .disabled(!enabled || isRolling)
            .accessibilityIdentifier("playkit.dice.roll")

            if enabled {
                Label("playkit.coin.shakeHint", systemImage: "iphone.gen3.radiowaves.left.and.right")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .cyOnShake(enabled: enabled && !isRolling) {
            triggerRoll()
        }
        .cyHaptic(.impactLight, trigger: rollTick)
        .cyHaptic(.impactMedium, trigger: landTick)
        .onChange(of: values, initial: true) { old, next in
            guard !next.isEmpty else { return }
            if old != next {
                animateLanding(for: next)
            } else if history.isEmpty {
                history.append(next)
            }
        }
    }

    private var diceStage: some View {
        Button(action: triggerRoll) {
            VStack(spacing: CYDS.Space.x2) {
                if values.isEmpty {
                    ContentUnavailableView("playkit.dice.waiting", systemImage: "dice")
                        .accessibilityIdentifier("playkit.dice.waiting")
                } else {
                    HStack(spacing: CYDS.Space.x5) {
                        ForEach(Array(values.enumerated()), id: \.offset) { index, pip in
                            VStack(spacing: CYDS.Space.x2) {
                                dieFaceView(value: pip)
                                    .rotation3DEffect(
                                        .degrees(tumbleDegrees + Double(index) * 35),
                                        axis: (x: 1, y: 0.65, z: 0.25),
                                        perspective: 0.5
                                    )
                                    .offset(y: hopOffset)
                                Ellipse()
                                    .fill(CYDS.Tone.text3.opacity(0.35))
                                    .frame(width: 58, height: 10)
                                    .scaleEffect(isRolling && !reduceMotion ? 0.72 : 1.0)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x4)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 136)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled || isRolling)
        .accessibilityIdentifier("playkit.dice.face")
    }

    @ViewBuilder
    private func dieFaceView(value: Int) -> some View {
        if !isD20 && (1...6).contains(value) {
            CYDicePipGrid(value: value)
                .frame(width: 76, height: 76)
                .padding(CYDS.Space.x2)
                .background(CYDS.Tone.text, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
                )
                .accessibilityLabel(Text(verbatim: String(value)))
        } else {
            Text(verbatim: String(value))
                .cyText(.dataXL, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: 84, height: 84)
                .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
    }

    private var outcomeSummaryCard: some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: String(total))
                .cyText(.display, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .cyNumericRoll(Double(total))
                .accessibilityLabel(Text("playkit.dice.total"))
                .accessibilityValue(Text(verbatim: String(total)))
                .accessibilityIdentifier("playkit.dice.total")

            if values.count > 1 {
                Text("playkit.dice.sumLine \(values.map(String.init).joined(separator: " + "))")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if let task = matchedFaceTask {
                Text(verbatim: task)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .padding(.top, CYDS.Space.x1)
            } else if let actionText, !actionText.isEmpty {
                Text(verbatim: actionText)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private func targetCheckCard(dc: Int) -> some View {
        let resolvedPass: Bool? = passed ?? (values.isEmpty ? nil : total >= dc)
        let toneColor: Color = {
            guard let resolvedPass else { return CYDS.Tone.text2 }
            return resolvedPass ? CYDS.Tone.success : CYDS.Tone.danger
        }()
        return HStack(spacing: CYDS.Space.x3) {
            Image(systemName: resolvedPass == true ? "checkmark.seal.fill" : resolvedPass == false ? "xmark.seal.fill" : "target")
                .cyText(.sectionTitle)
                .foregroundStyle(toneColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("playkit.dice.targetDC \(dc)")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text)
                if let resolvedPass {
                    Text(resolvedPass ? "playkit.result.passed" : "playkit.result.notPassed")
                        .cyText(.caption)
                        .foregroundStyle(toneColor)
                }
            }
            Spacer(minLength: 0)
            if !values.isEmpty {
                Text(verbatim: "\(total) / \(dc)")
                    .cyText(.numericBody, monospacedDigit: true)
                    .foregroundStyle(toneColor)
            }
        }
        .padding(CYDS.Space.x3)
        .background(toneColor.opacity(0.14), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityIdentifier("playkit.dice.targetCheck")
    }

    private var historyPillsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(Array(history.enumerated()), id: \.offset) { index, roll in
                    let label = roll.count > 1 ? roll.map(String.init).joined(separator: "+") : "\(roll.first ?? 0)"
                    Text(verbatim: "#\(index + 1) · \(label)")
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                }
            }
        }
        .accessibilityIdentifier("playkit.dice.history")
    }

    private func triggerRoll() {
        guard enabled, !isRolling else { return }
        rollTick += 1
        if !reduceMotion {
            isRolling = true
            withAnimation(CYMotion.snappy) {
                hopOffset = -20
                tumbleDegrees += 360
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(220))
                withAnimation(CYMotion.celebrate) {
                    hopOffset = 0
                    tumbleDegrees += 360
                }
                try? await Task.sleep(for: .milliseconds(260))
                isRolling = false
            }
        }
        onRoll()
    }

    private func animateLanding(for next: [Int]) {
        history.append(next)
        if history.count > 6 {
            history.removeFirst(history.count - 6)
        }
        if !reduceMotion {
            withAnimation(CYMotion.celebrate) {
                tumbleDegrees += 360
                hopOffset = 0
            }
        }
        isRolling = false
        landTick += 1
    }
}

/// 3×3 tactile pip grid for standard 1...6 dice faces.
private struct CYDicePipGrid: View {
    let value: Int

    private var activeSlots: Set<Int> {
        switch value {
        case 1: return [4]
        case 2: return [2, 6]
        case 3: return [2, 4, 6]
        case 4: return [0, 2, 6, 8]
        case 5: return [0, 2, 4, 6, 8]
        case 6: return [0, 2, 3, 5, 6, 8]
        default: return [4]
        }
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x1) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: CYDS.Space.x1) {
                    ForEach(0..<3, id: \.self) { col in
                        let idx = row * 3 + col
                        Circle()
                            .fill(activeSlots.contains(idx) ? CYDS.Tone.bg : Color.clear)
                            .frame(width: 12, height: 12)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }
}
