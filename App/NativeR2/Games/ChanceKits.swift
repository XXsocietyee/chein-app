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
        let key = faceKey
        Section {
            VStack(spacing: 12) {
                Image(systemName: Self.symbol(key))
                    .resizable().scaledToFit().frame(width: symbolSize, height: symbolSize)
                    .foregroundStyle(.tint)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.pulse, isActive: context.busy)
                    .accessibilityHidden(true)
                if key.isEmpty {
                    // MP `cf__big`: 正面还是反面？ before the flip, 翻着… while the server answers.
                    Text(context.busy ? "playkit.coin.waiting" : "playkit.coin.idle").font(.body).foregroundStyle(.secondary)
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
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("playkit.coin.face")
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
            if context.enabled { Label("playkit.coin.shakeHint", systemImage: "iphone.gen3.radiowaves.left.and.right") }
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
            // MP `dz__hint`: 摇一摇手机 before the roll, 再摇一次 after it.
            if context.enabled {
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
            if let dc = raw["dc"].integer {
                LabeledContent("playkit.dice.target") { Text(verbatim: String(dc)).monospacedDigit() }
            }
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
                            Label("playkit.random.next", systemImage: "chevron.left")
                        }
                        .buttonStyle(.bordered)
                        .disabled(cards.count < 2)
                        .accessibilityIdentifier("playkit.random.nextCard")
                        Spacer(minLength: CYSpacing.md)
                        Button { open(cards[current]) } label: {
                            HStack(spacing: 4) { Text("playkit.random.pick"); Image(systemName: "chevron.right") }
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
            Button { detail = nil } label: { Label("playkit.random.backToDeck", systemImage: "chevron.backward") }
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
                    Text(verbatim: problem.skill).font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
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
                    if problem.advantage { Label("journey.advantage", systemImage: "plus.circle") }
                    if problem.disadvantage { Label("journey.disadvantage", systemImage: "minus.circle") }
                } header: {
                    Label("journey.check.title", systemImage: "dice.fill")
                }
                if !problem.mods.isEmpty { Section { modifiers(problem.mods) } }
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
                        number("journey.kept", receipt.kept)
                        number("journey.dc", receipt.dc)
                        if let dc = receipt.dc, let total = receipt.total {
                            Gauge(value: Double(min(max(total, 0), 20)), in: 0...20) {
                                Text("journey.dc")
                            } currentValueLabel: {
                                Text(verbatim: "\(total) / \(dc)").monospacedDigit()
                            }
                            .accessibilityLabel(Text("journey.track \(total) \(dc)"))
                        }
                        if let success = receipt.success {
                            Label(success ? "journey.success" : "journey.failure",
                                  systemImage: success ? "checkmark.circle.fill" : "xmark.circle.fill")
                        }
                        if let natKey = JourneyCheckNatTag.key(receipt.nat) { Text(natKey).font(.footnote) }
                        number("journey.hp", receipt.hp)
                        number("journey.luck", receipt.luck)
                    }
                }
                if let receipt = model.receipt {
                    if !receipt.mods.isEmpty { Section { modifiers(receipt.mods) } }
                    if receipt.settled || receipt.exhausted {
                        Section {
                            if receipt.settled, let success = receipt.success {
                                Label(success ? "journey.settled.passed" : "journey.settled.missed",
                                      systemImage: success ? "checkmark.seal.fill" : "xmark.seal")
                                    .font(.headline)
                                    .accessibilityIdentifier("journey.check.settledVerdict")
                            }
                            if receipt.exhausted { Text("journey.exhausted").foregroundStyle(.secondary) }
                            if receipt.settled {
                                if !receipt.text.isEmpty { Text(verbatim: receipt.text) }
                                if !receipt.failCostLabel.isEmpty { LabeledContent("journey.cost") { Text(verbatim: receipt.failCostLabel) } }
                            }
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
                    if model.acting { ProgressView("journey.working") }
                    if !model.available { Text("journey.disabled").foregroundStyle(.secondary) }
                    Button("journey.close") { model.close() }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("journey.check.close")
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
