import SwiftUI
import CheinDesign
import CoreMotion
import UIKit

enum StudioKitActionKind: String, Equatable {
    case coinFlip
    case diceRoll
    case random
    case reaction
    case ballShake
    case quietHold
    case countdown
    case stopwatch

    init?(board: StudioKitBoard) {
        guard let kind = Self(rawValue: board.kind) else { return nil }

        let count = board.cards.count

        switch kind {
        case .coinFlip:
            guard count == 2 else { return nil }
        case .diceRoll:
            guard count == 6 else { return nil }
        case .random:
            guard (2...8).contains(count) else { return nil }
        case .reaction:
            guard count == 0, (300...10_000).contains(board.number) else {
                return nil
            }
        case .ballShake:
            guard count == 0, (3...24).contains(board.number) else {
                return nil
            }
        case .quietHold:
            guard count == 0, (2...15).contains(board.number) else {
                return nil
            }
        case .countdown:
            guard count == 0, (3...30).contains(board.number) else {
                return nil
            }
        case .stopwatch:
            guard count == 0, (2...30).contains(board.number) else {
                return nil
            }
        }

        if kind.isDraw {
            guard board.cards.indices.contains(board.number),
                  board.cards.allSatisfy({
                      !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  }) else {
                return nil
            }
        }

        self = kind
    }

    var isDraw: Bool {
        switch self {
        case .coinFlip, .diceRoll, .random:
            return true
        default:
            return false
        }
    }

    var supportsAlternative: Bool {
        !isDraw
    }
}

enum StudioKitActionAnswer: Equatable {
    case card(Int)
    case milliseconds(Int)
    case shake(Int)
    case tap(Int)
    case still(Int)
    case hold(Int)
    case accessible

    var encoded: [String] {
        switch self {
        case .card(let index):
            return [String(index)]
        case .milliseconds(let value):
            return ["ms", String(value)]
        case .shake(let count):
            return ["shake", String(count)]
        case .tap(let count):
            return ["tap", String(count)]
        case .still(let seconds):
            return ["still", String(seconds)]
        case .hold(let seconds):
            return ["hold", String(seconds)]
        case .accessible:
            return ["accessible", "4"]
        }
    }
}

struct StudioKitActionMotionMeter {
    enum Mode: Equatable {
        case shake
        case still
    }

    let mode: Mode

    private(set) var value = 0
    private(set) var disturbed = false

    private var previousTimestamp: TimeInterval?
    private var stillSince: TimeInterval?
    private var lastShake: TimeInterval?
    private var armed = false

    init(mode: Mode) {
        self.mode = mode
    }

    /// acceleration 使用去除重力后的加速度大小，单位为 g。
    /// rotation 使用角速度大小，单位为弧度每秒。
    @discardableResult
    mutating func ingest(
        timestamp: TimeInterval,
        acceleration: Double,
        rotation: Double
    ) -> Bool {
        guard timestamp.isFinite,
              timestamp >= 0,
              acceleration.isFinite,
              acceleration >= 0,
              rotation.isFinite,
              rotation >= 0 else {
            return false
        }

        if let previousTimestamp {
            guard timestamp > previousTimestamp else { return false }

            if timestamp - previousTimestamp > 0.25 {
                armed = false
                stillSince = nil

                if mode == .still {
                    value = 0
                    disturbed = true
                }
            }
        }

        previousTimestamp = timestamp

        switch mode {
        case .shake:
            if acceleration <= 0.28 {
                armed = true
            } else if acceleration >= 0.82, armed {
                armed = false

                if let lastShake, timestamp - lastShake < 0.30 {
                    return true
                }

                guard value < Int.max else { return false }
                lastShake = timestamp
                value += 1
            }

        case .still:
            if acceleration > 0.055 || rotation > 0.20 {
                stillSince = nil
                value = 0
                disturbed = true
            } else if let stillSince {
                let elapsed = timestamp - stillSince
                guard elapsed.isFinite,
                      elapsed >= 0,
                      elapsed < Double(Int.max) else {
                    return false
                }

                value = Int(elapsed)
                disturbed = false
            } else {
                stillSince = timestamp
                value = 0
                disturbed = false
            }
        }

        return true
    }
}

struct StudioKitActionRound {
    typealias Instant = ContinuousClock.Instant

    enum Phase: Equatable {
        case ready
        case revealing
        case waiting
        case signal
        case shaking
        case tapping
        case keepingStill
        case holding
        case countdown
        case stopwatch
        case patterns
        case finished(StudioKitActionAnswer)
        case failed(String)
    }

