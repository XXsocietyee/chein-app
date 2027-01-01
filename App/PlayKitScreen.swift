import SwiftUI

/// A frozen action review is the only write outlet for all specialized native kits.
typealias PlayKitReviewRequest = (String, [String: PlayWireValue], @escaping () -> Void) -> Void

/// A pack presents its game modally. Timers and sensors keep confirmation in the game.
enum PlayKitNativePresentation: Equatable { case navigation, inline, sheet }

@MainActor struct PlayKitScreen: View {
    @Bindable var model: PlayAdvancedCoordinator
    let kind: PlayKitScreenKind
    var presentation: PlayKitNativePresentation = .navigation
    var reportDirty: ((Bool) -> Void)? = nil
    var device: PlayDeviceCaptureCoordinator? = nil
    var mediaScope: UUID = UUID()
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    // Empty by default. Backend/device/media acceptance is independent of having UI.
    var approvedArtworkHosts: Set<String> = []
    var makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil
    var spatialApproval = PlayKitSpatialApproval()
    /// Override for the accusation confirm. Nil publishes the existing SUBMIT_QA review when UG-03 is publishable.
    var ugAccusationWrite: PlayKitAccusationWrite? = nil
    /// Bingo board drops from three columns to one at accessibility sizes.
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @State var text = ""
    @State var selected = Set<String>()
    @State var answers: [String: String] = [:]
    @State var profileStep = 0
    /// Profile: the written question that holds the keyboard, so 下一题 keeps it open on the next one.
    @FocusState var profileFocus: String?
    @State var avatarURL = ""
    @State var dirty = false
    @State var reasoningFeedback = PlayKitReasoningFeedbackState()
    @State var review: PlayKitActionReview?
    @State var reviewedCompletion: (() -> Void)?
    @State var issue: PlayExperienceError?
    @State var leaveReview = false
    /// G11: 放弃 was tapped in the discard sheet; the kit closes once that sheet has gone.
    @State var discardConfirmed = false
    @State var childReset = UUID()
    @State var sessionIdentity: Int?
    @State var loaded = false
    @State var lifetime = UUID()
    // Native r2 games (App/NativeR2/Games): result sheet, sort/match drafts and the child kit's bottom-bar action.
    @State var nativeResultShown = false
    @State var kitSending = false
    @State var nativeOrder: [String] = []
    @State var nativePlacement: [String: String] = [:]
    @State var nativeIndex: Int?
    @State var nativeChildSubmit: NativeGameSubmit?
    /// Counts direct sends that did not go through, so a sensor kit waiting for its start goes back to its button.
    @State var nativeSendFailures = 0
    // G5-kits: wrong-answer micro cooldown, the last attempt count seen, and the multi-pick 重新选择 dismissal.
    @State var cooldown = PlayKitCooldownTicker()
    @State var cooldownSeenAttempts: Int?
    @State var qaMultiDismissedAttempts: Int?
    /// G5-kits: the on-device note / profile draft key, fixed when the kit loaded (MP `kitDraft`).
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.offlineWriteSession) var offlineWriteSession
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.playGameStage) var stage
    @Environment(\.nativeGameHelp) var nativeHelp
    @Environment(\.questifyCast) var castContext
    /// QA-412: the photo agreement gate (nil = no AI photo check) and this page's question.
    @Environment(\.playPhotoModelConsent) var photoModelConsent
    @State var photoConsent = PlayPhotoConsentPrompt()
    @QuestifyReduceMotion private var reduceMotion
    private var segment: PlayWireValue {
        guard let state = model.state else { return .null }
        if kind == .branch, PlayAdvancedPackRules.feedbackOpen(state) { return state.branch }
        return ChapterInlineKitSelection.segment(kind, in: state)
    }
    var projection: PlayKitScreenProjection { .init(kind: kind, segment: segment) }
    var raw: PlayWireValue { segment }
    /// r17-L19 现场观察 / 知识题 / 线索推理, when the author set it.
    var answerSource: PlayKitAnswerSource? { PlayKitAnswerSource.resolve(segment: segment, playKit: model.state?.playKit ?? .null) }
    var runtimeIdentity: String { model.state.map { "\($0.sessionID):\($0.version)" } ?? "" }
    var enabled: Bool {
        guard !kitSending else { return false }
        if kind == .branch {
            return model.canPlayKitAction(kind: "branch", action: "CHOOSE") && !projection.complete && review == nil
        }
        return model.canInteract && !projection.complete && review == nil
    }
    var body: some View {
        screenContainer
        .scrollDismissesKeyboard(.interactively)
        .modifier(PlayKitScreenChrome(presentation: presentation, kind: kind, dirty: dirty, native: usesNativeGame, close: {
            if dirty { leaveReview = true } else { dismiss() }
        }))
        .privacySensitive()
        // G11: the submit confirm is the one `CYSheet` (look surface in theme play) with 确认 / 取消 pinned at the bottom.
        .cySheet(item: stackedReview) { item in reviewSheet(item) }
        .safeAreaInset(edge: .bottom) {
            if inlineReview, let item = review { reviewPanel(item) }
        }
        // G11: discarding an unsaved answer is confirmed in a `CYSheet` with 放弃 / 继续编辑 pinned at the bottom.
        // The exit runs after the sheet is gone, so a pushed kit never pops under a closing sheet.
        .cySheet(isPresented: $leaveReview, onDismiss: { finishDiscard() }) { discardSheet }
        .modifier(PlayPhotoConsentHost(prompt: photoConsent, refusal: model.photoModelConsentRefusal,
                                       identity: runtimeIdentity, onRefusal: handlePhotoConsentRefusal))
        .onAppear {
            loadInitial()
            PlayStageAnalytics.track(analytics, .stageEnter, nodeID: model.state?.nodeID, kit: kind.rawValue)
        }
        .animation(reduceMotion ? nil : CYMotion.fade, value: showsStoryResult)
        .onChange(of: model.playKitPresentation.playKitOpen) { _, open in
            if !open { review = nil; reviewedCompletion = nil }
        }
        .onChange(of: dirty) { _, next in reportDirty?(next) }
        .onChange(of: cooldownSignal) { _, _ in observeCooldown() }
        .onChange(of: text) { _, _ in saveKitDraft() }
        .onChange(of: answers) { _, _ in saveKitDraft() }
        .onChange(of: profileStep) { _, _ in saveKitDraft() }
        .onChange(of: projection.complete) { _, _ in clearKitDraftIfDone() }
        .onChange(of: model.state?.sessionID) { _, next in
            if sessionIdentity != next { clearTransient(); sessionIdentity = next; loaded = false; loadInitial() }
        }
        .onChange(of: model.isCurrent) { _, current in if !current { clearTransient() } }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                saveKitDraft()
                cancelReview()
                if phase == .background || device?.isAuthorizing != true { device?.cancel() }
                // Specialized children own interruption semantics. Destroying a sensor
                // child on OS-permission inactivity would cancel its first-use grant.
                if phase == .background {
                    // MP playkit-countdown goes on by the wall clock behind a locked phone or a call; a new kit would lose it.
                    if kind != .countdown { childReset = UUID() }
                    cooldown.clear()
                }
            }
        }
        .onDisappear { clearTransient() }
    }
    /// The page's own reload (the same authoritative refresh as pull to refresh), for a kit's way on
    /// (accusation without a published write, compare 加载失败). No new request.
    var nativeReload: () -> Void {
        {
            Task {
                guard model.pending == nil, model.isCurrent, model.phase != "submitting" else { return }
                await model.refreshAuthoritative()
            }
        }
    }
    /// A sensor or clock can finish while walking. Keep the result on this screen until an explicit tap.
    var inlineReview: Bool {
        if !usesNativeGame { return presentation == .sheet }
        return [.ballShake, .quietHold, .compass, .shout, .reaction, .countdown, .stopwatch, .typeIn].contains(kind)
    }

    private var stackedReview: Binding<PlayKitActionReview?> {
        Binding(get: { inlineReview ? nil : review }, set: { if $0 == nil, review != nil { cancelReview() } else { review = $0 } })
    }
    private var discardSheet: some View {
        CYSheet("playkit.discardQuestion") {
            Text("playkit.discardBoundary")
                .cyText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYButton("playkit.discard", variant: .destructive) {
                    discardConfirmed = true
                    leaveReview = false
                }
                .accessibilityIdentifier("playkit.discard")
                CYButton("playkit.keepEditing", variant: .secondary) { leaveReview = false }
                    .accessibilityIdentifier("playkit.keepEditing")
            }
        }
    }
    private func finishDiscard() {
        guard discardConfirmed else { return }
        discardConfirmed = false
        dropKitDraft()
        dirty = false
        clearTransient()
        dismiss()
    }
    private func cancelReview() {
        if review != nil { nativeSendFailures += 1 }
        review = nil
        reviewedCompletion = nil
    }
    private func reviewSheet(_ item: PlayKitActionReview) -> some View {
        CYSheet("playkit.submitQuestion", detents: [.half, .full]) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) { reviewReadback(item) }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CYDS.Space.x4)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                reviewConfirm(item)
                CYButton("playkit.cancel", variant: .secondary) { cancelReview() }
                    .accessibilityIdentifier("playkit.review.cancel")
            }
        }
        .privacySensitive()
    }
    @ViewBuilder private func reviewReadback(_ item: PlayKitActionReview) -> some View {
        if item.action == PlayKitSensorStation.skipAction { Text("playkit.sensor.skip") }
        else if let question = item.compareQuestion { PlayCompareReview(question: question, marked: (item.payload["marked"]?.array ?? []).compactMap(\.text)) }
        else if usesNativeGame {
            // No raw URLs, sensor evidence, answer identifiers or scan contents in the review.
            if let value = item.payload["input"]?.text ?? item.payload["text"]?.text {
                Text(verbatim: value).fixedSize(horizontal: false, vertical: true)
            } else if let id = item.payload["optionId"]?.text,
                      let option = projection.options.first(where: { $0.id == id }), option.label != id {
                Text(verbatim: option.label).fixedSize(horizontal: false, vertical: true)
            } else {
                nativeGameTitle
            }
        } else { PlayKitPayloadReadback(payload: item.payload) }
    }
    private func reviewConfirm(_ item: PlayKitActionReview) -> some View {
        Button("确认") {
            guard review?.id == item.id, !kitSending, scenePhase == .active else { return }
            kitSending = true
            let completion = reviewedCompletion
            let expectedLifetime = lifetime
            review = nil; reviewedCompletion = nil
            Task {
                let submitted = await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineWriteSession.session,
                    routes: ["/api/play/advanced/action"],
                    explicitKey: item.id.uuidString
                ) {
                    await model.submit(item)
                }
                guard lifetime == expectedLifetime else { return }
                kitSending = false
                if submitted { issue = nil; dirty = false; completion?() }
                else { nativeSendFailures += 1 }
            }
        }
            .buttonStyle(.cy())
            .disabled(kitSending || !model.canPlayKitAction(kind: item.kind, action: item.action) || model.state?.version != item.version || model.state?.sessionID != item.sessionID)
            .accessibilityIdentifier("playkit.review.confirm")
    }
    /// Review inside the kit sheet: same readback and confirm, docked at the bottom.
    private func reviewPanel(_ item: PlayKitActionReview) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            HStack {
                Text(LocalizedStringKey(item.action == PlayKitSensorStation.skipAction ? "playkit.sensor.skip" : "playkit.submitQuestion")).cyText(.cardTitle).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("playkit.cancel") { cancelReview() }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("playkit.review.cancel")
            }
            if !usesNativeGame { reviewReadback(item) }
            reviewConfirm(item)
        }
        .padding(CYSpacing.lg)
        .background(RoundedRectangle(cornerRadius: CYRadius.sheet, style: .continuous).fill(CYColor.bgElevated).ignoresSafeArea(edges: .bottom))
        .privacySensitive()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("playkit.review.panel")
    }
    @ViewBuilder private var screenContainer: some View {
        if usesNativeGame { nativeGameContainer }
        else if presentation == .inline { contents }
        else {
            ScrollView { contents.padding().frame(maxWidth: 720).frame(maxWidth: .infinity) }
                .accessibilityIdentifier("playkit.screen." + kind.rawValue)
        }
    }
    private var showsStoryResult: Bool { PlayGameOutcome.resolve(projection) != nil }
    private var contents: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let stage { PlayGameStageHeader(stage: stage) }
            if let source = PlayKitReferenceImage.source(in: segment) {
                PlayKitReferenceButton(source: source, alt: PlayKitReferenceImage.alt(in: segment),
                    approvedHosts: approvedArtworkHosts, nodeID: model.state?.nodeID, kit: kind.rawValue)
            }
            header
            CYScreenOfflineWriteBanner(
                routes: ["/api/play/advanced/action"],
                session: offlineWriteSession.session
            )
            if let issue { PlayExperienceIssueView(issue: issue) }
            if let modelIssue = model.issue { PlayExperienceIssueView(issue: modelIssue) }
            if !model.isCurrent { Text("playkit.sessionChanged") }
            else if segment.object == nil { CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable") }
            else { content; ambientWoodfishSection; ambientStickerBookSection; cooldownNotice; authoritativeResult }
            recovery
            PlayKitIssueReportMenu(nodeID: model.state?.nodeID, kit: kind.rawValue, subtle: true)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }
    @ViewBuilder private var header: some View {
        // Mini-program kits open with a small kicker line above the title.
        if let eyebrow = segment["eyebrow"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !eyebrow.isEmpty, eyebrow != projection.title {
            Text(verbatim: eyebrow).cyText(.meta).foregroundStyle(.secondary)
                .accessibilityIdentifier("playkit.eyebrow." + kind.rawValue)
        }
        if let source = answerSource { PlayKitAnswerSourceLabel(source: source, kind: kind) }
        if !projection.title.isEmpty { Text(verbatim: projection.title).cyText(.pageTitle).fixedSize(horizontal: false, vertical: true) }
        ForEach(["lead", "prompt", "hint", "sub"], id: \.self) { key in
            if let value = segment[key].text, !value.isEmpty { Text(verbatim: value).foregroundStyle(.secondary) }
        }
        if let state = model.state, state.deadlineAt != nil {
            // No server clock on the play payload, so this does not tick from the phone.
            // MP play-stage shows a countdown; the phone clock is not used here, so say the round is timed instead of a bare dash.
            Label("playkit.timedRound", systemImage: "timer")
                .cyText(.label)
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("playkit.timedRound")
        }
    }
    @ViewBuilder private var content: some View {
        switch kind {
        case .qa:
            if let accusation = accusationProjection {
                PlayKitAccusationView(projection: accusation, approvedHosts: approvedArtworkHosts, enabled: enabled, showsTitle: false,
                    accuse: accusationWrite, close: presentation == .inline ? nil : { dismiss() })
            } else { qaForm }
        case .trueFalse: trueFalseForm
        case .imageGuess: imageGuessForm
        case .jigsaw: jigsawForm
        case .scratchCard: scratchCardForm
        case .branch: branchForm
        case .estimate: estimateForm
        case .pricePair: pricePairForm
        case .hiddenObject: hiddenObjectForm
        case .predict: predictForm
        case .profile: profileForm
        case .note: noteForm
        case .photoCheck: photoCheckForm
        case .scan: scanForm
        case .bingo: interactiveBingoForm
        case .walk: walkProgress
        case .steps:
            NativeStepsHostView(advanced: model, segment: raw) { prepare(PlayKitSensorStation.skipAction) }
        case .coinFlip: tactileCoinFlipForm
        case .diceRoll: tactileDiceRollForm
        case .dailySign: dailySignForm
        case .random: randomDeck
        case .reaction: interactiveReactionForm
        case .countdown, .stopwatch, .typeIn:
            PlayKitTimedChallengeView(kind: kind, segment: segment, enabled: enabled, active: model.isCurrent,
                onDirty: { dirty = true }, requestReview: prepare,
                revisionIdentity: runtimeIdentity, currentRevisionIdentity: { model.state.map { "\($0.sessionID):\($0.version)" } ?? "" })
                .id(childReset)
        case .sort, .match, .classify: reasoningForm
        case .compare:
            PlayCompareView(segment: segment, revision: runtimeIdentity, enabled: enabled,
                currentRevision: { runtimeIdentity }, onDirty: { dirty = true }, requestReview: prepare)
                .id(childReset)
        case .blindTaste: interactiveBlindTasteForm
        case .silentOrder: interactiveSilentOrderForm
        case .musicCorner: interactiveMusicCornerForm
        case .diyName, .slowTask, .timeWindow: legacyBody
        // 以物换物 / 调音台 always draw in the native shell (`usesNativeGame`); this branch is unreachable.
        case .barter, .mixer: CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable")
        case .ballShake: interactiveBallShakeForm
        case .quietHold: interactiveQuietHoldForm
        case .compass, .shout:
            PlayKitSensorChallengeView(kind: kind, segment: segment, enabled: enabled, active: model.isCurrent,
                onDirty: { dirty = true }, requestReview: prepare,
                revisionIdentity: runtimeIdentity, currentRevisionIdentity: { model.state.map { "\($0.sessionID):\($0.version)" } ?? "" },
                makeSensorProvider: makeSensorProvider)
                .id(childReset)
        }
    }
    /// UG-03 publishes through prepare("SUBMIT_QA"). A second action name is not used.
    /// Internal so the native accusation kit (App/NativeR2/Games/NativeGameKitsC.swift) publishes through the same write.
    var accusationWrite: PlayKitAccusationWrite? {
        if let ugAccusationWrite { return ugAccusationWrite }
        guard UGGameplay.accusationPublishable else { return nil }
        return { id, slots in
            let write = PlayKitPublishedWrites.accusation(suspectID: id, slots: slots)
            if usesNativeGame { nativePrepare(write.action, write.detail) }
            else { prepare(write.action, write.detail) }
        }
    }
    /// UG-03: a PICK qa whose node turned accusation on. Its end screen reads the server verdict itself.
    var accusationProjection: PlayKitAccusationProjection? {
        kind == .qa ? model.state.flatMap(PlayKitAccusationProjection.project) : nil
    }
    @ViewBuilder var authoritativeResult: some View {
        if reasoningFeedback.showsResult(for: projection), accusationProjection == nil {
            let recordedChoice = PlayKitNoRightAnswer.applies(kind: kind, segment: segment) && projection.reportedPass != nil
            if recordedChoice {
                Label("playkit.story.recorded", systemImage: "bookmark.circle")
            } else if kind == .photoCheck, segment["degraded"].bool == true {
                Label("playkit.photo.noVerdict", systemImage: "exclamationmark.bubble")
            } else if kind == .photoCheck, PhotoCheckPolicy.recordedWithoutCheck(segment: segment) {
                Label("playkit.result.recorded", systemImage: "checkmark.circle")   // QA-412: recorded, not checked
            } else if let passed = projection.reportedPass {
                Label(passed ? "playkit.result.passed" : "playkit.result.notPassed", systemImage: passed ? "checkmark.circle" : "info.circle")
            } else if projection.complete { Label("playkit.result.recorded", systemImage: "checkmark.circle") }
            if let outcome = PlayGameOutcome.resolve(projection) {
                PlayGameResultLine(outcome: outcome, open: !projection.complete)
            }
            if let feedback = projection.feedback, !feedback.isEmpty { Text(verbatim: feedback) }
            PlayKitCloseHintLine(count: projection.closeHint)
            if presentation != .inline,
               PlayGameOutcome.showsContinue(complete: projection.complete, pending: model.pending != nil, phase: model.phase) {
                CYPillButton("playkit.story.continue") { dismiss() }
                    .accessibilityIdentifier("playkit.story.continue")
            }
        }
    }
    @ViewBuilder private var recovery: some View {
        if model.phase == "submitting" || model.phase == "loading" { ProgressView("playkit.sending") }
        if model.pending != nil { Text("playkit.pendingBoundary").cyText(.bodyCompact).foregroundStyle(.secondary) }
        if model.phase == "unknown" { Button("playkit.reconcile") { Task { await model.recover() } }.buttonStyle(.cy(.secondary)).accessibilityIdentifier("playkit." + kind.rawValue + ".reconcile") }
        if model.phase == "retryable" { Button("playkit.retryExact") { Task { await model.retryExact() } }.buttonStyle(.cy(.secondary)).accessibilityIdentifier("playkit." + kind.rawValue + ".retryExact") }
        if model.pending == nil && model.isCurrent && model.phase != "submitting" {
            Button("playkit.refresh") { Task { await model.refreshAuthoritative() } }.buttonStyle(.cy(.text)).accessibilityIdentifier("playkit." + kind.rawValue + ".refresh")
        }
    }
    func prepare(_ action: String, _ payload: [String: PlayWireValue] = [:], _ completion: @escaping () -> Void = {}) {
        // MP: submit is blocked while the wrong-answer cooldown runs.
        guard review == nil, !kitSending, !cooldownBlocksSubmit, scenePhase == .active else { return }
        // QA-412: a checked stop photo asks for the photo agreement first (never a record-only stop).
        if kind == .photoCheck, PhotoCheckPolicy.sendsPhotoToModel(action: action, mode: raw["mode"].text) {
            preparePhotoCheck(action, payload, completion); return
        }
        makeReview(action, payload, completion)
    }
    func makeReview(_ action: String, _ payload: [String: PlayWireValue], _ completion: @escaping () -> Void) {
        do { review = try model.review(kind: kind.rawValue, action: action, detail: payload); reviewedCompletion = completion; issue = nil; model.openPlayKitSheet() }
        catch { issue = error as? PlayExperienceError ?? .invalidAction; nativeSendFailures += 1 }
    }
    func submitButton(_ action: String, payload: [String: PlayWireValue], valid: Bool = true) -> some View {
        Button { prepare(action, payload) } label: { cooldownTitle ?? Text("playkit.review") }
            .buttonStyle(.cy()).disabled(!enabled || !valid || cooldownBlocksSubmit)
            .accessibilityLabel(cooldownAccessibilityLabel ?? Text("playkit.review"))
            .accessibilityIdentifier("playkit.submit." + kind.rawValue)
    }
    func artwork(_ url: String?) -> some View {
        PlayKitArtwork(source: url, approvedHosts: approvedArtworkHosts)
    }
    func textBinding(limit: Int = 4096) -> Binding<String> {
        Binding(get: { text }, set: { text = PlayKitInputContract.limitText($0, toUTF16: max(1, limit)); dirty = true })
    }
    private func loadInitial() {
        guard !loaded else { return }; loaded = true; sessionIdentity = model.state?.sessionID
        if kind == .note { text = segment["mine"].text ?? segment["mine"]["text"].text ?? "" }
        if kind == .qa { text = segment["acceptedInput"].text ?? segment["lastInput"].text ?? "" }
        if kind == .diyName { text = segment["name"].text ?? "" }
        if kind == .dailySign { text = segment["myText"].text ?? "" }
        if kind == .profile { answers = (segment["answers"].object ?? [:]).compactMapValues(\.text); avatarURL = segment["avatarUrl"].text ?? "" }
        restoreKitDraft()
        cooldownSeenAttempts = segment["attempts"].integer
    }
    // MARK: Drafts (MP `utils/kit-draft.js`)

    private var kitDraftKey: String? {
        guard kind == .note || kind == .profile else { return nil }
        return PlayKitDraftStore.key(scope: model.draftScope, kind: kind.rawValue)
    }
    /// Done kits drop their draft; an open note / profile picks up where the player left off.
    private func restoreKitDraft() {
        guard let key = kitDraftKey else { return }
        let store = PlayKitDraftStore()
        if projection.complete { store.clear(key); return }
        let draft = store.read(key)
        if kind == .note, text.isEmpty, let saved = draft["text"] { text = saved }
        if kind == .profile {
            for (field, value) in draft where field.hasPrefix("a.") && answers[String(field.dropFirst(2))] == nil {
                answers[String(field.dropFirst(2))] = value
            }
            if let step = draft["step"].flatMap(Int.init), step >= 0 { profileStep = step }
        }
    }
    func saveKitDraft() {
        // Only the player's own edits are saved; clearing the screen on close never overwrites the draft.
        guard loaded, dirty, let key = kitDraftKey, !projection.complete else { return }
        var value: [String: String] = [:]
        if kind == .note { value["text"] = text }
        if kind == .profile {
            for (field, answer) in answers { value["a." + field] = answer }
            value["step"] = String(profileStep)
        }
        PlayKitDraftStore().write(key, value)
    }
    func clearKitDraftIfDone() {
        guard projection.complete, let key = kitDraftKey else { return }
        PlayKitDraftStore().clear(key)
    }
    /// 放弃 (discard on close): the draft goes with the answer.
    func dropKitDraft() {
        PlayKitDraftStore().clear(kitDraftKey)
    }
    private func clearTransient() {
        if kind == .photoCheck { model.clearObjectCardReceipt() }
        saveKitDraft()  // flush; the reset below clears `dirty`, so it never overwrites the draft with an empty one
        cooldown.clear(); cooldownSeenAttempts = nil; qaMultiDismissedAttempts = nil
        lifetime = UUID(); review = nil; reviewedCompletion = nil; text = ""; selected = []; answers = [:]; avatarURL = ""; profileStep = 0
        dirty = false; reasoningFeedback = .init(); childReset = UUID(); device?.cancel()
        nativeResultShown = false; kitSending = false; nativeOrder = []; nativePlacement = [:]; nativeIndex = nil; nativeChildSubmit = nil
    }
}

