#if canImport(UIKit)
import CheinDesign
import SwiftUI
import UIKit

// studio2-games · the black stage. Five games can be played on it without a server: 抛硬币, 掷骰子, 反应挑战, 刮刮卡 and
// 顺序排列 (ported from the spec's previews). Every other game shows its icon and hint. Each gesture has a button or a
// VoiceOver action next to it; Reduce Motion drops the spins. No sound.

struct Studio2GamesStage: View {
    let game: Studio2GamesGame
    /// 刮刮卡 in 试一下: the author's own text under the scratch layer.
    var scratchText: String?
    @Environment(\.cheinLang) private var lang

    /// Games that run on the stage.
    static let live: Set<String> = ["coinFlip", "diceRoll", "reaction", "scratchCard", "sort"]

    var body: some View {
        Group {
            switch game.id {
            case "coinFlip": Studio2GamesCoin()
            case "diceRoll": Studio2GamesDice()
            case "reaction": Studio2GamesReaction()
            case "scratchCard": Studio2GamesScratch(text: scratchText ?? s2g("信在邮筒里", "The letter is in the postbox").text(lang))
            case "sort": Studio2GamesMiniSort()
            default: Studio2GamesStageHint(game: game)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Icon and one-line hint for a game the stage cannot run.
private struct Studio2GamesStageHint: View {
    let game: Studio2GamesGame
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .largeTitle) private var side: CGFloat = 64

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: game.symbol)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
                .accessibilityHidden(true)
            if !game.hint.text(lang).isEmpty {
                Text(game.hint.text(lang))
                    .font(.chein(.subhead))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 34)
        .accessibilityElement(children: .combine)
    }
}

/// A metal medal face (grey only).
private struct Studio2GamesMedal: View {
    let mark: String
    @ScaledMetric(relativeTo: .largeTitle) private var side: CGFloat = 118

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [.white, Color(white: 0.86), Color(white: 0.6), Color(white: 0.8), Color(white: 0.48)], center: UnitPoint(x: 0.32, y: 0.26), startRadius: 0, endRadius: side * 0.75))
            .overlay(Circle().inset(by: side * 0.09).stroke(Color.black.opacity(0.3), lineWidth: 1.5))
            .overlay(Text(mark).font(.chein(.largeTitle, weight: .heavy)).fontDesign(.serif).foregroundStyle(Color(white: 0.2)))
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(0.5), radius: 11, y: 8)
    }
}

/// Shows the front while the coin faces the viewer and the back once it has turned past 90°.
private struct Studio2GamesCoinFace: ViewModifier, Animatable {
    var angle: Double
    var back: Bool
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let facing = cos((angle + (back ? 180 : 0)) * .pi / 180) > 0
        return content
            .rotation3DEffect(.degrees(back ? 180 : 0), axis: (x: 1, y: 0, z: 0))
            .opacity(facing ? 1 : 0)
            .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0))
    }
}

private struct Studio2GamesCoin: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var angle = 0.0
    @State private var flips = 0

    private var heads: Bool { Int((angle / 180).rounded()) % 2 == 0 }

    var body: some View {
        Button(action: flip) {
            ZStack {
                Studio2GamesMedal(mark: "城").modifier(Studio2GamesCoinFace(angle: angle, back: false))
                Studio2GamesMedal(mark: "瘾").modifier(Studio2GamesCoinFace(angle: angle, back: true))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s2g("抛硬币", "Flip the coin").text(lang))
        .accessibilityValue(flips == 0 ? "" : (heads ? s2g("正面", "Heads") : s2g("反面", "Tails")).text(lang))
        .sensoryFeedback(.impact(weight: .medium), trigger: flips)
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            flip()
        }
    }

    private func flip() {
        let turn = 360.0 * 4 + (Bool.random() ? 180 : 0)
        if reduceMotion {
            angle += turn
        } else {
            withAnimation(.timingCurve(0.2, 0.7, 0.2, 1, duration: 1.1)) { angle += turn }
        }
        flips += 1
    }
}

private struct Studio2GamesDice: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .largeTitle) private var side: CGFloat = 92
    @State private var value = 5
    @State private var spin = 0.0
    @State private var rolls = 0

    private static let pips: [Int: [Int]] = [1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]]

    var body: some View {
        Button(action: roll) {
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(0..<3, id: \.self) { r in
                    GridRow {
                        ForEach(0..<3, id: \.self) { c in
                            Circle()
                                .fill(Color.black.opacity(Self.pips[value, default: []].contains(r * 3 + c) ? 1 : 0))
                                .frame(width: side * 0.16, height: side * 0.16)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                }
            }
            .padding(side * 0.12)
            .frame(width: side, height: side)
            .background(LinearGradient(colors: [.white, Color(white: 0.86)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: side * 0.18, style: .continuous))
            .rotationEffect(.degrees(spin))
            .shadow(color: .black.opacity(0.5), radius: 12, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s2g("掷骰子", "Roll the dice").text(lang))
        .accessibilityValue(rolls == 0 ? "" : "\(value)")
        .sensoryFeedback(.impact(weight: .heavy), trigger: rolls)
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            roll()
        }
    }

    private func roll() {
        let next = Int.random(in: 1...6)
        if reduceMotion {
            value = next
        } else {
            withAnimation(.timingCurve(0.2, 0.75, 0.2, 1, duration: 1.0)) { spin += 720 + Double(90 * Int.random(in: 0...3)) }
            Task { @MainActor in
                for _ in 0..<5 {
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    value = Int.random(in: 1...6)
                }
                value = next
            }
        }
        rolls += 1
    }
}

private struct Studio2GamesReaction: View {
    private enum Step: Equatable { case idle, waiting, go, early, result(Int) }
    @Environment(\.cheinLang) private var lang
    @State private var step: Step = .idle
    @State private var shown = Date()
    @State private var wait: Task<Void, Never>?

    var body: some View {
        Button(action: tap) {
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(step == .go ? Color.black : Color.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(step == .go ? Color.white : Color(white: 0.11))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: step)
        .onDisappear { wait?.cancel() }
    }

    private var title: String {
        switch step {
        case .idle: s2g("点一下开始", "Tap to start").text(lang)
        case .waiting: s2g("等它变白", "Wait for white").text(lang)
        case .go: s2g("点！", "Tap!").text(lang)
        case .early: s2g("太早了，再来", "Too soon, again").text(lang)
        case .result(let ms): s2g("\(ms) 毫秒", "\(ms) ms").text(lang)
        }
    }

    private func tap() {
        switch step {
        case .idle, .early, .result:
            step = .waiting
            wait?.cancel()
            wait = Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64.random(in: 900_000_000...2_500_000_000))
                guard !Task.isCancelled else { return }
                shown = Date()
                step = .go
            }
        case .waiting:
            wait?.cancel()
            step = .early
        case .go:
            step = .result(Int(Date().timeIntervalSince(shown) * 1000))
        }
    }
}

