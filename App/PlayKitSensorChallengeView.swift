import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@MainActor struct PlayKitSensorChallengeView: View {
    let kind: PlayKitScreenKind
    let segment: PlayWireValue
    let enabled: Bool
    let active: Bool
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let revisionIdentity: String
    let currentRevisionIdentity: (() -> String)?
    @State private var stage: PlayKitSensorStageModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(kind: PlayKitScreenKind, segment: PlayWireValue, enabled: Bool, active: Bool,
         onDirty: @escaping () -> Void, requestReview: @escaping PlayKitReviewRequest,
         revisionIdentity: String = "", currentRevisionIdentity: (() -> String)? = nil,
         makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil) {
        self.kind = kind; self.segment = segment; self.enabled = enabled; self.active = active
        self.onDirty = onDirty; self.requestReview = requestReview
        self.revisionIdentity = revisionIdentity; self.currentRevisionIdentity = currentRevisionIdentity
        // Empty by default. Having a device implementation is not acceptance of
        // a backend contract, a privacy declaration or a sensor grant.
        _stage = State(initialValue: PlayKitSensorStageModel(kind: kind, segment: segment,
            provider: makeSensorProvider?() ?? PlayKitDormantSensorProvider(), revisionIdentity: revisionIdentity))
    }

    var body: some View {
        VStack(spacing: 20) {
            kicker
            Text(LocalizedStringKey("playkit.sensor.purpose." + kind.rawValue))
                .cyText(.body).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("playkit.sensor.purpose")
            if kind == .quietHold || kind == .shout { Text("playkit.sensor.audioPrivacy").cyText(.bodyCompact).foregroundStyle(.secondary) }
            if kind == .compass { Text("playkit.compass.caution").cyText(.bodyCompact).foregroundStyle(.secondary) }
            if let error = stage.issue {
                CYStatusChip(LocalizedStringKey("playkit.sensor.error." + error.rawValue), tone: .danger, systemImage: "exclamationmark.triangle")
                    .accessibilityIdentifier("playkit.sensor.issue")
                if error == .permissionDenied, let settingsURL = Self.settingsURL {
                    CYPillButton("playkit.media.openSettings", style: .secondary, systemImage: "gear") { openURL(settingsURL) }
                        .accessibilityIdentifier("playkit.sensor.openSettings")
                }
            }
            sensorBoard
            Text(LocalizedStringKey("playkit.sensor.phase." + stage.phase.rawValue))
                .cyText(.cardTitle).accessibilityIdentifier("playkit.sensor.phase")
            if stage.phase == .calibrating {
                NativeSensorCalibrationView(kind: kind, startedAt: stage.calibrationStartedAt ?? Date(), seconds: stage.calibrationSeconds)
            }
            // One white primary (std-refs §5): review, start and calibrate are mutually exclusive phases of one capsule.
            if let primary = phasePrimary {
                CYPillButton(primary.title, action: primary.action)
                    .disabled(primary.disabled)
                    .accessibilityIdentifier(primary.identifier)
            }
            if [.authorizing, .calibrating, .running, .ready].contains(stage.phase) {
                Button("playkit.sensor.stop", role: .cancel) { stage.interrupt(.interrupted) }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.sensor.stop")
            }
            if !stage.supported { Text("playkit.sensor.error.configurationUnavailable").cyText(.bodyCompact) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical)
        .cyDomainScreen(.game)
        .tint(CYColor.gameAccent)
        .onAppear { stage.isActive = active }
        .onChange(of: revisionIdentity) { _, next in stage.updateRevision(next, segment: segment) }
        .onChange(of: active) { _, value in stage.isActive = value; if !value { stage.interrupt(.interrupted) } }
        .onChange(of: scenePhase) { _, value in
            // An OS permission prompt can make the scene inactive, before there
            // is any stream. Background always invalidates the whole attempt.
            if value == .background || (value != .active && stage.phase != .authorizing) { stage.interrupt(.interrupted) }
        }
        .onDisappear { stage.interrupt(.interrupted) }
        .cyHapticEvent(.sensorShakeHit, trigger: stage.ball.hits) { old, next in kind == .ballShake && next > old }
        .cyHapticEvent(.sensorQuietWarn, trigger: stage.quiet.exceeded) { old, next in kind == .quietHold && !old && next }
        .cyHapticEvent(.sensorCompassAlign, trigger: stage.compass.aligned) { old, next in kind == .compass && !old && next }
        .cyHapticEvent(.sensorShoutTick, trigger: Int((stage.shout.heldSeconds * 4).rounded(.down))) { old, next in
            kind == .shout && stage.phase == .running && next > old
        }
        .onChange(of: stage.phase) { old, next in
            guard old != .measured, next == .measured else { return }
            UIKitHapticsDriver.ensureInstalled()
            switch kind {
            case .ballShake: HapticsService.shared.play(.sensorShakeComplete)
            case .quietHold: HapticsService.shared.play(.sensorQuietComplete)
            case .compass: HapticsService.shared.play(.sensorCompassComplete)
            case .shout: HapticsService.shared.play(.sensorShoutComplete)
            default: break
            }
        }
        .accessibilityIdentifier("playkit.sensor." + kind.rawValue)
    }

    /// The mini-program's one-line goal above each sensor board.
    @ViewBuilder private var kicker: some View {
        Group {
            switch kind {
            case .ballShake:
                Text("playkit.ball.kicker \(stage.ball.goal)")
                if stage.ball.limitSeconds > 0 { Text("playkit.ball.limitLine \(decimal(stage.ball.limitSeconds))").cyText(.body) }
            case .quietHold: Text("playkit.quiet.kicker")
            case .shout: Text("playkit.shout.kicker")
            case .compass: Text("playkit.compass.kicker")
            default: EmptyView()
            }
        }
        .cyText(.meta).foregroundStyle(.secondary)
        .accessibilityIdentifier("playkit.sensor.kicker")
    }

    @ViewBuilder private var sensorBoard: some View {
        switch kind {
        case .ballShake:
            VStack(spacing: 12) {
                HStack {
                    LabeledContent("playkit.ball.hits") { Text(verbatim: "\(stage.ball.hits) / \(stage.ball.goal)").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotal \(stage.ball.hits) \(stage.ball.goal)")) }
                    if stage.ball.limitSeconds > 0 {
                        LabeledContent("playkit.sensor.secondsLeft") { Text(verbatim: decimal(max(0, stage.ball.limitSeconds - stage.ball.elapsedSeconds))).monospacedDigit() }
                    }
                }
                GeometryReader { geometry in
                    ZStack(alignment: .topLeading) {
                        Color(.secondarySystemBackground)
                        Circle().fill(CYColor.brand)
                            .frame(width: geometry.size.width * PlayKitBallRun.radius * 2 / PlayKitBallRun.width, height: geometry.size.width * PlayKitBallRun.radius * 2 / PlayKitBallRun.width)
                            .position(x: geometry.size.width * stage.ball.x / PlayKitBallRun.width, y: geometry.size.height * stage.ball.y / PlayKitBallRun.height)
                    }.clipped()
                }.aspectRatio(PlayKitBallRun.width / PlayKitBallRun.height, contentMode: .fit)
                    .accessibilityElement(children: .ignore).accessibilityLabel(Text("playkit.ball.board"))
                Text("playkit.ball.instruction").cyText(.bodyCompact)
            }
        case .quietHold, .shout:
            let level = kind == .quietHold ? stage.quiet.level : stage.shout.level
            let warning = kind == .quietHold ? stage.quiet.warningThreshold : stage.shout.warningThreshold
            let threshold = kind == .quietHold ? stage.quiet.stopThreshold : stage.shout.loudThreshold
            let held = kind == .quietHold ? stage.quiet.heldSeconds : stage.shout.heldSeconds
            let total = kind == .quietHold ? stage.quiet.targetSeconds : stage.shout.targetSeconds
            let color: Color = level > threshold ? .red : level > warning ? .orange : .green
            VStack(spacing: 12) {
                Text(verbatim: decimal(max(0, total - held))).cyText(.dataXL).monospacedDigit()
                    .accessibilityLabel(Text("playkit.sensor.secondsLeft"))
                    .accessibilityValue(Text(verbatim: decimal(max(0, total - held))))
                Gauge(value: level, in: 0...1) { Text("playkit.audio.livePeak") }.tint(color)
                Label(LocalizedStringKey(level > threshold ? "playkit.audio.hot" : level > warning ? "playkit.audio.warning" : "playkit.audio.quiet"),
                      systemImage: level > threshold ? "waveform" : "waveform.path")
                    .foregroundStyle(color)
                ProgressView(value: held, total: total).accessibilityLabel(Text("playkit.sensor.holdProgress"))
                if kind == .quietHold { Text("playkit.quiet.relative").cyText(.bodyCompact).foregroundStyle(.secondary) }
                if kind == .quietHold, stage.quiet.exceeded { Text("playkit.quiet.limitReached") }
                if kind == .shout { Text("playkit.shout.continuous").cyText(.bodyCompact) }
            }
        case .compass:
            VStack(spacing: 12) {
                ZStack {
                    Circle().stroke(.secondary.opacity(0.4), lineWidth: 2)
                    ForEach(0..<12) { mark in
                        Capsule().fill(Color.secondary).frame(width: 2, height: mark % 3 == 0 ? 18 : 10)
                            .offset(y: -105).rotationEffect(.degrees(Double(mark) * 30))
                    }
                    Image(systemName: "location.north.fill").resizable().scaledToFit().frame(width: 60, height: 72)
                        .foregroundStyle(stage.compass.aligned ? Color.green : CYColor.brand)
                        .rotationEffect(.degrees(stage.compass.needleDegrees))
                        .opacity(stage.compass.heading == nil ? 0.25 : 1)
                        .animation(reduceMotion ? nil : CYMotion.track, value: stage.compass.needleDegrees)
                }.frame(width: 240, height: 240).accessibilityHidden(true)
                LabeledContent("playkit.compass.target") { Text(verbatim: "\(Int(stage.compass.target))°").monospacedDigit() }
                if let heading = stage.compass.heading {
                    LabeledContent("playkit.compass.heading") { Text(verbatim: "\(Int(heading.rounded()) % 360)°").monospacedDigit() }
                    if stage.compass.lowAccuracy { Label("playkit.compass.lowAccuracy", systemImage: "exclamationmark.triangle") }
                    else if stage.compass.aligned { Label("playkit.compass.hold", systemImage: "scope") }
                    else {
                        HStack {
                            Text(LocalizedStringKey(stage.compass.signedDelta > 0 ? "playkit.compass.turnRight" : "playkit.compass.turnLeft"))
                            Text(verbatim: "\(Int(abs(stage.compass.signedDelta).rounded()))°").monospacedDigit()
                        }
                    }
                } else { Text("playkit.compass.waitingHeading") }
                ProgressView(value: stage.compass.heldSeconds, total: stage.compass.holdSeconds)
                    .accessibilityLabel(Text("playkit.sensor.holdProgress"))
                LabeledContent("playkit.sensor.secondsLeft") { Text(verbatim: decimal(max(0, stage.compass.holdSeconds - stage.compass.heldSeconds))).monospacedDigit() }
            }
        default: EmptyView()
        }
    }
    private func decimal(_ number: Double) -> String { String(format: "%.1f", number) }
    private static var settingsURL: URL? {
        #if canImport(UIKit)
        URL(string: UIApplication.openSettingsURLString)
        #else
        nil
        #endif
    }
}

/// The sensor challenge's one primary action for the current phase.
private struct PlayKitSensorPhasePrimary {
    let title: LocalizedStringKey
    let identifier: String
    let disabled: Bool
    let action: () -> Void
}

extension PlayKitSensorChallengeView {
    fileprivate var phasePrimary: PlayKitSensorPhasePrimary? {
        switch stage.phase {
        case .measured:
            return PlayKitSensorPhasePrimary(
                title: "playkit.review",
                identifier: "playkit.sensor.review",
                disabled: !enabled || !active || stage.payload == nil
            ) {
                guard let payload = stage.payload else { return }
                requestReview(stage.submitAction, payload, {})
            }
        case .ready:
            return PlayKitSensorPhasePrimary(
                title: "playkit.sensor.reviewStart",
                identifier: "playkit.sensor.start",
                disabled: !enabled || !active
            ) {
                let token = stage.attempt
                requestReview("START_CHALLENGE", ["game": .string(kind.rawValue)]) {
                    // The parent calls only after a successful, current server
                    // acknowledgement. A stale callback cannot restart sensors.
                    if stage.startAfterAcknowledgement(attempt: token, revisionIdentity: currentRevisionIdentity?() ?? revisionIdentity) { onDirty() }
                }
            }
        case .idle, .interrupted:
            return PlayKitSensorPhasePrimary(
                title: LocalizedStringKey(kind == .compass ? "playkit.compass.begin" : "playkit.sensor.calibrate"),
                identifier: "playkit.sensor.calibrate",
                disabled: !enabled || !active || !stage.supported
            ) {
                onDirty(); stage.begin(active: active)
            }
        default:
            return nil
        }
    }
}

/// Sensor values remain local and ephemeral. Review receives only the established
/// UI detail. The host owns wire-unit conversion. No local passed, submitted,
/// completion or reward field is set.
@MainActor @Observable final class PlayKitSensorStageModel {
    enum Phase: String { case idle, authorizing, calibrating, ready, running, measured, interrupted }
    let kind: PlayKitScreenKind
    let provider: any PlayKitSensorProviding
    var phase = Phase.idle
    /// MP `cy-play-calibrate`: when the calibration window opened, so the bar can fill over its length.
    var calibrationStartedAt: Date?
    var issue: PlayKitSensorError?
    var isActive = true
    var attempt = UUID()
    private var revisionIdentity: String
    var quiet: PlayKitQuietRun
    var ball: PlayKitBallRun
    var compass: PlayKitCompassRun
    var shout: PlayKitShoutRun
    private var samplesTask: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private var continuity: PlayKitSensorContinuity?
    private var streamToken = UUID()
    /// The open compass run is turned by hand (HTML `play-sensor`: 向左转 / 向右转), after the compass itself failed.
    private(set) var byHand = false
    /// Where the hand-turned dial faces, 0 to 359.
    private(set) var handBearing = 0.0
    /// This run's own failed-read report is on its way: its answer must not end the run.
    private var reportOut = false

    init(kind: PlayKitScreenKind, segment: PlayWireValue, provider: any PlayKitSensorProviding, revisionIdentity: String = "") {
        self.kind = kind; self.provider = provider; self.revisionIdentity = revisionIdentity
        quiet = Self.makeQuiet(segment)
        ball = Self.makeBall(segment)
        compass = .init(target: segment["bearing"].double ?? 0, tolerance: segment["tolerance"].double ?? 15, holdSeconds: segment["holdSeconds"].double ?? 3)
        shout = .init(seconds: segment["seconds"].double ?? 5)
    }
    private static func makeQuiet(_ segment: PlayWireValue) -> PlayKitQuietRun {
        let seconds = segment["seconds"].double ?? 0
        return .init(seconds: seconds > 0 ? seconds : 15)
    }
    private static func makeBall(_ segment: PlayWireValue) -> PlayKitBallRun {
        let goal = segment["goal"].integer ?? 0
        return .init(goal: goal > 0 ? goal : 30, limitSeconds: segment["timed"].bool == true ? (segment["seconds"].double ?? 0) : 0)
    }
    /// MP `calibrate-ms`: ballshake 1200, quiethold / shout 2000 (the Core runs wait the same windows).
    var calibrationSeconds: TimeInterval { kind == .ballShake ? 1.2 : 2 }
    var sensorKind: PlayKitSensorKind { kind == .ballShake ? .acceleration : kind == .compass ? .heading : .soundPeak }
    var supported: Bool { provider.supported.contains(sensorKind) }
    var submitAction: String {
        switch kind {
        case .ballShake: return "SUBMIT_BALL_SHAKE"
        case .quietHold: return "SUBMIT_QUIET_HOLD"
        case .compass: return "SUBMIT_COMPASS"
        case .shout: return "SUBMIT_SHOUT"
        default: return ""
        }
    }
    var payload: [String: PlayWireValue]? {
        guard phase == .measured else { return nil }
        switch kind {
        case .ballShake: return ["hits": .integer(Int64(ball.hits))]
        case .quietHold: return quiet.reviewDetail
        case .compass:
            guard let bearing = compass.submittedBearing else { return nil }; return ["bearing": .integer(Int64(bearing))]
        case .shout: return ["heldMs": .integer(Int64((shout.heldSeconds * 1000).rounded(.down)))]
        default: return nil
        }
    }
    func begin(active: Bool) {
        guard active, supported, [.idle, .interrupted].contains(phase) else { return }
        isActive = active; attempt = UUID(); issue = nil
        openStream(afterAcknowledgement: false)
    }
    /// The compass gave nothing (refused, missing, silent): the player turns the dial. It is the same run with the same
    /// tolerance and hold, and it starts 130° away from the target as in the HTML, so nothing is aligned by itself.
    func beginByHand(active: Bool) {
        guard kind == .compass, active, [.idle, .interrupted].contains(phase) else { return }
        stopStream()
        isActive = active; attempt = UUID(); issue = nil
        byHand = true
        handBearing = PlayKitCompassRun.normalized((compass.target - 130).rounded())
        compass.begin(); phase = .running
        let token = UUID(); streamToken = token
        samplesTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.streamToken == token, self.isActive else { return }
                self.compass.ingest(bearing: self.handBearing, accuracy: 0, timestamp: ProcessInfo.processInfo.systemUptime)
                self.follow(self.compass.phase.rawValue)
                if self.phase == .measured { self.stopStream(); return }
                if self.phase == .interrupted { self.interrupt(.interrupted); return }
                do { try await Task.sleep(nanoseconds: 50_000_000) } catch { return }
            }
        }
    }
    func turnHand(to degrees: Double) {
        guard byHand, phase == .running else { return }
        handBearing = PlayKitCompassRun.normalized(degrees.rounded())
    }
    /// The compass reports a failed read after 20 s while the run goes on.
    func reportsWhileRunning() { reportOut = phase == .running }
    @discardableResult func startAfterAcknowledgement(attempt token: UUID, revisionIdentity: String) -> Bool {
        guard attempt == token, isActive, phase == .ready else { return false }
        self.revisionIdentity = revisionIdentity
        openStream(afterAcknowledgement: true); return true
    }
    /// MP 提交本次撞击: a team ballshake run can be handed in before its goal or time is up.
    func finishBallRun() {
        guard kind == .ballShake, phase == .running else { return }
        ball.finishNow(); phase = .measured; stopStream()
    }
    /// MP ballshake ◀ ▲ ▼ ▶ (`onNudge`): one push on the ball, for a phone that cannot be tilted or shaken. It is the push
    /// of a shake with a chosen direction (`x` right, `y` down), so hits still come only from the edges.
    func pushBall(x: Double, y: Double) {
        guard kind == .ballShake, phase == .running, x != 0 || y != 0 else { return }
        let turn = atan2(y, x) / (2 * .pi)
        ball.kickIfShaken(x: PlayKitBallRun.shakeMagnitude + 1, y: 0, z: 0,
                          timestamp: ProcessInfo.processInfo.systemUptime, randomUnit: turn < 0 ? turn + 1 : turn)
    }
    /// The compass START_CHALLENGE acknowledgement belongs to the open run: take its revision without restarting.
    func adoptRevision(_ next: String) { revisionIdentity = next }
    func updateRevision(_ next: String, segment: PlayWireValue) {
        guard revisionIdentity != next else { return }
        if reportOut, phase == .running, keepsCompass(segment) {
            // The answer to the run's own report (it may bring `canSkip`): the run goes on.
            reportOut = false; revisionIdentity = next
            return
        }
        // A measured run was handed in, so this is its answer, not an interruption.
        let answered = phase == .measured
        interrupt(.interrupted); revisionIdentity = next
        if answered { phase = .idle; issue = nil }
        quiet = Self.makeQuiet(segment)
        ball = Self.makeBall(segment)
        compass = .init(target: segment["bearing"].double ?? 0, tolerance: segment["tolerance"].double ?? 15, holdSeconds: segment["holdSeconds"].double ?? 3)
        shout = .init(seconds: segment["seconds"].double ?? 5)
    }
    private func keepsCompass(_ segment: PlayWireValue) -> Bool {
        let next = PlayKitCompassRun(target: segment["bearing"].double ?? 0, tolerance: segment["tolerance"].double ?? 15, holdSeconds: segment["holdSeconds"].double ?? 3)
        return kind == .compass && next.target == compass.target && next.tolerance == compass.tolerance && next.holdSeconds == compass.holdSeconds
    }
    private func openStream(afterAcknowledgement: Bool) {
        stopStream(); phase = .authorizing
        let token = UUID(); streamToken = token
        samplesTask = Task { [weak self] in
            guard let self else { return }
            do {
                if let authorizing = self.provider as? any PlayKitSensorAuthorizing { try await authorizing.prepare(self.sensorKind) }
                guard !Task.isCancelled, self.streamToken == token, self.isActive else { return }
                if self.kind == .compass { self.compass.begin(); self.phase = .running }
                else if afterAcknowledgement {
                    switch self.kind {
                    case .ballShake: self.ball.beginAfterAcknowledgement()
                    case .quietHold: self.quiet.beginAfterAcknowledgement()
                    case .shout: self.shout.beginAfterAcknowledgement()
                    default: break
                    }
                    self.phase = .running
                } else {
                    switch self.kind {
                    case .ballShake: self.ball.calibrate()
                    case .quietHold: self.quiet.calibrate()
                    case .shout: self.shout.calibrate()
                    default: break
                    }
                    self.calibrationStartedAt = Date()
                    self.phase = .calibrating
                }
                self.continuity = .init(kind: self.sensorKind, now: ProcessInfo.processInfo.systemUptime)
                self.startWatchdog(token: token)
                for try await sample in self.provider.samples(self.sensorKind) {
                    guard !Task.isCancelled, self.streamToken == token, self.isActive else { return }
                    guard self.continuity?.accept(sample, now: ProcessInfo.processInfo.systemUptime) == true else {
                        self.interrupt(.missingSamples); return
                    }
                    self.ingest(sample)
                    if self.phase == .ready || self.phase == .measured { self.stopStream(); return }
                    if self.phase == .interrupted { return }
                }
                guard self.streamToken == token, !Task.isCancelled else { return }
                self.interrupt(.missingSamples)
            } catch {
                guard self.streamToken == token, !Task.isCancelled else { return }
                self.interrupt(error as? PlayKitSensorError ?? .sensorUnavailable)
            }
        }
    }
    private func ingest(_ sample: PlayKitSensorSample) {
        switch sample {
        case let .acceleration(x, y, z, timestamp) where kind == .ballShake:
            ball.kickIfShaken(x: x, y: y, z: z, timestamp: timestamp, randomUnit: Double.random(in: 0...1))
            // CoreMotion points along gravity (right edge down: +x, bottom edge down: −y). The run's axes point the other
            // way, so they are turned here; without it the ball rolled uphill.
            ball.ingest(x: -x, y: -y, timestamp: timestamp, randomUnit: Double.random(in: 0...1)); follow(ball.phase.rawValue)
        case let .soundPeak(peak, timestamp) where kind == .quietHold:
            quiet.ingest(peak: peak, timestamp: timestamp); follow(quiet.phase.rawValue)
        case let .soundPeak(peak, timestamp) where kind == .shout:
            shout.ingest(peak: peak, timestamp: timestamp); follow(shout.phase.rawValue)
        case let .heading(bearing, accuracy, timestamp) where kind == .compass:
            compass.ingest(bearing: bearing, accuracy: accuracy, timestamp: timestamp); follow(compass.phase.rawValue)
        default: interrupt(.sensorUnavailable)
        }
        if phase == .interrupted { interrupt(.missingSamples) }
    }
    /// Samples arrive many times a second. The phase is written only when it changes, so a sample alone never redraws
    /// what reads only the phase.
    private func follow(_ run: String) {
        let next = Phase(rawValue: run) ?? .interrupted
        if phase != next { phase = next }
    }
    private func startWatchdog(token: UUID) {
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 100_000_000) } catch { return }
                guard let self, self.streamToken == token else { return }
                if self.continuity?.expired(now: ProcessInfo.processInfo.systemUptime) == true { self.interrupt(.missingSamples); return }
            }
        }
    }
    func interrupt(_ error: PlayKitSensorError) {
        attempt = UUID(); stopStream()
        // Even a measured result is discarded on navigation/session interruption;
        // no old sensor evidence can be reviewed in a new session or retry.
        quiet = .init(seconds: quiet.targetSeconds)
        ball = .init(goal: ball.goal, limitSeconds: ball.limitSeconds)
        compass = .init(target: compass.target, tolerance: compass.tolerance, holdSeconds: compass.holdSeconds)
        shout = .init(seconds: shout.targetSeconds)
        byHand = false; reportOut = false
        guard phase != .idle else { return }
        // A refusal or a failed read stays on screen: the answer to its report also ends here, as a plain interruption.
        if phase != .interrupted || error != .interrupted { issue = error }
        phase = .interrupted
    }
    private func stopStream() {
        streamToken = UUID(); samplesTask?.cancel(); samplesTask = nil
        watchdog?.cancel(); watchdog = nil; continuity = nil; provider.cancel()
    }
}