@MainActor struct PlayKitPayloadReadback: View {
    let payload: [String: PlayWireValue]
    @Environment(\.locale) private var locale
    /// Shows what the player chose, never the request field names.
    var body: some View {
        ForEach(payload.keys.sorted(), id: \.self) { key in
            if let value = payload[key], value != .null {
                Text(verbatim: display(value)).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
        }
    }
    private func display(_ value: PlayWireValue) -> String {
        switch value {
        case .string(let text): return text
        case .integer(let number): return String(number)
        case .number(let number): return String(number)
        case .bool(let value): return value ? appLocalized("creator.yes", locale: locale) : appLocalized("creator.no", locale: locale)
        case .array(let values): return values.filter { $0 != .null }.map(display).joined(separator: ", ")
        case .object(let values): return values.keys.sorted().map { "\($0): \(display(values[$0]!))" }.joined(separator: "\n")
        case .null: return ""
        }
    }
}

/// Transport is permitted only for independently approved exact hosts. No account
/// headers, arbitrary scheme, local file path or hard-coded media origin is accepted.
@MainActor struct PlayKitArtwork: View {
    let source: String?; let approvedHosts: Set<String>
    var alt: String? = nil
    @State private var attempt = 0
    var body: some View {
        if let url = QuestifyCardArtwork.safeURL(source), let host = url.host, approvedHosts.contains(host) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                        .accessibilityLabel(alt.map { Text(verbatim: $0) } ?? Text("playkit.image"))
                }
                else if phase.error != nil {
                    ContentUnavailableView {
                        Label("playkit.imageUnavailable", systemImage: "photo.badge.exclamationmark")
                    } actions: { CYStateActions {
                        Button("playkit.imageRetry") { attempt += 1 }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("playkit.imageRetry")
                    } }
                }
                else { PlayGameImagePlaceholder(titleKey: "playkit.imageLoading", loading: true) }
            }
            .id(attempt)
        } else if source?.isEmpty == false {
            PlayGameImagePlaceholder(titleKey: "playkit.imageGated", systemImage: "photo")
        }
    }
}