    private(set) var phase: Phase = .ready
    private(set) var runID: UUID?
    private(set) var progress = 0
    private(set) var elapsedSeconds = 0
    private(set) var disturbed = false

    private var goal = 0
    private var origin: Instant?
    private var lastInput: Instant?
    private var order: [Int] = []

    var target: Int? {
        guard phase == .patterns || phase == .countdown,
              order.indices.contains(progress) else {
            return nil
        }

        return order[progress]
    }

    var answer: StudioKitActionAnswer? {
        guard case .finished(let answer) = phase else { return nil }
        return answer
    }

    var remainingSeconds: Int {
        max(0, goal - elapsedSeconds)
    }

    var nextWake: Instant? {
        guard let origin else { return nil }

        switch phase {
        case .signal:
            return origin.advanced(
                by: .milliseconds(goal) + .nanoseconds(1)
            )
        case .holding:
            return origin.advanced(by: .seconds(elapsedSeconds + 1))
        case .countdown:
            if elapsedSeconds >= goal {
                return origin.advanced(
                    by: .seconds(goal) + .nanoseconds(1)
                )
            }

            return origin.advanced(by: .seconds(elapsedSeconds + 1))
        default:
            return nil
        }
    }

    @discardableResult
    mutating func begin(
        board: StudioKitBoard,
        alternative: Bool = false,
        at now: Instant
    ) -> Bool {
        guard phase == .ready,
              let kind = StudioKitActionKind(board: board),
              !alternative || kind.supportsAlternative else {
            return false
        }

        self = Self()
        goal = board.number
        runID = UUID()
        origin = now

        switch kind {
        case .coinFlip, .diceRoll, .random:
            phase = .revealing

        case .reaction:
            if alternative {
                beginPatterns()
            } else {
                phase = .waiting
            }

        case .ballShake:
            phase = alternative ? .tapping : .shaking

        case .quietHold:
            phase = alternative ? .holding : .keepingStill

        case .countdown:
            if alternative {
                beginPatterns()
            } else {
                order = Array(0..<4).shuffled()
                phase = .countdown
            }

        case .stopwatch:
            if alternative {
                beginPatterns()
            } else {
                phase = .stopwatch
            }
        }

        return true
    }

    mutating func reset() {
        self = Self()
    }

    mutating func interrupt() {
        switch phase {
        case .ready, .failed:
            return
        default:
            fail("挑战已中断，请回到前台后重新开始。")
        }
    }

    mutating func reveal(id: UUID) {
        guard runID == id, phase == .revealing else { return }
        finish(.card(goal))
    }

    mutating func showSignal(id: UUID, at now: Instant) {
        guard runID == id, phase == .waiting,
              let origin, now > origin else {
            return
        }

        self.origin = now
        phase = .signal
    }

    mutating func react(at now: Instant) {
        switch phase {
        case .waiting:
            fail("抢跑了！请等到信号亮起再点按。")

        case .signal:
            guard let origin else { return }

            let elapsed = origin.duration(to: now)

            guard elapsed <= .milliseconds(goal) else {
                fail("已超过反应时限，请再试一次。")
                return
            }

            guard let milliseconds = Self.milliseconds(elapsed) else {
                fail("未能取得有效的反应时间，请重试。")
                return
            }

            finish(.milliseconds(milliseconds))

        default:
            return
        }
    }

    mutating func stop(at now: Instant) {
        guard phase == .stopwatch, let origin else { return }

        guard let milliseconds = Self.milliseconds(
            origin.duration(to: now)
        ) else {
            fail("未能取得有效的计时结果，请重试。")
            return
        }

        finish(.milliseconds(milliseconds))
    }

    mutating func tap(at now: Instant) {
        guard phase == .tapping,
              let origin, now >= origin,
              acceptInput(at: now, interval: .milliseconds(240)) else {
            return
        }

        progress += 1

        if progress >= goal {
            finish(.tap(progress))
        }
    }