// MARK: - V11 Fullscreen Interactive Sensor & Reflex Mini-Games

/// Kit fallback copy in the in-app language, for places that can't read `\.locale` (init defaults,
/// `PlayKitScreen` form fallbacks passed to these views as plain strings).
enum PlayKitFallbackCopy {
    static var locale: Locale { AppLanguageRuntime.active?.locale ?? .current }
    static func text(_ key: String.LocalizationValue) -> String { appLocalized(key, locale: locale) }
}

/// OLED-dark Liquid Glass fortune shaker / 8-ball mini-game.
@MainActor struct CYPlayKitBallShakeView: View {
    let title: String
    let subtitle: String
    let fortunes: [String]
    let targetShakes: Int
    var onComplete: ((String) -> Void)?

    @State private var shakeCount = 0
    @State private var shakeOffset: CGSize = .zero
    @State private var glowScale: CGFloat = 1
    @State private var revealedFortune: String?
    @State private var shakeTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    nonisolated static var defaultFortunes: [String] {
        [
            PlayKitFallbackCopy.text("playkit.v11.ballShake.fortune1"),
            PlayKitFallbackCopy.text("playkit.v11.ballShake.fortune2"),
            PlayKitFallbackCopy.text("playkit.v11.ballShake.fortune3"),
            PlayKitFallbackCopy.text("playkit.v11.ballShake.fortune4"),
            PlayKitFallbackCopy.text("playkit.v11.ballShake.fortune5"),
            PlayKitFallbackCopy.text("playkit.v11.ballShake.fortune6")
        ]
    }

