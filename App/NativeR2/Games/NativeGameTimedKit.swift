import SwiftUI

// Template 3 · timing (reaction, stopwatch, countdown, typein).
// Apple reference: Clock → Stopwatch / Timer (one big value, start / stop as the prominent action).
// Logic is `PlayKitTimedChallengeView`'s, unchanged: the same `PlayKitTimingRun` /
// `PlayKitReactionRun` machines, START_CHALLENGE before every run, and the same
// SUBMIT_REACTION / SUBMIT_STOPWATCH / SUBMIT_COUNTDOWN / SUBMIT_TYPE_IN payloads.
// The primary action is published to the shell's bottom bar.
@MainActor struct NativeGameTimedKit: View {
    let kind: PlayKitScreenKind
    let segment: PlayWireValue
    let enabled: Bool
    let active: Bool
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    let revisionIdentity: String
    let currentRevisionIdentity: (() -> String)?
    let publish: (NativeGameSubmit?) -> Void
    @State private var expectedRevision = ""
    @State private var timing = PlayKitTimingRun()
    @State private var reaction: PlayKitReactionRun
    @State private var elapsed = 0
    @State private var input = ""
    @State private var ticker = UUID()
    @State private var mounted = false
    @State private var expired = false
    /// Countdown kit: wall-clock start of the acknowledged run, for the self-updating clock (display only).
    @State private var countdownStart: Date?
    /// Stopwatch kit: MP `round` (第 N 局), counted per acknowledged start.
    @State private var stopwatchRound = 0
    /// Stopwatch kit: the last stop's reading (MP `over` phase). It stays on screen after the submit resets the run, so a
    /// missed stop keeps 没停准 · deviation · 还有 N 次机会 with 再来一局 as the action; cleared when the next run starts.
    @State private var lastStopMs: Int?
    /// MP `_attemptAtRun`: the server challenge id held when this run started; only a newer one goes with the submit.
    @State private var attemptAtRun: Int?
    @FocusState private var typingFocused: Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale

    init(kind: PlayKitScreenKind, segment: PlayWireValue, enabled: Bool, active: Bool,
         onDirty: @escaping () -> Void, requestReview: @escaping PlayKitReviewRequest,
         revisionIdentity: String = "", currentRevisionIdentity: (() -> String)? = nil,
         publish: @escaping (NativeGameSubmit?) -> Void) {
        self.kind = kind; self.segment = segment; self.enabled = enabled; self.active = active
        self.onDirty = onDirty; self.requestReview = requestReview
        self.revisionIdentity = revisionIdentity; self.currentRevisionIdentity = currentRevisionIdentity
        self.publish = publish
        _reaction = State(initialValue: PlayTimedReactionConfiguration.makeRun(segment: segment))
    }

    /// Absent or non-finite seconds stay nil. A literal 0 stays 0.
    private var sourceSeconds: Double? {
        let value = segment[kind == .stopwatch ? "targetSeconds" : "seconds"].double
        guard let value, value.isFinite else { return nil }
        return value
    }
    private var seconds: Double { sourceSeconds ?? 0 }
    private var running: Bool { timing.phase == .running || [.waiting, .signal].contains(reaction.phase) }

