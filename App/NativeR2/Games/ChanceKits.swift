import SwiftUI

// Native r2 games-b, Template 5: Chance (one big symbol plus one button).
// Apple reference: Clock > Timer (one large value, one prominent button) and SF Symbols effects.
// The server decides every outcome (FLIP_COIN, ROLL_DICE, DRAW, SUBMIT_PREDICT, check roll / reroll / settle);
// the symbol only plays out the server's answer. Shake to trigger stays `cyOnShake` (no permission).

/// Big symbol size that follows Dynamic Type (no fixed point size).
private struct ChanceSymbolSize {
    static let base: CGFloat = 96
}

// MARK: - coinflip

@MainActor struct ChanceCoinFlipKit: View {
    let context: GamesBKitContext
    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize: CGFloat = ChanceSymbolSize.base
    @State private var flips = 0
    /// MP `SPIN_MS` 2200: once the server's face arrives the coin spins (翻着…) before the face settles.
    @State private var spinning = false
    /// MP `burstKey`: confetti when the face settles.
    @State private var burst: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var raw: PlayWireValue { context.segment }
    private var faceKey: String {
        let side = (raw["side"].text ?? "").uppercased()
        if ["HEADS", "H", "正面"].contains(side) { return "heads" }
        if ["TAILS", "T", "反面"].contains(side) { return "tails" }
        return ""
    }
    private static func symbol(_ face: String) -> String {
        switch face {
        case "heads": return "sun.max.circle.fill"
        case "tails": return "moon.circle.fill"
        default: return "circle.dashed"
        }
    }
    var body: some View {
        let key = spinning ? "" : faceKey
        Section {
            VStack(spacing: 12) {
                Image(systemName: Self.symbol(key))
                    .resizable().scaledToFit().frame(width: symbolSize, height: symbolSize)
                    .foregroundStyle(.tint)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.pulse, isActive: context.busy || spinning)
                    .accessibilityHidden(true)
                if key.isEmpty {
                    // MP `cf__big`: 正面还是反面？ until the face arrives, 翻着… while the coin spins.
                    Text(spinning ? "playkit.coin.waiting" : "playkit.coin.idle").font(.body).foregroundStyle(.secondary)
                } else {
                    faceLabel(key).font(.title.bold())
                        .accessibilityIdentifier("playkit.coin.result")
                    if let action = raw[key]["action"].text, !action.isEmpty {
                        Text(verbatim: action).font(.body).multilineTextAlignment(.center)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
            // MP: no button on this screen — tap anywhere (or shake) to flip (`aria-label` 摇一摇手机，或点屏幕抛一次).
            .overlay {
                if let burst {
                    CYBurst(style: .confetti).id(burst).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { flip() }
            .accessibilityElement(children: .combine)
            .accessibilityHint(context.enabled ? Text("playkit.coin.tapHint") : Text(verbatim: ""))
            .accessibilityAddTraits(context.enabled ? .isButton : [])
            .accessibilityAction { flip() }
            .accessibilityIdentifier("playkit.coin.face")
            .onChange(of: faceKey) { old, next in
                guard old.isEmpty, !next.isEmpty, flips > 0, !reduceMotion else { return }
                spinning = true
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(2200))
                    spinning = false
                    burst = UUID()
                }
            }
            // The flip itself is the shell's bottom button (`nativeKitSubmitB`); a shake does the same.
            .cyOnShake(enabled: context.enabled) { flip() }
            .sensoryFeedback(.impact, trigger: flips)
            .sensoryFeedback(.success, trigger: key, condition: CYHapticTransition.nonEmpty)
        } header: {
            // MP `cf__k`: the server `kicker`, default 抛一次，认结果.
            if let kicker = raw["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !kicker.isEmpty {
                Text(verbatim: kicker)
            } else {
                Text("playkit.coin.kicker")
            }
        } footer: {
            // MP `hint`: 摇一摇手机 before the flip, 再摇一次 once the face has settled.
            if !faceKey.isEmpty, !spinning { Label("playkit.coin.again", systemImage: "iphone.gen3.radiowaves.left.and.right") }
            else if context.enabled { Label("playkit.coin.shakeHint", systemImage: "iphone.gen3.radiowaves.left.and.right") }
        }
        Section {
            ForEach(["heads", "tails"], id: \.self) { face in
                LabeledContent {
                    Text(verbatim: raw[face]["action"].text ?? "").foregroundStyle(.secondary)
                } label: {
                    Label { faceLabel(face) } icon: { Image(systemName: Self.symbol(face)) }
                }
                .foregroundStyle(face == key ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            }
        }
    }
    /// MP `headsLabel` / `tailsLabel`: the merchant's face name, default 正面 / 反面.
    private func faceLabel(_ face: String) -> Text {
        let label = raw[face]["label"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !label.isEmpty { return Text(verbatim: label) }
        return Text(face == "heads" ? "playkit.coin.heads" : "playkit.coin.tails")
    }
    private func flip() {
        guard context.enabled else { return }
        flips += 1
        context.submit("FLIP_COIN")
    }
}

// MARK: - diceroll

@MainActor struct ChanceDiceRollKit: View {
    let context: GamesBKitContext
    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize: CGFloat = ChanceSymbolSize.base
    @State private var rolls = 0
    private var raw: PlayWireValue { context.segment }
    private var kicker: String? {
        let text = raw["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
    var body: some View {
        if raw["mode"].text == "d20" { d20Body } else { d6Body }
    }

    // MP `dz`: kicker → dice → sum → sub line (task / 摇到 N / two-dice total) → hint. No face list (MP: merchant data).
    @ViewBuilder private var d6Body: some View {
        let values = (raw["pips"].array ?? []).compactMap(\.integer).filter { (1...6).contains($0) }
        let count = raw["diceCount"].integer == 2 ? 2 : 1
        Section {
            // One row: shake and haptics must attach once, not once per List row.
            VStack(spacing: 12) {
                HStack(spacing: 16) {
                    if values.isEmpty {
                        ForEach(0..<count, id: \.self) { _ in
                            Image(systemName: "square")
                                .resizable().scaledToFit().frame(width: symbolSize, height: symbolSize)
                                .foregroundStyle(.secondary)
                                .symbolEffect(.pulse, isActive: context.busy)
                        }
                    } else {
                        ForEach(Array(values.enumerated()), id: \.offset) { _, value in
                            Image(systemName: "die.face.\(value).fill")
                                .resizable().scaledToFit().frame(width: symbolSize, height: symbolSize)
                                .foregroundStyle(.tint)
                                .contentTransition(.symbolEffect(.replace))
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .accessibilityHidden(true)
                if !values.isEmpty {
                    Text(verbatim: String(values.reduce(0, +)))
                        .font(.largeTitle.bold()).monospacedDigit()
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("playkit.dice.total")
                }
                subLine(values).font(.body).multilineTextAlignment(.center)
                    .foregroundStyle(values.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("playkit.dice.face")
            // The roll itself is the shell's bottom button (`nativeKitSubmitB`); a shake does the same.
            .cyOnShake(enabled: context.enabled) { roll() }
            .sensoryFeedback(.impact, trigger: rolls)
            .sensoryFeedback(.success, trigger: values, condition: CYHapticTransition.nonEmpty)
        } header: {
            // MP `dz__k`: the server `kicker`, default 掷到几就做第几件事.
            if let kicker { Text(verbatim: kicker) } else { Text("playkit.dice.kicker") }
        } footer: {
            // MP `dz__hint`: 摇一摇手机 before the roll, 再摇一次 after it (full screen only; the inline variant has no hint row).
            if context.enabled, !context.inline {
                Label(values.isEmpty ? LocalizedStringKey("playkit.coin.shakeHint") : LocalizedStringKey("playkit.dice.again"), systemImage: "iphone.gen3.radiowaves.left.and.right")
            }
        }
    }
    /// MP `sub`: one die → the merchant task for that face, else 摇到 N; two dice → only the total counts.
    private func subLine(_ values: [Int]) -> Text {
        if values.isEmpty { return Text("playkit.dice.idle") }
        if values.count == 1, let pip = values.first {
            let faces = raw["faces"].array ?? []
            if faces.indices.contains(pip - 1), let task = faces[pip - 1].text?.trimmingCharacters(in: .whitespacesAndNewlines), !task.isEmpty {
                return Text(verbatim: task)
            }
            return Text("playkit.dice.rolled \(pip)")
        }
        return Text("playkit.dice.sumLine \(values.map(String.init).joined(separator: " + "))")
    }

    // MP `d20`: kicker → meta (掷法 · DC · 加值) → die → outcome (total + result text, 检定成功 / 失败). No shake (MP).
    @ViewBuilder private var d20Body: some View {
        let values = (raw["pips"].array ?? []).compactMap(\.integer)
        let rolled = raw["rolled"].bool == true
        Section {
            LabeledContent("playkit.d20.rollMode") { rollModeLabel }
            // MP `DC {{dc}}`, default 10.
            LabeledContent { Text(verbatim: String(raw["dc"].integer ?? 10)).monospacedDigit() } label: { Text(verbatim: "DC") }
            let modifier = raw["modifier"].integer ?? 0
            LabeledContent("playkit.d20.modifier") {
                Text(verbatim: modifier >= 0 ? "+\(modifier)" : String(modifier)).monospacedDigit()
            }
        } header: {
            if let kicker { Text(verbatim: kicker) } else { Text("playkit.d20.kicker") }
        }
        Section {
            VStack(spacing: 12) {
                if values.isEmpty {
                    Image(systemName: "dice")
                        .resizable().scaledToFit().frame(width: symbolSize, height: symbolSize)
                        .foregroundStyle(.secondary)
                        .symbolEffect(.pulse, isActive: context.busy)
                        .accessibilityHidden(true)
                } else {
                    HStack(spacing: 16) {
                        ForEach(Array(values.enumerated()), id: \.offset) { _, value in
                            Text(verbatim: String(value))
                                .cyText(.dataXL)
                                .monospacedDigit()
                                .foregroundStyle(value == raw["kept"].integer || values.count == 1 ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                                .contentTransition(.numericText())
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                if rolled, let total = context.projection.diceTotal {
                    LabeledContent("playkit.dice.total") {
                        Text(verbatim: String(total)).font(.title2.bold()).monospacedDigit().contentTransition(.numericText())
                    }
                    .accessibilityIdentifier("playkit.dice.total")
                    if let success = raw["success"].bool {
                        Label(success ? LocalizedStringKey("playkit.d20.success") : LocalizedStringKey("playkit.d20.failure"),
                              systemImage: success ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(success ? CYColor.successText : CYColor.warningText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let action = raw["action"].text, !action.isEmpty {
                        Text(verbatim: action).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .sensoryFeedback(.success, trigger: values, condition: CYHapticTransition.nonEmpty)
        }
    }
    private var rollModeLabel: Text {
        switch raw["rollMode"].text {
        case "advantage": return Text("playkit.d20.advantage")
        case "disadvantage": return Text("playkit.d20.disadvantage")
        default: return Text("playkit.d20.normal")
        }
    }
    private func roll() {
        guard context.enabled else { return }
        rolls += 1
        context.submit("ROLL_DICE")
    }
}

// MARK: - random

/// MP `playkit-random`: the deck is laid out as cards to flip through (left 换一张, right 就这张). A face-down card
/// (「?」 · 还没翻开) asks the server to DRAW — the client picks a position, never the content. An opened card shows its
/// detail (这一关 · title · body · 回到牌堆); the newest drawn card opens by itself. Each card carries the MP picture.
@MainActor struct ChanceRandomKit: View {
    let context: GamesBKitContext
    @State private var active: Int?
    @State private var detail: Int?
    @State private var seenDrawn: Int?
    private var raw: PlayWireValue { context.segment }
    private var drawn: [PlayWireValue] { raw["drawn"].array ?? [] }

    struct Card: Identifiable, Equatable {
        let id: Int; let title: String; let body: String; let opened: Bool
    }

    /// MP `Math.max(drawCount, got.length, 1)` cards; drawn ones face up, the rest 「?」.
    private var deck: [Card] {
        let got = drawn
        let total = max(raw["drawCount"].integer ?? 0, got.count, 1)
        return (0..<total).map { index in
            guard index < got.count else { return Card(id: index, title: "?", body: "", opened: false) }
            return Card(id: index, title: got[index]["label"].text ?? "", body: got[index]["content"].text ?? "", opened: true)
        }
    }

    var body: some View {
        let cards = deck
        // MP: rests on the latest drawn card (`max(0, got.length - 1)`), so the next face-down one is a swipe away.
        let current = min(max(0, active ?? max(0, drawn.count - 1)), cards.count - 1)
        Group {
            if let shown = detail, cards.indices.contains(shown), cards[shown].opened {
                detailSection(cards[shown])
            } else {
                Section {
                    TabView(selection: Binding(get: { current }, set: { active = $0 })) {
                        ForEach(cards) { card in cardFace(card).tag(card.id).padding(.horizontal, CYSpacing.sm) }
                    }
                    .tabViewStyle(.page(indexDisplayMode: cards.count > 1 ? .always : .never))
                    .indexViewStyle(.page(backgroundDisplayMode: .always))
                    .frame(minHeight: 380)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playkit.random.deck")
                    HStack {
                        // MP 换一张 on the left, 就这张 on the right: the buttons point the way the cards move.
                        Button {
                            active = (current + 1) % cards.count
                        } label: {
                            Label("playkit.random.next", systemImage: "arrow.left")
                        }
                        .buttonStyle(.bordered)
                        .disabled(cards.count < 2)
                        .accessibilityIdentifier("playkit.random.nextCard")
                        Spacer(minLength: CYSpacing.md)
                        Button { open(cards[current]) } label: {
                            HStack(spacing: 4) { Text("playkit.random.pick"); Image(systemName: "arrow.right") }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!cards[current].opened && (!context.enabled || context.busy))
                        .accessibilityIdentifier("playkit.random.pickCard")
                    }
                    .controlSize(.large)
                } header: {
                    if let name = raw["deckName"].text, !name.isEmpty { Text(verbatim: name) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: current)
        .onAppear {
            // MP: opening the kit on a drawn card shows its detail straight away.
            seenDrawn = drawn.count
            if !drawn.isEmpty { detail = drawn.count - 1 }
        }
        .onChange(of: drawn.count) { _, count in
            // A new draw from the server: rest on it and open its detail.
            if let seenDrawn, count > seenDrawn, count > 0 { active = count - 1; detail = count - 1 }
            seenDrawn = count
        }
    }

    private func open(_ card: Card) {
        if card.opened { detail = card.id; return }
        guard context.enabled, !context.busy else { return }
        context.markDirty()
        context.submit("DRAW")
    }

    private func cardFace(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(LocalizedStringKey(card.opened ? "playkit.random.thisRound" : "playkit.random.faceDown"))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(verbatim: card.title)
                .font(card.opened ? .title3.bold() : .largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)
            if !card.body.isEmpty {
                Text(verbatim: card.body).font(.body).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            // MP: a face-up card keeps the picture as a corner mark; a face-down one shows it whole.
            HStack {
                Spacer(minLength: 0)
                CYDrawCardArt(index: card.id).frame(maxWidth: card.opened && !card.body.isEmpty ? 96 : .infinity)
            }
        }
        .padding(CYSpacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(.background.secondary))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(card) }
    }

    /// MP `dk__detail`: 这一关 pill, title, body, 回到牌堆.
    private func detailSection(_ card: Card) -> some View {
        Section {
            CYStatusChip("playkit.random.thisRound", tone: .info, systemImage: "sparkles")
            Text(verbatim: card.title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !card.body.isEmpty { Text(verbatim: card.body).fixedSize(horizontal: false, vertical: true) }
            Button { detail = nil } label: { Label("playkit.random.backToDeck", systemImage: "rectangle.stack") }
                .accessibilityLabel(Text("playkit.random.backToDeck.a11y"))
                .accessibilityIdentifier("playkit.random.backToDeck")
        }
        .accessibilityIdentifier("playkit.random.detail")
    }
}

// MARK: - journey-check

/// Native replacement for `PlayJourneyCheckView`. Same `JourneyCheckCoordinator` calls
/// (`prepare(.roll / .reroll / .settle)`, `close`, `reopen`); the hold-to-charge button,
/// the canvas D20, the tier strip and the hand-drawn DC track are replaced by system controls.
/// Lives inside the story `List`, so every block is a `Section`.
@MainActor struct ChanceJourneyCheckView: View {
    @Bindable var model: JourneyCheckCoordinator
    let nodeDone: Bool
    @State private var rolls = 0
    var body: some View {
        Group {
            JourneyRoleViewSection(model: model.roleContent)
            if model.visible, let problem = model.problem {
                Section {
                    // MP `g-kicker`: 检定 · {skill} (检定 alone without a skill).
                    (problem.skill.isEmpty ? Text("journey.check.kickerPlain") : Text("journey.check.kicker \(problem.skill)"))
                        .font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("journey.check.stage")
                    if let lit = JourneyCheckTier(raw: problem.tier) {
                        ForEach(JourneyCheckTier.allCases, id: \.self) { tier in
                            Label(LocalizedStringKey("journey.tier." + tier.rawValue),
                                  systemImage: tier == lit ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(tier == lit ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                                .accessibilityAddTraits(tier == lit ? .isSelected : [])
                        }
                    } else {
                        LabeledContent("journey.tier.label") { Text(verbatim: problem.tier) }
                    }
                    // MP `jc__tag--good` / `--bad`: status success / danger.
                    if problem.advantage { Label("journey.advantage", systemImage: "plus.circle").foregroundStyle(NativeGameSkin.success.swiftUIColor) }
                    if problem.disadvantage { Label("journey.disadvantage", systemImage: "minus.circle").foregroundStyle(NativeGameSkin.danger.swiftUIColor) }
                } header: {
                    Label("journey.check.title", systemImage: "dice.fill")
                }
                if !problem.mods.isEmpty, model.receipt == nil {
                    // MP `jc__mods-k` 条件修正: the problem's modifiers before the roll.
                    Section { modifiers(problem.mods) } header: { Text("journey.mods.title") }
                }
                // MP `detailsHidden`: 检定明细已隐藏, no die, numbers or modifiers.
                if model.receipt?.detailsHidden == true {
                    Section {
                        Text("journey.detailsHidden").foregroundStyle(.secondary)
                            .accessibilityIdentifier("journey.check.detailsHidden")
                    }
                }
                // MP index.wxml:28-30: once settled the die and the numbers give way to the settlement screen.
                if model.receipt?.settled != true, model.receipt?.detailsHidden != true {
                Section {
                    GroupBox {
                        // MP index.wxml:28-55: before the die lands the stage shows the D20 itself and no total (never "—").
                        if let total = model.receipt?.total {
                            Text(verbatim: String(total))
                                .cyText(.dataXL)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .frame(maxWidth: .infinity)
                        } else {
                            DiceD20CanvasView(
                                values: model.receipt?.dice ?? [],
                                kept: model.receipt?.kept,
                                rollMode: problem.advantage ? "advantage" : (problem.disadvantage ? "disadvantage" : "normal"),
                                rolling: model.acting
                            ).frame(maxWidth: .infinity)
                        }
                    } label: {
                        Text(verbatim: "D20")
                    }
                    .accessibilityIdentifier("journey.check.d20")
                    .sensoryFeedback(.success, trigger: model.receipt?.success == true, condition: CYHapticTransition.turnedOn)
                    .sensoryFeedback(.warning, trigger: model.receipt?.success == false, condition: CYHapticTransition.turnedOn)
                    if let receipt = model.receipt {
                        if !receipt.dice.isEmpty {
                            LabeledContent("journey.dice") {
                                Text(verbatim: receipt.dice.map(String.init).joined(separator: " · ")).monospacedDigit()
                            }
                        }
                        // MP `jc__total-s`: 两颗取 K · 达成值 T · 难度 D.
                        if let total = receipt.total, let dc = receipt.dc {
                            Group {
                                if receipt.dice.count == 2, let kept = receipt.kept {
                                    Text("journey.summary.two \(kept) \(total) \(dc)")
                                } else {
                                    Text("journey.summary.one \(total) \(dc)")
                                }
                            }
                            .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                            .accessibilityIdentifier("journey.check.summary")
                        } else {
                            number("journey.kept", receipt.kept)
                            number("journey.dc", receipt.dc)
                        }
                        if let dc = receipt.dc, let total = receipt.total {
                            Gauge(value: Double(min(max(total, 0), 20)), in: 0...20) {
                                Text("journey.dc")
                            } currentValueLabel: {
                                Text(verbatim: "\(total) / \(dc)").monospacedDigit()
                            }
                            .accessibilityLabel(Text("journey.track \(total) \(dc)"))
                        }
                        // MP `marginOf`: 过线 N 点 / 正好过线 / 差 N 点.
                        if let dc = receipt.dc, let total = receipt.total {
                            let diff = total - dc
                            Label {
                                diff > 0 ? Text("journey.margin.over \(diff)") : (diff == 0 ? Text("journey.margin.exact") : Text("journey.margin.short \(-diff)"))
                            } icon: {
                                Image(systemName: diff >= 0 ? "checkmark.circle.fill" : "xmark.circle.fill")
                            }
                            // MP `jc__verdict--ok` / `--no`.
                            .foregroundStyle((receipt.success ?? (diff >= 0)) ? NativeGameSkin.success.swiftUIColor : NativeGameSkin.danger.swiftUIColor)
                            .accessibilityIdentifier("journey.check.margin")
                        } else if let success = receipt.success {
                            Label(success ? "journey.success" : "journey.failure",
                                  systemImage: success ? "checkmark.circle.fill" : "xmark.circle.fill")
                        }
                        // MP `jc__nat` (sub) / `.is-gold` for a natural 20.
                        if let natKey = JourneyCheckNatTag.key(receipt.nat) {
                            Text(natKey).font(.footnote.bold())
                                .foregroundStyle(receipt.nat.uppercased() == "CRIT" ? CYCameraKitPalette.natGold : Color.secondary)
                        }
                        // MP `jc__hint`: 还剩幸运，可以重掷一次.
                        if receipt.canReroll { Text("journey.rerollHint").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                }
                if let receipt = model.receipt {
                    // MP `jc__applied`: the server breakdown rows when present, else the receipt's modifiers.
                    if !receipt.settled, !receipt.breakdownRows.isEmpty {
                        Section {
                            ForEach(Array(receipt.breakdownRows.enumerated()), id: \.offset) { _, row in
                                LabeledContent {
                                    if row.label == .hiddenBonus { Text("journey.breakdown.counted") }
                                    else { Text(verbatim: row.value).monospacedDigit() }
                                } label: {
                                    breakdownLabel(row.label)
                                }
                            }
                        }
                        .accessibilityLabel(Text("journey.breakdown.title"))
                        .accessibilityIdentifier("journey.check.breakdown")
                    } else if !receipt.mods.isEmpty, !receipt.settled {
                        Section { modifiers(receipt.mods) } header: { Text("journey.mods.title") }
                    }
                    if receipt.settled || receipt.exhausted {
                        Section {
                            if receipt.settled, let success = receipt.success {
                                Label(success ? "journey.settled.passed" : "journey.settled.missed",
                                      systemImage: success ? "checkmark.seal.fill" : "xmark.seal")
                                    .font(.title2.weight(.black))
                                    // MP `jc__verdict--big` ok / no.
                                    .foregroundStyle(success ? NativeGameSkin.success.swiftUIColor : NativeGameSkin.danger.swiftUIColor)
                                    .accessibilityIdentifier("journey.check.settledVerdict")
                            }
                            if receipt.settled {
                                if !receipt.text.isEmpty { Text(verbatim: receipt.text) }
                                if !receipt.failCostLabel.isEmpty { LabeledContent("journey.cost") { Text(verbatim: receipt.failCostLabel) } }
                                // MP `jc__stats`: 生命 N · 幸运 N, on the settlement screen only.
                                number("journey.hp", receipt.hp)
                                number("journey.luck", receipt.luck)
                            }
                            if receipt.exhausted { Text("journey.exhausted").foregroundStyle(.secondary) }
                        }
                    }
                }
                Section {
                    if model.unknown {
                        Text("journey.unknown")
                        Button("journey.recover") { try? model.prepare(.settle, recoverUnknown: true) }
                            .buttonStyle(.bordered)
                            .disabled(!model.canRecover)
                            .accessibilityIdentifier("journey.check.recover")
                    } else if model.receipt == nil {
                        // MP 「按住摇骰」 becomes one tap (Apple's primary action); a shake also rolls.
                        Button {
                            roll()
                        } label: {
                            Label("journey.roll", systemImage: "dice").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(model.acting || !model.available)
                        .cyOnShake(enabled: !model.acting && model.available) { roll() }
                        .sensoryFeedback(.impact, trigger: rolls)
                        .accessibilityIdentifier("journey.check.roll")
                    } else if model.receipt?.settled == false {
                        if model.receipt?.canReroll == true {
                            Button("journey.reroll") { try? model.prepare(.reroll) }
                                .buttonStyle(.bordered)
                                .controlSize(.large)
                                .disabled(model.acting || !model.available)
                                .accessibilityIdentifier("journey.check.reroll")
                        }
                        Button {
                            try? model.prepare(.settle)
                        } label: {
                            Text("journey.settle").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(model.acting || !model.available)
                        .accessibilityIdentifier("journey.check.settle")
                    }
                    // MP 骰子在转 while the roll is out.
                    if model.acting { ProgressView(LocalizedStringKey(model.receipt == nil ? "journey.rolling" : "journey.working")) }
                    if !model.available { Text("journey.disabled").foregroundStyle(.secondary) }
                    // MP: 继续 (收起检定) only on the settled screen; before that the bottom shows roll, then 重掷 + 判定.
                    // A check whose live actions are unavailable keeps a way out so the story never locks.
                    if model.receipt?.settled == true || !model.available {
                        Button(LocalizedStringKey(model.receipt?.settled == true ? "journey.continue" : "journey.close")) { model.close() }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("journey.check.close")
                    }
                } footer: {
                    if let issue = model.issue {
                        Label { Text(verbatim: issue) } icon: { Image(systemName: "exclamationmark.triangle") }
                            .foregroundStyle(CYColor.dangerText)
                            .accessibilityIdentifier("journey.check.error")
                    }
                }
            } else if model.problem != nil && !model.nodeDone {
                Button("journey.check.title") { model.reopen() }.accessibilityIdentifier("journey.check.reopen")
            }
        }
    }
    private func roll() {
        guard !model.acting, model.available else { return }
        rolls += 1
        try? model.prepare(.roll)
    }
    private func breakdownLabel(_ label: JourneyCheckBreakdownRow.Label) -> Text {
        switch label {
        case .die: return Text("journey.breakdown.die")
        case .skill(let name): return name.map { Text(verbatim: $0) } ?? Text("journey.breakdown.skill")
        case .hiddenBonus: return Text("journey.breakdown.hiddenBonus")
        case .situational: return Text("journey.mods.title")
        case .mod(let name): return Text(verbatim: name)
        case .bargain: return Text("journey.breakdown.bargain")
        case .momentum: return Text("journey.breakdown.momentum")
        }
    }
    @ViewBuilder private func number(_ key: LocalizedStringKey, _ value: Int?) -> some View {
        if let value { LabeledContent(key) { Text(verbatim: String(value)).monospacedDigit() } }
    }
    private func modifiers(_ mods: [JourneyCheckMod]) -> some View {
        ForEach(Array(mods.enumerated()), id: \.offset) { _, mod in
            LabeledContent {
                if let value = mod.value { Text(verbatim: value >= 0 ? "+\(value)" : "\(value)").monospacedDigit() }
            } label: {
                Label {
                    Text(verbatim: mod.label)
                    Text(mod.active ? "journey.active" : "journey.inactive")
                } icon: {
                    Image(systemName: mod.active ? "checkmark.circle.fill" : "circle")
                }
            }
        }
    }
}
