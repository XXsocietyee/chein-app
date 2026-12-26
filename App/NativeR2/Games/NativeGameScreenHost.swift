import SwiftUI

/// Kits drawn through `NativeGameShell` while `NativeR2Flags.games` is on.
/// Half A (this file's lane): templates 1–3. Half B adds templates 4–6 in `templateB`.
enum NativeGameKits {
    static let templateA: Set<PlayKitScreenKind> = [
        // 1 Answer
        .qa, .typeIn, .predict, .estimate, .pricePair, .diyName, .note, .profile,
        // 2 Sort & match
        .sort, .classify, .match, .bingo, .silentOrder,
        // 3 Sensors & timing
        .compass, .walk, .steps, .ballShake, .shout, .quietHold, .reaction, .stopwatch, .countdown, .timeWindow, .slowTask
    ]
    /// Templates 4–6 (camera, chance, story choice). Filled by the other half.
    static var templateB: Set<PlayKitScreenKind> { NativeGameKitsB.kinds }
    /// The five kinds that used to fall back to the legacy forms (G-001): true/false, image guess, jigsaw, scratch, compare.
    static var templateC: Set<PlayKitScreenKind> { NativeGameKitsC.kinds }
    /// MP 以物换物 / 调音台 (G1-playkit-a): kinds the app did not have before.
    static let templateD: Set<PlayKitScreenKind> = [.barter, .mixer]
    static func covers(_ kind: PlayKitScreenKind) -> Bool { templateA.contains(kind) || templateB.contains(kind) || templateC.contains(kind) || templateD.contains(kind) }
    /// Kits drawn by a child view that publishes its own bottom-bar action.
    static let childKinds: Set<PlayKitScreenKind> = [.reaction, .countdown, .stopwatch, .typeIn, .ballShake, .quietHold, .compass, .shout,
                                                     .jigsaw, .scratchCard, .compare, .barter, .mixer]
    /// G1-playkit-c: kits whose MP component writes straight from the tap (`nativeWriteDirect`, no confirm sheet).
    static let directWriteKinds: Set<PlayKitScreenKind> = [.qa, .typeIn, .reaction, .stopwatch, .countdown, .quietHold, .shout,
                                                           .scan, .random, .sort, .slowTask]
    /// Kits whose server reply to a wrong typed answer shows under the controls.
    static let wrongReplyKinds: Set<PlayKitScreenKind> = [.qa, .typeIn]
    /// MP parity (G1-playkit-a): actions the mini-program sends without a second confirmation.
    /// coinflip `flip`, blindtaste 确认选择, branch 确认选择 / single option, classify 分好了, compare 就标这些,
    /// accusation 确认指认 (after its own 这是最终指认 dialog), and the ballshake / compass run start and result.
    static let directActions: [PlayKitScreenKind: Set<String>] = [
        .coinFlip: ["FLIP_COIN"],
        .blindTaste: ["SUBMIT_BLIND_TASTE"],
        .branch: ["CHOOSE"],
        .classify: ["SUBMIT_CLASSIFY"],
        .compare: ["SUBMIT_COMPARE"],
        // G8 sort group: MP match 连好了 sends straight from the tap too.
        .match: ["SUBMIT_MATCH"],
        .ballShake: ["START_CHALLENGE", "SUBMIT_BALL_SHAKE"],
        .compass: ["START_CHALLENGE", "SUBMIT_COMPASS"],
        // MP barter 就这样换 / mixer 就是这一轨 send straight away.
        .barter: ["SUBMIT_BARTER"],
        .mixer: ["SUBMIT_MIXER"]
    ]
    static func sendsDirectly(kind: PlayKitScreenKind, action: String, accusation: Bool) -> Bool {
        // r17 #12: the multi-slot accusation (SUBMIT_ACCUSATION) is confirmed by the same 这是最终指认 sheet.
        if accusation {
            return kind == .qa && (action == PlayKitPublishedWrites.accusationAction || action == PlayKitPublishedWrites.accusationSlotsAction)
        }
        return directActions[kind]?.contains(action) == true
    }
    /// MP: these kits draw their own end state (coin face, blind-taste pick, branch ending, bingo ribbon,
    /// classify / compare line). No shell verdict block or result sheet on top of it.
    static let ownsOutcome: Set<PlayKitScreenKind> = [.coinFlip, .blindTaste, .branch, .bingo, .classify, .compare]
}

/// The shell wiring for `PlayKitScreen`. Same `prepare` → review → write path, same
/// `PlayGameOutcome` rules and retry gate; only the drawing changes.
extension PlayKitScreen {
    var usesNativeGame: Bool {
        // G-002: the UG-03 accusation draws inside the shell too (NativeGameAccusationKit).
        // Barter and mixer have no legacy form: the shell is the only playable screen, even if games is turned off.
        if kind == .barter || kind == .mixer { return NativeGameKits.covers(kind) }
        return NativeR2Flags.games && NativeGameKits.covers(kind)
    }