    var body: some View {
        Group {
            configSection
                .onAppear { mounted = true; expectedRevision = currentRevisionIdentity?() ?? revisionIdentity }
                .onAppear {
                    if kind == .typeIn, input.isEmpty, let accepted = segment["acceptedInput"].text, !accepted.isEmpty { input = accepted }
                }
                .task(id: ticker) {
                    while mounted && active && running && !Task.isCancelled {
                        let now = ProcessInfo.processInfo.systemUptime
                        if kind == .reaction { reaction.tick(now: now) }
                        else if kind == .countdown {
                            // MP playkit-countdown `_tick`: at zero the kit reports 「我这边走完了」 (SUBMIT_COUNTDOWN, no number);
                            // the server still decides from its own START_CHALLENGE timestamp.
                            if let start = countdownStart, seconds > 0, Date().timeIntervalSince(start) >= seconds { finishCountdown(now: now) }
                        } else {
                            elapsed = timing.elapsed(now: now)
                            if kind == .typeIn, seconds > 0, elapsed >= Int(seconds * 1000) { timing.measure(now: now); typingFocused = false; expired = true }
                            if kind == .stopwatch, elapsed > Int((max(0, seconds) + 30) * 1000) { interrupt(); expired = true }
                        }
                        do { try await Task.sleep(for: .milliseconds(20)) } catch { break }
                    }
                }
                .onChange(of: revisionIdentity) { _, next in
                    if !expectedRevision.isEmpty && next != expectedRevision {
                        interrupt(); timing = PlayKitTimingRun(); reaction = PlayTimedReactionConfiguration.makeRun(segment: segment)
                        elapsed = 0; input = ""; expectedRevision = next
                    }
                }
                .onChange(of: active) { _, value in if !value { interrupt() } }
                .onChange(of: scenePhase) { _, value in if value != .active { interrupt() } }
                .onChange(of: submitKey, initial: true) { _, _ in publish(primaryAction) }
                .onDisappear { mounted = false; interrupt() }
            if kind == .reaction { reactionSections } else { timedSections }
            statusSection
        }
    }

    // MARK: Sections