    init(
        title: String = PlayKitFallbackCopy.text("playkit.v11.ballShake.title"),
        subtitle: String = PlayKitFallbackCopy.text("playkit.v11.ballShake.subtitle"),
        fortunes: [String] = CYPlayKitBallShakeView.defaultFortunes,
        targetShakes: Int = 3,
        onComplete: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.fortunes = fortunes.isEmpty ? [PlayKitFallbackCopy.text("playkit.v11.ballShake.fallbackFortune")] : fortunes
        self.targetShakes = max(1, targetShakes)
        self.onComplete = onComplete
    }

    private var progressRatio: Double {
        min(1, Double(shakeCount) / Double(targetShakes))
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x6) {
            VStack(spacing: CYDS.Space.x2) {
                Text(verbatim: title)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text(verbatim: subtitle)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, CYDS.Space.x4)

            Spacer(minLength: CYDS.Space.x2)

            ballOrb

            progressPills

            if let fortune = revealedFortune {
                fortuneCard(fortune)
                    .transition(.opacity)
            }

            Spacer(minLength: CYDS.Space.x2)

            actionRow
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .onDisappear { shakeTask?.cancel() }
        .accessibilityIdentifier("playkit.v11.ballShake")
    }

    private var ballOrb: some View {
        let auraColor = revealedFortune != nil ? CYDS.Tone.success : CYDS.Tone.link
        return Button(action: triggerShake) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [auraColor.opacity(0.32), auraColor.opacity(0.06), Color.clear],
                            center: .center,
                            startRadius: 24,
                            endRadius: 128
                        )
                    )
                    .frame(width: 240, height: 240)
                    .scaleEffect(reduceMotion ? 1 : glowScale)

                Circle()
                    .fill(CYDS.Tone.card)
                    .frame(width: 172, height: 172)
                    .overlay(
                        Circle()
                            .strokeBorder(CYDS.Tone.text.opacity(0.18), lineWidth: 1)
                    )
                    .cyGlass(in: Circle())

                VStack(spacing: CYDS.Space.x1) {
                    Image(systemName: revealedFortune == nil ? "sparkles" : "checkmark.seal.fill")
                        .cyText(.pageTitle)
                        .foregroundStyle(revealedFortune == nil ? CYDS.Tone.text : CYDS.Tone.success)
                    Text(verbatim: revealedFortune == nil ? "\(shakeCount) / \(targetShakes)" : appLocalized("playkit.v11.ballShake.drawn", locale: locale))
                        .cyText(.numericTitle, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
            .offset(reduceMotion ? .zero : shakeOffset)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(revealedFortune == nil ? "playkit.v11.ballShake.orbA11y" : "playkit.v11.ballShake.revealedA11y"))
        .accessibilityIdentifier("playkit.v11.ballShake.orb")
    }

    private var progressPills: some View {
        HStack(spacing: CYDS.Space.x2) {
            ForEach(0..<targetShakes, id: \.self) { index in
                Capsule()
                    .fill(index < shakeCount ? CYDS.Tone.text : CYDS.Tone.raised)
                    .frame(width: 28, height: 6)
            }
        }
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: shakeCount)
        .accessibilityHidden(true)
    }

    private func fortuneCard(_ fortune: String) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Label {
                Text("playkit.v11.ballShake.fortuneLabel")
                    .cyText(.caption, weight: .semibold)
            } icon: {
                Image(systemName: "wand.and.stars")
            }
            .foregroundStyle(CYDS.Tone.text2)

            Text(verbatim: fortune)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityIdentifier("playkit.v11.ballShake.result")
    }

    /// One white primary (std-refs §5): shake before the reveal, confirm after it; retry is the secondary beside it.
    private var actionRow: some View {
        HStack(spacing: CYDS.Space.x3) {
            if revealedFortune != nil {
                Button("再摇一次") { reset() }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.v11.ballShake.retry")
            }
            Button(revealedFortune == nil ? shakeButtonTitle : "确认线索") {
                if let fortune = revealedFortune { onComplete?(fortune) } else { triggerShake() }
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier(revealedFortune == nil ? "playkit.v11.ballShake.trigger" : "playkit.v11.ballShake.confirm")
        }
    }

    private var shakeButtonTitle: LocalizedStringKey {
        shakeCount == 0 ? "playkit.v11.ballShake.shake" : "playkit.v11.ballShake.keepShaking \(shakeCount) \(targetShakes)"
    }

    private func triggerShake() {
        guard revealedFortune == nil else { return }
        CYHaptics.impactMedium.play()
        let next = min(targetShakes, shakeCount + 1)
        shakeTask?.cancel()
        if !reduceMotion {
            CYMotion.animate(.snappy, reduceMotion: false) {
                shakeOffset = CGSize(width: next.isMultiple(of: 2) ? -14 : 14, height: -6)
                glowScale = 1.08 + progressRatio * 0.06
            }
            shakeTask = Task {
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled else { return }
                CYMotion.animate(.smooth, reduceMotion: false) {
                    shakeOffset = .zero
                    glowScale = 1
                }
            }
        }
        CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
            shakeCount = next
            if next >= targetShakes {
                let picked = fortunes.randomElement() ?? fortunes[0]
                revealedFortune = picked
                CYHaptics.success.play()
            }
        }
    }

    private func reset() {
        CYHaptics.selection.play()
        CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
            shakeCount = 0
            revealedFortune = nil
            shakeOffset = .zero
            glowScale = 1
        }
    }
}

