import SwiftUI

// Template 1 · Answer (qa, predict, estimate, pricepair, diyname, note, profile).
// Apple reference: Settings / Health "Add Data" form — the question, one input, one prominent action.
// typein is drawn by `NativeGameTimedKit` (it runs against a clock).
extension PlayKitScreen {

    // MARK: qa

    /// MP `playkit-qa` order: title (header) → question picture → 看不清？查看资料图 → audio → lead → answer block
    /// (field / letter pool / options / shot lead) → feedback (result section) → revealed answer.
    @ViewBuilder var nativeQA: some View {
        let mode = (raw["mode"].text ?? "TYPE").uppercased()
        // G5: MP `referenceUrlOf` — seg.referenceImage → seg.remoteFallbackImage → playKit.remoteFallbackImage.
        let reference = PlayKitReferenceImage.source(in: raw, playKit: model.state?.playKit ?? .null)
        let questionImage = raw["imageUrl"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !questionImage.isEmpty || raw["audioUrl"].text?.isEmpty == false || reference != nil {
            Section {
                if !questionImage.isEmpty { artwork(questionImage) }
                if let reference {
                    PlayKitReferenceButton(source: reference, alt: PlayKitReferenceImage.alt(in: raw),
                        approvedHosts: approvedArtworkHosts, nodeID: model.state?.nodeID, kit: kind.rawValue,
                        title: "playkit.reference.openUnclear")
                } else if !questionImage.isEmpty {
                    // MP `qa__ref` wx:elif imageUrl: 现场被围挡/找不到？查看实景参考图继续 opens the question picture full screen.
                    PlayKitReferenceButton(source: questionImage, alt: raw["imageAlt"].text,
                        approvedHosts: approvedArtworkHosts, nodeID: model.state?.nodeID, kit: kind.rawValue,
                        title: "playkit.reference.remoteFallback")
                        .accessibilityLabel(Text("playkit.reference.remoteFallbackA11y"))
                }
                PlatformAudioHost(rawURL: raw["audioUrl"].text, scope: mediaScope, makeModel: makeAudio)
            }
        }
        if mode != "SHOT", let lead = nativeQALead {
            Section {
                Text(verbatim: lead).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playkit.qa.lead")
            }
        }
        if mode == "SHOT" {
            Section {
                if let shotLead = nativeQAShotLead {
                    Text(verbatim: shotLead)
                        .font(shotLead == projection.title ? .title2.bold() : .body)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("playkit.qa.shotLead")
                }
                if let note = raw["shotNote"].text, !note.isEmpty {
                    Text(verbatim: note).font(.footnote).foregroundStyle(.secondary)
                }
                photoInput { url in nativePrepare("SUBMIT_QA", ["imageUrl": .string(url)]) }
            }
        } else if mode == "PICK" {
            let multi = raw["multi"].bool == true
            Group {
            if let pictures = PlayKitImageOption.read(raw) {
                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                        ForEach(pictures) { option in nativePictureOption(option, multi: multi) }
                    }
                    .accessibilityIdentifier("playkit.qa.pictures")
                    // G8: no 可多选 footer — MP marks a multi question only with the 多选 tag after the title.
                }
            } else if !multi, let table = NativeQAEvidenceTable.Spec(table: raw["table"], options: projection.options) {
                // MP ②0 证据表 (`qa.table`): rules, then the record table; tap a row to strike it, the dot picks it.
                NativeQAEvidenceTable(spec: table, rules: raw["rules"], lastRule: raw["lastRule"].integer ?? 0,
                    selection: $selected, enabled: enabled,
                    finished: projection.complete || raw["passed"].bool == true,
                    passed: raw["passed"].bool == true,
                    wrongID: nativeQAWrongID, tags: { nativeQATags($0) },
                    strikeKey: "\(model.state?.sessionID ?? 0)|\(model.state?.nodeID ?? 0)",
                    onDirty: { dirty = true })
            } else {
                Section {
                    VStack(spacing: 10) {
                        ForEach(Array(projection.options.enumerated()), id: \.element.id) { index, option in
                            let marker = PlayKitImageOption.letter(at: index)
                            nativeChoiceRow(id: option.id, label: PlayKitImageOption.stripDuplicateKey(option.label, key: marker),
                                            marker: marker, multi: multi, tags: nativeQATags(option.id))
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowSeparator(.hidden)
                }
            }
            }
            // G8: MP F04 — after a judged wrong single pick nothing stays picked (the wrong one stays red) and
            // 确认选择 waits for a new pick; the server-rejected option is no longer selectable.
            // The pick haptic is `nativeChoiceRow`'s own (one per tap, none when a wrong pick is cleared).
            .onChange(of: raw["attempts"].integer ?? 0) { old, next in
                if !multi, next > old, raw["passed"].bool != true { selected = [] }
            }
        } else if raw["letterPool"] != .null {
            Section {
                PlayKitQuestionLetterPoolView(segment: raw, revision: runtimeIdentity, enabled: enabled, submitBlocked: cooldownBlocksSubmit,
                    onDirty: { dirty = true }, requestReview: nativePrepare)
                    .id(childReset)
            }
        } else {
            Section {
                TextField("playkit.qa.placeholder", text: textBinding())
                    .keyboardType(.default)
                    .submitLabel(.done)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(!enabled)
                    .onSubmit { nativeQATypedSubmit() }
                    .accessibilityLabel(Text("playkit.qa.answer"))
                    .accessibilityIdentifier("playkit.qa.field")
                // G8: MP playkit-qa has no 怎么填 entry (that is hangman's); the typed answer is just the field.
            }
        }
    }

    /// MP `lead` (前置步骤): drawn above the answer block, never in shot mode (the shot lead is that line).
    var nativeQALead: String? {
        guard let lead = raw["lead"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !lead.isEmpty else { return nil }
        return lead
    }

    /// MP `shotLead = seg.lead || seg.title`: the one big line of a photo question.
    var nativeQAShotLead: String? {
        if let lead = nativeQALead { return lead }
        return projection.title.isEmpty ? nil : projection.title
    }

    /// MP: in shot mode the title is not printed twice when the shot lead falls back to it.
    var nativeQAHidesHeaderTitle: Bool {
        kind == .qa && (raw["mode"].text ?? "").uppercased() == "SHOT" && nativeQAShotLead == projection.title
    }

    /// MP option tags after the question is finished (`playkit-qa/index.js:182-193`, wxml `:72-73`, `:91-92`):
    /// 你的选择 (`lastOptionId(s)`) and 正确答案 (server-revealed `answerId(s)`, none while judging is off), each on
    /// its own, so a right pick carries both. Empty before the question is finished.
    func nativeQATags(_ id: String) -> [LocalizedStringKey] {
        guard projection.complete, !id.isEmpty else { return [] }
        var tags: [LocalizedStringKey] = []
        let chosen = (raw["lastOptionIds"].array ?? []).compactMap(\.text) + [raw["lastOptionId"].text ?? ""]
        if chosen.contains(id) { tags.append("playkit.qa.tag.chosen") }
        let revealed = raw["judge"].bool != false
        let answers = (raw["answerIds"].array ?? []).compactMap(\.text) + [raw["answerId"].text ?? ""]
        if revealed, answers.contains(id) { tags.append("playkit.qa.tag.answer") }
        return tags
    }

    var nativeQAWrongID: String? {
        projection.options.first { nativeQAWrong($0.id) }?.id
    }

    /// MP `is-wrong` while open: after a judged wrong pick, `lastOptionId` (single) / `lastOptionIds` (multi) stay red.
    func nativeQAWrong(_ id: String) -> Bool {
        // G5: 重新选择 (or a fresh tick) clears the red marks of a wrong multi pick.
        if qaMultiPick, !qaMultiAwaitingReselect { return false }
        guard !projection.complete, raw["judge"].bool != false, raw["passed"].bool != true,
              (raw["attempts"].integer ?? 0) > 0, !id.isEmpty else { return false }
        let last = (raw["lastOptionIds"].array ?? []).compactMap(\.text) + [raw["lastOptionId"].text ?? ""]
        return last.contains(id)
    }

    var nativeQASubmit: NativeGameSubmit? {
        guard !projection.complete else { return nil }
        let mode = (raw["mode"].text ?? "TYPE").uppercased()
        if mode == "SHOT" || (mode != "PICK" && raw["letterPool"] != .null) { return nil }
        if mode == "PICK" {
            let multi = raw["multi"].bool == true
            if qaMultiAwaitingReselect {
                // MP: a wrong multi pick that is not exhausted offers 重新选择; it clears the wrong state, no resubmit.
                return NativeGameSubmit(title: cooldownTitle ?? Text("playkit.qa.reselect"), enabled: enabled && !cooldownBlocksSubmit,
                                        identifier: "playkit.qa.reselect", action: { qaMultiDismiss() },
                                        accessibilityLabel: cooldownAccessibilityLabel)
            }
            let payload: [String: PlayWireValue] = multi
                ? ["optionIds": .array(selected.sorted().map(PlayWireValue.string))]
                : ["optionId": .string(selected.first ?? "")]
            // MP `ctaLabel`: single pick (or an unjudged pick) confirms with 确认选择; a judged multi pick submits.
            let confirm = !multi || raw["judge"].bool == false
            return nativeSubmit("SUBMIT_QA", payload, valid: !selected.isEmpty,
                                title: Text(confirm ? "playkit.branch.confirmPick" : "playkit.review"))
        }
        // MP: after a wrong typed answer the button reads 再试一次.
        let retry = (raw["attempts"].integer ?? 0) > 0 && raw["passed"].bool != true
        return nativeSubmit("SUBMIT_QA", ["input": .string(text)],
                            valid: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                            title: Text(retry ? "playkit.qa.tryAgain" : "playkit.review"))
    }

    /// Return on the keyboard opens the same review as the Submit button.
    func nativeQATypedSubmit() {
        guard enabled, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        nativePrepare("SUBMIT_QA", ["input": .string(text)])
    }

    /// Tactile standalone option card for QA & Predict (`11-game-qa` & `11b-game-qa-result`).
    func nativeChoiceRow(id: String, label: String, marker: String? = nil, multi: Bool = false,
                         tags: [LocalizedStringKey] = []) -> some View {
        let on = selected.contains(id)
        let wrong = nativeQAWrong(id)
        let isAnswer = projection.complete && !id.isEmpty && raw["judge"].bool != false
            && ((raw["answerIds"].array ?? []).compactMap(\.text) + [raw["answerId"].text ?? ""]).contains(id)
        let isChosen = projection.complete && !id.isEmpty
            && ((raw["lastOptionIds"].array ?? []).compactMap(\.text) + [raw["lastOptionId"].text ?? ""]).contains(id)
        return NativeQAChoiceCard(
            id: id,
            label: label,
            marker: marker,
            selected: on,
            wrong: wrong && !on,
            isAnswer: isAnswer,
            isChosen: isChosen,
            enabled: enabled && (multi || !wrong)
        ) {
            CYHaptics.selection.play()
            nativeToggle(id, multi: multi)
        }
    }

    /// UG-02 picture option as a system button; the selected one is prominent.
    @ViewBuilder func nativePictureOption(_ option: PlayKitImageOption, multi: Bool) -> some View {
        let on = selected.contains(option.id)
        let tags = nativeQATags(option.id)
        // G8: MP `qa__pic.is-wrong` — the picture just judged wrong keeps a red ring and red caption while open.
        let wrong = nativeQAWrong(option.id) && !on
        let button = Button { nativeToggle(option.id, multi: multi) } label: {
            VStack(spacing: 6) {
                PlayKitArtwork(source: option.image, approvedHosts: approvedArtworkHosts, alt: option.spokenDescription)
                    .frame(maxWidth: .infinity)
                    .overlay {
                        if wrong {
                            RoundedRectangle(cornerRadius: CYRadius.card).strokeBorder(CYColor.dangerText, lineWidth: 3)
                        }
                    }
                let caption = Label {
                    Text(verbatim: option.key + " " + option.label).lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                } icon: {
                    Image(systemName: on ? "checkmark.circle.fill" : wrong ? "xmark.circle.fill" : "circle")
                }
                .font(.subheadline)
                if wrong { caption.foregroundStyle(CYColor.dangerText) } else { caption }
                nativePictureTags(tags)
            }
            .frame(maxWidth: .infinity)
        }
        .disabled(!enabled || (wrong && !multi))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("playkit.qa.pictureOption \(option.key) \(option.spokenDescription)"))
        .accessibilityValue(wrong && tags.isEmpty ? Text("playkit.qa.tag.chosen") : nativeTagsSpoken(tags))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("playkit.qa.picture." + option.id)
        // G11: a selectable answer card (design-system `NativeGameChoiceCardStyle`), not a system button.
        button.buttonStyle(NativeGameChoiceCardStyle(selected: on))
    }

    /// MP `qa__pic-tag` under a finished picture card: 你的选择 / 正确答案 as small footnote words.
    @ViewBuilder func nativePictureTags(_ tags: [LocalizedStringKey]) -> some View {
        if !tags.isEmpty {
            HStack(spacing: 6) {
                ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in
                    Text(tag).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("playkit.qa.picture.tags")
        }
    }

    /// The tags spoken as the card's value (the card hides its children from VoiceOver).
    func nativeTagsSpoken(_ tags: [LocalizedStringKey]) -> Text {
        var spoken = Text(verbatim: "")
        for (index, tag) in tags.enumerated() {
            spoken = index == 0 ? Text(tag) : spoken + Text(verbatim: ", ") + Text(tag)
        }
        return spoken
    }

    // MARK: predict

    // MP `playkit-predict`: question → option cards (seal character 选 on the committed one) → reveal
    // (wait / won / lost / void) → hint (截止 / 揭晓 time, or 今天这一轮已经截止) → bottom button
    // 就选这个, then 已经选了, spoken 选定这一个 either way · 不选，继续. 继续故事 stays outside this button.
    @ViewBuilder var nativePredict: some View {
        let mine = raw["myOptionKey"].text ?? ""
        let skipped = raw["skipped"].bool == true
        Section {
            ForEach(projection.options) { option in
                if mine.isEmpty && !skipped && raw["closed"].bool != true {
                    nativeChoiceRow(id: option.id, label: option.label, marker: option.id)
                } else {
                    LabeledContent {
                        if option.id == mine {
                            // MP `pd__seal-ch` is the character 选, and the seal is not spoken (`aria-hidden`).
                            Label {
                                Text("playkit.predict.seal")
                            } icon: {
                                Image(systemName: "seal.fill")
                            }
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        }
                    } label: {
                        Text(verbatim: option.label)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(option.id == mine ? .isSelected : [])
                }
            }
        } header: {
            // G8: MP `pd__q` prints the question once; the shell title already is the question (`title ?? question`),
            // so it only repeats here when the segment also carries a separate title.
            if raw["title"].text?.isEmpty == false,
               let question = raw["question"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !question.isEmpty {
                Text(verbatim: question)
            }
        }
        if let reveal = nativePredictReveal(mine: mine) {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(reveal.head).font(.headline)
                    reveal.body.font(.body).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("playkit.predict.reveal")
            }
        }
        // MP `pd__hint` shows whenever there is no reveal block (a pending round with no shop answering has none).
        if !skipped, nativePredictReveal(mine: mine) == nil {
            if raw["closed"].bool == true && mine.isEmpty {
                Section { Text("playkit.predict.closedToday").foregroundStyle(.secondary) }
            } else if !mine.isEmpty, !nativePredictWaitLines.isEmpty {
                Section {
                    ForEach(Array(nativePredictWaitLines.enumerated()), id: \.offset) { _, line in
                        line.foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    /// MP `revealOf`: three different states, never one 「暂无结果」 line.
    func nativePredictReveal(mine: String) -> (head: LocalizedStringKey, body: Text)? {
        guard let status = raw["settleStatus"].integer else { return nil }
        let shopAnswers = raw["shopAnswers"].bool != false
        func label(_ key: String) -> String { projection.options.first { $0.id == key }?.label ?? key }
        switch status {
        case 2:
            return ("playkit.predict.voidHead", Text(shopAnswers ? LocalizedStringKey("playkit.predict.voidLate") : LocalizedStringKey("playkit.predict.voidNoAnswer")))
        case 1:
            let answer = label(raw["settledOption"].text ?? "")
            if raw["won"].bool == true { return ("playkit.predict.won", Text("playkit.predict.wonLine \(answer)")) }
            return ("playkit.predict.lost", Text("playkit.predict.lostLine \(answer) \(label(mine))"))
        default:
            guard shopAnswers else { return nil }
            return ("playkit.predict.wait", Text("playkit.predict.waitLine"))
        }
    }

    /// MP `waitLabelOf`: 今天 HH:00 截止 and/or 第 N 天 HH:00 由商家给出答案; nothing when the numbers are not real.
    var nativePredictWaitLines: [Text] {
        func hour(_ value: PlayWireValue) -> String? {
            guard let h = value.integer, (0...23).contains(h) else { return nil }
            return String(format: "%02d:00", h)
        }
        let close = hour(raw["closeAtHour"])
        if raw["shopAnswers"].bool == false { return close.map { [Text("playkit.predict.closeOnly \($0)")] } ?? [] }
        var reveal: Text?
        if let time = hour(raw["revealHour"]), let days = raw["revealDays"].integer, (0...30).contains(days) {
            switch days {
            case 0: reveal = Text("playkit.predict.revealToday \(time)")
            case 1: reveal = Text("playkit.predict.revealTomorrow \(time)")
            case 2: reveal = Text("playkit.predict.revealDayAfter \(time)")
            default: reveal = Text("playkit.predict.revealDay \(days) \(time)")
            }
        }
        // MP `waitLabelOf`: one sentence, 今天 HH:00 截止，<reveal>。
        if let close, let reveal { return [Text("playkit.predict.closeLead \(close)") + reveal] }
        if let reveal { return [reveal] }
        if let close { return [Text("playkit.predict.closeThenShop \(close)")] }
        return []
    }

    /// A committed pick keeps this button. 继续故事 is the stage outside the kit (`de13d8e3` `playkit-predict/index.wxml`).
    var nativePredictHoldsItsButton: Bool {
        kind == .predict && !(raw["myOptionKey"].text ?? "").isEmpty
    }

    /// MP `g-btn`: visible 就选这个, then 已经选了. `aria-label` stays 选定这一个 and does not follow the visible words.
    /// A closed round with no pick keeps 不选，继续. After 不选，继续 the kit button is gone.
    var nativePredictSubmit: NativeGameSubmit? {
        let spoken = Text(verbatim: Locale.current.pick("选定这一个", "Select this one"))
        if nativePredictHoldsItsButton {
            return NativeGameSubmit(title: Text(verbatim: Locale.current.pick("已经选了", "Already picked")),
                                    enabled: false, identifier: "playkit.predict.committed", action: {},
                                    accessibilityLabel: spoken)
        }
        if raw["skipped"].bool == true { return nil }
        if raw["closed"].bool == true {
            return nativeSubmit("SKIP_CLOSED_PREDICT", [:], valid: true, title: Text("playkit.predict.skip"),
                                identifier: "playkit.predict.skip")
        }
        return NativeGameSubmit(title: cooldownTitle ?? Text(verbatim: Locale.current.pick("就选这个", "Pick this one")),
                                enabled: enabled && !selected.isEmpty && !cooldownBlocksSubmit,
                                busy: model.phase == "submitting", identifier: "playkit.submit.predict",
                                action: { nativePrepare("SUBMIT_PREDICT", ["optionKey": .string(selected.first ?? "")]) },
                                accessibilityLabel: cooldownAccessibilityLabel ?? spoken)
    }

    // MARK: estimate

    // MP `playkit-estimate`: question (shell title) → reel → result (猜中了 / 差一点 / 差得有点远 · 你猜 · 实际 · 差 ·
    // author reveal) → 就这个数 (hidden once locked). The MP shows no range line; the bounds stay in the wheel.
    @ViewBuilder var nativeEstimate: some View {
        // The completed projection does not return the player's guess; no picker is shown as if it were.
        if !projection.complete {
            if let wheel = PlayKitEstimateWheel(segment: raw) {
                let unit = raw["unit"].text ?? ""
                let index = nativeEstimateIndex(wheel)
                Section {
                    Picker("playkit.estimate.value", selection: nativeEstimateBinding(wheel)) {
                        ForEach(wheel.ticks.indices, id: \.self) { tick in
                            Text(verbatim: PlayGameNumber.text(wheel.ticks[tick], unit: unit)).tag(tick)
                        }
                    }
                    .pickerStyle(.wheel)
                    .disabled(!enabled)
                    .accessibilityIdentifier("playkit.estimate.wheel")
                    // Fine nudge, one tick at a time (the wheel stays the main input).
                    Stepper(value: nativeEstimateBinding(wheel), in: 0...max(0, wheel.ticks.count - 1)) {
                        Text(verbatim: wheel.ticks.indices.contains(index) ? PlayGameNumber.text(wheel.ticks[index], unit: unit) : "—")
                            .monospacedDigit()
                    }
                    .disabled(!enabled)
                    .accessibilityIdentifier("nativeGames.estimate.stepper")
                }
                .cyHaptic(.selection, trigger: nativeIndex)
            } else {
                Section {
                    Text("mp.common.loadFailed")
                    Button("mp.common.reload", action: nativeReload)
                        .accessibilityIdentifier("playkit.estimate.loadFailed.reload")
                }
            }
        }
        // MP `retryLine` (2026-11-24, guess again): not closed yet, a miss came back ⇒ one red line, reel and 就这个数 stay.
        if model.isCurrent, !projection.complete, (raw["attempts"].integer ?? 0) > 0,
           let tier = raw["tier"].text, tier == "CLOSE" || tier == "MISS" {
            Section {
                Label(LocalizedStringKey(tier == "CLOSE" ? "playkit.estimate.result.close" : "playkit.estimate.result.miss"),
                      systemImage: "xmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(CYColor.dangerText)
                    .accessibilityIdentifier("playkit.estimate.retry")
            }
            .cyHaptic(.error, trigger: raw["attempts"].integer ?? 0, where: CYHapticTransition.increased)
            // VoiceOver hears the miss line (estimate has no shell wrong-reply line and no verdict yet).
            .onAppear { nativeAnnounceEstimateMiss(tier) }
            .onChange(of: raw["attempts"].integer ?? 0) { old, next in if next > old { nativeAnnounceEstimateMiss(tier) } }
        }
        // Read only the current accepted node projection, with no cached tier.
        if model.isCurrent, !["stale", "disabled"].contains(model.phase), let resultKey = projection.estimateResultKey {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    // Page standard: 猜中了 in the stage ink; red only for 差一点 / 差得有点远.
                    Text(LocalizedStringKey(resultKey)).font(.headline)
                        .foregroundStyle(resultKey == "playkit.estimate.result.hit" ? Color.primary : CYColor.dangerText)
                        .accessibilityIdentifier("playkit.estimate.result")
                    if let detail = nativeEstimateDetail {
                        detail.font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    }
                    if let reveal = projection.estimateReadback?.reveal {
                        Text(verbatim: reveal).font(.body)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    func nativeAnnounceEstimateMiss(_ tier: String) {
        let key: String.LocalizationValue = tier == "CLOSE" ? "playkit.estimate.result.close" : "playkit.estimate.result.miss"
        AccessibilityNotification.Announcement(appLocalized(key, locale: .current)).post()
    }

    /// MP `resultLine` detail: 正好 {answer} on an exact hit, else 你猜 {guess} · 实际 {answer} · 差 {diff}.
    var nativeEstimateDetail: Text? {
        guard let readback = projection.estimateReadback, let guess = readback.guess, let answer = readback.answer,
              guess.isFinite, answer.isFinite else { return nil }
        let unit = raw["unit"].text
        let answerText = PlayGameNumber.text(answer, unit: unit)
        if readback.exact { return Text("playkit.estimate.detail.exact \(answerText)") }
        let guessText = PlayGameNumber.text(guess, unit: unit)
        guard let difference = readback.difference, difference > 0 else {
            return Text("playkit.estimate.detail.pair \(guessText) \(answerText)")
        }
        return Text("playkit.estimate.detail.diff \(guessText) \(answerText) \(PlayGameNumber.text(difference, unit: unit))")
    }

    func nativeEstimateIndex(_ wheel: PlayKitEstimateWheel) -> Int {
        let index = nativeIndex ?? wheel.initialIndex
        return min(max(0, index), max(0, wheel.ticks.count - 1))
    }

    func nativeEstimateBinding(_ wheel: PlayKitEstimateWheel) -> Binding<Int> {
        Binding(get: { nativeEstimateIndex(wheel) }, set: { next in
            guard enabled, next != nativeEstimateIndex(wheel) else { return }
            nativeIndex = next; dirty = true
        })
    }

    var nativeEstimateSubmit: NativeGameSubmit? {
        // MP: 就这个数 is hidden once the server tier is back (locked); a server reopen brings it back.
        guard !projection.complete, projection.estimateResultKey == nil, let wheel = PlayKitEstimateWheel(segment: raw) else { return nil }
        let value = wheel.value(at: nativeEstimateIndex(wheel))
        return nativeSubmit("SUBMIT_ESTIMATE", ["value": .number(value ?? 0)], valid: value != nil,
                            title: Text("playkit.estimate.submit"), identifier: "playkit.submit.estimate")
    }

    // MARK: pricepair

    /// MP `playkit-pricepair`: title (shell) → two-column posters (picture, judged mark 就是它 / 不是 / 正确答案 on it, name
    /// under it, note only once revealed) → 确认选择 on the bottom bar until the round is revealed.
    @ViewBuilder var nativePricePair: some View {
        // Recomputed from the current accepted state; never from a local pick or a cached receipt.
        let result = model.isCurrent && !["stale", "disabled"].contains(model.phase) ? PlayKitPricePairResult(segment: raw) : nil
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                ForEach(projection.options) { option in nativePriceOption(option, result: result) }
            }
        }
        .onChange(of: result?.lastPickID) { _, _ in
            if result?.passed == false { selected = [] }
        }
        .cyHaptic(.selection, trigger: selected)
    }

    /// MP `name || '图 ' + (i + 1)`: the item id is never shown as a name.
    func nativePriceName(_ option: PlayKitOption) -> Text {
        let name = option.raw["name"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let index = (projection.options.firstIndex { $0.id == option.id } ?? 0) + 1
        return name.isEmpty ? Text("playkit.pricePair.fallbackName \(index)") : Text(verbatim: name)
    }

    /// Page standard (games lead 12-24): the posters are grey, not the mini-program's rotating colours.
    func nativePriceTint(_ option: PlayKitOption) -> (fill: Color, ink: Color) {
        (CYDS.Tone.raised, CYDS.Tone.text2)
    }

    @ViewBuilder func nativePriceOption(_ option: PlayKitOption, result: PlayKitPricePairResult?) -> some View {
        let on = selected.contains(option.id)
        let tint = nativePriceTint(option)
        let revealed = result?.finished == true
        let mark: (key: LocalizedStringKey, right: Bool)? = {
            guard let result else { return nil }
            if result.lastPickID == option.id { return (result.passed ? "playkit.pricePair.lastCorrect" : "playkit.pricePair.lastIncorrect", result.passed) }
            if result.finished, result.answerID == option.id { return ("playkit.pricePair.revealedAnswer", true) }
            return nil
        }()
        let button = Button { nativeToggle(option.id, multi: false) } label: {
            VStack(alignment: .leading, spacing: 6) {
                // MP `pp__ph`: a picture placeholder until the merchant uploads one, so the mark never sits on nothing.
                Group {
                    if let image = option.raw["imageUrl"].text, !image.isEmpty {
                        artwork(image)
                    } else {
                        Image(systemName: "photo")
                            .font(.title2)
                            .foregroundStyle(tint.ink)
                            .frame(maxWidth: .infinity, minHeight: 96)
                            .accessibilityHidden(true)
                    }
                }
                    // G8: MP `pp__tile` — the poster colour rotates through the fixed prototype order (not merchant-set).
                    .background(tint.fill, in: .rect(cornerRadius: CYRadius.card))
                    .overlay {
                        // MP `is-right` / `is-wrong` / `is-on`: an inset ring in success / danger / ink.
                        if let ring = mark.map({ $0.right ? CYColor.successText : CYColor.dangerText }) ?? (on ? Color.primary : nil) {
                            RoundedRectangle(cornerRadius: CYRadius.card).strokeBorder(ring, lineWidth: 3)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if let mark {
                            Label(mark.key, systemImage: mark.right ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .cyGlass(in: Capsule())
                                .foregroundStyle(mark.right ? CYColor.successText : CYColor.dangerText)
                                .padding(6)
                                .accessibilityIdentifier(mark.right && result?.lastPickID != option.id
                                    ? "playkit.pricePair.answer." + option.id : "playkit.pricePair.lastPick." + option.id)
                        }
                    }
                nativePriceName(option).font(.headline)
                if revealed, let note = option.raw["note"].text, !note.isEmpty { Text(verbatim: note).font(.footnote) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .disabled(!enabled || revealed || mark?.right == false)
        .accessibilityLabel(nativePriceName(option))
        .accessibilityValue(mark.map { Text($0.key) } ?? Text(on ? "playkit.pricePair.currentChoice" : "playkit.select"))
        .accessibilityAddTraits(on ? .isSelected : [])
        button.buttonStyle(NativeGameChoiceCardStyle(selected: on))
    }

    // MARK: diyname

    @ViewBuilder var nativeDiyName: some View {
        let maxLength = max(1, raw["maxLength"].integer ?? 16)
        Section {
            // MP `dn__shot`: the photo, or a camera placeholder until one exists.
            if let photo = raw["photoUrl"].text, !photo.isEmpty {
                artwork(photo).frame(maxWidth: 120, alignment: .leading)
                    .accessibilityLabel(Text("playkitLegacy.name.photo"))
            } else {
                Image(systemName: "camera")
                    .font(.title)
                    .foregroundStyle(.secondary)
                    .frame(width: 120, height: 90)
                    .background(.fill.tertiary, in: .rect(cornerRadius: CYRadius.card))
                    .accessibilityHidden(true)
            }
            TextField("playkitLegacy.name.placeholder", text: textBinding(limit: maxLength))
                .submitLabel(.done)
                .disabled(!enabled)
                .onSubmit {
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if enabled, !trimmed.isEmpty { nativePrepare("SUBMIT_DIY_NAME", ["name": .string(trimmed)]) }
                }
                .accessibilityIdentifier("playkit.diyName.field")
        }
        let suggestions = (raw["suggestions"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        if !suggestions.isEmpty {
            Section {
                ForEach(Array(suggestions.enumerated()), id: \.offset) { _, suggestion in
                    Button { text = PlayKitInputContract.limitText(suggestion, toUTF16: maxLength); dirty = true } label: {
                        // MP `dn__chip`: each suggestion reads 「name」.
                        Label { Text("g6a11y.quoted \(suggestion)") } icon: { Image(systemName: text == suggestion ? "checkmark" : "text.cursor") }
                    }
                    .disabled(!enabled)
                    .accessibilityLabel(Text("playkit.diy.useSuggestion \(suggestion)"))
                    .accessibilityAddTraits(text == suggestion ? .isSelected : [])
                }
            } header: {
                Text("playkitLegacy.name.suggestions")
            }
        }
    }

    // MARK: note

    /// MP `playkit-note` body under the shell header (kicker title, default 留一句 · prompt): 前面的人写过 (text · MM-dd HH:mm)
    /// → field (写在下面) → n/max count → preset lines (hidden once done) → 这句已经留在这儿了 → 留下这句 / 已留下 on the bottom bar.
    @ViewBuilder var nativeNote: some View {
        let limit = PlayKitShortMessageLimit.resolve(raw["maxLength"])
        let done = raw["done"].bool == true
        let previous = (raw["previous"].array ?? []).filter { !($0["text"].text ?? "").isEmpty }
        if !previous.isEmpty {
            Section {
                ForEach(Array(previous.enumerated()), id: \.offset) { _, note in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: note["text"].text ?? "")
                        if let at = note["at"].double, at.isFinite {
                            Text(Date(timeIntervalSince1970: at / 1000), format: .dateTime.month(.twoDigits).day(.twoDigits).hour().minute())
                                .font(.footnote).foregroundStyle(.secondary)
                        } else if let at = note["at"].text, !at.isEmpty {
                            Text(verbatim: at).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("playkit.note.previousLabel")
            }
        }
        let presets = (raw["presets"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
        Section {
            TextField("playkit.note.placeholder", text: textBinding(limit: limit), axis: .vertical)
                .lineLimit(3...8)
                .disabled(!enabled || done)
                .accessibilityLabel(raw["prompt"].text.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) } ?? Text("playkit.note.fieldLabel"))
                .accessibilityIdentifier("playkit.note.field")
        } footer: {
            Text(verbatim: "\(text.count)/\(limit)").monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityLabel(Text("playkit.note.count \(text.count) \(limit)"))
        }
        if !done, !presets.isEmpty {
            Section {
                ForEach(Array(presets.enumerated()), id: \.offset) { _, preset in
                    Button { text = PlayKitInputContract.limitText(preset, toUTF16: limit); dirty = true } label: {
                        Label { Text(verbatim: preset).foregroundStyle(.primary) } icon: {
                            Image(systemName: text == preset ? "checkmark" : "text.bubble")
                        }
                    }
                    .disabled(!enabled)
                    .accessibilityLabel(Text("playkit.note.usePreset \(preset)"))
                    .accessibilityAddTraits(text == preset ? .isSelected : [])
                }
            }
            .accessibilityIdentifier("nativeGames.note.presets")
        }
        if done {
            Section {
                Label("playkit.note.doneLine", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(CYColor.successText)
                    .accessibilityIdentifier("playkit.note.done")
            }
        }
    }

    // MARK: profile

    var nativeProfileQuestions: [PlayWireValue] {
        (raw["questions"].array ?? []).filter { ($0["key"].text ?? "").isEmpty == false }
    }

    /// Mini-program 出生登记: the register card, then one question at a time, the avatar last, one write.
    @ViewBuilder var nativeProfile: some View {
        let questions = nativeProfileQuestions
        let avatarEnabled = raw["avatar"]["enabled"].bool == true
        let total = questions.count + (avatarEnabled ? 1 : 0)
        let step = min(profileStep, max(0, total - 1))
        let done = projection.complete
        Section {
            ForEach(Array(questions.enumerated()), id: \.offset) { _, question in
                let key = question["key"].text ?? ""
                let value = answers[key] ?? ""
                let shown = PlayKitOption.read(question["options"], idKey: "key").first { $0.id == value }?.label ?? value
                // MP `pf__row-answer`: an unanswered row stays blank until it is written in (no placeholder dash).
                LabeledContent {
                    Text(verbatim: shown)
                } label: {
                    Text(verbatim: question["label"].text ?? key)
                }
            }
        } header: {
            if projection.title.isEmpty { Text("playkit.profile.formTitle") } else { Text(verbatim: projection.title) }
        }
        .accessibilityIdentifier("playkit.profile.summary")
        .cyHaptic(.selection, trigger: profileStep)
        // MP `pf__progress`: 上一题 sits between the register card and the question (step / total is the shell HUD).
        if !done, step > 0 {
            Section {
                Button { profileStep = step - 1 } label: { Label("playkit.profile.previous", systemImage: "chevron.backward") }
                    .buttonStyle(.cy(.text))
                    .disabled(!enabled)
                    .accessibilityIdentifier("playkit.profile.previous")
            }
        }
        if !done, questions.indices.contains(step) { nativeProfileQuestion(questions[step]) }
        if avatarEnabled && ((!done && step == questions.count) || (done && !avatarURL.isEmpty)) {
            Section {
                if !avatarURL.isEmpty { artwork(avatarURL).frame(maxWidth: 160) }
                if !done { photoInput { url in avatarURL = url; dirty = true } }
            } header: {
                // G8: MP `pf__ava-t` — 换一张 once a photo is in, else 放一张照片 / 放张照片（可选）(the * marks required).
                // The locked record keeps the photo without inviting a change.
                if avatarURL.isEmpty {
                    Text(LocalizedStringKey(raw["avatar"]["required"].bool == true ? "playkit.profile.avatarRequired" : "playkit.profile.avatarOptional"))
                } else if !done {
                    Text("playkit.profile.avatarChange")
                }
            }
            .accessibilityIdentifier("playkit.profile.avatar")
        }
        if done {
            Section {
                Label("playkit.profile.seal", systemImage: "checkmark.seal.fill")
                    .accessibilityLabel(Text("playkit.profile.sealLabel"))
                    .accessibilityIdentifier("playkit.profile.seal")
            }
        }
    }

    @ViewBuilder func nativeProfileQuestion(_ question: PlayWireValue) -> some View {
        let key = question["key"].text ?? ""
        let limit = nativeProfileLimit(question)
        Section {
            if question["kind"].text == "pick" {
                Picker(selection: Binding(get: { answers[key] ?? "" }, set: { answers[key] = $0; dirty = true })) {
                    ForEach(PlayKitOption.read(question["options"], idKey: "key")) { option in
                        Text(verbatim: option.label).tag(option.id)
                    }
                } label: {
                    Text(verbatim: question["label"].text ?? key)
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .disabled(!enabled)
            } else {
                TextField("playkit.profile.placeholder", text: Binding(get: { answers[key] ?? "" }, set: {
                    answers[key] = PlayKitInputContract.limitText($0, toUTF16: limit); dirty = true
                }))
                .submitLabel(.next)
                .focused($profileFocus, equals: key)
                .disabled(!enabled)
                .onSubmit { if nativeProfileAnswered(question) { nativeProfileAdvance() } }
                .accessibilityLabel(Text(verbatim: question["label"].text ?? key))
                .accessibilityIdentifier("playkit.profile.field." + key)
            }
        } header: {
            Text(verbatim: question["label"].text ?? key)
        } footer: {
            HStack {
                Text("playkit.profile.required")
                Spacer()
                // MP `pf__count`: n / max under a written answer (not for a pick).
                if question["kind"].text != "pick" {
                    Text(verbatim: "\((answers[key] ?? "").utf16.count) / \(limit)").monospacedDigit()
                        .accessibilityLabel(Text("a11y.value.characters \(Int((answers[key] ?? "").utf16.count)) \(Int(limit))"))
                }
            }
        }
        .id(key)
        .accessibilityIdentifier("playkit.profile.question." + key)
    }

    /// Mini-program default is 12 characters when the merchant set no limit.
    func nativeProfileLimit(_ question: PlayWireValue) -> Int {
        let configured = question["maxLength"].integer ?? 0
        return configured > 0 ? configured : 12
    }

    func nativeProfileAnswered(_ question: PlayWireValue) -> Bool {
        let value = (answers[question["key"].text ?? ""] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return false }
        if question["kind"].text == "pick" { return PlayKitOption.read(question["options"], idKey: "key").contains { $0.id == value } }
        return value.utf16.count <= nativeProfileLimit(question)
    }

    func nativeProfileAdvance() {
        let questions = nativeProfileQuestions
        let total = questions.count + (raw["avatar"]["enabled"].bool == true ? 1 : 0)
        // 下一题 keeps the keyboard open when the next step is another written question (games lead 12-24).
        let keepKeyboard = profileFocus != nil
        if profileStep < total - 1 { profileStep += 1 }
        guard keepKeyboard else { return }
        let next = questions.indices.contains(profileStep) ? questions[profileStep] : nil
        profileFocus = next.flatMap { $0["kind"].text == "pick" ? nil : $0["key"].text }
    }

    /// 下一题 until the last step, then 完成建档 (the one SUBMIT_PROFILE write).
    var nativeProfileSubmit: NativeGameSubmit? {
        // MP `ctaLabel` 已登记 (disabled) once the record is locked.
        if projection.complete {
            return NativeGameSubmit(title: Text("playkit.profile.registered"), enabled: false,
                                    identifier: "playkit.profile.registered", action: {})
        }
        let questions = nativeProfileQuestions
        let total = questions.count + (raw["avatar"]["enabled"].bool == true ? 1 : 0)
        guard total > 0 else { return nil }
        let step = min(profileStep, total - 1)
        if step >= total - 1 {
            let payload: [String: PlayWireValue] = ["answers": .object(answers.mapValues(PlayWireValue.string)), "avatarUrl": .string(avatarURL)]
            return nativeSubmit("SUBMIT_PROFILE", payload, valid: nativeValid("SUBMIT_PROFILE", payload), title: Text("playkit.profile.finish"))
        }
        let answered = questions.indices.contains(step) && nativeProfileAnswered(questions[step])
        return NativeGameSubmit(title: Text("playkit.profile.next"), enabled: enabled && answered,
                                identifier: "playkit.profile.next", action: { nativeProfileAdvance() })
    }
}

/// MP `playkit-qa` evidence table (`qa.table` + `rules` + `lastRule`, 2026-11-24 prototype): the rules above, the record
/// table below. Tapping a row's cells strikes it out (again to restore; a struck row cannot be picked), the dot on the
/// right picks the row, 全部恢复 clears the strikes. A judged wrong pick marks that row and the rule it broke.
/// Strikes are kept per session + node in memory only (MP `STRIKES`, at most 40 games), never sent.
@MainActor struct NativeQAEvidenceTable: View {
    struct Row: Identifiable { let id: String; let cells: [String]; let label: String }
    struct Rule: Identifiable { let id: Int; let k: String; let t: String }
    struct Spec {
        let columns: [String]
        let rows: [Row]
        /// MP `tableSpec`: ≥ 2 columns, ≥ 2 rows, one row per option in the same order with the same ids.
        init?(table: PlayWireValue, options: [PlayKitOption]) {
            guard table.object != nil else { return nil }
            let columns = (table["columns"].array ?? []).map { $0.text ?? ($0.integer.map(String.init) ?? "") }
            let rows = table["rows"].array ?? []
            guard columns.count >= 2, rows.count >= 2, rows.count == options.count else { return nil }
            var built: [Row] = []
            for (index, row) in rows.enumerated() {
                let id = row["id"].text ?? row["id"].integer.map(String.init) ?? ""
                guard !id.isEmpty, id == options[index].id else { return nil }
                let cells = (0..<columns.count).map { column -> String in
                    let cellRow = row["cells"].array ?? []
                    let cell = cellRow.indices.contains(column) ? cellRow[column] : .null
                    return cell.text ?? cell.integer.map(String.init) ?? cell.double.map { String($0) } ?? ""
                }
                built.append(Row(id: id, cells: cells, label: options[index].label))
            }
            self.columns = columns; self.rows = built
        }
    }

    @Environment(\.locale) private var locale
    @Environment(\.nativeGameSkin) private var skin
    let spec: Spec
    let rules: PlayWireValue
    let lastRule: Int
    @Binding var selection: Set<String>
    let enabled: Bool
    let finished: Bool
    let passed: Bool
    let wrongID: String?
    let tags: (String) -> [LocalizedStringKey]
    let strikeKey: String
    let onDirty: () -> Void
    @State private var struck: Set<String> = []
    @State private var openRule: Int?
    /// MP `_ruleClosed`: the flagged rule opens by itself until the player folds it.
    @State private var closedHotRule: Int?

    private static var memory: [String: Set<String>] = [:]
    private static var order: [String] = []

    var body: some View {
        let ruleRows = (rules.array ?? []).enumerated().map { Rule(id: $0.offset, k: $0.element["k"].text ?? "", t: $0.element["t"].text ?? "") }
        let hot = finished && passed ? 0 : lastRule
        Group {
            if !ruleRows.isEmpty {
                Section {
                    ForEach(ruleRows) { rule in
                        let isHot = hot == rule.id + 1
                        let isOpen = openRule == rule.id || (isHot && closedHotRule != rule.id)
                        Button {
                            if isOpen { openRule = nil; if isHot { closedHotRule = rule.id } }
                            else { openRule = rule.id; if isHot { closedHotRule = nil } }
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                                Text(verbatim: rule.k).font(.subheadline.weight(.bold)).monospaced()
                                Text(verbatim: rule.t).lineLimit(isOpen ? nil : 1)
                                    .fixedSize(horizontal: false, vertical: isOpen)
                                Spacer(minLength: 0)
                                if isHot { Image(systemName: "exclamationmark.circle.fill").accessibilityHidden(true) }
                            }
                            .foregroundStyle(isHot ? CYColor.dangerText : Color.primary)
                            .contentShape(Rectangle())
                        }
                        .accessibilityLabel(isHot ? Text("playkit.qa.rule.hot \(rule.k) \(rule.t)") : Text("playkit.qa.rule \(rule.k) \(rule.t)"))
                        .accessibilityValue(isOpen ? Text("playkit.qa.rule.expanded") : Text("playkit.qa.rule.collapsed"))
                    }
                } header: { Text("playkit.qa.rules") }
            }
            Section {
                ScrollView(.horizontal) {
                    Grid(alignment: .leading, horizontalSpacing: CYSpacing.md, verticalSpacing: CYSpacing.sm) {
                        GridRow {
                            ForEach(Array(spec.columns.enumerated()), id: \.offset) { _, column in
                                Text(verbatim: column).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }
                            // MP `qa__pick-h`: the pick column is headed 选.
                            Text("playkit.qa.pickHeader").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        .accessibilityHidden(true)
                        ForEach(spec.rows) { row in
                            Divider().gridCellColumns(spec.columns.count + 1)
                            tableRow(row)
                        }
                    }
                    .padding(.vertical, CYSpacing.xs)
                }
                .accessibilityIdentifier("playkit.qa.table")
                if !finished {
                    // MP `qa__tb-bar` 全部恢复. Page standard: no helper cue line (rows carry their own actions).
                    HStack {
                        Spacer(minLength: CYSpacing.sm)
                        if !struck.isEmpty {
                            Button("playkit.qa.restoreAll") { struck = []; save(); onDirty() }
                                .buttonStyle(.cy(.text))
                                .accessibilityIdentifier("playkit.qa.restoreAll")
                        }
                    }
                }
            }
        }
        .cyHaptic(.selection, trigger: struck)
        .onAppear { struck = Self.memory[strikeKey] ?? [] }
        .onChange(of: strikeKey) { _, next in struck = Self.memory[next] ?? []; closedHotRule = nil }
        .onChange(of: lastRule) { _, _ in closedHotRule = nil }
    }

    @ViewBuilder private func tableRow(_ row: Row) -> some View {
        let isStruck = !finished && struck.contains(row.id)
        let on = selection.contains(row.id) && !isStruck
        let wrong = !finished && wrongID == row.id && !on
        let rowTags = tags(row.id)
        let line = spokenLine(row)
        GridRow {
            ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                Text(verbatim: cell)
                    .strikethrough(isStruck)
                    .foregroundStyle(isStruck ? Color.secondary : wrong ? CYColor.dangerText : Color.primary)
                    .fixedSize()
            }
            .onTapGesture { toggleStrike(row.id) }
            Button {
                guard enabled, !finished else { return }
                // MP #974: tapping the dot of a struck row restores the row and picks it.
                if isStruck { struck.remove(row.id); save() }
                selection = [row.id]; onDirty()
            } label: {
                Image(systemName: on ? "largecircle.fill.circle" : wrong ? "xmark.circle.fill" : "circle")
                    // G8: MP `qa__tr.is-on` dot in the stage ink (skin), not the brand colour.
                    .foregroundStyle(wrong ? CYColor.dangerText : on ? (skin?.ink.swiftUIColor ?? Color.primary) : Color.secondary)
                    .imageScale(.large)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            // The row's radio dot: a plain control in the stage ink, not a button shape.
            .buttonStyle(.plain)
            .disabled(!enabled || finished || wrong)
            .accessibilityLabel(Text("playkit.qa.pickRow \(row.label)"))
            .accessibilityAddTraits(on ? [.isSelected] : [])
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: isStruck ? Text("playkit.qa.unstrike") : Text("playkit.qa.strike")) { toggleStrike(row.id) }
        .accessibilityLabel(Text(verbatim: line))
        .accessibilityValue(!rowTags.isEmpty ? Text(rowTags[0]) : isStruck ? Text("playkit.qa.struck") : Text(verbatim: ""))
    }

    /// "column: value" pairs in the reader's punctuation (G6-a11y: the full-width "：" / "，" were spoken in English too).
    private func spokenLine(_ row: Row) -> String {
        let pairs: [String] = zip(spec.columns, row.cells).map { column, cell in
            let value = cell.isEmpty ? appLocalized("playkit.qa.cellEmpty", locale: locale) : cell
            return appLocalized("g6a11y.labelValue \(column) \(value)", locale: locale)
        }
        return appJoinedList(pairs, locale: locale)
    }

    private func toggleStrike(_ id: String) {
        guard enabled, !finished else { return }
        if struck.contains(id) { struck.remove(id) } else {
            struck.insert(id)
            if selection.contains(id) { selection = [] }  // a struck row cannot stay picked
        }
        save(); onDirty()
    }

    private func save() {
        Self.order.removeAll { $0 == strikeKey }
        if struck.isEmpty { Self.memory[strikeKey] = nil } else { Self.memory[strikeKey] = struck; Self.order.append(strikeKey) }
        while Self.order.count > 40 { Self.memory[Self.order.removeFirst()] = nil }
    }
}

/// Tactile standalone option card for QA & Predict (`11-game-qa` & `11b-game-qa-result`).
@MainActor private struct NativeQAChoiceCard: View {
    let id: String
    let label: String
    let marker: String?
    let selected: Bool
    let wrong: Bool
    let isAnswer: Bool
    let isChosen: Bool
    let enabled: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var borderColor: Color {
        if isAnswer { return CYDS.Tone.success.opacity(0.55) }
        if selected { return CYDS.Tone.accent }
        if wrong { return CYDS.Tone.danger.opacity(0.55) }
        return CYDS.Tone.hairline
    }

    private var borderWidth: CGFloat {
        (isAnswer || selected || wrong) ? 1.5 : CYDS.Size.hairline
    }

    private var cardFill: Color {
        if isAnswer { return CYDS.Tone.success.opacity(0.10) }
        if wrong { return CYDS.Tone.danger.opacity(0.08) }
        return CYDS.Tone.card
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: CYDS.Space.x3) {
                if let marker {
                    leadingBadge(marker: marker)
                }
                Text(verbatim: label)
                    .cyText(.bodyMedium)
                    .foregroundStyle(wrong ? CYDS.Tone.danger : CYDS.Tone.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                trailingAccessory
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3 + 2)
            .frame(minHeight: 58)
            .background {
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .fill(CYDS.Tone.card)
                    .overlay {
                        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                            .fill(cardFill)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                            .strokeBorder(borderColor, lineWidth: borderWidth)
                    }
            }
            .scaleEffect(selected && !reduceMotion ? 1.012 : 1.0)
            .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: selected)
            .contentShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("playkit.choice." + id)
    }

    @ViewBuilder private func leadingBadge(marker: String) -> some View {
        ZStack {
            if isAnswer {
                Circle().fill(CYDS.Tone.success)
                Image(systemName: "checkmark")
                    .cyText(.label, weight: .bold)
                    .foregroundStyle(CYDS.Tone.onAccent)
            } else if selected {
                Circle().fill(CYDS.Tone.accent)
                Text(verbatim: marker)
                    .cyText(.label, weight: .bold)
                    .monospaced()
                    .foregroundStyle(CYDS.Tone.onAccent)
            } else if wrong {
                Circle().fill(CYDS.Tone.danger.opacity(0.18))
                Image(systemName: "xmark")
                    .cyText(.label, weight: .bold)
                    .foregroundStyle(CYDS.Tone.danger)
            } else {
                Circle().fill(CYDS.Tone.raised)
                Text(verbatim: marker)
                    .cyText(.label, weight: .semibold)
                    .monospaced()
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .frame(minWidth: 32, minHeight: 32)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var trailingAccessory: some View {
        HStack(spacing: CYDS.Space.x2) {
            if isAnswer {
                CYSemanticStatusBadge(.approved, title: appLocalized("playkit.qa.tag.answer", locale: locale))
            }
            if isChosen && !isAnswer {
                CYSemanticStatusBadge(.neutral, title: appLocalized("playkit.qa.tag.chosen", locale: locale))
            }
            if wrong {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityLabel(Text("playkit.qa.tag.chosen"))
            } else if selected && !isAnswer {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(CYDS.Tone.accent)
                    .accessibilityHidden(true)
            }
        }
    }
}