    var nativeGameContainer: some View {
        nativeGameHost
        .onChange(of: nativeTerminal != nil) { ended, now in
            // A retry after the terminal page starts with a fresh timed or sensor kit.
            if ended, !now { childReset = UUID() }
        }
        // MP play-stage: a timed kit counts in 3-2-1 before play.
        .overlay { NativeGameCountInOverlay(active: presentation != .inline && model.state?.deadlineAt != nil && nativeTerminal == nil && !projection.complete) }
        // Success haptic, verdict bounce and the island now live in the shell (G-007).
        .refreshable {
            if model.pending == nil && model.isCurrent && model.phase != "submitting" { await model.refreshAuthoritative() }
        }
        .onChange(of: nativeResultIdentity) { _, next in
            guard next != nil, nativeExpectResult, presentation != .inline else { return }
            nativeExpectResult = false
            nativeResultShown = true
        }
    }

    /// The timed and sensor kits run a clock, a sensor and the bottom button for as long as the screen is open, so they wrap
    /// the shell and hand it their rows (QA-520). Every other kit is only rows inside it.
    @ViewBuilder private var nativeGameHost: some View {
        switch kind {
        case .reaction, .countdown, .stopwatch, .typeIn:
            NativeGameTimedKit(kind: kind, segment: raw, enabled: enabled, active: nativeKitActive,
                onDirty: { dirty = true }, requestReview: nativePrepare,
                revisionIdentity: runtimeIdentity, currentRevisionIdentity: { model.state.map { "\($0.sessionID):\($0.version)" } ?? "" },
                publish: { nativeChildSubmit = $0 },
                r5: model.state?.config["outcomeRulesVersion"].integer == 1,
                r5Deadline: model.state?.deadlineAt != nil,
                container: { rows in AnyView(nativeGameShell(rows: rows)) })
                .modifier(NativeGameKitSkin(name: nativeSkin))
                .id(nativeKitIdentity)
        case .ballShake, .quietHold, .compass, .shout:
            NativeGameSensorKit(kind: kind, segment: raw, enabled: enabled, active: nativeKitActive,
                onDirty: { dirty = true }, requestReview: nativePrepare,
                revisionIdentity: runtimeIdentity, currentRevisionIdentity: { model.state.map { "\($0.sessionID):\($0.version)" } ?? "" },
                makeSensorProvider: makeSensorProvider,
                reportFailure: { (denied: Bool) in nativeReportSensorFailure(denied: denied) },
                challenge: model.state?.challenge ?? .null, sharedChallenge: model.state?.ownerType == 2,
                sendFailures: nativeSendFailures,
                publish: { nativeChildSubmit = $0 },
                container: { rows in AnyView(nativeGameShell(rows: rows)) })
                .modifier(NativeGameKitSkin(name: nativeSkin))
                .id(nativeKitIdentity)
        default: nativeGameShell(rows: nil)
        }
    }

    private var nativeKitActive: Bool { model.isCurrent && raw.object != nil && nativeTerminal == nil }
    /// A new kit after a reset, and once its server segment is there (its start values come from it).
    private var nativeKitIdentity: String { "\(childReset)|\(raw.object != nil)" }

    private func nativeGameShell(rows: AnyView?) -> some View {
        NativeGameShell(
            title: nativeGameTitle,
            style: presentation == .inline ? .embedded : .list,
            reorderable: kind == .sort && enabled,
            close: presentation == .sheet ? { if dirty { leaveReview = true } else { dismiss() } } : nil,
            progress: nativeProgress,
            wrongReply: nativeWrongReply,
            wrongReplyKeepGoing: nativeWrongReply != nil && PlayKitWrongReply.isKeepGoing(segment: raw),
            submit: nativeBottomAction,
            verdict: nativeVerdict,
            score: nativeScore,
            hud: nativeHUD,
            help: nativeHelp,
            analyticsNodeID: model.state?.nodeID,
            analyticsKit: kind.rawValue,
            identifier: "playkit.screen." + kind.rawValue,
            skin: nativeSkin,
            verdictText: nativeVerdictText,
            timedOut: nativeTimedOut,
            resultPresented: $nativeResultShown,
            resultActions: nativeResultActions,
            controls: {
                nativeHeaderSections
                nativeStatusSections
                if let terminal = nativeTerminal { nativeTerminalSection(terminal) }
                else if model.isCurrent && raw.object != nil {
                    if let rows { rows } else { nativeControls }
                    if cooldownBlocksSubmit { Section { cooldownNotice } }
                }
            },
            outcome: { nativeOutcome })
    }

    /// The server verdict the shell celebrates (G-007) and shows in the result sheet. The accusation reads its own ending.
    var nativeVerdict: PlayGameOutcome? {
        accusationProjection == nil && !NativeGameKits.ownsOutcome.contains(kind) ? PlayGameOutcome.resolve(projection) : nil
    }

    /// The black task page; a question is on light paper only when the author picked `theme: light`.
    var nativeSkin: NativeGameSkin.Name {
        NativeGameSkin.name(for: kind, qaLight: raw["theme"].text?.lowercased() == "light")
    }

    /// G8-kits: MP `stage.fail(true)` — the round had a server deadline and it has passed.
    var nativeTimedOut: Bool {
        guard let deadline = model.state?.deadlineAt else { return false }
        return deadline <= Int64(Date().timeIntervalSince1970 * 1000)
    }

