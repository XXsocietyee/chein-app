import SwiftUI
import Combine

@MainActor final class TemplateAuthoringModel: ObservableObject {
    let coordinator: TemplateAuthoringCoordinator
    @Published var draft = TemplateAuthoringDraft()
    @Published var review: TemplateAuthoringReview?
    @Published var revision = 0
    @Published var busy = false
    @Published private(set) var optionMediaIssue: String?
    @Published private(set) var ruleSteps = TemplateAuthoringRuleSteps(raw: nil)
    @Published private(set) var ruleStepIssue: String?
    @Published private(set) var ruleInputRevisions: [UUID: UUID] = [:]
    private var optionMediaGeneration = 0
    private(set) var storyEditorGeneration = 0
    var legacyHintGeneration = UUID()
    private(set) var metadataGeneration = UUID()
    private(set) var mediaReviewGeneration = UUID()
    var mediaReviewControllers: [WeakTemplateMediaReviewController] = []
    var mediaImageSelectionApproved: () -> Bool = { false }
    var mediaFixtureMode: String?
    private var epoch: TemplateAuthoringSession?
    private var draftIdentity: TemplateAuthoringIdentity?
#if DEBUG
    // Bounded, non-observable input facts. Only the explicitly synthetic fixture probe displays them.
    private let gameInputProbeID = UUID()
    private var gameInputAttempts = 0
    private var gameInputEvents: [String] = []
    func gameInputProbe(_ game: TemplateAdvancedGame) -> String {
        "model=\(gameInputProbeID.uuidString);attempts=\(gameInputAttempts);canEdit=\(canEdit);modelEnabled=\(draft.advanced.enabled(game.section));coordinatorEnabled=\(coordinator.draft.advanced.enabled(game.section));locked=\(coordinator.locked);events=\(gameInputEvents.joined(separator: "|"))"
    }
#endif
    init(coordinator: TemplateAuthoringCoordinator) { self.coordinator = coordinator }
    // A pending/terminal write locks edits but must not blank the same owner's retained hints.
    var canReadLegacyHints: Bool { coordinator.session != nil && epoch == coordinator.session && draftIdentity == coordinator.identity }
    var canReadMetadataDraft: Bool { coordinator.session != nil && epoch == coordinator.session && draftIdentity == coordinator.identity }
    var canReadStoryDraft: Bool { coordinator.session != nil && epoch == coordinator.session && draftIdentity == coordinator.identity }
    var canEdit: Bool { coordinator.session != nil && epoch == coordinator.session && draftIdentity == coordinator.identity && !coordinator.locked && coordinator.restore == .missing }
    func load() {
        retireMediaReviews()
        metadataGeneration = UUID()
        storyEditorGeneration += 1
        legacyHintGeneration = UUID()
        // Child editors mutate the shared local draft while the parent Form is offscreen.
        // Preserve those edits before a same-owner reappearance reload, never across identity changes.
        if canEdit, draft != coordinator.draft { coordinator.change(draft) }
        coordinator.synchronizeSession(); coordinator.open()
        draft = coordinator.draft; epoch = coordinator.session; draftIdentity = coordinator.identity
        resetRuleSteps()
        review = nil; optionMediaIssue = nil; revision += 1
    }
    func changed() {
        metadataGeneration = UUID()
        guard canEdit else { draft = coordinator.draft; return }
        if ruleSteps.storedText != draft.ruleInstructions { resetRuleSteps() }
        coordinator.change(draft); review = nil; revision += 1
        refreshMediaReviews()
    }
    /// Optional-module manager commits only its captured draft and retires media/timeline callbacks first.
    @discardableResult func commitOptionalModuleChange(_ change: TemplateOptionalModules.Change, matching scope: TemplateOptionalModules) -> Bool {
        guard canEdit, !busy, review == nil, let next = scope.applying(change, to: draft) else { return false }
        retireMediaReviews(); storyEditorGeneration += 1
        draft = next; changed(); reloadMediaReviews(); return true
    }
    func setGameEnabled(_ game: TemplateAdvancedGame, _ enabled: Bool) {
#if DEBUG
        gameInputAttempts += 1
        let inputAllowed = canEdit, previous = draft.advanced.enabled(game.section)
        defer {
            gameInputEvents.append("game=\(game.rawValue),requested=\(enabled),allowed=\(inputAllowed),before=\(previous),after=\(draft.advanced.enabled(game.section)),saved=\(coordinator.draft.advanced.enabled(game.section))")
            gameInputEvents = Array(gameInputEvents.suffix(3))
        }
#endif
        guard canEdit else { return }
        draft.advanced.setGameEnabled(game, enabled)
        if enabled { draft.validationMethod = .manual }
        // A pushed editor can outlive the parent Form's onChange observation.
        // Commit before returning to the parent, whose task reloads the coordinator.
        changed()
    }
    /// Cleanly switches the primary gameplay from `TemplateGameplayPickerSheet`, disabling competing game sections.
    private func disableCompetingGameSections() {
        // 外部游戏 is a gameplay too: choosing any other one drops the imported game.
        draft.externalGame = nil
        for section in TemplateAdvancedDraft.gameSections where draft.advanced.enabled(section) {
            draft.advanced.set(section, "enabled", .bool(false))
        }
        for family in TemplateCreatorFamily.allCases where draft.advanced.enabled(family.rawValue) {
            draft.advanced.setCreatorEnabled(family, false)
        }
        for section in ["barter", "mixer"] where draft.advanced.enabled(section) {
            draft.advanced.set(section, "enabled", .bool(false))
        }
    }
    func selectCatalogSection(_ section: String) {
        guard canEdit, ["barter", "mixer"].contains(section) else { return }
        disableCompetingGameSections()
        if draft.advanced.value[section] == nil {
            draft.advanced.value[section] = section == "barter" ? TemplateBarterMixer.barterDefault : TemplateBarterMixer.mixerDefault
        }
        draft.advanced.set(section, "enabled", .bool(true))
        draft.validationMethod = .manual
        changed()
    }
    func selectCatalogMethod(_ method: TemplateAuthoringMethod) {
        guard canEdit else { return }
        disableCompetingGameSections()
        legacyHintMethodBinding().wrappedValue = method
        changed()
    }
    func selectCatalogGame(_ game: TemplateAdvancedGame) {
        guard canEdit else { return }
        disableCompetingGameSections()
        draft.advanced.setGameEnabled(game, true)
        if game == .dice { draft.advanced.setDiceMode("d6") }
        draft.validationMethod = .manual
        changed()
    }
    /// 外部游戏 chosen on 选择玩法; an earlier import is kept.
    func selectCatalogExternal() {
        guard canEdit else { return }
        draft.selectExternalGameplay()
        changed()
    }
    /// The import card's 完成: 外部游戏 becomes the gameplay with this game.
    func landExternalGame(_ game: TemplateExternalGameDraft.Game) {
        guard canEdit else { return }
        draft.selectExternalGameplay()
        draft.externalGame?.game = game
        changed()
    }
    func updateExternalGame(_ edit: (inout TemplateExternalGameDraft) -> Void) {
        guard canEdit, var value = draft.externalGame else { return }
        edit(&value)
        draft.externalGame = value
        changed()
    }
    func selectCatalogD20() {
        guard canEdit else { return }
        disableCompetingGameSections()
        draft.advanced.setGameEnabled(.dice, true)
        draft.advanced.setDiceMode("d20")
        draft.validationMethod = .manual
        changed()
    }
    func selectCatalogCreatorFamily(_ family: TemplateCreatorFamily, mode: String?, method: TemplateAuthoringMethod) {
        guard canEdit else { return }
        disableCompetingGameSections()
        draft.advanced.setCreatorEnabled(family, true)
        if let mode, !mode.isEmpty {
            draft.advanced.set(family.rawValue, "mode", .string(mode))
        } else if var fields = draft.advanced.value[family.rawValue]?.object {
            fields.removeValue(forKey: "mode")
            draft.advanced.value[family.rawValue] = .object(fields)
        }
        draft.validationMethod = method
        changed()
    }
    /// MP bingo `section` is empty: clear node games and do not open a settings section.
    func selectCatalogBingo() {
        guard canEdit else { return }
        disableCompetingGameSections()
        changed()
    }
    func restore() {
        retireMediaReviews()
        metadataGeneration = UUID()
        storyEditorGeneration += 1; legacyHintGeneration = UUID(); optionMediaGeneration += 1
        optionMediaIssue = nil; coordinator.restoreDraft(); draft = coordinator.draft
        resetRuleSteps(); revision += 1; reloadMediaReviews()
    }
    func discard() {
        retireMediaReviews()
        metadataGeneration = UUID()
        storyEditorGeneration += 1; legacyHintGeneration = UUID(); optionMediaGeneration += 1
        optionMediaIssue = nil; coordinator.discardLocal(); draft = coordinator.draft
        resetRuleSteps(); revision += 1; reloadMediaReviews()
    }
    func save() { guard canEdit else { return }; coordinator.change(draft); coordinator.saveLocal(); revision += 1 }
    func prepare(_ intent: TemplateAuthoringIntent) { guard canEdit else { return }; metadataGeneration = UUID(); coordinator.change(draft); coordinator.prepare(intent); review = coordinator.review; revision += 1 }
    func cancel() { coordinator.cancelReview(); review = nil; revision += 1 }
    func startConfirm(_ value: TemplateAuthoringReview) {
        guard !busy else { return }
        busy = true
        review = nil
        Task { await performConfirm(value) }
    }
    func confirm(_ value: TemplateAuthoringReview) async {
        guard !busy else { return }
        busy = true
        review = nil
        await performConfirm(value)
    }
    private func performConfirm(_ value: TemplateAuthoringReview) async {
        defer { busy = false; revision += 1 }
        await coordinator.confirm(value)
    }
    func readOriginalRequest(session: TemplateAuthoringSession, identity: TemplateAuthoringIdentity, requestID: String) async {
        guard !busy, let current = coordinator.session, TemplateAuthoringSavedResult.exactSession(current, session),
              coordinator.identity == identity, coordinator.pending?.serverRequest?.requestId == requestID,
              coordinator.canReadOriginalRequest else { return }
        busy = true; defer { busy = false; revision += 1 }
        await coordinator.readOriginalRequest()
    }
    func leave() {
        // Retained child callbacks must expire even when the same draft returns later.
        retireMediaReviews()
        metadataGeneration = UUID()
        storyEditorGeneration += 1; legacyHintGeneration = UUID(); optionMediaGeneration += 1
        coordinator.leaveScreen(); review = nil
    }
    private func retireMediaReviews() {
        mediaReviewGeneration = UUID()
        mediaReviewControllers = mediaReviewControllers.filter { $0.value != nil }
        mediaReviewControllers.forEach { $0.value?.retire() }
    }
    func mediaReferencesWillChange() { mediaReviewControllers.forEach { $0.value?.referencesWillChange() } }
    func refreshMediaReviews() { mediaReviewControllers.forEach { $0.value?.refresh() } }
    private func reloadMediaReviews() { mediaReviewControllers.forEach { $0.value?.reload() } }
    private func resetRuleSteps() {
        ruleSteps = .init(raw: draft.ruleInstructions); ruleStepIssue = nil; ruleInputRevisions = [:]
    }
    func ruleStep(_ id: UUID) -> Binding<String> {
        let bindingEpoch = epoch, bindingIdentity = draftIdentity
        return .init(get: {
            // Keep the same owner's locked review text visible; mutation still requires canEdit.
            guard self.epoch != nil, self.epoch == self.coordinator.session, self.epoch == bindingEpoch,
                  self.draftIdentity == self.coordinator.identity, self.draftIdentity == bindingIdentity,
                  self.ruleSteps.storedText == self.draft.ruleInstructions else { return "" }
            return self.ruleSteps.text(for: id) ?? ""
        }, set: { text in
            guard self.canEdit, self.epoch == bindingEpoch, self.draftIdentity == bindingIdentity,
                  self.ruleSteps.text(for: id) != nil else { return }
            self.changeRuleSteps(rejectedRowID: id) { try $0.update(id: id, text: text) }
        })
    }
    func addRuleStep() { changeRuleSteps { try $0.add() } }
    func removeRuleStep(_ id: UUID) { changeRuleSteps { try $0.remove(id: id) } }
    /// Design hand-off r1 CF-33 / CF-60: drag, the row "⋯" menu and VoiceOver share one reorder rule.
    func moveRuleSteps(fromOffsets source: IndexSet, toOffset destination: Int) {
        changeRuleSteps { try $0.move(fromOffsets: source, toOffset: destination) }
    }
    func ruleStepAction(_ action: EditorRowAction, at index: Int) {
        guard ruleSteps.rows.indices.contains(index) else { return }
        switch action {
        case .delete:
            if ruleSteps.canRemove { removeRuleStep(ruleSteps.rows[index].id) }
        case .moveUp, .moveDown:
            if let destination = EditorReorder.destination(for: action, index: index, count: ruleSteps.rows.count) {
                moveRuleSteps(fromOffsets: IndexSet(integer: index), toOffset: destination)
            }
        case .duplicate:
            break
        }
    }
    private func changeRuleSteps(rejectedRowID: UUID? = nil, _ edit: (inout TemplateAuthoringRuleSteps) throws -> Void) {
        guard canEdit, ruleSteps.storedText == draft.ruleInstructions else { return }
        do {
            var next = ruleSteps
            try edit(&next)
            ruleSteps = next; draft.ruleInstructions = next.storedText; ruleStepIssue = nil
            ruleInputRevisions = ruleInputRevisions.filter { next.text(for: $0.key) != nil }
            changed()
        } catch TemplateAuthoringRuleSteps.EditError.asciiLength {
            ruleStepIssue = "templateRules.asciiLimit"
            // Rejecting the model write alone leaves TextField's native editing buffer ahead.
            // Recreate only this control from the unchanged accepted row, never truncate source.
            if let rejectedRowID { ruleInputRevisions[rejectedRowID] = UUID() }
        } catch TemplateAuthoringRuleSteps.EditError.rowLimit {
            ruleStepIssue = "templateRules.rowLimit"
        } catch { /* Unsupported or stale rows remain unchanged. */ }
    }
    func optional(_ path: WritableKeyPath<TemplateAuthoringDraft, String?>) -> Binding<String> {
        let isMedia = path == \.questionImg || path == \.questionAudio || path == \.audioUrl
        let mediaGeneration = mediaReviewGeneration
        return .init(get: {
            if isMedia && (!self.canReadStoryDraft || self.mediaReviewGeneration != mediaGeneration) { return "" }
            return self.draft[keyPath: path] ?? ""
        }, set: {
            if isMedia {
                guard self.canEdit, self.mediaReviewGeneration == mediaGeneration else { return }
                self.mediaReferencesWillChange()
            }
            self.draft[keyPath: path] = $0.isEmpty ? nil : $0
        })
    }
    func number(_ path: WritableKeyPath<TemplateAuthoringDraft, Int?>) -> Binding<String> {
        .init(get: { self.draft[keyPath: path].map(String.init) ?? "" }, set: { self.draft[keyPath: path] = Int($0) })
    }
    func optionMedia(_ letter: TemplateChoiceOptionMedia.Letter, _ kind: TemplateChoiceOptionMedia.Kind) -> Binding<String> {
        let bindingEpoch = epoch, bindingIdentity = draftIdentity
        let bindingGeneration = optionMediaGeneration
        let mediaGeneration = mediaReviewGeneration
        return .init(get: {
            // A write-only lock must not hide this owner's unchanged media references.
            guard self.epoch != nil, self.epoch == self.coordinator.session, self.epoch == bindingEpoch,
                  self.draftIdentity == self.coordinator.identity, self.draftIdentity == bindingIdentity,
                  self.optionMediaGeneration == bindingGeneration, self.mediaReviewGeneration == mediaGeneration else { return "" }
            return self.draft.choiceOptionMedia.text(letter, kind) ?? ""
        }, set: { text in
            guard self.canEdit, self.epoch == bindingEpoch, self.draftIdentity == bindingIdentity,
                  self.optionMediaGeneration == bindingGeneration, self.mediaReviewGeneration == mediaGeneration, self.draft.validationMethod == .choice,
                  self.draft.choiceOptionMedia.isSupported else { return }
            do {
                self.mediaReferencesWillChange()
                try self.draft.setChoiceOptionMedia(letter, kind, to: text)
                self.optionMediaIssue = nil
                self.changed()
            } catch { self.optionMediaIssue = "templateAuthor.optionMedia.limit" }
        })
    }
}