    @ViewBuilder private var configSection: some View {
        Section {
            if kind == .reaction {
                LabeledContent {
                    Text(verbatim: PlayTimedDisplayLocalization.round(current: reaction.roundsMilliseconds.count, total: reaction.rounds, locale: locale)).monospacedDigit()
                } label: { Text("playkit.reaction.round") }
                if let goal = segment["goalMs"].integer, goal > 0 {
                    LabeledContent { Text(verbatim: PlayTimedDisplayLocalization.milliseconds(goal, locale: locale)).monospacedDigit() } label: { Text("playkit.reaction.goal") }
                }
            } else if kind == .typeIn {
                // MP playkit-typein `ti__attempt`: 第 N / M 次, only with an attempt cap (tries 0 = unlimited, no row).
                if let tries = segment["tries"].integer, tries > 0 {
                    let attempt = min(tries, max(0, segment["attempts"].integer ?? 0) + 1)
                    Text("playkit.type.attemptLabel \(attempt) \(tries)")
                        .monospacedDigit()
                        .accessibilityIdentifier("nativeGames.type.attempt")
                }
            } else if kind != .countdown {
                // MP playkit-countdown has one thing on screen (kicker + clock); its length is the idle clock itself.
                // Unknown target / tolerance rows are hidden (MP binds them only when the segment carries them), never a bare dash.
                if let known = sourceSeconds, known >= 0 {
                    LabeledContent {
                        Text(verbatim: PlayTimedDisplayLocalization.seconds(known, locale: locale)).monospacedDigit()
                    } label: { Text("playkit.challenge.target") }
                }
                if kind == .stopwatch {
                    if let tolerance = segment["toleranceMs"].integer {
                        LabeledContent {
                            Text(verbatim: PlayTimedDisplayLocalization.tolerance(tolerance, locale: locale)).monospacedDigit()
                        } label: { Text("playkit.stopwatch.tolerance") }
                    }
                    // MP `sw__tip`: the server's XP_BADGE_ONLY ceiling note under 目标 / 误差.
                    if segment["rewardCeiling"].text == "XP_BADGE_ONLY" {
                        Text("playkit.rewardNote.xpBadgeOnly").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            if kind == .stopwatch {
                // MP playkit-stopwatch intro `sw__eyebrow`: server `kicker`, default 精准停表.
                Text(verbatim: stopwatchEyebrow).accessibilityIdentifier("nativeGames.stopwatch.eyebrow")
            } else if kind == .typeIn {
                // MP playkit-typein `g-kicker`: the node title, default 打出这行字.
                Text(verbatim: typeInKicker).accessibilityIdentifier("nativeGames.type.kicker")
            } else if kind == .reaction {
                // MP playkit-reaction `rx__k`: server `kicker`, default 变绿就点.
                Text(verbatim: reactionKicker).accessibilityIdentifier("nativeGames.reaction.kicker")
            }
        } footer: {
            if kind == .stopwatch || kind == .reaction {
                // Mini-program footnote: a device reading for fun; backgrounding interrupts the local clock.
                Text("playkit.challenge.localNotice").accessibilityIdentifier("playkit.challenge.localNotice")
            }
        }
    }

    @ViewBuilder private var timedSections: some View {
        if kind == .typeIn {
            Section {
                Text(verbatim: typeInPrompt)
                    .font(.title3.monospaced())
                    .textSelection(.disabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("playkit.type.target")
                if timing.phase != .running {
                    // MP `ti__hint` under the target before a run: N 秒内一字不差地打完它, or 不限时 when there is no limit.
                    Group {
                        if seconds > 0 { Text("playkit.type.goalLine \(typeInGoal)") } else { Text("playkit.type.noLimit") }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("nativeGames.type.hint")
                }
                TextField("playkit.type.input", text: $input, axis: .vertical)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($typingFocused)
                    .disabled(timing.phase != .running || !enabled)
                    .onChange(of: input) { _, value in if value.count > 4096 { input = String(value.prefix(4096)) }; onDirty() }
                    .accessibilityIdentifier("playkit.type.field")
                if let howTo = segment["howTo"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !howTo.isEmpty {
                    PlayKitHowToButton(text: howTo, identifier: "playkit.type.howTo")
                }
            } footer: {
                Text(segment["caseSensitive"].bool == true ? "playkit.type.caseSensitive" : "playkit.type.caseInsensitive")
            }
        }
        Section {
            VStack(spacing: 8) {
                if kind == .countdown {
                    // MP `oc__k`: the kicker over the clock (server `kicker`, default 倒计时).
                    Text(verbatim: countdownKicker)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("nativeGames.countdown.kicker")
                }
                if kind == .stopwatch, timing.phase != .idle || stopwatchReadoutMs != nil {
                    // MP `sw__chip` 第 N 局 while running; `sw__miss` 没停准 once a stop missed the window.
                    Group {
                        if stopwatchOutcome == false {
                            Label { Text("playkit.stopwatch.missed") } icon: { Image(systemName: "xmark.circle.fill") }
                                .foregroundStyle(.orange)
                        } else {
                            Text("playkit.stopwatch.round \(max(1, stopwatchRound))").foregroundStyle(.secondary)
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("nativeGames.stopwatch.round")
                }
                if let countdownClock {
                    // Components r1: the countdown counts down by itself and the ring empties (MP playkit-countdown).
                    NativeGameCountdownClock(start: countdownClock, seconds: seconds)
                } else {
                    Text(verbatim: clockLabel)
                        .cyText(.dataXL)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                        .frame(maxWidth: .infinity)
                }
                if kind == .typeIn, seconds > 0 {
                    ProgressView(value: clockProgress).accessibilityHidden(true)
                }
                if kind == .stopwatch, timing.phase == .running {
                    // MP `sw__cap`: 1 秒后数字会藏起来, then 凭感觉 once the numbers are hidden.
                    // MP `sw__hat` 已暂停 while the clock is paused.
                    Text(LocalizedStringKey(timing.isPaused ? "playkit.stopwatch.paused"
                                            : elapsed >= 1000 ? "playkit.stopwatch.capHidden" : "playkit.stopwatch.capOn"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("nativeGames.stopwatch.cap")
                }
                if let countdownDoneText {
                    // MP `oc__done`: the merchant's line, shown once the countdown reached zero.
                    Text(verbatim: countdownDoneText)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("nativeGames.countdown.done")
                }
            }
            .padding(.vertical, 8)
            .accessibilityElement(children: .ignore)
            .accessibilityValue(clockAccessibilityValue)
            .accessibilityLabel(Text(kind == .stopwatch && running && elapsed >= 1000 ? "playkit.stopwatch.hidden" : "playkit.challenge.clock"))
            .sensoryFeedback(.impact(weight: .medium), trigger: timing.phase == .running, condition: CYHapticTransition.isOn)
            .sensoryFeedback(trigger: timing.phase == .measured, measuredFeedback)
            if !validConfiguration {
                ContentUnavailableView("playkit.configurationInvalid", systemImage: "exclamationmark.triangle")
            }
        }
        if kind == .stopwatch, stopwatchReadoutMs != nil { stopwatchResultSection }
    }

    @ViewBuilder private var reactionSections: some View {
        Section {
            if reaction.phase == .waiting || reaction.phase == .signal {
                let go = reaction.phase == .signal
                Button {
                    reaction.tap(now: ProcessInfo.processInfo.systemUptime); onDirty()
                } label: {
                    VStack(spacing: 12) {
                        Image(systemName: go ? "hand.tap.fill" : "hourglass").font(.largeTitle)
                        Text(go ? "playkit.reaction.tap" : "playkit.reaction.wait").font(.title2.bold())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 56)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
                .tint(go ? .green : .gray)
                .sensoryFeedback(.impact(weight: .heavy), trigger: go, condition: CYHapticTransition.isOn)
                .disabled(!enabled)
                .accessibilityIdentifier("playkit.reaction.target")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } else {
                Label {
                    Text(verbatim: ChannelCopy.text("屏幕变绿时立刻点按，别抢跑。", "Tap the moment it turns green. Don't jump the gun.", locale: locale))
                } icon: {
                    Image(systemName: "hand.tap")
                }
                if reaction.phase == .early {
                    Label("playkit.reaction.early", systemImage: "hare").foregroundStyle(CYColor.warningText)
                }
                if reaction.phase == .betweenRounds, let last = reaction.roundsMilliseconds.last {
                    // MP between rounds: the round's figure (毫秒) over 「N/M 轮」; the next round starts from the bottom bar.
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: PlayTimedDisplayLocalization.milliseconds(last, locale: locale))
                            .cyText(.pageTitle, weight: .semibold, monospacedDigit: true)
                        Text("playkit.reaction.roundDone \(reaction.roundsMilliseconds.count) \(reaction.rounds)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("nativeGames.reaction.lastRound")
                }
            }
        }
        if !reaction.roundsMilliseconds.isEmpty {
            Section {
                ForEach(Array(reaction.roundsMilliseconds.enumerated()), id: \.offset) { index, ms in
                    LabeledContent {
                        Text(verbatim: PlayTimedDisplayLocalization.milliseconds(ms, locale: locale)).monospacedDigit()
                    } label: {
                        Text(verbatim: PlayTimedDisplayLocalization.count(index + 1, locale: locale))
                    }
                }
            }
        }
        if reaction.phase == .measured, !reaction.roundsMilliseconds.isEmpty {
            // MP `bestOf` / `passed`: the fastest round is the result (「N 轮里最快的一次」), pass = fastest ≤ goalMs.
            let best = reaction.roundsMilliseconds.min() ?? 0
            let goal = segment["goalMs"].integer.flatMap { $0 > 0 ? $0 : nil }
            resultSection(outcome: goal.map { best <= $0 }, value: PlayTimedDisplayLocalization.milliseconds(best, locale: locale),
                          target: goal.map { PlayTimedDisplayLocalization.milliseconds($0, locale: locale) }, delta: nil,
                          caption: appLocalized("playkit.reaction.bestOf \(reaction.roundsMilliseconds.count)", locale: locale))
                .sensoryFeedback(.success, trigger: reaction.phase == .measured, condition: CYHapticTransition.isOn)
        }
    }

    @ViewBuilder private var statusSection: some View {
        if timing.phase == .interrupted || reaction.phase == .interrupted || expired || running {
            Section {
                if timing.phase == .interrupted || reaction.phase == .interrupted {
                    Label("playkit.challenge.interrupted", systemImage: "pause.circle").foregroundStyle(CYColor.warningText)
                }
                if expired { Label("playkit.challenge.expired", systemImage: "timer").foregroundStyle(CYColor.dangerText) }
                if kind == .stopwatch, timing.phase == .running {
                    // MP `sw__ico` 暂停 / 继续: the clock holds while paused; 停 is off until it runs again.
                    Button {
                        let now = ProcessInfo.processInfo.systemUptime
                        if timing.isPaused { timing.resume(now: now) } else { timing.pause(now: now) }
                    } label: {
                        Label(LocalizedStringKey(timing.isPaused ? "playkit.stopwatch.resume" : "playkit.stopwatch.pause"),
                              systemImage: timing.isPaused ? "play.fill" : "pause.fill")
                    }
                    .disabled(!enabled)
                    .accessibilityIdentifier("nativeGames.stopwatch.pause")
                }
                if running {
                    Button("playkit.challenge.abort", role: .destructive) { interrupt() }
                        .accessibilityIdentifier("playkit.challenge.abort")
                }
            }
        }
    }

    @ViewBuilder private var stopwatchResultSection: some View {
        let stopped = stopwatchReadoutMs ?? 0
        let diff = stopped - Int(seconds * 1000)
        resultSection(outcome: stopwatchOutcome,
                      value: PlayTimedDisplayLocalization.seconds(Double(stopped) / 1000, locale: locale),
                      target: PlayTimedDisplayLocalization.seconds(seconds, locale: locale),
                      delta: (diff >= 0 ? "+" : "−") + PlayTimedDisplayLocalization.seconds(Double(abs(diff)) / 1000, locale: locale),
                      caption: stopwatchTriesLeftCaption)
    }

    /// MP `sw__cap` 还有 N 次机会 under a missed stop, only while chances remain (`wx:if left > 0`).
    /// N is the server's count (cap − attempts), the same value as the HUD 还能错 pill.
    private var stopwatchTriesLeftCaption: String? {
        guard stopwatchOutcome == false, let left = Self.triesLeft(segment: segment), left > 0 else { return nil }
        return appLocalized("playkit.stopwatch.triesLeft \(left)", locale: locale)
    }

    /// Server tries left for a capped kit (`maxTries` / `maxAttempts` minus `attempts` / `tries`); nil when uncapped.
    static func triesLeft(segment: PlayWireValue) -> Int? {
        guard let cap = segment["maxTries"].integer ?? segment["maxAttempts"].integer, cap > 0 else { return nil }
        return max(0, cap - (segment["attempts"].integer ?? segment["tries"].integer ?? 0))
    }

    /// Local pre-review readout only; the server still grades. Unknown tolerance claims no verdict.
    private func resultSection(outcome: Bool?, value: String, target: String?, delta: String?, caption: String? = nil) -> some View {
        Section {
            Label {
                Text(verbatim: outcome == true ? ChannelCopy.text("正中目标", "Right on target", locale: locale)
                     : outcome == false ? ChannelCopy.text("差一点，再来一次", "So close, try again", locale: locale)
                     : ChannelCopy.text("你的成绩", "Your result", locale: locale))
            } icon: {
                Image(systemName: outcome == true ? "checkmark.circle.fill" : outcome == false ? "arrow.triangle.2.circlepath.circle.fill" : "stopwatch.fill")
            }
            .foregroundStyle(outcome == true ? Color.green : outcome == false ? Color.orange : Color.secondary)
            Text(verbatim: value).cyText(.pageTitle, weight: .semibold, monospacedDigit: true)
            if let caption {
                Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary)
            }
            if let target {
                LabeledContent { Text(verbatim: target).monospacedDigit() } label: { Text("playkit.challenge.target") }
            }
            if let delta {
                LabeledContent { Text(verbatim: delta).monospacedDigit() } label: { Text("nativeGames.timed.delta") }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("nativeGames.timed.result")
    }

    // MARK: Bottom-bar action

    private var submitKey: String {
        "\(timing.phase.rawValue)|\(reaction.phase.rawValue)|\(enabled)|\(active)|\(input.isEmpty)|\(validConfiguration)|\(timing.isPaused)|\(lastStopMs ?? -1)"
    }

    private var primaryAction: NativeGameSubmit? {
        if kind == .reaction {
            switch reaction.phase {
            case .idle, .interrupted:
                return NativeGameSubmit(title: Text("playkit.challenge.start"), enabled: enabled,
                                        identifier: "playkit.challenge.start", action: { start() })
            case .early, .betweenRounds:
                return NativeGameSubmit(title: Text("playkit.reaction.next"), enabled: enabled, identifier: "playkit.reaction.next", action: {
                    reaction.arm(now: ProcessInfo.processInfo.systemUptime, randomUnit: Double.random(in: 0...1)); ticker = UUID()
                })
            case .measured:
                return NativeGameSubmit(title: Text("playkit.review"), enabled: enabled, identifier: "playkit.challenge.submit", action: {
                    requestReview("SUBMIT_REACTION", withAttempt(["times": .array(reaction.roundsMilliseconds.map(PlayWireValue.int))]), {})
                })
            default:
                return nil
            }
        }
        switch timing.phase {
        case .idle, .interrupted:
            // MP 再来一局 after a missed stop that still has chances: the same START_CHALLENGE, next 第 N 局.
            let again = kind == .stopwatch && stopwatchOutcome == false && (Self.triesLeft(segment: segment) ?? 1) > 0
            return NativeGameSubmit(title: Text(LocalizedStringKey(again ? "playkit.stopwatch.again" : "playkit.challenge.start")),
                                    enabled: enabled && validConfiguration,
                                    identifier: again ? "nativeGames.stopwatch.again" : "playkit.challenge.start", action: { start() })
        case .running:
            if kind == .countdown {
                // MP `g-btn--disabled` 计时中 while the clock runs.
                return NativeGameSubmit(title: Text("playkit.countdown.running"), enabled: false,
                                        identifier: "playkit.countdown.running", action: {})
            }
            return NativeGameSubmit(title: Text(kind == .stopwatch ? "playkit.stopwatch.stop" : "playkit.type.finish"),
                                    enabled: enabled && !timing.isPaused,
                                    identifier: "playkit.challenge.measure", action: {
                timing.measure(now: ProcessInfo.processInfo.systemUptime); elapsed = timing.elapsedMilliseconds; typingFocused = false
                // MP playkit-stopwatch `onStop`: the stop itself is the submit (SUBMIT_STOPWATCH with the stopped reading).
                if kind == .stopwatch, timing.phase == .measured { lastStopMs = timing.elapsedMilliseconds; reviewMeasurement() }
            })
        case .measured:
            if kind == .countdown {
                // MP 再来一次: the finish was already reported at zero; another run starts with a new START_CHALLENGE.
                return NativeGameSubmit(title: Text("playkit.countdown.again"), enabled: enabled && validConfiguration,
                                        identifier: "playkit.countdown.again", action: { start() })
            }
            return NativeGameSubmit(title: Text("playkit.review"), enabled: enabled && !(kind == .typeIn && input.isEmpty),
                                    identifier: "playkit.challenge.submit", action: { reviewMeasurement() })
        }
    }

    // MARK: Logic (unchanged from PlayKitTimedChallengeView)

    /// The reading the stopwatch shows as its result: the measured stop, or the last stop once the submit reset the run.
    private var stopwatchReadoutMs: Int? {
        guard kind == .stopwatch else { return nil }
        if timing.phase == .measured { return timing.elapsedMilliseconds }
        return timing.phase == .idle ? lastStopMs : nil
    }
    private var stopwatchOutcome: Bool? {
        guard let stopped = stopwatchReadoutMs, let tolerance = segment["toleranceMs"].integer else { return nil }
        return abs(stopped - Int(seconds * 1000)) <= tolerance
    }
    private var typeInPrompt: String {
        let text = segment["target"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? "—" : text
    }
    private var typeInGoal: String {
        sourceSeconds.map { PlayTimedDisplayLocalization.seconds($0, locale: locale) } ?? "—"
    }
    private var validConfiguration: Bool {
        if kind == .reaction { return true }
        guard let seconds = sourceSeconds else { return false }
        if kind == .typeIn { return seconds >= 0 && seconds <= 3600 && typeInPrompt != "—" }
        return seconds > 0 && seconds <= 3600
    }
    /// The running countdown's start, when there is a valid duration to count down from.
    private var countdownClock: Date? {
        guard kind == .countdown, timing.phase == .running, seconds > 0 else { return nil }
        return countdownStart
    }
    private var countdownKicker: String {
        let text = segment["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? ChannelCopy.text("倒计时", "Countdown", locale: locale) : text
    }
    private var typeInKicker: String {
        let text = segment["title"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? appLocalized("playkit.type.kicker", locale: locale) : text
    }
    private var reactionKicker: String {
        let text = segment["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? appLocalized("playkit.reaction.kicker", locale: locale) : text
    }
    private var stopwatchEyebrow: String {
        let text = segment["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? appLocalized("playkit.stopwatch.eyebrow", locale: locale) : text
    }
    private var countdownDoneText: String? {
        guard kind == .countdown, timing.phase == .measured else { return nil }
        let text = segment["doneText"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
    private func finishCountdown(now: TimeInterval) {
        guard kind == .countdown, timing.phase == .running else { return }
        timing.measure(now: now)
        reviewMeasurement()
    }
    private var clockAccessibilityValue: Text {
        if let countdownClock { return NativeGameCountdownClock.accessibilityValue(start: countdownClock, seconds: seconds) }
        return Text(verbatim: clockLabel)
    }
    private var clockProgress: Double {
        guard kind == .typeIn, seconds > 0 else { return 1 }
        return max(0, min(1, 1 - Double(elapsed) / (seconds * 1000)))
    }
    private var clockLabel: String {
        if kind == .stopwatch && timing.phase == .running && elapsed >= 1000 { return "—.—" }
        if kind == .stopwatch, timing.phase == .idle, let lastStopMs {
            return PlayTimedDisplayLocalization.seconds(Double(lastStopMs) / 1000, locale: locale)
        }
        // design-r2-play P1: before the start the countdown shows the challenge length it will run, not a dash.
        // Once started the server-acknowledged clock (NativeGameCountdownClock) takes over; nothing is computed here.
        if kind == .countdown {
            return timing.phase == .idle && seconds > 0 ? PlayTimedDisplayLocalization.seconds(seconds, precision: .tenths, locale: locale) : "—"
        }
        if kind == .typeIn {
            if seconds <= 0 { return PlayTimedDisplayLocalization.seconds(Double(elapsed) / 1000, locale: locale) }
            return PlayTimedDisplayLocalization.seconds(max(0, seconds - Double(elapsed) / 1000), precision: .tenths, locale: locale)
        }
        return PlayTimedDisplayLocalization.seconds(Double(elapsed) / 1000, locale: locale)
    }
    /// MP `sensorContract.withAttempt(…, { attemptId: freshAttempt(attemptId, _attemptAtRun) })`.
    private func withAttempt(_ payload: [String: PlayWireValue]) -> [String: PlayWireValue] {
        guard PlayKitChallengeAttempt.kinds.contains(kind),
              let id = PlayKitChallengeAttempt.fresh(current: segment[PlayKitChallengeAttempt.key], atRunStart: attemptAtRun) else { return payload }
        var next = payload; next[PlayKitChallengeAttempt.key] = .int(id); return next
    }
    private func start() {
        guard enabled, validConfiguration else { return }
        attemptAtRun = PlayKitChallengeAttempt.id(segment[PlayKitChallengeAttempt.key])
        requestReview("START_CHALLENGE", ["game": .string(kind.rawValue)]) {
            guard mounted, active, scenePhase == .active else { return }
            expectedRevision = currentRevisionIdentity?() ?? revisionIdentity
            expired = false; onDirty()
            if kind == .reaction { reaction.beginAfterAcknowledgement(now: ProcessInfo.processInfo.systemUptime, randomUnit: Double.random(in: 0...1)) }
            else {
                input = ""; elapsed = 0; timing.beginAfterAcknowledgement(now: ProcessInfo.processInfo.systemUptime); typingFocused = kind == .typeIn
                countdownStart = kind == .countdown ? Date() : nil
                if kind == .stopwatch { stopwatchRound += 1; lastStopMs = nil }
            }
            ticker = UUID()
        }
    }
    private func reviewMeasurement() {
        guard timing.phase == .measured else { return }
        switch kind {
        case .countdown: requestReview("SUBMIT_COUNTDOWN", [:], {})
        case .stopwatch: requestReview("SUBMIT_STOPWATCH", withAttempt(["stoppedMs": .int(timing.elapsedMilliseconds)]), {})
        case .typeIn: requestReview("SUBMIT_TYPE_IN", ["text": .string(input), "elapsedMs": .int(timing.elapsedMilliseconds)], {})
        default: break
        }
    }
    private func interrupt() {
        timing.interrupt(); reaction.interrupt(); typingFocused = false; ticker = UUID()
    }
}

private extension NativeGameTimedKit {
    /// Typed haptic: a measured stopwatch plays warning when it missed the window, success otherwise.
    func measuredFeedback(_ old: Bool, _ now: Bool) -> SensoryFeedback? {
        guard now else { return nil }
        return stopwatchOutcome == false ? .warning : .success
    }
}