    /// G8-kits: MP `stage.win(text)` — the line the kit writes under 通过. Server copy only, never invented.
    var nativeVerdictText: String? {
        NativeGameVerdictLine.text(kind: kind, segment: raw)
    }

    /// A server-reported score, when the kit has one; the result sheet rolls it up (G-009). Never computed on the phone.
    var nativeScore: Int? {
        guard nativeVerdict != nil else { return nil }
        return raw["score"].integer ?? raw["points"].integer
    }

    /// 「第 N 关 · 玩法」; without a station number, the kit name alone.
    var nativeGameTitle: Text {
        // A photo that is only kept is not a check: no 审核 in its title.
        let keepsPhotoOnly = kind == .photoCheck && PhotoCheckPolicy.isRecordOnly(mode: raw["mode"].text)
        let name = appLocalized(keepsPhotoOnly ? "motion2.capture.camera"
                                    : String.LocalizationValue(stringLiteral: "playkit.kind." + kind.rawValue), locale: .current)
        // MP never says 关: the station is 第N站.
        if let ordinal = stage?.ordinal { return Text("nativeGames.stationTitle \(ordinal) \(name)") }
        return Text(verbatim: name)
    }

    var nativeWrongReply: String? {
        guard NativeGameKits.wrongReplyKinds.contains(kind), model.isCurrent, accusationProjection == nil else { return nil }
        // G8: a letter-pool typed answer says it was wrong too (MP `attempts` observer: feedback || 还不对，再看看题面).
        // G5: after 重新选择 (or a fresh tick) the wrong line under a multi pick is cleared (MP `_multiDismiss`).
        if qaMultiPick, (raw["attempts"].integer ?? 0) > 0, !projection.complete, !qaMultiAwaitingReselect { return nil }
        if let reply = PlayKitWrongReply.text(segment: raw) { return reply }
        // MP playkit-qa: a judged wrong answer always says so — typed: 还不对，再看看题面 (`RETRY_TEXT`);
        // multi pick: 还不对，可以再选一次。 Never while judging is off or once finished / passed.
        guard kind == .qa, raw["judge"].bool != false, (raw["attempts"].integer ?? 0) > 0,
              raw["passed"].bool != true, raw["finished"].bool != true else { return nil }
        let mode = (raw["mode"].text ?? "TYPE").uppercased()
        if mode == "TYPE", raw["authoredOutcome"].text != "FAIL" { return appLocalized("playkit.hangman.wrong", locale: .current) }
        if mode == "PICK", raw["multi"].bool == true { return appLocalized("playkit.qa.multiRetry", locale: .current) }
        return nil
    }

    /// Profile asks one question at a time: "第 n/N 题".
    var nativeProgress: NativeGameProgress? {
        guard kind == .profile, !projection.complete else { return nil }
        let total = nativeProfileQuestions.count + (raw["avatar"]["enabled"].bool == true ? 1 : 0)
        guard total > 1 else { return nil }
        return NativeGameProgress(current: min(profileStep, total - 1) + 1, total: total)
    }

    var nativeShowsContinue: Bool {
        PlayGameOutcome.showsContinue(complete: projection.complete, pending: model.pending != nil, phase: model.phase)
    }

    /// The single prominent button: continue once the game is over, otherwise the kit's own action.
    var nativeBottomAction: NativeGameSubmit? {
        // MP terminal-result: 再次挑战 / 重新开始本次玩法 (server RETRY) when allowed, otherwise 关闭.
        if let terminal = nativeTerminal {
            if terminal.canRetry {
                return NativeGameSubmit(title: Text(nativeRetryKey(terminal)), enabled: model.canRetryTerminal,
                                        busy: model.phase == "submitting", identifier: "playkit.terminal.retry",
                                        action: { Task { await model.retryTerminal() } })
            }
            guard presentation != .inline else { return nil }
            return NativeGameSubmit(title: Text("playkit.terminal.close"), enabled: true,
                                    identifier: "playkit.terminal.close", action: { dismiss() })
        }
        // MP accusation: the kit owns its bar — 指认 X while investigating, nothing while 结果确认中, 继续 at the ending.
        if accusationProjection != nil { return model.isCurrent ? nativeChildSubmit : nil }
        // Predict keeps 已经选了 after a pick. 继续故事 is outside that button.
        if presentation != .inline, nativeShowsContinue, !nativePredictHoldsItsButton {
            // MP compare: 继续 (not 继续故事) once marked right or out of tries.
            return NativeGameSubmit(title: Text(kind == .compare ? "playkit.hangman.continue" : "playkit.story.continue"), enabled: true,
                                    identifier: "playkit.story.continue", action: { dismiss() })
        }
        if let kitSubmit = nativeKitSubmit { return kitSubmit }
        // A remounted child republishes on appear; nothing stale shows once the kit is hidden.
        return model.isCurrent && raw.object != nil && NativeGameKits.childKinds.contains(kind) ? nativeChildSubmit : nil
    }

    var nativeResultActions: NativeGameResultActions {
        NativeGameResultActions(
            canRetry: PlayGameOutcome.resolve(projection) == .notPassed && !projection.complete && model.canInteract,
            canContinue: presentation != .inline && nativeShowsContinue,
            retry: { if [.qa, .pricePair, .predict].contains(kind) { selected = [] } },
            continueStory: { dismiss() })
    }