/// Host within the existing navigation stack. Intro/name/edit are replacement steps.
/// CF-44 (polish-d-r1): the signed-in session's 16:9 cover upload service for the template editor, supplied by the
/// screens that hold the session (发布 tab, 我的 → 创作) so the intermediate save/launch flows need no new parameters.
struct TemplateCoverSource {
    let makeService: () -> ActivityCoverService?
    let session: () -> PublishingSession?
}
private struct TemplateCoverSourceKey: EnvironmentKey { static let defaultValue: TemplateCoverSource? = nil }
extension EnvironmentValues {
    var templateCoverSource: TemplateCoverSource? {
        get { self[TemplateCoverSourceKey.self] }
        set { self[TemplateCoverSourceKey.self] = newValue }
    }
}

@MainActor struct TemplateAuthoringView: View {
    @Environment(\.templateCoverSource) private var environmentCover
    @Environment(\.locale) private var locale
    private enum Step { case intro, name, edit }
    @StateObject private var model: TemplateAuthoringModel
    @StateObject private var media: TemplateMediaReviewController
    @State private var step: Step = .edit
    @State private var preview = false
    @State private var discard = false
    @State private var toastMessage: String?
    // Design hand-off r1 CF-44 / CF-45 / CF-17: outline, preview gate and jump-to-first-error.
    @State private var outlineCurrent: EditorOutlineSection = .gameplay
    /// MP `temp/editor-layout.js` ADVANCED_OPEN_KEY: the 高级设置 group starts folded and remembers its state per device.
    @AppStorage("cy_temp_editor_advanced_open") private var advancedOpen = false
    @State private var previewMissing = false
    @State private var pendingJump = false
    @State private var errorJumps = 0
    // CF-44 (polish-d-r1): the cover is chosen with the shared 16:9 picker/crop/upload, not typed as a URL.
    @StateObject private var cover = ActivityCoverAuthoringOwner()
    // Screens r4 (verify-r1 2.10): 题目图片 uses the same picker / crop / upload owner as the cover, with its own target.
    @StateObject private var questionImage = ActivityCoverAuthoringOwner()
    // Screens r4: C2's one delete rule (undo toast + UndoManager) for the gameplay editor's lists.
    @StateObject private var undoCenter = ProjectEditUndoCenter()
    @Environment(\.undoManager) private var undoManager
    @State private var gameplayPicker = false
    /// Where the gameplay card opens: 选择玩法, or straight on 导入游戏 from the 游戏 row.
    @State private var gameplayCardStart = TemplateExternalGameImportMachine.picker(selection: nil)
    /// Set by the card's 完成; the cover flies once the card has gone.
    @State private var pendingCoverFlight: TemplateExternalGameImportCard.Finish?
    @State private var coverFlight: TemplateExternalGameImportCard.Finish?
    @State private var coverFlightLanded = false
    @State private var gameRowCoverFrame: CGRect = .zero
    @State private var externalTryPlay = false
    @State private var addModuleSheet = false
    /// 九宫格 is selected. The live section is empty, so this is page state, not a node game.
    @State private var bingoSettings = false
    @State private var participationSheet = false
    @State private var venueSheet = false
    @State private var categorySheet = false
    @State private var categoryNames: [Int: String] = [:]
    @State private var activeModuleSheet: OptionalModuleSheet?
    @State private var showsSignIn = false

