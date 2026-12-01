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
                // MP `cf__lab`: `正面 · 动作` / `反面 · 动作` before the flip, nothing while it spins, the action after.
                Group {
                    if !key.isEmpty {
                        if !action(key).isEmpty { Text(verbatim: action(key)) }
                    } else if !spinning {
                        VStack(spacing: 4) {
                            ForEach(["heads", "tails"], id: \.self) { face in
                                faceLabel(face) + Text(verbatim: " · " + action(face))
                            }
                        }
                    }
                }
                .font(.body).opacity(0.66).lineSpacing(6)
                // MP `cf__hint`: 摇一摇手机 before the flip, 再摇一次 once the face has settled (always shown).
                Label(!faceKey.isEmpty && !spinning ? LocalizedStringKey("playkit.coin.again") : LocalizedStringKey("playkit.coin.shakeHint"),
                      systemImage: "iphone.gen3.radiowaves.left.and.right")
                    .font(.subheadline).tracking(0.75).opacity(0.5)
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
            // MP: no button on this screen — tap anywhere (or shake) to flip (`aria-label` 摇一摇手机，或点屏幕抛一次).
            .contentShape(Rectangle())
            .onTapGesture { flip() }
            .accessibilityElement(children: .combine)
            .accessibilityHint(context.enabled ? Text("playkit.coin.tapHint") : Text(verbatim: ""))
            .accessibilityAddTraits(context.enabled ? .isButton : [])
            .accessibilityAction { flip() }
            .accessibilityIdentifier("playkit.coin.face")
            .listRowBackground(field)
            .listRowInsets(EdgeInsets())
            .onChange(of: faceKey, initial: true) { old, next in settle(old: old, next: next) }
            .cyOnShake(enabled: context.enabled) { flip() }
            .sensoryFeedback(.impact, trigger: flips)
            .sensoryFeedback(.success, trigger: key, condition: CYHapticTransition.nonEmpty)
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
            return
        }
        turns += 6 + Int.random(in: 0...2)
        spinning = true
        withAnimation(.timingCurve(0.2, 0.62, 0.14, 1, duration: 2.2)) { angle = Double(turns * 360) + land }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(2200))
            spinning = false
            burst = UUID()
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
    private func flip() {
        guard context.enabled else { return }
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
                        Text(verbatim: top).font(.caption2.bold()).tracking(size * 0.02).minimumScaleFactor(0.5)
                        Image(systemName: "seal.fill").resizable().scaledToFit().frame(width: size * 0.3, height: size * 0.3).accessibilityHidden(true)
                        Text(verbatim: bottom).font(.caption2.bold()).tracking(size * 0.02).minimumScaleFactor(0.5)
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

/// MP `playkit-diceroll`. d6 full screen (`dz`): kicker → dice on the warm floor → sum → sub line → shake hint; the
/// whole floor is the tap target (no button). d6 inline (`dzi`): kicker → dice → sum → sub, 掷骰子 on the bar.
/// d20 (`d20`, skin qadark): title → meta (掷法 · DC · 加值) → the 3D D20 → total + result text, 掷 D20 / 继续 on the bar.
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
    /// d20 sits on the qadark stage: meta in `--sub` (shell skin).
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

    /// MP `.dz` / `.dzi` floor: the warm lit floor, or the look background in a theme.
    private var floor: AnyShapeStyle {
        if let look { return AnyShapeStyle(look.colors.bg.swiftUIColor) }
        return AnyShapeStyle(EllipticalGradient(stops: CYChanceKitPalette.diceFloorStops,
                                                center: UnitPoint(x: 0.5, y: context.inline ? 0.42 : 0.58),
                                                endRadiusFraction: 0.64))
    }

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
                            if !context.inline {
                                // MP `dz__sh`: the soft shadow under each die.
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
                subLine(values).font(.body).opacity(0.66).lineSpacing(5).frame(maxWidth: 360)
                // MP `dz__hint` (full screen only): 摇一摇手机 before the roll, 再摇一次 after it.
                if !context.inline {
                    Label(values.isEmpty ? LocalizedStringKey("playkit.coin.shakeHint") : LocalizedStringKey("playkit.dice.again"),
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
            .listRowBackground(Rectangle().fill(floor))
            .listRowInsets(EdgeInsets())
            .modifier(ChanceDiceTapTarget(fullScreen: !context.inline, enabled: context.enabled, roll: roll))
            .accessibilityIdentifier("playkit.dice.face")
            // MP 2026-11-10: 掷骰子也可以摇晃的 — full screen and inline both listen for a shake.
            .cyOnShake(enabled: context.enabled) { roll() }
            .onChange(of: values) { old, next in tumble(old: old, next: next) }
            .sensoryFeedback(.impact, trigger: rolls)
            .sensoryFeedback(.impact(weight: .medium), trigger: rolling, condition: CYHapticTransition.turnedOff)
        }
    }
    /// MP `values` observer: a fresh roll tumbles for 900 ms (`dz-roll`) before the sum shows; Reduce Motion skips it.
    private func tumble(old: [Int], next: [Int]) {
        guard !next.isEmpty, old != next, !reduceMotion else { return }
        rolling = true
        withAnimation(.timingCurve(0.3, 0.1, 0.3, 1, duration: 0.9)) { spin += 720 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            rolling = false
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
                HStack(spacing: 12) {
                    rollModeLabel
                    // MP `DC {{dc}}`, default 10.
                    Text(verbatim: "DC \(raw["dc"].integer ?? 10)")
                    Text("playkit.d20.modifier") + Text(verbatim: modifier >= 0 ? " +\(modifier)" : " \(modifier)")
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
            .onChange(of: context.busy) { _, busy in if busy, !rolled { d20Start = Date() } }
            .onChange(of: values) { old, next in land(old: old, next: next, twoDice: rollMode != "normal") }
            .sensoryFeedback(.success, trigger: values, condition: CYHapticTransition.nonEmpty)
        }
    }
    /// The settle runs 1.2 s (plus 0.6 s picking the kept die of two); MP shows the outcome once the die has landed.
    private func land(old: [Int], next: [Int], twoDice: Bool) {
        guard old.isEmpty, !next.isEmpty, d20Start != nil, !reduceMotion else { return }
        d20Start = Date()
        d20Held = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(twoDice ? 1800 : 1200))
            d20Held = false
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
        guard context.enabled else { return }
        rolls += 1
        context.submit("ROLL_DICE")
    }
}

/// MP full-screen `dz`: the floor itself is the roll button (`aria-label` 摇一摇手机，或点屏幕扔一次). Inline keeps
/// the bottom-bar 掷骰子 and a plain block.
private struct ChanceDiceTapTarget: ViewModifier {
    let fullScreen: Bool
    let enabled: Bool
    let roll: () -> Void
    @ViewBuilder func body(content: Content) -> some View {
        if fullScreen {
            content
                .contentShape(Rectangle())
                .onTapGesture { roll() }
                .accessibilityElement(children: .combine)
                .accessibilityHint(enabled ? Text("playkit.dice.tapHint") : Text(verbatim: ""))
                .accessibilityAddTraits(enabled ? .isButton : [])
                .accessibilityAction { roll() }
        } else {
            content.accessibilityElement(children: .combine)
        }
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

/// MP `playkit-random`: the deck sits on a coloured field that rotates blue / yellow / red by card position (in a
/// theme: look background / card / pop). Three cards fan out; drag left (or 换一张) for the next one, drag right (or
/// 就这张) to take it. A face-down card (「?」 · 还没翻开) asks the server to DRAW — the client picks a position, never
/// the content. An opened card shows its detail (这一关 · title · rule · body · 回到牌堆); the newest drawn card opens by itself.
@MainActor struct ChanceRandomKit: View {
    let context: GamesBKitContext
    @State private var active: Int?
    @State private var detail: Int?
    @State private var seenDrawn: Int?
    /// The top card's drag (MP `onMove`: the card follows at 30 %, sinks 2 %, tilts −2.2° → +4.8°).
    @State private var drag: CGFloat = 0
    @State private var opens = 0
    @ScaledMetric(relativeTo: .body) private var deckWidth: CGFloat = 214
    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var raw: PlayWireValue { context.segment }
    private var drawn: [PlayWireValue] { raw["drawn"].array ?? [] }
    /// MP `SWIPE_RATIO`: a drag past 22 % of the card width is a throw.
    static let swipeRatio: CGFloat = 0.22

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
                        fan(cards, current: current)
                            .frame(width: deckWidth, height: deckWidth * 430 / 270)
                            .padding(.trailing, deckWidth * 0.09)
                            .accessibilityIdentifier("playkit.random.deck")
                        HStack {
                            // MP 换一张 on the left, 就这张 on the right: the buttons point the way the cards move.
                            Button { next(cards.count, from: current) } label: {
                                Label("playkit.random.next", systemImage: "chevron.backward.2")
                            }
                            .disabled(cards.count < 2)
                            .accessibilityLabel(Text("playkit.random.next"))
                            .accessibilityIdentifier("playkit.random.nextCard")
                            Spacer(minLength: CYSpacing.md)
                            Button { open(cards[current]) } label: {
                                HStack(spacing: 4) { Text("playkit.random.pick"); Image(systemName: "chevron.forward.2") }
                            }
                            .disabled(!cards[current].opened && (!context.enabled || context.busy))
                            .accessibilityLabel(Text("playkit.random.pick"))
                            .accessibilityIdentifier("playkit.random.pickCard")
                        }
                        .buttonStyle(.borderless)
                        .font(.title3.weight(.heavy))
                        .frame(minHeight: 44)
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
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.95), value: current)
                }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: current)
        .sensoryFeedback(.impact(weight: .medium), trigger: opens)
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

    /// MP `dk__card--0/1/2`: the top card leans −2.2°, the next two step up and right, smaller.
    private func fan(_ cards: [Card], current: Int) -> some View {
        let visible = (0..<min(3, cards.count)).reversed().map { FanSlot(card: cards[(current + $0) % cards.count], position: $0) }
        let t = max(-1, min(1, drag / max(deckWidth, 1)))
        return ZStack {
            ForEach(visible) { slot in
                let position = slot.position
                cardFace(slot.card)
                    .scaleEffect(position == 0 ? 1 : (position == 1 ? 0.985 : 0.97))
                    .rotationEffect(.degrees(position == 0 ? -2.2 + Double(t) * 7 : (position == 1 ? 2 : 5.5)))
                    .offset(x: position == 0 ? t * deckWidth * 0.3 : deckWidth * (position == 1 ? 0.05 : 0.09),
                            y: position == 0 ? abs(t) * deckWidth * 0.032 : -deckWidth * (position == 1 ? 0.032 : 0.064))
                    .zIndex(Double(3 - position))
                    .accessibilityHidden(position != 0)
            }
        }
        .animation(reduceMotion ? nil : .timingCurve(0.5, 0.05, 0.25, 1, duration: 0.9), value: current)
        .gesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    drag = value.translation.width
                }
                .onEnded { _ in
                    let dx = drag
                    withAnimation(reduceMotion ? nil : .timingCurve(0.5, 0.05, 0.25, 1, duration: 0.35)) { drag = 0 }
                    if dx < -deckWidth * Self.swipeRatio { next(cards.count, from: current) }
                    else if dx > deckWidth * Self.swipeRatio { open(cards[current]) }
                }
        )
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
                .font(.caption2.weight(.bold)).tracking(1)
                .foregroundStyle(CYChanceKitPalette.cardDim(look))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(CYChanceKitPalette.cardTag(look), in: Capsule())
            Text(verbatim: card.title)
                .font(card.opened ? .title3.weight(.heavy) : .largeTitle.weight(.heavy))
                .lineLimit(3)
                .padding(.top, 13)
            if !card.body.isEmpty {
                Text(verbatim: card.body).font(.headline).lineLimit(5).lineSpacing(3).padding(.top, 9)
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(CYChanceKitPalette.cardInk(look))
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(CYChanceKitPalette.cardFace(look))
            .shadow(color: CYChanceKitPalette.cardShadow, radius: 24, y: 12))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(card) }
    }

    /// MP `dk__detail`: on the card paper — 这一关 pill, title, a short rule in the deck colour, body, 回到牌堆.
    private func detailSection(_ card: Card, theme: Color) -> some View {
        let face = CYChanceKitPalette.detailFace(look)
        let dim = CYChanceKitPalette.cardDim(look)
        return Section {
            VStack(alignment: .leading, spacing: 0) {
                Text("playkit.random.thisRound")
                    .font(.caption2.weight(.bold))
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
                Button { detail = nil } label: { Label("playkit.random.backToDeck", systemImage: "chevron.backward") }
                    .buttonStyle(.borderless)
                    .font(.body.bold())
                    .foregroundStyle(dim)
                    .frame(minHeight: 44)
                    .padding(.top, 22)
                    .accessibilityLabel(Text("playkit.random.backToDeck.a11y"))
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