    /// Changes only when the server reports a new verdict, attempt or completion.
    var nativeResultIdentity: String? {
        guard accusationProjection == nil, nativeTerminal == nil, !NativeGameKits.ownsOutcome.contains(kind) else { return nil }
        return PlayGameOutcome.resolve(projection).map { "\($0.rawValue):\(raw["attempts"].integer ?? -1):\(projection.complete)" }
    }

    /// Same write path as `prepare`; also marks that the next server verdict opens the result sheet.
    func nativePrepare(_ action: String, _ payload: [String: PlayWireValue] = [:], _ completion: @escaping () -> Void = {}) {
        // G5: MP blocks the submit while the wrong-answer cooldown runs.
        guard !cooldownBlocksSubmit else { return }
        nativeExpectResult = true
        // G1-playkit-c whole-kit direct writes plus G1-playkit-a per-action direct sends (accusation: only 确认指认).
        if NativeGameKits.sendsDirectly(kind: kind, action: action, accusation: accusationProjection != nil)
            || (accusationProjection == nil && NativeGameKits.directWriteKinds.contains(kind)) {
            nativeWriteDirect(action, payload, completion)
            return
        }
        prepare(action, payload, completion)
    }

    /// MP `playkit-*` components fire start / submit / skip / draw straight from the tap (no confirm sheet);
    /// for accusation the kit's own 这是最终指认 dialog is the confirmation.
    /// Same frozen review (`model.review`: version, session and input contract) and the same write outlet as the
    /// sheet's 确认 (`performWriteOptIn` → `model.submit`); only the extra confirmation tap is gone.
    func nativeWriteDirect(_ action: String, _ payload: [String: PlayWireValue], _ completion: @escaping () -> Void) {
        guard model.pending == nil, model.phase != "submitting" else { nativeSendFailures += 1; return }
        let frozen: PlayKitActionReview
        do { frozen = try model.review(kind: kind.rawValue, action: action, detail: payload) }
        catch { issue = error as? PlayExperienceError ?? .invalidAction; nativeSendFailures += 1; return }
        issue = nil
        let expectedLifetime = lifetime
        Task {
            let submitted = await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/play/advanced/action"],
                explicitKey: frozen.id.uuidString
            ) {
                await model.submit(frozen)
            }
            guard lifetime == expectedLifetime else { return }
            if submitted { issue = nil; dirty = false; completion() } else { nativeSendFailures += 1 }
        }
    }

    /// MP `readfail` / `micdenied`: the report goes straight to the server (no review, like the MP), only when
    /// nothing else is in flight; the next state carries the server's `canSkip`.
    func nativeReportSensorFailure(denied: Bool) {
        guard model.pending == nil, model.phase == "ready",
              let review = try? model.review(kind: kind.rawValue, action: PlayKitSensorStation.reportAction,
                                             detail: ["denied": .bool(denied)]) else { return }
        Task {
            _ = await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/play/advanced/action"],
                explicitKey: review.id.uuidString
            ) {
                await model.submit(review)
            }
        }
    }

    func nativeSubmit(_ action: String, _ payload: [String: PlayWireValue], valid: Bool,
                      title: Text = Text("playkit.review"), identifier: String? = nil) -> NativeGameSubmit {
        NativeGameSubmit(title: cooldownTitle ?? title, enabled: enabled && valid && !cooldownBlocksSubmit, busy: model.phase == "submitting",
                         identifier: identifier ?? "playkit.submit." + kind.rawValue,
                         action: { nativePrepare(action, payload) },
                         accessibilityLabel: cooldownAccessibilityLabel)
    }

    func nativeValid(_ action: String, _ payload: [String: PlayWireValue]) -> Bool {
        (try? PlayKitInputContract.validate(kind: kind.rawValue, action: action, payload: payload, segment: raw)) != nil
    }

    func nativeToggle(_ id: String, multi: Bool) {
        // MP: ticking an option after a wrong multi pick first clears the wrong marks and the line (`_multiDismiss`).
        if multi, qaMultiAwaitingReselect { qaMultiDismiss() }
        if multi { if selected.contains(id) { selected.remove(id) } else { selected.insert(id) } }
        else { selected = [id] }
        dirty = true
    }

    // MARK: Header and status

    @ViewBuilder var nativeHeaderSections: some View {
        // MP: the shell head is not drawn inline — the story is already right above the game.
        if let gameStage = stage, !gameStage.isEmpty, presentation != .inline {
            Section { PlayGameStageHeader(stage: gameStage) }
        }
        // MP slowtask / timewindow draw their own eyebrow + title inside the card (with the glyph / day count),
        // so the shell header leaves both out for them instead of drawing the title twice.
        if !nativeKitOwnsHeading, nativeHeaderHasContent {
        Section {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if let eyebrow = raw["eyebrow"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !eyebrow.isEmpty, eyebrow != projection.title {
                    Text(verbatim: eyebrow).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playkit.eyebrow." + kind.rawValue)
                } else if let fallback = nativeDefaultEyebrow {
                    Text(fallback).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playkit.eyebrow." + kind.rawValue)
                }
                // r17-L19: 现场观察 / 知识题 / 线索推理 under the kicker, when the author set it.
                if let source = answerSource { PlayKitAnswerSourceLabel(source: source, kind: kind) }
                if !projection.title.isEmpty, !nativeQAHidesHeaderTitle {
                    nativeTitleText.cyText(.pageTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                } else if kind == .scan {
                    // MP scan TITLE default 扫描这一站的二维码 for every kind, 显形 included (`titleText`; the server title wins).
                    Text("playkit.scan.title").cyText(.pageTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                if kind == .scan, !projection.complete, raw["kind"].text?.uppercased() == "OVERLAY" {
                    // MP 显形 pill before the scan: 对准这一站的码, then the match note.
                    Text("playkit.scan.aim").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playkit.scan.aim")
                }
                if kind == .scan {
                    // MP `matchNote` right under the title: a code match, not an on-site check.
                    Text("playkit.scan.matchNote").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playkit.scan.matchNote")
                }
                ForEach(nativeHeaderTextKeys, id: \.self) { key in
                    if let value = raw[key].text, !value.isEmpty {
                        if key == "prompt", nativePromptIsHeading {
                            // G8: MP sort / match / classify / compare draw `prompt` as the stage heading (sheet title, 800).
                            Text(verbatim: value).cyText(.pageTitle)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                        } else {
                            Text(verbatim: value).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                // G8: MP qa draws only the play-stage 限时条 for its deadline (`NativeGameLimitBar` below), no extra line.
                // G8-kits: MP only builds `referenceUrl` for the qa family (playkit-view.js:624; qa / hangman wxml), which
                // draw their own 实景参考图 link — no other kit shows a reference photo.
                if let deadline = model.state?.deadlineAt, raw["writable"].bool != false, nativeTerminal == nil {
                    // MP play-stage 限时条 (branch, qa, estimate, …): counts down to the server deadline; the server judges it.
                    NativeGameLimitBar(deadlineAt: deadline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x5)
            .background {
                RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
                    .fill(CYDS.Tone.card)
                    .overlay {
                        RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
                            .fill(LinearGradient(
                                colors: [CYDS.Tone.text.opacity(0.06), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [CYDS.Tone.text.opacity(0.14), CYDS.Tone.text.opacity(0.03)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1
                            )
                    }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowSeparator(.hidden)
        }
        }
    }

    /// QA-520: a stop without a title or any line of its own shows no empty header card.
    private var nativeHeaderHasContent: Bool {
        func filled(_ key: String) -> Bool { !(raw[key].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return kind == .scan || nativeDefaultEyebrow != nil || answerSource != nil || filled("eyebrow")
            || (!projection.title.isEmpty && !nativeQAHidesHeaderTitle) || nativeHeaderTextKeys.contains(where: filled)
            || (model.state?.deadlineAt != nil && raw["writable"].bool != false && nativeTerminal == nil)
    }

    var nativeKitOwnsHeading: Bool { kind == .slowTask || kind == .timeWindow }

    /// G5: MP `qa__multi-tag` — a multi-select pick question carries the small tag 多选 after its title.
    var nativeTitleText: Text {
        let title = Text(verbatim: projection.title)
        guard kind == .qa, accusationProjection == nil, (raw["mode"].text ?? "").uppercased() == "PICK", raw["multi"].bool == true else { return title }
        return title + Text(verbatim: "  ") + Text("playkit.qa.multiTag").font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
    }

    /// MP default eyebrow (`properties.eyebrow.value`) for kits whose eyebrow leads the page when the server sends none.
    var nativeDefaultEyebrow: LocalizedStringKey? {
        switch kind {
        case .musicCorner: return "playkit.music.eyebrow"
        case .silentOrder: return "playkit.silent.eyebrow"
        case .diyName: return "playkit.diy.eyebrow"
        case .blindTaste: return "playkit.blind.eyebrow"
        case .note: return projection.title.isEmpty ? "playkit.note.kicker" : nil
        case .photoCheck: return projection.title.isEmpty ? "playkit.photo.kicker" : nil
        case .profile: return projection.title.isEmpty ? "playkit.profile.kicker" : nil
        default: return nil
        }
    }

    /// Server lines under the title. A kit that draws one of them further down in MP order leaves it out here
    /// (compass `hint` under the how-to line, quiet-hold `sub` under the figure, music-corner `hint` under the player).
    var nativeHeaderTextKeys: [String] {
        switch kind {
        case .compass, .musicCorner: return ["lead", "prompt", "sub"]
        // MP L02-161: the blind-taste page never shows the hint.
        case .blindTaste: return ["lead", "prompt", "sub"]
        case .quietHold: return ["lead", "prompt", "hint"]
        // G8 answer kits: MP qa / predict / estimate / pricepair / diyname / typein print none of these lines (estimate keeps
        // its sub for the reader only); note shows its `prompt`, profile its `lead`.
        case .qa, .predict, .estimate, .pricePair, .diyName, .typeIn: return []
        case .note: return ["prompt"]
        case .profile: return ["lead"]
        // MP playkit-hidden: the hint only after the third miss.
        case .hiddenObject: return (raw["missCount"].integer ?? 0) >= 3 ? ["lead", "prompt", "hint", "sub"] : ["lead", "prompt", "sub"]
        default: return ["lead", "prompt", "hint", "sub"]
        }
    }

    /// Components r1 HUD: the server's score and 「还能错 N 次」 for capped kits, otherwise the attempt count
    /// (the former tries row). The shell adds question progress and hint counts.
    var nativeHUD: NativeGameHUDModel {
        var hud = NativeGameHUDModel()
        guard model.isCurrent, raw.object != nil else { return hud }
        hud.score = raw["score"].integer ?? raw["points"].integer
        // MP play-stage gets no `max-tries` / tries count for these kits.
        if accusationProjection != nil || [PlayKitScreenKind.compare, .blindTaste, .coinFlip].contains(kind) { return hud }
        // QA-452: the task is done (also 不拍照继续, which the server counts as a try): no tries left to show.
        if model.state?.readyForBase == true { return hud }
        // The hidden object counts its misses in `missCount`.
        let used = raw["attempts"].integer ?? raw["tries"].integer ?? raw["missCount"].integer
        // MP `playkit/index.wxml` feeds no `max-tries` to cy-playkit-sort, so sort shows no 还能错 pill.
        // MP stopwatch: `tries` is the cap (cy-play-stage tries / used = attempts), not a used count.
        let stopwatchCap = kind == .stopwatch ? raw["tries"].integer : nil
        // MP playkit-qa `cappedTries`: a pick question can be wrong at most options − 1 times; no pill while judging is off.
        if kind == .qa, raw["judge"].bool == false || projection.complete { return hud }
        if kind != .sort, let cap = raw["maxTries"].integer ?? raw["maxAttempts"].integer ?? stopwatchCap, cap > 0 {
            let options = projection.options.count
            let effective = kind == .qa && (raw["mode"].text ?? "").uppercased() == "PICK" && options > 1 ? min(cap, options - 1) : cap
            hud.triesCap = effective
            hud.triesLeft = max(0, effective - ((kind == .stopwatch ? raw["attempts"].integer : used) ?? 0))
        } else if let used, ![PlayKitScreenKind.typeIn, .sort, .match, .classify].contains(kind) {
            hud.attempts = used
        }
        return hud
    }

    @ViewBuilder var nativeStatusSections: some View {
        if let screenIssue = issue {
            Section { Label { PlayExperienceIssueView(issue: screenIssue) } icon: { Image(systemName: "exclamationmark.triangle") } }
        }
        if let modelIssue = model.issue {
            Section { Label { PlayExperienceIssueView(issue: modelIssue) } icon: { Image(systemName: "exclamationmark.triangle") } }
        }
        if !model.isCurrent {
            Section {
                CYEmptyState(systemImage: "arrow.triangle.2.circlepath", "playkit.sessionChanged")
            }
        } else if raw.object == nil {
            Section {
                // 重新加载 stands here unless the row below already carries the way on.
                CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable", actionTitle: "mp.common.reload",
                             actionIdentifier: "playkit." + kind.rawValue + ".unavailable.reload",
                             action: PlayKitWayOn.of(model) == nil ? nativeReload : nil)
            }
        }
        Section {
            if model.phase == "loading" { ProgressView("playkit.sending") }
            // A refused answer or a failed read greys the kit's own button: one button says how to go on.
            PlayKitWayOnButton(model: model, kit: kind.rawValue)
            if presentation == .inline, PlayKitWayOn.of(model) != .reload, model.pending == nil, model.isCurrent, model.phase != "submitting" {
                Button("playkit.refresh") { Task { await model.refreshAuthoritative() } }
                    .buttonStyle(.cy(.text))
                    .accessibilityIdentifier("playkit." + kind.rawValue + ".refresh")
            }
            CYScreenOfflineWriteBanner(routes: ["/api/play/advanced/action"], session: offlineWriteSession.session)
        } footer: {
            if model.pending != nil { Text("playkit.pendingBoundary") }
        }
    }

    // MARK: Kit dispatch

    @ViewBuilder var nativeControls: some View {
        switch kind {
        case .qa:
            if accusationProjection != nil { nativeAccusation } else { nativeQA }
        case .trueFalse, .imageGuess, .jigsaw, .scratchCard, .compare, .barter, .mixer: nativeControlsC
        case .predict: nativePredict
        case .estimate: nativeEstimate
        case .pricePair: nativePricePair
        case .diyName: nativeDiyName
        case .note: nativeNote
        case .profile: nativeProfile
        case .sort, .match, .classify: nativeReasoning
        case .bingo: nativeBingo
        case .silentOrder: nativeSilentOrder
        case .walk: nativeWalk
        case .slowTask: nativeSlowTask
        case .steps:
            Section { NativeStepsHostView(advanced: model, segment: raw) }
        case .timeWindow:
            Section { NativeTimeWindowHostView(advanced: model, segment: raw) }
        // Drawn by `nativeGameHost`: these kits wrap the shell.
        case .reaction, .countdown, .stopwatch, .typeIn, .ballShake, .quietHold, .compass, .shout: EmptyView()
        default: nativeControlsB
        }
    }

    /// Bottom-bar action for kits whose draft lives on the screen (not in a child view).
    var nativeKitSubmit: NativeGameSubmit? {
        guard raw.object != nil, model.isCurrent else { return nil }
        switch kind {
        case .qa: return accusationProjection != nil ? nativeChildSubmit : nativeQASubmit
        case .trueFalse, .imageGuess: return nativeKitSubmitC
        case .predict: return nativePredictSubmit
        case .estimate: return nativeEstimateSubmit
        case .pricePair:
            guard !projection.complete else { return nil }
            return nativeSubmit("SUBMIT_PRICE_PAIR", ["pickId": .string(selected.first ?? "")], valid: !selected.isEmpty,
                                title: Text("playkit.branch.confirmPick"))
        case .diyName:
            // MP `named`: once the server kept the name the button reads 继续 and only closes the sheet.
            if projection.complete {
                guard presentation == .sheet else { return nil }
                return NativeGameSubmit(title: Text("playkit.diy.continue"), enabled: true,
                                        identifier: "playkit.diyName.continue", action: { dismiss() })
            }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = raw["ctaLabel"].text.flatMap { $0.isEmpty ? nil : $0 }
            return nativeSubmit("SUBMIT_DIY_NAME", ["name": .string(trimmed)], valid: !trimmed.isEmpty,
                                title: label.map { Text(verbatim: $0) } ?? Text("playkitLegacy.name.submit"))
        case .note:
            // MP `g-btn--disabled`: visible 已留下; spoken aria is 已经留过了 (no second write).
            if projection.complete {
                return NativeGameSubmit(title: Text("playkit.note.left"), enabled: false,
                                        identifier: "playkit.note.left", action: {},
                                        accessibilityLabel: Text(verbatim: Locale.current.pick("已经留过了", "Already left")))
            }
            return nativeSubmit("SUBMIT_NOTE", ["text": .string(text)], valid: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                                title: Text("playkit.note.submit"))
        case .profile: return nativeProfileSubmit
        case .sort, .match, .classify: return nativeReasoningSubmit
        case .slowTask: return nativeSlowTaskSubmit
        default: return nativeKitSubmitB
        }
    }

    // MARK: Terminal (MP `components/playkit` terminal-result)

    var nativeTerminal: PlayKitTerminalProjection? {
        // Once the server gave the accusation a result, its own ending shows (MP playkit-view.js `accusation.outcome`).
        guard model.isCurrent, accusationProjection?.outcome == nil, let state = model.state else { return nil }
        return PlayKitTerminalProjection(state: state)
    }

    func nativeRetryKey(_ terminal: PlayKitTerminalProjection) -> LocalizedStringKey {
        switch (terminal.challenge, terminal.leader) {
        case (true, true): return "playkit.terminal.rechallengeLeader"
        case (true, false): return "playkit.terminal.rechallenge"
        case (false, true): return "playkit.terminal.restartLeader"
        case (false, false): return "playkit.terminal.restart"
        }
    }

    /// Title → qa answer → 得分 N (> 0) → 已完成 N 项 (> 0) → server reply (or the kit feedback) → reply images.
    @ViewBuilder func nativeTerminalSection(_ terminal: PlayKitTerminalProjection) -> some View {
        Section {
            Label(LocalizedStringKey(terminal.expired ? "playkit.terminal.expired" : "playkit.terminal.failed"),
                  systemImage: terminal.expired ? "clock.badge.xmark" : "xmark.circle")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("playkit.terminal.title")
            if !terminal.detail.isEmpty {
                Text(verbatim: terminal.detail).fixedSize(horizontal: false, vertical: true)
            }
            if let score = terminal.score {
                Text("playkit.terminal.score \(score)").monospacedDigit()
            }
            if let units = terminal.completedUnits {
                Text("playkit.terminal.units \(units)").monospacedDigit()
            }
            let reply = terminal.feedback.isEmpty ? (projection.feedback ?? "") : terminal.feedback
            if !reply.isEmpty {
                Text(verbatim: reply).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(terminal.images, id: \.self) { url in artwork(url) }
            if terminal.canRetry, presentation != .inline {
                Button("playkit.terminal.close") { dismiss() }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.terminal.dismiss")
            }
        }
        .accessibilityIdentifier("playkit.terminal")
    }

    // MARK: Result

    @ViewBuilder var nativeOutcome: some View {
        if accusationProjection == nil, !NativeGameKits.ownsOutcome.contains(kind),
           reasoningFeedback.showsResult(for: projection), let outcome = PlayGameOutcome.resolve(projection) {
            Section {
                NativeGameResultCard(
                    outcome: outcome,
                    open: !projection.complete,
                    verdictTitle: nativeVerdictTitle,
                    feedback: (nativeWrongReply == nil) ? projection.feedback : nil
                ) {
                    PlayKitCloseHintLine(count: projection.closeHint)
                    nativeOutcomeExtras
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .listRowSeparator(.hidden)
            } header: {
                Text("nativeGames.result.title")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .accessibilityIdentifier("nativeGames.result")
        }
    }

    var nativeVerdictTitle: LocalizedStringKey? {
        if kind == .qa, raw["judge"].bool != false, let passed = projection.reportedPass,
           !PlayKitNoRightAnswer.applies(kind: kind, segment: raw) {
            let shot = (raw["mode"].text ?? "").uppercased() == "SHOT"
            return passed ? (shot ? "playkit.qa.head.shot" : "playkit.qa.head.ok") : "playkit.qa.head.no"
        } else if PlayKitNoRightAnswer.applies(kind: kind, segment: raw) && projection.reportedPass != nil {
            return "playkit.story.recorded"
        } else if let passed = projection.reportedPass {
            return passed ? "playkit.result.passed" : "playkit.result.notPassed"
        } else if projection.complete {
            return "playkit.result.recorded"
        }
        return nil
    }

    @ViewBuilder var nativeVerdictLabel: some View {
        if kind == .qa, raw["judge"].bool != false, let passed = projection.reportedPass,
           !PlayKitNoRightAnswer.applies(kind: kind, segment: raw) {
            // MP `fbHead`: 答对了 / 再想想, and 拍好了 for a photo answer (no right or wrong).
            let shot = (raw["mode"].text ?? "").uppercased() == "SHOT"
            Label(passed ? (shot ? "playkit.qa.head.shot" : "playkit.qa.head.ok") : "playkit.qa.head.no",
                  systemImage: passed ? "checkmark.circle" : "info.circle")
        } else if PlayKitNoRightAnswer.applies(kind: kind, segment: raw) && projection.reportedPass != nil {
            Label("playkit.story.recorded", systemImage: "bookmark.circle")
        } else if let passed = projection.reportedPass {
            Label(passed ? "playkit.result.passed" : "playkit.result.notPassed", systemImage: passed ? "checkmark.circle" : "info.circle")
        } else if projection.complete {
            Label("playkit.result.recorded", systemImage: "checkmark.circle")
        }
    }

    @ViewBuilder var nativeOutcomeExtras: some View {
        if kind == .qa, let answer = raw["answerId"].text, !answer.isEmpty, projection.complete {
            LabeledContent {
                Text(verbatim: projection.options.first { $0.id == answer }?.label ?? answer)
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.text)
            } label: {
                Text("playkit.qa.revealedAnswer")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        if kind == .qa, projection.complete,
           let answerText = PlayKitHandMark.strip(raw["answerText"].text)?.trimmingCharacters(in: .whitespacesAndNewlines), !answerText.isEmpty {
            // MP `qa__fb` {{answerText}} whenever the question is finished, as its own line.
            Text(verbatim: answerText)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("playkit.qa.answerText")
        }
        if kind == .qa, projection.complete || (raw["attempts"].integer ?? 0) > 0 {
            ForEach((raw["lastFeedbackImages"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }, id: \.self) { url in
                artwork(url)
            }
        }
        if kind == .typeIn, let result = projection.typeInResultKey {
            Text(LocalizedStringKey(result))
                .cyText(.bodyCompact)
                .accessibilityIdentifier("playkit.type.result")
        }
    }
}

/// Immersive result celebration card for in-stage verdicts (`11b-game-qa-result`).
/// Renders passed states in crisp emerald green (`CYDS.Tone.success`) with a soft halo and snappy spring entrance.
@MainActor private struct NativeGameResultCard<Extras: View>: View {
    let outcome: PlayGameOutcome
    let open: Bool
    let verdictTitle: LocalizedStringKey?
    let feedback: String?
    @ViewBuilder let extras: () -> Extras
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var accentColor: Color {
        switch outcome {
        case .passed: return CYDS.Tone.success
        case .notPassed: return CYDS.Tone.warning
        case .recorded, .noVerdict: return CYDS.Tone.info
        }
    }

    private var symbolName: String {
        switch outcome {
        case .passed: return "checkmark.circle.fill"
        case .notPassed: return "arrow.uturn.backward.circle.fill"
        case .recorded: return "bookmark.circle.fill"
        case .noVerdict: return "ellipsis.circle.fill"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x3) {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.16))
                        .frame(width: 44, height: 44)
                    Circle()
                        .strokeBorder(accentColor.opacity(0.32), lineWidth: 1)
                        .frame(width: 44, height: 44)
                    Image(systemName: symbolName)
                        .cyText(.sectionTitle)
                        .foregroundStyle(accentColor)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    if let verdictTitle {
                        Text(verdictTitle)
                            .cyText(.cardTitle)
                            .foregroundStyle(outcome == .passed ? CYDS.Tone.success : CYDS.Tone.text)
                    }
                    Text(LocalizedStringKey(outcome.key(open: open)))
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("playkit.result.story")
                }
                Spacer(minLength: 0)
            }

            if let feedback, !feedback.isEmpty {
                Text(verbatim: feedback)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
            }

            extras()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x5)
        .background {
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .fill(CYDS.Tone.card)
                .overlay {
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .fill(LinearGradient(
                            colors: [accentColor.opacity(outcome == .passed ? 0.12 : 0.06), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .strokeBorder(
                            outcome == .passed ? CYDS.Tone.success.opacity(0.45) : CYDS.Tone.hairline,
                            lineWidth: outcome == .passed ? 1.5 : CYDS.Size.hairline
                        )
                }
        }
        .scaleEffect(appeared || reduceMotion ? 1 : 0.96)
        .opacity(appeared || reduceMotion ? 1 : 0)
        .onAppear {
            guard !appeared else { return }
            withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) { appeared = true }
            if outcome == .passed { CYHaptics.success.play() }
        }
    }
}
