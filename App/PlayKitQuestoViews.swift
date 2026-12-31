import SwiftUI

/// Write outlet for the UG kits. A nil hangman closure is replaced by the advanced SUBMIT_HANGMAN
/// review. A nil accusation closure is replaced by prepare("SUBMIT_QA") when UG-03 is publishable.
typealias PlayKitHangmanWrite = ([String: PlayWireValue]) -> Void
/// Suspect id + r17 #12 statement picks (slot id → option id; empty for a plain accusation).
typealias PlayKitAccusationWrite = (String, [String: String]) -> Void

// MARK: - UG-01 hangman (pages/play/components/playkit-hangman)

/// Cells sit centred above a system-keyboard field. Whatever is typed fills the editable cells
/// in order; tapping a cell focuses the field. The server alone judges the word.
@MainActor struct PlayKitHangmanView: View {
    let projection: PlayKitHangmanProjection
    var enabled = true
    /// Station question and place name fill an empty kit title. Pass text fills empty solved feedback.
    var stationQuestion: String? = nil
    var stationName: String? = nil
    var stationPassText: String? = nil
    var submit: PlayKitHangmanWrite? = nil
    var close: (() -> Void)? = nil
    /// Raw kit segment, for the reference picture. The projection is still the source of the board.
    var segment: PlayWireValue = .null
    var nodeID: Int? = nil
    /// G5: the `playKit` root, for the `mistakeCooldownSec` fallback (MP `cooldownOf(seg, view)`).
    var playKit: PlayWireValue = .null
    var approvedHosts: Set<String> = []
    /// The state version, whether the last action is still out, and whether the server refused it.
    var version: Int? = nil
    var answering = false
    var refused = false
    @State private var text = ""
    @State private var cooldown = PlayKitCooldownTicker()
    @State private var pool: LetterPoolState?
    @State private var typed: [Int: String] = [:]
    @State private var popped: Int?
    @State private var sent = PlayKitSentAnswer()
    @State private var wrong = false
    @State private var unavailable = false
    @State private var loaded = false
    /// UG-01 whole-word answer: one field for the full word, sent as `{input}`. The cells keep the server state.
    @State private var wholeWord = false
    @State private var word = ""
    @FocusState private var focused: Bool
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.playGameStage) private var stage
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack(alignment: .top) {
            CYDS.Tone.bg
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            stageAmbientSpotlight
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            VStack(spacing: CYSpacing.xl) {
                if let stage { PlayGameStageHeader(stage: stage) }
                promptHeroHeader
                if projection.inputMode != .pool { board }
                if projection.inputMode == .pool, projection.poolMalformed {
                    CYEmptyState(systemImage: "exclamationmark.triangle", "playkit.configurationInvalid")
                        .accessibilityIdentifier("playkit.hangman.invalid")
                } else if projection.inputMode == .pool, !projection.solved {
                    poolSection
                } else if !projection.solved && wholeWord {
                    TextField("playkit.hangman.wholePlaceholder", text: Binding(get: { word }, set: {
                        word = String(PlayKitHangmanProjection.codePoints($0).prefix(PlayKitHangmanProjection.wholeWordLimit).joined())
                        wrong = false; unavailable = false
                    }))
                        .focused($focused)
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .submitLabel(.done).onSubmit { focused = false }
                        .cyText(.body)
                        .padding(.horizontal, CYSpacing.lg).frame(minHeight: 48)
                        .background(Capsule().fill(CYDS.Tone.card))
                        .overlay(Capsule().strokeBorder(wrong ? CYColor.dangerText : CYDS.Tone.text.opacity(0.18)))
                        .frame(maxWidth: 320)
                        .disabled(!enabled)
                        .accessibilityLabel(Text("playkit.hangman.wholeField"))
                        .accessibilityIdentifier("playkit.hangman.wholeField")
                    wrongLine
                } else if !projection.solved {
                    // MP `hm__in` (de13d8e3 playkit-hangman/index.wxml): spoken 逐字猜词输入框.
                    // 「点格子，用系统键盘输入」is a source comment and is not painted or spoken.
                    TextField("", text: Binding(get: { text }, set: { input($0) }), prompt: Text(verbatim: ""))
                        .focused($focused)
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .submitLabel(.done).onSubmit { focused = false }
                        .cyText(.body)
                        .padding(.horizontal, CYSpacing.lg).frame(minHeight: 48)
                        .background(Capsule().fill(CYDS.Tone.card))
                        .overlay(Capsule().strokeBorder(wrong || overLimit ? CYColor.dangerText : CYDS.Tone.text.opacity(0.18)))
                        .frame(maxWidth: 280)
                        .disabled(!enabled)
                        .accessibilityLabel(Text(verbatim: locale.pick("逐字猜词输入框", "Word guess input")))
                        .accessibilityIdentifier("playkit.hangman.field")
                    wrongLine
                } else {
                    NativeGameResultCard(outcome: .passed, open: false, verdictTitle: nil, feedback: nil) {
                    Text(verbatim: projection.display.isEmpty ? "—" : projection.display)
                        .cyText(.cardTitle).foregroundStyle(CYNight.verify)
                        .accessibilityIdentifier("playkit.hangman.display")
                    if !shownFeedback.isEmpty {
                        Text(verbatim: shownFeedback).cyText(.body).foregroundStyle(CYColor.textSecondary)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("playkit.hangman.feedback")
                    }
                    }
                }
                Spacer(minLength: CYSpacing.lg)
                if unavailable {
                    Text("playkit.questo.unavailable").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        .multilineTextAlignment(.center).accessibilityIdentifier("playkit.hangman.unavailable")
                }
                if !projection.solved, cooldown.active {
                    // MP `pk-cd`: 线索核对冷却中，{N} 秒后可再次提交 + the emptying bar.
                    PlayKitCooldownNotice(clock: cooldown.clock).frame(maxWidth: 320)
                }
                if !projection.solved, projection.inputMode != .pool { cta }
            }
            .padding(.top, CYSpacing.md)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        // MP `done-tap="{{solved && !inline}}"`: after a solve the stage continues on a screen tap. No 继续 button.
        .overlay {
            if projection.solved, let close {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            load()
            PlayStageAnalytics.track(analytics, .stageEnter, nodeID: nodeID, kit: "hangman")
        }
        .onChange(of: projection) { _, next in
            if next.inputMode == .pool, let fresh = LetterPoolState(hangman: next) {
                pool = pool.map { fresh.rebased(keeping: $0) } ?? fresh
            }
            if next.solved { cooldown.clear() }
        }
        // The version, not the board: the same wrong word twice leaves the board as it was.
        .onChange(of: answerSignal) { _, _ in
            guard sent.settle(version: version, answering: answering, refused: refused) == .judged else { return }
            UIKitHapticsDriver.ensureInstalled()
            if projection.solved {
                HapticsService.shared.play(.rewardOrMedal)
            } else {
                // MP F02: a wrong answer keeps the filled cells; only the red line shows.
                wrong = true
                startCooldown()
                HapticsService.shared.play(.wrongAnswer)
            }
        }
        .onDisappear { cooldown.clear() }
        .cyDomainScreen(.game)
    }

    /// Subtle top-center ambient indigo-gold radial spotlight over OLED black.
    private var stageAmbientSpotlight: some View {
        ZStack(alignment: .top) {
            RadialGradient(
                stops: [
                    .init(color: CYNight.indigo.opacity(0.55), location: 0),
                    .init(color: CYNight.lantern.opacity(0.14), location: 0.42),
                    .init(color: .clear, location: 1),
                ],
                center: UnitPoint(x: 0.5, y: 0.08),
                startRadius: 8,
                endRadius: 260
            )
            .frame(height: 320)
            RadialGradient(
                stops: [
                    .init(color: CYNight.lanternHot.opacity(0.14), location: 0),
                    .init(color: .clear, location: 1),
                ],
                center: UnitPoint(x: 0.5, y: 0.04),
                startRadius: 0,
                endRadius: 150
            )
            .frame(height: 220)
        }
        .frame(maxWidth: .infinity)
    }

    /// Crisp centered `.title2` prompt hero inside a sleek dark glass header with subtle `怎么填` glass pill.
    @ViewBuilder private var promptHeroHeader: some View {
        let reference = projection.solved ? nil : PlayKitReferenceImage.source(in: segment, playKit: playKit)
        if !shownTitle.isEmpty || !projection.solved {
            VStack(spacing: CYSpacing.md) {
                if !shownTitle.isEmpty {
                    Text(verbatim: shownTitle)
                        .cyText(.sheetTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("playkit.hangman.title")
                }
                // MP order: 怎么填 (server howto, else the MP default line) and 看不清？查看资料图 sit under the title,
                // above the board, in every input mode while unsolved.
                if !projection.solved {
                    // Under each other at accessibility text sizes.
                    let links = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYSpacing.sm))
                                                                    : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
                    links {
                        PlayKitHowToButton(text: projection.howTo ?? appLocalized("playkit.hangman.howToDefault", locale: locale))
                            .padding(.horizontal, CYSpacing.md)
                            .padding(.vertical, CYSpacing.xs)
                            .cyGlass(in: Capsule())
                            .overlay(Capsule().strokeBorder(CYNight.glassEdgeTop, lineWidth: 0.5))
                        if let reference {
                            PlayKitReferenceButton(source: reference, alt: PlayKitReferenceImage.alt(in: segment),
                                                   approvedHosts: approvedHosts, nodeID: nodeID, kit: "hangman",
                                                   title: "playkit.reference.openUnclear")
                                .padding(.horizontal, CYSpacing.md)
                                .padding(.vertical, CYSpacing.xs)
                                .cyGlass(in: Capsule())
                                .overlay(Capsule().strokeBorder(CYNight.glassEdgeTop, lineWidth: 0.5))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CYSpacing.lg)
            .padding(.vertical, CYSpacing.lg)
            .background(
                RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous)
                    .fill(CYDS.Tone.card.opacity(0.78))
            )
            .cyGlass(in: RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [CYNight.glassEdgeTop, CYNight.glassEdgeBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.5
                    )
            )
        }
    }

    private var answerSignal: String { "\(version ?? -1)|\(answering)|\(refused)" }

    /// MP: a judged wrong answer starts the cooldown (seg → playKit seconds).
    private func startCooldown() {
        cooldown.start(PlayKitMistakeCooldownSource.seconds(segment: segment, playKit: playKit))
    }

    /// MP `overLimit`: more characters typed than there are cells (cell mode only; the whole-word field is separate).
    private var overLimit: Bool {
        projection.inputMode != .pool && !wholeWord && !projection.solved && projection.overLimit(text)
    }

    private var shownTitle: String { projection.stationTitle(question: stationQuestion, placeName: stationName) }
    private var shownFeedback: String { projection.stationFeedback(passText: stationPassText) }

    /// MP `wrongFeedback`: the server's `lastFeedback` for an unsolved board, else the default line.
    private var wrongReply: String? {
        guard !projection.solved, let reply = segment["lastFeedback"].text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !reply.isEmpty else { return nil }
        let shown = PlayKitHandMark.strip(reply)
        return shown.isEmpty ? nil : shown
    }

    private var wrongLine: some View {
        Group {
            if overLimit {
                Text("playkit.hangman.overLimit \(projection.blankCount)").accessibilityIdentifier("playkit.hangman.overLimit")
            } else if wrong {
                NativeGameResultCard(outcome: .notPassed, open: true, verdictTitle: nil,
                                     feedback: wrongReply ?? appLocalized("playkit.hangman.wrong", locale: locale)) {}
                    .accessibilityIdentifier("playkit.hangman.wrong")
            }
            else { Text(verbatim: " ").accessibilityHidden(true) }
        }
        .cyText(.meta).foregroundStyle(CYColor.dangerText)
        .animation(reduceMotion ? nil : CYMotion.fade, value: wrong)
    }

    /// Cells or the whole word; switching keeps what was typed in each.
    private var modeSwitch: some View {
        Button(wholeWord ? "playkit.hangman.useCells" : "playkit.hangman.useWholeWord") {
            wholeWord.toggle(); wrong = false; unavailable = false
        }
        .buttonStyle(.cy(.text, fullWidth: false))
        .disabled(!enabled)
        .accessibilityIdentifier("playkit.hangman.mode")
    }

    private var board: some View {
        PlayKitCenteredFlow(spacing: CYSpacing.md) {
            ForEach(projection.groups(typed: typed)) { group in
                if let separator = group.separator {
                    Text(verbatim: separator).cyText(.cardTitle).foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
                } else {
                    HStack(spacing: CYSpacing.xs) { ForEach(group.cells) { cell($0) } }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        // G8: MP `hm__board` aria 答案：X once solved, else 答案格.
        .accessibilityLabel(projection.solved ? Text("playkit.hangman.answer \(projection.display)") : Text("playkit.hangman.boardLabel"))
        .accessibilityIdentifier("playkit.hangman.board")
    }

    private func cell(_ cell: PlayKitHangmanCell) -> some View {
        let given = cell.slot.kind == .prefilled
        let active = focused && !projection.solved && cell.order == min(typed.count, projection.blankCount - 1)
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return Button {
            if !given && !projection.solved && enabled {
                CYHaptics.impactLight.play()
                focused = true
            }
        } label: {
            Text(verbatim: cell.character)
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundStyle(given ? CYNight.lanternHot : CYDS.Tone.text)
                // a11y-dt r3: keep word cells on one line while VoiceOver and Large Content Viewer preserve the letter.
                .dynamicTypeSize(...DynamicTypeSize.large)
                .frame(width: 48, height: 54)
                .background(shape.fill(given ? CYDS.Tone.raised : CYDS.Tone.card))
                .overlay(
                    shape.strokeBorder(
                        projection.solved
                            ? CYNight.verify
                            : (given ? CYNight.lanternHot.opacity(0.55) : (active ? CYDS.Tone.text : CYDS.Tone.text.opacity(0.18))),
                        lineWidth: active ? 1.5 : 1
                    )
                )
                .shadow(
                    color: projection.solved
                        ? CYNight.verify.opacity(0.35)
                        : (given ? CYNight.lantern.opacity(0.28) : (active ? CYDS.Tone.text.opacity(0.32) : .clear)),
                    radius: 10,
                    y: 0
                )
                .opacity(popped == cell.slot.index && !reduceMotion ? 0.78 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer {
            Text(verbatim: cell.character)
        }
        .disabled(given || projection.solved)
        .accessibilityLabel(cell.character.isEmpty
            ? Text("playkit.hangman.cellEmpty \(cell.slot.index + 1)")
            : Text("playkit.hangman.cell \(cell.slot.index + 1) \(cell.character)"))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("playkit.hangman.cell.\(cell.slot.index)")
    }

    /// MP: `{N}s 后可重试` while cooling down, else 提交 / 提交中…. One submit button in every state (§5 one primary).
    private var ctaTitle: LocalizedStringKey {
        if cooldown.active { return "playkit.cooldown.retryShort \(cooldown.left)" }
        // G8: MP 提交中… while the answer is out (`enabled` is off while the write is in flight and comes back
        // on a failure, so the label never sticks). Submit exists only while unsolved (`wx:if="{{!solved}}"`).
        return LocalizedStringKey(sent.isWaiting && !enabled ? "playkit.answer.submitting" : "确认")
    }

    private var cta: some View {
        CYPillButton(ctaTitle) {
            guard !cooldown.active else { return }
            send()
        }
        .disabled(cooldown.active || !enabled || currentPayload == nil || overLimit)
        // MP aria while cooling down: `{N} 秒后可提交`.
        .accessibilityLabel(cooldown.active ? Text("playkit.cooldown.a11ySubmit \(cooldown.left)") : Text(ctaTitle))
        .accessibilityIdentifier("playkit.submit.hangman")
    }

    @ViewBuilder private var poolSection: some View {
        if let binding = Binding($pool) {
            PlayKitLetterPoolInput(state: binding, enabled: enabled && !projection.solved, identifierPrefix: "playkit.hangman",
                                   onEdit: { wrong = false; unavailable = false })
        }
        // MP `hm__err`: one line, wrongFeedback || 还不对，再看看题面, only after a wrong submit (怎么填 is already above).
        wrongLine
        if !projection.solved { PlayKitCloseHintLine(count: PlayKitCloseHint.read(segment["closeHint"])) }
        PlayKitLetterPoolActions(enabled: enabled, canClear: pool?.hasPlacedCandidates == true,
            canSubmit: pool?.isComplete == true && pool?.hasPlacedCandidates == true && !cooldown.active,
            identifierPrefix: "playkit.hangman", submitIdentifier: "playkit.submit.hangman",
            clear: { pool?.clearAll(); wrong = false },
            submit: send)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        text = projection.initialText
        typed = projection.distribute(text)
        if let fresh = LetterPoolState(hangman: projection) { pool = fresh }
    }

    private func input(_ value: String) {
        // G5: MP has no maxlength — extra characters stay in the field and 最多填 {N} 个字 shows (generous safety cap only).
        let limited = String(PlayKitHangmanProjection.codePoints(value).prefix(max(1, projection.blankCount) + 64).joined())
        let next = projection.distribute(limited)
        // Only a newly filled cell pops; deleting does not.
        let changed = next.keys.filter { next[$0] != typed[$0] }.max()
        text = limited; typed = next; wrong = false; unavailable = false
        guard let changed else { return }
        if !reduceMotion {
            withAnimation(CYMotion.fade) { popped = changed }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(220))
                if popped == changed { withAnimation(CYMotion.fade) { popped = nil } }
            }
        }
    }

    private var currentPayload: [String: PlayWireValue]? {
        if projection.inputMode == .pool {
            guard let pool, pool.isComplete, pool.hasPlacedCandidates else { return nil }
            return pool.hangmanPayload
        }
        return wholeWord ? PlayKitHangmanProjection.wholeWordPayload(word) : projection.payload(typed: typed)
    }

    private func send() {
        guard enabled, !answering, !projection.solved, !overLimit, !cooldown.active, let payload = currentPayload else { return }
        guard let submit else { unavailable = true; return }
        sent.send(version: version)
        submit(payload)
    }
}

/// Shared letter-pool input: answer slots on top, candidates below.
/// Tapping a candidate fills the first empty slot. Tapping a filled slot returns it.
@MainActor struct PlayKitLetterPoolInput: View {
    @Binding var state: LetterPoolState
    let enabled: Bool
    let identifierPrefix: String
    let onEdit: () -> Void
    @ScaledMetric(relativeTo: .title2) private var slotWidth: CGFloat = 48
    @ScaledMetric(relativeTo: .title2) private var slotHeight: CGFloat = 54
    @ScaledMetric(relativeTo: .title3) private var keySize: CGFloat = 52

    private var activeSlotID: Int? {
        guard enabled else { return nil }
        return state.slots.first(where: { $0.isFillable && $0.poolIndex == nil && $0.carried == nil })?.id
    }

    var body: some View {
        let tileWidth = max(slotWidth, 48)
        let tileHeight = max(slotHeight, 54)
        let keyTile = max(keySize, 52)
        VStack(alignment: .center, spacing: CYSpacing.xl) {
            // G8: MP letter pool (style/letter-pool.wxss) is slots then candidates, no instruction line; the
            // how-to stays spoken as the slots' hint.
            PlayKitCenteredFlow(spacing: 10) {
                ForEach(state.slots) { slot in
                    let value = state.text(of: slot)
                    if slot.isFillable {
                        Button {
                            if state.clear(slotID: slot.id) {
                                CYHaptics.impactLight.play()
                                onEdit()
                            }
                        } label: {
                            PlayKitLetterSlotFace(
                                text: value,
                                fixed: false,
                                isSeparator: false,
                                isActive: activeSlotID == slot.id,
                                width: tileWidth,
                                height: tileHeight
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(!enabled || slot.poolIndex == nil)
                        // MP aria 第 N 格：X / 第 N 格：空 (+ 点一下退回 as the hint).
                        .accessibilityLabel(value.map { Text("playkit.hangman.cell \(slot.id + 1) \($0)") } ?? Text("playkit.hangman.cellEmpty \(slot.id + 1)"))
                        .accessibilityHint(slot.poolIndex == nil ? Text("playkit.letterPool.instructions") : Text("playkit.letterPool.returnHint"))
                        .accessibilityIdentifier(identifierPrefix + ".slot." + String(slot.id))
                    } else {
                        PlayKitLetterSlotFace(
                            text: value,
                            fixed: true,
                            isSeparator: slot.kind == .separator,
                            isActive: false,
                            width: tileWidth,
                            height: tileHeight
                        )
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: value ?? ""))
                        .accessibilityIdentifier(identifierPrefix + ".fixed." + String(slot.id))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("playkit.letterPool.answerRowReturn"))

            LazyVGrid(columns: [GridItem(.adaptive(minimum: keyTile, maximum: max(64, keyTile)), spacing: 10)], alignment: .center, spacing: 10) {
                ForEach(Array(state.pool.enumerated()), id: \.offset) { index, character in
                    let used = state.isUsed(index)
                    PlayKitPoolKeyTile(
                        character: character,
                        size: keyTile,
                        used: used,
                        disabled: !enabled || used || state.isComplete
                    ) {
                        if state.pick(index) {
                            CYHaptics.impactLight.play()
                            onEdit()
                        }
                    }
                    .accessibilityLabel(Text("playkit.letterPool.candidate \(character)"))
                    .accessibilityValue(used ? Text("playkit.letterPool.used") : Text(verbatim: ""))
                    .accessibilityIdentifier(identifierPrefix + ".candidate." + String(index))
                }
            }
            .padding(.horizontal, CYSpacing.sm)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("playkit.letterPool.candidates"))
        }
    }
}

/// Elevated 52x52 tactile character key tile with top specular sheen, bottom depth rim, and spring press feedback.
@MainActor private struct PlayKitPoolKeyTile: View {
    let character: String
    let size: CGFloat
    let used: Bool
    let disabled: Bool
    let action: () -> Void
    @State private var tapped = false
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        Button {
            if !reduceMotion {
                withAnimation(CYMotion.press) { tapped = true }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(110))
                    withAnimation(CYMotion.snappy) { tapped = false }
                }
            }
            action()
        } label: {
            Text(verbatim: character)
                .cyText(.sectionTitle, weight: .semibold)
                .foregroundStyle(used ? CYDS.Tone.text3 : CYDS.Tone.text)
                .frame(maxWidth: .infinity, minHeight: size)
                .background {
                    shape.fill(CYDS.Tone.card)
                    shape.fill(
                        LinearGradient(
                            colors: [
                                CYDS.Tone.text.opacity(used ? 0.02 : 0.14),
                                CYDS.Tone.text.opacity(used ? 0.0 : 0.03),
                                CYDS.Tone.bg.opacity(used ? 0.0 : 0.20),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                CYDS.Tone.text.opacity(used ? 0.06 : 0.24),
                                CYDS.Tone.text.opacity(used ? 0.03 : 0.06),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
                )
                .shadow(color: Color.black.opacity(used ? 0 : 0.55), radius: 3, y: 2)
                .scaleEffect(tapped ? 0.92 : (used ? 0.95 : 1.0))
                .opacity(used ? 0.34 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: used)
    }
}

@MainActor struct PlayKitLetterPoolActions: View {
    let enabled: Bool
    let canClear: Bool
    let canSubmit: Bool
    let identifierPrefix: String
    let submitIdentifier: String
    let clear: () -> Void
    let submit: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CYSpacing.md) { clearButton; submitButton }
            VStack(alignment: .leading, spacing: CYSpacing.md) { clearButton; submitButton }
        }
    }

    private var clearButton: some View {
        let active = enabled && canClear
        return Button {
            CYHaptics.impactLight.play()
            clear()
        } label: {
            Label("playkit.letterPool.clear", systemImage: "delete.left")
                .cyText(.button)
                .foregroundStyle(active ? CYDS.Tone.text : CYDS.Tone.text3)
                .frame(maxWidth: .infinity)
                .frame(minHeight: CYDS.Size.button)
                .background(CYDS.Tone.card.opacity(active ? 0.72 : 0.42), in: Capsule())
                .cyGlass(in: Capsule())
                .overlay(Capsule().strokeBorder(CYDS.Tone.text.opacity(active ? 0.18 : 0.08), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .disabled(!active)
        .accessibilityIdentifier(identifierPrefix + ".clear")
    }

    private var submitButton: some View {
        let active = enabled && canSubmit
        return Button {
            CYHaptics.impactMedium.play()
            submit()
        } label: {
            Text(LocalizedStringKey(identifierPrefix == "playkit.hangman" ? "确认" : "playkit.letterPool.submit"))
                .cyText(.button)
                .foregroundStyle(active ? CYDS.Tone.onAccent : CYDS.Tone.text2)
                .frame(maxWidth: .infinity)
                .frame(minHeight: CYDS.Size.button)
                .background(active ? CYDS.Tone.accent : CYDS.Tone.raised, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(active ? Color.clear : CYDS.Tone.hairline, lineWidth: 0.5)
                )
                .shadow(color: active ? CYDS.Tone.text.opacity(0.22) : .clear, radius: 10, y: 2)
        }
        .buttonStyle(.plain)
        .disabled(!active)
        .accessibilityIdentifier(submitIdentifier)
    }
}

@MainActor struct PlayKitLetterSlotFace: View {
    let text: String?
    let fixed: Bool
    var isSeparator = false
    var isActive = false
    var width: CGFloat = 48
    var height: CGFloat = 54
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        if isSeparator {
            Text(verbatim: text ?? "·")
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYSpacing.xs)
        } else {
            let filled = !fixed && text != nil
            let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            ZStack(alignment: .bottom) {
                Text(verbatim: text ?? " ")
                    .cyText(.sheetTitle)
                    // Page standard (kits.js K.hangman): a given letter is a grey cell, not lantern gold.
                    .foregroundStyle(fixed ? CYDS.Tone.text2 : CYDS.Tone.text)
                    .frame(minWidth: width, minHeight: height)
                if isActive && !fixed && text == nil {
                    Capsule()
                        .fill(CYDS.Tone.text.opacity(0.8))
                        .frame(width: 16, height: 2)
                        .padding(.bottom, 8)
                        .accessibilityHidden(true)
                }
            }
            .background {
                if fixed {
                    shape.fill(CYDS.Tone.raised)
                    shape.fill(
                        LinearGradient(
                            colors: [CYDS.Tone.text.opacity(0.06), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                } else if filled {
                    shape.fill(CYDS.Tone.raised)
                    shape.fill(
                        LinearGradient(
                            colors: [CYDS.Tone.text.opacity(0.10), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                } else {
                    shape.fill(CYDS.Tone.card)
                }
            }
            .overlay {
                if fixed {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [CYDS.Tone.text.opacity(0.24), CYDS.Tone.text.opacity(0.10)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
                } else if isActive {
                    shape.strokeBorder(CYDS.Tone.text, lineWidth: 1.5)
                } else if filled {
                    shape.strokeBorder(CYDS.Tone.text.opacity(0.75), lineWidth: 1.5)
                } else {
                    shape.strokeBorder(CYDS.Tone.text.opacity(0.18), lineWidth: 1)
                }
            }
            .shadow(
                color: fixed
                    ? .clear
                    : (isActive ? CYDS.Tone.text.opacity(0.34) : (filled ? CYDS.Tone.text.opacity(0.16) : .clear)),
                radius: 10,
                y: 0
            )
            .animation(reduceMotion ? nil : CYMotion.snappy, value: isActive)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: text)
        }
    }
}

/// TYPE question letter pool. Submit stays on the question form; this view only arranges characters.
@MainActor struct PlayKitQuestionLetterPoolView: View {
    let segment: PlayWireValue
    let revision: String
    let enabled: Bool
    /// The wait after a mistake runs: 提交 is off, the letters can still be moved.
    var submitBlocked = false
    let onDirty: () -> Void
    let requestReview: PlayKitReviewRequest
    @State private var pool: LetterPoolState?
    @State private var loadedRevision: String?
    private var letterPool: PlayQuestionLetterPool? { try? PlayQuestionLetterPool(question: segment) }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if letterPool != nil, let binding = Binding($pool) {
                // G8: MP shows no 已去掉 N 个干扰字 line; the smaller pool speaks for itself.
                PlayKitLetterPoolInput(state: binding, enabled: enabled, identifierPrefix: "playkit.letterPool", onEdit: onDirty)
                PlayKitLetterPoolActions(enabled: enabled, canClear: binding.wrappedValue.hasPlacedCandidates,
                    canSubmit: binding.wrappedValue.isComplete && !submitBlocked,
                    identifierPrefix: "playkit.letterPool", submitIdentifier: "playkit.submit.qa",
                    clear: { pool?.clearAll(); onDirty() },
                    submit: { if let state = pool { requestReview("SUBMIT_QA", state.questionPayload, {}) } })
            } else {
                CYEmptyState(systemImage: "exclamationmark.triangle", "mp.common.loadFailed")
                    .accessibilityIdentifier("playkit.letterPool.invalid")
            }
        }
        .onAppear { synchronize() }
        .onChange(of: revision) { _, _ in synchronize() }
    }
    private func synchronize() {
        guard loadedRevision != revision else { return }
        loadedRevision = revision
        guard let letterPool, let fresh = LetterPoolState(question: letterPool) else { pool = nil; return }
        pool = pool.map { fresh.rebased(keeping: $0) } ?? fresh
    }
}

// MARK: - UG-03 / UG-04 accusation (pages/play/components/playkit-accusation)

/// Clue board, one suspect card at a time, "accuse X", a centred final confirmation, then an end
/// screen that only reads the server verdict.
@MainActor struct PlayKitAccusationView: View {
    let projection: PlayKitAccusationProjection
    var approvedHosts: Set<String> = []
    var enabled = true
    /// False when the host header already shows the qa title.
    var showsTitle = true
    var accuse: PlayKitAccusationWrite? = nil
    var close: (() -> Void)? = nil
    @State private var current = 0
    @State private var flipping = false
    @State private var confirmOpen = false
    @State private var openClue: Int?
    /// a11y-dt r3: the initial grows with Dynamic Type instead of clipping in a fixed 52 pt circle.
    @ScaledMetric(relativeTo: .title3) private var suspectInitial: CGFloat = 52
    @ScaledMetric(relativeTo: .largeTitle) private var confirmInitial: CGFloat = 72
    @State private var unavailable = false
    /// r17 #12: how / why picks; changing a pick costs no attempt.
    @State private var picks: [String: String] = [:]
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale
    /// r17 L15: set only in a team; the leader can send the server's suspects to a team vote.
    @Environment(\.teamSocial) private var team

    private var clueShown: Binding<Bool> {
        Binding(get: { openClue != nil }, set: { shown in if !shown { openClue = nil } })
    }

    /// The three board notes of the mini-program prototype, cycled: tilt in degrees.
    private static let pinTilt: [Double] = [-4, 3, -2, 4, -3, 2]

    var body: some View {
        VStack(spacing: CYSpacing.xl) {
            if projection.showsEnding { ending }
            else {
                if showsTitle && !projection.title.isEmpty {
                    Text(verbatim: projection.title).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true)
                }
                if projection.boardImage != nil || !projection.clues.isEmpty { board }
                ForEach(Array(projection.intro.enumerated()), id: \.offset) { _, block in
                    if case .text(let text) = block {
                        Text(verbatim: text).cyText(.body).foregroundStyle(CYColor.textSecondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if projection.wrongAttempt {
                    Text(verbatim: projection.retryNote.isEmpty
                         ? appLocalized(projection.slots.isEmpty ? "playkit.accusation.wrong" : "playkit.accusation.statementsWrong", locale: locale)
                         : projection.retryNote)
                        .cyText(.meta).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("playkit.accusation.wrong")
                    PlayKitCloseHintLine(count: projection.closeHint)
                }
                if !projection.suspects.isEmpty {
                    deck
                    bar
                }
            }
        }
        .frame(maxWidth: .infinity)
        // Owner rule 2: the MP confirm / clue popups are native sheets with detents, not a dimmed overlay.
        .cySheet(isPresented: $confirmOpen) {
            if let suspect = suspect { confirmPanel(suspect) }
        }
        .cySheet(isPresented: clueShown) {
            if let openClue, projection.clues.indices.contains(openClue) { cluePanel(projection.clues[openClue]) }
        }
        .onChange(of: projection.suspects.count) { _, count in current = min(current, max(0, count - 1)) }
        // r17 L15: the team's pick only turns the deck to that suspect; the member still confirms SUBMIT_QA.
        .onChange(of: team?.state.teamAccusationPick, initial: true) { _, pick in
            if let pick, let index = projection.suspects.firstIndex(where: { $0.id == pick }) { current = index }
        }
        .cyHapticEvent(.wrongAnswer, trigger: projection.wrongAttempt) { old, next in !old && next }
        .cyHapticEvent(.rewardOrMedal, trigger: projection.showsEnding) { old, next in !old && next }
        .cyDomainScreen(.game)
    }

    private var suspect: PlayKitAccusationProjection.Suspect? {
        projection.suspects.indices.contains(current) ? projection.suspects[current] : nil
    }

    // Board image under pinned notes for the clues this run has earned. No clue, no note.
    private var board: some View {
        ZStack {
            RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(CYColor.bgRaised)
            if let image = projection.boardImage {
                PlayKitArtwork(source: image, approvedHosts: approvedHosts)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                    .accessibilityHidden(true)
            }
            PlayKitCenteredFlow(spacing: CYSpacing.md) {
                ForEach(Array(projection.clues.enumerated()), id: \.element.id) { index, clue in
                    let name = clue.name.isEmpty ? appLocalized("playkit.accusation.clue", locale: locale) : clue.name
                    Button { openClue = index; confirmOpen = false } label: {
                        Text(verbatim: name).cyText(.label).foregroundStyle(CYColor.textPrimary)
                            .padding(.horizontal, CYSpacing.md).padding(.vertical, CYSpacing.sm)
                            .background(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).fill(CYColor.bgElevated))
                            .rotationEffect(.degrees(reduceMotion ? 0 : Self.pinTilt[index % Self.pinTilt.count]))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("playkit.accusation.clueLabel \(name)"))
                    .accessibilityIdentifier("playkit.accusation.clue.\(index)")
                }
            }
            .padding(CYSpacing.lg)
        }
        .frame(minHeight: 140)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(projection.boardAlt.isEmpty ? Text("playkit.accusation.board") : Text(verbatim: projection.boardAlt))
        .accessibilityIdentifier("playkit.accusation.board")
    }

    private var deck: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let suspect {
                card(suspect)
                    .id(suspect.id)
                    // N-KIT-QUESTO (r10): no 3D turn; the next suspect cross-fades (MP playkit-qa accusation deck).
                    .opacity(flipping ? 0 : 1)
                    .onTapGesture(perform: flipNext)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text(verbatim: suspect.identity.isEmpty ? suspect.name : appJoinedPair(suspect.name, suspect.identity, locale: locale)))
                    .accessibilityValue(Text("playkit.accusation.position \(current + 1) \(projection.suspects.count)"))
                    .accessibilityAddTraits(projection.suspects.count > 1 ? .isButton : [])
            }
            if projection.suspects.count > 1 {
                HStack {
                    HStack(spacing: CYSpacing.xs) {
                        ForEach(projection.suspects.indices, id: \.self) { index in
                            Circle().fill(index == current ? CYColor.textPrimary : CYColor.textTertiary).frame(width: 6, height: 6)
                        }
                    }.accessibilityHidden(true)
                    Spacer()
                    Button(action: flipNext) {
                        Image(systemName: "chevron.right").font(.body.weight(.semibold)).foregroundStyle(CYColor.textInverse)
                            .frame(width: 44, height: 44).background(Circle().fill(CYColor.textPrimary))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("playkit.accusation.next"))
                    .accessibilityIdentifier("playkit.accusation.next")
                }
                .padding(.horizontal, CYSpacing.lg).padding(.bottom, CYSpacing.md)
            }
        }
        .background(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).fill(CYColor.bgElevated))
        .overlay(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).strokeBorder(CYColor.borderSubtle))
        .accessibilityIdentifier("playkit.accusation.deck")
    }

    private func card(_ suspect: PlayKitAccusationProjection.Suspect) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            ZStack {
                Rectangle().fill(CYColor.bgRaised)
                if let avatar = suspect.avatar { PlayKitArtwork(source: avatar, approvedHosts: approvedHosts) }
                else { Text(verbatim: suspect.initial).cyText(.display).foregroundStyle(CYColor.textTertiary) }
            }
            .frame(height: 124).frame(maxWidth: .infinity).clipped()
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text(verbatim: suspect.initial).cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary)
                    .frame(width: suspectInitial, height: suspectInitial).background(Circle().fill(CYColor.bgRaised))
                    .overlay(Circle().strokeBorder(CYColor.bgElevated, lineWidth: 3))
                    .padding(.top, -36).accessibilityHidden(true)
                Text(verbatim: suspect.name).cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary)
                if !suspect.identity.isEmpty {
                    Text(verbatim: suspect.identity).cyText(.meta).foregroundStyle(CYColor.textTertiary)
                }
                ForEach(Array(suspect.testimony.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: appQuoted(line, locale: locale)).cyText(.body).foregroundStyle(CYColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CYSpacing.md)
                        .background(CYColor.bgRaised)
                        .overlay(alignment: .leading) { Rectangle().fill(CYNight.lanternHot).frame(width: 3) }
                }
            }
            .padding(.horizontal, CYSpacing.lg).padding(.bottom, CYSpacing.md)
        }
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
    }

    /// The accuse button never reads 指认 —: a missing or unnamed suspect uses the confirm panel's 所选人物 / the chosen person.
    private var accuseName: String {
        let name = suspect?.name ?? ""
        return name.isEmpty ? appLocalized("playkit.accusation.someone", locale: locale) : name
    }

    private var bar: some View {
        HStack(spacing: CYSpacing.md) {
            if let team, team.state.isLeader, projection.suspects.count > 1 {
                CYPillButton("teamSocial.teamVote", style: .secondary) {
                    let options = projection.suspects.map { TeamSocialState.Option(id: $0.id, label: $0.name) }
                    Task { await team.openAccusation(options: options, nodeID: nil) }
                }
                .disabled(team.busy)
                .accessibilityIdentifier("playkit.accusation.teamVote")
            } else if projection.suspects.count > 1 {
                CYPillButton("playkit.accusation.thinkAgain", style: .secondary, action: flipNext)
                    .accessibilityIdentifier("playkit.accusation.thinkAgain")
            }
            CYPillButton(verbatim: appLocalized("playkit.accusation.accuse \(accuseName)", locale: locale)) {
                guard enabled, suspect != nil, !flipping else { return }
                openClue = nil; unavailable = false; confirmOpen = true
            }
            .disabled(!enabled)
            .accessibilityIdentifier("playkit.accusation.accuse")
        }
    }

    private func confirmPanel(_ suspect: PlayKitAccusationProjection.Suspect) -> some View {
        PlayKitAccusationConfirmPanel(suspect: suspect, unavailable: unavailable, initialSize: confirmInitial,
                                      slots: projection.slots, picks: $picks,
                                      confirmEnabled: projection.statementsComplete(picks), onConfirm: {
            guard let accuse else { unavailable = true; return }
            guard projection.statementsComplete(picks) else { return }
            confirmOpen = false
            accuse(suspect.id, projection.slots.isEmpty ? [:] : picks.filter { key, _ in projection.slots.contains { $0.id == key } })
        }, onCancel: { confirmOpen = false })
    }

    private func cluePanel(_ clue: PlayKitAccusationProjection.Clue) -> some View {
        PlayKitCenteredPanel(dismiss: { openClue = nil }) {
            Text("playkit.accusation.clue").cyText(.meta).foregroundStyle(CYColor.textTertiary)
            if let image = clue.image {
                PlayKitArtwork(source: image, approvedHosts: approvedHosts)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                    .frame(maxHeight: 180).accessibilityHidden(true)
            }
            Text(verbatim: clue.name.isEmpty ? appLocalized("playkit.accusation.clue", locale: locale) : clue.name)
                .cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
            if !clue.text.isEmpty {
                Text(verbatim: clue.text).cyText(.body).foregroundStyle(CYColor.textSecondary).multilineTextAlignment(.center)
            }
        } footer: {
            CYButton("playkit.accusation.collapse", variant: .secondary) { openClue = nil }
                .accessibilityIdentifier("playkit.accusation.clueClose")
        }
        .accessibilityIdentifier("playkit.accusation.cluePanel")
    }

    // End screen: illustration, the server verdict word, the author's ending blocks.
    private var ending: some View {
        VStack(spacing: CYSpacing.xl) {
            ZStack {
                if projection.outcome == .solved || projection.outcome == .early {
                    Circle().fill(CYNight.glow(radius: 90)).frame(width: 220, height: 220).accessibilityHidden(true)
                }
                Image(systemName: endingSymbol).font(CYTypography.display).imageScale(.large).scaleEffect(1.6)
                    .foregroundStyle(projection.outcome == .failed ? CYColor.textTertiary : CYColor.textPrimary)
                    .symbolEffect(.pulse, isActive: projection.pending && !reduceMotion)
                    .accessibilityHidden(true)
            }
            .frame(height: 220)
            Text(endingLabel).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                .accessibilityIdentifier("playkit.accusation.verdict")
            ForEach(Array(projection.screen.enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let text):
                    Text(verbatim: text).cyText(.body).foregroundStyle(CYColor.textSecondary).multilineTextAlignment(.center)
                case .image(let url, let alt):
                    PlayKitArtwork(source: url, approvedHosts: approvedHosts)
                        .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                        .accessibilityLabel(alt.isEmpty ? Text("playkit.accusation.endingImage") : Text(verbatim: alt))
                }
            }
            if !projection.pending, let close {
                CYPillButton("playkit.hangman.continue", action: close).accessibilityIdentifier("playkit.accusation.continue")
            }
        }
        .transition(reduceMotion ? .identity : .move(edge: .bottom).combined(with: .opacity))
        .accessibilityIdentifier("playkit.accusation.ending")
    }

    private var endingSymbol: String {
        switch projection.outcome {
        case .solved, .early: return "checkmark.seal"
        case .failed: return "xmark.seal"
        default: return "hourglass"
        }
    }

    private var endingLabel: LocalizedStringKey {
        if projection.pending { return "playkit.accusation.pending" }
        switch projection.outcome {
        case .solved: return "playkit.accusation.solved"
        case .early: return "playkit.accusation.early"
        case .failed: return "playkit.accusation.failed"
        default: return "playkit.accusation.pending"
        }
    }

    /// The current card turns out on its vertical axis and the next turns in. Reduce Motion fades instead.
    private func flipNext() {
        let count = projection.suspects.count
        guard count > 1, !flipping, !confirmOpen else { return }
        let half = reduceMotion ? 0.01 : 0.24
        withAnimation(CYMotion.accelerate(half)) { flipping = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(half))
            current = (current + 1) % count
            withAnimation(CYMotion.settle(half)) { flipping = false }
        }
    }
}

