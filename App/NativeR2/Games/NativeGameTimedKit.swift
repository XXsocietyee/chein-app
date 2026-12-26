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
    /// The game screen around this kit's rows (`NativeGameShell`).
    let container: (AnyView) -> AnyView
    /// MP R5 type-in (`config.outcomeRulesVersion == 1`): no per-kit time limit; the shared round deadline governs.
    var r5 = false
    /// R5 with a server `deadlineAt` on the round.
    var r5Deadline = false
    @State private var expectedRevision = ""
    @State private var timing = PlayKitTimingRun()
    @State private var reaction: PlayKitReactionRun
    /// The running reading. It changes every 20 ms, so only the small clock views read it, never this view's `body`: the
    /// `container` is the whole game screen (#1305).
    @State private var clock = NativeTimedClock()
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
    /// MP `cy-play-countin`: 3-2-1 before a stopwatch / type-in run (skipped with Reduce Motion or the terminal skin).
    @State private var countIn: Int?
    @State private var countInToken = UUID()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.nativeGameSkin) private var skin
    @FocusState private var typingFocused: Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale

    init(kind: PlayKitScreenKind, segment: PlayWireValue, enabled: Bool, active: Bool,
         onDirty: @escaping () -> Void, requestReview: @escaping PlayKitReviewRequest,
         revisionIdentity: String = "", currentRevisionIdentity: (() -> String)? = nil,
         publish: @escaping (NativeGameSubmit?) -> Void, r5: Bool = false, r5Deadline: Bool = false,
         container: @escaping (AnyView) -> AnyView) {
        self.kind = kind; self.segment = segment; self.enabled = enabled; self.active = active
        self.onDirty = onDirty; self.requestReview = requestReview
        self.revisionIdentity = revisionIdentity; self.currentRevisionIdentity = currentRevisionIdentity
        self.publish = publish; self.container = container; self.r5 = r5; self.r5Deadline = r5Deadline
        _reaction = State(initialValue: PlayTimedReactionConfiguration.makeRun(segment: segment))
    }

    /// Absent or non-finite seconds stay nil. A literal 0 stays 0.
    private var sourceSeconds: Double? {
        if kind == .typeIn, r5 { return 0 }
        let value = segment[kind == .stopwatch ? "targetSeconds" : "seconds"].double
        guard let value, value.isFinite else { return nil }
        return value
    }
    private var seconds: Double { sourceSeconds ?? 0 }
    private var running: Bool { timing.phase == .running || [.waiting, .signal].contains(reaction.phase) }

    /// QA-520: the clock, the interruptions and the bottom button hang on the whole game screen (`container`). On the first
    /// section they ran only while it had a row; reaction, countdown and an uncapped type-in have none there.
    var body: some View {
        container(AnyView(rows))
            .onAppear { mounted = true; expectedRevision = currentRevisionIdentity?() ?? revisionIdentity }
            .onAppear {
                if kind == .typeIn, input.isEmpty, let accepted = segment["acceptedInput"].text, !accepted.isEmpty { input = accepted }
            }
            .task(id: ticker) {
                while mounted && active && running && !Task.isCancelled {
                    let now = ProcessInfo.processInfo.systemUptime
                    if kind == .reaction {
                        // Written back only when the signal comes on, not at every step of the wait.
                        var next = reaction; next.tick(now: now)
                        if next != reaction { reaction = next }
                    }
                    else if kind == .countdown {
                        // MP playkit-countdown `_tick`: at zero the kit reports 「我这边走完了」 (SUBMIT_COUNTDOWN, no number);
                        // the server still decides from its own START_CHALLENGE timestamp.
                        if let start = countdownStart, seconds > 0, Date().timeIntervalSince(start) >= seconds { finishCountdown(now: now) }
                    } else {
                        let elapsed = timing.elapsed(now: now)
                        clock.show(elapsed)
                        if kind == .typeIn, seconds > 0, elapsed >= Int(seconds * 1000) {
                            // MP `onVerdict` timedOut: the attempt is settled with what was typed.
                            timing.measure(now: now); typingFocused = false; expired = true
                            if !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { reviewMeasurement() }
                        }
                        if kind == .stopwatch, elapsed > Int((max(0, seconds) + 30) * 1000) { interrupt(); expired = true }
                    }
                    do { try await Task.sleep(for: .milliseconds(20)) } catch { break }
                }
            }
            .onChange(of: revisionIdentity) { _, next in
                if !expectedRevision.isEmpty && next != expectedRevision {
                    interrupt(); timing = PlayKitTimingRun(); reaction = PlayTimedReactionConfiguration.makeRun(segment: segment)
                    clock.show(0); input = ""; expectedRevision = next
                }
            }
            .onChange(of: active) { _, value in if !value { interrupt() } }
            .onChange(of: scenePhase) { _, value in if value != .active { interrupt() } }
            .onChange(of: submitKey, initial: true) { _, _ in publish(primaryAction) }
            // MP playkit-reaction: the last round's tap submits (`最快 N 毫秒`), no extra button.
            .onChange(of: reaction.phase) { _, next in if kind == .reaction, next == .measured { submitReaction() } }
            .onDisappear { mounted = false; interrupt() }
    }

    @ViewBuilder private var rows: some View {
        configSection
        if kind == .reaction { reactionSections } else { timedSections }
        statusSection
    }

    // MARK: Sections

    @ViewBuilder private var configSection: some View {
        Section {
            if kind == .reaction {
                // G8: MP `playkit-reaction` has no round or goal rows ("整屏只有眉标、大字、一行小字三样东西");
                // the kicker sits on the tap stage itself.
                EmptyView()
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
                    // MP `sw__lbl` 目标 with `targetSeconds.toFixed(3)` 秒.
                    LabeledContent {
                        Text(verbatim: PlayTimedDisplayLocalization.seconds(known, precision: kind == .stopwatch ? .thousandths : .hundredths, locale: locale)).monospacedDigit()
                    } label: { Text(kind == .stopwatch ? "playkit.stopwatch.targetLabel" : "playkit.challenge.target") }
                }
                if kind == .stopwatch {
                    if let tolerance = segment["toleranceMs"].integer {
                        // MP `sw__lbl` 误差 ±0.300 秒.
                        LabeledContent {
                            Text(verbatim: "±" + PlayTimedDisplayLocalization.seconds(Double(tolerance) / 1000, precision: .thousandths, locale: locale)).monospacedDigit()
                        } label: { Text("playkit.stopwatch.toleranceLabel") }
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
                // G8: a node title is already the shell heading; only the default kicker is drawn here (no double title).
                if (segment["title"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").isEmpty {
                    Text(verbatim: typeInKicker).accessibilityIdentifier("nativeGames.type.kicker")
                }
            }
        }
    }

    @ViewBuilder private var timedSections: some View {
        if let countIn {
            Section {
                Text(verbatim: "\(countIn)")
                    .cyText(.dataXL)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .accessibilityLabel(Text("playkit.countIn.a11y \(countIn)"))
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("playkit.challenge.countIn")
            }
            .cyHaptic(.impactLight, trigger: countIn)
        }
        if kind == .typeIn, terminalSkin {
            terminalSection
        } else if kind == .typeIn {
            Section {
                Text(verbatim: typeInPrompt)
                    .font(.title3.monospaced())
                    .textSelection(.disabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("playkit.type.target")
                if timing.phase != .running {
                    // MP `ti__hint` under the target before a run: after a wrong attempt 没打对，再打一次 (or the server's
                    // reply); otherwise N 秒内一字不差地打完它, or 不限时 when there is no limit.
                    Group {
                        if (segment["attempts"].integer ?? 0) > 0, segment["passed"].bool != true {
                            if let reply = PlayKitWrongReply.text(segment: segment) { Text(verbatim: reply) }
                            else { Text("playkit.type.wrongAgain") }
                        } else if r5 {
                            // MP R5: 在限时挑战结束前完成输入 with a round deadline, otherwise 不限时.
                            Text(r5Deadline ? "playkit.type.r5Deadline" : "playkit.type.noLimit")
                        } else if seconds > 0 { Text("playkit.type.goalLine \(typeInGoal)") } else { Text("playkit.type.noLimit") }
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
                    .onSubmit { typingFocused = false }
                    .disabled(timing.phase != .running || !enabled)
                    .onChange(of: input) { _, value in if value.count > 4096 { input = String(value.prefix(4096)) }; onDirty() }
                    // G8: MP `ti__input` aria 照着上面那行打一遍; MP typein has no 怎么填 entry and no case line.
                    .accessibilityLabel(Text("playkit.type.terminal.inputA11y"))
                    .accessibilityIdentifier("playkit.type.field")
            }
        }
        Section {
            VStack(spacing: 8) {
                if kind == .stopwatch, timing.phase != .idle || stopwatchReadoutMs != nil {
                    // MP `sw__chip` 第 N 局 while running; `sw__miss` 没停准 once a stop missed the window.
                    Group {
                        if stopwatchOutcome == false {
                            Label { Text("playkit.stopwatch.missed") } icon: { Image(systemName: "xmark.circle.fill") }
                                .foregroundStyle(CYStopwatchPalette.miss)
                        } else {
                            Text("playkit.stopwatch.round \(max(1, stopwatchRound))").foregroundStyle(.secondary)
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("nativeGames.stopwatch.round")
                }
                if kind == .countdown {
                    // MP `playkit-countdown` 一钟油: kicker + mm:ss over a black oil that drains off a white face,
                    // then the merchant's done line at zero.
                    NativeCountdownOil(kicker: countdownKicker, seconds: max(0, seconds), start: countdownClock,
                                       finished: timing.phase == .measured, doneText: countdownDoneText)
                } else {
                    NativeTimedClockFigure(clock: clock, label: clockLabel)
                }
                if kind == .typeIn, seconds > 0 {
                    NativeTimedClockBar(clock: clock, seconds: seconds)
                }
                if kind == .typeIn, segment["passed"].bool == true {
                    // MP `ti__done` 一字不差.
                    Text("playkit.type.exact").font(.headline)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("nativeGames.type.exact")
                }
                if kind == .stopwatch, timing.phase == .running {
                    // MP `sw__cap`: 1 秒后数字会藏起来, then 凭感觉 once the numbers are hidden.
                    // MP `sw__hat` 已暂停 while the clock is paused.
                    NativeStopwatchCap(clock: clock, paused: timing.isPaused)
                }
                if kind == .stopwatch, timing.phase == .running {
                    // MP `sw__pill` (always on the run screen) and the `sw__bar` clock, masked with the figure.
                    if let tolerance = segment["toleranceMs"].integer {
                        Text("playkit.stopwatch.pill \(PlayTimedDisplayLocalization.number(seconds, precision: .thousandths, locale: locale)) \(PlayTimedDisplayLocalization.number(Double(tolerance) / 1000, precision: .thousandths, locale: locale))")
                            .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                            .padding(.horizontal, 12).padding(.vertical, 4)
                            .background(.quaternary, in: Capsule())
                            .frame(maxWidth: .infinity)
                    }
                    NativeStopwatchBarClock(clock: clock)
                }
            }
            .padding(.vertical, 8)
            // MP `sw__mid bindtap="onStop"`: the whole stage is the stop (paused: no stop).
            // Live aria-label is 点屏幕任意处停 while it runs, and 再来一局 once a miss still has chances.
            // There is no separate 停止 button.
            .contentShape(Rectangle())
            // Only the stopwatch stage stops on a tap; countdown and type-in offer no action that would do nothing.
            .accessibilityElement(children: .ignore)
            .modifier(NativeTimedStageTap(active: kind == .stopwatch, action: { stopwatchStop() }))
            .modifier(NativeTimedClockValue(clock: clock, value: stopwatchStageSpoken == nil ? clockAccessibilityValue : stopwatchStageValue))
            .accessibilityLabel(stopwatchStageSpoken ?? Text("playkit.challenge.clock"))
            .cyHaptic(.impactMedium, trigger: timing.phase == .running, where: CYHapticTransition.isOn)
            .onChange(of: timing.phase == .measured) { old, now in measuredHaptic(old, now)?.play() }
            if !validConfiguration {
                CYEmptyState(systemImage: "exclamationmark.triangle", "mp.common.loadFailed")
            }
        }
        if kind == .stopwatch, stopwatchReadoutMs != nil { stopwatchResultSection }
    }

    /// MP `playkit-reaction`: the whole stage is the tap target (no aiming at a button). One big figure, an optional
    /// 毫秒 unit and one line under it per phase; a tap starts, re-arms or measures depending on the phase.
    @ViewBuilder private var reactionSections: some View {
        let go = reaction.phase == .signal
        Section {
            Button { reactionTap() } label: {
                VStack(spacing: 14) {
                    // MP `rx__k`: the server kicker on the stage (`seg.kicker || ''`, so no stand-in).
                    if let kicker = reactionKicker {
                        Text(verbatim: kicker)
                            .font(.footnote.weight(.heavy)).tracking(3.6)
                            .opacity(0.68)
                            .accessibilityIdentifier("nativeGames.reaction.kicker")
                    }
                    Text(verbatim: reactionFigure.big)
                        .cyText(.dataXL)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    if reactionFigure.unit {
                        Text("playkit.reaction.unit").font(.body).opacity(0.82)
                    }
                    if let sub = reactionFigure.sub {
                        Text(sub).font(.body).multilineTextAlignment(.center).opacity(0.82)
                    }
                }
                .foregroundStyle(CYDS.Tone.onMedia)
                .frame(maxWidth: .infinity, minHeight: 280)
                .padding(.vertical, 28).padding(.horizontal, 20)
                // MP: the colour is the rule — red while waiting / idle, green to tap, dark after a false start, navy when done.
                .background(CYReactionPalette.stage(reactionStageTone), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .animation(reduceMotion ? nil : CYMotion.fade, value: reactionStageTone)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .cyHaptic(.impactHeavy, trigger: go, where: CYHapticTransition.isOn)
            .cyHaptic(.error, trigger: reaction.phase == .early, where: CYHapticTransition.turnedOn)
            .disabled(!enabled || reaction.phase == .measured)
            .accessibilityLabel(reactionAccessibilityLabel)
            .accessibilityIdentifier("playkit.reaction.target")
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        // G8: MP has no per-round list or result card; 最快 N 毫秒 is the shell's verdict line (server `bestMs`).
    }

    /// MP `rx--{phase}`: 0 wait / idle (red), 1 go (green), 2 early (dark), 3 done (navy).
    private var reactionStageTone: Int {
        switch reaction.phase {
        case .signal: return 1
        case .early: return 2
        case .measured: return 3
        default: return 0
        }
    }

    @ViewBuilder private var statusSection: some View {
        if timing.phase == .interrupted || reaction.phase == .interrupted || expired || running {
            Section {
                // Reaction says 刚才中断了，点一下重来 on the stage itself (MP), so only the timed kits add this row.
                // G8: MP stopwatch / countdown reset silently (`_abort`), so these lines stay with type-in only.
                if timing.phase == .interrupted, kind == .typeIn {
                    Label("playkit.challenge.interrupted", systemImage: "pause.circle").foregroundStyle(.secondary)
                }
                if expired, kind == .typeIn { Label("playkit.challenge.expired", systemImage: "timer").foregroundStyle(CYColor.dangerText) }
                if kind == .stopwatch, timing.phase == .running {
                    // MP `sw__ico` 暂停 / 继续: the clock holds while paused; 停 is off until it runs again.
                    Button {
                        let now = ProcessInfo.processInfo.systemUptime
                        if timing.isPaused { timing.resume(now: now) } else { timing.pause(now: now) }
                    } label: {
                        Label(LocalizedStringKey(timing.isPaused ? "playkit.stopwatch.resume" : "playkit.stopwatch.pause"),
                              systemImage: timing.isPaused ? "play.fill" : "pause.fill")
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(!enabled)
                    .accessibilityIdentifier("nativeGames.stopwatch.pause")
                }
                // G8: MP reaction / stopwatch / countdown have no 放弃 button (退出 on the stage ends a run).
                if running, kind == .typeIn {
                    Button("playkit.challenge.abort", role: .destructive) { interrupt() }
                        .buttonStyle(.cy(.destructive))
                        .accessibilityIdentifier("playkit.challenge.abort")
                }
            }
        }
    }

    /// MP `onStop`: 优秀 / 达标 · 早|晚 0.123 秒 (or 正好命中) on a hit; 没停准, the same deviation and 还有 N 次机会 on a miss;
    /// the pill 目标 X 秒 · 允许差 ±Y 秒 stays under the reading.
    @ViewBuilder private var stopwatchResultSection: some View {
        let stopped = stopwatchReadoutMs ?? 0
        let outcome = stopwatchOutcome
        Section {
            Label {
                if outcome == true, let tier = stopwatchTier { Text(verbatim: tier + " · " + stopwatchDeviation) }
                else if outcome == false { Text("playkit.stopwatch.missed") }
                else { Text(verbatim: stopwatchDeviation) }
            } icon: {
                Image(systemName: outcome == true ? "checkmark.circle.fill" : outcome == false ? "xmark.circle.fill" : "stopwatch.fill")
            }
            .foregroundStyle(outcome == true ? (skin?.ok.swiftUIColor ?? Color.primary) : outcome == false ? CYStopwatchPalette.miss : Color.secondary)
            Text(verbatim: PlayTimedDisplayLocalization.seconds(Double(stopped) / 1000, locale: locale))
                .cyText(.pageTitle, weight: .semibold, monospacedDigit: true)
            if outcome == false { Text(verbatim: stopwatchDeviation).font(.subheadline) }
            if let caption = stopwatchTriesLeftCaption {
                Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary)
            }
            if let tolerance = segment["toleranceMs"].integer {
                Text("playkit.stopwatch.pill \(PlayTimedDisplayLocalization.number(seconds, precision: .thousandths, locale: locale)) \(PlayTimedDisplayLocalization.number(Double(tolerance) / 1000, precision: .thousandths, locale: locale))")
                    .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("nativeGames.timed.result")
    }

    /// MP: 正好命中 under half a millisecond, otherwise 早 / 晚 with three decimals.
    private var stopwatchDeviation: String {
        let stopped = Double(stopwatchReadoutMs ?? 0) / 1000
        let diff = abs(stopped - seconds)
        if diff < 0.0005 { return appLocalized("playkit.stopwatch.exact", locale: locale) }
        let value = PlayTimedDisplayLocalization.number(diff, precision: .thousandths, locale: locale)
        return stopped > seconds ? appLocalized("playkit.stopwatch.late \(value)", locale: locale)
                                 : appLocalized("playkit.stopwatch.early \(value)", locale: locale)
    }

    /// MP `tierLabel`: 优秀 within min(0.05 s, tolerance / 2), else 达标 inside the tolerance.
    private var stopwatchTier: String? {
        guard let stopped = stopwatchReadoutMs, let tolerance = segment["toleranceMs"].integer else { return nil }
        let diff = abs(Double(stopped) / 1000 - seconds), tol = Double(tolerance) / 1000
        if diff <= min(0.05, tol / 2) { return appLocalized("playkit.stopwatch.tier.fine", locale: locale) }
        return diff <= tol ? appLocalized("playkit.stopwatch.tier.ok", locale: locale) : nil
    }

    /// MP `sw__cap` 还有 N 次机会 under a missed stop, only while chances remain (`wx:if left > 0`).
    /// N is the server's count (cap − attempts), the same value as the HUD 还能错 pill.
    private var stopwatchTriesLeftCaption: String? {
        guard stopwatchOutcome == false, let left = Self.triesLeft(segment: segment), left > 0 else { return nil }
        return appLocalized("playkit.stopwatch.triesLeft \(left)", locale: locale)
    }

    /// Server tries left for a capped kit; nil when uncapped. MP `playkit-view.js` stopwatch: the cap is the segment's
    /// `tries` (0 = unlimited) and the used count is `attempts`; `maxTries` / `maxAttempts` still win when present.
    static func triesLeft(segment: PlayWireValue) -> Int? {
        guard let cap = segment["maxTries"].integer ?? segment["maxAttempts"].integer ?? segment["tries"].integer, cap > 0 else { return nil }
        return max(0, cap - (segment["attempts"].integer ?? 0))
    }

    /// MP `big` / `unit` / `sub` per phase (`playkit-reaction/index.js:53-156`).
    private var reactionFigure: (big: String, unit: Bool, sub: LocalizedStringKey?) {
        let count = reaction.roundsMilliseconds.count, total = reaction.rounds
        let idle: LocalizedStringKey = "playkit.reaction.sub.idle"
        let interrupted: LocalizedStringKey = "playkit.reaction.sub.interrupted"
        let wait: LocalizedStringKey = "playkit.reaction.sub.wait"
        let early: LocalizedStringKey = "playkit.reaction.sub.early"
        let tooFast: LocalizedStringKey = "playkit.reaction.sub.tooFast"
        let next: LocalizedStringKey = "playkit.reaction.sub.next \(count) \(total)"
        let best: LocalizedStringKey = "playkit.reaction.bestOf \(count)"
        switch reaction.phase {
        case .idle: return ("—", false, idle)
        case .interrupted: return ("—", false, interrupted)
        case .waiting: return (appLocalized("playkit.reaction.big.wait", locale: locale), false, wait)
        case .signal: return (appLocalized("playkit.reaction.big.go", locale: locale), false, nil)
        case .early: return (appLocalized("playkit.reaction.big.early", locale: locale), false, reaction.tooFast ? tooFast : early)
        case .betweenRounds: return (String(reaction.roundsMilliseconds.last ?? 0), true, next)
        case .measured: return (String(reaction.roundsMilliseconds.min() ?? 0), true, best)
        }
    }
    /// MP aria-label: 等待变色，变色后立刻点 / 现在点 / the phase line.
    private var reactionAccessibilityLabel: Text {
        switch reaction.phase {
        case .waiting: return Text("playkit.reaction.a11y.wait")
        case .signal: return Text("playkit.reaction.a11y.go")
        default:
            let figure = reactionFigure
            // VoiceOver hears the measured milliseconds too, not only the phase line.
            if figure.unit {
                let number = Text(verbatim: figure.big + " ") + Text("playkit.reaction.unit")
                return figure.sub.map { number + Text(verbatim: ", ") + Text($0) } ?? number
            }
            return figure.sub.map { Text($0) } ?? Text(verbatim: figure.big)
        }
    }
    private func reactionTap() {
        let now = ProcessInfo.processInfo.systemUptime
        switch reaction.phase {
        case .idle, .interrupted: start()
        case .early, .betweenRounds: reaction.arm(now: now, randomUnit: Double.random(in: 0...1)); ticker = UUID(); onDirty()
        case .waiting, .signal: reaction.tap(now: now); onDirty()
        case .measured: break
        }
    }

    // MARK: Terminal skin (MP `terminal`, the hello-world boot prototype)

    private var terminalSkin: Bool { segment["terminalSkin"].bool == true }

    /// MP `terminal__screen`: boot log (title or SYSTEM BIOS v1.0, three check lines), `> 请输入：target`, the typed line,
    /// then one status message. The system keyboard stands in for the MP's drawn keys; the first letter starts the run.
    @ViewBuilder private var terminalSection: some View {
        let passed = segment["passed"].bool == true
        let mistyped = !input.isEmpty && !typeInPrompt.hasPrefix(input)
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: terminalLog(passed: passed))
                    .foregroundStyle(CYColor.successText.opacity(0.8))
                Text("playkit.type.terminal.prompt \(typeInPrompt)")
                    .foregroundStyle(CYColor.successText)
                TextField("", text: $input, axis: .vertical)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($typingFocused)
                    .onSubmit { typingFocused = false }
                    .foregroundStyle(mistyped ? CYColor.dangerText : CYColor.successText)
                    .disabled(!enabled || passed || (timing.phase != .running && timing.phase != .idle && timing.phase != .interrupted))
                    .onChange(of: input) { _, value in
                        if value.count > 4096 { input = String(value.prefix(4096)) }
                        onDirty()
                        // MP: 按下第一个字母开始计时 — the first key starts the run (no count-in on this skin).
                        if !value.isEmpty, timing.phase == .idle || timing.phase == .interrupted, countIn == nil { start() }
                    }
                    .accessibilityLabel(Text("playkit.type.terminal.inputA11y"))
                    .accessibilityIdentifier("playkit.type.field")
                terminalMessageKey(passed: passed, mistyped: mistyped)
                    .foregroundStyle(CYColor.successText.opacity(0.7))
                    .accessibilityIdentifier("playkit.type.terminal.message")
            }
            .font(.body.monospaced())
            .padding(CYSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowBackground(CYNight.ink0)
        }
    }

    private func terminalLog(passed: Bool) -> String {
        let title = segment["title"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return [title.isEmpty ? "SYSTEM BIOS v1.0" : title,
                appLocalized("playkit.type.terminal.memory", locale: locale),
                appLocalized("playkit.type.terminal.sense", locale: locale),
                appLocalized(passed ? "playkit.type.terminal.langOk" : "playkit.type.terminal.langWait", locale: locale)]
            .joined(separator: "\n")
    }

    /// MP `terminal__message` (`playkit-typein/index.wxml`): passed, then arming, then the rest.
    /// Arming is the type-in count-in (3-2-1). That sentence has no catalog key.
    private func terminalMessageKey(passed: Bool, mistyped: Bool) -> Text {
        if passed { return Text("playkit.type.terminal.booting") }
        if countIn != nil {
            return Text(verbatim: ChannelCopy.text("正在连接…", "Connecting…", locale: locale))
        }
        if timing.phase == .measured { return Text("playkit.type.terminal.confirming") }
        if mistyped { return Text("playkit.type.terminal.mistyped") }
        if (segment["attempts"].integer ?? 0) > 0 { return Text("playkit.type.terminal.retype") }
        return Text("playkit.type.terminal.firstKey")
    }

    // MARK: Bottom-bar action

    private var submitKey: String {
        let passed = kind == .typeIn && segment["passed"].bool == true
        return "\(countIn ?? 0)|\(timing.phase.rawValue)|\(reaction.phase.rawValue)|\(enabled)|\(active)|\(input.isEmpty)|\(validConfiguration)|\(timing.isPaused)|\(lastStopMs ?? -1)|\(passed)"
    }

    private var primaryAction: NativeGameSubmit? {
        if kind == .reaction {
            // MP: the stage itself is the button (点一下开始 / 点一下进入下一轮 / 点一下重来); only the result goes on the bar.
            switch reaction.phase {
            case .measured:
                // Normally already sent by itself (MP submits after the last round); stays as the resend.
                return NativeGameSubmit(title: Text("playkit.review"), enabled: enabled, identifier: "playkit.challenge.submit", action: {
                    submitReaction()
                })
            default:
                return nil
            }
        }
        if kind == .typeIn, segment["passed"].bool == true {
            // MP playkit-typein: after a pass the button's visible text and spoken label are both 已完成.
            let done = ChannelCopy.text("已完成", "Completed", locale: locale)
            return NativeGameSubmit(title: Text(verbatim: done), enabled: false,
                                    identifier: "playkit.challenge.submit", action: {},
                                    accessibilityLabel: Text(verbatim: done))
        }
        if countIn != nil {
            if kind == .typeIn {
                // MP playkit-typein arming: the button reads 正在连接… (stopwatch count-in stays 准备中).
                let connecting = ChannelCopy.text("正在连接…", "Connecting…", locale: locale)
                return NativeGameSubmit(title: Text(verbatim: connecting), enabled: false,
                                        identifier: "playkit.challenge.countIn", action: {},
                                        accessibilityLabel: Text(verbatim: connecting))
            }
            return NativeGameSubmit(title: Text("playkit.sensor.preparing"), enabled: false,
                                    identifier: "playkit.challenge.countIn", action: {})
        }
        switch timing.phase {
        case .idle, .interrupted:
            // MP 再来一局 after a missed stop that still has chances: the same START_CHALLENGE, next 第 N 局.
            return NativeGameSubmit(title: Text(LocalizedStringKey(stopwatchAgain ? "playkit.stopwatch.again" : "playkit.challenge.start")),
                                    enabled: enabled && validConfiguration,
                                    identifier: stopwatchAgain ? "nativeGames.stopwatch.again" : "playkit.challenge.start", action: { start() },
                                    accessibilityLabel: kind == .countdown ? Text("playkit.countdown.startA11y") : nil)
        case .running:
            if kind == .countdown {
                // MP `g-btn--disabled` 计时中 while the clock runs.
                return NativeGameSubmit(title: Text("playkit.countdown.running"), enabled: false,
                                        identifier: "playkit.countdown.running", action: {},
                                        accessibilityLabel: Text("playkit.countdown.runningA11y"))
            }
            // MP playkit-stopwatch paints no 停止 button; the stage tap is the stop.
            if kind == .stopwatch { return nil }
            return NativeGameSubmit(title: Text("playkit.type.finishSubmit"),
                                    enabled: enabled && !timing.isPaused
                                        && !(kind == .typeIn && input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty),
                                    identifier: "playkit.challenge.measure", action: {
                timing.measure(now: ProcessInfo.processInfo.systemUptime); clock.show(timing.elapsedMilliseconds); typingFocused = false
                // MP playkit-typein 打完提交: one tap ends the run and submits.
                if kind == .typeIn, timing.phase == .measured { reviewMeasurement() }
            })
        case .measured:
            if kind == .countdown {
                // MP 再来一次: the finish was already reported at zero; another run starts with a new START_CHALLENGE.
                return NativeGameSubmit(title: Text("playkit.countdown.again"), enabled: enabled && validConfiguration,
                                        identifier: "playkit.countdown.again", action: { start() },
                                        accessibilityLabel: Text("playkit.countdown.startA11y"))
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
    /// MP `phase === 'over'`: a missed stop that still has chances. The stage and the footer are 再来一局.
    private var stopwatchAgain: Bool {
        kind == .stopwatch && stopwatchOutcome == false && (Self.triesLeft(segment: segment) ?? 1) > 0
    }
    /// The running stage says that its figure is hidden after one second; before that, and when it is not running, nothing.
    private var stopwatchStageValue: (Int) -> Text {
        let running = timing.phase == .running
        return { running && $0 >= 1000 ? Text("playkit.stopwatch.hidden") : Text(verbatim: "") }
    }
    /// MP `sw__mid` aria-label: 点屏幕任意处停 while the run is going, 再来一局 once the miss has settled.
    private var stopwatchStageSpoken: Text? {
        guard kind == .stopwatch else { return nil }
        if timing.phase == .running { return Text("playkit.stopwatch.tapStop") }
        if timing.phase != .measured, stopwatchAgain { return Text("playkit.stopwatch.again") }
        return nil
    }
    private var typeInPrompt: String {
        let text = segment["target"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? "—" : text
    }
    private var typeInGoal: String {
        sourceSeconds.map { PlayTimedDisplayLocalization.plainSeconds($0, locale: locale) } ?? "—"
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
    /// MP `oc__k`: `playkit-view.js` passes `seg.kicker || ''`, so the component default 倒计时 never shows.
    private var countdownKicker: String? {
        let text = segment["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
    private var typeInKicker: String {
        let text = segment["title"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? appLocalized("playkit.type.kicker", locale: locale) : text
    }
    /// MP `rx__k`: `playkit-view.js` passes `seg.kicker || ''`; the component default 变绿就点 never shows.
    private var reactionKicker: String? {
        let text = segment["kicker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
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
    private var clockAccessibilityValue: (Int) -> Text {
        if let countdownClock {
            let length = seconds
            return { _ in NativeGameCountdownClock.accessibilityValue(start: countdownClock, seconds: length) }
        }
        let label = clockLabel
        return { Text(verbatim: label($0)) }
    }
    /// What the big figure writes for a reading. Everything but the reading is fixed here, so the figure alone redraws.
    private var clockLabel: (Int) -> String {
        let locale = locale
        // MP `sw__dash`: the running figure hides after one second.
        let hides = kind == .stopwatch && timing.phase == .running
        if kind == .stopwatch, timing.phase == .idle, let lastStopMs {
            return { _ in PlayTimedDisplayLocalization.seconds(Double(lastStopMs) / 1000, locale: locale) }
        }
        // design-r2-play P1: before the start the countdown shows the challenge length it will run, not a dash.
        // Once started the server-acknowledged clock (NativeGameCountdownClock) takes over; nothing is computed here.
        if kind == .countdown {
            // MP `formatElapsed`: mm:ss of the full length before a run, 00:00 once it reached zero.
            let whole = timing.phase == .measured ? 0 : max(0, Int(seconds))
            return { _ in String(format: "%02d:%02d", whole / 60, whole % 60) }
        }
        if kind == .typeIn, seconds > 0 {
            let limit = seconds
            return { PlayTimedDisplayLocalization.seconds(max(0, limit - Double($0) / 1000), precision: .tenths, locale: locale) }
        }
        return { hides && $0 >= 1000 ? "—— · ——" : PlayTimedDisplayLocalization.seconds(Double($0) / 1000, locale: locale) }
    }
    /// MP `sensorContract.withAttempt(…, { attemptId: freshAttempt(attemptId, _attemptAtRun) })`.
    private func withAttempt(_ payload: [String: PlayWireValue]) -> [String: PlayWireValue] {
        guard PlayKitChallengeAttempt.kinds.contains(kind),
              let id = PlayKitChallengeAttempt.fresh(current: segment[PlayKitChallengeAttempt.key], atRunStart: attemptAtRun) else { return payload }
        var next = payload; next[PlayKitChallengeAttempt.key] = .int(id); return next
    }
    /// MP stopwatch `onStop` from a tap on the stage (not while paused, MP: 暂停中不接受停).
    /// Once the run is over with chances left, the same control is 再来一局.
    private func stopwatchStop() {
        guard kind == .stopwatch, enabled else { return }
        if timing.phase == .running {
            guard !timing.isPaused else { return }
            timing.measure(now: ProcessInfo.processInfo.systemUptime); clock.show(timing.elapsedMilliseconds)
            if timing.phase == .measured { lastStopMs = timing.elapsedMilliseconds; reviewMeasurement() }
            return
        }
        // The in-flight submit still owns the measured phase; 再来一局 starts the next round once that has settled.
        if timing.phase != .measured, stopwatchAgain { start() }
    }
    /// MP stopwatch `clockText`: mm:ss.xx.
    static func stopwatchBarText(_ milliseconds: Int) -> String {
        let total = Double(max(0, milliseconds)) / 1000, minutes = Int(total / 60)
        return String(format: "%02d:%05.2f", minutes, total - Double(minutes * 60))
    }
    private func submitReaction() {
        guard kind == .reaction, enabled, reaction.phase == .measured else { return }
        requestReview("SUBMIT_REACTION", withAttempt(["times": .array(reaction.roundsMilliseconds.map(PlayWireValue.int))]), {})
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
                if !(kind == .typeIn && terminalSkin) { input = "" }
                clock.show(0)
                countdownStart = kind == .countdown ? Date() : nil
                if kind == .stopwatch { stopwatchRound += 1; lastStopMs = nil }
                let begin = {
                    timing.beginAfterAcknowledgement(now: ProcessInfo.processInfo.systemUptime); typingFocused = kind == .typeIn
                    ticker = UUID()
                }
                if (kind == .stopwatch || kind == .typeIn), !reduceMotion, segment["terminalSkin"].bool != true {
                    runCountIn(then: begin)
                } else { begin() }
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
    /// MP `play-countin`: 3 → 2 → 1, one second each, then the run starts. Leaving or interrupting cancels it.
    private func runCountIn(then begin: @escaping () -> Void) {
        let token = UUID(); countInToken = token
        Task { @MainActor in
            for n in [3, 2, 1] {
                countIn = n
                do { try await Task.sleep(for: .seconds(1)) } catch { break }
                guard countInToken == token, mounted, active, scenePhase == .active else {
                    if countInToken == token { countIn = nil }
                    return
                }
            }
            guard countInToken == token else { return }
            countIn = nil
            begin()
        }
    }
    private func interrupt() {
        countInToken = UUID(); countIn = nil
        timing.interrupt(); reaction.interrupt(); typingFocused = false; ticker = UUID()
    }
}

private extension NativeGameTimedKit {
    /// Typed haptic: a measured stopwatch plays warning when it missed the window, success otherwise.
    /// Played through `HapticsService` (`CYHaptics.play`), so the in-app haptics setting applies.
    func measuredHaptic(_ old: Bool, _ now: Bool) -> CYHaptics? {
        guard now else { return nil }
        return stopwatchOutcome == false ? .warning : .success
    }
}

/// MP `playkit-countdown` 一钟油: a white face with a black oil that drains as time runs (full before the start, empty at
/// zero); the kicker and the mm:ss clock (remaining seconds rounded up) sit on it in difference blend, so they read black on
/// white and white in the oil. The merchant's line shows at zero. Reduce Motion: the oil steps without sliding.
@MainActor struct NativeCountdownOil: View {
    let kicker: String?
    let seconds: Double
    let start: Date?
    let finished: Bool
    let doneText: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let elapsed = finished ? seconds : start.map { max(0, context.date.timeIntervalSince($0)) } ?? 0
            let left = seconds > 0 ? max(0, Int((seconds - elapsed).rounded(.up))) : 0
            let level = seconds > 0 ? max(0, min(1, 1 - elapsed / seconds)) : (finished ? 0 : 1)
            let clock = String(format: "%02d:%02d", left / 60, left % 60)
            ZStack {
                CYCountdownPalette.face
                GeometryReader { geometry in
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        CYCountdownPalette.oil.frame(height: geometry.size.height * level)
                    }
                    .animation(reduceMotion ? nil : CYMotion.second, value: level)
                }
                VStack(spacing: 12) {
                    if let kicker { Text(verbatim: kicker).font(.subheadline.weight(.semibold)) }
                    Text(verbatim: clock).cyText(.dataXL).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                    if finished, let doneText {
                        Text(verbatim: doneText).font(.headline).multilineTextAlignment(.center)
                            .accessibilityIdentifier("nativeGames.countdown.done")
                    }
                }
                .padding(20)
                .foregroundStyle(Color.white)
                .blendMode(.difference)
            }
            .compositingGroup()
            .frame(maxWidth: .infinity, minHeight: 260)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: appJoinedList([kicker, clock, finished ? doneText : nil].compactMap { $0 }, locale: locale)))
            .accessibilityIdentifier("nativeGames.countdown.clock")
        }
    }
}

/// The running reading of a timed kit, in milliseconds. A class, so that writing it redraws only the views that read it.
@MainActor @Observable final class NativeTimedClock {
    private(set) var elapsed = 0
    func show(_ milliseconds: Int) { if milliseconds != elapsed { elapsed = milliseconds } }
}

/// The big figure.
@MainActor private struct NativeTimedClockFigure: View {
    let clock: NativeTimedClock
    let label: (Int) -> String
    var body: some View {
        Text(verbatim: label(clock.elapsed))
            .cyText(.dataXL)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .contentTransition(.numericText())
            .frame(maxWidth: .infinity)
    }
}

/// Type-in: the time left as a bar.
@MainActor private struct NativeTimedClockBar: View {
    let clock: NativeTimedClock
    let seconds: Double
    var body: some View {
        ProgressView(value: max(0, min(1, 1 - Double(clock.elapsed) / (seconds * 1000)))).accessibilityHidden(true)
    }
}

/// MP `sw__cap` / `sw__hat` under the running stopwatch.
@MainActor private struct NativeStopwatchCap: View {
    let clock: NativeTimedClock
    let paused: Bool
    var body: some View {
        Text(LocalizedStringKey(paused ? "playkit.stopwatch.paused"
                                : clock.elapsed >= 1000 ? "playkit.stopwatch.capHidden" : "playkit.stopwatch.capOn"))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("nativeGames.stopwatch.cap")
    }
}

/// MP `sw__bar`: the small clock, masked with the figure.
@MainActor private struct NativeStopwatchBarClock: View {
    let clock: NativeTimedClock
    var body: some View {
        Label {
            Text(verbatim: clock.elapsed >= 1000 ? "––:––.––" : NativeGameTimedKit.stopwatchBarText(clock.elapsed)).monospacedDigit()
        } icon: { Image(systemName: "clock") }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
    }
}

/// VoiceOver's value of the whole stage; the stage itself is not drawn again when the reading changes.
@MainActor private struct NativeTimedClockValue: ViewModifier {
    let clock: NativeTimedClock
    let value: (Int) -> Text
    func body(content: Content) -> some View { content.accessibilityValue(value(clock.elapsed)) }
}

/// The stopwatch stage is one big stop target (MP `sw__mid bindtap="onStop"`); other timed kits attach nothing.
private struct NativeTimedStageTap: ViewModifier {
    let active: Bool
    let action: @MainActor () -> Void
    @ViewBuilder func body(content: Content) -> some View {
        if active {
            content.onTapGesture { action() }.accessibilityAction { action() }
        } else {
            content
        }
    }
}