/// OLED-dark zen press-and-hold quiet progress ring mini-game.
@MainActor struct CYPlayKitQuietHoldView: View {
    let title: String
    let subtitle: String
    let durationSeconds: Double
    var onComplete: ((String) -> Void)?

    @State private var isHolding = false
    @State private var elapsed: Double = 0
    @State private var completed = false
    @State private var notice: String?
    @State private var holdTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    init(
        title: String = PlayKitFallbackCopy.text("playkit.v11.quietHold.title"),
        subtitle: String = PlayKitFallbackCopy.text("playkit.v11.quietHold.subtitle"),
        durationSeconds: Double = 8,
        onComplete: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.durationSeconds = max(3, durationSeconds)
        self.onComplete = onComplete
    }

    private var progress: Double {
        min(1, elapsed / durationSeconds)
    }

    private var remaining: Double {
        max(0, durationSeconds - elapsed)
    }

    private var ringTone: Color {
        if completed { return CYDS.Tone.success }
        if isHolding { return CYDS.Tone.success }
        return notice == nil ? CYDS.Tone.text2 : CYDS.Tone.danger
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x6) {
            VStack(spacing: CYDS.Space.x2) {
                Text(verbatim: title)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text(verbatim: notice ?? subtitle)
                    .cyText(.bodyCompact)
                    .foregroundStyle(notice == nil ? CYDS.Tone.text2 : CYDS.Tone.danger)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, CYDS.Space.x4)

            Spacer(minLength: CYDS.Space.x2)

            zenRing

            if completed {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(CYDS.Tone.success)
                    Text("playkit.v11.quietHold.done \(Int(durationSeconds))")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x3)
                .cyGlass(in: Capsule())
                .accessibilityIdentifier("playkit.v11.quietHold.done")
            }