/// The 指认 confirm sheet: its own surface, so its confirm is that sheet's one primary (§5).
@MainActor private struct PlayKitAccusationConfirmPanel: View {
    let suspect: PlayKitAccusationProjection.Suspect
    let unavailable: Bool
    let initialSize: CGFloat
    /// r17 #12: how / why slots; empty = the plain "pick a suspect" accusation.
    let slots: [PlayKitAccusationProjection.StatementSlot]
    @Binding var picks: [String: String]
    let confirmEnabled: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        // Same chrome as `PlayKitCenteredPanel`: the design-system `CYSheet`, half / full detents, grab bar.
        CYSheet(detents: [.half, .full]) {
            VStack(spacing: CYSpacing.md) { panelContent }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CYSpacing.lg)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYButton("playkit.accusation.confirm", action: onConfirm)
                    .disabled(!confirmEnabled)
                    .accessibilityIdentifier("playkit.accusation.confirm")
                CYButton("playkit.accusation.thinkAgain", variant: .secondary, action: onCancel)
                    .accessibilityIdentifier("playkit.accusation.cancel")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("playkit.accusation.confirmPanel")
    }

    @ViewBuilder private var panelContent: some View {
        Text(verbatim: suspect.initial).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
            .frame(width: initialSize, height: initialSize).background(Circle().fill(CYColor.bgRaised)).accessibilityHidden(true)
        let name = suspect.name.isEmpty ? appLocalized("playkit.accusation.someone", locale: locale) : suspect.name
        Text(verbatim: appLocalized("playkit.accusation.confirmTitle \(name)", locale: locale))
            .cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).multilineTextAlignment(.center)
        Text(verbatim: (suspect.identity.isEmpty ? "" : suspect.identity + " · ") + appLocalized("playkit.accusation.final", locale: locale))
            .cyText(.meta).foregroundStyle(CYColor.textTertiary).multilineTextAlignment(.center)
        if unavailable {
            Text("playkit.questo.unavailable").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                .multilineTextAlignment(.center).accessibilityIdentifier("playkit.accusation.unavailable")
        }
        PlayKitStatementPickers(slots: slots, picks: $picks)
    }
}