    mutating func choose(_ index: Int, at now: Instant) {
        guard phase == .patterns || phase == .countdown,
              let origin, now >= origin,
              let target,
              (0..<4).contains(index) else {
            return
        }

        let timed = phase == .countdown
        let elapsed = origin.duration(to: now)

        if timed, elapsed > .seconds(goal) {
            fail("时间到了，请重新点亮四个信号。")
            return
        }

        guard acceptInput(at: now, interval: .milliseconds(120)) else {
            return
        }

        guard index == target else {
            fail(timed ? "点错了信号，请再试一次。" : "图案不匹配，请重新辨认。")
            return
        }

        progress += 1

        guard progress == 4 else { return }

        if timed {
            guard let milliseconds = Self.milliseconds(elapsed) else {
                fail("未能取得有效的计时结果，请重试。")
                return
            }

            finish(.milliseconds(milliseconds))
        } else {
            finish(.accessible)
        }
    }

    mutating func advanceClock(id: UUID, at now: Instant) {
        guard runID == id, let origin, now >= origin else { return }

        let elapsed = origin.duration(to: now)

        switch phase {
        case .signal:
            if elapsed > .milliseconds(goal) {
                fail("已超过反应时限，请再试一次。")
            }

        case .countdown:
            if elapsed > .seconds(goal) {
                fail("时间到了，请重新点亮四个信号。")
                return
            }

            elapsedSeconds = Int(elapsed.components.seconds)

        case .holding:
            guard let seconds = Int(exactly: elapsed.components.seconds) else {
                fail("计时异常，请重新开始。")
                return
            }

            elapsedSeconds = seconds
            progress = seconds

            if seconds >= goal {
                finish(.hold(seconds))
            }

        default:
            return
        }
    }

    mutating func receiveMotion(
        _ meter: StudioKitActionMotionMeter,
        id: UUID
    ) {
        guard runID == id else { return }

        switch (phase, meter.mode) {
        case (.shaking, .shake):
            progress = meter.value

            if progress >= goal {
                finish(.shake(progress))
            }

        case (.keepingStill, .still):
            progress = meter.value
            disturbed = meter.disturbed

            if progress >= goal {
                finish(.still(progress))
            }

        default:
            return
        }
    }

    mutating func motionUnavailable(id: UUID) {
        guard runID == id,
              phase == .shaking || phase == .keepingStill else {
            return
        }

        fail("暂时无法取得有效的动作数据，请重试或选择点按替代方式。")
    }

    static func milliseconds(_ duration: Duration) -> Int? {
        guard duration > .zero else { return nil }

        let parts = duration.components

        // 回执只接受六位以内的正毫秒数。
        guard (0...999).contains(parts.seconds) else {
            return nil
        }

        let milliseconds = Int(parts.seconds) * 1_000
            + Int(parts.attoseconds / 1_000_000_000_000_000)

        return milliseconds > 0 ? milliseconds : nil
    }

    private mutating func beginPatterns() {
        order = Array(0..<4).shuffled()
        phase = .patterns
    }

    private mutating func acceptInput(
        at now: Instant,
        interval: Duration
    ) -> Bool {
        if let lastInput, lastInput.duration(to: now) < interval {
            return false
        }

        lastInput = now
        return true
    }

    private mutating func finish(_ answer: StudioKitActionAnswer) {
        runID = nil
        origin = nil
        phase = .finished(answer)
    }

    private mutating func fail(_ message: String) {
        runID = nil
        origin = nil
        phase = .failed(message)
    }
}

@MainActor
struct StudioKitAction: View {
    let board: StudioKitBoard
    let submit: ([String]) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    @State private var round = StudioKitActionRound()

    private var now: ContinuousClock.Instant {
        ContinuousClock().now
    }

    private var canInteract: Bool {
        scenePhase == .active && isEnabled
    }