            Spacer(minLength: CYDS.Space.x2)

            bottomControl
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .onDisappear { cancelHold(interrupted: false) }
        .accessibilityIdentifier("playkit.v11.quietHold")
    }

    private var zenRing: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [ringTone.opacity(isHolding || completed ? 0.28 : 0.10), Color.clear],
                        center: .center,
                        startRadius: 30,
                        endRadius: 140
                    )
                )
                .frame(width: 260, height: 260)

            Circle()
                .stroke(CYDS.Tone.raised, lineWidth: 10)
                .frame(width: 204, height: 204)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(ringTone, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 204, height: 204)
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: progress)

            VStack(spacing: CYDS.Space.x1) {
                Text(verbatim: String(format: "%.1f", remaining))
                    .cyText(.data2XL, monospacedDigit: true)
                    .foregroundStyle(completed ? CYDS.Tone.success : CYDS.Tone.text)
                Text(completed ? "common.done" : isHolding ? "playkit.v11.quietHold.holding" : "playkit.v11.quietHold.start")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .scaleEffect(isHolding && !reduceMotion ? 0.97 : 1)
        .animation(CYMotion.token(.press, reduceMotion: reduceMotion), value: isHolding)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isHolding && !completed { startHold() }
                }
                .onEnded { _ in
                    if isHolding && !completed { cancelHold(interrupted: true) }
                }
        )
        .accessibilityLabel(Text(completed ? "playkit.v11.quietHold.doneA11y" : "playkit.v11.quietHold.ringA11y"))
        .accessibilityIdentifier("playkit.v11.quietHold.ring")
    }

    @ViewBuilder private var bottomControl: some View {
        if completed {
            HStack(spacing: CYDS.Space.x3) {
                Button("再试一次") { reset() }
                    .buttonStyle(.cy(.secondary))
                Button("完成打卡") { onComplete?("\(Int(durationSeconds))s") }
                    .buttonStyle(.cy(.primary))
            }
        } else {
            Text(isHolding ? "playkit.v11.quietHold.keepHolding" : "playkit.v11.quietHold.holdHint")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text3)
                .frame(minHeight: CYDS.Size.button)
        }
    }

    private func startHold() {
        isHolding = true
        notice = nil
        CYHaptics.impactLight.play()
        holdTask?.cancel()
        holdTask = Task {
            let started = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled else { return }
                let nowElapsed = Date().timeIntervalSince(started)
                elapsed = min(durationSeconds, nowElapsed)
                if nowElapsed >= durationSeconds {
                    completed = true
                    isHolding = false
                    CYHaptics.success.play()
                    onComplete?("\(Int(durationSeconds))s")
                    return
                }
            }
        }
    }

    private func cancelHold(interrupted: Bool) {
        holdTask?.cancel()
        holdTask = nil
        isHolding = false
        if interrupted && !completed {
            CYHaptics.warning.play()
            CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
                elapsed = 0
                notice = appLocalized("playkit.v11.quietHold.released", locale: locale)
            }
        }
    }

    private func reset() {
        CYHaptics.selection.play()
        holdTask?.cancel()
        holdTask = nil
        CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
            elapsed = 0
            completed = false
            isHolding = false
            notice = nil
        }
    }
}