// MARK: - Shared pieces

/// Body of an MP popup shown as the design-system sheet (G11 `CYSheet`): centred content, half / full detents,
/// grab bar and ✕, the look's surface in theme play, and the popup's buttons pinned at the bottom (`footer`).
@MainActor struct PlayKitCenteredPanel<Content: View, Footer: View>: View {
    let dismiss: () -> Void
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer
    var body: some View {
        CYSheet(detents: [.half, .full]) {
            VStack(spacing: CYSpacing.md, content: content)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CYSpacing.lg)
        } footer: {
            VStack(spacing: CYDS.Space.x2, content: footer)
        }
        .accessibilityElement(children: .contain)
    }
}

/// Rows wrap between items and each row is centred, as the mini-program boards are.
struct PlayKitCenteredFlow: Layout {
    var spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let height = lines.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, lines.count - 1))
        let widest = lines.map(\.width).max() ?? 0
        let width = proposal.width.map { $0.isFinite ? $0 : widest } ?? widest
        return CGSize(width: width, height: height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX + max(0, (bounds.width - row.width) / 2)
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }
    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }
    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let next = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if !row.indices.isEmpty && next > width { rows.append(row); row = Row() }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

// MARK: - r17 #12 statement slots + close hint

/// One menu picker per accusation statement slot (how / why). Native menu style; no slot = nothing drawn.
struct PlayKitStatementPickers: View {
    let slots: [PlayKitAccusationProjection.StatementSlot]
    @Binding var picks: [String: String]
    var body: some View {
        ForEach(slots) { slot in
            Picker(selection: Binding(get: { picks[slot.id] ?? "" }, set: { picks[slot.id] = $0.isEmpty ? nil : $0 })) {
                Text("playkit.accusation.pickStatement").tag("")
                ForEach(slot.options) { option in Text(verbatim: option.label).tag(option.id) }
            } label: {
                Text(verbatim: slot.label)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("playkit.accusation.slot." + slot.id)
        }
    }
}

/// 「很接近了：N 处或更少错误」. Count only; nil draws nothing.
struct PlayKitCloseHintLine: View {
    let count: Int?
    var body: some View {
        if let count {
            Text("playkit.closeHint \(count)").font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("playkit.closeHint")
        }
    }
}