    private enum OptionalModuleSheet: String, Identifiable {
        case reward, story, voice, feedback, tools
        var id: String { rawValue }
        var title: String {
            switch self {
            case .reward: return "templateAuthor.reward"
            case .story: return "templateAuthor.module.story"
            case .voice: return "templateAuthor.module.voice"
            case .feedback: return "templateAuthor.feedback.title"
            case .tools: return "templateAuthor.module.tools"
            }
        }
    }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let makeCoverService: (() -> ActivityCoverService?)?
    private let coverSession: () -> PublishingSession?
    let sessionRevision: UInt64
    let metadataReader: (any DiscoveryReading)?
    private let onSavedDraft: ((TemplateAuthoringSavedDraft) -> Void)?
    private let canReturnSavedDraft: (TemplateAuthoringSavedDraft) -> Bool
    /// r9 C-T6b: MP temp `options.from`. index.wxml:1578 labels the primary 保存玩法 (citynode),
    /// 保存并绑定 (fabu) or 发布玩法.
    let from: String?
    private var publishLabelKey: LocalizedStringKey {
        switch from {
        case "citynode": return "fixr9.ap.template.saveGameplay"
        case "fabu": return "fixr9.ap.template.saveAndBind"
        default: return "templateAuthor.reviewPublish"
        }
    }
    init(coordinator: TemplateAuthoringCoordinator, sessionRevision: UInt64, metadataReader: (any DiscoveryReading)? = nil,
         imageSelectionApproved: @escaping () -> Bool = { false }, mediaFixtureMode: String? = nil,
         onSavedDraft: ((TemplateAuthoringSavedDraft) -> Void)? = nil,
         canReturnSavedDraft: @escaping (TemplateAuthoringSavedDraft) -> Bool = { _ in false },
         makeCoverService: (() -> ActivityCoverService?)? = nil,
         coverSession: @escaping () -> PublishingSession? = { nil },
         startsInEditor: Bool = true,
         from: String? = nil) {
        self.makeCoverService = makeCoverService; self.coverSession = coverSession
        self.from = from
        // MP `pages/publish/temp/index` lands directly on the full single-page editor form.
        _ = startsInEditor
        _step = State(initialValue: .edit)
        let value = TemplateAuthoringModel(coordinator: coordinator)
        value.mediaImageSelectionApproved = imageSelectionApproved; value.mediaFixtureMode = mediaFixtureMode
        _model = StateObject(wrappedValue: value)
        _media = StateObject(wrappedValue: .init(model: value, imageSelectionApproved: imageSelectionApproved, fixtureMode: mediaFixtureMode))
        self.sessionRevision = sessionRevision; self.metadataReader = metadataReader
        self.onSavedDraft = onSavedDraft; self.canReturnSavedDraft = canReturnSavedDraft
    }
    /// mp-publish r3: the server receipt state as player copy (no raw NOT_FOUND / RUNNING codes).
    static func receiptStateKey(_ state: String) -> String {
        switch state {
        case "COMMITTED": return "templateAuthor.receipt.state.done"
        case "REJECTED": return "templateAuthor.receipt.state.rejected"
        case "NOT_FOUND": return "templateAuthor.receipt.state.notFound"
        default: return "templateAuthor.receipt.state.running"
        }
    }
    private var outline: EditorOutline {
        EditorOutline(current: outlineCurrent, errors: EditorOutline.errors(forIssues: model.draft.publishIssues))
    }
    /// What still blocks publishing. An external game is checked by its own rule (`TemplateExternalGamePublishRoute`).
    private var editorIssues: [String] {
        guard let external = model.draft.externalGame else { return model.draft.publishIssues }
        return external.issues + model.draft.externalGamePublishIssues
    }
    private func openGameplayCard(_ start: TemplateExternalGameImportMachine) {
        gameplayCardStart = start
        gameplayPicker = true
    }
    /// 发布玩法 for an external game. LOCAL STUB: there is no server route for an external-game template yet, so a
    /// ready draft is saved on this device and the author is told it went to review.
    private func publishExternal(_ proxy: ScrollViewProxy) {
        switch TemplateExternalGamePublishRoute.route(for: model.draft) {
        case .regular:
            model.prepare(.publish)
        case .blocked(let first):
            if first.hasPrefix("templateExternalGame.") {
                errorJumps += 1
                jump(to: .gameplay, proxy)
            } else {
                jumpToFirstError(proxy)
            }
        case .submitForReview:
            model.save()
            toastMessage = appLocalized("templateExternalGame.publish.submitted", locale: locale)
        }
    }
    /// 保存草稿 for an external game: the draft (game included) is kept on this device only.
    private func saveExternalDraft() {
        model.save()
        toastMessage = appLocalized("templateExternalGame.draft.saved", locale: locale)
    }
    private func applyCatalogItem(_ item: TemplateGameplayPickerSheet.CatalogItem) {
        bingoSettings = item.payload == .themeBingo
        switch item.payload {
        case .method(let method): model.selectCatalogMethod(method)
        case .advancedGame(let game): model.selectCatalogGame(game)
        case .d20: model.selectCatalogD20()
        case .creatorFamily(let family, let mode, let method): model.selectCatalogCreatorFamily(family, mode: mode, method: method)
        case .externalGame: model.selectCatalogExternal()
        case .infoOnly: break
        case .namedSection(let section): model.selectCatalogSection(section)
        case .themeBingo: model.selectCatalogBingo()
        }
    }
    /// After the card has gone, its cover flies into the 游戏 row. Reduce Motion: the row's cover just appears.
    private func flyCoverIfNeeded() {
        guard let flight = pendingCoverFlight else { return }
        pendingCoverFlight = nil
        guard !reduceMotion, flight.coverFrame != .zero, gameRowCoverFrame != .zero else { return }
        coverFlightLanded = false
        coverFlight = flight
        Task { @MainActor in
            await Task.yield()
            withAnimation(CYMotion.morph, completionCriteria: .logicallyComplete) {
                coverFlightLanded = true
            } completion: {
                coverFlight = nil
                CYHaptic.success()
            }
        }
    }
    private func jump(to section: EditorOutlineSection, _ proxy: ScrollViewProxy) {
        outlineCurrent = section
        // MP index.js:2224: a section inside 高级设置 opens the group before the scroll, so its anchor exists.
        if [.reward, .feedback, .tools].contains(section), !advancedOpen {
            advancedOpen = true
            Task { @MainActor in
                await Task.yield()
                withAnimation(reduceMotion ? nil : CYMotion.smooth) { proxy.scrollTo(section.anchor, anchor: .top) }
            }
            return
        }
        // a11y-dt r3: Reduce Motion jumps to the section without the scroll animation.
        withAnimation(reduceMotion ? nil : CYMotion.smooth) { proxy.scrollTo(section.anchor, anchor: .top) }
    }
    private func jumpToFirstError(_ proxy: ScrollViewProxy) {
        errorJumps += 1
        let first = outline.firstError ?? .gameplay
        if first == .info, hintIssueIsFirst {
            // MP index.js:2224: 提示 sits in 高级设置, so open the group first, then scroll to the hints.
            outlineCurrent = .info
            let opening = !advancedOpen
            advancedOpen = true
            Task { @MainActor in
                if opening { await Task.yield() }
                withAnimation(reduceMotion ? nil : CYMotion.smooth) {
                    proxy.scrollTo(TemplateAuthoringAdvancedHintFields.anchor, anchor: .top)
                }
            }
            return
        }
        jump(to: first, proxy)
    }
    /// Hint-ladder keys map to the info outline item; when nothing else in info is wrong, the error is in 提示.
    private var hintIssueIsFirst: Bool {
        let issues = model.draft.publishIssues
        let hint = issues.contains { $0.hasPrefix("templateHint.") }
        let otherInfo = issues.contains { !$0.hasPrefix("templateHint.") && EditorOutline.section(forIssue: $0) == .info }
        return hint && !otherInfo
    }
    /// White/light creator palette matching MP `theme-topic-editor` (`temp` page).
    var body: some View {
        pageBody
            .cyCreatorAuthoringRoot()
            .cySheet(isPresented: $showsSignIn) { LoginView(intent: .player) }
    }
    @ViewBuilder private var pageBody: some View {
        let _ = cover.bind(read: {
            guard model.coordinator.session != nil, step == .edit else { return nil }
            return .init(session: coverSession() ?? environmentCover?.session(), target: .template(model.coordinator.identity.draftID),
                         draft: try? JSONEncoder().encode(model.draft), reference: model.draft.imgUrl ?? "", editable: model.canEdit)
        }, apply: { reference in
            guard model.canEdit else { return false }
            model.draft.imgUrl = reference; return true
        }, service: { (makeCoverService ?? environmentCover?.makeService)?() })
        let _ = questionImage.bind(read: {
            guard model.coordinator.session != nil, step == .edit else { return nil }
            return .init(session: coverSession() ?? environmentCover?.session(), target: .templateQuestionImage(model.coordinator.identity.draftID),
                         draft: try? JSONEncoder().encode(model.draft), reference: model.draft.questionImg ?? "", editable: model.canEdit)
        }, apply: { reference in
            guard model.canEdit else { return false }
            model.mediaReferencesWillChange()
            model.draft.questionImg = reference.isEmpty ? nil : reference; return true
        }, service: { (makeCoverService ?? environmentCover?.makeService)?() })
        ScrollViewReader { proxy in
        ScrollView {
            // vf 12-11 (MP temp/index.wxss:1296 `.cg-sec` margin-top 44rpx): sections stand 44rpx apart.
            LazyVStack(alignment: .leading, spacing: VFTP.rpx(44)) {
                if model.coordinator.session == nil {
                    TemplateGlassModuleCard {
                        ContentUnavailableView {
                            Label("templateAuthor.signIn", systemImage: "person.crop.circle.badge.exclamationmark")
                                .accessibilityIdentifier("templateAuthor.signIn")
                        } actions: { CYStateActions {
                            Button { showsSignIn = true } label: { Text("action.goSignIn") }
                                .buttonStyle(.cy(.primary, .l))
                        } }
                    }
                }
                restoreSection
                if model.coordinator.session != nil {
                    switch step {
                    case .intro: intro
                    case .name: name
                    case .edit: editor(proxy)
                    }
                }
                if let key = model.coordinator.messageKey, !(model.coordinator.session == nil && key == "templateAuthor.signIn") {
                    TemplateGlassModuleCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text(LocalizedStringKey(key))
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityIdentifier("templateAuthor.status")
                            // fix-1128-publish: a rejected draft / publish shows the server's reason, as the MP toast does.
                            if let reason = model.coordinator.rejectionReason {
                                Text(verbatim: reason)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .accessibilityIdentifier("templateAuthor.rejectionReason")
                            }
                        }
                    }
                }
                if let request = model.coordinator.pending?.serverRequest, let session = model.coordinator.session {
                    let identity = model.coordinator.identity
                    TemplateGlassModuleCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            #if DEBUG
                            // C-T11: the raw request id is support detail, shown in debug builds only.
                            Text(verbatim: "Request: " + request.requestId)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text3)
                                .textSelection(.enabled)
                            #endif
                            if let receipt = model.coordinator.pending?.serverReceipt {
                                Text(LocalizedStringKey(Self.receiptStateKey(receipt.state)))
                                    .cyText(.bodyMedium)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .accessibilityIdentifier("templateEditor.receiptState")
                                Text("templateAuthor.receipt.note")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            Button {
                                Task { await model.readOriginalRequest(session: session, identity: identity, requestID: request.requestId) }
                            } label: {
                                Label {
                                    Text("templateAuthor.receipt.check")
                                } icon: { Image(systemName: "arrow.clockwise") }
                                .cyText(.bodyMedium, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.link)
                            }
                            .buttonStyle(.plain)
                            .disabled(!model.coordinator.canReadOriginalRequest || model.busy)
                            .accessibilityIdentifier("templateAuthor.readOriginalRequest")
                        }
                    }
                }
                if let onSavedDraft {
                    TemplateGlassModuleCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            Text("projectNodeCreate.draftOnly", tableName: "ProjectNodeTemplateCreation")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                            if let saved = model.coordinator.savedDraft {
                                Label { Text("projectNodeCreate.saved", tableName: "ProjectNodeTemplateCreation") } icon: { Image(systemName: "checkmark.circle.fill") }
                                    .cyText(.bodyCompact, weight: .medium)
                                    .foregroundStyle(CYDS.Tone.success)
                                if model.draft.title.isEmpty {
                                    Text("projectNodeCreate.untitled", tableName: "ProjectNodeTemplateCreation")
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYDS.Tone.text)
                                } else {
                                    Text(verbatim: model.draft.title)
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                                Button { onSavedDraft(saved) } label: {
                                    Text("projectNodeCreate.return", tableName: "ProjectNodeTemplateCreation")
                                        .cyText(.bodyMedium, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.link)
                                }
                                .buttonStyle(.plain)
                                .disabled(!canReturnSavedDraft(saved))
                                .accessibilityIdentifier("projectNodeCreate.return")
                            } else if model.coordinator.locked {
                                Text("projectNodeCreate.noReceipt", tableName: "ProjectNodeTemplateCreation")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, VFTP.rpx(44))
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        // Multi-line fields (玩法规则, 成功反馈 / 失败反馈) have no return-to-dismiss: dragging the page ends editing.
        .scrollDismissesKeyboard(.interactively)
        .cyTransparentEdgeNav()
        .environment(\.configUndoCenter, undoCenter)
        .environment(\.templateMediaReviewController, media)
        .environment(\.templateQuestionImageOwner, (makeCoverService != nil || environmentCover != nil) ? questionImage : nil)
        .editorToast($undoCenter.toast)
        .navigationTitle(model.coordinator.session != nil && step == .edit ? appLocalized("templateAuthor.editNavTitle", locale: locale) : appLocalized("templateAuthor.title", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
        .cyPushedChrome(domain: .merchant)
        .toolbar {
            if model.coordinator.session != nil, step == .edit {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { model.save() } label: { Text("templateAuthor.saveLocal") }
                            .disabled(!model.canEdit)
                            .accessibilityIdentifier("templateAuthor.saveLocal")
                    } label: {
                        Label("fixr10.ap.moreActions", systemImage: "ellipsis.circle")
                    }
                    .accessibilityIdentifier("templateEditorMenu.more")
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.coordinator.session != nil, step == .edit {
                // vf 12-11 (MP temp/index.wxss:1311 `.cg-bottombar`): three equal buttons float on the page — no bar
                // fill, no hairline; only a page-colour fade (transparent → page at 58 %) behind them.
                VStack(spacing: 0) {
                    HStack(spacing: CYDS.Space.x2) {
                        // C-T5 (MP temp wxml:1479): 保存草稿 is hidden for citynode/fabu.
                        // pp6 (MP cg-bottombar order): 保存草稿 → 查看预览 → 发布.
                        if from != "citynode" && from != "fabu" {
                            Button {
                                if model.draft.externalGame != nil { saveExternalDraft() } else { model.prepare(.saveDraft) }
                            } label: {
                                Text("templateAuthor.reviewDraft")
                                    .lineLimit(1)
                            }
                            .buttonStyle(.cy(.secondary, .l))
                            .disabled(!model.canEdit || !model.draft.canSave || model.draft.validationMethod.isLocalConfigurationOnly)
                            .accessibilityIdentifier("templateAuthor.reviewDraft")
                        }
                        Button {
                            if let external = model.draft.externalGame {
                                if external.game != nil { externalTryPlay = true } else { openGameplayCard(.importing()) }
                            } else if model.draft.publishIssues.isEmpty { preview = true } else { previewMissing = true }
                        } label: {
                            // MP `<cy-btn variant="secondary">查看预览</cy-btn>`: same secondary button as 保存草稿, no icon.
                            Text("templateAuthor.r1209.preview")
                                .lineLimit(1)
                        }
                        .buttonStyle(.cy(.secondary, .l))
                        .disabled(!model.canEdit || model.draft.validationMethod == .preference)
                        .accessibilityIdentifier("templateAuthor.preview")

                        if onSavedDraft == nil {
                            // CF-17: the primary stays enabled for missing data and jumps to the first problem.
                            Button {
                                if model.draft.externalGame != nil {
                                    publishExternal(proxy)
                                } else if model.draft.publishIssues.isEmpty { model.prepare(.publish) } else { jumpToFirstError(proxy) }
                            } label: {
                                Text(publishLabelKey)
                                    .lineLimit(1)
                            }
                            .buttonStyle(.cy(.primary, .l))
                            .disabled(!model.canEdit || model.draft.validationMethod.isLocalConfigurationOnly)
                            .accessibilityIdentifier("templateAuthor.reviewPublish")
                        }
                    }
                    .padding(.horizontal, CYDS.Space.x4)
                    .padding(.top, CYDS.Space.x8)
                    .padding(.bottom, CYDS.Space.x3)
                }
                .background {
                    LinearGradient(
                        stops: [
                            .init(color: CYDS.Tone.bg.opacity(0), location: 0),
                            .init(color: CYDS.Tone.bg, location: 0.58)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
                }
            }
        }
        .onChange(of: pendingJump) { _, jumpNow in
            if jumpNow { pendingJump = false; jumpToFirstError(proxy) }
        }
        }
        .sensoryFeedback(.error, trigger: errorJumps)
        .editorSheet(isPresented: $previewMissing, family: .nodePreview) {
            EditorSheetPage(title: EditorKitText.text("editorKit.preview.missing.title"), leading: .close) {
                EditorStateView(
                    kind: .empty,
                    title: EditorKitText.text("editorKit.preview.missing.title"),
                    message: model.draft.publishIssues.sorted().first.map { Text(LocalizedStringKey($0)) },
                    actionTitle: EditorKitText.text("editorKit.preview.missing.action"),
                    accessibilityID: "editorKit.templatePreviewMissing"
                ) { previewMissing = false; pendingJump = true }
            }
            .cyCreatorAuthoringRoot()
        }
        .modifier(TemplateAuthoringExitGuard(model: model, overlaysOpen: { preview || discard || previewMissing || media.review != nil }))
        .disabled(model.busy)
        .task { model.load(); media.reload() }
        .onChange(of: model.draft) { _, _ in model.changed() }
        .onChange(of: sessionRevision) { _, _ in preview = false; step = .edit; model.load(); media.reload() }
        .onDisappear { if !cover.hasNativeSelection { cover.disappear() } }
        .onDisappear { if !questionImage.hasNativeSelection { questionImage.disappear() } }
        .onDisappear { media.retire(); model.leave() }
        .onAppear { cover.appear(active: scenePhase == .active); questionImage.appear(active: scenePhase == .active) }
        .onAppear { undoCenter.attach(undoManager) }
        .onChange(of: scenePhase) { _, phase in cover.setActive(phase == .active); questionImage.setActive(phase == .active) }
        .background { ActivityCoverLifetime(owner: cover, departure: {}).frame(width: 0, height: 0) }
        .background { RetainedImagePresenterHost(host: cover.pickerHost).frame(width: 0, height: 0) }
        .background { ActivityCoverLifetime(owner: questionImage, departure: {}).frame(width: 0, height: 0) }
        .background { RetainedImagePresenterHost(host: questionImage.pickerHost).frame(width: 0, height: 0) }
        .cySheet(isPresented: $addModuleSheet) {
            addModuleSheetContent
                .cyCreatorAuthoringRoot()
        }
        // 选择玩法 → 导入游戏 → 可以用了 in one floating card (all MP categories plus 外部游戏).
        .cyCardSheet(isPresented: $gameplayPicker, onDismiss: flyCoverIfNeeded) {
            TemplateExternalGameImportCard(
                isPresented: $gameplayPicker,
                machine: $gameplayCardStart,
                locked: !model.canEdit,
                current: model.draft.validationMethod,
                hasImportedGame: model.draft.externalGame?.game != nil,
                applyItem: { item in applyCatalogItem(item) },
                keepExternal: { model.selectCatalogExternal() },
                finish: { result in
                    model.landExternalGame(result.game)
                    pendingCoverFlight = result
                }
            )
            .cyCreatorAuthoringRoot()
        }
        .cyFullScreen(isPresented: $externalTryPlay) {
            if let external = model.draft.externalGame, let game = external.game {
                TemplateExternalGameStubPlay(game: game, passScore: external.passScore, feedback: { external.feedback(for: $0) }) { externalTryPlay = false }
                    .cyCreatorAuthoringRoot()
            }
        }
        .overlay { coverFlightOverlay }
        .cySheet(isPresented: $participationSheet) {
            participationPickerSheet
                .cyCreatorAuthoringRoot()
        }
        .cySheet(isPresented: $venueSheet) {
            venuePickerSheet
                .cyCreatorAuthoringRoot()
        }
        .cySheet(isPresented: $categorySheet) {
            TemplateCategoryInlineSheet(model: model, reader: metadataReader) { rows in
                var names: [Int: String] = [:]
                for row in rows where names[row.id] == nil { names[row.id] = row.name }
                categoryNames = names
            }
            .cyCreatorAuthoringRoot()
        }
        .cySheet(item: $activeModuleSheet) { sheet in
            optionalModuleSheetView(sheet)
                .cyCreatorAuthoringRoot()
        }
        .preference(key: TemplateAuthoringSavedResultPreferenceKey.self, value: TemplateAuthoringSavedResultObservation.capture(model: model, eligible: onSavedDraft == nil))
        .preference(key: TemplateAuthoringPublishResultPreferenceKey.self, value: TemplateAuthoringPublishResultObservation.capture(model: model, eligible: onSavedDraft == nil))
        .modifier(TemplateMediaReviewPresentation(controller: media))
        .cySheet(isPresented: $preview) {
            TemplateConfiguredRehearsalPreview(model: model) { TemplateAuthoringPreviewView(draft: model.draft) }
                .cyDomainSheet(detents: [.half, .full])
                .cyCreatorAuthoringRoot()
        }
        .cySheet(item: $model.review, onDismiss: { model.cancel() }) { value in
            NavigationStack { TemplateAuthoringReviewView(review: value, canSimulate: model.coordinator.canSimulate, canSubmit: model.coordinator.canSubmit, busy: model.busy, confirm: { model.startConfirm(value) }, cancel: { model.cancel() }) }
                .cyDomainSheet(detents: [.half, .full])
                .cyCreatorAuthoringRoot()
        }
        // G11: the discard confirm is the design-system centred modal (MP cy-modal), buttons pinned.
        .cyModalConfirm(
            isPresented: $discard,
            title: appLocalized("templateAuthor.discardQuestion", locale: locale),
            cancelTitle: appLocalized("templateAuthor.cancel", locale: locale),
            confirmTitle: appLocalized("templateAuthor.discard", locale: locale),
            isDestructive: true,
            onCancel: { discard = false },
            onConfirm: { discard = false; model.discard() }
        )
        .onChange(of: model.coordinator.messageKey) { _, key in
            if let key { toastMessage = appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale) }
        }
        .cyToast(verbatimMessage: $toastMessage)
    }
    /// The imported game's cover on its way from the card to the 游戏 row.
    @ViewBuilder private var coverFlightOverlay: some View {
        if let flight = coverFlight {
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                let frame = coverFlightLanded ? gameRowCoverFrame : flight.coverFrame
                TemplateExternalGameCover(size: frame.width)
                    .position(x: frame.midX - origin.x, y: frame.midY - origin.y)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
    @ViewBuilder private var restoreSection: some View {
        if model.coordinator.restore != .missing {
            TemplateGlassModuleCard(titleKey: "templateAuthor.restoreTitle") {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    if case .ready = model.coordinator.restore {
                        Text("templateAuthor.restoreMessage")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                        Button { model.restore(); step = .edit } label: {
                            Label("templateAuthor.restore", systemImage: "arrow.uturn.backward")
                                .cyText(.bodyMedium, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.link)
                        }
                        .buttonStyle(.plain)
                        .disabled(model.coordinator.locked)
                        .accessibilityIdentifier("templateAuthor.restore")
                    } else {
                        Text("templateAuthor.restoreFailed")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.danger)
                    }
                    Button(role: .destructive) { discard = true } label: {
                        Text("templateAuthor.discard")
                            .cyText(.bodyCompact, weight: .medium)
                            .foregroundStyle(CYDS.Tone.danger)
                    }
                    .buttonStyle(.plain)
                    .disabled(model.coordinator.locked)
                }
            }
        }
    }
    private var intro: some View {
        // Mini-program publish/template-intro: covers, value proposition, 开始创建. No explanatory rows.
        TemplateGlassModuleCard {
            TemplateAuthoringIntroExperience(model: model, reader: metadataReader, onContinue: { step = .name })
        }
    }
    private var name: some View {
        // Mini-program: naming comes right after the intro, then the editor.
        TemplateGlassModuleCard(titleKey: "templateAuthor.nameStep") {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                HStack(spacing: CYDS.Space.x2) {
                    TextField("templateAuthor.field.title", text: $model.draft.title)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .submitLabel(.continue)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x3)
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        .accessibilityIdentifier("templateAuthor.field.title")
                    TemplateBasicFieldClearButton(model: model, field: .title)
                }
                Button { step = .edit } label: {
                    Text("templateAuthor.continue")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
                .disabled(!model.draft.canSave || !model.canEdit)
                .accessibilityIdentifier("templateAuthor.continue")
            }
        }
    }

    private enum QuickParticipationMode: String, CaseIterable, Identifiable {
        case direct = "templateAuthor.participation.direct"
        case scan = "templateAuthor.participation.scan"
        case gps = "templateAuthor.participation.gps"
        var id: String { rawValue }
        /// MP r5-editor.js PARTICIPATION labels (直接参与 / 定位到达 / 扫码参与), shown in the 参与方式 field.
        var mpLabel: LocalizedStringKey {
            switch self {
            case .direct: return "vfTP.templateEditor.join.direct"
            case .scan: return "templateAuthor.r1209.join.scan"
            case .gps: return "vfTP.templateEditor.join.gps"
            }
        }
        var subtitle: String {
            switch self {
            case .direct: return "templateAuthor.participation.direct.subtitle"
            case .scan: return "templateAuthor.participation.scan.subtitle"
            case .gps: return "templateAuthor.participation.gps.subtitle"
            }
        }
        var systemImage: String {
            switch self {
            case .direct: return "checkmark.circle"
            case .scan: return "qrcode.viewfinder"
            case .gps: return "location.circle"
            }
        }
    }

    private var activeParticipationMode: QuickParticipationMode {
        if model.draft.advanced.enabled("scan") || model.draft.validationMethod == .scan { return .scan }
        if model.draft.validationMethod == .gps { return .gps }
        return .direct
    }

    private func setParticipationMode(_ mode: QuickParticipationMode) {
        guard model.canEdit else { return }
        let hasActiveGameplay = !model.draft.advanced.enabledGames.isEmpty ||
            !model.draft.advanced.enabledCreatorFamilies.filter({ $0 != .scan }).isEmpty
        switch mode {
        case .direct:
            if model.draft.validationMethod == .gps || model.draft.validationMethod == .scan {
                model.draft.validationMethod = .manual
            }
            if model.draft.advanced.enabled("scan") {
                model.draft.advanced.setCreatorEnabled(.scan, false)
            }
        case .gps:
            if !hasActiveGameplay {
                model.draft.validationMethod = .gps
            }
            if model.draft.advanced.enabled("scan") {
                model.draft.advanced.setCreatorEnabled(.scan, false)
            }
        case .scan:
            model.draft.advanced.setCreatorEnabled(.scan, true)
            if !hasActiveGameplay {
                model.draft.validationMethod = .scan
            }
        }
        model.changed()
    }

    private var venueDisplayText: String {
        guard let raw = model.draft.usageLocation, !raw.isEmpty else { return locale.pick("请选择", "Select") }
        if let preset = TemplateVenuePreset(storedValue: raw) {
            return appLocalized(String.LocalizationValue(stringLiteral: preset.labelKey), locale: locale)
        }
        return raw
    }

    private var selectedCategoryIDs: [Int] {
        let selection = TemplateMetadataCategorySelection(raw: model.draft.activityCategoryids)
        return selection.isSupported ? selection.selectedIDs : []
    }

    private func removeCategoryID(_ id: Int) {
        guard model.canEdit else { return }
        var selection = TemplateMetadataCategorySelection(raw: model.draft.activityCategoryids)
        guard selection.isSupported else { return }
        selection.toggle(id)
        model.draft.activityCategoryids = selection.savedValue
        model.changed()
    }

    private var hasOutcomeFeedbackConfigured: Bool {
        TemplateR5Authoring.rows(model.draft.advanced).contains {
            TemplateAuthoringOutcomeFeedbackSection.hasContent($0.value)
        }
    }

    private var hasToolsConfigured: Bool {
        // 外部游戏 keeps its 存档/震动, 适合年龄 and 所需材料 in this sheet.
        model.draft.externalGame != nil
            || model.draft.advanced.enabled("timer")
            || model.draft.advanced.hasRootAuthoringConfiguration
            || !TemplateCreatorAnswerRules.families(model.draft.advanced).isEmpty
            || !(model.draft.hint1 ?? "").isEmpty
            || !(model.draft.hint2 ?? "").isEmpty
            || !(model.draft.answerReveal ?? "").isEmpty
    }

    /// pp6 — Mini-Program `pages/publish/temp/index.wxml` single-page order (owner final 2026-11-19):
    /// 1. `玩法模块`: 玩法 (core card with inline 玩法设置) → 参与方式 → 结果反馈
    /// 2. `玩法规则` white card
    /// 3. Hero Cover + Title unified white card (`cg-hero`)
    /// 4. `模板信息` white card (hidden when `from == "fabu"`)
    /// 5. `高级设置` fold (完成奖励 · 剧情 · 语音 · 工具与高级设置), open state kept per device
    /// 6. Empty state 「还没有添加玩法模块」 or the 添加模块 row
    @ViewBuilder private func editor(_ proxy: ScrollViewProxy) -> some View {
        let activeCatalog = TemplateGameplayPickerSheet.activeItem(for: model.draft)
        Group {
            // 1. `玩法模块` Section (玩法 → 参与方式 → 结果反馈)
            gameplayModulesSection(activeCatalog: activeCatalog)
                .id(EditorOutlineSection.gameplay.anchor)

            // 2. 玩法规则 card + 3. the cover + title card 24rpx under it (MP `.cg-hero` margin-top --cy-space-3).
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ruleStepsCard
                .id(EditorOutlineSection.rules.anchor)

            // 3. Hero Cover + Title Unified White Card (`cg-hero`)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                TemplateAuthoringCoverHeader(
                    imageURL: model.draft.imgUrl,
                    title: $model.draft.title,
                    editable: model.canEdit,
                    defaultCover: TemplateInteractionDefaultCover.image(title: model.draft.title, advanced: model.draft.advanced),
                    showsTitleField: true,
                    onTapCover: {
                        if makeCoverService != nil || environmentCover != nil {
                            cover.openAction()()
                        }
                    },
                    onClearCover: {
                        guard model.canEdit else { return }
                        model.draft.imgUrl = nil
                        model.changed()
                    }
                )
                if (makeCoverService != nil || environmentCover != nil) && cover.isOpen {
                    TemplateGlassModuleCard {
                        ActivityCoverAuthoringSection(owner: cover, kind: .template)
                            .accessibilityIdentifier("templateCover.section")
                    }
                }
            }
            .id(EditorOutlineSection.info.anchor)
            }