/// OLED-dark 3-state reflex test (waiting -> ready-green flash -> tap latency ms + best-of-3 pills).
@MainActor struct CYPlayKitReactionView: View {
    private enum Phase: Equatable {
        case idle, waiting, ready, early, roundResult, done
    }

    let title: String
    let totalRounds: Int
    var onComplete: ((String) -> Void)?

    @State private var phase: Phase = .idle
    @State private var results: [Int] = []
    @State private var readyAt: Date?
    @State private var lastMs: Int = 0
    @State private var waitTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    init(
        title: String = PlayKitFallbackCopy.text("playkit.reaction.kicker"),
        totalRounds: Int = 3,
        onComplete: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.totalRounds = max(1, totalRounds)
        self.onComplete = onComplete
    }

    private var bestMs: Int? { results.min() }

    private var stageTint: Color {
        switch phase {
        case .waiting: return CYDS.Tone.danger.opacity(0.28)
        case .ready: return CYDS.Tone.success.opacity(0.36)
        case .early: return CYDS.Tone.raised
        case .idle, .roundResult, .done: return CYDS.Tone.card
        }
    }

    private var headlineText: String {
        switch phase {
        case .idle: return "—"
        case .waiting: return appLocalized("playkit.reaction.big.wait", locale: locale)
        case .ready: return appLocalized("playkit.reaction.big.go", locale: locale)
        case .early: return appLocalized("playkit.reaction.big.early", locale: locale)
        case .roundResult: return "\(lastMs) ms"
        case .done: return "\(bestMs ?? lastMs) ms"
        }
    }