private struct Studio2GamesScratch: View {
    let text: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 236
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 112
    @State private var strokes: [[CGPoint]] = []
    @State private var touched = Set<Int>()
    @State private var revealed = false

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white)
                Text(text)
                    .font(.chein(.title3, weight: .semibold))
                    .fontDesign(.serif)
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .accessibilityHidden(!revealed)
                if !revealed { cover }
            }
            .frame(width: width, height: height)
            if !revealed {
                Button(s2g("刮开", "Scratch").text(lang)) { reveal() }
                    .font(.chein(.footnote, weight: .semibold))
                    .buttonStyle(.bordered) // default-ok: white on the dark stage
                    .buttonBorderShape(.capsule)
                    .tint(.white)
            }
        }
        .sensoryFeedback(.success, trigger: revealed)
    }

    private var cover: some View {
        LinearGradient(colors: [Color(white: 0.79), Color(white: 0.93), Color(white: 0.67)], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay(Text(s2g("刮开看看", "Scratch here").text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(Color.black.opacity(0.4)))
            .mask {
                Canvas { ctx, size in
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                    ctx.blendMode = .clear
                    for line in strokes {
                        var path = Path()
                        path.addLines(line)
                        ctx.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 34, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if value.translation == .zero || strokes.isEmpty { strokes.append([value.location]) } else { strokes[strokes.count - 1].append(value.location) }
                        // 8 × 4 cells; clear the layer once most of it is scratched.
                        let col = min(7, max(0, Int(value.location.x / width * 8)))
                        let row = min(3, max(0, Int(value.location.y / height * 4)))
                        touched.insert(row * 8 + col)
                        if touched.count >= 20 { reveal() }
                    }
                    .onEnded { _ in strokes.append([]) }
            )
            .accessibilityElement()
            .accessibilityLabel(s2g("刮开看看", "Scratch here").text(lang))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { reveal() }
    }

    private func reveal() {
        if reduceMotion { revealed = true } else { withAnimation(.easeOut(duration: 0.4)) { revealed = true } }
    }
}

/// 顺序排列 on the stage: drag a row onto another, or tap two rows to swap them. Turns white once it is right.
private struct Studio2GamesMiniSort: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rows: [CheinCopy] = [s2g("傍晚", "Evening"), s2g("清晨", "Morning"), s2g("中午", "Noon")]
    @State private var held: Int?
    private let right = ["清晨", "中午", "傍晚"]

    private var solved: Bool { rows.map(\.zh) == right }

    var body: some View {
        VStack(spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.element.zh) { index, row in
                Button { tap(index) } label: {
                    HStack {
                        Text(row.text(lang)).font(.chein(.subhead, weight: .semibold))
                        Spacer(minLength: 0)
                        Image(systemName: "line.3.horizontal").accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: CheinHit.minimum)
                    .foregroundStyle(solved ? Color.black : Color.white)
                    .background(solved ? Color.white : (held == index ? Color(white: 0.3) : Color(white: 0.17)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .draggable(row.zh)
                .dropDestination(for: String.self) { items, _ in
                    guard let from = rows.firstIndex(where: { $0.zh == items.first }) else { return false }
                    move(from, to: index)
                    return true
                }
                .accessibilityLabel(row.text(lang))
                .accessibilityValue(s2g("第 \(index + 1) 项，共 \(rows.count) 项", "\(index + 1) of \(rows.count)").text(lang))
                .accessibilityAction(named: Text(s2g("上移", "Move up").text(lang))) { if index > 0 { move(index, to: index - 1) } }
                .accessibilityAction(named: Text(s2g("下移", "Move down").text(lang))) { if index < rows.count - 1 { move(index, to: index + 1) } }
            }
        }
        .frame(maxWidth: 232)
        .sensoryFeedback(.success, trigger: solved) { _, now in now }
    }

    private func tap(_ index: Int) {
        guard let first = held else { held = index; return }
        held = nil
        guard first != index else { return }
        if reduceMotion { rows.swapAt(first, index) } else { withAnimation(.snappy) { rows.swapAt(first, index) } }
    }

    private func move(_ from: Int, to: Int) {
        held = nil
        let item = rows.remove(at: from)
        if reduceMotion { rows.insert(item, at: to) } else { withAnimation(.snappy) { rows.insert(item, at: to) } }
    }
}
#endif