private struct PlayKitScreenChrome: ViewModifier {
    let presentation: PlayKitNativePresentation; let kind: PlayKitScreenKind; let dirty: Bool
    /// Native r2 games: `NativeGameShell` draws its own title, close and hint buttons.
    var native = false
    let close: () -> Void
    @ViewBuilder func body(content: Content) -> some View {
        if presentation == .inline { content }
        else if native {
            if presentation == .sheet {
                content.cyDomainScreen(.game).cyHideTabBar(true)
            } else {
                content.cyGuardedBack(when: dirty, onBack: close).cyDomainScreen(.game).cyHideTabBar(true)
            }
        }
        else if presentation == .sheet {
            // A sheet has no back: 关闭 is its exit (with the unsaved-answer review when dirty).
            content.navigationTitle(Text(LocalizedStringKey("playkit.kind." + kind.rawValue)))
                .navigationBarTitleDisplayMode(.inline)
                .cyDomainScreen(domain)
                .tint(tint)
                .cyHideTabBar(true)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("playkit.close", action: close).accessibilityIdentifier("playkit.close") } }
        } else {
            // Pushed: the system back; only unsaved answers route it through the review (cyGuardedBack).
            content.navigationTitle(Text(LocalizedStringKey("playkit.kind." + kind.rawValue)))
                .navigationBarTitleDisplayMode(.inline)
                .cyGuardedBack(when: dirty, onBack: close)
                .cyDomainScreen(domain)
                .tint(tint)
                .cyHideTabBar(true)
        }
    }
    /// N-KIT-DARK (MP pages/playkit/components/*): only the focused stage (`isFocusedStage`) stays on the dark game
    /// domain; form kits (profile, note, photoCheck, dailySign, diyName, steps, timeWindow, branch, estimate, predict,
    /// pricePair, compare, …) follow the system Light/Dark setting with the system accent.
    private var domain: ThemeDomain { kind.isFocusedStage ? .game : .player }
    private var tint: Color { kind.isFocusedStage ? CYColor.gameAccent : CYColor.brand }
}

/// Actual story-flow body: no nested ScrollView, List, navigation container or chrome.
@MainActor struct PlayKitInlineHost: View {
    let model: PlayAdvancedCoordinator; let kind: PlayKitScreenKind
    var device: PlayDeviceCaptureCoordinator? = nil
    var mediaScope: UUID = UUID()
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var approvedArtworkHosts: Set<String> = []
    var reportDirty: ((Bool) -> Void)? = nil
    var makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil
    var spatialApproval = PlayKitSpatialApproval()
    var body: some View {
        PlayKitScreen(model: model, kind: kind, presentation: .inline, reportDirty: reportDirty,
            device: device, mediaScope: mediaScope, makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval)
    }
}

/// r17-L19: a small secondary label under the kit's kicker, so the player knows before answering whether
/// to look around, think back to the story, or just answer from what they know.
struct PlayKitAnswerSourceLabel: View {
    let source: PlayKitAnswerSource
    let kind: PlayKitScreenKind
    var body: some View {
        Label(source.title, systemImage: source.systemImage)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(verbatim: source.accessibilityHint))
            .accessibilityIdentifier("playkit.answerSource." + kind.rawValue)
    }
}