            // 4. `| 模板信息` White Card (MP temp/index.wxml:84 `wx:if="{{from !== 'fabu'}}"`)
            if from != "fabu" {
                templateInfoCard
            }

            // 5. `高级设置` fold (MP temp/index.wxml cg-sec--fold, editor-layout.js ADVANCED_OPEN_KEY)
            pp6AdvancedGroup

            // 6. Empty state / 添加模块 (MP temp/index.wxml: last in the scroll, after 高级设置)
            pp6AddModuleFooter

            #if DEBUG
            TemplateGlassModuleCard(titleVerbatim: String(localized: LocalizedStringResource("templateMedia.title", defaultValue: "Media", locale: locale))) {
                TemplateMediaReviewFields(controller: media)
            }
            #endif

            if !editorIssues.isEmpty {
                TemplateGlassModuleCard(titleKey: "templateAuthor.validationTitle") {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        ForEach(Array(Set(editorIssues)).sorted(), id: \.self) { key in
                            Label {
                                if key.contains(".") { Text(LocalizedStringKey(key)) } else { Text(verbatim: key) }
                            } icon: {
                                Image(systemName: "exclamationmark.circle")
                            }
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.danger)
                        }
                    }
                }
            }

            if model.draft.validationMethod.isLocalConfigurationOnly {
                TemplateGlassModuleCard {
                    Label("templateAuthor.localConfigurationOnly", systemImage: "info.circle")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
        }
        .disabled(!model.canEdit)
    }

    // MARK: - 2. 模板信息 White Card

    private var templateInfoCard: some View {
        let descriptionBinding = Binding(
            get: { model.draft.description },
            set: { model.draft.description = EditorCounter.clamp($0, limit: 30) }
        )
        let fieldShape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        // vf 12-11 (MP temp/index.wxml:1349-1400): 「模板信息」 outside the card; inside, 20rpx-padded fields split by
        // hairlines in MP order — 玩法看点 → 商铺类型 → 玩法类别 → 「先保存为我的玩法」. 所需材料 moved to 高级设置.
        return TemplateEditorSectionVF(titleKey: "templateAuthor.r1209.templateInfo") {
        TemplateGlassModuleCard {
            VStack(alignment: .leading, spacing: 0) {
                // 玩法看点 * + 0/30 counter + 128rpx textarea (MP `.cg-textarea.sm`)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack(alignment: .firstTextBaseline) {
                        HStack(spacing: CYDS.Space.x1) {
                            Text("templateAuthor.r1209.highlights")
                                .cyText(.body, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text)
                            Text(verbatim: "*")
                                .cyText(.body, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.danger)
                                .accessibilityHidden(true)
                        }
                        Spacer(minLength: 0)
                        Text(verbatim: "\(model.draft.description.count)/30")
                            .cyText(.label)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text3)
                    }

                    TextField(
                        text: descriptionBinding,
                        prompt: Text("templateAuthor.prompt.description").foregroundStyle(CYDS.Tone.text3),
                        axis: .vertical
                    ) {
                        Text("templateAuthor.field.description")
                    }
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(3...5)
                    .padding(.horizontal, VFTP.rpx(26))
                    .padding(.vertical, VFTP.rpx(22))
                    .frame(minHeight: VFTP.rpx(128), alignment: .topLeading)
                    .background(CYDS.Tone.raised, in: fieldShape)
                    .overlay(fieldShape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
                    .accessibilityIdentifier("templateAuthor.field.description")

                    if model.draft.publishIssues.contains("templateAuthor.validation.descriptionLength") {
                        Text("templateAuthor.validation.descriptionLength")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.danger)
                    }
                }
                .padding(.vertical, VFTP.rpx(20))

                Divider()

                // 商铺类型 (MP `.cg-pick`: 88rpx, radius md, caret down)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("templateAuthor.r1209.venueType")
                        .cyText(.body, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                    Button { venueSheet = true } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Text(verbatim: venueDisplayText)
                                .cyText(.body)
                                .foregroundStyle((model.draft.usageLocation?.isEmpty == false) ? CYDS.Tone.text : CYDS.Tone.text3)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.down")
                                .cyText(.label, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, VFTP.rpx(28))
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                        .background(CYDS.Tone.raised, in: fieldShape)
                        .overlay(fieldShape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.canEdit || model.busy || model.coordinator.review != nil)
                    .accessibilityIdentifier("templateVenue.open")
                }
                .padding(.vertical, VFTP.rpx(20))

                Divider()

                // 玩法类别 * — wrapping 48rpx solid chips (caption 600, no border) + dashed 「＋ 添加类别」 (MP `.cg-cat-chips`)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack(spacing: CYDS.Space.x1) {
                        Text("templateAuthor.r1209.categories")
                            .cyText(.body, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(verbatim: "*")
                            .cyText(.body, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.danger)
                            .accessibilityHidden(true)
                    }

                    TemplateChipFlow(spacing: VFTP.rpx(12)) {
                        ForEach(selectedCategoryIDs, id: \.self) { id in
                            HStack(spacing: CYDS.Space.x1) {
                                if let name = categoryNames[id] {
                                    Text(verbatim: name)
                                        .cyText(.caption, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.text)
                                } else {
                                    Text("templateAuthor.r1209.categoryNumber \(id)")
                                        .cyText(.caption, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                                Button { removeCategoryID(id) } label: {
                                    Image(systemName: "xmark")
                                        .cyText(.micro, weight: .bold)
                                        .foregroundStyle(CYDS.Tone.text3)
                                        .frame(width: VFTP.rpx(28), height: VFTP.rpx(28))
                                        .contentShape(Rectangle().inset(by: -VFTP.rpx(20)))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("templateAuthor.r1209.removeCategory"))
                            }
                            .padding(.leading, VFTP.rpx(20))
                            .padding(.trailing, CYDS.Space.x1)
                            .frame(minHeight: VFTP.rpx(48))
                            .background(CYDS.Tone.raised, in: Capsule())
                        }

                        Button { categorySheet = true } label: {
                            HStack(spacing: CYDS.Space.x1) {
                                Image(systemName: "plus")
                                    .cyText(.label, weight: .semibold)
                                Text("templateAuthor.r1209.addCategory")
                                    .cyText(.label, weight: .semibold)
                            }
                            .foregroundStyle(CYDS.Tone.text3)
                            .padding(.horizontal, CYDS.Space.x3)
                            .frame(minHeight: CYDS.Size.button)
                            .overlay(
                                RoundedRectangle(cornerRadius: VFTP.rpx(22), style: .continuous)
                                    .strokeBorder(CYDS.Tone.text3.opacity(0.5), style: StrokeStyle(lineWidth: VFTP.rpx(3), dash: [VFTP.rpx(8), VFTP.rpx(6)]))
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("templateMetadata.open.categories")
                    }
                }
                .padding(.vertical, VFTP.rpx(20))

                // MP `.cg-sq-row`: a 2rpx line, 24rpx in, then 「先保存为我的玩法」 (body 700).
                Divider()
                    .padding(.top, VFTP.rpx(12))
                Text("vfTP.templateEditor.saveAsMine")
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.top, CYDS.Space.x3)
            }
        }
        }
    }

    // MARK: - 3. 玩法规则 White Card

    private var ruleStepsCard: some View {
        // vf 12-11 (MP temp/index.wxml:1299): 「玩法规则*」 is the section title outside the card.
        TemplateEditorSectionVF(titleKey: "templateAuthor.r1209.gameRules", required: true) {
        TemplateGlassModuleCard {
            VStack(alignment: .leading, spacing: 0) {
                if !model.ruleSteps.isEditable {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        Text("templateRules.historical")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("templateRules.historical")
                        Text(verbatim: model.ruleSteps.storedText ?? "")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("templateRules.original")
                    }
                } else {
                    let count = model.ruleSteps.rows.count
                    // MP `.cg-steps` / `.cg-step` (temp/index.wxss:1019-1064): 20rpx between steps; a 44rpx number dot
                    // outside the field (23rpx bold, 22rpx down); the field is a 16rpx-radius box with a 2rpx line.
                    VStack(spacing: VFTP.rpx(20)) {
                        ForEach(Array(model.ruleSteps.rows.enumerated()), id: \.element.id) { index, row in
                            HStack(alignment: .top, spacing: VFTP.rpx(20)) {
                                Text(verbatim: "\(index + 1)")
                                    .cyText(.micro, weight: .bold)
                                    .monospacedDigit()
                                    .foregroundStyle(CYDS.Tone.onAccent)
                                    .frame(width: VFTP.rpx(44), height: VFTP.rpx(44))
                                    .background(CYDS.Tone.accent, in: Circle())
                                    .padding(.top, VFTP.rpx(22))
                                    .accessibilityHidden(true)

                                HStack(alignment: .top, spacing: CYDS.Space.x2) {
                                    TextField(
                                        text: model.ruleStep(row.id),
                                        prompt: Text("templateRules.stepPrompt \(index + 1)").foregroundStyle(CYDS.Tone.text3),
                                        axis: .vertical
                                    ) {
                                        Text("templateRules.prompt")
                                    }
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .lineLimit(1...5)
                                    .accessibilityIdentifier("templateRules.input.\(index)")
                                    .accessibilityLabel(Text("templateRules.stepNumber \(index + 1)"))

                                    if model.ruleSteps.canRemove {
                                        Button { model.removeRuleStep(row.id) } label: {
                                            Image(systemName: "xmark")
                                                .cyText(.label, weight: .semibold)
                                                .foregroundStyle(CYDS.Tone.text3)
                                                .frame(width: VFTP.rpx(44), height: VFTP.rpx(44))
                                                // 44pt hit area without growing the field (MP: 44px hot zone).
                                                .contentShape(Rectangle().inset(by: -VFTP.rpx(22)))
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("templateRules.remove.\(index)")
                                        .accessibilityLabel(Text("templateRules.removeNumber \(index + 1)"))
                                    }
                                }
                                .padding(.horizontal, VFTP.rpx(22))
                                .padding(.vertical, VFTP.rpx(20))
                                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: VFTP.rpx(16), style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: VFTP.rpx(16), style: .continuous)
                                        .strokeBorder(CYDS.Tone.hairline, lineWidth: VFTP.rpx(2))
                                )
                            }
                            .editorReorderAccessibility(index: index, count: count) { model.ruleStepAction($0, at: index) }
                        }
                    }

                    // MP `.cg-step-add`: 「＋ 添加一步」 centred in a dashed 16rpx box, 20rpx below, 64rpx in from the left
                    // (lined up with the fields), 22rpx padding, 27rpx secondary text.
                    Button { model.addRuleStep() } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Image(systemName: "plus")
                                .cyText(.label, weight: .semibold)
                            Text("templateRules.add")
                                .cyText(.body)
                        }
                        .foregroundStyle(CYDS.Tone.text3)
                        .frame(maxWidth: .infinity)
                        .padding(VFTP.rpx(22))
                        .overlay(
                            RoundedRectangle(cornerRadius: VFTP.rpx(16), style: .continuous)
                                .strokeBorder(CYDS.Tone.text3.opacity(0.5), style: StrokeStyle(lineWidth: VFTP.rpx(2), dash: [VFTP.rpx(8), VFTP.rpx(6)]))
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, VFTP.rpx(20))
                    .padding(.leading, VFTP.rpx(64))
                    .disabled(!model.ruleSteps.canAdd || count >= TemplateAuthoringRuleSteps.maximumRows)
                    .accessibilityIdentifier("templateRules.add")
                }

                if let key = model.ruleStepIssue {
                    Text(LocalizedStringKey(key))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.danger)
                        .padding(.top, VFTP.rpx(12))
                        .accessibilityIdentifier("templateRules.issue")
                }
            }
        }
        }
    }

    // MARK: - 4. 玩法模块 Section

    /// 九宫格 is the chosen gameplay and no node section is open.
    private var bingoSelected: Bool {
        bingoSettings && model.draft.externalGame == nil && model.draft.advanced.enabledGames.isEmpty && model.draft.advanced.enabledCreatorFamilies.isEmpty
    }

    /// `moduleList.length === 0`. A new template already includes 玩法 and 完成奖励, so this card stays hidden until those are off.
    private var gameplayModulesEmpty: Bool {
        !model.draft.finishEnabled && !model.draft.rewardEnabled && !model.draft.storyEnabled && !model.draft.voiceEnabled
    }

    private var addModuleSheetContent: some View {
        NavigationStack {
            ScrollView {
                // vf 12-11 (MP `.cg-sheet-list`): module cards 20rpx apart; 「全部模块已添加」 centred, secondary.
                VStack(alignment: .leading, spacing: VFTP.rpx(20)) {
                    if model.draft.finishEnabled && model.draft.rewardEnabled {
                        Text("templateAuthor.r1209.allModulesAdded")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text3)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, CYDS.Space.x6)
                    }
                    if !model.draft.finishEnabled {
                        addModuleCard(title: appLocalized("templateAuthor.finish", locale: locale), detail: "") { model.draft.finishEnabled = true }
                    }
                    if !model.draft.rewardEnabled {
                        addModuleCard(title: appLocalized("templateAuthor.reward", locale: locale), detail: appLocalized("templateAuthor.addModule.rewardDetail", locale: locale)) { model.draft.rewardEnabled = true }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyTransparentEdgeNav()
            .navigationTitle(Text(verbatim: locale.pick("添加模块", "Add a module")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { addModuleSheet = false } label: { Text("templateAuthor.r1209.leave") }
                        .accessibilityLabel(Text("templateAuthor.addModule.leave.a11y"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { addModuleSheet = false } label: { Text("templateAuthor.r1209.done") }
                        .accessibilityLabel(Text("templateAuthor.addModule.done.a11y"))
                }
            }
        }
        .cySheet()
    }

    private func addModuleCard(title: String, detail: String, add: @escaping () -> Void) -> some View {
        Button(action: add) {
            // MP `.cg-sheet-card`: 28rpx padding, radius lg, card fill + hairline; name body 700, description label
            // secondary 6rpx under it; a secondary ＋ at the right.
            HStack(spacing: VFTP.rpx(26)) {
                VStack(alignment: .leading, spacing: VFTP.rpx(6)) {
                    Text(verbatim: title)
                        .cyText(.body, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                    if !detail.isEmpty {
                        Text(verbatim: detail)
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .cyText(.cardTitle, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .padding(VFTP.rpx(28))
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous).strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private func gameplayModulesSection(activeCatalog: TemplateGameplayPickerSheet.CatalogItem) -> some View {
        // vf 12-11 (MP temp/index.wxml:85-125): no 「玩法模块」 heading; 玩法 and 参与方式 are section titles outside
        // their cards (`.cg-sec`), shown while the 玩法 module is on; 「移除」 sits at the right of 玩法.
        VStack(alignment: .leading, spacing: VFTP.rpx(44)) {
            if model.draft.advanced.enabled("barter") || model.draft.advanced.enabled("mixer") {
                TemplateBarterMixerCard(model: model)
            }

            if model.draft.finishEnabled {
            // 4a. Core Gameplay White Card (pp6: MP 玩法 comes first, then 参与方式) (selected game + inline config)
            TemplateEditorSectionVF(
                titleKey: "templateAuthor.r1209.gameplay",
                actionKey: "club.channel.remove",
                actionLabel: "vfTP.templateEditor.removeGameplay.a11y",
                actionID: "templateAuthor.removeGameplay",
                action: { if model.canEdit { model.draft.finishEnabled = false } }
            ) {
            TemplateGlassModuleCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    if model.draft.finishEnabled {
                        // MP `.cg-r5-row`: 76rpx icon tile (radius md) · game name (body 600) · 「更换」 pill (64rpx).
                        HStack(spacing: VFTP.rpx(20)) {
                            Group {
                                if bingoSelected { Image(systemName: "square.grid.3x3") } else { Image(systemName: activeCatalog.systemImage) }
                            }
                                .cyText(.cardTitle, weight: .medium)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(width: VFTP.rpx(76), height: VFTP.rpx(76))
                                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                                .accessibilityHidden(true)

                            Text(LocalizedStringKey(bingoSelected ? "templateAuthor.bingo.title" : activeCatalog.title))
                                .cyText(.body, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text)

                            Spacer(minLength: CYDS.Space.x2)

                            Button { openGameplayCard(.picker(selection: bingoSelected ? "bingo" : activeCatalog.id)) } label: {
                                Text("templateAuthor.r1209.change")
                                    .cyText(.label, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .frame(minHeight: CYDS.Size.chip)
                                    .background(CYDS.Tone.raised, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("templateAuthor.method")
                        }

                        if let external = model.draft.externalGame {
                            Divider()
                                .overlay(CYDS.Tone.hairline.opacity(0.35))
                            TemplateExternalGameplaySection(
                                external: external,
                                editable: model.canEdit,
                                coverHidden: coverFlight != nil,
                                setPassScore: { score in model.updateExternalGame { $0.passScore = score } },
                                importGame: { openGameplayCard(.importing()) },
                                tryPlay: { externalTryPlay = true },
                                setFeedbackOn: { outcome, on in model.updateExternalGame { $0.setFeedback(outcome, on: on) } },
                                setFeedbackText: { outcome, text in model.updateExternalGame { $0.setFeedbackText(outcome, text) } },
                                coverFrame: { gameRowCoverFrame = $0 }
                            )
                        }
                        // Inline selected game config parameters directly inside the core card
                        ForEach(model.draft.advanced.enabledGames) { activeGame in
                            Divider()
                                .overlay(CYDS.Tone.hairline.opacity(0.35))
                            TemplateAdvancedGameConfigurationView(model: model, game: activeGame, embedded: true)
                        }
                        ForEach(model.draft.advanced.enabledCreatorFamilies) { activeFamily in
                            Divider()
                                .overlay(CYDS.Tone.hairline.opacity(0.35))
                            TemplateCreatorConfigurationView(model: model, family: activeFamily, embedded: true)
                        }
                        if bingoSelected {
                            Divider()
                                .overlay(CYDS.Tone.hairline.opacity(0.35))
                            Text("templateAuthor.bingo.settings")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityIdentifier("templateAuthor.bingoSettings")
                        } else if model.draft.externalGame == nil && model.draft.advanced.enabledGames.isEmpty && model.draft.advanced.enabledCreatorFamilies.isEmpty {
                            Divider()
                                .overlay(CYDS.Tone.hairline.opacity(0.35))
                            TemplateAuthoringCompletionFields(model: model)
                        }
                    }
                }
            }
            }

            // 4b. 参与方式 (MP temp/index.wxml:107-125): section title outside, the card holds one `.cg-pick` field
            // (88rpx, radius md, caret down) showing the chosen way; 扫码参与 adds its reply settings below.
            TemplateEditorSectionVF(titleKey: "fixr9.ap.template.participation") {
            TemplateGlassModuleCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Button { participationSheet = true } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Text(activeParticipationMode.mpLabel)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: CYDS.Space.x2)
                            Image(systemName: "chevron.down")
                                .cyText(.label, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, VFTP.rpx(28))
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("vfTP.templateEditor.participation.a11y"))
                    .accessibilityValue(Text(activeParticipationMode.mpLabel))
                    .accessibilityIdentifier("templateAuthor.participation")

                    if activeParticipationMode == .scan {
                        Divider()
                            .overlay(CYDS.Tone.hairline.opacity(0.35))
                        TemplateAuthoringGapRound4Section(model: model, part: .participation)
                    }
                }
            }
            }
            }

            // pp6: 结果反馈 follows 玩法 / 参与方式 in the MP order, ahead of 玩法规则 (it is not in 高级设置).
            // vf 12-11 (MP temp/index.wxml:1177): 「结果反馈」 is a section title outside the card.
            TemplateEditorSectionVF(titleKey: "templateAuthor.r1209.module.feedback") {
            TemplateGlassModuleCard {
                optionalModuleRow(
                    sheet: .feedback,
                    icon: "bubble.left.and.bubble.right",
                    title: OptionalModuleSheet.feedback.title,
                    isOn: hasOutcomeFeedbackConfigured
                )
            }
            }
        }
    }

    /// pp6 (MP temp/index.wxml `cg-sec--fold` 高级设置): one fold for the optional modules — 完成奖励 · 剧情 · 语音 ·
    /// 工具与高级设置. Its open state is the per-device `advancedOpen` the error jump already opens.
    private var pp6AdvancedGroup: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            TemplateAuthoringAdvancedGroupHeader(isExpanded: $advancedOpen)
            if advancedOpen {
                // pq-publish (MP temp/index.wxml:1404-1420, owner 2026-11-19): the group opens on its own fields —
                // 作答规则 then 提示 — inline, not behind the 工具与高级设置 row. The error jump scrolls to the hint anchor
                // here. An external game shows its own settings in their place.
                if model.draft.externalGame != nil {
                    TemplateExternalGameAdvancedFields(model: model)
                } else {
                    TemplateAuthoringAnswerRuleFields(model: model)
                    TemplateAuthoringAdvancedHintFields(model: model)
                }
                TemplateGlassModuleCard {
                    VStack(alignment: .leading, spacing: 0) {
                        optionalModuleRow(
                            sheet: .reward,
                            icon: "gift",
                            title: OptionalModuleSheet.reward.title,
                            isOn: model.draft.rewardEnabled
                        )
                        Divider().overlay(CYDS.Tone.hairline.opacity(0.35))
                        optionalModuleRow(
                            sheet: .story,
                            icon: "book.pages",
                            title: OptionalModuleSheet.story.title,
                            isOn: model.draft.storyEnabled
                        )
                        Divider().overlay(CYDS.Tone.hairline.opacity(0.35))
                        optionalModuleRow(
                            sheet: .voice,
                            icon: "waveform",
                            title: OptionalModuleSheet.voice.title,
                            isOn: model.draft.voiceEnabled
                        )
                        Divider().overlay(CYDS.Tone.hairline.opacity(0.35))
                        optionalModuleRow(
                            sheet: .tools,
                            icon: "wrench.and.screwdriver",
                            title: OptionalModuleSheet.tools.title,
                            isOn: hasToolsConfigured
                        )
                    }
                }
                .id(EditorOutlineSection.tools.anchor)
                // vf 12-11 (MP temp/index.wxml:1555-1560): 所需材料 is the last field of 高级设置 — a label (24rpx 600)
                // over an 88rpx input. 外部游戏 keeps it in its own settings above.
                if model.draft.externalGame == nil {
                    TemplateGlassModuleCard {
                        VStack(alignment: .leading, spacing: VFTP.rpx(14)) {
                            Text("templateAuthor.r1209.materials")
                                .cyText(.label, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                            TextField(
                                text: model.optional(\.requiredMaterials),
                                prompt: Text("templateAuthor.prompt.requiredMaterials").foregroundStyle(CYDS.Tone.text3)
                            ) {
                                Text("templateAuthor.field.requiredMaterials")
                            }
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .padding(.horizontal, VFTP.rpx(26))
                            .frame(minHeight: CYDS.Size.button)
                            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                            .accessibilityIdentifier("templateAuthor.field.requiredMaterials")
                        }
                    }
                }
            }
        }
    }

    /// pp6 (MP temp/index.wxml, end of the scroll): 「还没有添加玩法模块」 + 添加模块 when no module is on, else a
    /// 添加模块 row while a module can still be added.
    @ViewBuilder private var pp6AddModuleFooter: some View {
        if gameplayModulesEmpty {
            TemplateGlassModuleCard {
                // MP `<cy-empty title="还没有添加玩法模块" cta="添加模块">` in a card: centred title over its button.
                VStack(spacing: CYDS.Space.x3) {
                    Text("templateAuthor.modules.empty")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                    Button { addModuleSheet = true } label: { Text("templateAuthor.modules.add") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("templateAuthor.emptyModules")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CYDS.Space.x6)
            }
        } else if !model.draft.finishEnabled || !model.draft.rewardEnabled {
            // vf 12-11 (MP `.cg-addmod`, temp/index.wxss:450): card-coloured row with a 3rpx dashed line, radius lg,
            // 28rpx padding, 「＋ 添加模块」 centred in the info blue, body 700.
            let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            Button { addModuleSheet = true } label: {
                Label("templateModules.add", systemImage: "plus")
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(CYDS.Tone.info)
                    .frame(maxWidth: .infinity)
                    .padding(VFTP.rpx(28))
                    .background(CYDS.Tone.card, in: shape)
                    .overlay(shape.strokeBorder(CYDS.Tone.text3.opacity(0.5), style: StrokeStyle(lineWidth: VFTP.rpx(3), dash: [VFTP.rpx(8), VFTP.rpx(6)])))
                    .contentShape(shape)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("templateAuthor.addModule")
        }
    }

    private func optionalModuleRow(sheet: OptionalModuleSheet, icon: String, title: String, isOn: Bool) -> some View {
        // vf 12-11 (MP `.cg-r5-row`, temp/index.wxss:1133-1143): title (body 600) over a one-line summary (label,
        // secondary), then a 「配置 ›」 pill (64rpx, surface-subtle); 88rpx row with 16rpx vertical padding.
        Button { activeModuleSheet = sheet } label: {
            HStack(spacing: VFTP.rpx(20)) {
                VStack(alignment: .leading, spacing: VFTP.rpx(4)) {
                    Text(LocalizedStringKey(title))
                        .cyText(.body, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                    Text(LocalizedStringKey(isOn ? "templateAuthor.r1209.on" : "templateAuthor.r1209.off"))
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text3)
                }

                Spacer(minLength: CYDS.Space.x2)

                HStack(spacing: VFTP.rpx(4)) {
                    Text("mpPublish.bingo.configure")
                        .cyText(.label, weight: .semibold)
                    Image(systemName: "chevron.right")
                        .cyText(.micro, weight: .semibold)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CYDS.Tone.text)
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.chip)
                .background(CYDS.Tone.raised, in: Capsule())
            }
            .padding(.vertical, CYDS.Space.x2)
            .frame(minHeight: CYDS.Size.button)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("templateAuthor.module." + sheet.rawValue)
    }

    // MARK: - Light Popup Sheets

    private var participationPickerSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CYDS.Space.x3) {
                    ForEach(QuickParticipationMode.allCases) { mode in
                        let selected = activeParticipationMode == mode
                        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        Button {
                            setParticipationMode(mode)
                            participationSheet = false
                        } label: {
                            HStack(spacing: CYDS.Space.x3) {
                                Image(systemName: mode.systemImage)
                                    .cyText(.cardTitle, weight: .semibold)
                                    .foregroundStyle(selected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                                    .frame(width: 40, height: 40)
                                    .background(selected ? CYDS.Tone.accent : CYDS.Tone.raised, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mode.mpLabel)
                                        .cyText(.bodyMedium, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.text)
                                    Text(LocalizedStringKey(mode.subtitle))
                                        .cyText(.caption)
                                        .foregroundStyle(CYDS.Tone.text2)
                                }
                                Spacer(minLength: 0)
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYDS.Tone.accent)
                                }
                            }
                            .padding(CYDS.Space.x4)
                            .background(CYDS.Tone.card, in: shape)
                            .overlay(
                                shape.strokeBorder(
                                    selected ? CYDS.Tone.accent : CYDS.Tone.hairline.opacity(0.35),
                                    lineWidth: selected ? 1.5 : CYDS.Size.hairline
                                )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x6)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle(Text(verbatim: locale.pick("玩家怎么参与", "How players join")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { participationSheet = false } label: {
                        Text("templateAuthor.close")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var venuePickerSheet: some View {
        NavigationStack {
            List {
                ForEach(TemplateVenuePreset.allCases) { preset in
                    let isSelected = model.draft.usageLocation == preset.storedValue
                    Button {
                        if model.canEdit {
                            model.draft.usageLocation = preset.storedValue
                            model.changed()
                        }
                        venueSheet = false
                    } label: {
                        HStack {
                            Text(LocalizedStringKey(preset.labelKey))
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(CYDS.Tone.accent)
                            }
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(CYDS.Tone.card)
                    .accessibilityIdentifier("templateVenue.option." + preset.id)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle("templateAuthor.field.usageLocation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("templateAuthor.cancel") { venueSheet = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func optionalModuleSheetView(_ sheet: OptionalModuleSheet) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    switch sheet {
                    case .reward:
                        TemplateAuthoringRewardCardView(model: model)
                    case .story:
                        TemplateAuthoringStoryCardView(model: model)
                    case .voice:
                        TemplateAuthoringVoiceCardView(model: model)
                    case .feedback:
                        TemplateAuthoringOutcomeFeedbackSection(model: model)
                        TemplateAuthoringGapRound4Section(model: model, part: .afterSettings)
                    case .tools:
                        // pq-publish: 作答规则 / 提示 (or an external game's settings) now sit inline in the 高级设置
                        // fold; this sheet keeps the module manager, composition, difficulty and sync.
                        TemplateGlassModuleCard {
                            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                NavigationLink {
                                    TemplateOptionalModuleManager(model: model)
                                } label: {
                                    HStack {
                                        Text("templateModules.title")
                                            .cyText(.body)
                                            .foregroundStyle(CYDS.Tone.text)
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .cyText(.caption, weight: .semibold)
                                            .foregroundStyle(CYDS.Tone.text3)
                                    }
                                    .padding(.vertical, CYDS.Space.x1)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("templateModules.open")

                                Divider().overlay(CYDS.Tone.hairline.opacity(0.35))

                                NavigationLink {
                                    TemplateAuthoringAdvancedView(model: model)
                                } label: {
                                    HStack {
                                        Text("templateAuthor.advanced")
                                            .cyText(.body)
                                            .foregroundStyle(CYDS.Tone.text)
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .cyText(.caption, weight: .semibold)
                                            .foregroundStyle(CYDS.Tone.text3)
                                    }
                                    .padding(.vertical, CYDS.Space.x1)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("creatorComposition.open")

                                Divider().overlay(CYDS.Tone.hairline.opacity(0.35))

                                TemplateAuthoringField("difficulty", text: model.optional(\.difficulty))
                                Toggle("templateAuthor.sync", isOn: .init(get: { model.draft.isSync == 1 }, set: { model.draft.isSync = $0 ? 1 : 0 }))
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                            }
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x8)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle(Text(LocalizedStringKey(sheet.title)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { activeModuleSheet = nil } label: {
                        Text(verbatim: locale.pick("完成", "Done"))
                            .cyText(.bodyMedium, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.link)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

}

/// MP `.cg-sec` section title (temp/index.wxss:1184/1296, owner 2026-10-22): sits outside the card, no bar in front;
/// `--cy-font-subtitle` (32rpx) 700 primary text, a red `*` for required sections, an optional 「移除」 link at the right
/// (`.cg-sec__act`: body size, secondary text, 88rpx tall). Inset 2rpx more than the card (26 + 8 rpx vs 32 rpx page edge).
private struct TemplateSectionTitle: View {
    let title: LocalizedStringKey
    var required: Bool = false
    var actionKey: LocalizedStringKey? = nil
    var actionLabel: LocalizedStringKey? = nil
    var actionID: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            HStack(spacing: 0) {
                Text(title)
                    .cyText(.cardTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                if required {
                    Text(verbatim: "*")
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.danger)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if let actionKey, let action {
                Spacer(minLength: CYDS.Space.x2)
                Button(action: action) {
                    Text(actionKey)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text3)
                        .frame(minHeight: CYDS.Size.button)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(actionLabel ?? actionKey))
                .accessibilityIdentifier(actionID ?? "templateAuthor.sectionAction")
            }
        }
        .padding(.horizontal, VFTP.rpx(2))
    }
}

/// MP `.cg-sec` + `.cg-card` pair: the section title outside, then its card 20rpx below (`.cg-sec + .cg-card`
/// margin-top `--cy-space-2-5`, temp/index.wxss:1297).
private struct TemplateEditorSectionVF<Content: View>: View {
    let titleKey: LocalizedStringKey
    var required: Bool
    var actionKey: LocalizedStringKey?
    var actionLabel: LocalizedStringKey?
    var actionID: String?
    var action: (() -> Void)?
    let content: () -> Content

    init(
        titleKey: LocalizedStringKey,
        required: Bool = false,
        actionKey: LocalizedStringKey? = nil,
        actionLabel: LocalizedStringKey? = nil,
        actionID: String? = nil,
        action: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.titleKey = titleKey
        self.required = required
        self.actionKey = actionKey
        self.actionLabel = actionLabel
        self.actionID = actionID
        self.action = action
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: VFTP.rpx(20)) {
            TemplateSectionTitle(
                title: titleKey,
                required: required,
                actionKey: actionKey,
                actionLabel: actionLabel,
                actionID: actionID,
                action: action
            )
            content()
        }
    }
}

/// Light sheet for selecting 玩法类别 chips backed by `TemplateAuthoringMetadataEditor`.
@MainActor private struct TemplateCategoryInlineSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: TemplateAuthoringModel
    @StateObject private var editor: TemplateAuthoringMetadataEditor
    let onCategories: ([DiscoveryCategory]) -> Void

    init(model: TemplateAuthoringModel, reader: (any DiscoveryReading)?, onCategories: @escaping ([DiscoveryCategory]) -> Void) {
        self.model = model
        self.onCategories = onCategories
        _editor = StateObject(wrappedValue: .init(model: model, reader: reader, field: .categories))
    }

    var body: some View {
        NavigationStack {
            List {
                switch editor.visibleState {
                case .idle, .loading:
                    CYSkeleton(variant: .row, label: "templateMetadata.loading")
                        .listRowBackground(Color.clear)
                case .empty:
                    Text("templateMetadata.empty")
                        .listRowBackground(CYDS.Tone.card)
                case .failed:
                    CYSectionFailure {
                        Text("templateMetadata.failed")
                    } actions: {
                        Button("action.retry") { Task { await editor.load() } }
                    }
                    .listRowBackground(CYDS.Tone.card)
                case .unavailable:
                    Text("templateMetadata.unavailable")
                        .listRowBackground(CYDS.Tone.card)
                case .loaded:
                    ForEach(editor.visibleCategories) { row in
                        let selected = editor.visibleSelectedIDs.contains(row.id)
                        Button { editor.toggleCategory(row.id) } label: {
                            HStack {
                                Text(verbatim: row.name)
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(CYDS.Tone.accent)
                                }
                            }
                            .frame(minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!editor.canSaveCategories)
                        .listRowBackground(CYDS.Tone.card)
                        .accessibilityIdentifier("templateMetadata.category.\(row.id)")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle("templateAuthor.field.activityCategoryids")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("templateAuthor.cancel") { editor.close(); dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("templateMetadata.save") {
                        if editor.saveCategories() { dismiss() }
                    }
                    .disabled(!editor.canSaveCategories)
                }
            }
            .task { await editor.load() }
            .onChange(of: editor.categories) { _, rows in
                if !rows.isEmpty { onCategories(rows) }
            }
            .onDisappear { editor.close() }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

struct TemplateAuthoringField: View {
    let key: String
    @Binding var text: String
    let multiline: Bool
    let accessibilityID: String?
    /// Per-card MP label / placeholder (`TemplateAdvancedGameMPCopy`); nil keeps the key-based copy.
    let labelOverride: String?
    let promptOverride: String?
    init(_ key: String, text: Binding<String>, multiline: Bool = false, accessibilityID: String? = nil, label: String? = nil, prompt: String? = nil) {
        self.key = key; _text = text; self.multiline = multiline; self.accessibilityID = accessibilityID
        labelOverride = label; promptOverride = prompt
    }
    private var labelKey: String { labelOverride ?? ("templateAuthor.field." + key) }
    private var promptKey: String? { promptOverride ?? Self.prompts[key] }
    /// Design hand-off r1 CF-47 / CF-48: the unit is a suffix, not part of the label; 积分 is the only currency.
    static let limits: [String: Int] = ["description": 30, "kicker": 32]
    /// MP temp/index.wxml placeholders where they differ from the label (玩法看点: 一句话介绍这个玩法的看点; 高级设置
    /// :1342-1347 提示, :1418/:1435 完成奖励, :1472 所需材料).
    static let prompts: [String: String] = [
        "description": "templateAuthor.prompt.description", "requiredMaterials": "templateAuthor.prompt.requiredMaterials",
        "hint1": "templateAuthor.prompt.hint1", "hint2": "templateAuthor.prompt.hint2",
        "answerReveal": "templateAuthor.prompt.answerReveal", "feedbackText": "templateAuthor.prompt.feedbackText",
        "medalName": "templateAuthor.prompt.medalName",
        "beatText": "templateAuthor.prompt.beatText", "beatTag": "templateAuthor.prompt.beatTag",
        "audioDuration": "templateAuthor.prompt.audioDuration"
    ]
    static let units: [String: EditorUnit] = [
        "xp": .points, "seconds": .seconds, "holdSeconds": .seconds, "durationSeconds": .seconds,
        "targetSeconds": .seconds, "audioDuration": .seconds, "bearing": .degrees, "tolerance": .degrees
    ]
    var body: some View {
        if let unit = Self.units[key] {
            numberBody(unit)
        } else {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(LocalizedStringKey(labelKey))
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                TextField(text: limitedText, prompt: promptKey.map { Text(LocalizedStringKey($0)) }, axis: multiline ? .vertical : .horizontal) {
                    Text(LocalizedStringKey(labelKey))
                }
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(multiline ? 3...10 : 1...3)
                .textInputAutocapitalization(.sentences)
                .submitLabel(multiline ? .return : .next)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x2)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .accessibilityIdentifier(accessibilityID ?? "templateAuthor.field." + key)
            }
        }
    }
    private var limitedText: Binding<String> {
        guard let limit = Self.limits[key] else { return $text }
        return Binding(get: { text }, set: { text = EditorCounter.clamp($0, limit: limit) })
    }
    private func numberBody(_ unit: EditorUnit) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Text(LocalizedStringKey(labelKey))
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            TextField(LocalizedStringKey(promptKey ?? labelKey), text: $text)
                .cyText(.numericBody)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(1...1)
                .accessibilityIdentifier(accessibilityID ?? "templateAuthor.field." + key)
                .accessibilityLabel(Text(LocalizedStringKey(labelKey)))
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.trailing)
                .frame(minWidth: 72, maxWidth: 120)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x2)
                .background(CYDS.Tone.raised, in: Capsule())
            EditorKitText.text(unit.key)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
    }
}

struct TemplateAuthoringReviewView: View {
    let review: TemplateAuthoringReview
    let canSimulate: Bool
    let canSubmit: Bool
    var busy: Bool = false
    let confirm: () -> Void
    let cancel: () -> Void
    var body: some View {
        Form {
            Section {
                Text(verbatim: review.title)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text(review.request.path.hasSuffix("publish") ? "templateAuthor.publishReview" : "templateAuthor.draftReview")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                if !canSubmit && !canSimulate {
                    Text("templateAuthor.unavailable")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .listRowBackground(CYDS.Tone.card)
            if let draft = review.draft, !draft.advanced.enabledConfigurationLabelKeys.isEmpty {
                Section("creatorComposition.review") {
                    ForEach(draft.advanced.enabledConfigurationLabelKeys, id: \.self) { key in
                        Text(LocalizedStringKey(key))
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityIdentifier("creatorComposition.review." + key)
                    }
                    if draft.advanced.hasRootAuthoringConfiguration {
                        Text("creatorRoot.rules")
                            .foregroundStyle(CYDS.Tone.text)
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
            if canSimulate {
                Section {
                    Label("templateAuthor.fixtureNotice", systemImage: "info.circle")
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .listRowBackground(CYDS.Tone.card)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .navigationTitle(Text("templateAuthor.reviewTitle"))
        .navigationBarTitleDisplayMode(.inline)
        .cyCreatorAuthoringRoot()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("templateAuthor.cancel", action: cancel).accessibilityIdentifier("templateAuthor.cancelReview") }
            ToolbarItem(placement: .confirmationAction) {
                if canSimulate {
                    Button(action: confirm) { Text("templateAuthor.confirmSimulation") }
                        .disabled(busy)
                        .accessibilityIdentifier("templateAuthor.confirmSimulation")
                } else if canSubmit {
                    Button(action: confirm) { Text("templateAuthor.confirmRequest") }
                        .disabled(busy)
                        .accessibilityIdentifier("templateAuthor.confirmRequest")
                }
            }
        }
    }
}

@MainActor struct TemplateAuthoringPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    let draft: TemplateAuthoringDraft
    @Environment(\.templateConfiguredRehearsals) private var configuredRehearsals
    var body: some View {
        List {
            // Screens r4 · Figma 238:25435 (CF-63): the five-step 玩家视角预览 leads; the per-gameplay rehearsals stay below.
            Section { TemplatePlayerPreviewPager(draft: draft) }
                .listRowBackground(CYDS.Tone.card)
            Section("templateAuthor.finish") {
                Text(LocalizedStringKey(draft.validationMethod.labelKey))
                if draft.validationMethod.rawValue == 7 {
                    TemplateSensorDraftPreviewContent(draft: draft.sensorDraft ?? .init())
                }
                if let question = draft.questionName { Text(verbatim: question) }
                if draft.validationMethod == .choice { ForEach([draft.questionA, draft.questionB, draft.questionC, draft.questionD].compactMap { $0 }, id: \.self) { Text(verbatim: $0) } }
                if draft.validationMethod == .choice {
                    TemplateChoiceOptionMediaFields(configuration: draft.choiceOptionMedia,
                        field: { letter, kind in .constant(draft.choiceOptionMedia.text(letter, kind) ?? "") }, readOnly: true)
                }
                if let configuredRehearsals, configuredRehearsals.offersLegacyQuestion {
                    TemplateConfiguredLegacyRehearsalPreviewButton(controller: configuredRehearsals)
                }
                ForEach(draft.advanced.enabledGames) { game in
                    Text(LocalizedStringKey(game.labelKey))
                    if let configuredRehearsals, configuredRehearsals.route(for: game) != nil {
                        TemplateConfiguredRehearsalPreviewButton(controller: configuredRehearsals, game: game)
                    }
                    else if game.isMiniProgramAddition { NavigationLink("playkitAuthor.preview") { TemplateMiniGamePreviewView(draft: draft.advanced, game: game) } }
                    else if game == .dice && draft.advanced.diceMode == "d20" { NavigationLink("creatorRoot.d20Preview") { TemplateD20RehearsalView(draft: draft.advanced) } }
                    else { Text("templateAuthor.noGameplay").foregroundStyle(CYDS.Tone.text2) }
                }
            }
            .listRowBackground(CYDS.Tone.card)
            if draft.advanced.hasRootAuthoringConfiguration {
                Section("creatorRoot.rules") { NavigationLink("creatorRoot.rehearse") { TemplateRootRehearsalView(draft: draft.advanced) } }
                    .listRowBackground(CYDS.Tone.card)
            }
            if !draft.advanced.enabledCreatorFamilies.isEmpty {
                Section("creator.modules") {
                    ForEach(draft.advanced.enabledCreatorFamilies) { family in
                        NavigationLink(LocalizedStringKey(family.labelKey)) { TemplateCreatorRehearsalView(draft: draft.advanced, family: family) }
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
            if draft.storyEnabled {
                Section("templateAuthor.story") {
                    if let story = try? draft.preparedStoryText() { Text(verbatim: story) }
                    ForEach((try? draft.storyBeats()) ?? []) { beat in
                        VStack(alignment: .leading) { if !beat.tag.isEmpty { Text(verbatim: beat.tag).cyText(.caption).foregroundStyle(CYDS.Tone.text2) }; Text(verbatim: beat.text); if !beat.imgs.isEmpty { Label("templateAuthor.linkedMedia", systemImage: "photo") } }
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
            if let raw = draft.preferenceJson {
                Section("templateAuthor.preference.title") { TemplatePreferencePreviewView(raw: raw) }
                    .listRowBackground(CYDS.Tone.card)
            }
            if draft.rewardEnabled {
                Section("templateAuthor.reward") {
                    if let medal = draft.medalName, !medal.isEmpty { LabeledContent("templateAuthor.field.medalName", value: medal) }
                    if let feedback = draft.feedbackText, !feedback.isEmpty { Text(verbatim: feedback) }
                    if let style = draft.medalStyle, !(draft.medalName ?? "").isEmpty || !(draft.medalImg ?? "").isEmpty {
                        LabeledContent("templateAuthor.field.medalStyle", value: style)
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .navigationTitle(ConfigR4Text.text("config.preview.title")).navigationBarTitleDisplayMode(.inline)
        .cyCreatorAuthoringRoot()
        .toolbar { ToolbarItem(placement: .cancellationAction) { if let configuredRehearsals {
            TemplateConfiguredRehearsalCloseButton(controller: configuredRehearsals)
        } else { Button("templateAuthor.close") { dismiss() } } } }
    }
}

// These actions affect only the current unsaved basic fields.
enum TemplateBasicClearField {
    case title, description, cover, questionImage, questionAudio
    case optionMedia(TemplateChoiceOptionMedia.Letter)
    var rawValue: String {
        switch self {
        case .title: return "title"
        case .description: return "description"
        case .cover: return "cover"
        case .questionImage: return "questionImage"
        case .questionAudio: return "questionAudio"
        case .optionMedia(let letter): return "optionMedia." + letter.rawValue
        }
    }
    func value(in draft: TemplateAuthoringDraft) -> String {
        switch self {
        case .title: return draft.title
        case .description: return draft.description
        case .cover: return draft.imgUrl ?? ""
        case .questionImage, .questionAudio:
            guard draft.finishEnabled, [.text, .choice].contains(draft.validationMethod) else { return "" }
            switch self { case .questionImage: return draft.questionImg ?? ""; default: return draft.questionAudio ?? "" }
        case .optionMedia(let letter):
            let media = draft.choiceOptionMedia
            guard draft.finishEnabled, draft.validationMethod == .choice, media.isSupported,
                  TemplateChoiceOptionRows(draft: draft).letters.contains(letter),
                  Self.hasUniqueMediaKeys(draft.questionOptionMediaJson) else { return "" }
            return [media.text(letter, .image), media.text(letter, .audio)].compactMap { $0 }.first { !$0.isEmpty } ?? ""
        }
    }
    func label(_ locale: Locale) -> String {
        switch self {
        case .title: return appLocalized("templateBasicClear.title", locale: locale)
        case .description: return appLocalized("templateBasicClear.description", locale: locale)
        case .cover: return appLocalized("templateBasicClear.cover", locale: locale)
        case .questionImage: return appLocalized("templateBasicClear.questionImage", locale: locale)
        case .questionAudio: return appLocalized("templateBasicClear.questionAudio", locale: locale)
        case .optionMedia(let letter): return appLocalized("templateBasicClear.optionMedia \(letter.rawValue)", locale: locale)
        }
    }
    // The existing projection validates the schema. This narrow lexical guard also
    // rejects duplicate or escaped-alias keys before an explicit edit rewrites JSON.
    private static func hasUniqueMediaKeys(_ raw: String?) -> Bool {
        guard let raw, !raw.isEmpty else { return true }
        let bytes = Array(raw.utf8)
        var index = 0, objects: [Set<Data>] = []
        while index < bytes.count {
            let byte = bytes[index]
            if byte == 123 { objects.append([]); index += 1 }
            else if byte == 125 {
                guard !objects.isEmpty else { return false }; objects.removeLast(); index += 1
            } else if byte == 34 {
                let start = index; index += 1
                var closed = false
                while index < bytes.count {
                    let value = bytes[index]; index += 1
                    if value == 92 { guard index < bytes.count else { return false }; index += 1 }
                    else if value == 34 { closed = true; break }
                }
                guard closed else { return false }
                var next = index
                while next < bytes.count && [9, 10, 13, 32].contains(bytes[next]) { next += 1 }
                if next < bytes.count && bytes[next] == 58 {
                    guard !objects.isEmpty,
                          let key = try? JSONDecoder().decode(String.self, from: Data(bytes[start..<index])),
                          objects[objects.count - 1].insert(Data(key.utf8)).inserted else { return false }
                }
            } else { index += 1 }
        }
        return objects.isEmpty
    }
}

@MainActor final class TemplateBasicFieldClearController: ObservableObject {
    private let model: TemplateAuthoringModel
    let field: TemplateBasicClearField
    private var observation: AnyCancellable?
    private var visible = false, active = false
    @Published private(set) var generation = UUID()
    init(model: TemplateAuthoringModel, field: TemplateBasicClearField) {
        self.model = model; self.field = field
        observation = model.objectWillChange.sink { [weak self] _ in self?.generation = UUID() }
    }
    var canClear: Bool {
        visible && active && model.canEdit && !model.busy && model.review == nil &&
        model.coordinator.review == nil && !field.value(in: model.draft).isEmpty
    }
    func appear(sceneIsActive: Bool) {
        if !visible || active != sceneIsActive { generation = UUID() }
        visible = true; active = sceneIsActive
    }
    func disappear() { visible = false; active = false; generation = UUID() }
    func sceneChanged(isActive: Bool) {
        let next = visible && isActive
        if next != active { generation = UUID() }
        active = next
    }
    func clearAction() -> () -> Void {
        let stamp = generation, session = model.coordinator.session, identity = model.coordinator.identity
        let metadata = model.metadataGeneration, media = model.mediaReviewGeneration
        let source = TemplateSamplePreview.snapshot(model.draft)
        return { [weak self] in
            guard let self, self.canClear, self.generation == stamp, session != nil,
                  self.model.coordinator.session == session, self.model.coordinator.identity == identity,
                  self.model.metadataGeneration == metadata, self.model.mediaReviewGeneration == media,
                  source != nil, source == TemplateSamplePreview.snapshot(self.model.draft) else { return }
            switch self.field {
            case .title: self.model.draft.title = ""
            case .description: self.model.draft.description = ""
            case .cover: self.model.draft.imgUrl = nil
            case .questionImage:
                self.model.mediaReferencesWillChange()
                self.model.draft.questionImg = nil
            case .questionAudio:
                self.model.mediaReferencesWillChange()
                self.model.draft.questionAudio = nil
            case .optionMedia(let letter):
                do {
                    var next = self.model.draft
                    try next.setChoiceOptionMedia(letter, .image, to: "")
                    try next.setChoiceOptionMedia(letter, .audio, to: "")
                    self.model.mediaReferencesWillChange()
                    self.model.draft = next
                } catch { return }
            }
            self.model.changed()
        }
    }
}

/// Trailing clear control. Next to a field it is the native ✕; on its own row it reads as a labelled action.
/// It stays mounted (lifecycle drives the controller) and is invisible while there is nothing to clear.
@MainActor struct TemplateBasicFieldClearButton: View {
    @StateObject private var controller: TemplateBasicFieldClearController
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private let iconOnly: Bool
    init(model: TemplateAuthoringModel, field: TemplateBasicClearField, iconOnly: Bool = true) {
        _controller = StateObject(wrappedValue: .init(model: model, field: field)); self.iconOnly = iconOnly
    }
    var body: some View {
        Button(action: controller.clearAction()) {
            if iconOnly {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).imageScale(.large)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
            } else {
                Label { Text(verbatim: controller.field.label(locale)) } icon: { Image(systemName: "xmark.circle") }
            }
        }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: controller.field.label(locale)))
            .opacity(iconOnly && !controller.canClear ? 0 : 1)
            .accessibilityHidden(iconOnly && !controller.canClear)
            .disabled(!controller.canClear)
            .accessibilityIdentifier("templateBasicClear." + controller.field.rawValue)
            .onAppear { controller.appear(sceneIsActive: scenePhase == .active) }
            .onDisappear { controller.disappear() }
            .onChange(of: scenePhase) { _, phase in controller.sceneChanged(isActive: phase == .active) }
    }
}

/// Round 4 image parity: MP `utils/template-display.js` `gameTemplateCover`. The seven built-in interaction games
/// default to their `/images/interaction-templates/*.svg` art, matched by the original title first and then by the
/// first enabled mechanic section (so a renamed adoption keeps its art). Anything else has no default cover.
enum TemplateInteractionDefaultCover {
    private static let byTitle: [String: String] = [
        "闭眼味觉师": "blindTaste", "沉默点单": "silentOrder", "便利店调酒师": "diyName", "治愈音乐角": "musicCorner",
        "午夜电台": "timeWindow", "低碳行动": "steps", "今日城市签": "dailySign"
    ]
    private static let sectionOrder = ["blindTaste", "silentOrder", "diyName", "musicCorner", "timeWindow", "steps", "dailySign"]

    static func image(title: String, advanced: TemplateAdvancedDraft) -> Image? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let section = byTitle[trimmed] ?? sectionOrder.first { advanced.enabled($0) }
        switch section {
        case "blindTaste": return MPAsset.BannerCover.blindTaste
        case "silentOrder": return MPAsset.BannerCover.silentOrder
        case "diyName": return MPAsset.BannerCover.diyDrink
        case "musicCorner": return MPAsset.BannerCover.musicCorner
        case "timeWindow": return MPAsset.BannerCover.midnightRadio
        case "steps": return MPAsset.BannerCover.lowCarbon
        case "dailySign": return MPAsset.BannerCover.dailyCitySign
        default: return nil
        }
    }
}

/// MP `cg-sec--fold` 高级设置 header (temp/index.wxml:1320): one tappable row with a turning chevron.
struct TemplateAuthoringAdvancedGroupHeader: View {
    @Binding var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : CYMotion.smooth) { isExpanded.toggle() }
        } label: {
            // vf 12-11 (MP `.cg-sec--fold`): same look as the other section titles (32rpx 700), 88rpx tall,
            // secondary chevron turning 90° when open.
            HStack {
                Text("templateAuthor.advancedGroup")
                    .cyText(.cardTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: CYDS.Space.x2)
                Image(systemName: "chevron.right")
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, VFTP.rpx(2))
            .frame(minHeight: CYDS.Size.button)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(isExpanded ? "templateAuthor.advancedGroup.expanded" : "templateAuthor.advancedGroup.collapsed"))
        .accessibilityIdentifier("templateAuthor.advancedGroup")
    }
}

// MARK: - Trip Way Liquid Glass Authoring Helpers

/// Frosted Liquid Glass capsule config row: `[Icon + Label | Tinted Pill/Value]`.
struct TemplateGlassConfigRow<Trailing: View>: View {
    let icon: String
    let label: String
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            Image(systemName: icon)
                .cyText(.bodyMedium)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(verbatim: label)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            trailing()
        }
        .padding(.horizontal, CYDS.Space.x4)
        .frame(minHeight: CYDS.Size.row)
        .background(CYDS.Tone.card, in: Capsule())
        .overlay(Capsule().strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
    }
}

/// Crisp white module card (`CYDS.Tone.card`) for grouping creator authoring controls.
struct TemplateGlassModuleCard<Content: View>: View {
    let titleKey: String?
    let titleVerbatim: String?
    @ViewBuilder let content: () -> Content

    init(
        titleKey: String? = nil,
        titleVerbatim: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.titleKey = titleKey
        self.titleVerbatim = titleVerbatim
        self.content = content
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if let titleVerbatim, !titleVerbatim.isEmpty {
                Text(verbatim: titleVerbatim)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
            } else if let titleKey, !titleKey.isEmpty {
                Text(LocalizedStringKey(titleKey))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: shape)
        .overlay(shape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
    }
}

/// `temp/index` barter and mixer sections. Secret `fb` / `answer` / `wrongReply` stay on the stored object.
@MainActor struct TemplateBarterMixerCard: View {
    @ObservedObject var model: TemplateAuthoringModel
    var body: some View {
        if model.draft.advanced.enabled("barter") { section("barter", title: "templateAuthor.barter.title", field: "title", prompt: "templateAuthor.barter.titlePrompt") }
        if model.draft.advanced.enabled("mixer") { section("mixer", title: "templateAuthor.mixer.title", field: "title", prompt: "templateAuthor.mixer.titlePrompt") }
    }
    @ViewBuilder private func section(_ key: String, title: LocalizedStringKey, field: String, prompt: LocalizedStringKey) -> some View {
        TemplateGlassModuleCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Text(title).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                TextField(prompt, text: Binding(get: { model.draft.advanced.text(key, field) }, set: { value in
                    model.draft.advanced.set(key, field, .string(value)); model.changed()
                }))
                .accessibilityIdentifier("templateAuthor." + key + ".title")
                if key == "barter" {
                    ForEach(model.draft.advanced.rows("barter", "items").indices, id: \.self) { index in
                        TextField("templateAuthor.barter.itemName", text: Binding(get: { model.draft.advanced.rows("barter", "items")[index].object?["name"]?.string ?? "" }, set: { value in
                            model.draft.advanced.setRow("barter", "items", index: index, key: "name", text: value); model.changed()
                        }))
                    }
                    Button("templateAuthor.barter.addItem.title") {
                        var rows = model.draft.advanced.rows("barter", "items")
                        guard rows.count < 10 else { return }
                        rows.append(.object(["id": .string("item_\(rows.count + 1)"), "name": .string(""), "icon": .string("")]))
                        model.draft.advanced.set("barter", "items", .array(rows))
                        model.changed()
                    }
                    .accessibilityIdentifier("templateAuthor.barter.addItem")
                }
                ForEach(TemplateBarterMixer.issues(model.draft.advanced), id: \.self) { issue in
                    Text(verbatim: issue).cyText(.caption).foregroundStyle(CYDS.Tone.danger)
                }
            }
        }
    }
}
