import SwiftUI

// Native r2 games-b, Template 5: Chance (one big prop on its own field).
// Apple reference: Clock > Timer (one large value, one prominent action) and SF Symbols effects.
// The server decides every outcome (FLIP_COIN, ROLL_DICE, DRAW, SUBMIT_PREDICT, check roll / reroll / settle);
// the prop only plays out the server's answer. Shake to trigger stays `cyOnShake` (no permission).
// G8-kits: coinflip, diceroll and random paint their own field (MP wxss), not the play-stage skin; the colours live in
// `CYChanceKitPalette` and follow the topic look where the MP reads `--pk-embed-*` / `--lk-*`.

// MARK: - coinflip

/// MP `playkit-coinflip`: kicker → silver coin (slow idle spin, 2.2 s flip around the horizontal axis) → big line
/// (正面还是反面？ / 翻着… / the face) → lab (both faces before the flip, the face's action after) → shake hint.
/// The whole field is the tap target (no button on this screen); a shake does the same.
@MainActor struct ChanceCoinFlipKit: View {
    let context: GamesBKitContext
    @ScaledMetric(relativeTo: .largeTitle) private var coinSize: CGFloat = 178
    @State private var flips = 0
    /// MP `SPIN_MS` 2200: once the server's face arrives the coin spins (翻着…) before the face settles.
    @State private var spinning = false
    /// MP `burstKey`: confetti when the face settles.
    @State private var burst: UUID?
    /// MP `spinDeg`: turns × 360, plus 180 for tails.
    @State private var angle: Double = 0
    @State private var turns = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cyThemeLook) private var look
    private var raw: PlayWireValue { context.segment }
    private var faceKey: String {
        let side = (raw["side"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if ["HEADS", "H", "正面"].contains(side) { return "heads" }
        if ["TAILS", "T", "反面"].contains(side) { return "tails" }
        return ""
    }
    /// MP binds `seg.kicker || ''`: no server kicker, no kicker line.
    private var kicker: String? {
        let text = raw["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
    private func action(_ face: String) -> String { raw[face]["action"].text ?? "" }

    var body: some View {
        let key = spinning ? "" : faceKey
        // MP `.cf` background `var(--pk-card-bg, var(--pk-embed-bg, #000))`: inline the card is transparent.
        let field = context.inline ? Color.clear : CYChanceKitPalette.coinField(look)
        let ink = context.inline && look == nil ? Color.primary : CYChanceKitPalette.coinInk(look)
        Section {
            VStack(spacing: 24) {
                if let kicker {
                    Text(verbatim: kicker).font(.caption.weight(.heavy)).tracking(3).opacity(0.5)
                }
                coin
                    .frame(width: coinSize, height: coinSize)
                    .frame(height: coinSize * 1.3)
                    .accessibilityHidden(true)
                // MP `cf__big`: 正面还是反面？ until the face arrives, 翻着… while the coin spins, then the face name.
                Group {
                    if !key.isEmpty { faceLabel(key).accessibilityIdentifier("playkit.coin.result") }
                    else { Text(spinning ? LocalizedStringKey("playkit.coin.waiting") : LocalizedStringKey("playkit.coin.idle")) }
                }
                .font(.title.weight(.black))
                // MP `cf__lab`: the face's action once it has settled, nothing while it spins.
                if !key.isEmpty, !action(key).isEmpty {
                    Text(verbatim: action(key)).font(.body).opacity(0.66).lineSpacing(6)
                }
                // HTML `K.coin`: before the flip, one card per face that has a server action (正面 · … / 反面 · …).
                if key.isEmpty, !spinning {
                    ChanceOutcomeCards(items: outcomeItems, columns: 2, fill: ink.opacity(0.08))
                }
                // MP `cf__hint`: 轻点或摇一摇 before the flip, 再抛一次 once the face has settled; only while a flip is open.
                if context.enabled {
                    Label(!faceKey.isEmpty && !spinning ? LocalizedStringKey("playkit.coin.flipAgain") : LocalizedStringKey("playkit.chance.tapOrShake"),
                          systemImage: "iphone.gen3.radiowaves.left.and.right")
                        .font(.subheadline).tracking(0.75).opacity(0.5)
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
            .padding(.horizontal, 26)
            .background(field)
            .overlay {
                if let burst {
                    CYBurst(style: .confetti).id(burst).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            // MP: no other button on this screen — the whole field flips (a shake does the same).
            .modifier(ChanceFieldButton(isButton: true, enabled: context.enabled, hint: "playkit.coin.tapHint", action: flip))
            .accessibilityIdentifier("playkit.coin.face")
            .listRowBackground(field)
            .listRowInsets(EdgeInsets())
            .onChange(of: faceKey, initial: true) { old, next in settle(old: old, next: next) }
            .cyOnShake(enabled: context.enabled) { flip() }
            .cyHaptic(.impactMedium, trigger: flips)
            .cyHaptic(.success, trigger: key, where: CYHapticTransition.nonEmpty)
        }
    }

    /// Idle: the coin turns slowly (9 s a turn, a fixed −9° tilt) so it reads as two-sided; Reduce Motion keeps it still.
    @ViewBuilder private var coin: some View {
        if faceKey.isEmpty, !spinning, !reduceMotion {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ChanceCoinFace(angle: t.truncatingRemainder(dividingBy: 9) / 9 * 360, size: coinSize,
                               top: headsName, bottom: action("heads"))
                    .rotation3DEffect(.degrees(-9), axis: (x: 0, y: 1, z: 0))
            }
        } else {
            ChanceCoinFace(angle: faceKey.isEmpty ? 0 : angle, size: coinSize, top: headsName, bottom: action("heads"))
        }
    }

    /// MP `face` observer: a fresh face spins 6–8 turns over 2.2 s (`cubic-bezier(.2,.62,.14,1)`) and lands on it;
    /// a face that is already there (reopen) or Reduce Motion lands straight away.
    private func settle(old: String, next: String) {
        guard !next.isEmpty else { angle = 0; return }
        let land: Double = next == "tails" ? 180 : 0
        guard old.isEmpty, old != next, flips > 0, !reduceMotion else {
            angle = Double(turns * 360) + land
            // Reduce Motion: the face lands at once, and is spoken at once (a reopened face is not news).
            if old.isEmpty, flips > 0 { ChanceAnnounce.post(spokenFace(next)) }
            return
        }
        turns += 6 + Int.random(in: 0...2)
        spinning = true
        withAnimation(CYMotion.settle(CYMotion.Duration.spin)) { angle = Double(turns * 360) + land }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(2200))
            spinning = false
            burst = UUID()
            ChanceAnnounce.post(spokenFace(next))
        }
    }

    /// faces.js `faceMark(headsLabel, headsAction)`: the heads name on the upper rim (default 正面).
    private var headsName: String {
        faceName(raw["heads"]["label"].text, fallback: nil) ?? appLocalized("playkit.coin.heads", locale: .current)
    }
    private func faceName(_ label: String?, fallback: String?) -> String? {
        let value = label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? fallback : value
    }
    /// MP `headsLabel` / `tailsLabel`: the merchant's face name, default 正面 / 反面.
    private func faceLabel(_ face: String) -> Text {
        if let label = faceName(raw[face]["label"].text, fallback: nil) { return Text(verbatim: label) }
        return Text(face == "heads" ? "playkit.coin.heads" : "playkit.coin.tails")
    }
    /// The outcome cards before the flip: only faces whose action the server sent.
    private var outcomeItems: [Text] {
        ["heads", "tails"].filter { !action($0).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { faceLabel($0) + Text(verbatim: " · " + action($0)) }
    }
    /// VoiceOver hears the settled face once: the face name and its action.
    private func spokenFace(_ face: String) -> String {
        let fallback = face == "heads"
            ? appLocalized("playkit.coin.heads", locale: .current) : appLocalized("playkit.coin.tails", locale: .current)
        let name = faceName(raw[face]["label"].text, fallback: nil) ?? fallback
        return appJoinedList([name, action(face)], locale: .current)
    }
    private func flip() {
        guard context.enabled, !context.busy else { return }
        flips += 1
        context.submit("FLIP_COIN")
    }
}

/// MP `cf__coin`: knurled silver (conic stops, one key light, a darker rim), turned around the horizontal axis.
/// Face A carries the heads name and action on the rim (faces.js `faceMark`); face B the centre code (`faceCode`).
/// `angle` is animatable so the visible face swaps exactly when the coin is edge-on.
private struct ChanceCoinFace: View, Animatable {
    var angle: Double
    let size: CGFloat
    let top: String
    let bottom: String
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    var body: some View {
        let showsBack = cos(angle * .pi / 180) < 0
        ZStack {
            Circle().fill(AngularGradient(
                gradient: Gradient(stops: CYChanceKitPalette.coinConic.map { Gradient.Stop(color: $0.0, location: $0.1 / 360) }),
                center: .center,
                startAngle: .degrees(CYChanceKitPalette.coinConicStart - 90),
                endAngle: .degrees(CYChanceKitPalette.coinConicStart + 270)))
            Circle().fill(RadialGradient(colors: [.white.opacity(0.8), .white.opacity(0)],
                                         center: UnitPoint(x: 0.33, y: 0.25), startRadius: 0, endRadius: size * 0.36))
            Circle().strokeBorder(CYChanceKitPalette.coinRimShade, lineWidth: size * 0.05).blur(radius: size * 0.03)
                .clipShape(Circle())
            Circle().strokeBorder(CYChanceKitPalette.coinRelief, lineWidth: size * 0.022).padding(size * 0.035)
            Circle().strokeBorder(CYChanceKitPalette.coinRelief, style: StrokeStyle(lineWidth: size * 0.026, dash: [size * 0.035, size * 0.015, size * 0.012, size * 0.015]))
                .padding(size * 0.095)
            Group {
                if showsBack {
                    Image(systemName: "qrcode").resizable().scaledToFit().frame(width: size * 0.34, height: size * 0.34).accessibilityHidden(true)
                        .scaleEffect(x: 1, y: -1)
                } else {
                    VStack(spacing: size * 0.05) {
                        Text(verbatim: top).font(.caption.bold()).tracking(size * 0.02).minimumScaleFactor(0.5)
                        Image(systemName: "seal.fill").resizable().scaledToFit().frame(width: size * 0.3, height: size * 0.3).accessibilityHidden(true)
                        Text(verbatim: bottom).font(.caption.bold()).tracking(size * 0.02).minimumScaleFactor(0.5)
                    }
                    .lineLimit(1)
                    .frame(width: size * 0.62)
                }
            }
            .foregroundStyle(CYChanceKitPalette.coinRelief)
            .shadow(color: CYChanceKitPalette.coinReliefShade, radius: 0, x: 0.85, y: 0.85)
            .shadow(color: CYChanceKitPalette.coinReliefLight, radius: 0, x: -0.85, y: -0.85)
        }
        .frame(width: size, height: size)
        .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), perspective: 0.25)
    }
}

// MARK: - diceroll

/// MP `playkit-diceroll`. d6 full screen (`dz`): kicker → dice on the player's page (the look background in a theme) →
/// sum → sub line → hint; the whole field is the one button. d6 inline (`dzi`): kicker → dice → sum → sub, 掷骰子 on the
/// bar. d20 (`d20`, on the play stage's skin): title → meta (掷法 · DC · 加值) → the 3D D20 → total + result text,
/// 掷 D20 / 继续 on the bar.
@MainActor struct ChanceDiceRollKit: View {
    let context: GamesBKitContext
    @ScaledMetric(relativeTo: .largeTitle) private var dieSize: CGFloat = 74
    @ScaledMetric(relativeTo: .largeTitle) private var inlineDieSize: CGFloat = 52
    @State private var rolls = 0
    /// MP `ROLL_MS` 900: the dice tumble before the sum shows (`rolling`).
    @State private var rolling = false
    @State private var spin: Double = 0
    /// d20: when the tumble / settle started (drives `DiceD20CanvasView`), and the outcome held until it lands.
    @State private var d20Start: Date?
    @State private var d20Held = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cyThemeLook) private var look
    /// d20 sits on the play stage: meta in the stage skin's `sub` colour.
    @Environment(\.nativeGameSkin) private var skin
    private var raw: PlayWireValue { context.segment }
    /// MP binds `seg.kicker || ''` for d6 (no default line); d20 falls back to D20 检定.
    private var kicker: String? {
        let text = raw["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
    private var d6Values: [Int] { (raw["pips"].array ?? []).compactMap(\.integer).filter { (1...6).contains($0) } }
    var body: some View {
        if raw["mode"].text == "d20" { d20Body } else { d6Body }
    }

    /// MP `.dz` / `.dzi` field: the player's page, or the look background in a theme (no lit floor).
    private var floor: Color { CYChanceKitPalette.diceField(look) }

    @ViewBuilder private var d6Body: some View {
        let values = d6Values
        let count = raw["diceCount"].integer == 2 ? 2 : 1
        let size = context.inline ? inlineDieSize : dieSize
        Section {
            // One row: shake and haptics must attach once, not once per List row.
            VStack(spacing: context.inline ? 9 : 16) {
                if let kicker {
                    Text(verbatim: kicker).font(.caption.weight(.heavy)).tracking(3.5).opacity(0.5)
                }
                // MP `_place`: before the roll each die shows 1 (the opening pose), never a blank die.
                HStack(spacing: context.inline ? 14 : 50) {
                    ForEach(0..<(values.isEmpty ? count : values.count), id: \.self) { index in
                        VStack(spacing: 6) {
                            ChanceDie(pip: values.isEmpty ? 1 : values[index], size: size)
                                .rotationEffect(.degrees(spin))
                            if !context.inline, look != nil {
                                // MP `dz__sh`: the soft shadow under each die (only a look's field shows it; not on black).
                                Ellipse().fill(CYChanceKitPalette.diceShadow).frame(width: size * 0.9, height: size * 0.2).blur(radius: 4)
                            }
                        }
                    }
                }
                .padding(.vertical, context.inline ? 4 : 24)
                .accessibilityHidden(true)
                // MP: the sum appears only once the dice stop (`sum` is cleared while they roll).
                if !values.isEmpty, !rolling {
                    Text(verbatim: String(values.reduce(0, +)))
                        .font(.system(.largeTitle, design: .rounded, weight: .black)).monospacedDigit()
                        .scaleEffect(context.inline ? 1.2 : 1.6)
                        .padding(.vertical, context.inline ? 4 : 10)
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("playkit.dice.total")
                }
                if let sub = subLine(values) { sub.font(.body).opacity(0.66).lineSpacing(5).frame(maxWidth: 360) }
                // HTML `K.dice`: before the roll, one card per die face with a server task (one die only: the server
                // sends no ranges for two dice).
                if values.isEmpty, count == 1 {
                    ChanceOutcomeCards(items: faceItems, columns: 3, fill: CYChanceKitPalette.diceInk(look).opacity(0.08))
                }
                // MP `dz__hint` (full screen only): 轻点或摇一摇 before the roll, 再掷一次 after it; only while a roll is open.
                if !context.inline, context.enabled {
                    Label(values.isEmpty ? LocalizedStringKey("playkit.chance.tapOrShake") : LocalizedStringKey("playkit.dice.rollAgain"),
                          systemImage: "iphone.gen3.radiowaves.left.and.right")
                        .font(.subheadline).tracking(0.75).opacity(0.5)
                        .padding(.top, 8)
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(CYChanceKitPalette.diceInk(look))
            .frame(maxWidth: .infinity)
            .padding(.vertical, context.inline ? 18 : 36)
            .padding(.horizontal, 22)
            .background(floor)
            .listRowBackground(floor)
            .listRowInsets(EdgeInsets())
            .modifier(ChanceFieldButton(isButton: !context.inline, enabled: context.enabled, hint: "playkit.dice.tapHint", action: roll))
            .accessibilityIdentifier("playkit.dice.face")
            // MP 2026-11-10: 掷骰子也可以摇晃的 — full screen and inline both listen for a shake.
            .cyOnShake(enabled: context.enabled) { roll() }
            .onChange(of: values) { old, next in tumble(old: old, next: next) }
            .cyHapticEvent(.diceRoll, trigger: rolls)
            .cyHapticEvent(.diceLand, trigger: rolling, where: CYHapticTransition.turnedOff)
        }
    }
    /// MP `values` observer: a fresh roll tumbles for 900 ms (`dz-roll`) before the sum shows; Reduce Motion skips it.
    private func tumble(old: [Int], next: [Int]) {
        guard !next.isEmpty, old != next else { return }
        guard !reduceMotion else { ChanceAnnounce.post(spokenRoll(next)); return }
        rolling = true
        withAnimation(CYMotion.settle(CYMotion.Duration.tumble)) { spin += 720 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            rolling = false
            ChanceAnnounce.post(spokenRoll(next))
        }
    }
    /// The outcome cards before the roll: `N · task` for each face the server filled.
    private var faceItems: [Text] {
        (raw["faces"].array ?? []).prefix(6).enumerated().compactMap { (index, face) -> Text? in
            let task = face.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return task.isEmpty ? nil : Text(verbatim: "\(index + 1) · " + task)
        }
    }
    /// VoiceOver hears the settled roll once: the total, then the face's task when there is one.
    private func spokenRoll(_ values: [Int]) -> String {
        var parts = [String(values.reduce(0, +))]
        let faces = raw["faces"].array ?? []
        if values.count == 1, let pip = values.first, faces.indices.contains(pip - 1),
           let task = faces[pip - 1].text?.trimmingCharacters(in: .whitespacesAndNewlines) {
            parts.append(task)
        }
        return appJoinedList(parts, locale: .current)
    }
    /// MP `sub`: one die → the merchant task for that face, else 摇到 N; two dice → the two values. Nothing before the
    /// roll (the hint under the floor, or 掷骰子 on the bar inline, says what to do).
    private func subLine(_ values: [Int]) -> Text? {
        if values.isEmpty { return nil }
        if values.count == 1, let pip = values.first {
            let faces = raw["faces"].array ?? []
            if faces.indices.contains(pip - 1), let task = faces[pip - 1].text?.trimmingCharacters(in: .whitespacesAndNewlines), !task.isEmpty {
                return Text(verbatim: task)
            }
            return Text("playkit.dice.rolled \(pip)")
        }
        return Text(verbatim: values.map(String.init).joined(separator: " + "))
    }

    // MP `d20`: title (kicker || D20 检定) → meta (优势 · 取高 / 劣势 · 取低 / 普通 · DC n · 加值 ±n) → the 3D D20 →
    // outcome (total + result text; 检定成功 / 失败 only in the spoken label). No shake (MP).
    @ViewBuilder private var d20Body: some View {
        let values = (raw["pips"].array ?? []).compactMap(\.integer)
        let rolled = raw["rolled"].bool == true
        let rollMode = raw["rollMode"].text ?? "normal"
        let tumbling = context.busy && !rolled
        let modifier = raw["modifier"].integer ?? 0
        Section {
            VStack(spacing: 12) {
                Group {
                    if let kicker { Text(verbatim: kicker) } else { Text("playkit.d20.kicker") }
                }
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                // One line when it fits; stacked at the largest text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { d20Meta(modifier) }
                    VStack(spacing: 4) { d20Meta(modifier) }
                }
                .font(.caption).foregroundStyle(skin?.sub.swiftUIColor ?? Color.secondary).monospacedDigit()
                DiceD20CanvasView(values: values, kept: keptValue(values, rollMode: rollMode), rollMode: rollMode,
                                  rolling: tumbling, animationStart: d20Start)
                    .padding(.top, 16)
                    .accessibilityLabel(d20Label(values, rolling: tumbling))
                    .accessibilityIdentifier("playkit.d20.stage")
                if rolled, !tumbling, !d20Held, let total = context.projection.diceTotal ?? raw["total"].integer {
                    VStack(spacing: 8) {
                        Text(verbatim: String(total)).cyText(.dataXL).monospacedDigit()
                            .contentTransition(.numericText())
                            .accessibilityIdentifier("playkit.dice.total")
                        if let action = raw["action"].text, !action.isEmpty {
                            Text(verbatim: action).font(.title3).lineSpacing(6)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(raw["success"].bool == true ? Text("playkit.d20.outcome.pass \(total)") : Text("playkit.d20.outcome.fail \(total)"))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .onChange(of: context.busy, busyChanged)
            .onChange(of: values) { old, next in land(old: old, next: next, twoDice: rollMode != "normal") }
            .cyHapticEvent(.diceLand, trigger: values, where: CYHapticTransition.nonEmpty)
        }
    }
    /// MP meta: 掷法 · DC n (default 10) · 加值 ±n.
    @ViewBuilder private func d20Meta(_ modifier: Int) -> some View {
        rollModeLabel
        Text(verbatim: "DC \(raw["dc"].integer ?? 10)")
        Text("playkit.d20.modifier") + Text(verbatim: modifier >= 0 ? " +\(modifier)" : " \(modifier)")
    }
    /// VoiceOver hears the outcome once, when it shows after the die has landed (a reopened result is not news).
    private func announceOutcome() {
        guard let total = context.projection.diceTotal ?? raw["total"].integer else { return }
        let outcome = raw["success"].bool == true
            ? appLocalized("playkit.d20.outcome.pass \(total)", locale: .current)
            : appLocalized("playkit.d20.outcome.fail \(total)", locale: .current)
        ChanceAnnounce.post(appJoinedList([outcome, raw["action"].text ?? ""], locale: .current))
    }
    /// The roll goes out: the die tumbles and the outcome is held from now, so it cannot show for a frame before the
    /// settle starts. A refusal (no roll back) or an answer without dice lets go at once; `land` lets go after the settle.
    private func busyChanged(_ old: Bool, _ busy: Bool) {
        let rolled = raw["rolled"].bool == true
        if busy, !rolled { d20Start = Date(); d20Held = true; return }
        let landing = rolled && !(raw["pips"].array ?? []).compactMap(\.integer).isEmpty
        if !busy, d20Held, !landing { d20Held = false }
    }
    /// The settle runs 1.2 s (plus 0.6 s picking the kept die of two); MP shows the outcome once the die has landed.
    private func land(old: [Int], next: [Int], twoDice: Bool) {
        guard old.isEmpty, !next.isEmpty, d20Start != nil else { d20Held = false; return }
        guard !reduceMotion else { d20Held = false; announceOutcome(); return }
        d20Start = Date()
        d20Held = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(twoDice ? 1800 : 1200))
            d20Held = false
            announceOutcome()
        }
    }
    private func keptValue(_ values: [Int], rollMode: String) -> Int? {
        if let kept = raw["kept"].integer { return kept }
        guard !values.isEmpty else { return nil }
        switch rollMode {
        case "advantage": return values.max()
        case "disadvantage": return values.min()
        default: return values.first
        }
    }
    /// MP stage aria: 二十面骰旋转中 / 本次骰点：12,7 / 立体二十面骰.
    private func d20Label(_ values: [Int], rolling: Bool) -> Text {
        if rolling { return Text("playkit.d20.a11y.rolling") }
        if !values.isEmpty { return Text("playkit.d20.a11y.values \(values.map(String.init).joined(separator: ","))") }
        return Text("playkit.d20.a11y.idle")
    }
    private var rollModeLabel: Text {
        switch raw["rollMode"].text {
        case "advantage": return Text("playkit.d20.advantage")
        case "disadvantage": return Text("playkit.d20.disadvantage")
        default: return Text("playkit.d20.normal")
        }
    }
    private func roll() {
        guard context.enabled, !context.busy else { return }
        rolls += 1
        context.submit("ROLL_DICE")
    }
}

/// The coin and the full-screen dice floor are the task's only button (MP: no other button on these screens). A real
/// `Button`, so VoiceOver, Switch Control and Voice Control reach it with its name. It stays the same view for the whole
/// visit: `enabled` is false while a throw is sent, and a change of view there would end the spin and lose VoiceOver's
/// place. Not `.disabled`, which greys the coin; a closed field takes no tap and is no button to VoiceOver, and `flip` /
/// `roll` check again. Inline dice keep 掷骰子 on the bar, so they are a plain block.
private struct ChanceFieldButton: ViewModifier {
    let isButton: Bool
    let enabled: Bool
    let hint: LocalizedStringKey
    let action: () -> Void
    @ViewBuilder func body(content: Content) -> some View {
        if isButton {
            Button(action: action) { content.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .allowsHitTesting(enabled)
                .accessibilityRemoveTraits(enabled ? [] : .isButton)
                .accessibilityHint(enabled ? Text(hint) : Text(verbatim: ""))
        } else {
            content.accessibilityElement(children: .combine)
        }
    }
}

/// HTML `K.coin` / `K.dice` outcome cards (`.gameplay-card`, about 8 % of the ink over the page): the server's outcome
/// texts shown before the throw, two or three to a row, one to a row at the accessibility text sizes; nothing at all
/// when the server sent none.
private struct ChanceOutcomeCards: View {
    let items: [Text]
    let columns: Int
    let fill: Color
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        if !items.isEmpty {
            let count = typeSize.isAccessibilitySize ? 1 : columns
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYSpacing.sm), count: count),
                      spacing: CYSpacing.sm) {
                ForEach(items.indices, id: \.self) { index in
                    items[index]
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(CYSpacing.sm)
                        .background(fill, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
                }
            }
        }
    }
}

/// A settled result is spoken once (VoiceOver); nothing when the text is empty.
@MainActor enum ChanceAnnounce {
    static func post(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        AccessibilityNotification.Announcement(text).post()
    }
}

/// MP `.dz__die` / `.dzi__die`: an off-white die with the real pip layout (1 centre, 2 on the diagonal …).
private struct ChanceDie: View {
    let pip: Int
    let size: CGFloat
    /// MP `PIPS`: which of the nine cells carry a pip.
    private static let layout: [Int: Set<Int>] = [1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]]
    var body: some View {
        let on = Self.layout[pip] ?? []
        let shape = RoundedRectangle(cornerRadius: size * 12 / 74, style: .continuous)
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { column in
                        Circle().fill(CYChanceKitPalette.dicePip)
                            .frame(width: size * 11 / 74, height: size * 11 / 74)
                            .opacity(on.contains(row * 3 + column) ? 1 : 0)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .padding(size * 9 / 74)
        .frame(width: size, height: size)
        .background(shape.fill(CYChanceKitPalette.diceBody).shadow(color: CYChanceKitPalette.diceShadow, radius: size * 0.24, y: size * 0.11))
        .overlay(shape.strokeBorder(CYChanceKitPalette.diceRing, lineWidth: 1))
    }
}

// MARK: - random

/// MP `playkit-random`: the deck sits on the player's page and the light cards carry the picture; in a theme look the
/// field rotates through the look background / card / pop by card position. Three cards fan out; tap the top card
/// (or 就这张) to flip it, tap a card behind
/// it (or 换一张) to bring it forward — no swipes (owner rule). A face-down card (「?」 · 还没翻开) asks the server to DRAW — the client picks a position, never
/// the content. An opened card shows its detail (这一关 · title · rule · body · 回到牌堆); the newest drawn card opens by itself.
@MainActor struct ChanceRandomKit: View {
    let context: GamesBKitContext
    @State private var active: Int?
    @State private var detail: Int?
    @State private var seenDrawn: Int?
    @State private var opens = 0
    @ScaledMetric(relativeTo: .body) private var deckWidth: CGFloat = 214
    /// `deckWidth`, capped so the fan (card + 9 % offset + row padding) fits a 375 pt screen at AX5.
    private var cardWidth: CGFloat { min(deckWidth, 290) }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var raw: PlayWireValue { context.segment }
    private var drawn: [PlayWireValue] { raw["drawn"].array ?? [] }

    struct Card: Identifiable, Equatable {
        let id: Int; let title: String; let body: String; let opened: Bool
    }
    /// One of the three visible cards and its place in the fan (0 = on top).
    struct FanSlot: Identifiable {
        let card: Card; let position: Int
        var id: Int { card.id }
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
        let theme = CYChanceKitPalette.deckTheme(current, look: look)
        Group {
            if let shown = detail, cards.indices.contains(shown), cards[shown].opened {
                detailSection(cards[shown], theme: theme)
            } else {
                Section {
                    VStack(spacing: 22) {
                        if let name = raw["deckName"].text, !name.isEmpty {
                            Text(verbatim: name).font(.caption.weight(.heavy)).tracking(3).opacity(0.7)
                        }
                        // Each card keeps the card shape as its least height and grows with a long server text
                        // (`cardFace`); the width stops growing at the largest text sizes so the fan stays on screen.
                        fan(cards, current: current)
                            .frame(width: cardWidth)
                            .padding(.trailing, cardWidth * 0.09)
                            .accessibilityIdentifier("playkit.random.deck")
                        // Under each other at accessibility text sizes, side by side otherwise.
                        let row = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYSpacing.sm)) : AnyLayout(HStackLayout())
                        row {
                            // MP 换一张 on the left, 就这张 on the right: the buttons point the way the cards move.
                            Button { next(cards.count, from: current) } label: {
                                Label("playkit.random.next", systemImage: "chevron.backward.2")
                                    .foregroundStyle(CYChanceKitPalette.deckInk(look))
                            }
                            .disabled(cards.count < 2)
                            .accessibilityLabel(Text("playkit.random.next"))
                            .accessibilityIdentifier("playkit.random.nextCard")
                            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.md) }
                            Button { open(cards[current]) } label: {
                                HStack(spacing: 4) { Text("playkit.random.pick"); Image(systemName: "chevron.forward.2") }
                                    .foregroundStyle(CYChanceKitPalette.deckInk(look))
                            }
                            .disabled(!cards[current].opened && (!context.enabled || context.busy))
                            .accessibilityLabel(Text("playkit.random.pick"))
                            .accessibilityIdentifier("playkit.random.pickCard")
                        }
                        // G11: 换一张 / 就这张 are design-system text buttons (L).
                        .buttonStyle(.cy(.text, fullWidth: false))
                    }
                    .foregroundStyle(CYChanceKitPalette.deckInk(look))
                    .tint(CYChanceKitPalette.deckInk(look))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                    .padding(.horizontal, 20)
                    .background(theme)
                    .listRowBackground(theme)
                    .listRowInsets(EdgeInsets())
                    // MP: the field colour sweeps over (.95 s); Reduce Motion swaps it at once.
                    .animation(reduceMotion ? nil : CYMotion.reveal, value: current)
                }
            }
        }
        .cyHaptic(.impactLight, trigger: current)
        .cyHaptic(.impactMedium, trigger: opens)
        .onAppear {
            // MP: opening the kit on a drawn card shows its detail straight away.
            seenDrawn = drawn.count
            if !drawn.isEmpty { detail = drawn.count - 1 }
        }
        .onChange(of: drawn.count) { _, count in
            // A new draw from the server: rest on it and open its detail.
            if let seenDrawn, count > seenDrawn, count > 0 {
                active = count - 1; detail = count - 1
                announceDrawn(count - 1)
            }
            seenDrawn = count
        }
    }

    /// MP `dk__card--0/1/2`: the top card leans −2.2°, the next two step up and right, smaller.
    private func fan(_ cards: [Card], current: Int) -> some View {
        let visible = (0..<min(3, cards.count)).reversed().map { FanSlot(card: cards[(current + $0) % cards.count], position: $0) }
        return ZStack {
            ForEach(visible) { slot in
                let position = slot.position
                cardFace(slot.card)
                    .scaleEffect(position == 0 ? 1 : (position == 1 ? 0.985 : 0.97))
                    .rotationEffect(.degrees(position == 0 ? -2.2 : (position == 1 ? 2 : 5.5)))
                    .offset(x: position == 0 ? 0 : cardWidth * (position == 1 ? 0.05 : 0.09),
                            y: position == 0 ? 0 : -cardWidth * (position == 1 ? 0.032 : 0.064))
                    // Owner rule (buttons, not swipes; prototype games.js `random`): tap the top card to flip it open,
                    // tap a card behind it to bring that one forward.
                    .onTapGesture {
                        if position == 0 { open(slot.card) } else { active = (current + position) % cards.count }
                    }
                    .zIndex(Double(3 - position))
                    .accessibilityHidden(position != 0)
            }
        }
        .animation(reduceMotion ? nil : CYMotion.settle(CYMotion.Duration.tumble), value: current)
    }

    /// VoiceOver hears a newly drawn card once: its title and text.
    private func announceDrawn(_ index: Int) {
        guard drawn.indices.contains(index) else { return }
        ChanceAnnounce.post(appJoinedList([drawn[index]["label"].text ?? "", drawn[index]["content"].text ?? ""], locale: .current))
    }

    private func next(_ count: Int, from current: Int) {
        guard count > 1 else { return }
        active = (current + 1) % count
    }

    private func open(_ card: Card) {
        if card.opened { opens += 1; detail = card.id; return }
        guard context.enabled, !context.busy else { return }
        opens += 1
        context.markDirty()
        context.submit("DRAW")
    }

    /// MP `.dk__card`: card face, tag pill, title, the line written large, the picture (a corner mark once there is a line).
    private func cardFace(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(LocalizedStringKey(card.opened ? "playkit.random.thisRound" : "playkit.random.faceDown"))
                .font(.caption.weight(.bold)).tracking(1)
                .foregroundStyle(CYChanceKitPalette.cardDim(look))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(CYChanceKitPalette.cardTag(look), in: Capsule())
            // Server texts are never cut: the card grows instead (a least height, not a fixed one).
            Text(verbatim: card.title)
                .font(card.opened ? .title3.weight(.heavy) : .largeTitle.weight(.heavy))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 13)
            if !card.body.isEmpty {
                Text(verbatim: card.body).font(.headline).lineSpacing(3).padding(.top, 9)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                CYDrawCardArt(index: card.id)
                    .frame(maxWidth: card.opened && !card.body.isEmpty ? 70 : .infinity)
                    .opacity(card.opened && !card.body.isEmpty ? 0.9 : 1)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: cardWidth * 430 / 270, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(CYChanceKitPalette.cardInk(look))
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(CYChanceKitPalette.cardFace(look))
            .shadow(color: CYChanceKitPalette.cardShadow, radius: 24, y: 12))
        .accessibilityElement(children: .combine)
        // A face-down card is a button only while a draw can be sent; an opened card always opens its detail.
        .accessibilityAddTraits(canOpen(card) ? .isButton : [])
        .accessibilityAction { open(card) }
    }
    private func canOpen(_ card: Card) -> Bool { card.opened || (context.enabled && !context.busy) }

    /// MP `dk__detail`: on the card paper — 这一关 pill, title, a short rule in the deck colour, body, 回到牌堆.
    private func detailSection(_ card: Card, theme: Color) -> some View {
        let face = CYChanceKitPalette.detailFace(look)
        let dim = CYChanceKitPalette.cardDim(look)
        return Section {
            VStack(alignment: .leading, spacing: 0) {
                Text("playkit.random.thisRound")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(dim)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(CYChanceKitPalette.cardTag(look), in: Capsule())
                Text(verbatim: card.title).font(.largeTitle.weight(.heavy)).padding(.top, 6)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Capsule().fill(theme).frame(width: 56, height: 4).padding(.top, 26).accessibilityHidden(true)
                if !card.body.isEmpty {
                    Text(verbatim: card.body).font(.body).lineSpacing(9).foregroundStyle(dim).padding(.top, 20)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button { detail = nil } label: { Label("playkit.random.backToDeck", systemImage: "rectangle.stack").foregroundStyle(dim) }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .padding(.top, 22)
                    .accessibilityIdentifier("playkit.random.backToDeck")
            }
            .foregroundStyle(CYChanceKitPalette.detailInk(look))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 26)
            .background(face)
            .listRowBackground(face)
            .listRowInsets(EdgeInsets())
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
    /// Set when this screen sent a roll, reroll, settle or recovery: only that answer is spoken (a reopened one is not news).
    @State private var awaitingResult = false
    @State private var showingCheck = false

    var body: some View {
        JourneyRoleViewSection(model: model.roleContent)
        if model.problem != nil, !nodeDone, !model.nodeDone, !model.waitingForTeam {
            Button {
                model.reopen()
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { showingCheck = model.visible }
            } label: {
                Label("journey.check.title", systemImage: "dice.fill")
            }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier(model.visible ? "journey.check.open" : "journey.check.reopen")
            .cyFullScreenCover(isPresented: $showingCheck, onDismiss: { awaitingResult = false }) {
                NavigationStack {
                    List { checkSections }
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("nativeGames.exit") { model.close() }
                            }
                            ToolbarItem(placement: .topBarTrailing) {
                                PlayPetStill(topicID: model.topicID, compact: true)
                            }
                        }
                        .privacySensitive()
                        .modifier(JourneyCheckReviewPresenter(model: model))
                }
                .modifier(PlayKitEntrance())
                .onChange(of: model.visible, initial: true) { _, visible in
                    if !visible { showingCheck = false }
                }
            }
        }
    }

    @ViewBuilder private var checkSections: some View {
        if model.visible, !model.waitingForTeam, let problem = model.problem {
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
                // MP `jc__tag--good` / `--bad`: text in ink, only the icon carries the colour (an outcome, not an error).
                if problem.advantage { tintedLabel("journey.advantage", icon: "plus.circle", good: true) }
                if problem.disadvantage { tintedLabel("journey.disadvantage", icon: "minus.circle", good: false) }
            } header: {
                // One stable view while the check shows: the spoken result hangs here, not on every row.
                Label("journey.check.title", systemImage: "dice.fill")
                    .onChange(of: model.receipt, announce)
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
                .cyHaptic(.success, trigger: model.receipt?.success == true, where: CYHapticTransition.turnedOn)
                .cyHaptic(.warning, trigger: model.receipt?.success == false, where: CYHapticTransition.turnedOn)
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
                        let passed = receipt.success ?? (diff >= 0)
                        Label {
                            diff > 0 ? Text("journey.margin.over \(diff)") : (diff == 0 ? Text("journey.margin.exact") : Text("journey.margin.short \(-diff)"))
                        } icon: {
                            // MP `jc__verdict--ok` / `--no`: only the icon is coloured.
                            Image(systemName: diff >= 0 ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(verdictTint(passed))
                        }
                        .accessibilityIdentifier("journey.check.margin")
                    } else if let success = receipt.success {
                        Label(success ? "journey.success" : "journey.failure",
                              systemImage: success ? "checkmark.circle.fill" : "xmark.circle.fill")
                    }
                    // MP `jc__nat`: the natural 20 in ink, a natural 1 in grey (no gold text).
                    if let natKey = JourneyCheckNatTag.key(receipt.nat) {
                        Text(natKey).font(.footnote.bold())
                            .foregroundStyle(receipt.nat.uppercased() == "CRIT" ? Color.primary : Color.secondary)
                    }
                    // MP `jc__hint`: 还剩幸运，可以重掷一次.
                    if receipt.canReroll { Text("journey.check.rerollLeft").font(.footnote).foregroundStyle(.secondary) }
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
                            NativeGameResultCard(outcome: success ? .passed : .notPassed, open: false,
                                verdictTitle: success ? "journey.settled.passed" : "journey.settled.missed",
                                feedback: receipt.text.isEmpty ? nil : receipt.text,
                                badge: AnyView(Image(systemName: success ? "checkmark.seal.fill" : "xmark.seal").foregroundStyle(verdictTint(success)))) {}
                                .accessibilityIdentifier("journey.check.settledVerdict")
                        }
                        if receipt.settled {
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
                    Text("journey.check.unknown")
                    Button("journey.check.recover") { send { try model.prepare(.settle, recoverUnknown: true) } }
                        .buttonStyle(.cy(.secondary))
                        .disabled(!model.canRecover)
                        .accessibilityIdentifier("journey.check.recover")
                } else if model.receipt == nil {
                    // MP 「按住摇骰」 becomes one tap (Apple's primary action); a shake also rolls.
                    Button {
                        roll()
                    } label: {
                        Label("journey.roll", systemImage: "dice")
                    }
                    .buttonStyle(.cy())
                    .disabled(model.acting || !model.available)
                    .cyOnShake(enabled: !model.acting && model.available) { roll() }
                    .cyHapticEvent(.diceRoll, trigger: rolls)
                    .accessibilityIdentifier("journey.check.roll")
                } else if model.receipt?.settled == false {
                    if model.receipt?.canReroll == true {
                        Button("journey.reroll") { send { try model.prepare(.reroll) } }
                            .buttonStyle(.cy(.secondary))
                            .disabled(model.acting || !model.available)
                            .accessibilityIdentifier("journey.check.reroll")
                    }
                    Button {
                        send { try model.prepare(.settle) }
                    } label: {
                        Text("journey.settle")
                    }
                    .buttonStyle(.cy())
                    .disabled(model.acting || !model.available)
                    .accessibilityIdentifier("journey.check.settle")
                }
                // MP 骰子在转 while the roll is out.
                if model.acting { ProgressView(LocalizedStringKey(model.receipt == nil ? "journey.rolling" : "journey.working")) }
                if !model.available { Text("journey.check.unavailable").foregroundStyle(.secondary) }
                // MP: 继续 (收起检定) only on the settled screen; before that the bottom shows roll, then 重掷 + 判定.
                // A check whose live actions are unavailable keeps a way out so the story never locks.
                if model.receipt?.settled == true || !model.available {
                    Button(LocalizedStringKey(model.receipt?.settled == true ? "journey.continue" : "journey.close")) { model.close() }
                        .buttonStyle(.cy(.text))
                        .accessibilityIdentifier("journey.check.close")
                }
            } footer: {
                if let issue = model.issue {
                    Label { Text(verbatim: issue) } icon: { Image(systemName: "exclamationmark.triangle") }
                        .foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("journey.check.error")
                }
            }
        }
    }
    private func roll() {
        guard !model.acting, model.available else { return }
        rolls += 1
        send { try model.prepare(.roll) }
    }
    /// The same coordinator call as before (errors stay with the coordinator's `issue`); it only marks that an answer
    /// is awaited, so VoiceOver speaks it once.
    private func send(_ call: () throws -> Void) {
        awaitingResult = true
        try? call()
    }
    /// VoiceOver hears the roll (total against the difficulty) and later the verdict, once each.
    private func announce(_ old: JourneyCheckReceipt?, _ new: JourneyCheckReceipt?) {
        guard awaitingResult, let new, new != old else { return }
        awaitingResult = false
        if new.settled, let success = new.success {
            let verdict = success ? appLocalized("journey.settled.passed", locale: .current)
                                  : appLocalized("journey.settled.missed", locale: .current)
            ChanceAnnounce.post(appJoinedList([verdict, new.text], locale: .current))
        } else if !new.detailsHidden, let total = new.total {
            ChanceAnnounce.post(new.dc.map { appLocalized("journey.track \(total) \($0)", locale: .current) } ?? String(total))
        }
    }
    /// A check's outcome colours only its icon: green when over the line, grey when not (red is for errors).
    private func verdictTint(_ passed: Bool) -> Color { passed ? NativeGameSkin.success.swiftUIColor : Color.secondary }
    private func tintedLabel(_ key: LocalizedStringKey, icon: String, good: Bool) -> some View {
        Label { Text(key) } icon: { Image(systemName: icon).foregroundStyle(verdictTint(good)) }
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
