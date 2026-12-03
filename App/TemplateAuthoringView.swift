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
        for section in TemplateAdvancedDraft.gameSections where draft.advanced.enabled(section) {
            draft.advanced.set(section, "enabled", .bool(false))
        }
        for family in TemplateCreatorFamily.allCases where draft.advanced.enabled(family.rawValue) {
            draft.advanced.setCreatorEnabled(family, false)
        }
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
    @State private var step: Step = .intro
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
    @State private var showsSignIn = false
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
         startsInEditor: Bool = false,
         from: String? = nil) {
        self.makeCoverService = makeCoverService; self.coverSession = coverSession
        self.from = from
        // MP `pages/publish/temp/index` opens on the editor (the intro is its own page, template-intro).
        _step = State(initialValue: startsInEditor ? .edit : .intro)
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
    /// verify-r2 N-01: the topic-editor domain wraps the whole page (ground, section bar, bottom bar), not only the Form.
    var body: some View {
        pageBody.cyDomainScreen(.topicEditor)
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
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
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
                if let key = model.coordinator.messageKey {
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
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyTransparentEdgeNav()
        .environment(\.configUndoCenter, undoCenter)
        .environment(\.templateMediaReviewController, media)
        .environment(\.templateQuestionImageOwner, (makeCoverService != nil || environmentCover != nil) ? questionImage : nil)
        .editorToast($undoCenter.toast)
        .navigationTitle(model.coordinator.session != nil && step == .edit ? appLocalized("templateAuthor.editNavTitle", locale: locale) : appLocalized("templateAuthor.title", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
        .cyPushedChrome(domain: .topicEditor)
        .safeAreaInset(edge: .top, spacing: 0) {
            if model.coordinator.session != nil, step == .edit {
                EditorSectionBar(outline: outline) { jump(to: $0, proxy) }
            }
        }
        .toolbar {
            if model.coordinator.session != nil, step == .edit {
                // r10 C-T5: MP temp/index.wxml:1492-1494 has 保存草稿 + 发布 in the floating bottom bar;
                // 预览 and the app-only 保存到此设备 live in the top-right bar.
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: CYDS.Space.x2) {
                        Button { if model.draft.publishIssues.isEmpty { preview = true } else { previewMissing = true } } label: {
                            Label { EditorKitText.text("editorKit.preview") } icon: { Image(systemName: "play.circle") }
                        }
                        .disabled(!model.canEdit || model.draft.validationMethod == .preference)
                        .accessibilityIdentifier("templateAuthor.preview")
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
        }
        .cyPinnedPrimary {
            if model.coordinator.session != nil, step == .edit {
                HStack(spacing: CYDS.Space.x3) {
                    // C-T5 (MP temp wxml:1479): 保存草稿 is hidden for citynode/fabu; otherwise sits in the floating bottom bar as secondary 52pt pill.
                    if from != "citynode" && from != "fabu" {
                        Button { model.prepare(.saveDraft) } label: { Text("templateAuthor.reviewDraft") }
                            .buttonStyle(.cy(.secondary, .l))
                            .disabled(!model.canEdit || !model.draft.canSave || model.draft.validationMethod.isLocalConfigurationOnly)
                            .accessibilityIdentifier("templateAuthor.reviewDraft")
                    }
                    if onSavedDraft == nil {
                        // CF-17: the primary stays enabled for missing data and jumps to the first problem.
                        Button {
                            if model.draft.publishIssues.isEmpty { model.prepare(.publish) } else { jumpToFirstError(proxy) }
                        } label: {
                            // C-T6b: merchant scope reads 保存并绑定 / 保存玩法 (template-intro/index.js:296).
                            Text(publishLabelKey)
                        }
                        .buttonStyle(.cy(.primary, .l))
                        .disabled(!model.canEdit || model.draft.validationMethod.isLocalConfigurationOnly)
                        .accessibilityIdentifier("templateAuthor.reviewPublish")
                    }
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
            .themeDomain(.topicEditor)
        }
        .modifier(TemplateAuthoringExitGuard(model: model, overlaysOpen: { preview || discard || previewMissing || media.review != nil }))
        .disabled(model.busy)
        .task { model.load(); media.reload() }
        .onChange(of: model.draft) { _, _ in model.changed() }
        .onChange(of: sessionRevision) { _, _ in preview = false; step = .intro; model.load(); media.reload() }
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
        // Categorized Liquid Glass Gameplay Picker exposing all 5 MP categories and ~30+ game types.
        .editorSheet(isPresented: $gameplayPicker, family: .gameplayPicker) {
            TemplateGameplayPickerSheet(
                current: model.draft.validationMethod,
                locked: !model.canEdit,
                commit: { picked in model.selectCatalogMethod(picked) },
                commitGame: { game in model.selectCatalogGame(game) },
                commitCreatorFamily: { family, mode, method in model.selectCatalogCreatorFamily(family, mode: mode, method: method) },
                commitD20: { model.selectCatalogD20() },
                activeKey: TemplateGameplayPickerSheet.activeItem(for: model.draft).id
            )
            .themeDomain(.topicEditor)
        }
        .preference(key: TemplateAuthoringSavedResultPreferenceKey.self, value: TemplateAuthoringSavedResultObservation.capture(model: model, eligible: onSavedDraft == nil))
        .preference(key: TemplateAuthoringPublishResultPreferenceKey.self, value: TemplateAuthoringPublishResultObservation.capture(model: model, eligible: onSavedDraft == nil))
        .modifier(TemplateMediaReviewPresentation(controller: media))
        .cySheet(isPresented: $preview) {
            TemplateConfiguredRehearsalPreview(model: model) { TemplateAuthoringPreviewView(draft: model.draft) }
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.topicEditor)
        }
        .cySheet(item: $model.review, onDismiss: { model.cancel() }) { value in
            NavigationStack { TemplateAuthoringReviewView(review: value, canSimulate: model.coordinator.canSimulate, canSubmit: model.coordinator.canSubmit, busy: model.busy, confirm: { model.startConfirm(value) }, cancel: { model.cancel() }) }
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.topicEditor)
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
        case direct = "直接进入"
        case gps = "GPS 到点"
        case scan = "扫码触发"
        var id: String { rawValue }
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

    private var activeRewardXPText: String {
        if let game = model.draft.advanced.enabledGames.first {
            let raw = model.draft.advanced.text(game.section, "xp")
            return raw.isEmpty ? "0 积分" : "+\(raw) 积分"
        }
        if let family = model.draft.advanced.enabledCreatorFamilies.first {
            let raw = model.draft.advanced.text(family.rawValue, "xp")
            return raw.isEmpty ? "0 积分" : "+\(raw) 积分"
        }
        return model.draft.rewardEnabled ? "已开启" : "未开启"
    }

    private var activeMaxTriesText: String {
        if let game = model.draft.advanced.enabledGames.first {
            let raw = model.draft.advanced.text(game.section, game == .stopwatch ? "tries" : "maxAttempts")
            return (raw.isEmpty || raw == "0") ? "不限" : "\(raw) 次"
        }
        if let family = model.draft.advanced.enabledCreatorFamilies.first {
            let key = family == .typeIn ? "tries" : "maxTries"
            let raw = model.draft.advanced.text(family.rawValue, key)
            return (raw.isEmpty || raw == "0") ? "不限" : "\(raw) 次"
        }
        return "不限"
    }

    /// Mini-program publish/temp order (index.wxml:1213): gameplay and its settings, participation, rules, cover and
    /// name, template info, then the optional groups (reward and story, tools); then save draft, preview and publish.
    @ViewBuilder private func editor(_ proxy: ScrollViewProxy) -> some View {
        let activeCatalog = TemplateGameplayPickerSheet.activeItem(for: model.draft)
        Group {
            // CF-22: one save status, an icon plus two characters; details on tap.
            HStack {
                EditorSaveChip(
                    state: model.coordinator.locked ? .failed : .saved,
                    detail: EditorKitText.text(model.coordinator.locked ? "editorKit.save.detail.pending" : "editorKit.save.detail.local")
                )
                Spacer(minLength: 0)
            }

            // Top centered glass header: canonical editable 玩法名称 + selected game badge with [更换玩法] pill.
            TemplateGlassModuleCard {
                VStack(spacing: CYDS.Space.x3) {
                    let limitedTitle = Binding(
                        get: { model.draft.title },
                        set: { model.draft.title = EditorCounter.clamp($0, limit: TemplateAuthoringCoverHeader.titleLimit) }
                    )
                    HStack(spacing: CYDS.Space.x2) {
                        TextField(
                            "",
                            text: limitedTitle,
                            prompt: Text("templateAuthor.prompt.title").foregroundStyle(CYDS.Tone.text3)
                        )
                        .cyText(.sectionTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .submitLabel(.done)
                        .accessibilityIdentifier("templateAuthor.field.title")
                        .accessibilityHint(model.canEdit ? EditorKitText.text("editorKit.cover.editTitleHint") : Text(verbatim: ""))
                        TemplateBasicFieldClearButton(model: model, field: .title)
                    }

                    HStack(spacing: CYDS.Space.x2) {
                        Image(systemName: activeCatalog.systemImage)
                            .cyText(.bodyMedium, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityHidden(true)
                        Text(verbatim: activeCatalog.title)
                            .cyText(.bodyMedium, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(verbatim: activeCatalog.category.rawValue)
                            .cyText(.micro, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(CYDS.Tone.raised, in: Capsule())

                        Spacer(minLength: CYDS.Space.x2)

                        Button { gameplayPicker = true } label: {
                            HStack(spacing: CYDS.Space.x1) {
                                Text(verbatim: "更换玩法")
                                    .cyText(.caption, weight: .semibold)
                                Image(systemName: "chevron.right")
                                    .cyText(.micro, weight: .semibold)
                            }
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .padding(.horizontal, CYDS.Space.x3)
                            .frame(minHeight: 32)
                            .background(CYDS.Tone.accent, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("templateAuthor.method")
                    }
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x2)
                    .cyGlass(in: Capsule())

                    Toggle("templateAuthor.moduleEnabled", isOn: $model.draft.finishEnabled)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .id(EditorOutlineSection.gameplay.anchor)

            // Stacked Trip Way Liquid Glass capsule rows: Participation, Cover, Reward XP, Max Tries.
            if model.draft.finishEnabled {
                VStack(spacing: CYDS.Space.x2) {
                    TemplateGlassConfigRow(icon: "location.circle", label: "参与方式") {
                        Menu {
                            ForEach(QuickParticipationMode.allCases) { mode in
                                Button {
                                    setParticipationMode(mode)
                                } label: {
                                    if activeParticipationMode == mode {
                                        Label(mode.rawValue, systemImage: "checkmark")
                                    } else {
                                        Text(verbatim: mode.rawValue)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: CYDS.Space.x1) {
                                Text(verbatim: activeParticipationMode.rawValue)
                                    .cyText(.caption, weight: .semibold)
                                Image(systemName: "chevron.up.chevron.down")
                                    .cyText(.micro)
                            }
                            .foregroundStyle(CYDS.Tone.text)
                            .padding(.horizontal, CYDS.Space.x3)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(CYDS.Tone.raised, in: Capsule())
                        }
                    }

                    TemplateGlassConfigRow(icon: "photo", label: "封面图") {
                        Button {
                            jump(to: .info, proxy)
                        } label: {
                            Text(verbatim: (model.draft.imgUrl?.isEmpty == false) ? "已设置" : "去上传")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle((model.draft.imgUrl?.isEmpty == false) ? CYDS.Tone.success : CYDS.Tone.link)
                                .padding(.horizontal, CYDS.Space.x3)
                                .padding(.vertical, CYDS.Space.x1)
                                .background(CYDS.Tone.raised, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    TemplateGlassConfigRow(icon: "star.circle", label: "奖励积分") {
                        Text(verbatim: activeRewardXPText)
                            .cyText(.caption, weight: .semibold)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text)
                            .padding(.horizontal, CYDS.Space.x3)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(CYDS.Tone.raised, in: Capsule())
                    }

                    TemplateGlassConfigRow(icon: "arrow.counterclockwise.circle", label: "尝试次数") {
                        Text(verbatim: activeMaxTriesText)
                            .cyText(.caption, weight: .semibold)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.x3)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(CYDS.Tone.raised, in: Capsule())
                    }
                }

                TemplateAuthoringGapRound4Section(model: model, part: .participation)

                // Directly inline the active game's per-game configuration module(s).
                ForEach(model.draft.advanced.enabledGames) { activeGame in
                    TemplateAdvancedGameConfigurationView(model: model, game: activeGame, embedded: true)
                }
                ForEach(model.draft.advanced.enabledCreatorFamilies) { activeFamily in
                    TemplateCreatorConfigurationView(model: model, family: activeFamily, embedded: true)
                }

                // Legacy/base validationMethod fields + multi-module advanced composition link.
                TemplateGlassModuleCard {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        TemplateAuthoringCompletionFields(model: model)
                        Divider()
                        NavigationLink {
                            TemplateAuthoringAdvancedView(model: model)
                        } label: {
                            HStack(spacing: CYDS.Space.x2) {
                                Image(systemName: "slider.horizontal.3")
                                    .cyText(.bodyMedium)
                                    .foregroundStyle(CYDS.Tone.text2)
                                Text("templateAuthor.advanced")
                                    .cyText(.bodyMedium, weight: .medium)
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
                    }
                }

                TemplateAuthoringGapRound4Section(model: model, part: .afterSettings)
                // mp-publish-b: MP temp/index.wxml:1090 结果反馈 sits after 玩法设置 and before 玩法规则.
                TemplateAuthoringOutcomeFeedbackSection(model: model)
            }

            // MP temp/index.wxml:1213: 玩法规则
            TemplateGlassModuleCard {
                TemplateAuthoringRuleFields(model: model)
            }
            .id(EditorOutlineSection.rules.anchor)

            // Cover header + cover upload section
            TemplateGlassModuleCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    TemplateAuthoringCoverHeader(
                        imageURL: model.draft.imgUrl,
                        title: $model.draft.title,
                        editable: model.canEdit,
                        defaultCover: TemplateInteractionDefaultCover.image(title: model.draft.title, advanced: model.draft.advanced),
                        showsTitleField: false
                    )
                    if makeCoverService != nil || environmentCover != nil {
                        ActivityCoverAuthoringSection(owner: cover, kind: .template)
                            .accessibilityIdentifier("templateCover.section")
                    } else if model.draft.imgUrl?.isEmpty == false {
                        HStack {
                            Text("template.set", tableName: "ActivityCoverAuthoring")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text2)
                            Spacer(minLength: 8)
                            TemplateBasicFieldClearButton(model: model, field: .cover)
                        }
                    }
                }
            }
            .id(EditorOutlineSection.info.anchor)

            // MP temp/index.wxml:1265 `wx:if="{{from !== 'fabu'}}"`: 模板信息
            if from != "fabu" {
                TemplateGlassModuleCard(titleKey: "templateAuthor.basics") {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        HStack(alignment: .bottom) {
                            TemplateAuthoringField("description", text: $model.draft.description, multiline: true)
                            TemplateBasicFieldClearButton(model: model, field: .description)
                        }
                        TemplateAuthoringVenueField(model: model)
                        TemplateAuthoringMetadataFields(model: model, reader: metadataReader)
                        TemplateAuthoringField("difficulty", text: model.optional(\.difficulty))
                        Toggle("templateAuthor.sync", isOn: .init(get: { model.draft.isSync == 1 }, set: { model.draft.isSync = $0 ? 1 : 0 }))
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        if model.draft.publishIssues.contains("templateAuthor.validation.descriptionLength") {
                            Text("templateAuthor.validation.descriptionLength")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.danger)
                        }
                    }
                }
            }

            // Folded 高级设置 group
            TemplateGlassModuleCard {
                TemplateAuthoringAdvancedGroupHeader(isExpanded: $advancedOpen)
            }
            if advancedOpen {
                TemplateAuthoringAnswerRuleFields(model: model)
                TemplateAuthoringAdvancedHintFields(model: model)
                TemplateAuthoringRewardStoryFields(model: model)
                TemplateGlassModuleCard {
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
                }
                .id(EditorOutlineSection.tools.anchor)

                TemplateGlassModuleCard {
                    TemplateAuthoringField("requiredMaterials", text: model.optional(\.requiredMaterials))
                }
            }
            #if DEBUG
            TemplateGlassModuleCard(titleVerbatim: String(localized: LocalizedStringResource("templateMedia.title", defaultValue: "Media", locale: locale))) {
                TemplateMediaReviewFields(controller: media)
            }
            #endif
            if !model.draft.publishIssues.isEmpty {
                TemplateGlassModuleCard(titleKey: "templateAuthor.validationTitle") {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        ForEach(Array(Set(model.draft.publishIssues)).sorted(), id: \.self) { key in
                            Label(LocalizedStringKey(key), systemImage: "exclamationmark.circle")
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
        .cyDomainScreen(.topicEditor)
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
        .cyDomainScreen(.topicEditor)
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
            HStack {
                Text("templateAuthor.advancedGroup")
                    .cyText(.bodyMedium, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
            }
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
        .cyGlass(in: Capsule())
    }
}

/// Frosted Liquid Glass module card for grouping per-game authoring controls.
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
        .cyGlass(in: shape)
        .overlay(shape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
    }
}