    private var subText: String {
        switch phase {
        case .idle: return appLocalized("playkit.v11.reaction.idle \(results.count + 1)", locale: locale)
        case .waiting: return appLocalized("playkit.reaction.sub.wait", locale: locale)
        case .ready: return appLocalized("playkit.v11.reaction.tapNow", locale: locale)
        case .early: return appLocalized("playkit.reaction.sub.early", locale: locale)
        case .roundResult: return appLocalized("playkit.v11.reaction.nice", locale: locale)
        case .done: return appLocalized("playkit.v11.reaction.best", locale: locale)
        }
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x5) {
            VStack(spacing: CYDS.Space.x3) {
                Text(verbatim: title)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                roundPills
            }
            .padding(.top, CYDS.Space.x4)

            Spacer()

            VStack(spacing: CYDS.Space.x3) {
                Text(verbatim: headlineText)
                    .cyText(.data2XL, monospacedDigit: true)
                    .foregroundStyle(phase == .ready ? CYDS.Tone.success : CYDS.Tone.text)
                Text(verbatim: subText)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, CYDS.Space.x5)

            Spacer()

            if phase == .done {
                HStack(spacing: CYDS.Space.x3) {
                    Button("再来一局") { reset() }
                        .buttonStyle(.cy(.secondary))
                    Button("提交成绩") { onComplete?("\(bestMs ?? lastMs)ms") }
                        .buttonStyle(.cy(.primary))
                }
            } else {
                Text("playkit.v11.reaction.fullScreen")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .frame(minHeight: CYDS.Size.button)
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            ZStack {
                CYDS.Tone.bg
                stageTint
            }
            .ignoresSafeArea()
            .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: phase)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: handleTap)
        .onDisappear { waitTask?.cancel() }
        .accessibilityIdentifier("playkit.v11.reaction")
    }

    private var roundPills: some View {
        HStack(spacing: CYDS.Space.x2) {
            ForEach(0..<totalRounds, id: \.self) { index in
                let value = results.indices.contains(index) ? results[index] : nil
                let isBest = value != nil && value == bestMs && results.count == totalRounds
                Text(verbatim: value.map { "\($0) ms" } ?? appLocalized("playkit.v11.reaction.round \(index + 1)", locale: locale))
                    .cyText(.caption, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(isBest ? CYDS.Tone.success : CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x1)
                    .cyGlass(in: Capsule())
            }
        }
    }

    private func handleTap() {
        switch phase {
        case .idle, .early, .roundResult:
            armRound()
        case .waiting:
            waitTask?.cancel()
            waitTask = nil
            CYHaptics.warning.play()
            phase = .early
        case .ready:
            measureTap()
        case .done:
            break
        }
    }

    private func armRound() {
        waitTask?.cancel()
        phase = .waiting
        readyAt = nil
        let delayMs = Int.random(in: 1400...3600)
        waitTask = Task {
            try? await Task.sleep(for: .milliseconds(delayMs))
            guard !Task.isCancelled else { return }
            readyAt = Date()
            CYHaptics.impactLight.play()
            phase = .ready
        }
    }

    private func measureTap() {
        guard let started = readyAt else { return }
        let ms = Int((Date().timeIntervalSince(started) * 1000).rounded())
        if ms < 120 {
            CYHaptics.warning.play()
            phase = .early
            return
        }
        lastMs = ms
        results.append(ms)
        if results.count >= totalRounds {
            CYHaptics.success.play()
            phase = .done
            onComplete?("\(bestMs ?? ms)ms")
        } else {
            CYHaptics.impactMedium.play()
            phase = .roundResult
        }
    }

    private func reset() {
        waitTask?.cancel()
        waitTask = nil
        CYHaptics.selection.play()
        results = []
        readyAt = nil
        lastMs = 0
        phase = .idle
    }
}
