import SwiftUI

// Template 3 · sensors (compass, ballshake, shout, quiethold).
// Apple reference: Fitness workout (one big live value + Gauge), Compass app (heading readout).
// Logic is `PlayKitSensorChallengeView`'s, unchanged: the same `PlayKitSensorStageModel`
// (calibrate → START_CHALLENGE review → run → measured → SUBMIT_*), the same Core run
// machines and payloads. Only the drawing changes; the primary action goes to the bottom bar.
// G8: content, order and copy follow MP `playkit-{ballshake,quiethold,shout,compass}` (docs/parity-g8/kits-parts/sensor.md):
// no purpose paragraph, phase header or 停止 button (MP has none; 退出 on the stage ends a run).
@MainActor struct NativeGameSensorKit: View {
    let kind: PlayKitScreenKind
    let segment: PlayWireValue
    let enabled: Bool
    let active: Bool
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let revisionIdentity: String
    let currentRevisionIdentity: (() -> String)?
    let publish: (NativeGameSubmit?) -> Void
    /// MP `readfail` / `micdenied`: reports a failed read (true = permission denied or no sensor) without a review.
    let reportFailure: ((Bool) -> Void)?
    /// MP ballshake `challenge` (session `challenge`) and `sharedChallenge` (team-owned session, `ownerType == 2`).
    var challenge: PlayWireValue = .null
    var sharedChallenge = false
    @State private var stage: PlayKitSensorStageModel
    /// MP `_attemptAtRun`: the server challenge id held when this run started; only a newer one goes with the submit.
    @State private var attemptAtRun: Int?
    /// The attempt whose measured result was already sent (MP sends each finished run once).
    @State private var autoSent: UUID?
    /// MP `freshAttempt`: the server attemptId held when this run began; only a newer one is sent with the result.
    @State private var sensorAttemptAtRun = 0
    /// MP `cy-play-countin`: 3 → 2 → 1 (620 ms each) before a timed ballshake run starts; nil when not counting.
    @State private var countIn: Int?
    /// MP `bl__trail`: the ball's last four positions (board units), newest first.
    @State private var trail: [CGPoint] = []
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.nativeGameSkin) private var skin
    @Environment(\.cyThemeLook) private var look
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    /// MP compass `_failed`: `cyToast('方向读取失败，请重试或退出')`.
    @State private var compassReadFailureToast: String?

    init(kind: PlayKitScreenKind, segment: PlayWireValue, enabled: Bool, active: Bool,
         onDirty: @escaping () -> Void, requestReview: @escaping PlayKitReviewRequest,
         revisionIdentity: String = "", currentRevisionIdentity: (() -> String)? = nil,
         makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil,
         reportFailure: ((Bool) -> Void)? = nil,
         challenge: PlayWireValue = .null, sharedChallenge: Bool = false,
         publish: @escaping (NativeGameSubmit?) -> Void) {
        self.kind = kind; self.segment = segment; self.enabled = enabled; self.active = active
        self.onDirty = onDirty; self.requestReview = requestReview
        self.revisionIdentity = revisionIdentity; self.currentRevisionIdentity = currentRevisionIdentity
        self.publish = publish; self.reportFailure = reportFailure
        self.challenge = challenge; self.sharedChallenge = sharedChallenge
        // Empty by default. Having a device implementation is not acceptance of a backend
        // contract, a privacy declaration or a sensor grant.
        _stage = State(initialValue: PlayKitSensorStageModel(kind: kind, segment: segment,
            provider: makeSensorProvider?() ?? PlayKitDormantSensorProvider(), revisionIdentity: revisionIdentity))
    }

    var body: some View {
        Group {
            kickerSection
                .onAppear { stage.isActive = active }
                .onChange(of: revisionIdentity) { _, next in stage.updateRevision(next, segment: segment) }
                .onChange(of: active) { _, value in stage.isActive = value; if !value { stage.interrupt(.interrupted) } }
                .onChange(of: scenePhase) { _, value in
                    // An OS permission prompt can make the scene inactive before there is any stream.
                    // Background always invalidates the whole attempt.
                    if value == .background || (value != .active && stage.phase != .authorizing) { stage.interrupt(.interrupted) }
                }
                .onChange(of: submitKey, initial: true) { _, _ in publish(primaryAction) }
                // MP quiethold / shout: one tap on 开始 — listen, then the run starts and submits by itself.
                .onChange(of: stage.phase) { _, next in
                    guard audioKit, enabled, active else { return }
                    if next == .ready { startRun() }
                    if next == .measured { submitRun() }
                }
                .onDisappear { stage.interrupt(.interrupted) }
                .onChange(of: stage.phase) { _, next in autoAdvance(next) }
                // MP compass `driftHint`: after 20 s the run reports a failed read once (`readfail {drift: true}`).
                .onChange(of: stage.compass.driftHint) { old, next in
                    if kind == .compass, !old, next { reportFailure?(false) }
                }
                // MP: before a ballshake run, one shake = 开始 (same shake reader as the coin and dice).
                .cyOnShake(enabled: kind == .ballShake && enabled && active && stage.supported
                           && (stage.phase == .idle || stage.phase == .interrupted) && segment["skipped"].bool != true
                           && challenge["success"].bool != true && (challenge["disabledReason"].text ?? "").isEmpty) {
                    onDirty(); stage.begin(active: active)
                }
            // Shout / quiet mic denial stays on the board as one line (需要授权麦克风才能开始).
            // Ball-shake start failure stays on the board as the local notice. Compass is unchanged.
            let audioMicDenied = (kind == .shout || kind == .quietHold) && stage.issue == .permissionDenied
            let ballDidNotStart = kind == .ballShake && stage.issue == .sensorUnavailable
            if let issue = stage.issue, !audioMicDenied, !ballDidNotStart,
               (issue == .permissionDenied || (issue == .sensorUnavailable && kind != .compass) || issue == .configurationUnavailable) {
                Section { permissionView(issue) }
            } else if !stage.supported, !audioMicDenied, !ballDidNotStart {
                Section { permissionView(.configurationUnavailable) }
            } else {
                liveSection
            }
            if showsSkip {
                Section {
                    Button("playkit.sensor.skip") { askSkip() }
                        .buttonStyle(.cy(.text))
                        .accessibilityIdentifier("playkit.sensor.skip")
                }
            }
        }
        .accessibilityIdentifier("playkit.sensor." + kind.rawValue)
        .modifier(NativeSensorFailureReport(kind: kind, issue: stage.issue, report: reportFailure))
        .onChange(of: stage.issue) { _, next in
            // Compass read failure only. Ball shake, shout and quiet hold keep their own lines.
            guard kind == .compass, (next == .missingSamples || next == .sensorUnavailable) else { return }
            compassReadFailureToast = locale.pick("方向读取失败，请重试或退出", "Could not read the direction. Try again or leave")
        }
        .cyToast(verbatimMessage: $compassReadFailureToast)
    }

    /// MP `bl__skip` / `cp__skip` / `qt__skip` / `sh__skip`: 跳过这一站 only when the server says `canSkip` (two failed
    /// reads, the author switch or a leader release), never while a run is open or once skipped.
    private var showsSkip: Bool {
        PlayKitSensorStation.offersSkip(segment) && enabled && active
            && (stage.phase == .idle || stage.phase == .interrupted)
    }

    private func askSkip() {
        requestReview(PlayKitSensorStation.skipAction, ["game": .string(kind.rawValue)], {})
    }

    // MARK: Sections

    /// MP `g-kicker`: the server `kicker` only (`playkit-view.js` passes `seg.kicker || ''`), never a stand-in.
    /// The quiet-hold kicker sits inside its own dark card (`qt__k`), so it is drawn on the board.
    @ViewBuilder private var kickerSection: some View {
        Section {
            if kind != .quietHold, let line = kickerLine {
                Text(verbatim: line)
                    .font(.footnote.weight(.heavy))
                    .tracking(kind == .compass ? 0 : 3.6)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("playkit.sensor.kicker")
            }
        }
    }

    /// The shell title falls back to the kicker (`PlayKitProjection.title`); never print it twice.
    private var kickerLine: String? {
        guard let line = serverText("kicker"),
              line != (segment["title"].text ?? segment["question"].text ?? segment["kicker"].text ?? "") else { return nil }
        return line
    }

    /// MP `rewardNote(rewardCeiling)`: only the server's XP_BADGE_ONLY ceiling earns a line; anything else says nothing.
    private var xpBadgeOnly: Bool { segment["rewardCeiling"].text == "XP_BADGE_ONLY" }
    private var skipped: Bool { segment["skipped"].bool == true }

    private func serverText(_ key: String) -> String? {
        let text = segment[key].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }

    @ViewBuilder private var liveSection: some View {
        Section {
            if stage.phase == .authorizing {
                CYLoadingState()
            } else if stage.phase == .calibrating {
                NativeSensorCalibrationView(kind: kind, startedAt: stage.calibrationStartedAt ?? Date(), seconds: stage.calibrationSeconds)
            } else if let countIn {
                Text(verbatim: "\(countIn)")
                    .cyText(.dataXL)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text("playkit.countIn \(countIn)"))
                    .accessibilityIdentifier("playkit.countIn")
            }
            board
        }
        // Haptics go through HapticsService, which follows the player's haptics setting (a plain sensoryFeedback does not).
        .cyHapticEvent(.impactLight, trigger: kind == .ballShake ? stage.ball.hits : 0, where: CYHapticTransition.increased)
        .cyHapticEvent(.impactMedium, trigger: kind == .ballShake ? stage.ball.kicks : 0, where: CYHapticTransition.increased)
        .cyHapticEvent(.sensorQuietWarn, trigger: kind == .quietHold && stage.quiet.exceeded, where: CYHapticTransition.turnedOn)
        .cyHapticEvent(.sensorCompassAlign, trigger: kind == .compass && stage.compass.aligned, where: CYHapticTransition.turnedOn)
        .cyHapticEvent(.success, trigger: stage.phase == .measured, where: CYHapticTransition.turnedOn)
    }

    @ViewBuilder private var board: some View {
        switch kind {
        case .ballShake: ballBoard
        case .quietHold: quietBoard
        case .shout: shoutBoard
        case .compass: compassBoard
        default: EmptyView()
        }
    }

    // MARK: Ball shake (MP `bl__hud` over the field)

    /// MP order: figure {hits}/ {goal} 次 (or the team's) → 本次撞击 N · … → disabled reason → {seconds} 秒内撞满 →
    /// local notice → 这一站已跳过, then the field (walls = its four edges).
    @ViewBuilder private var ballBoard: some View {
        if sharedChallenge, challenge.object != nil {
            bigValue("\(challenge["progress"].integer ?? 0)/ \(challenge["goal"].integer ?? stage.ball.goal)", label: "playkit.ball.teamUnit")
                .accessibilityLabel(Text("playkit.ball.hits"))
                .accessibilityValue(Text("a11y.value.ofTotal \(challenge["progress"].integer ?? 0) \(challenge["goal"].integer ?? stage.ball.goal)"))
            Text("playkit.ball.sharedLine \(stage.ball.hits)").font(.subheadline).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        } else {
            bigValue("\(stage.ball.hits)/ \(stage.ball.goal)", label: "playkit.ball.unit")
                .accessibilityLabel(Text("playkit.ball.hits"))
                .accessibilityValue(Text("a11y.value.ofTotal \(stage.ball.hits) \(stage.ball.goal)"))
        }
        if let reason = challenge["disabledReason"].text, !reason.isEmpty {
            Group {
                if reason == "CHALLENGE_LIMIT" { Text("playkit.ball.limitUsed") } else { Text(verbatim: reason) }
            }
            .foregroundStyle(.secondary).frame(maxWidth: .infinity)
        }
        if stage.ball.limitSeconds > 0 {
            // MP `{{seconds}} 秒内撞满`: the configured number as written.
            Text("playkit.ball.limitLine \(plain(stage.ball.limitSeconds))").foregroundStyle(.secondary).frame(maxWidth: .infinity)
            if stage.phase == .running {
                // The stage's 限时 bar for this run (MP `limit-seconds` on cy-play-stage).
                Gauge(value: max(0, stage.ball.limitSeconds - stage.ball.elapsedSeconds), in: 0...max(0.1, stage.ball.limitSeconds)) {
                    Text("playkit.sensor.secondsLeft")
                } currentValueLabel: {
                    Text(verbatim: decimal(max(0, stage.ball.limitSeconds - stage.ball.elapsedSeconds))).monospacedDigit()
                }
                .gaugeStyle(.linearCapacity)
            }
        }
        // MP `bl__notice`: hidden while a team challenge is closed.
        // A start failure (`holdAccelerometer` fail) is 动作读取未能开始，重新开始会重新校准。
        if let issue = stage.issue, challenge["success"].bool != true, (challenge["disabledReason"].text ?? "").isEmpty {
            if issue == .sensorUnavailable {
                Text(verbatim: locale.pick("动作读取未能开始，重新开始会重新校准。", "Motion reading could not start. Starting again recalibrates."))
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity).accessibilityIdentifier("playkit.sensor.issue")
            } else if let key = issueKey(issue) {
                Text(key).foregroundStyle(.secondary).frame(maxWidth: .infinity).accessibilityIdentifier("playkit.sensor.issue")
            }
        }
        if skipped { Text("playkit.sensor.skipped").foregroundStyle(.secondary).frame(maxWidth: .infinity) }
        if challenge["success"].bool == true {
            Label("playkit.ball.challengeDone", systemImage: "checkmark.seal.fill").foregroundStyle(skinOK)
        }
        ballField
        if NativeR2Flags.motion2 {
            // Motion r2 R4: each hit from the kit's CoreMotion reader stirs the snow globe; it settles after.
            MotionR2SnowGlobe(shakes: stage.ball.hits)
        }
    }

    /// MP `.bl--embed`: the field is `--pk-embed-soft` (white 5 %) over the dark ground (`--pk-embed-bg`, near-black) with a
    /// 1 pt white 14 % edge; the ball is flat `--pk-embed-ink` (#fff), four fading trail dots (white 16 %), and a hit lights
    /// the touched wall with a soft gradient that fades in 0.42 s (Reduce Motion: held at half strength).
    private var ballField: some View {
        let ground = look?.colors.bg.swiftUIColor ?? NativeSensorTone.field
        let soft = look.map { CYRGB(r: $0.colors.ink.r, g: $0.colors.ink.g, b: $0.colors.ink.b, a: 0.1).swiftUIColor } ?? Color.white.opacity(0.05)
        let ink = look?.colors.ink.swiftUIColor ?? Color.white
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return GeometryReader { geometry in
            let scale: CGFloat = geometry.size.width / PlayKitBallRun.width
            let diameter: CGFloat = PlayKitBallRun.radius * 2 * scale
            ZStack(alignment: .topLeading) {
                ground
                soft
                if let edge = stage.ball.lastEdge, stage.ball.hits > 0 {
                    edgeGlow(edge, depth: geometry.size.width * 0.256)
                        .opacity(reduceMotion ? 0.5 : 1)
                        .keyframeAnimator(initialValue: reduceMotion ? 1.0 : 0.0, trigger: stage.ball.hits) { [reduceMotion] content, value in
                            content.opacity(reduceMotion ? 1 : value)
                        } keyframes: { _ in
                            LinearKeyframe(1.0, duration: CYMotion.Duration.jump)
                            CubicKeyframe(0.0, duration: CYMotion.Duration.glowOut)
                        }
                }
                ForEach(Array(trail.enumerated()), id: \.offset) { index, point in
                    let fade: Double = max(0, 0.14 - Double(index) * 0.035)
                    let x: CGFloat = point.x * scale
                    let y: CGFloat = point.y * scale
                    Circle().fill(ink.opacity(0.16))
                        .frame(width: diameter, height: diameter)
                        .opacity(fade)
                        .position(x: x, y: y)
                }
                let ballX: CGFloat = stage.ball.x * scale
                let ballY: CGFloat = stage.ball.y * scale
                Circle().fill(ink)
                    .frame(width: diameter, height: diameter)
                    .position(x: ballX, y: ballY)
            }
        }
        .aspectRatio(PlayKitBallRun.width / PlayKitBallRun.height, contentMode: .fit)
        .clipShape(shape)
        .overlay(shape.strokeBorder(ink.opacity(0.14), lineWidth: 1))
        .onChange(of: stage.ball) { old, next in
            guard next.phase == .running else { if next.phase != .measured { trail = [] }; return }
            trail = Array(([CGPoint(x: old.x, y: old.y)] + trail).prefix(4))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("playkit.ball.board"))
        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
    }

    private func edgeGlow(_ edge: String, depth: CGFloat) -> some View {
        let stops = Gradient(stops: [.init(color: .white.opacity(0.62), location: 0),
                                     .init(color: .white.opacity(0.22), location: 0.34),
                                     .init(color: .white.opacity(0), location: 1)])
        let start: UnitPoint, end: UnitPoint, alignment: Alignment
        switch edge {
        case "top": start = .top; end = .bottom; alignment = .top
        case "bottom": start = .bottom; end = .top; alignment = .bottom
        case "left": start = .leading; end = .trailing; alignment = .leading
        default: start = .trailing; end = .leading; alignment = .trailing
        }
        let horizontal = edge == "top" || edge == "bottom"
        return LinearGradient(gradient: stops, startPoint: start, endPoint: end)
            .frame(maxWidth: horizontal ? .infinity : depth, maxHeight: horizontal ? depth : .infinity)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .allowsHitTesting(false)
    }

    // MARK: Quiet hold (MP `.qt` dark card, band colours on the figure and the card)

    private enum Band { case ok, mid, hot }
    private var quietBand: Band {
        if stage.quiet.exceeded { return .hot }
        guard stage.phase == .running else { return .ok }
        let level = stage.quiet.level
        return level > stage.quiet.stopThreshold ? .hot : level > stage.quiet.warningThreshold ? .mid : .ok
    }

    /// MP order: kicker → seconds left → sub → reward note → 这一站已跳过 (the skip button follows below). The figure is
    /// green / amber / red by band (`NativeSensorTone`) and dimmed while listening; the card warms with it.
    @ViewBuilder private var quietBoard: some View {
        let band = quietBand
        let ink = NativeSensorTone.quietInk
        VStack(spacing: 20) {
            if let line = kickerLine {
                Text(verbatim: line).font(.footnote.weight(.heavy)).tracking(3.6).foregroundStyle(ink.opacity(0.68))
                    .accessibilityIdentifier("playkit.sensor.kicker")
            }
            audioFigure(decimal(max(0, stage.quiet.targetSeconds - stage.quiet.heldSeconds)),
                        color: band == .hot ? NativeSensorTone.quietHot : band == .mid ? NativeSensorTone.quietMid : NativeSensorTone.ok)
                .opacity(stage.phase == .calibrating ? 0.4 : 1)
            if let sub = serverText("sub") { Text(verbatim: sub).foregroundStyle(ink.opacity(0.75)) }
            if xpBadgeOnly { Text("playkit.rewardNote.xpBadgeOnly").foregroundStyle(ink.opacity(0.75)) }
            if micDeniedBeforeStart {
                Text(verbatim: locale.pick("需要授权麦克风才能开始", "Allow the microphone to start"))
                    .foregroundStyle(ink.opacity(0.75))
                    .accessibilityIdentifier("playkit.sensor.issue")
                micSettingsButton
            }
            if let issue = stage.issue, let key = issueKey(issue) {
                Text(key).foregroundStyle(ink.opacity(0.75)).accessibilityIdentifier("playkit.sensor.issue")
            }
            if skipped { Text("playkit.sensor.skipped").foregroundStyle(ink.opacity(0.75)) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28).padding(.horizontal, 16)
        .background(LinearGradient(colors: NativeSensorTone.quietGround(band == .hot ? 2 : band == .mid ? 1 : 0),
                                   startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .animation(reduceMotion ? nil : CYMotion.fade, value: band)
        .environment(\.colorScheme, .dark)
        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
    }

    // MARK: Shout (MP `.sh`, transparent in the story flow; the figure turns green while loud)

    /// MP order: kicker (above) → seconds left → one line (再大声一点 / 就是这样，别停 while running, 连续喊满 N 秒 before)
    /// → reward note → safety line (not while running) → 这一站已跳过.
    @ViewBuilder private var shoutBoard: some View {
        let running = stage.phase == .running
        let loud = running && stage.shout.loud
        audioFigure(decimal(max(0, stage.shout.targetSeconds - stage.shout.heldSeconds)),
                    color: loud ? NativeSensorTone.ok : (skin?.ink.swiftUIColor ?? .primary))
        Group {
            if running {
                Text(LocalizedStringKey(loud ? "playkit.shout.keepGoing" : "playkit.shout.louder"))
            } else {
                // MP `'连续喊满 ' + seconds + ' 秒'`: the configured number as written.
                Text("playkit.shout.goal \(plain(stage.shout.targetSeconds))")
            }
        }
        .foregroundStyle(.secondary).frame(maxWidth: .infinity)
        if xpBadgeOnly { Text("playkit.rewardNote.xpBadgeOnly").foregroundStyle(.secondary).frame(maxWidth: .infinity) }
        if !running {
            Text("playkit.shout.safe").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
        }
        if micDeniedBeforeStart {
            Text(verbatim: locale.pick("需要授权麦克风才能开始", "Allow the microphone to start"))
                .foregroundStyle(.secondary).frame(maxWidth: .infinity)
                .accessibilityIdentifier("playkit.sensor.issue")
            micSettingsButton
        }
        if let issue = stage.issue, let key = issueKey(issue) {
            Text(key).foregroundStyle(.secondary).frame(maxWidth: .infinity).accessibilityIdentifier("playkit.sensor.issue")
        }
        if skipped { Text("playkit.sensor.skipped").foregroundStyle(.secondary).frame(maxWidth: .infinity) }
    }

    // MARK: Compass

    /// MP `playkit-compass` order: dial → heading figure (running) → one status line → low-accuracy line → drift line
    /// (+ 跳过此站) → 已对准 mark → 跳过这一站 (below) → safety line → reward note.
    @ViewBuilder private var compassBoard: some View {
        NativeCompassDial(compass: stage.compass, running: stage.phase == .running, reduceMotion: reduceMotion)
        let noData = stage.issue == .missingSamples || stage.issue == .sensorUnavailable
        if stage.phase == .running, let heading = stage.compass.heading {
            Text(verbatim: "\(Int(heading.rounded()) % 360)°")
                .cyText(.dataXL)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(stage.compass.aligned ? NativeSensorTone.ok : (skin?.ink.swiftUIColor ?? .primary))
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text("playkit.compass.heading"))
                .accessibilityValue(Text(verbatim: "\(Int(heading.rounded()) % 360)°"))
        }
        compassStatus(noData: noData)
        if stage.phase == .running, stage.compass.heading != nil, stage.compass.lowAccuracy {
            Text("playkit.compass.lowAccuracy").foregroundStyle(NativeSensorTone.caution).frame(maxWidth: .infinity)
        }
        if stage.phase == .running, stage.compass.driftHint, !noData {
            let canSkip = segment["canSkip"].bool == true
            VStack(spacing: 8) {
                Text(LocalizedStringKey(canSkip ? "playkit.compass.drift.skip" : "playkit.compass.drift.retry"))
                    .foregroundStyle(NativeSensorTone.caution)
                if canSkip, segment["done"].bool != true {
                    // MP `onDriftSkip`: stop the run, then ask the server to skip.
                    Button("playkit.compass.drift.skipButton") { stage.interrupt(.interrupted); askSkip() }
                        .buttonStyle(.cy(.secondary))
                        .disabled(!enabled || !active)
                        .accessibilityIdentifier("playkit.compass.driftSkip")
                }
            }
            .frame(maxWidth: .infinity)
        }
        if segment["done"].bool == true, !skipped {
            Label("playkit.compass.doneMark", systemImage: "checkmark")
                .font(.headline.weight(.heavy))
                .foregroundStyle(NativeSensorTone.ok)
                .padding(.horizontal, 22).frame(minHeight: 52)
                .overlay(Capsule().strokeBorder(NativeSensorTone.ok.opacity(0.6), lineWidth: 1.5))
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text("playkit.compass.doneA11y"))
        }
        if (stage.phase == .idle || stage.phase == .interrupted), segment["done"].bool != true {
            Text("playkit.compass.safe").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
        }
        if xpBadgeOnly { Text("playkit.rewardNote.xpBadgeOnly").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity) }
    }

    /// MP `cp__hold` / `cp__s` / `cp__how` + `cp__hint`: exactly one line under the figure.
    @ViewBuilder private func compassStatus(noData: Bool) -> some View {
        let done = segment["done"].bool == true
        Group {
            if stage.phase == .running, stage.compass.aligned {
                Text("playkit.compass.holdLeft \(decimal(max(0, stage.compass.holdSeconds - stage.compass.heldSeconds)))")
                    .font(.title3.weight(.heavy)).monospacedDigit()
                    .foregroundStyle(NativeSensorTone.ok)
            } else if noData {
                Text("playkit.compass.noData").foregroundStyle(.secondary).accessibilityIdentifier("playkit.sensor.issue")
            } else if stage.phase == .measured, !done {
                // MP `_finish`: the hold is sent at once (the verdict line 对准了，保持了 N 秒 comes from the shell).
                Text("playkit.compass.sent").foregroundStyle(.secondary)
            } else if done, skipped {
                Text("playkit.sensor.skipped").foregroundStyle(.secondary)
            } else if done {
                Text("playkit.compass.doneLine").foregroundStyle(.secondary)
            } else {
                VStack(spacing: 12) {
                    if stage.phase == .running, stage.compass.heading != nil {
                        // MP `turnText`: 往右转 / 往左转 N°.
                        (Text(LocalizedStringKey(stage.compass.signedDelta > 0 ? "playkit.compass.turnRight" : "playkit.compass.turnLeft"))
                            + Text(verbatim: " \(Int(abs(stage.compass.signedDelta).rounded()))°"))
                            .font(.body.weight(.semibold))
                    } else {
                        Text("playkit.compass.how").font(.body.weight(.semibold))
                    }
                    if let hint = serverText("hint") {
                        (Text("playkit.compass.hintLabel").font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                            + Text(verbatim: "  ") + Text(verbatim: hint))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(CYDS.Tone.text.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    /// MP `g-figure` for the audio kits: seconds left only (no unit on screen), coloured by the live band.
    private func audioFigure(_ value: String, color: Color) -> some View {
        Text(verbatim: value)
            .cyText(.dataXL)
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(color)
            .animation(reduceMotion ? nil : CYMotion.fade, value: color)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text("playkit.sensor.secondsLeft"))
            .accessibilityValue(Text(verbatim: value))
    }

    private func bigValue(_ value: String, label: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: value)
                .cyText(.dataXL)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(label).font(.subheadline.weight(.bold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var skinOK: Color { skin?.ok.swiftUIColor ?? NativeSensorTone.ok }

    /// A refused microphone is not a dead end: 打开设置 sits under the line (skip stays where the server offers it).
    @ViewBuilder private var micSettingsButton: some View {
        if let url = NativeGamePermissionView.settingsURL {
            Button("playkit.media.openSettings") { openURL(url) }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("playkit.sensor.micSettings")
        }
    }

    /// MP shout / quiet: 需要授权麦克风才能开始 is one inline line while the round has not started.
    private var micDeniedBeforeStart: Bool {
        (kind == .shout || kind == .quietHold) && stage.issue == .permissionDenied && stage.phase != .running && !skipped
    }

    /// Permission denied / no sensor: a system empty state with Open Settings (denied only).
    /// Shout and quiet hold do not use it for a denied microphone.
    @ViewBuilder private func permissionView(_ issue: PlayKitSensorError) -> some View {
        if issue == .permissionDenied {
            switch kind {
            case .compass:
                NativeGamePermissionView(title: "nativeGames.permission.location", systemImage: "location.slash",
                                         description: "nativeGames.permission.location.detail", retry: retry)
            case .shout, .quietHold:
                // The denied microphone is the board line 需要授权麦克风才能开始, not this empty state.
                EmptyView()
            default:
                NativeGamePermissionView(title: "nativeGames.permission.motion", systemImage: "figure.walk.motion",
                                         description: "nativeGames.permission.motion.detail", retry: retry)
            }
        } else if kind == .compass {
            compassUnavailableStage
        } else {
            NativeGamePermissionView(title: "nativeGames.permission.sensor", systemImage: "sensor",
                                     description: "playkit.sensor.error.configurationUnavailable", showsSettings: false)
        }
    }

    private var compassUnavailableStage: some View {
        VStack(spacing: CYDS.Space.x4) {
            NativeCompassDial(compass: stage.compass, running: false, reduceMotion: reduceMotion, dimmed: true)
            if stage.compass.target > 0 {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "scope")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(NativeSensorTone.caution)
                        .accessibilityHidden(true)
                    Text("playkit.compass.target")
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: "\(Int(stage.compass.target))°")
                        .cyText(.caption, weight: .bold, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x1 + 2)
                .cyGlass(in: Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).strokeBorder(CYDS.Tone.text.opacity(0.14), lineWidth: 1))
            }
            VStack(spacing: CYDS.Space.x1) {
                Label("nativeGames.permission.sensor", systemImage: "sensor")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text("playkit.sensor.error.configurationUnavailable")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .accessibilityIdentifier("playkit.sensor.issue")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYDS.Space.x5)
        .padding(.horizontal, CYDS.Space.x4)
        .background(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .fill(CYDS.Tone.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [CYDS.Tone.text.opacity(0.18), CYDS.Tone.text.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private var retry: (() -> Void)? {
        guard enabled, active, stage.supported else { return nil }
        return { onDirty(); stage.begin(active: active) }
    }

    // MARK: Bottom-bar action

    private var submitKey: String {
        "\(stage.phase.rawValue)|\(enabled)|\(active)|\(stage.supported)|\(stage.payload != nil)|\(challenge["success"].bool == true)|\(challenge["disabledReason"].text ?? "")|\(challenge.object != nil)"
    }

    private var primaryAction: NativeGameSubmit? {
        // MP: once skipped the start button is gone (`wx:elif="{{!skipped}}"`); a done compass hides it too.
        guard !skipped else { return nil }
        if audioKit {
            // MP buttons: 开始 → 准备中 (listening / server start) → 安静中 | 喊！ while running; 开始 again once finished.
            let a11y = Text(LocalizedStringKey(kind == .quietHold ? "playkit.quiet.beginA11y" : "playkit.shout.beginA11y"))
            switch stage.phase {
            case .idle, .interrupted:
                return NativeGameSubmit(title: Text("playkit.sensor.reviewStart"), enabled: enabled && active && stage.supported,
                                        identifier: "playkit.sensor.calibrate", action: { onDirty(); stage.begin(active: active) },
                                        accessibilityLabel: a11y)
            case .authorizing, .calibrating, .ready:
                return NativeGameSubmit(title: Text("playkit.sensor.preparing"), enabled: false,
                                        identifier: "playkit.sensor.preparing", action: {})
            case .running:
                return NativeGameSubmit(title: Text(kind == .quietHold ? "playkit.quiet.running" : "playkit.shout.running"),
                                        enabled: false, identifier: "playkit.sensor.running", action: {})
            case .measured:
                // MP: the finished run was sent by itself; 开始 starts a fresh one (`_abort` → `onStart`).
                return NativeGameSubmit(title: Text("playkit.sensor.reviewStart"), enabled: enabled && active && stage.supported,
                                        identifier: "playkit.sensor.calibrate", action: {
                    onDirty(); stage.interrupt(.interrupted); stage.begin(active: active)
                }, accessibilityLabel: a11y)
            }
        }
        if kind == .compass, segment["done"].bool == true { return nil }
        // MP: a finished or used-up team challenge greys 开始 / 免费重试.
        let challengeClosed = kind == .ballShake && (challenge["success"].bool == true || !(challenge["disabledReason"].text ?? "").isEmpty)
        let a11y = Text(LocalizedStringKey(kind == .compass ? "playkit.compass.beginA11y" : "playkit.ball.beginA11y"))
        switch stage.phase {
        case .measured where kind == .ballShake && challenge.object != nil && autoSent == stage.attempt:
            // MP `awaitingResult`: 正在确认… until the team challenge answers.
            return NativeGameSubmit(title: Text("playkit.ball.confirming"), enabled: false,
                                    identifier: "playkit.ball.confirming", action: {})
        case .measured:
            // Normally already sent by itself; this stays as the resend if that write did not go out.
            return NativeGameSubmit(title: Text("playkit.review"), enabled: enabled && active && stage.payload != nil,
                                    identifier: "playkit.sensor.review", action: {
                guard let payload = stage.payload else { return }
                requestReview(stage.submitAction, payload, {})
            })
        case .running where kind == .ballShake && sharedChallenge && challenge.object != nil:
            return NativeGameSubmit(title: Text("playkit.ball.submitHits"), enabled: enabled && active,
                                    identifier: "playkit.ball.submitHits", action: { stage.finishBallRun() })
        case .running where kind == .ballShake, .authorizing where kind == .ballShake,
             .calibrating where kind == .ballShake, .ready where kind == .ballShake:
            // MP: the button stays and greys while the ball runs (撞！).
            return NativeGameSubmit(title: Text(LocalizedStringKey(stage.phase == .running ? "playkit.ball.running" : startKey)),
                                    enabled: false, identifier: "playkit.sensor.running", action: {})
        case .idle, .interrupted:
            return NativeGameSubmit(title: Text(LocalizedStringKey(startKey)),
                                    enabled: enabled && active && stage.supported && !challengeClosed,
                                    identifier: "playkit.sensor.calibrate", action: { onDirty(); stage.begin(active: active) },
                                    accessibilityLabel: a11y)
        default:
            return nil
        }
    }

    /// Quiet-hold and shout: the MP audio kits (one-tap flow, no purpose paragraph or stop button).
    private var audioKit: Bool { kind == .quietHold || kind == .shout }

    private func submitRun() {
        guard enabled, active, var payload = stage.payload else { return }
        // MP `withAttempt(…, freshAttempt(attemptId, _attemptAtRun))` for quiet-hold / shout.
        if PlayKitChallengeAttempt.kinds.contains(kind),
           let id = PlayKitChallengeAttempt.fresh(current: segment[PlayKitChallengeAttempt.key], atRunStart: attemptAtRun) {
            payload[PlayKitChallengeAttempt.key] = .int(id)
        }
        requestReview(stage.submitAction, payload, {})
    }

    private func startRun() {
        let token = stage.attempt
        attemptAtRun = PlayKitChallengeAttempt.id(segment[PlayKitChallengeAttempt.key])
        requestReview("START_CHALLENGE", ["game": .string(kind.rawValue)]) {
            // Called only after a successful, current server acknowledgement.
            if stage.startAfterAcknowledgement(attempt: token, revisionIdentity: currentRevisionIdentity?() ?? revisionIdentity) { onDirty() }
        }
    }

    private func decimal(_ number: Double) -> String { String(format: "%.1f", number) }
    /// MP JS number text: 5 → "5", 7.5 → "7.5".
    private func plain(_ number: Double) -> String { NativeGameVerdictLine.sensorNumber(number) }

    /// MP: ballshake and compass have one 开始 button; the audio kits keep theirs.
    private var startKey: String {
        switch kind {
        case .compass: return "playkit.compass.begin"
        case .ballShake: return challenge.object != nil ? "playkit.ball.retryFree" : "playkit.sensor.reviewStart"
        default: return "playkit.sensor.calibrate"
        }
    }

    /// MP per-kit lines for a broken run (ballshake `localNotice`); read-failure lines for the audio kits (MP toast
    /// quiethold 声音读取失败，请重试或退出; shout 声音读取中断，可重试或退出). A plain interruption (退出, background,
    /// a new session version) says nothing in quiethold / shout / compass, as MP `_abort`. nil = no line.
    private func issueKey(_ issue: PlayKitSensorError) -> LocalizedStringKey? {
        switch (kind, issue) {
        case (.quietHold, .missingSamples), (.quietHold, .sensorUnavailable): return "playkit.quiet.readFailed"
        case (.shout, .missingSamples), (.shout, .sensorUnavailable): return "playkit.shout.readFailed"
        case (.ballShake, .interrupted): return "playkit.ball.notice.interrupted"
        case (.ballShake, .missingSamples): return "playkit.ball.notice.readLost"
        case (.ballShake, .sensorUnavailable): return "playkit.ball.notice.unavailable"
        case (.compass, .missingSamples), (.compass, .sensorUnavailable): return "playkit.compass.noData"
        default: return nil
        }
    }

    /// MP `attemptOf`: a positive safe integer (or digit string), otherwise none.
    static func attempt(_ value: PlayWireValue) -> Int {
        if let number = value.integer, number > 0 { return number }
        if let text = value.text?.trimmingCharacters(in: .whitespaces), !text.isEmpty, text.allSatisfy(\.isASCII), let number = Int(text), number > 0 { return number }
        return 0
    }

    /// MP flow for ballshake / compass: after calibration the run starts by itself (START_CHALLENGE), and a
    /// finished run is sent by itself (`_finish` / goal / timeout). The host sends these without a review sheet.
    private func autoAdvance(_ phase: PlayKitSensorStageModel.Phase) {
        guard [.ballShake, .compass].contains(kind), enabled, active else { return }
        switch phase {
        case .calibrating where kind == .ballShake:
            sensorAttemptAtRun = Self.attempt(segment["attemptId"])
        case .running where kind == .compass:
            // MP `compass:start` → START_CHALLENGE {game}: the server issues the attemptId for this run.
            sensorAttemptAtRun = Self.attempt(segment["attemptId"])
            // The run keeps going while it is sent (MP fires `start` and runs); its acknowledgement bumps the session
            // version, which must not interrupt the open run.
            requestReview("START_CHALLENGE", ["game": .string(kind.rawValue)]) {
                stage.adoptRevision(currentRevisionIdentity?() ?? revisionIdentity)
            }
        case .ready where kind == .ballShake:
            let token = stage.attempt
            let start = {
                requestReview("START_CHALLENGE", ["game": .string(kind.rawValue)]) {
                    if stage.startAfterAcknowledgement(attempt: token, revisionIdentity: currentRevisionIdentity?() ?? revisionIdentity) { onDirty() }
                }
            }
            // MP play-stage `_afterCalibrate`: a timed run counts in first; Reduce Motion skips it.
            guard stage.ball.limitSeconds > 0, !reduceMotion else { start(); return }
            Task { @MainActor in
                for value in [3, 2, 1] {
                    countIn = value
                    try? await Task.sleep(for: .milliseconds(620))
                    guard stage.attempt == token, stage.phase == .ready else { countIn = nil; return }
                }
                countIn = nil
                try? await Task.sleep(for: .milliseconds(260))
                guard stage.attempt == token, stage.phase == .ready else { return }
                start()
            }
        case .measured:
            guard autoSent != stage.attempt, var payload = stage.payload else { return }
            autoSent = stage.attempt
            let current = Self.attempt(segment["attemptId"])
            if current > 0, current != sensorAttemptAtRun { payload["attemptId"] = .integer(Int64(current)) }
            requestReview(stage.submitAction, payload, {})
        default:
            break
        }
    }
}

extension NativeGameVerdictLine {
    /// MP JS number text for the sensor win lines: 5 → "5", 7.5 → "7.5".
    static func sensorNumber(_ number: Double) -> String {
        number.isFinite ? number.formatted(.number.grouping(.never).precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX"))) : "—"
    }
}


/// MP `cp__dial`: the dial is the phone's facing (top = where you face). The rose turns with the heading, the white
/// Spatial dark radar dial stage (`220×220pt`): concentric radar rings, 24 radial tick marks,
/// crisp N/E/S/W cardinal indicators, glowing amber/green target sector arc, and animated compass needle.
/// Supports a stylized dimmed instrument state when the sensor is unavailable.
@MainActor struct NativeCompassDial: View {
    let compass: PlayKitCompassRun
    let running: Bool
    let reduceMotion: Bool
    var dimmed: Bool = false

    private static let dialSize: CGFloat = 220
    private static let amberGlow = NativeSensorTone.caution

    private var hasHeading: Bool { compass.heading != nil }
    private var sectorColor: Color { compass.aligned ? NativeSensorTone.ok : Self.amberGlow }
    private var needleTone: Color { compass.aligned ? NativeSensorTone.ok : Self.amberGlow }
    private var needleAngle: Double {
        if hasHeading { return compass.needleDegrees }
        return dimmed ? -28 : 0
    }

    var body: some View {
        Group {
            if dimmed {
                radarDial
            } else {
                radarDial
                    .padding(.vertical, CYDS.Space.x5)
                    .padding(.horizontal, CYDS.Space.x4)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                            .fill(CYDS.Tone.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [CYDS.Tone.text.opacity(0.18), CYDS.Tone.text.opacity(0.04)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1
                            )
                    )
                    .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("playkit.compass.dial"))
    }

    private var radarDial: some View {
        ZStack {
            radialAura
            concentricRings
            targetSectorArc
            if running, compass.aligned {
                Circle()
                    .trim(from: 0, to: min(1, compass.heldSeconds / max(0.1, compass.holdSeconds)))
                    .stroke(NativeSensorTone.ok, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(3)
            }
            radarRose
                .rotationEffect(.degrees(hasHeading ? compass.roseDegrees : 0))
                .animation(reduceMotion ? nil : CYMotion.track, value: compass.roseDegrees)
            lubberMark
            needle
                .rotationEffect(.degrees(needleAngle))
                .animation(reduceMotion ? nil : CYMotion.track, value: compass.needleDegrees)
                .opacity(dimmed ? 0.65 : (hasHeading ? 1 : 0.72))
            centerPivot
        }
        // The N/E/S/W letters and the needle sit in a fixed 220 pt dial (hidden from VoiceOver as one element):
        // past xxxLarge they would cover the rings, so the dial stops growing there.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(width: Self.dialSize, height: Self.dialSize)
        .frame(maxWidth: .infinity)
    }

    private var radialAura: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        sectorColor.opacity(dimmed ? 0.14 : (compass.aligned ? 0.28 : 0.20)),
                        Color.white.opacity(dimmed ? 0.03 : 0.05),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 10,
                    endRadius: 112
                )
            )
            .frame(width: Self.dialSize, height: Self.dialSize)
    }

    private var concentricRings: some View {
        ZStack {
            Circle()
                .fill(NativeSensorTone.field.opacity(0.88))
            Circle()
                .strokeBorder(Color.white.opacity(dimmed ? 0.16 : 0.24), lineWidth: 1.5)
            Circle()
                .strokeBorder(Color.white.opacity(dimmed ? 0.09 : 0.13), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                .frame(width: 152, height: 152)
            Circle()
                .strokeBorder(Color.white.opacity(dimmed ? 0.08 : 0.11), lineWidth: 1)
                .frame(width: 88, height: 88)
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(width: Self.dialSize - 24, height: 1)
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(width: 1, height: Self.dialSize - 24)
        }
    }

    private var targetSectorArc: some View {
        let span = min(1, max(0.06, compass.tolerance / 180))
        let startDeg = -90 - max(10, compass.tolerance)
        return ZStack {
            Circle()
                .trim(from: 0, to: span)
                .stroke(sectorColor.opacity(dimmed ? 0.22 : 0.34), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(startDeg))
                .padding(10)
                .blur(radius: 4)
            Circle()
                .trim(from: 0, to: span)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(dimmed ? 0.55 : 0.9), sectorColor.opacity(dimmed ? 0.6 : 0.95)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .rotationEffect(.degrees(startDeg))
                .padding(10)
        }
    }

    private var radarRose: some View {
        ZStack {
            ForEach(0..<24, id: \.self) { index in
                let isCardinal = index % 6 == 0
                let isMid = index % 2 == 0
                VStack {
                    Capsule()
                        .fill(
                            isCardinal
                                ? Color.white.opacity(dimmed ? 0.55 : 0.85)
                                : Color.white.opacity(isMid ? (dimmed ? 0.24 : 0.42) : (dimmed ? 0.14 : 0.22))
                        )
                        .frame(width: isCardinal ? 2 : 1.25, height: isCardinal ? 11 : (isMid ? 7 : 4.5))
                    Spacer()
                }
                .padding(.top, 14)
                .rotationEffect(.degrees(Double(index) * 15))
            }
            cardinalLabel("playkit.compass.north", degrees: 0, isNorth: true)
            cardinalLabel("playkit.compass.east", degrees: 90, isNorth: false)
            cardinalLabel("playkit.compass.south", degrees: 180, isNorth: false)
            cardinalLabel("playkit.compass.west", degrees: 270, isNorth: false)
        }
    }

    private func cardinalLabel(_ key: LocalizedStringKey, degrees: Double, isNorth: Bool) -> some View {
        VStack {
            Text(key)
                .cyText(.caption, weight: .bold)
                .foregroundStyle(isNorth ? Self.amberGlow.opacity(dimmed ? 0.72 : 1) : Color.white.opacity(dimmed ? 0.52 : 0.78))
                .rotationEffect(.degrees(-degrees))
            Spacer()
        }
        .padding(.top, 29)
        .rotationEffect(.degrees(degrees))
    }

    private var lubberMark: some View {
        VStack {
            Capsule()
                .fill(Color.white.opacity(dimmed ? 0.55 : 0.92))
                .frame(width: 2.5, height: 14)
            Spacer()
        }
        .padding(.top, 2)
    }

    private var needle: some View {
        VStack(spacing: 0) {
            VStack(spacing: 2) {
                Image(systemName: "arrowtriangle.up.fill")
                    .cyText(.label)
                    .foregroundStyle(needleTone)
                    .shadow(color: needleTone.opacity(0.65), radius: 5)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [needleTone, Color.white.opacity(0.65)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 2.5, height: 42)
            }
            .padding(.top, 46)
            .frame(maxHeight: .infinity, alignment: .bottom)

            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.white.opacity(0.24))
                    .frame(width: 2, height: 24)
                Spacer()
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityHidden(true)
    }

    private var centerPivot: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(dimmed ? 0.75 : 0.95))
                .frame(width: 11, height: 11)
                .shadow(color: needleTone.opacity(0.45), radius: 4)
            Circle()
                .fill(CYDS.Tone.bg)
                .frame(width: 4, height: 4)
        }
    }
}


/// MP `cy-play-calibrate` (play-stage, before ballshake / quiethold / shout): the kit's label
/// (拿成你打算玩的姿势 / 先听一下这儿有多吵), a bar that fills over the calibration window, then
/// 别动，量一下这儿的底子. One alert-style VoiceOver element, as the MP `aria-label`.
@MainActor struct NativeSensorCalibrationView: View {
    let kind: PlayKitScreenKind
    let startedAt: Date
    let seconds: TimeInterval

    private var labelKey: LocalizedStringKey {
        LocalizedStringKey(kind == .ballShake ? "playkit.calibrate.ball" : "playkit.calibrate.audio")
    }

    var body: some View {
        VStack(spacing: CYSpacing.sm) {
            Text(labelKey)
                .font(.headline)
                .multilineTextAlignment(.center)
            ProgressView(timerInterval: startedAt...startedAt.addingTimeInterval(seconds), countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(.primary)
            .frame(maxWidth: 220)
            Text("playkit.calibrate.sub")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYSpacing.sm)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(labelKey))
        .accessibilityValue(Text("playkit.calibrate.sub"))
        .accessibilityIdentifier("playkit.sensor.calibrating")
    }
}

/// MP `readfail` / `micdenied` (`playkit-view.js` P-23, round 11 i1): every failed read is reported once to
/// the server, which counts it toward the skip threshold. A denied permission or a missing sensor counts in
/// full (`denied: true`); a user stop or a background interruption is not a failure.
@MainActor struct NativeSensorFailureReport: ViewModifier {
    let kind: PlayKitScreenKind
    let issue: PlayKitSensorError?
    let report: ((Bool) -> Void)?

    func body(content: Content) -> some View {
        content.onChange(of: issue) { (old: PlayKitSensorError?, next: PlayKitSensorError?) in changed(old, next) }
    }

    private func changed(_ old: PlayKitSensorError?, _ next: PlayKitSensorError?) {
        guard let report, let next, next != old, let denied = Self.denied(kind: kind, issue: next) else { return }
        report(denied)
    }

    /// nil = not a reportable failure.
    static func denied(kind: PlayKitScreenKind, issue: PlayKitSensorError) -> Bool? {
        switch issue {
        case .permissionDenied: return kind != .ballShake
        case .sensorUnavailable: return kind == .compass
        case .missingSamples: return false
        case .interrupted, .configurationUnavailable: return nil
        }
    }
}