    var body: some View {
        let token = round.runID

        VStack(spacing: 18) {
            if let kind = StudioKitActionKind(board: board) {
                content(for: kind)
            } else {
                Label("题目数据异常，暂时无法开始。", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .buttonStyle(.cheinPrimary)
        .controlSize(.large)
        .disabled(scenePhase != .active)
        .task(id: token) {
            guard let token else { return }
            await run(token)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { round.interrupt() }
        }
        .onChange(of: isEnabled) { _, enabled in
            if !enabled, round.runID != nil { round.interrupt() }
        }
        .onChange(of: round.phase) { _, phase in
            announce(phase)
        }
        .onChange(of: round.target) { _, target in
            guard let target,
                  StudioKitActionSymbol.all.indices.contains(target),
                  scenePhase == .active else {
                return
            }

            let name = StudioKitActionSymbol.all[target].name
            let instruction = round.phase == .patterns
                ? "请选择\(name)"
                : "\(name)信号已亮起"

            UIAccessibility.post(notification: .announcement, argument: instruction)
        }
        .onDisappear {
            round.interrupt()
        }
    }

    @ViewBuilder
    private func content(for kind: StudioKitActionKind) -> some View {
        if kind.isDraw {
            drawContent(for: kind)
        }

        switch round.phase {
        case .ready:
            if !kind.isDraw {
                readyContent(for: kind)
            }

        case .revealing:
            Text(revealInstruction(for: kind))
                .font(.headline)
                .foregroundStyle(.secondary)

        case .waiting, .signal:
            reactionContent

        case .shaking:
            progressContent(
                title: "轻轻摇动手机",
                unit: "次",
                symbol: "iphone.radiowaves.left.and.right"
            )

            Text("握稳手机，小幅度摇动，每次摇动后稍作停顿。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            cancelButton

        case .tapping:
            progressContent(
                title: "点按替代方式",
                unit: "次",
                symbol: "hand.tap.fill"
            )

            Button {
                guard canInteract else { return }
                round.tap(at: now)
            } label: {
                Label("点按计数", systemImage: "hand.tap")
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
            .accessibilityValue("已完成\(round.progress)次，共\(board.number)次")

            Text("每次点按计一次，请逐次点按。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            cancelButton

        case .keepingStill:
            progressContent(
                title: "保持设备静止",
                unit: "秒",
                symbol: "iphone"
            )

            if round.disturbed {
                Label("检测到晃动，已重新计时。", systemImage: "arrow.counterclockwise")
                    .foregroundStyle(.orange)
            } else {
                Text("可将手机平放在稳定的桌面上。")
                    .foregroundStyle(.secondary)
            }

            cancelButton

        case .holding:
            progressContent(
                title: "无障碍点按计时",
                unit: "秒",
                symbol: "hourglass"
            )

            Text("计时进行中，无需持续按住或保持设备静止。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            cancelButton

        case .countdown, .patterns:
            sequenceContent

        case .stopwatch:
            Image(systemName: "stopwatch.fill")
                .font(.system(size: 60)) // native-ok: game glyph sized to its tile, not reading text (city-play port)
                .foregroundStyle(CheinColor.accent)
                .accessibilityHidden(true)

            Text("目标 \(board.number) 秒")
                .font(.title2.bold())

            Text("正在计时，凭感觉按停。")
                .foregroundStyle(.secondary)

            Button {
                guard canInteract else { return }
                round.stop(at: now)
            } label: {
                Label("按停", systemImage: "stop.fill")
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
            .tint(.red)

            cancelButton

        case .finished(let answer):
            resultContent(answer, kind: kind)

        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle")
                .font(.headline)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)

            Button("重新尝试") {
                guard canInteract else { return }
                round.reset()
            }

            if kind.supportsAlternative {
                alternativeButton(for: kind, retry: true)
            }
        }
    }

    @ViewBuilder
    private func readyContent(for kind: StudioKitActionKind) -> some View {
        switch kind {
        case .reaction:
            Label("反应挑战", systemImage: "bolt.fill")
                .font(.title2.bold())

            Text("准备后等待信号亮起，在 \(board.number) 毫秒内点按。提前点按会抢跑。")

            startButton("准备", symbol: "hand.point.up.left.fill")

        case .ballShake:
            Label("摇动 \(board.number) 次", systemImage: "iphone.radiowaves.left.and.right")
                .font(.title2.bold())

            Text("先握稳手机，确认周围有足够空间。轻轻摇动即可，无需用力挥动。")
                .foregroundStyle(.secondary)

            startButton("开始感应摇动", symbol: "waveform.path")

        case .quietHold:
            Label("静止 \(board.number) 秒", systemImage: "iphone")
                .font(.title2.bold())

            Text("开始后保持手机静止，检测到晃动会重新计时。")
                .foregroundStyle(.secondary)

            startButton("开始静止感应", symbol: "play.fill")

        case .countdown:
            Label("限时 \(board.number) 秒", systemImage: "timer")
                .font(.title2.bold())

            Text("在时限内依次点按四个亮起的信号。每次只会亮起一个。")

            startButton("开始点亮信号", symbol: "play.fill")

        case .stopwatch:
            Label("目标 \(board.number) 秒", systemImage: "stopwatch")
                .font(.title2.bold())

            Text("开始后将隐藏时间，在你认为到达目标时按停。")

            startButton("开始计时", symbol: "play.fill")

        case .coinFlip, .diceRoll, .random:
            EmptyView()
        }

        if kind.supportsAlternative {
            alternativeButton(for: kind, retry: false)
        }
    }

    private func startButton(_ title: String, symbol: String) -> some View {
        Button {
            begin(alternative: false)
        } label: {
            Label(title, systemImage: symbol)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    @ViewBuilder
    private func alternativeButton(
        for kind: StudioKitActionKind,
        retry: Bool
    ) -> some View {
        VStack(spacing: 6) {
            Button {
                guard canInteract else { return }

                if retry {
                    guard case .failed = round.phase else { return }
                    round.reset()
                }

                begin(alternative: true)
            } label: {
                switch kind {
                case .ballShake:
                    Label("替代方式：逐次点按", systemImage: "hand.tap")

                case .quietHold:
                    Label("替代方式：点按开始计时", systemImage: "hand.tap")

                case .reaction, .countdown, .stopwatch:
                    Label("无计时替代：辨认图案", systemImage: "square.grid.2x2")

                case .coinFlip, .diceRoll, .random:
                    EmptyView()
                }
            }
            .buttonStyle(.cheinSecondary)

            switch kind {
            case .ballShake:
                Text("无需动作感应，手动点按 \(board.number) 次。")
            case .quietHold:
                Text("无需动作感应，点按后等待 \(board.number) 秒。")
            case .reaction, .countdown, .stopwatch:
                Text("不限时，依次辨认四个不同的图案。")
            case .coinFlip, .diceRoll, .random:
                EmptyView()
            }
        }
        .font(.subheadline)
    }

    private func drawContent(for kind: StudioKitActionKind) -> some View {
        let revealing = round.phase == .revealing
        let ready = round.phase == .ready

        let index: Int? = {
            if case .finished(.card(let index)) = round.phase {
                return index
            }
            return nil
        }()

        return VStack(spacing: 14) {
            StudioKitActionDraw(
                kind: kind,
                revealing: revealing,
                index: index
            )
            .contentShape(Rectangle())
            .onTapGesture { // native-ok: tap position is game input on a drawing surface (city-play port)
                guard ready else { return }
                begin(alternative: false)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        guard ready, canInteract else { return }

                        switch kind {
                        case .coinFlip:
                            if value.translation.height < -36 {
                                begin(alternative: false)
                            }
                        case .diceRoll:
                            if abs(value.translation.width) > 36 {
                                begin(alternative: false)
                            }
                        default:
                            break
                        }
                    }
            )
            .accessibilityHidden(true)

            if ready {
                switch kind {
                case .coinFlip:
                    Text("向上轻扫硬币，或点按下方按钮。")
                        .foregroundStyle(.secondary)
                    startButton("抛起硬币", symbol: "arrow.up.circle.fill")

                case .diceRoll:
                    Text("向左或向右轻扫骰子，或点按下方按钮。")
                        .foregroundStyle(.secondary)
                    startButton("掷出骰子", symbol: "dice.fill")

                case .random:
                    Text("点按卡背或下方按钮，揭晓本次卡片。")
                        .foregroundStyle(.secondary)
                    startButton("翻开卡片", symbol: "rectangle.portrait.on.rectangle.portrait")

                default:
                    EmptyView()
                }
            }
        }
    }

    private func revealInstruction(for kind: StudioKitActionKind) -> String {
        switch kind {
        case .coinFlip:
            return "硬币正在落下…"
        case .diceRoll:
            return "骰子正在滚动…"
        case .random:
            return "正在翻开卡片…"
        default:
            return ""
        }
    }

    private var reactionContent: some View {
        let lit = round.phase == .signal

        return VStack(spacing: 14) {
            Text("目标 \(board.number) 毫秒以内")
                .font(.headline)

            Button {
                guard canInteract else { return }
                round.react(at: now)
            } label: {
                VStack(spacing: 12) {
                    Image(systemName: lit ? "bolt.fill" : "hourglass")
                        .font(.system(size: 42)) // native-ok: game glyph sized to its tile, not reading text (city-play port)
                        .accessibilityHidden(true)

                    Text(lit ? "现在点！" : "等待信号")
                        .font(.title2.bold())
                }
                .frame(maxWidth: .infinity, minHeight: 140)
                .contentShape(Rectangle())
            }
            .tint(lit ? .green : .indigo)
            .accessibilityLabel(lit ? "信号已亮，立即点按" : "等待信号，请勿提前点按")
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard canInteract else { return }

                        if round.phase == .waiting || round.phase == .signal {
                            round.react(at: now)
                        }
                    }
            )

            Text(lit ? "点按亮起的信号" : "提前点按将需要重试")
                .foregroundStyle(.secondary)

            cancelButton
        }
    }

    private func progressContent(
        title: String,
        unit: String,
        symbol: String
    ) -> some View {
        VStack(spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)

            Text("\(round.progress) / \(board.number) \(unit)")
                .font(.largeTitle.bold())
                .monospacedDigit()
                .accessibilityLabel("已完成\(round.progress)\(unit)，目标\(board.number)\(unit)")

            ProgressView(
                value: Double(min(round.progress, board.number)),
                total: Double(board.number)
            )
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var sequenceContent: some View {
        let timed = round.phase == .countdown

        if let target = round.target,
           StudioKitActionSymbol.all.indices.contains(target) {
            let symbol = StudioKitActionSymbol.all[target]

            VStack(spacing: 12) {
                if timed {
                    Text("剩余 \(round.remainingSeconds) 秒")
                        .font(.title2.bold())
                        .monospacedDigit()

                    Text("点按亮起的\(symbol.name)")
                        .font(.headline)
                } else {
                    Text("无计时图案辨认")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Label("请选择\(symbol.name)", systemImage: symbol.image)
                        .font(.title2.bold())
                }

                Text("已完成 \(round.progress) / 4")
                    .monospacedDigit()

                Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                    ForEach(0..<2, id: \.self) { row in
                        GridRow {
                            ForEach(0..<2, id: \.self) { column in
                                sequenceButton(
                                    index: row * 2 + column,
                                    target: target,
                                    timed: timed
                                )
                            }
                        }
                    }
                }

                cancelButton
            }
        } else {
            Text("信号状态异常，请重新开始。")
            cancelButton
        }
    }

    @ViewBuilder
    private func sequenceButton(
        index: Int,
        target: Int,
        timed: Bool
    ) -> some View {
        if StudioKitActionSymbol.all.indices.contains(index) {
            let symbol = StudioKitActionSymbol.all[index]
            let lit = !timed || target == index

            Button {
                guard canInteract,
                      round.target == target,
                      !timed || index == target else {
                    return
                }

                round.choose(index, at: now)
            } label: {
                VStack(spacing: 8) {
                    Image(systemName: symbol.image)
                        .font(.title)
                        .accessibilityHidden(true)

                    Text(symbol.name)
                        .font(.headline)

                    if timed {
                        Text(lit ? "已亮起" : "等待")
                            .font(.caption)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 88)
                .contentShape(Rectangle())
            }
            .tint(lit ? CheinColor.accent : Color.gray)
            .disabled(!lit)
            .accessibilityLabel(
                timed
                    ? "\(symbol.name)，\(lit ? "已亮起" : "未亮起")"
                    : symbol.name
            )
        }
    }

    @ViewBuilder
    private func resultContent(
        _ answer: StudioKitActionAnswer,
        kind: StudioKitActionKind
    ) -> some View {
        VStack(spacing: 12) {
            switch answer {
            case .card(let index):
                if board.cards.indices.contains(index),
                   index == board.number {
                    Text("揭晓结果")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Text(verbatim: board.cards[index])
                        .font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
                }

            case .milliseconds(let milliseconds):
                Text(kind == .reaction ? "反应时间" : "实际用时")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text("\(milliseconds) 毫秒")
                    .font(.title.bold())
                    .monospacedDigit()

                if kind == .stopwatch {
                    Text("目标 \(board.number) 秒")
                        .foregroundStyle(.secondary)
                }

            case .shake(let count):
                Label("已感应 \(count) 次摇动", systemImage: "waveform.path")
                    .font(.title3.bold())

            case .tap(let count):
                Label("替代方式已点按 \(count) 次", systemImage: "hand.tap.fill")
                    .font(.title3.bold())

            case .still(let seconds):
                Label("已连续静止 \(seconds) 秒", systemImage: "iphone")
                    .font(.title3.bold())

            case .hold(let seconds):
                Label("替代计时已达 \(seconds) 秒", systemImage: "hourglass")
                    .font(.title3.bold())

            case .accessible:
                Label("已辨认四个图案", systemImage: "square.grid.2x2.fill")
                    .font(.title3.bold())

                Text("无计时替代方式")
                    .foregroundStyle(.secondary)
            }

            StudioKitActionSubmitButton {
                guard canInteract,
                      round.answer == answer,
                      StudioKitActionKind(board: board) == kind else {
                    return
                }

                if case .card(let index) = answer {
                    guard kind.isDraw,
                          board.cards.indices.contains(index),
                          index == board.number else {
                        return
                    }
                }

                submit(answer.encoded)
            }

            if !kind.isDraw {
                Button("重新挑战") {
                    guard canInteract, round.answer == answer else { return }
                    round.reset()
                }
                .buttonStyle(.cheinSecondary)
            }
        }
    }

    private var cancelButton: some View {
        Button("取消并重新选择") {
            guard canInteract, round.runID != nil else { return }
            round.reset()
        }
        .buttonStyle(.cheinSecondary)
    }

    private func begin(alternative: Bool) {
        guard canInteract else { return }
        round.begin(board: board, alternative: alternative, at: now)
    }

    private func isLive(_ id: UUID) -> Bool {
        !Task.isCancelled
            && canInteract
            && round.runID == id
    }

    private func run(_ id: UUID) async {
        guard isLive(id) else { return }

        let clock = ContinuousClock()

        do {
            switch round.phase {
            case .revealing:
                let delay: Duration = reduceMotion
                    ? .milliseconds(180)
                    : .milliseconds(850)

                try await clock.sleep(for: delay)
                guard isLive(id) else { return }
                round.reveal(id: id)
                return

            case .waiting:
                let delay = Int.random(in: 1_500...4_000)
                try await clock.sleep(for: .milliseconds(delay))
                guard isLive(id) else { return }
                round.showSignal(id: id, at: clock.now)

            case .shaking:
                try await monitorMotion(id: id, mode: .shake)
                return

            case .keepingStill:
                try await monitorMotion(id: id, mode: .still)
                return

            case .holding, .countdown:
                break

            default:
                return
            }

            while isLive(id), let deadline = round.nextWake {
                try await clock.sleep(until: deadline)
                guard isLive(id) else { return }
                round.advanceClock(id: id, at: clock.now)
            }
        } catch is CancellationError {
            return
        } catch {
            guard isLive(id) else { return }
            round.interrupt()
        }
    }

    private func monitorMotion(
        id: UUID,
        mode: StudioKitActionMotionMeter.Mode
    ) async throws {
        guard isLive(id) else { return }

        guard let description = Bundle.main.object(
            forInfoDictionaryKey: "NSMotionUsageDescription"
        ) as? String,
        !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            round.motionUnavailable(id: id)
            return
        }

        let manager = CMMotionManager()

        guard manager.isDeviceMotionAvailable else {
            round.motionUnavailable(id: id)
            return
        }

        manager.deviceMotionUpdateInterval = 1.0 / 50.0
        manager.startDeviceMotionUpdates()

        defer {
            manager.stopDeviceMotionUpdates()
        }

        let clock = ContinuousClock()
        var meter = StudioKitActionMotionMeter(mode: mode)
        var lastSampleTime: TimeInterval?
        var lastReceived = clock.now
        let deadline = lastReceived.advanced(by: .seconds(120))

        while isLive(id) {
            try await clock.sleep(for: .milliseconds(20))
            guard isLive(id) else { return }

            let current = clock.now

            guard current < deadline, lastReceived.duration(to: current) < .seconds(2) else {
                round.motionUnavailable(id: id)
                return
            }

            guard let sample = manager.deviceMotion else { continue }

            let timestamp = sample.timestamp

            guard timestamp.isFinite, timestamp >= 0 else {
                round.motionUnavailable(id: id)
                return
            }

            if let lastSampleTime {
                if timestamp == lastSampleTime {
                    continue
                }

                guard timestamp > lastSampleTime else {
                    round.motionUnavailable(id: id)
                    return
                }
            }

            let acceleration = sample.userAcceleration
            let rotation = sample.rotationRate

            let accelerationMagnitude = (
                acceleration.x * acceleration.x
                    + acceleration.y * acceleration.y
                    + acceleration.z * acceleration.z
            ).squareRoot()

            let rotationMagnitude = (
                rotation.x * rotation.x
                    + rotation.y * rotation.y
                    + rotation.z * rotation.z
            ).squareRoot()

            guard meter.ingest(
                timestamp: timestamp,
                acceleration: accelerationMagnitude,
                rotation: rotationMagnitude
            ) else {
                round.motionUnavailable(id: id)
                return
            }

            lastReceived = current
            lastSampleTime = timestamp

            if round.progress != meter.value || round.disturbed != meter.disturbed {
                round.receiveMotion(meter, id: id)
            }
        }
    }

    private func announce(_ phase: StudioKitActionRound.Phase) {
        guard scenePhase == .active else { return }

        let message: String

        switch phase {
        case .signal:
            message = "信号已亮，立即点按"
        case .failed(let reason):
            message = reason
        case .finished(.card(let index)):
            guard board.cards.indices.contains(index) else { return }
            message = "揭晓结果，\(board.cards[index])。请提交结果。"
        case .finished(.milliseconds(let value)):
            message = "实际用时\(value)毫秒。请提交结果。"
        case .finished:
            message = "挑战操作已完成，请提交结果。"
        default:
            return
        }

        UIAccessibility.post(notification: .announcement, argument: message)
    }
}

private struct StudioKitActionSymbol {
    let name: String
    let image: String

    static let all = [
        Self(name: "圆形", image: "circle.fill"),
        Self(name: "三角形", image: "triangle.fill"),
        Self(name: "正方形", image: "square.fill"),
        Self(name: "星形", image: "star.fill")
    ]
}

@MainActor
private struct StudioKitActionDraw: View {
    let kind: StudioKitActionKind
    let revealing: Bool
    let index: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var moving: Bool {
        revealing && !reduceMotion
    }

    var body: some View {
        Group {
            switch kind {
            case .coinFlip:
                coin

            case .diceRoll:
                die

            case .random:
                card

            default:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, minHeight: 172)
        .animation(
            moving ? .easeOut(duration: 0.78) : nil,
            value: moving
        )
    }

    private var coin: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [.yellow, .orange],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .strokeBorder(Color.brown.opacity(0.65), lineWidth: 4)
                .padding(7)

            if let index {
                Image(systemName: index == 0 ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 48)) // native-ok: game glyph sized to its tile, not reading text (city-play port)
                    .foregroundStyle(Color.brown)
            } else {
                Image(systemName: "questionmark")
                    .font(.system(size: 44, weight: .bold)) // native-ok: game glyph sized to its tile, not reading text (city-play port)
                    .foregroundStyle(Color.brown)
            }
        }
        .frame(width: 116, height: 116)
        .rotation3DEffect(
            .degrees(moving ? 1_080 : 0),
            axis: (x: 1, y: 0, z: 0)
        )
        .offset(y: moving ? -18 : 0)
    }

    private var die: some View {
        Group {
            if let index, (0..<6).contains(index) {
                Image(systemName: "die.face.\(index + 1).fill")
            } else {
                Image(systemName: "dice.fill")
            }
        }
        .font(.system(size: 102)) // native-ok: game glyph sized to its tile, not reading text (city-play port)
        .foregroundStyle(CheinColor.accent)
        .rotationEffect(.degrees(moving ? 720 : 0))
        .rotation3DEffect(
            .degrees(moving ? 360 : 0),
            axis: (x: 0.7, y: 1, z: 0)
        )
        .scaleEffect(moving ? 0.86 : 1)
    }

    private var card: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(CheinColor.accent.opacity(0.15))
                .rotationEffect(.degrees(-9))
                .offset(x: -8)

            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(CheinColor.accent.opacity(0.28))
                .rotationEffect(.degrees(8))
                .offset(x: 8)

            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(CheinColor.accent)

                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.75), lineWidth: 2)
                    .padding(7)

                Image(systemName: index == nil ? "questionmark.diamond.fill" : "sparkles")
                    .font(.system(size: 42)) // native-ok: game glyph sized to its tile, not reading text (city-play port)
                    .foregroundStyle(.white)
            }
            .rotation3DEffect(
                .degrees(moving ? 180 : 0),
                axis: (x: 0, y: 1, z: 0)
            )
        }
        .frame(width: 108, height: 146)
    }
}

@MainActor
private struct StudioKitActionSubmitButton: View {
    let action: () -> Void

    @State private var locked = true

    var body: some View {
        Button {
            guard !locked else { return }
            locked = true
            action()
        } label: {
            Label("提交结果", systemImage: "checkmark.circle.fill")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .disabled(locked)
        .task(id: locked) {
            guard locked else { return }

            do {
                try await Task.sleep(for: .milliseconds(500))
                try Task.checkCancellation()
                locked = false
            } catch {
                return
            }
        }
    }
}
