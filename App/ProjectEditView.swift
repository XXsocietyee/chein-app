import SwiftUI
import UIKit

@MainActor final class ProjectEditModel: ObservableObject {
    let coordinator: ProjectEditCoordinator
    let storyImagePicker: (() -> any OwnedTopicCoverSelecting)?
    let storyAudioPicker: (() -> any ProjectStoryAudioSelecting)?
    @Published var draft = ProjectEditDraft() {
        didSet {
            draftMutationRevision += 1 // Every setter retires prior chooser captures, including same-byte replacement.
            if oldValue.chapters.map({ [Data($0.id.utf8)] + $0.nodes.map { Data($0.id.utf8) } }) != draft.chapters.map({ [Data($0.id.utf8)] + $0.nodes.map { Data($0.id.utf8) } }) { issueNodeIdentityRevision += 1 }
            if oldValue.tickets.map({ Data($0.id.utf8) }) != draft.tickets.map({ Data($0.id.utf8) }) { issueTicketIdentityRevision += 1 }
            if confirmation != nil {
                let before = ProjectEditPendingMaterials.exactData(oldValue), after = ProjectEditPendingMaterials.exactData(draft)
                if before == nil || after == nil || before != after { cancelReview() }
            }
            if ProjectEditPendingMaterials.exactData(oldValue.pendingMaterials) != ProjectEditPendingMaterials.exactData(draft.pendingMaterials) { materialRevision += 1 }
            if oldValue.chapters.map({ $0.blocks?.map(\.id) }) != draft.chapters.map({ $0.blocks?.map(\.id) }) { storyTopologyRevision += 1 }
            // Captured media gaps retire on exact chapter-content changes as well as order.
            // This monotonic stamp rejects replacing an anchor and restoring the same bytes (ABA).
            let oldStory = ProjectEditPendingMaterials.exactData(oldValue.chapters), newStory = ProjectEditPendingMaterials.exactData(draft.chapters)
            if oldStory == nil || newStory == nil || oldStory != newStory { storyGapRevision += 1 }
            if oldValue.product != draft.product || oldValue.owner != draft.owner ||
                !oldValue.baseRevision.utf8.elementsEqual(draft.baseRevision.utf8) ||
                oldValue.chapters.map(\.id) != draft.chapters.map(\.id) {
                structureRevision += 1
            }
        }
    }
    @Published private(set) var editorIncarnation = UUID()
    /// MP `manageAttributeDefinitions` (初始状态 → 调整定义): bumped to ask the root view for the 主题详情 sheet.
    @Published var topicDetailAsk = 0
    /// In-memory ABA fence for a node draft chooser; not saved or sent to the server.
    private(set) var draftMutationRevision = 0
    private(set) var issueNodeIdentityRevision = 0
    private(set) var issueTicketIdentityRevision = 0
    private(set) var structureRevision = 0
    private(set) var materialRevision = 0
    private(set) var storyTopologyRevision = 0
    private(set) var storyGapRevision = 0
    @Published var confirmation: ProjectEditConfirmation?
    private(set) var reviewLease: ProjectEditPreparedReviewLease?
    private(set) var reviewLocalSaveConfirmed = false
    @Published private(set) var submittedHandoff: PublishingSubmissionHandoff?
    @Published private(set) var revision = 0
    @Published private(set) var busy = false
    private var visit: UUID?
    private var leftBeforeInitialLoad = false
    var ownsVisit: Bool { visit.map(coordinator.ownsEditorVisit) == true }
    private(set) var loadedSnapshot = false
    private var loadedSession: ProjectEditSession?
    private var generation = 0
    private var autosave: Task<Void, Never>?
    private var confirmedLocalExit: (incarnation: UUID, revision: Int, session: ProjectEditSession?)?
    private var observedDraftRevision = -1
    /// C-F3: exact bytes of the last successful on-device save of this editor's draft.
    private(set) var locallySavedBytes: Data?
    private var observedDraftBytes: Data?
    @Published private(set) var incomingSeed: ProjectEditDraft?
    private let seedSession: ProjectEditSession?
    init(coordinator: ProjectEditCoordinator, seed: ProjectEditDraft? = nil, storyImagePicker: (() -> any OwnedTopicCoverSelecting)? = nil, storyAudioPicker: (() -> any ProjectStoryAudioSelecting)? = nil) {
        self.storyAudioPicker = storyAudioPicker; self.storyImagePicker = storyImagePicker; self.coordinator = coordinator; incomingSeed = seed; seedSession = coordinator.session
    }
    func applyIncomingSeed() {
        guard let seed = incomingSeed, seedSession == coordinator.session, fullEdit,
              coordinator.snapshot?.topicID == nil, seed.product == draft.product, seed.owner == draft.owner else { return }
        editorIncarnation = UUID(); draft = seed; incomingSeed = nil; changed()
    }
    var completionRules: Binding<ProjectEditCompletionRules> {
        Binding(get: { (self.draft.completionRules ?? .init(raw: self.draft.preserved["completeRuleJson"])).forProduct(self.draft.product) }, set: { value in
            guard self.fullEdit, !self.completionRules.wrappedValue.readOnly else { return }
            self.draft.completionRules = value
        })
    }
    var rewards: Binding<PublishingTopicRewards> {
        Binding(get: { PublishingTopicRewards(draft: self.draft) }, set: { value in
            guard self.fullEdit else { return }; self.draft = value.updatingDraft(self.draft)
        })
    }
    var canEdit: Bool { ownsVisit && !coordinator.isReadOnly && !coordinator.hasUnconfirmedChapterRemoval && loadedSnapshot && loadedSession == coordinator.session && coordinator.snapshot != nil && !busy && !coordinator.isLocked && coordinator.state != .simulated && coordinator.state != .acknowledged && coordinator.state != .blocked && !hasRestore }
    var canReview: Bool { currentReviewLease() != nil }
    var canSaveLocal: Bool { canEdit && coordinator.session != nil }
    var fullEdit: Bool { canEdit && coordinator.snapshot?.scope == .full }
    var hasRestore: Bool { switch coordinator.restore { case .missing: return false; default: return true } }
    var canRestore: Bool { guard !coordinator.isReadOnly else { return false }; if case .ready = coordinator.restore { return true }; return false }
    var restoreKey: String {
        switch coordinator.restore {
        case .ready: return "projectEdit.restoreAvailable"
        case .revisionConflict: return "projectEdit.revisionConflict"
        case .memberMismatch: return "projectEdit.memberMismatch"
        case .incompatible: return "projectEdit.incompatible"
        case .unavailable: return "projectEdit.localFailed"
        case .missing: return "projectEdit.localEmpty"
        }
    }
    func load(force: Bool = false) async {
        guard !Task.isCancelled, !leftBeforeInitialLoad else { return }
        if let visit { guard coordinator.ownsEditorVisit(visit) else { return } }
        else { let claimed = UUID(); visit = claimed; coordinator.beginEditorVisit(claimed) }
        if !force, loadedSnapshot, loadedSession == coordinator.session, coordinator.snapshot != nil { return }
        editorIncarnation = UUID(); generation += 1; let stamp = generation; autosave?.cancel(); draft = .init(); cancelReview(); submittedHandoff = nil; loadedSession = nil; loadedSnapshot = false; busy = true
        if seedSession != coordinator.session { incomingSeed = nil }
        coordinator.synchronizeSession(); await coordinator.load()
        guard generation == stamp, ownsVisit else { return }
        if let snapshot = coordinator.snapshot { draft = snapshot.draft; loadedSession = coordinator.session; loadedSnapshot = true }
        busy = false; applyIncomingSeed(); acknowledgeDraftObservation(); revision += 1
    }
    var submissionEvidence: PublishingSubmissionHandoff? {
        guard ownsVisit, loadedSession == coordinator.session, let session = coordinator.session,
              coordinator.state == .acknowledged, coordinator.pending?.ownerKey == session.ownerKey else { return nil }
        return PublishingSubmissionHandoff(pending: coordinator.pending, draft: draft)
    }
    @Published private var lastCoverSelection: (operationID: UUID, receipt: OwnedTopicCoverSelectionReceipt)?
    var coverSelectionNotice: OwnedTopicCoverSelectionReceipt? {
        guard let value = lastCoverSelection, submissionEvidence?.operationID == value.operationID,
              coordinator.session?.accountID == value.receipt.asset.ownerMemberID else { return nil }; return value.receipt
    }
    func recordCoverSelection(_ receipt: OwnedTopicCoverSelectionReceipt, operationID: UUID) {
        guard !coordinator.isReadOnly, submissionEvidence?.operationID == operationID, coordinator.session?.accountID == receipt.asset.ownerMemberID else { return }
        lastCoverSelection = (operationID,receipt)
    }
    var coverSelectionIsResolved: Bool {
        guard let journal = coordinator.ownedCoverJournal else { return true }
        guard let session = coordinator.session, let topic = coordinator.pending?.completedTopicID,
              let snapshot = try? journal.read(session: session, topicID: topic) else { return false }
        return snapshot.currentSelection == nil || snapshot.currentSelection?.receipt != nil
    }
    func approvedReleaseReadScope() -> (target: ApprovedTopicReleaseReadTarget, reviewSnapshot: ApprovedTopicReviewJournal.Snapshot?)? {
        guard submissionEvidence != nil, coverSelectionIsResolved, let pending = coordinator.pending, let session = coordinator.session else { return nil }
        if let journal = coordinator.releaseReviewJournal {
            guard let saved = try? journal.read(session: session, topicID: pending.completedTopicID ?? 0),
                  let target = ApprovedTopicReleaseReadTarget(pending: pending, session: session, reviewSnapshot: saved) else { return nil }
            return (target, saved)
        }
        guard let target = ApprovedTopicReleaseReadTarget(pending: pending, session: session) else { return nil }; return (target, nil)
    }
    var approvedReleaseReadTarget: ApprovedTopicReleaseReadTarget? { approvedReleaseReadScope()?.target }
    var approvedReleaseReadIsConfigured: Bool {
        guard submissionEvidence != nil, let session = coordinator.session,
              approvedReleaseReadTarget != nil,
              let source = coordinator.releasePreparationSource else { return false }
        return source.isCurrent(session: session)
    }
    func submissionIsCurrent(_ receipt: PublishingSubmissionHandoff, incarnation: UUID) -> Bool {
        editorIncarnation == incarnation && submissionEvidence == receipt && submittedHandoff?.id == receipt.id
    }
    struct SubmissionDestination: Identifiable, Hashable {
        nonisolated let id = UUID()
        let receipt: PublishingSubmissionHandoff
        let session: ProjectEditSession
        let visit: UUID
        nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }
    func submissionDestination(_ receipt: PublishingSubmissionHandoff, incarnation: UUID) -> SubmissionDestination? {
        guard submissionIsCurrent(receipt, incarnation: incarnation), let session = coordinator.session,
              let visit else { return nil }
        return .init(receipt: receipt, session: session, visit: visit)
    }
    func submissionDestinationIsCurrent(_ destination: SubmissionDestination) -> Bool {
        // Pushing the host calls leave(), which retires editor controls but not this visit.
        // A different editor visit, session or acknowledgment must still retire the host.
        visit == destination.visit && coordinator.ownsEditorVisit(destination.visit) &&
            coordinator.session == destination.session && submissionEvidence == destination.receipt
    }
    func invalidateStarterLease() { editorIncarnation = UUID() }
    private func acknowledgeDraftObservation() {
        observedDraftRevision = draftMutationRevision
        observedDraftBytes = ProjectEditPendingMaterials.exactData(draft)
    }
    func observeDraftMutation() {
        guard observedDraftRevision != draftMutationRevision else { return }
        let previous = observedDraftBytes, current = ProjectEditPendingMaterials.exactData(draft)
        observedDraftRevision = draftMutationRevision; observedDraftBytes = current
        // String/Equatable collapses NFC/NFD. Revision wakes us; exact bytes decide.
        // Encoding failure is unknown, never evidence of a same-content no-op.
        guard canEdit, previous == nil || current == nil || previous != current else { return }
        changed()
    }
    func changed() {
        acknowledgeDraftObservation(); cancelReview(); autosave?.cancel()
        guard canEdit else { return }
        autosave = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 400_000_000) } catch { return }
            guard !Task.isCancelled else { return }; self?.saveLocal()
        }
    }
    func persistLocalChange(_ value: ProjectEditDraft, lease: ProjectEditStarterController.Lease) -> Bool {
        guard isCurrentStarterLease(lease), value.product == draft.product, value.owner == draft.owner,
              value.baseRevision.utf8.elementsEqual(draft.baseRevision.utf8) else { return false }
        autosave?.cancel(); cancelReview()
        guard coordinator.saveLocal(value) else { revision += 1; return false }
        draft = value; acknowledgeDraftObservation(); noteLocalSave(); revision += 1; return true
    }
    func canReplaceExistingStoryDraft() -> Bool { fullEdit && coordinator.canReplaceExistingStoryDraft(draft) }
    func persistExistingStoryChange(_ value: ProjectEditDraft, lease: ProjectEditStarterController.Lease) -> Bool {
        guard isCurrentStarterLease(lease), canReplaceExistingStoryDraft(), value.product == draft.product, value.owner == draft.owner,
              value.baseRevision.utf8.elementsEqual(draft.baseRevision.utf8) else { return false }
        autosave?.cancel(); cancelReview()
        guard coordinator.replaceExistingStoryDraft(value, replacing: draft) else { revision += 1; return false }
        draft = value; acknowledgeDraftObservation(); noteLocalSave(); revision += 1; return true
    }
    func saveLocal() { guard canSaveLocal else { return }; if coordinator.saveLocal(draft) { acknowledgeDraftObservation(); noteLocalSave() }; revision += 1 }
    private func noteLocalSave() { locallySavedBytes = ProjectEditPendingMaterials.exactData(draft) }
    /// C-F3 (T&C §3): Back needs the exit guard only while this editor holds bytes that are neither the loaded
    /// baseline nor already saved on the device; otherwise the system back and its edge swipe stay (leave()
    /// still saves locally on the way out).
    var exitNeedsGuard: Bool {
        guard canEdit else { return false }
        guard let bytes = ProjectEditPendingMaterials.exactData(draft) else { return true }
        if let saved = locallySavedBytes, saved == bytes { return false }
        if let baseline = coordinator.snapshot.flatMap({ ProjectEditPendingMaterials.exactData($0.draft) }), baseline == bytes { return false }
        return true
    }
    /// The normal Back decision needs the actual existing local-save result.
    func saveLocalForExit() -> Bool {
        autosave?.cancel()
        guard canSaveLocal else { return false }
        let saved = coordinator.saveLocal(draft)
        if saved { acknowledgeDraftObservation(); noteLocalSave() }; revision += 1; return saved
    }
    func confirmLocalExit() { autosave?.cancel(); confirmedLocalExit = (editorIncarnation, draftMutationRevision, coordinator.session) }
    func restore() { guard ownsVisit else { return }; cancelReview(); editorIncarnation = UUID(); autosave?.cancel(); if let value = coordinator.restoredDraft() { draft = value; noteLocalSave() }; acknowledgeDraftObservation(); revision += 1 }
    func discard() { guard ownsVisit else { return }; cancelReview(); editorIncarnation = UUID(); autosave?.cancel(); coordinator.discardLocalDraft(); locallySavedBytes = nil; acknowledgeDraftObservation(); revision += 1 }
    func review(intent: ProjectEditSubmissionIntent = .ordinary) {
        guard let lease = currentReviewLease() else { return }
        autosave?.cancel(); let saved = coordinator.saveLocal(draft); coordinator.prepare(draft, intent: intent)
        if saved { noteLocalSave() }
        guard currentReviewLease() == lease else { cancelReview(); return }
        acknowledgeDraftObservation(); reviewLease = lease; reviewLocalSaveConfirmed = saved; confirmation = coordinator.confirmation; revision += 1
    }
    func cancelReview() { confirmation = nil; reviewLease = nil; reviewLocalSaveConfirmed = false; if ownsVisit { coordinator.cancelReview() } }
    func submit(_ value: ProjectEditConfirmation) async {
        guard reviewIsCurrent(value), canEdit, !busy else { return }
        let stamp = generation; autosave?.cancel(); confirmation = nil; busy = true
        await coordinator.confirm(value); guard generation == stamp, ownsVisit else { return }; busy = false
        if coordinator.state == .acknowledged && !coordinator.savedCloudDraft { submittedHandoff = PublishingSubmissionHandoff(pending: coordinator.pending, draft: value.draft) }
        revision += 1
    }
    func continueAcknowledged(_ expected: ProjectEditContinuation) async {
        guard ownsVisit, !busy, coordinator.canContinueAcknowledged else { return }
        let stamp = generation; busy = true; autosave?.cancel(); cancelReview()
        let success = await coordinator.continueAcknowledged(expected)
        guard generation == stamp, ownsVisit else { return }; busy = false
        if success, let snapshot = coordinator.snapshot {
            editorIncarnation = UUID(); draft = snapshot.draft; loadedSnapshot = true
            loadedSession = coordinator.session; submittedHandoff = nil; acknowledgeDraftObservation()
        }
        revision += 1
    }
    func resumeOriginalProcessing() async {
        guard ownsVisit, !busy, coordinator.canResumePostProcessing else { return }
        let stamp = generation; busy = true
        await coordinator.resumePostProcessing()
        guard generation == stamp, ownsVisit else { return }; busy = false; revision += 1
    }
    func check() async { guard ownsVisit else { return }; let stamp = generation; busy = true; await coordinator.checkOutcome(); guard generation == stamp, ownsVisit else { return }; busy = false; revision += 1 }
    func leave() {
        if visit == nil { leftBeforeInitialLoad = true }; guard ownsVisit else { return }
        let confirmed = confirmedLocalExit.map { $0.incarnation == editorIncarnation && $0.revision == draftMutationRevision && $0.session == coordinator.session } == true
        confirmedLocalExit = nil; generation += 1; editorIncarnation = UUID(); autosave?.cancel()
        if !confirmed { saveLocal() }
        coordinator.leaveScreen(); cancelReview(); busy = false; revision += 1
    }
    func chapter(_ id: String) -> Binding<ProjectEditChapter> {
        Binding(get: { self.draft.chapters.first { $0.id == id } ?? .init() }, set: { value in
            guard self.fullEdit, let i = self.draft.chapters.firstIndex(where: { $0.id == id }) else { return }; self.draft.chapters[i] = value
        })
    }
    func ticketDateSync(_ id: String) -> Binding<Bool> {
        Binding(get: { self.draft.product == .freeExplore && self.ticket(id).wrappedValue.syncsWithThemeDates }, set: { enabled in
            guard self.fullEdit, let index = self.draft.tickets.firstIndex(where: { $0.id == id }) else { return }
            var value = self.draft.tickets[index]
            guard (try? value.setThemeDateSync(enabled, in: self.draft)) != nil else { return }
            self.draft.tickets[index] = value
        })
    }
    func ticket(_ id: String) -> Binding<ProjectEditTicket> {
        Binding(get: { self.draft.tickets.first { $0.id == id } ?? .init() }, set: { value in
            guard self.fullEdit, let i = self.draft.tickets.firstIndex(where: { $0.id == id }) else { return }; self.draft.tickets[i] = value
        })
    }
}

/// The same mounted observer is exercised by the focused app-hosted regression.
@MainActor struct ProjectEditAutosaveObservation: ViewModifier {
    @ObservedObject var model: ProjectEditModel
    func body(content: Content) -> some View {
        content.onChange(of: model.draftMutationRevision) { _, _ in model.observeDraftMutation() }
    }
}

/// Present in a NavigationStack. The parent owns/retains the coordinator and supplies a
/// live account+credential epoch. Sessions changing dismiss all child editor destinations.
@MainActor struct ProjectEditView: View {
    @StateObject private var model: ProjectEditModel
    @StateObject private var starter: ProjectEditStarterController
    @StateObject private var pending: ProjectEditPendingController
    @StateObject private var chapterRemoval: ProjectChapterRemovalController
    @StateObject private var issueNavigation: ProjectEditIssueNavigation
    @StateObject private var modeReview: ProjectEditModeReviewController
    private let ownedCoverPicker: (() -> any OwnedTopicCoverSelecting)?
    @StateObject private var ownedCover: OwnedTopicCoverAuthorPresentation
    @StateObject private var approvedRelease: ApprovedReleaseAuthorPresentation
    @StateObject private var reviewRequest: ApprovedTopicReviewPresentation
    @Environment(\.locale) private var locale
    @Environment(\.projectEditClubCatalog) private var clubCatalog
    @State private var ownedClubs: [ProjectEditClubOption] = []
    // r11 N-32: the unused `CYDomainPalette(.topicEditor)` accessor is gone; the page uses system tint / semantic colours.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var discardConfirmation = false
    @State private var showsSignIn = false
    @State private var copiedCoordinator: ProjectEditCoordinator?
    @State private var showingCopy = false
    @State private var modeCopyFailed = false
    @State private var submission: PublishingSubmissionHandoff?
    @State private var submittedResource: ProjectEditModel.SubmissionDestination?
    @State private var handledSubmission: UUID?
    @State private var activeEditorModal: EditorParityModal?
    @State private var toastMessage: String?
    @State private var lastToastMessageKey: String?
    @State private var lastToastCloudSaved = false
    @State private var lastToastAcknowledged = false
    @FocusState private var focusedField: String?
    @State private var canvas: ProjectEditCanvas = .list
    @State private var dropTargetChapterID: String?
    @State private var replacingPlace: ProjectEditPlaceTarget?
    @State private var topicDetailRequest: ProjectEditTopicDetailRequest?
    @State private var ticketSettingsRequest: ProjectEditTicketSettingsRequest?
    @State private var showsThemeLookSheet = false
    /// MP `_locateStructureIssue('endings')`: the 运行结局 sheet, opened from its 发布前需要修改 row.
    @State private var runtimeEndingsOpen = false
    /// V14 creator tool: 封面裁剪 sheet backed by `TemplateImageCropView`.
    @State private var coverCropDraft: TemplateImageCropDraft?
    @State private var preparingCoverCrop = false
    @Environment(\.playerContentImageUploader) private var coverImageUploader
    @StateObject private var undoCenter = ProjectEditUndoCenter()
    /// fix/1128c-ai-showcase (H-08b): the AI safety precheck runs before the publish step, as MP fabu does.
    @StateObject private var aiPrecheck = AISafetyPrecheckGate()
    @Environment(\.aiSafetyPrecheckSource) private var aiSafetySource
    @Environment(\.undoManager) private var undoManager

    private enum EditorParityModal: String, Identifiable {
        case draftConflict, clearLocalDraft, prePublishTip
        var id: String { rawValue }
    }
    let sessionRevision: UInt64
    var publisherClient: PublisherLifecycleHTTP? = nil
    var publisherHost: ((PublishedResource) -> AnyView)? = nil
    var cloudDraftProjectsHost: (() -> AnyView)? = nil
    init(coordinator: ProjectEditCoordinator, sessionRevision: UInt64, seed: ProjectEditDraft? = nil, publisherClient: PublisherLifecycleHTTP? = nil, publisherHost: ((PublishedResource) -> AnyView)? = nil, cloudDraftProjectsHost: (() -> AnyView)? = nil, ownedCoverPicker: (() -> any OwnedTopicCoverSelecting)? = nil, storyImagePicker: (() -> any OwnedTopicCoverSelecting)? = nil, storyAudioPicker: (() -> any ProjectStoryAudioSelecting)? = nil) {
        self.publisherClient = publisherClient; self.publisherHost = publisherHost; self.cloudDraftProjectsHost = cloudDraftProjectsHost; self.ownedCoverPicker = ownedCoverPicker
        let value = ProjectEditModel(coordinator: coordinator, seed: seed, storyImagePicker: storyImagePicker, storyAudioPicker: storyAudioPicker)
        _model = StateObject(wrappedValue: value); _starter = StateObject(wrappedValue: .init(model: value)); _pending = StateObject(wrappedValue: .init(model: value)); _chapterRemoval = StateObject(wrappedValue: .init(model: value)); _issueNavigation = StateObject(wrappedValue: .init(model: value)); _modeReview = StateObject(wrappedValue: .init(model: value)); _ownedCover = StateObject(wrappedValue: .init(model: value)); _approvedRelease = StateObject(wrappedValue: .init(model: value)); _reviewRequest = StateObject(wrappedValue: .init(model: value)); self.sessionRevision = sessionRevision
    }
    /// verify-r2 N-01: the topic-editor domain wraps the whole page, so the page ground, the bottom bar and every
    /// modifier in the chain (not only the Form) are light when this is pushed from the dark player shell.
    /// C-F14b (r9): MP fabu/index.js:6540-6551 `_ticketMissing` — 档期 + 票务 validation keys (+ 实名 cells, which this
    /// editor does not collect, so 0). Core ids map to the MP keys: start/end/deadline → startDate/endDate/recruitDeadline.
    private var ticketGap: ProjectEditTicketGap {
        guard let scope = model.coordinator.snapshot?.scope else { return .init(dates: 0, tickets: 0, identity: 0) }
        let mpKeys: [String: String] = ["start": "startDate", "end": "endDate", "deadline": "recruitDeadline"]
        let keys = ProjectEditValidation.issues(model.draft, scope: scope).map { mpKeys[$0.id] ?? $0.id }
        return ProjectEditTicketGap.count(errorKeys: keys, identityRequired: false, identityRegistered: true,
                                          realName: "", idCard: "", consented: true)
    }
    private var ticketGapTotal: Int { ticketGap.total }

    private var activeThemeLook: CYThemeLook {
        let neon = ProjectEditLook.styleDefinition(model.draft.preserved).params.first { $0.key == "neon" }
        return CYThemeLook(
            style: ProjectEditLook.style(model.draft.preserved),
            palette: ProjectEditLook.palette(model.draft.preserved),
            neon: neon.map { ProjectEditLook.param(model.draft.preserved, $0) }
        ) ?? CYThemeLook(style: .stardust)
    }

    private var totalStopsCount: Int {
        model.draft.chapters.reduce(0) { $0 + $1.nodes.count }
    }

    private var activeLookName: String {
        switch activeThemeLook.style {
        case .stardust: return isChinese ? "星尘微光" : "Stardust"
        case .paper: return isChinese ? "旧纸手账" : "Paper"
        case .survival: return isChinese ? "荒野求生" : "Survival"
        case .cyber: return isChinese ? "赛博霓虹" : "Cyber"
        }
    }

    var body: some View {
        pageBody
            .cyCreatorAuthoringRoot()
            .cySheet(isPresented: $showsSignIn) { LoginView(intent: .player) }
            .cySheet(isPresented: $showsThemeLookSheet) {
                themeLookSheet
                    .cyCreatorAuthoringRoot()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .cySheet(item: $coverCropDraft) { draft in
                ScrollView {
                    TemplateImageCropView(
                        draft: draft,
                        confirm: { id, rect in
                            handleCoverCropConfirm(id: id, draft: draft, rect: rect)
                        },
                        cancel: { id in
                            if coverCropDraft?.id == id { coverCropDraft = nil }
                        }
                    )
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.vertical, CYDS.Space.x4)
                }
                .background(CYDS.Tone.bg.ignoresSafeArea())
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .cyCreatorAuthoringRoot()
            }
    }
    @ViewBuilder private var pageBody: some View {
        let opening = model.captureStarterLease()
        let issueRows = issueNavigation.rows(model.coordinator.issues)
        let modePresentation = modeReview.presentation
        let coverPresentation = ownedCover.presentation
        let releasePresentation = approvedRelease.presentation
        let reviewRequestPresentation = reviewRequest.presentation
        let presentedSubmission = submission
        let submissionIncarnation = model.editorIncarnation
        let copiedTarget = copiedCoordinator
        ZStack {
            CYDS.Tone.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                if canvas == .map, model.coordinator.snapshot != nil {
                    ProjectEditNodeMap(chapters: model.draft.chapters, edgeToEdge: true) { chapterID, nodeID in
                        ProjectEditNodeView(model: model, chapterID: chapterID, nodeID: nodeID)
                            .cyCreatorAuthoringRoot()
                    }
                    .id("project-issue-anchor-map")
                }
                ScrollViewReader { _ in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                            if canvas == .map, model.coordinator.snapshot != nil {
                                HStack {
                                    Spacer(minLength: 0)
                                    Capsule()
                                        .fill(CYDS.Tone.hairline)
                                        .frame(width: CYDS.Size.grabWidth, height: CYDS.Size.grabHeight)
                                    Spacer(minLength: 0)
                                }
                                .padding(.top, CYDS.Space.x1)
                            }
                            if model.coordinator.snapshot != nil {
                                overviewHeaderSection
                                ProjectEditTopicCard(
                                    name: model.draft.name,
                                    cover: model.draft.imgUrl,
                                    missing: ProjectEditTopicCard.missingCount(model.draft)
                                ) {
                                    topicDetailRequest = ProjectEditTopicDetailRequest(anchor: nil)
                                }
                                quickModulesGrid
                                // pp6 (MP fabu/index.wxml 角色 pd-entry-card, cast-contract-1119): under the 模式 / 票务
                                // cards, city mode and not a whitelist edit — switch + count; the card opens 角色.
                                if model.draft.product == .city, model.coordinator.snapshot?.scope != .whitelist {
                                    pp6CastEntryCard
                                }
                                if let pendingMaterials = model.draft.pendingMaterials, !pendingMaterials.isEmpty {
                                    creatorCard {
                                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                            ProjectEditPendingSection(model: model, controller: pending)
                                        }
                                    }
                                    .id("project-issue-anchor-pending")
                                }
                                mainPageLocationTodos
                                chapterStructure(opening: opening).id("project-issue-anchor-chapters")
                            }
                            overviewStatusAndAuxiliaryModules(issueRows: issueRows)
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        // MP fabu .pd-title-field: the page title starts `--cy-space-2` (16rpx) under the nav bar.
                        .padding(.top, CYDS.Space.x2)
                        .padding(.bottom, CYDS.Space.x8)
                    }
                }
                .background(
                    canvas == .map
                        ? AnyShapeStyle(CYDS.Tone.bg)
                        : AnyShapeStyle(Color.clear)
                )
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: canvas == .map ? CYDS.Radius.sheet : 0,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: canvas == .map ? CYDS.Radius.sheet : 0,
                        style: .continuous
                    )
                )
            }
        }
        .disabled(model.busy)
        .animation(EditorKitMotion.move(reduceMotion: reduceMotion), value: model.draft.chapters.map(\.id))
        .animation(EditorKitMotion.move(reduceMotion: reduceMotion), value: model.draft.tickets.map(\.id))
        .animation(EditorKitMotion.move(reduceMotion: reduceMotion), value: canvas)
        .editorToast($undoCenter.toast)
        .navigationTitle(OpsR3Text.string("editor.title", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: CYSpacing.xs) {
                    // r10 C-F4: MP fabu/index.js (saveDraft=1) has 保存草稿 (server draft) + 下一步 in the bar; the
                    // app-only 存到本机 lives in this ⋯ menu.
                    Menu {
                            Button { focusedField = nil; model.saveLocal() } label: {
                                Text("projectEdit.saveLocal")
                            }
                                .disabled(!model.canSaveLocal)
                                .accessibilityIdentifier("projectEdit.saveLocal")
                            if model.canRestore {
                                Button(MerchantCloseCopy.text("使用本地/已保存草稿", "Draft Version Choice", locale)) { activeEditorModal = .draftConflict }
                            }
                            if model.canEdit {
                                Button(MerchantCloseCopy.text("清空本地草稿", "Clear Local Draft", locale), role: .destructive) { activeEditorModal = .clearLocalDraft }
                            }
                            if model.canReview {
                                Button(MerchantCloseCopy.text("发布前提示", "Pre-publish Check", locale)) { activeEditorModal = .prePublishTip }
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .accessibilityLabel(MerchantCloseCopy.text("草稿与规则弹窗", "Draft and rule actions", locale))
                        }
                        .accessibilityIdentifier("projectEdit.more")
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            bottomAuthoringDock(opening: opening)
        }
        .task(id: sessionRevision) { await model.load() }
        .modifier(AISafetyPrecheckPresenter(gate: aiPrecheck))
        .onChange(of: sessionRevision) { _, _ in aiPrecheck.reset() }
        .onAppear { undoCenter.attach(undoManager); chapterRemoval.onRemoved = { previous, removed in recordChapterRemoval(previous: previous, removed: removed) } }
        .modifier(TemplateLocationTodosHost(topicID: model.coordinator.snapshot?.topicID, scope: model.draft.owner.rawValue))
        .modifier(ProjectEditAutosaveObservation(model: model))
        .modifier(ProjectEditExitGuard(model: model, overlaysOpen: {
            discardConfirmation || showingCopy || submittedResource != nil || submission != nil ||
                modeReview.presentation != nil || ownedCover.presentation != nil || approvedRelease.presentation != nil ||
                reviewRequest.presentation != nil || starter.destination != nil || pending.destination != nil ||
                issueNavigation.destination != nil || model.confirmation != nil || topicDetailRequest != nil ||
                ticketSettingsRequest != nil || runtimeEndingsOpen || coverCropDraft != nil
        }))
        .modifier(ProjectEditIssueNavigationPresentation(controller: issueNavigation))
        .modifier(ProjectEditTopicDetailHost(request: $topicDetailRequest, rootRequestID: issueNavigation.rootRequest?.id,
                                             rootAnchor: issueNavigation.rootRequest?.capture.location.anchor) { anchor in
            topicDetailSheet(anchor: anchor)
        })
        .modifier(ProjectEditTicketSettingsHost(request: $ticketSettingsRequest, rootRequestID: issueNavigation.rootRequest?.id,
                                                rootAnchor: issueNavigation.rootRequest?.capture.location.anchor) { anchor in
            ticketSettingsPage(anchor: anchor)
        })
        .modifier(ProjectRuntimeEndingsHost(model: model, isPresented: $runtimeEndingsOpen,
                                            rootRequestID: issueNavigation.rootRequest?.id,
                                            rootAnchor: issueNavigation.rootRequest?.capture.location.anchor))
        .onChange(of: model.topicDetailAsk) { _, _ in topicDetailRequest = ProjectEditTopicDetailRequest(anchor: nil) }
        .onChange(of: model.revision) { _, _ in
            if model.coordinator.state == .acknowledged, let next = model.submittedHandoff, next.id != handledSubmission {
                handledSubmission = next.id; submission = next
            }
            let messageKey = model.coordinator.messageKey
            if messageKey != lastToastMessageKey {
                lastToastMessageKey = messageKey
                // The save chip already says 已存; an autosave never toasts on top of the editor's own toasts.
                if let messageKey, messageKey != "projectEdit.localSaved" {
                    toastMessage = appLocalized(String.LocalizationValue(messageKey), locale: locale)
                }
            }
            let cloudSaved = model.coordinator.savedCloudDraft
            if cloudSaved && !lastToastCloudSaved {
                toastMessage = appLocalized("cloudDraft.saved", locale: locale)
            }
            lastToastCloudSaved = cloudSaved
            let acknowledged = model.coordinator.state == .acknowledged && !cloudSaved
            if acknowledged && !lastToastAcknowledged {
                // MP fabu/index.js:7975, 8511-8516: 已提交审核 only while review is pending; a published route says
                // 自由探索已发布 / 城市路线已发布. An unknown acknowledgement keeps the cautious 已提交审核.
                let ack = model.coordinator.pending?.bundleAcknowledgment
                let pendingReview = ack.map { $0.commercialAwaitingReview == true || (!$0.published && ["PENDING", "ESCALATED"].contains($0.reviewState)) } ?? true
                if pendingReview {
                    toastMessage = MerchantCloseCopy.text("已提交审核", "Submitted for review", locale)
                } else if model.draft.product == .freeExplore {
                    toastMessage = MerchantCloseCopy.text("自由探索已发布", "Free explore published", locale)
                } else {
                    toastMessage = MerchantCloseCopy.text("城市路线已发布", "City route published", locale)
                }
            }
            lastToastAcknowledged = acknowledged
        }
        .onChange(of: sessionRevision) { _, _ in issueNavigation.retire(); chapterRemoval.retire(); if let modePresentation { modeReview.dismiss(modePresentation) }; showingCopy = false; copiedCoordinator = nil; submission = nil; submittedResource = nil; handledSubmission = nil; coverCropDraft = nil }
        .navigationDestination(isPresented: Binding(get: { showingCopy && copiedCoordinator === copiedTarget }, set: { showing in
            guard let copiedTarget, copiedCoordinator === copiedTarget else { return }; showingCopy = showing
        })) {
            if let copiedTarget { AnyView(ProjectEditView(coordinator: copiedTarget, sessionRevision: sessionRevision, publisherClient: publisherClient, publisherHost: publisherHost, cloudDraftProjectsHost: cloudDraftProjectsHost)) }
        }
        .navigationDestination(item: $replacingPlace) { target in
            ProjectEditNodeView(model: model, chapterID: target.chapterID, nodeID: target.nodeID)
                .cyCreatorAuthoringRoot()
        }
        .navigationDestination(item: $submittedResource) { destination in
            if model.submissionDestinationIsCurrent(destination), let publisherHost {
                publisherHost(destination.receipt.resource)
            } else { Text("discovery.templateSessionChanged") }
        }
        .cySheet(item: modeReview.binding(modePresentation)) { original in
            ProjectEditModeReviewSheet(controller: modeReview, original: original, finished: { created in
                copiedCoordinator = created; showingCopy = true; modeCopyFailed = false
            }, failed: { modeCopyFailed = true })
            .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
            .cyCreatorAuthoringRoot()
        }
        .cySheet(item: submissionBinding(presentedSubmission: presentedSubmission, submissionIncarnation: submissionIncarnation)) { receipt in
            submissionResult(receipt: receipt, submissionIncarnation: submissionIncarnation)
                .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
                .cyCreatorAuthoringRoot()
        }
        .cySheet(item: ownedCover.binding(coverPresentation)) { original in
            OwnedTopicCoverAuthorView(original: original, mayChange: { ownedCover.mayChange(original.opening) },
                selected: { ownedCover.acceptedSelection($0); reviewRequest.retire(); approvedRelease.retire() }, close: { ownedCover.close(original) }, picker: ownedCoverPicker?())
                .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
                .cyCreatorAuthoringRoot()
        }
        .cySheet(item: approvedRelease.binding(releasePresentation)) { original in
            if approvedRelease.isPresented(original) {
                ApprovedReleasePreparationView(original: original) { approvedRelease.close(original) }
                    .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
                    .cyCreatorAuthoringRoot()
            }
        }
        .cySheet(item: reviewRequest.binding(reviewRequestPresentation)) { original in
            Group {
                if reviewRequest.isPresented(original) { ApprovedTopicReviewRequestView(original: original) { reviewRequest.close(original) } }
            }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
            .cyCreatorAuthoringRoot()
        }
        .modifier(ProjectEditStarterPresentation(model: model, controller: starter))
        .modifier(ProjectEditPendingPresentation(model: model, controller: pending))
        .modifier(ProjectChapterRemovalPresentation(model: model, controller: chapterRemoval))
        .onDisappear { if let coverPresentation { ownedCover.close(coverPresentation) }; reviewRequest.retire(); approvedRelease.retire(); chapterRemoval.retire(); starter.retire(); pending.retire(); model.leave() }
        .modifier(ProjectEditPreparedReviewPresentation(model: model))
        .cyModalConfirm(
            isPresented: discardConfirmation,
            title: appLocalized("projectEdit.discardTitle", locale: locale),
            message: appLocalized("projectEdit.discardHint", locale: locale),
            cancelTitle: appLocalized("action.cancel", locale: locale),
            confirmTitle: appLocalized("projectEdit.discardLocal", locale: locale),
            isDestructive: true,
            onCancel: { discardConfirmation = false },
            onConfirm: { discardConfirmation = false; model.discard() }
        )
        .cyRevolutConfirmModal(
            isPresented: editorParityAlertPresented,
            title: activeEditorModal.map { editorParityCopy($0).title } ?? "",
            message: activeEditorModal.map { editorParityCopy($0).message },
            primaryTitle: activeEditorModal.map { editorParityCopy($0).primary } ?? "",
            secondaryTitle: activeEditorModal.map { editorParityCopy($0).secondary } ?? "",
            onPrimary: handleEditorParityPrimary,
            onSecondary: handleEditorParitySecondary
        )
        .cyToast(verbatimMessage: $toastMessage)
    }
    private var editorParityAlertPresented: Binding<Bool> {
        Binding(get: { activeEditorModal != nil }, set: { shown in if !shown { activeEditorModal = nil } })
    }
    private func editorParityCopy(_ modal: EditorParityModal) -> (title: String, message: String, primary: String, secondary: String) {
        switch modal {
        case .draftConflict:
            return (MerchantCloseCopy.text("草稿版本选择", "Choose Draft Version", locale),
                    MerchantCloseCopy.text("检测到本机存在未上传的改动，请选择保留版本。", "Unsynced local changes detected. Choose which version to keep.", locale),
                    MerchantCloseCopy.text("使用本地草稿", "Use Local Draft", locale),
                    MerchantCloseCopy.text("使用已保存版本", "Use Saved Version", locale))
        case .clearLocalDraft:
            return (MerchantCloseCopy.text("清空本地草稿？", "Clear Local Draft?", locale),
                    MerchantCloseCopy.text("当前未发布的章节和待编排素材都会从本机删除。", "Unpublished chapters and pending media will be removed from this device.", locale),
                    MerchantCloseCopy.text("清空", "Clear", locale),
                    MerchantCloseCopy.text("取消", "Cancel", locale))
        case .prePublishTip:
            return (MerchantCloseCopy.text("发布前提示", "Pre-publish Reminder", locale),
                    MerchantCloseCopy.text("请确认路线节点、参与说明及时间设置无误后再提交发布。", "Verify nodes, instructions, and schedule before publishing.", locale),
                    MerchantCloseCopy.text("继续发布", "Continue Publish", locale),
                    MerchantCloseCopy.text("再改改", "Keep editing", locale))
        }
    }
    private func handleEditorParityPrimary() {
        guard let modal = activeEditorModal else { return }
        activeEditorModal = nil
        switch modal {
        case .draftConflict:
            guard model.canRestore else { return }
            model.restore()
            toastMessage = MerchantCloseCopy.text("已恢复本地草稿", "Local draft restored", locale)
        case .clearLocalDraft:
            model.discard()
            toastMessage = MerchantCloseCopy.text("已清空本地草稿", "Local draft cleared", locale)
        case .prePublishTip:
            model.review(intent: model.coordinator.canSubmitServerDraft ? .submitServerDraft : .ordinary)
        }
    }
    private func handleEditorParitySecondary() {
        let modal = activeEditorModal
        activeEditorModal = nil
        if modal == .draftConflict, model.canRestore {
            model.discard()
        }
    }
    /// H-08b: AI safety precheck first (degrades to pass), then the existing review step.
    private func precheckThenReview(_ intent: ProjectEditSubmissionIntent) {
        aiPrecheck.begin(draft: model.draft, source: aiSafetySource) { model.review(intent: intent) }
    }
    private func submissionBinding(presentedSubmission: PublishingSubmissionHandoff?, submissionIncarnation: UUID) -> Binding<PublishingSubmissionHandoff?> {
        Binding<PublishingSubmissionHandoff?>(get: { () -> PublishingSubmissionHandoff? in
            guard let original = presentedSubmission, model.submissionIsCurrent(original, incarnation: submissionIncarnation), submission?.id == original.id else { return nil }
            return submission
        }, set: { (next: PublishingSubmissionHandoff?) in
            guard model.editorIncarnation == submissionIncarnation, next == nil, let presentedSubmission, submission?.id == presentedSubmission.id else { return }; submission = nil
        })
    }
    @ViewBuilder private func submissionResult(receipt: PublishingSubmissionHandoff, submissionIncarnation: UUID) -> some View {
        if model.submissionIsCurrent(receipt, incarnation: submissionIncarnation) {
            PublishingSubmissionResultSheet(receipt: receipt, canNavigate: publisherHost != nil, canVerifyRelease: model.approvedReleaseReadIsConfigured,
                                            statusLoader: statusLoader(receipt)) {
                guard model.submissionIsCurrent(receipt, incarnation: submissionIncarnation), submission?.id == receipt.id else { return }
                let destination = publisherHost == nil ? nil : model.submissionDestination(receipt, incarnation: submissionIncarnation)
                submission = nil
                submittedResource = destination
            }
            .id(receipt.id)
        }
    }
    /// U03-02 read-back of the real result after the acknowledgment; read-only, never a second publish.
    private func statusLoader(_ receipt: PublishingSubmissionHandoff) -> (@MainActor () async throws -> TopicPublicationStatus)? {
        guard let topicID = receipt.bundleAcknowledgment?.topicID, model.coordinator.supportsPublicationStatus else { return nil }
        return { [model] in try await model.coordinator.readPublicationStatus(topicID: topicID) }
    }

    /// pq-publish (MP fabu/index.wxml:186-188): 地点待办 (`location-todos`) leads 第 1 页 · 创作, right above 章节, for a
    /// saved topic with a place contract. It was a row inside the 主题详情 sheet; each entry renders nothing without to-dos.
    @ViewBuilder private var mainPageLocationTodos: some View {
        if let topicID = model.coordinator.snapshot?.topicID, TopicTemplateAdoptionFactory.bindingIsLive {
            TopicLocationTodosSection(
                topicID: topicID,
                scope: model.draft.owner == .merchant ? "MERCHANT" : nil,
                nodes: model.draft.chapters.flatMap(\.nodes).compactMap {
                    TopicLocationEditorNode(id: $0.id, name: $0.name, address: $0.address, hasCoordinates: $0.hasUsableCoordinates)
                },
                replace: { nodeID in
                    topicDetailRequest = nil
                    replacingPlace = model.placeTarget(nodeID: nodeID)
                }
            )
            .id(topicID)
        } else if let topicID = model.coordinator.snapshot?.topicID {
            TemplateLocationTodosEntry(topicID: topicID, scope: model.draft.owner.rawValue, nodes: model.draft.chapters.flatMap(\.nodes))
        }
    }

    private func creatorCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private var overviewHeaderSection: some View {
        // MP fabu .pd-title-field: `*` (.g-req, danger) + 58rpx/700 title, row gap 8rpx, left edge 38rpx (6rpx
        // outside the 32rpx cards), 48rpx (`--cy-space-5`) down to the first card.
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(alignment: .center, spacing: CYDS.Space.x1) {
                Text(verbatim: "*")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityHidden(true)
                TextField(text: $model.draft.name, prompt: OpsR3Text.text("editor.topic.untitled"), axis: .vertical) {
                    Text("projectEdit.name")
                }
                .cyText(.pageTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .focused($focusedField, equals: "name")
                .disabled(!model.canEdit)
                .accessibilityIdentifier("projectEdit.name")
                .id("project-issue-anchor-name")
            }

            if overviewSaveState != .saved {
                EditorSaveChip(state: overviewSaveState, detail: overviewSaveDetail)
            }
        }
        .padding(.leading, VFTP.rpx(6))
        .padding(.bottom, VFTP.rpx(16))
    }

    private var quickModulesGrid: some View {
        let isMerchantLocked = model.draft.owner == .merchant
        let modeIcon = model.draft.product == .freeExplore ? "safari" : "flag"
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x3) {
                Button {
                    guard !isMerchantLocked else { return }
                    CYHaptics.selection.play()
                    if model.draft.preserved["publishMode"]?.text == "ai_simple" {
                        if let created = try? model.coordinator.copyForMode(model.draft, to: model.draft.product, keepingProduct: true) {
                            copiedCoordinator = created
                            showingCopy = true
                        } else { modeCopyFailed = true }
                    } else {
                        modeReview.open()
                    }
                } label: {
                    // MP fabu .pd-modecard: 69rpx round icon on the page grey (36rpx glyph), 34rpx down to the 22rpx
                    // eyebrow, 28rpx/700 name 6rpx under it, 24rpx action 8rpx under that; card 263rpx high, padding
                    // 34/34/38rpx, radius `--cy-radius-xl` (40rpx), white (`--cy-color-bg-surface`).
                    VStack(alignment: .leading, spacing: 0) {
                        ZStack {
                            Circle()
                                .fill(CYDS.Tone.bg)
                                .frame(width: VFTP.rpx(69), height: VFTP.rpx(69))
                            Image(systemName: modeIcon)
                                .cyText(.sectionTitle, weight: .medium)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityHidden(true)
                        }
                        .padding(.bottom, VFTP.rpx(34))
                        Text(verbatim: isChinese ? "模式" : "Mode")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                        Text(LocalizedStringKey(model.draft.product == .city ? "projectEdit.city" : "projectEdit.freeExplore"))
                            .cyText(.body, weight: .bold)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                            .padding(.top, VFTP.rpx(6))
                            .accessibilityIdentifier("projectRemote.mode")
                        HStack(spacing: CYDS.Space.x1) {
                            if model.draft.preserved["publishMode"]?.text == "ai_simple" && !isMerchantLocked {
                                Text(verbatim: isChinese ? "升级到专业发布" : "Upgrade to the professional editor")
                                    .cyText(.label, weight: .regular)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .accessibilityIdentifier("projectEdit.upgradeProfessional")
                            } else if isMerchantLocked {
                                Text(verbatim: isChinese ? "商家发布固定" : "Locked for merchant")
                                    .cyText(.label, weight: .regular)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .lineLimit(1)
                            } else {
                                Text(verbatim: isChinese ? "切换" : "Switch")
                                    .cyText(.label, weight: .regular)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .lineLimit(1)
                                Image(systemName: "chevron.right")
                                    .cyText(.label, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.top, CYDS.Space.x1)
                    }
                    .padding(.top, VFTP.rpx(34))
                    .padding(.horizontal, VFTP.rpx(34))
                    .padding(.bottom, VFTP.rpx(38))
                    .frame(maxWidth: .infinity, minHeight: VFTP.rpx(263), alignment: .topLeading)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isMerchantLocked || !model.fullEdit || model.coordinator.session == nil)
                .accessibilityIdentifier("contextPublish.mode.open")

                Button {
                    ticketSettingsRequest = ProjectEditTicketSettingsRequest(anchor: nil)
                } label: {
                    // MP fabu .pd-modecard 票务 (same metrics as the 模式 card; icon `coupon`).
                    VStack(alignment: .leading, spacing: 0) {
                        ZStack {
                            Circle()
                                .fill(CYDS.Tone.bg)
                                .frame(width: VFTP.rpx(69), height: VFTP.rpx(69))
                            Image(systemName: "ticket")
                                .cyText(.sectionTitle, weight: .medium)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityHidden(true)
                        }
                        .padding(.bottom, VFTP.rpx(34))
                        Text(verbatim: isChinese ? "票务" : "Tickets")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                        Text(verbatim: isChinese ? "票务设置" : "Ticket Settings")
                            .cyText(.body, weight: .bold)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                            .padding(.top, VFTP.rpx(6))
                        // pp6 (MP fabu/index.wxml pd-modecard 票务, P-4 / V3-45): with required ticket fields still
                        // empty the action reads 「* 还有 N 项未填」 in the .pd-missing style (22rpx danger, bold star,
                        // 8rpx above) with no chevron.
                        if ticketGapTotal > 0 {
                            (Text(verbatim: "* ").bold() + Text("mpPublish.topicDetail.missing \(ticketGapTotal)"))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.danger)
                                .padding(.top, CYDS.Space.x1)
                                .accessibilityIdentifier("projectEdit.settings.tickets.missing")
                        } else {
                            HStack(spacing: CYDS.Space.x1) {
                                Text(verbatim: isChinese ? "编辑" : "Edit")
                                    .cyText(.label, weight: .regular)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .lineLimit(1)
                                Image(systemName: "chevron.right")
                                    .cyText(.label, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .accessibilityHidden(true)
                            }
                            .padding(.top, CYDS.Space.x1)
                        }
                    }
                    .padding(.top, VFTP.rpx(34))
                    .padding(.horizontal, VFTP.rpx(34))
                    .padding(.bottom, VFTP.rpx(38))
                    .frame(maxWidth: .infinity, minHeight: VFTP.rpx(263), alignment: .topLeading)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("projectEdit.settings.tickets")
            }
            if modeCopyFailed {
                Text("contextPublish.mode.failed")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.danger)
            }
        }
    }

    /// pp6: MP fabu 角色 entry card — 角色 + 「N 位」 opens the cast block of 主题详情; the switch only shows or hides the
    /// cast (members stay), the same `castConfig.enabled` the 主题详情 cast row edits.
    private var pp6CastEntryCard: some View {
        let castCount = ProjectEditCastConfig.members(model.draft.preserved).count
        let castOn = Binding<Bool>(
            get: { ProjectEditCastConfig.isEnabled(model.draft.preserved) },
            set: { on in
                guard model.fullEdit, !model.coordinator.isReadOnly else { return }
                ProjectEditCastConfig.setEnabled(on, in: &model.draft.preserved)
            })
        // MP fabu .pd-entry-card (角色): padding 24rpx / 28rpx, radius 40rpx, title 28rpx/700, 「N 位」 22rpx tertiary
        // 8rpx under it, switch 16rpx from the text column (cast.wxss .cast-card__switch).
        return HStack(spacing: CYDS.Space.x2) {
            Button {
                focusedField = nil
                topicDetailRequest = ProjectEditTopicDetailRequest(anchor: "project-issue-anchor-cast")
            } label: {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("fixr8.cast.title")
                        .cyText(.body, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                    if castCount > 0 {
                        Text("pp6.fabu.castCount \(castCount)")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("fixr8.cast.open"))
            .accessibilityIdentifier("projectEdit.castCard.open")
            Toggle(isOn: castOn) { Text("fixr8.cast.title") }
                .labelsHidden()
                .disabled(!model.fullEdit || model.coordinator.isReadOnly)
                .accessibilityIdentifier("projectEdit.castCard.switch")
        }
        .padding(.vertical, VFTP.rpx(24))
        .padding(.horizontal, VFTP.rpx(28))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
    }

    private var hasCoverImage: Bool {
        !model.draft.imgUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var runtimeEndingCount: Int {
        ProjectEditRuntimeEndings.rows(in: model.draft).count
    }

    private func openCoverCropTool() {
        guard model.canEdit, !preparingCoverCrop else { return }
        if let url = QuestifyCardArtwork.safeURL(model.draft.imgUrl) {
            preparingCoverCrop = true
            Task {
                defer { preparingCoverCrop = false }
                do {
                    let (data, _) = try await URLSession.shared.data(from: url)
                    guard let image = UIImage(data: data),
                          let jpeg = image.jpegData(compressionQuality: 0.9),
                          let cg = image.cgImage else {
                        topicDetailRequest = ProjectEditTopicDetailRequest(anchor: "project-issue-anchor-cover")
                        return
                    }
                    let selected = try RetainedSelectedImage(jpeg: jpeg, width: cg.width, height: cg.height)
                    coverCropDraft = TemplateImageCropDraft(source: selected)
                } catch {
                    topicDetailRequest = ProjectEditTopicDetailRequest(anchor: "project-issue-anchor-cover")
                }
            }
        } else if let picker = ownedCoverPicker?() {
            preparingCoverCrop = true
            Task {
                defer { preparingCoverCrop = false }
                if let picked = try? await picker.select() {
                    coverCropDraft = TemplateImageCropDraft(source: picked)
                } else {
                    topicDetailRequest = ProjectEditTopicDetailRequest(anchor: "project-issue-anchor-cover")
                }
            }
        } else {
            topicDetailRequest = ProjectEditTopicDetailRequest(anchor: "project-issue-anchor-cover")
        }
    }

    private func handleCoverCropConfirm(id: UUID, draft: TemplateImageCropDraft, rect: TemplateImageCropRect) {
        guard coverCropDraft?.id == id else { return }
        coverCropDraft = nil
        guard let cropped = try? TemplateImageCropRenderer.render(draft.source, rect: rect) else { return }
        guard let uploader = coverImageUploader else {
            toastMessage = isChinese ? "已完成封面裁剪" : "Cover crop applied"
            return
        }
        Task {
            if let uploadedURL = try? await uploader.upload(jpeg: cropped.jpeg, bizType: "image_3_4") {
                model.draft.imgUrl = uploadedURL
                toastMessage = isChinese ? "封面裁剪已更新" : "Cover crop updated"
            } else {
                toastMessage = isChinese ? "封面上传失败，请重试" : "Cover upload failed, please retry"
            }
        }
    }

    @ViewBuilder
    private func overviewStatusAndAuxiliaryModules(issueRows: [ProjectEditIssueNavigation.Row]) -> some View {
        if model.coordinator.isReadOnly {
            creatorCard {
                Label("projectEdit.viewOnly", systemImage: "lock.fill")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("projectRemote.readOnly")
            }
        }
        if model.coordinator.session == nil {
            creatorCard {
                ContentUnavailableView {
                    Label { Text("projectEdit.signIn").accessibilityIdentifier("projectEdit.signIn") }
                        icon: { Image(systemName: "person.crop.circle.badge.exclamationmark") }
                } actions: { CYStateActions {
                    Button { showsSignIn = true } label: { Text("action.goSignIn") }
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("projectEdit.goSignIn")
                } }
            }
        } else if model.coordinator.snapshot == nil, !model.busy, !model.coordinator.isLocked,
                  model.coordinator.state != .blocked, model.coordinator.messageKey == nil,
                  model.coordinator.acknowledgedContinuation == nil {
            creatorCard {
                ProjectEditNotLoadedState { Task { await model.load(force: true) } }
            }
        }
        if model.coordinator.snapshot != nil {
            overviewSnapshotStatusModules(issueRows: issueRows)
        }
        overviewRecoveryAndLoadingModules
    }

    @ViewBuilder
    private func overviewSnapshotStatusModules(issueRows: [ProjectEditIssueNavigation.Row]) -> some View {
        if model.hasRestore {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("projectEdit.restoreTitle").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Text(LocalizedStringKey(model.restoreKey)).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("projectEdit.restoreStatus")
                    HStack(spacing: CYDS.Space.x3) {
                        if model.canRestore {
                            Button("projectEdit.restore") { model.restore() }
                                .accessibilityIdentifier("projectEdit.restore")
                        }
                        Button("projectEdit.discardLocal", role: .destructive) { discardConfirmation = true }
                            .disabled(model.coordinator.isLocked || model.coordinator.isReadOnly)
                            .accessibilityIdentifier("projectEdit.discardLocal")
                    }
                }
            }
        }
        if model.coordinator.snapshot?.scope == .whitelist {
            creatorCard {
                Text("projectEdit.whitelistHint").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("projectEdit.whitelistHint")
            }
        }
        if model.incomingSeed != nil {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("publishModes.seedPending").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    Button("publishModes.applySeed") { model.applyIncomingSeed() }
                        .disabled(!model.fullEdit)
                        .accessibilityIdentifier("publishModes.applySeed")
                }
            }
        }
        if model.submissionEvidence != nil {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    ProjectSubmissionEvidenceSection(model: model)
                    TopicPublicationStatusSection(model: model)
                    OwnedTopicCoverEntrySection(model: model, controller: ownedCover)
                    ApprovedReleaseAuthorReadSection(model: model, controller: approvedRelease)
                    ApprovedTopicReviewEntrySection(model: model, controller: reviewRequest)
                }
            }
        }
        if !model.coordinator.issues.isEmpty {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("projectEdit.fixBeforeReview")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.danger)
                    ForEach(issueRows) { row in
                        if let capture = row.capture {
                            Button { focusedField = nil; issueNavigation.open(capture) } label: {
                                Label(LocalizedStringKey(row.issue.key), systemImage: "exclamationmark.circle")
                                    .cyText(.meta)
                                    .foregroundStyle(CYDS.Tone.danger)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("projectEdit.issue." + row.issue.id)
                        } else {
                            Label(LocalizedStringKey(row.issue.key), systemImage: "exclamationmark.circle")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.danger)
                                .accessibilityIdentifier("projectEdit.issue." + row.issue.id)
                        }
                    }
                    if issueNavigation.stale {
                        Text("projectStarter.stale")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("projectEdit.issueLocation.stale")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var overviewRecoveryAndLoadingModules: some View {
        if model.coordinator.isLocked {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("projectEdit.unknownTitle").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Text("projectEdit.unknown").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    if model.coordinator.canCheckOutcome {
                        Button("projectEdit.checkOutcome") { Task { await model.check() } }
                            .disabled(model.busy)
                            .accessibilityIdentifier("projectEdit.checkOutcome")
                    } else {
                        Text("projectRemote.unknownNoReceipt").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                    if let topicID = model.coordinator.snapshot?.topicID, model.coordinator.supportsPublicationStatus {
                        TopicPublicationStatusPanel(topicID: topicID) { try await model.coordinator.readPublicationStatus(topicID: topicID) }
                    }
                }
            }
        }
        if let completed = model.coordinator.acknowledgedContinuation {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    if !model.coordinator.isReadOnly { Text("projectRemote.completedExplanation").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                    Button(LocalizedStringKey(model.coordinator.isReadOnly ? "projectEdit.reload" : "projectRemote.continue")) {
                        Task { await model.continueAcknowledged(completed) }
                    }
                    .accessibilityIdentifier("projectRemote.continue")
                }
            }
        }
        if model.coordinator.savedCloudDraft {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("cloud.title", tableName: "ProjectCloudDraftReceipt").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Text("cloud.savedFact", tableName: "ProjectCloudDraftReceipt").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let id = model.coordinator.pending?.completedTopicID {
                        LabeledContent { Text(verbatim: String(id)).monospacedDigit().textSelection(.enabled) }
                            label: { Text("cloud.projectID", tableName: "ProjectCloudDraftReceipt") }
                    }
                    if let cloudDraftProjectsHost {
                        NavigationLink { cloudDraftProjectsHost() } label: { Text("cloud.openProjects", tableName: "ProjectCloudDraftReceipt") }
                            .accessibilityIdentifier("projectEdit.cloudDraft.myProjects")
                    } else {
                        Text("cloud.returnHint", tableName: "ProjectCloudDraftReceipt").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
        }
        if model.coordinator.hasCommittedRequestReceipt {
            creatorCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("processing.savedFact", tableName: "ProjectCloudDraftReceipt").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    ProjectCloudDraftProcessingFacts(receipt: model.coordinator.pending?.postProcessing)
                    if model.coordinator.canCheckOutcome {
                        Button("projectEdit.checkOutcome") { Task { await model.check() } }.disabled(model.busy)
                    }
                    if model.coordinator.canResumePostProcessing {
                        Button { Task { await model.resumeOriginalProcessing() } } label: {
                            Text("projectOriginal.resume", tableName: "ProjectOriginalRecovery")
                        }.disabled(model.busy).accessibilityIdentifier("projectOriginal.resume")
                    }
                }
            }
        }
        if let key = model.coordinator.messageKey {
            creatorCard {
                Text(LocalizedStringKey(key))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("projectEdit.status")
            }
        }
        if model.coordinator.state == .blocked || (model.coordinator.isReadOnly && model.coordinator.acknowledgedContinuation == nil) {
            creatorCard {
                VStack(spacing: CYDS.Space.x3) {
                    ContentUnavailableView {
                        Label { Text("fixr3.projectEdit.notLoaded") } icon: { Image(systemName: "exclamationmark.triangle") }
                    }
                    // MP fabu .pd-edit-gate__bottom 「重新加载」; secondary here because 下一步 is the one primary (v3 §5).
                    Button("action.reload") { Task { await model.load(force: true) } }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("projectEdit.reload")
                }
            }
        }
        if model.busy && !model.loadedSnapshot {
            CYSkeleton(variant: .formSection, label: "cy.state.loading")
                .accessibilityIdentifier("projectEdit.loading")
        } else if model.busy {
            ProgressView { Text("cy.state.loading") }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("projectEdit.loading")
        }
    }

    private func bottomCanvasTab(target: ProjectEditCanvas, icon: String, label: String) -> some View {
        let active = canvas == target
        return Button {
            CYHaptics.selection.play()
            canvas = target
        } label: {
            // MP fabu .slopes-tab: 46rpx icon, tertiary → primary when on, 10rpx above an 8rpx square dot (radius 4rpx)
            // that always keeps its place.
            VStack(spacing: VFTP.rpx(10)) {
                Image(systemName: icon)
                    .cyText(.sheetTitle, weight: active ? .semibold : .regular)
                    .foregroundStyle(active ? CYDS.Tone.text : CYDS.Tone.text2)
                RoundedRectangle(cornerRadius: VFTP.rpx(4), style: .continuous)
                    .fill(active ? CYDS.Tone.text : Color.clear)
                    .frame(width: VFTP.rpx(8), height: VFTP.rpx(8))
            }
            .frame(minWidth: 36, minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("projectEdit.canvas." + target.rawValue)
    }

    private func bottomAuthoringDock(opening: ProjectEditStarterController.Lease?) -> some View {
        let _ = opening
        let canPublish = model.canReview && !aiPrecheck.isRunning
        // MP fabu .slopes-tabbar: solid page-grey bar, padding 16rpx / 53rpx (8rpx over the home indicator), the
        // 内容 / 地图 tabs 42rpx apart on the left, then the secondary 「保存草稿」 pill (40rpx sides) 16rpx before the
        // black primary pill (53rpx sides, 88rpx high, 28rpx/700 + arrow).
        return HStack(spacing: CYDS.Space.x2) {
            if model.coordinator.snapshot != nil {
                HStack(spacing: VFTP.rpx(42)) {
                    bottomCanvasTab(
                        target: .list,
                        icon: "text.alignleft",
                        label: isChinese ? "内容" : "Content"
                    )
                    bottomCanvasTab(
                        target: .map,
                        icon: "map",
                        label: isChinese ? "地图" : "Map"
                    )
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            if model.coordinator.canSaveCloudDraft {
                Button { focusedField = nil; model.review(intent: .saveCloudDraft) } label: {
                    Text("action.saveCloud", tableName: "ProjectCloudDraftReceipt")
                        .cyText(.body, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, VFTP.rpx(40))
                        .frame(minHeight: CYDS.Size.button)
                        .background(CYDS.Tone.raised, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!model.canReview)
                .opacity(model.canReview ? 1 : 0.45)
                .accessibilityIdentifier("projectEdit.saveCloudDraft")
            }
            if model.coordinator.canSubmitServerDraft {
                Button { focusedField = nil; precheckThenReview(.submitServerDraft) } label: {
                    HStack(spacing: VFTP.rpx(12)) {
                        Text("action.submitDraft", tableName: "ProjectCloudDraftReceipt")
                        Image(systemName: "arrow.right")
                            .cyText(.body, weight: .bold)
                    }
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(canPublish ? CYDS.Tone.onAccent : CYDS.Tone.disabledText)
                    .padding(.horizontal, VFTP.rpx(53))
                    .frame(minHeight: CYDS.Size.button)
                    .background(canPublish ? CYDS.Tone.accent : CYDS.Tone.disabledFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!canPublish)
                .accessibilityIdentifier("projectEdit.submitServerDraft")
            } else {
                Button { focusedField = nil; precheckThenReview(.ordinary) } label: {
                    HStack(spacing: VFTP.rpx(12)) {
                        Text("projectEdit.review")
                        Image(systemName: "arrow.right")
                            .cyText(.body, weight: .bold)
                    }
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(canPublish ? CYDS.Tone.onAccent : CYDS.Tone.disabledText)
                    .padding(.horizontal, VFTP.rpx(53))
                    .frame(minHeight: CYDS.Size.button)
                    .background(canPublish ? CYDS.Tone.accent : CYDS.Tone.disabledFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!canPublish)
                .accessibilityIdentifier("projectEdit.review")
            }
        }
        .padding(.horizontal, VFTP.rpx(53))
        .padding(.top, CYDS.Space.x2)
        .padding(.bottom, CYDS.Space.x1)
        .background(CYDS.Tone.bg)
    }

    private var themeLookSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    Text(verbatim: isChinese ? "选择主题氛围" : "Choose Topic Look")
                        .cyText(.sectionTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: CYDS.Space.x3), GridItem(.flexible(), spacing: CYDS.Space.x3)],
                        spacing: CYDS.Space.x3
                    ) {
                        ForEach(CYThemeLook.Style.allCases, id: \.rawValue) { style in
                            let sampleLook = CYThemeLook(style: style)
                            let samplePalette = CYGlassAuthoringPalette.forLook(sampleLook)
                            let isSelected = activeThemeLook.style == style
                            Button {
                                guard !model.coordinator.isReadOnly else { return }
                                ProjectEditLook.update(&model.draft.preserved, style: style.rawValue)
                            } label: {
                                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                    HStack {
                                        Circle()
                                            .fill(samplePalette.accent)
                                            .frame(width: 14, height: 14)
                                        Spacer()
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(CYDS.Tone.accent)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                    Text(sampleLook.styleTitleKey)
                                        .cyText(.cardTitle, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                                .padding(CYDS.Space.x4)
                                .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
                                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                        .strokeBorder(isSelected ? CYDS.Tone.accent : CYDS.Tone.hairline, lineWidth: isSelected ? 2 : CYDS.Size.hairline)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(model.coordinator.isReadOnly)
                            .accessibilityIdentifier("projectEdit.themeLook." + style.rawValue.lowercased())
                        }
                    }
                    if model.coordinator.snapshot?.scope != .whitelist {
                        NavigationLink {
                            ProjectEditLookPage(
                                preserved: $model.draft.preserved,
                                readOnly: model.coordinator.isReadOnly,
                                chapterNames: model.draft.chapters.map(\.name)
                            )
                            .cyCreatorAuthoringRoot()
                        } label: {
                            HStack(spacing: CYDS.Space.x3) {
                                Image(systemName: "slider.horizontal.3")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                                Text(verbatim: isChinese ? "更多配色与字体设置" : "Advanced Palette & Fonts")
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                                Spacer(minLength: 0)
                                Text(verbatim: isChinese ? "自定义" : "Customize")
                                    .cyText(.meta)
                                    .foregroundStyle(CYDS.Tone.text2)
                                Image(systemName: "chevron.right")
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text3)
                            }
                            .padding(CYDS.Space.x4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle(Text(verbatim: isChinese ? "故事风格与配色" : "Look & Palette"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done") { showsThemeLookSheet = false }
                }
            }
        }
        .cyCreatorAuthoringRoot()
    }

    private func createDefaultChapter(opening: ProjectEditStarterController.Lease?) {
        let ordinal = model.draft.chapters.filter { $0.preserved["opening"] != .bool(true) }.count + 1
        let name = String(localized: LocalizedStringResource("projectStarter.defaultChapter", defaultValue: "Chapter \(ordinal)", locale: locale))
        starter.createChapter(lease: opening, name: name)
    }

    private func quickAddStop(chapterID: String) {
        guard model.fullEdit, let idx = model.draft.chapters.firstIndex(where: { $0.id == chapterID }) else { return }
        var chapter = model.draft.chapters[idx]
        do {
            try chapter.addNode(product: model.draft.product)
            model.draft.chapters[idx] = chapter
        } catch {
            /* Existing chapter validation explains when story is required first. */
        }
    }

    private func chapterStructure(opening: ProjectEditStarterController.Lease?) -> some View {
        let removalCapture = chapterRemoval.capture()
        let chapters = model.draft.chapters
        // MP fabu .slopes-section: 「章节」 32rpx/800 section title, 27rpx down to the first card; chapter cards 20rpx apart.
        return VStack(alignment: .leading, spacing: VFTP.rpx(27)) {
            HStack {
                Text("vfTP.fabu.chapters")
                    .cyText(.cardTitle, weight: .heavy)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                if !chapters.isEmpty {
                    ProjectDraftNodeOverviewEntry(model: model).id(ObjectIdentifier(model))
                }
            }
            if chapterRemoval.saveUnconfirmed {
                creatorCard {
                    ProjectChapterRemovalStatus(controller: chapterRemoval)
                }
            }
            if chapters.isEmpty {
                // MP fabu .slopes-empty-card (Figma 4028:13880): centred 88rpx pin circle on the field grey, 16rpx to
                // 「还没有章节」 (32rpx/700 primary), 32rpx to the primary starter button; card padding 36+24 / 28+24rpx,
                // radius 40rpx.
                VStack(spacing: 0) {
                    ZStack {
                        Circle()
                            .fill(CYDS.Tone.bg)
                            .frame(width: VFTP.rpx(88), height: VFTP.rpx(88))
                        Image(systemName: "mappin")
                            .cyText(.sheetTitle, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityHidden(true)
                    }
                    .padding(.bottom, CYDS.Space.x2)
                    Text("club.story.noChapters")
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("projectEdit.chapters.empty")
                    Button {
                        createDefaultChapter(opening: opening)
                    } label: {
                        Text("projectStarter.createChapter")
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(!model.fullEdit)
                    .accessibilityIdentifier("projectEdit.addChapter")
                    .padding(.top, CYDS.Space.x4)
                    // cloud-1209 publish-pages: MP 录入地点 opens the place form (lease-checked) instead of saving an untitled material.
                    ProjectPlaceCaptureButton(model: model, identifier: "projectEdit.capturePlace")
                        .padding(.top, CYDS.Space.x2)
                }
                .padding(.horizontal, VFTP.rpx(52))
                .padding(.vertical, VFTP.rpx(60))
                .frame(maxWidth: .infinity)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: VFTP.rpx(20)) {
                    ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                        chapterRowCard(index: index, chapter: chapter, chapters: chapters, removalCapture: removalCapture)
                    }
                }
                // MP fabu .slopes-chapter-create-actions: the dashed white 「添加章节」 card (88rpx min, 32rpx vertical
                // padding, radius 40rpx, 4rpx dashed `--cy-color-border-strong`, 28rpx/700, + 28rpx, gap 12rpx) and the
                // grey .node-pill 序章 pill (88rpx, 24rpx/700) 24rpx to its right.
                HStack(spacing: CYDS.Space.x3) {
                    Button {
                        createDefaultChapter(opening: opening)
                    } label: {
                        HStack(spacing: VFTP.rpx(12)) {
                            Image(systemName: "plus")
                                .cyText(.body, weight: .semibold)
                            Text("projectStarter.createChapter")
                                .cyText(.body, weight: .bold)
                        }
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CYDS.Space.x4)
                        .frame(minHeight: CYDS.Size.button)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous)
                                .strokeBorder(CYDS.Tone.hairline, style: StrokeStyle(lineWidth: VFTP.rpx(4), dash: [VFTP.rpx(12), VFTP.rpx(8)]))
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.fullEdit)
                    .accessibilityIdentifier("projectEdit.addChapter")

                    if model.draft.product == .city {
                        if let prologue = chapters.first(where: { $0.preserved["opening"] == .bool(true) }) {
                            NavigationLink {
                                ProjectEditChapterView(model: model, chapterID: prologue.id)
                                    .cyCreatorAuthoringRoot()
                            } label: {
                                Text("fixr8.fabu.editPrologue")
                                    .cyText(.label, weight: .bold)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .frame(minHeight: CYDS.Size.button)
                                    .background(CYDS.Tone.raised, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("projectEdit.editPrologue")
                        } else if model.coordinator.snapshot?.scope != .whitelist {
                            Button {
                                var chapter = ProjectEditChapter()
                                chapter.name = appLocalized("fixr8.fabu.prologueName", locale: locale)
                                chapter.preserved["opening"] = .bool(true)
                                chapter.blocks = []
                                model.draft.chapters.insert(chapter, at: 0)
                            } label: {
                                Text("fixr8.fabu.addPrologue")
                                    .cyText(.label, weight: .bold)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .frame(minHeight: CYDS.Size.button)
                                    .background(CYDS.Tone.raised, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(!model.fullEdit)
                            .accessibilityIdentifier("projectEdit.addPrologue")
                        }
                    }
                }
            }
        }
    }
    private func chapterIndex(_ id: String) -> Int { model.draft.chapters.firstIndex { $0.id == id } ?? 0 }

    @ViewBuilder
    private func chapterRowCard(
        index: Int,
        chapter: ProjectEditChapter,
        chapters: [ProjectEditChapter],
        removalCapture: ProjectChapterRemovalController.Capture?
    ) -> some View {
        let isPrologue = chapter.preserved["opening"] == .bool(true)
        let canQuickAddStop = model.fullEdit && !isPrologue && chapter.preserved["ending"]?.object == nil &&
            (model.draft.product != .city || chapter.hasRealStory) && (chapter.blocks?.count ?? 0) < 200
        let isDropTarget = dropTargetChapterID == chapter.id
        let card = VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .top, spacing: CYDS.Space.x2) {
                if model.fullEdit {
                    Image(systemName: "line.3.horizontal")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.top, CYDS.Space.x1)
                        .accessibilityHidden(true)
                }

                NavigationLink {
                    ProjectEditChapterView(model: model, chapterID: chapter.id)
                        .cyCreatorAuthoringRoot()
                } label: {
                    chapterLabel(chapter)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("projectEdit.chapter." + chapter.id)

                if model.fullEdit {
                    EditorRowActionsMenu(
                        index: chapterIndex(chapter.id), count: chapters.count,
                        actions: removalCapture == nil ? [.moveUp, .moveDown] : [.moveUp, .moveDown, .delete],
                        menuID: "projectEdit.chapter.menu." + chapter.id
                    ) { chapterAction($0, chapterID: chapter.id, captured: removalCapture) }
                }
            }
            .editorReorderAccessibility(index: chapterIndex(chapter.id), count: chapters.count) {
                chapterAction($0, chapterID: chapter.id, captured: removalCapture)
            }

            if !chapter.nodes.isEmpty {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    ForEach(chapter.nodes) { node in
                        NavigationLink {
                            ProjectEditNodeView(model: model, chapterID: chapter.id, nodeID: node.id)
                                .cyCreatorAuthoringRoot()
                        } label: {
                            // MP fabu .slopes-node-loc: field-grey box, radius 16rpx, padding 16rpx / 20rpx, 28rpx/700
                            // name with the 22rpx tertiary address 8rpx under it.
                            HStack(spacing: CYDS.Space.x2) {
                                Image(systemName: "mappin.circle.fill")
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text2)
                                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                    ProjectEditName(value: node.name, fallback: "projectEdit.untitledNode")
                                        .cyText(.body, weight: .bold)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .lineLimit(1)
                                    if !node.address.isEmpty {
                                        Text(verbatim: node.address)
                                            .cyText(.caption)
                                            .foregroundStyle(CYDS.Tone.text2)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .cyText(.label, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, VFTP.rpx(20))
                            .padding(.vertical, CYDS.Space.x2)
                            .background(CYDS.Tone.bg, in: RoundedRectangle(cornerRadius: VFTP.rpx(16), style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if canQuickAddStop {
                Button {
                    quickAddStop(chapterID: chapter.id)
                } label: {
                    // MP fabu .slopes-chapter-actions: primary sm cy-btn 「+ 创建节点」 (24rpx/700, 88rpx hit,
                    // `--cy-comp-btn-radius` 24rpx).
                    HStack(spacing: VFTP.rpx(12)) {
                        Image(systemName: "plus")
                            .cyText(.label, weight: .bold)
                        Text("vfTP.fabu.createNode")
                            .cyText(.label, weight: .bold)
                    }
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .padding(.horizontal, CYDS.Space.x4)
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                    .background(CYDS.Tone.accent, in: RoundedRectangle(cornerRadius: VFTP.rpx(24), style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("projectEdit.chapter.quickAddNode." + chapter.id)
            }
        }
        // MP fabu .slopes-chapter-block: white cy-card, radius `--cy-radius-xl` (40rpx), 32rpx content inset.
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous)
                .strokeBorder(isDropTarget ? CYDS.Tone.accent : Color.clear, lineWidth: isDropTarget ? 2 : 0)
        )
        if model.fullEdit {
            card
                .draggable(chapter.id)
                .dropDestination(for: String.self) { items, _ in
                    handleChapterDrop(items: items, targetID: chapter.id)
                } isTargeted: { isTargeted in
                    dropTargetChapterID = isTargeted ? chapter.id : (dropTargetChapterID == chapter.id ? nil : dropTargetChapterID)
                }
        } else {
            card
        }
    }

    private func handleChapterDrop(items: [String], targetID: String) -> Bool {
        dropTargetChapterID = nil
        guard model.fullEdit,
              let draggedID = items.first,
              draggedID != targetID,
              let fromIndex = model.draft.chapters.firstIndex(where: { $0.id == draggedID }),
              let toIndex = model.draft.chapters.firstIndex(where: { $0.id == targetID }) else {
            return false
        }
        CYHaptics.impactLight.play()
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            model.draft.chapters.move(
                fromOffsets: IndexSet(integer: fromIndex),
                toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex
            )
        }
        return true
    }
    private func chapterAction(_ action: EditorRowAction, chapterID: String, captured: ProjectChapterRemovalController.Capture?) {
        guard let index = model.draft.chapters.firstIndex(where: { $0.id == chapterID }) else { return }
        switch action {
        case .delete:
            chapterRemoval.open(offsets: IndexSet(integer: index), captured: captured)
        case .moveUp, .moveDown:
            guard model.fullEdit, let destination = EditorReorder.destination(for: action, index: index, count: model.draft.chapters.count) else { return }
            withAnimation(EditorKitMotion.move(reduceMotion: reduceMotion)) {
                model.draft.chapters.move(fromOffsets: IndexSet(integer: index), toOffset: destination)
            }
        case .duplicate:
            break
        }
    }
    private func ticketAction(_ action: EditorRowAction, at index: Int) {
        guard model.fullEdit, model.draft.tickets.indices.contains(index) else { return }
        switch action {
        case .delete:
            removeTickets(at: IndexSet(integer: index))
        case .moveUp, .moveDown:
            guard let destination = EditorReorder.destination(for: action, index: index, count: model.draft.tickets.count) else { return }
            withAnimation(EditorKitMotion.move(reduceMotion: reduceMotion)) {
                model.draft.tickets.move(fromOffsets: IndexSet(integer: index), toOffset: destination)
            }
        case .duplicate:
            break
        }
    }
    private func chapterLabel(_ chapter: ProjectEditChapter) -> some View {
        let ordinal = (model.draft.chapters.firstIndex(where: { $0.id == chapter.id }) ?? 0) + 1
        let nodeCount = chapter.nodes.count
        let nodeCountLabel: Text = Text("projectEdit.nodeCount") + Text(verbatim: ": \(nodeCount)")
        let blocked = model.coordinator.issues.contains { $0.id.contains(chapter.id) }
        // MP fabu .slopes-chapter-hd / .slopes-chapter-name: 32rpx/800 primary name (line-height 1.25) with the
        // 22rpx tertiary meta lines (.slopes-chapter-offer) under it.
        return VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                Text("editor.chapter.ordinal \(ordinal)", tableName: OpsR3Text.table)
                    .cyText(.label, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text2)
                if blocked {
                    Image(systemName: "exclamationmark.circle.fill")
                        .cyText(.label)
                        .foregroundStyle(CYColor.dangerText)
                        .accessibilityLabel(OpsR3Text.text("editor.chapter.blocked"))
                }
                Spacer(minLength: CYSpacing.xs)
                Text("projectEdit.nodeCountValue \(nodeCount)")
                    .cyText(.label, weight: .regular)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityLabel(nodeCountLabel)
            }
            ProjectEditName(value: chapter.name, fallback: "projectEdit.untitledChapter")
                .cyText(.cardTitle, weight: .heavy)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            Group {
                // The node count is in the line above; this line only adds what it does not say.
                if let blocks = chapter.blocks, !blocks.isEmpty {
                    Text("editor.chapter.metaStory \(nodeCount) \(blocks.count)", tableName: OpsR3Text.table)
                } else if nodeCount == 0 {
                    OpsR3Text.text("editor.chapter.empty")
                }
            }
            .cyText(.caption)
            .foregroundStyle(nodeCount == 0 && (chapter.blocks ?? []).isEmpty ? CYDS.Tone.text3 : CYDS.Tone.text2)
            // C-F13 (MP fabu index.wxml:272-322): status in words, not only a red dot.
            let hasStory = chapter.hasRealStory || !(chapter.blocks ?? []).isEmpty
            let missingPlaces = chapter.nodes.filter { $0.longitude.isEmpty || $0.latitude.isEmpty }.count
            let gameplayCount = chapter.nodes.filter { ($0.templateID ?? 0) > 0 }.count
            // MP fabu .slopes-chapter-tags: tags 16rpx apart, 24rpx above the card's lower part.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CYDS.Space.x2) { chapterStatus(hasStory: hasStory, missingPlaces: missingPlaces, gameplayCount: gameplayCount, nodeCount: nodeCount) }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) { chapterStatus(hasStory: hasStory, missingPlaces: missingPlaces, gameplayCount: gameplayCount, nodeCount: nodeCount) }
            }
            .padding(.top, VFTP.rpx(16))
            .accessibilityElement(children: .combine)
        }
    }
    /// MP fabu .slopes-tag: 24rpx label, 6rpx / 8rpx padding, radius `--cy-radius-sm` (16rpx) on the field grey;
    /// 缺剧情 = danger (soft red, blocks publishing), 待选地点 = warning (soft amber), 剧情已写 = secondary text.
    @ViewBuilder private func chapterStatus(hasStory: Bool, missingPlaces: Int, gameplayCount: Int, nodeCount: Int) -> some View {
        chapterTag(fill: hasStory ? CYDS.Tone.bg : CYColor.dangerSoft) {
            Label(LocalizedStringKey(hasStory ? "projectEdit.chip.storyDone" : "projectEdit.chip.storyMissing"), systemImage: hasStory ? "checkmark" : "exclamationmark.triangle")
                .foregroundStyle(hasStory ? CYDS.Tone.text : CYColor.dangerText)
        }
        if missingPlaces > 0 {
            chapterTag(fill: CYColor.warningSoft) {
                Label("projectEdit.chip.placesMissing \(missingPlaces)", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(CYColor.warningText)
            }
        }
        if nodeCount > 0 {
            chapterTag(fill: CYDS.Tone.bg) {
                Label("projectEdit.chip.gameplay \(gameplayCount) \(nodeCount)", systemImage: "gamecontroller")
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
    private func chapterTag<Content: View>(fill: Color, @ViewBuilder content: () -> Content) -> some View {
        content()
            .labelStyle(VFTPFabuTagLabelStyle())
            .cyText(.label, weight: .regular)
            .padding(.vertical, VFTP.rpx(6))
            .padding(.horizontal, CYDS.Space.x1)
            .background(fill, in: RoundedRectangle(cornerRadius: VFTP.rpx(16), style: .continuous))
    }
    /// MP topic-detail-sheet.wxml order: 主题描述 → 主题类别 → 竖版封面 → 横版封面. The name is not edited here (MP: page 1).
    private var basicFields: some View {
        Group {
            Section {
                TextField(text: $model.draft.subtitle, prompt: Text("mpPublish.topicDetail.subtitlePrompt"), axis: .vertical) {
                    Text("mpPublish.topicDetail.subtitle")
                }
                .accessibilityIdentifier("projectEdit.subtitle")
            } header: {
                Text("mpPublish.topicDetail.subtitle")
            }
            Section {
                ProjectEditCategoryField(selection: $model.draft.categoryIDs).categoryEditing(model).id("project-issue-anchor-categories")
                // r10 C-F8b / N-18: MP topic-detail-sheet chooseMedia (photo library + uploadOSS), not typed URLs.
                ProjectEditTopicImageField(kind: .cover, title: "mpPublish.topicDetail.cover", value: $model.draft.imgUrl, identifier: "projectEdit.cover").id("project-issue-anchor-cover")
                if hasCoverImage {
                    Button {
                        CYHaptic.select()
                        topicDetailRequest = nil
                        openCoverCropTool()
                    } label: {
                        Label {
                            Text(verbatim: isChinese ? "封面裁剪" : "Crop Cover")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                        } icon: {
                            Image(systemName: "crop")
                                .foregroundStyle(CYDS.Tone.text)
                        }
                    }
                    .disabled(preparingCoverCrop)
                    .accessibilityIdentifier("projectEdit.cover.crop")
                }
                ProjectEditTopicImageField(kind: .gallery, title: "mpPublish.topicDetail.gallery", value: $model.draft.imgArr, identifier: "projectEdit.gallery")
            }
        }
        .disabled(!model.canEdit)
    }
    /// MP topic-detail-sheet.wxml, after the covers: 主题配乐 → 画面风格 → 剧情详情 (≤1000) → 伏笔, then the topic rules this app edits.
    @ViewBuilder private var storyFields: some View {
        // MP topic-detail-sheet.wxml:70-77: 主题配乐 (上传 / 更换 / 移除) after the covers, then
        // r8 C-F7 (MP topic-detail-sheet.wxml:79, look-sheet.wxml): 画面风格.
        if model.coordinator.snapshot?.scope != .whitelist {
            ProjectThemeAudioField(model: model)
            ProjectEditLookHost(preserved: $model.draft.preserved, readOnly: model.coordinator.isReadOnly,
                                chapterNames: model.draft.chapters.map(\.name))
        }
        Section {
            TextField(text: $model.draft.description, prompt: Text("mpPublish.topicDetail.storyPrompt"), axis: .vertical) {
                Text("mpPublish.topicDetail.story")
            }
            .lineLimit(5...12)
            .accessibilityIdentifier("projectEdit.description").id("project-issue-anchor-description")
            ProjectThoughtDefinitionsEntry(model: model)
        } header: {
            Text("mpPublish.topicDetail.story")
        }
        .disabled(!model.canEdit)
        // MP topic-detail-sheet.wxml:111-142: the runtime-values card (生命值 · 幸运值 · 行动次数, 归零后) follows 伏笔.
        // MP topic-detail-sheet.wxml:115-140: 生命值 · 幸运值 · 行动次数 · 没有实际效果时也消耗 in one card;
        // the older schema-2 resource editor stays only for topics whose journeyRules are schema 2.
        ProjectEditRuntimeValuesRows(model: model)
        if !ProjectEditRuntimeStats.available(in: model.draft) {
            NativeRpgResourceAuthorEntry(model: model)
        }
        NativeZeroHPAuthorEntry(model: model)
        // MP topic-detail-sheet.wxml:144-185: 玩法规则 (允许再玩一次 · 同场路线).
        ProjectEditThemeRulesSection(model: model)
        // MP topic-detail-sheet.wxml:213-214: 可玩时段 (no 归属俱乐部 only) → 开局前准备.
        ProjectEditPlaySetupRows(model: model)
        // MP topic-detail-sheet.wxml:215-262: 主题通关奖励 → 通关条件 → 宾果九宫格 → 发布到创意广场 → 归属俱乐部.
        PublishingTopicRewardsForm(rewards: model.rewards, fullEdit: model.fullEdit, isMerchant: model.draft.owner == .merchant).id("project-issue-anchor-topicRewards")
        ProjectEditCompletionRulesForm(rules: model.completionRules, city: model.draft.product == .city, fullEdit: model.fullEdit, totalNodes: model.draft.chapters.reduce(0) { $0 + $1.nodes.count }).id("project-issue-anchor-completionRules")
        // MP topic-detail-sheet.wxml:236: 宾果九宫格 is its own row after 通关条件.
        ProjectEditBingoRow(rules: model.completionRules, editable: model.fullEdit)
        Section("projectEdit.visibility") {
            Toggle("projectEdit.publishToCreative", isOn: $model.draft.publishToCreative)
                .disabled(!model.fullEdit || model.coordinator.snapshot?.topicID != nil)
            projectClubPicker
        }
        // MP topic-detail-sheet.wxml:264-268: 线索与物品 closes the sheet (saved topic only, else the MP note).
        ProjectEditTopicKeysRow(model: model)
    }

    @ViewBuilder private var projectClubPicker: some View {
        let selected = ProjectEditClubChoice.resolvedID(current: model.draft.clubID, clubs: ownedClubs)
        Picker(selection: Binding(get: { selected ?? 0 }, set: { id in
            model.draft.clubID = id == 0 ? nil : id
            if let club = ownedClubs.first(where: { $0.id == id }) { model.draft.preserved["clubName"] = .string(club.name) }
        })) {
            Text(verbatim: isChinese ? "未选择" : "Not selected").tag(0)
            ForEach(ownedClubs) { club in Text(verbatim: club.name).tag(club.id) }
        } label: {
            Label {
                Text(verbatim: isChinese ? "归属俱乐部" : "Club")
            } icon: {
                Image(systemName: "person.3").foregroundStyle(CYDS.Tone.text2)
            }
        }
        .accessibilityIdentifier("projectEdit.clubId")
        .task {
            guard ownedClubs.isEmpty, let clubCatalog else { return }
            let loaded = await clubCatalog.load()
            ownedClubs = loaded
            if let resolved = ProjectEditClubChoice.resolvedID(current: model.draft.clubID, clubs: loaded), model.draft.clubID != resolved {
                model.draft.clubID = resolved
            }
        }
        if let issue = ProjectEditClubChoice.publishIssue(product: model.draft.product, clubID: model.draft.clubID, clubs: ownedClubs) {
            Text(verbatim: issue).cyText(.meta).foregroundStyle(CYDS.Tone.danger).accessibilityIdentifier("projectEdit.clubRequired")
        }
    }
    /// Grouped rows moved from Page 1 overview into 主题详情 so Page 1 stays 1:1 with MP `fabu`.
    @ViewBuilder
    private var topicDetailAuthoringModules: some View {
        Section(isChinese ? "外观与扩展设定" : "Look & Extended Settings") {
            Button {
                topicDetailRequest = nil
                showsThemeLookSheet = true
            } label: {
                LabeledContent {
                    Text(verbatim: activeLookName)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                } label: {
                    Label {
                        Text(verbatim: isChinese ? "故事风格与配色" : "Look & Palette")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    } icon: {
                        Image(systemName: "sparkles")
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
            .accessibilityIdentifier("projectEdit.module.themeLook")

            Button {
                CYHaptic.select()
                topicDetailRequest = nil
                openCoverCropTool()
            } label: {
                LabeledContent {
                    Text(verbatim: hasCoverImage
                         ? (isChinese ? "裁切当前封面" : "Crop cover")
                         : (isChinese ? "选择并裁切" : "Pick & crop"))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                } label: {
                    Label {
                        Text(verbatim: isChinese ? "封面裁剪" : "Cover Crop")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    } icon: {
                        Image(systemName: "crop")
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
            .disabled(!model.canEdit || preparingCoverCrop)
            .accessibilityIdentifier("projectEdit.module.coverCrop")

            Button {
                CYHaptic.select()
                topicDetailRequest = nil
                runtimeEndingsOpen = true
            } label: {
                LabeledContent {
                    Text(verbatim: isChinese ? "\(runtimeEndingCount) 个运行结局" : "\(runtimeEndingCount) runtime endings")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                } label: {
                    Label {
                        Text(verbatim: isChinese ? "多结局预览" : "Multi-Ending Preview")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    } icon: {
                        Image(systemName: "arrow.triangle.branch")
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
            .accessibilityIdentifier("projectEdit.module.runtimeEndings")
        }

        if model.draft.product == .city, model.coordinator.snapshot?.scope != .whitelist {
            Section(isChinese ? "角色与阵容" : "Cast & Roles") {
                ProjectEditCastHost(
                    preserved: $model.draft.preserved,
                    readOnly: model.coordinator.isReadOnly,
                    chapters: model.draft.chapters,
                    avatarUpload: ProjectEditCastAvatarUpload.make(model),
                    voiceUpload: ProjectEditCastVoiceUpload.make(model)
                )
                .accessibilityIdentifier("projectEdit.module.cast")
                .id("project-issue-anchor-cast")
            }
        }

        if let topicID = model.coordinator.snapshot?.topicID, let publisherClient {
            Section {
                PublisherXPBudgetSection(topicID: topicID, client: publisherClient)
            }
        }

        Section(isChinese ? "高级玩法与检查" : "Advanced Rules & Checks") {
            NativeAttributeAuthorProjectEntrySection(model: model)
            ProjectDraftStoryPreviewEntry(model: model)
            CollectSetAuthorEntry(model: model)
            NativeSharedRecoveryAuthorEntry(model: model)
            NativeRpgConditionAuthorEntry(model: model)
            NativeRpgEnvironmentAuthorEntry(model: model)
            NativeRpgGrowthAuthorEntrySection(model: model)
            NativeRpgPassiveRulesAuthorEntry(model: model)
            NativeStoryWalkingAuthorEntry(model: model)
            TopicPublishCheckSection(model: model)
            AISafetyPrecheckStatusSection(gate: aiPrecheck)
        }
    }

    /// The 主题详情 sheet (MP cy-sheet variant=full): inline title = the topic name, 完成 top-right.
    private func topicDetailSheet(anchor: String?) -> some View {
        NavigationStack {
            Form {
                Group {
                    basicFields
                    ProjectTopicMediaHost(editor: model)
                    storyFields
                    topicDetailAuthoringModules
                }
                .listRowBackground(CYDS.Tone.card)
            }
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
            .modifier(ProjectEditIssueInitialScroll(anchor: anchor))
            .navigationTitle(model.draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                             ? OpsR3Text.string("editor.topic.untitled", locale: locale) : model.draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done") { topicDetailRequest = nil }
                        .accessibilityIdentifier("projectEdit.topicDetail.done")
                }
            }
        }
        .cyCreatorAuthoringRoot()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
    /// MP fabu step3.wxml (page 2 · 票务设置): 档期 → 商家招商 → 俱乐部承接 → 玩家组队 → 票务 → 自玩票 → 实名, pushed from the 票务 card on page 1.
    private func ticketSettingsPage(anchor: String?) -> some View {
        Form {
            Group {
                scheduleFields
                merchantPoolSection
                ProjectClubLeadFields(model: model).id("project-issue-anchor-clubLead")
                ProjectTeamConfigurationEntry(model: model)
                // Design hand-off r1 CF-38: ticket rows show name, price in 积分 and stock; the section says
                // `2 种票 · 39 积分起` or `还没设置`; rows reorder by drag or by the "⋯" menu.
                Section {
                    ForEach(Array(model.draft.tickets.enumerated()), id: \.element.id) { index, ticket in
                        HStack(spacing: CYSpacing.xs) {
                            NavigationLink {
                                ProjectEditTicketView(model: model, ticketID: ticket.id)
                                    .cyCreatorAuthoringRoot()
                            } label: {
                                HStack {
                                    ProjectEditName(value: ticket.name, fallback: "projectEdit.untitledTicket")
                                    Spacer(minLength: CYSpacing.sm)
                                    ProjectEditTicketValue(ticket: ticket)
                                }
                            }.accessibilityIdentifier("projectEdit.ticket." + ticket.id)
                            if model.fullEdit {
                                EditorRowActionsMenu(index: index, count: model.draft.tickets.count) { action in
                                    ticketAction(action, at: index)
                                }
                            }
                        }
                        .editorReorderAccessibility(index: index, count: model.draft.tickets.count) { ticketAction($0, at: index) }
                    }
                    .onDelete { offsets in if model.fullEdit { removeTickets(at: offsets) } }
                    .onMove { if model.fullEdit { model.draft.tickets.move(fromOffsets: $0, toOffset: $1) } }
                    Button("projectEdit.addTicket", systemImage: "plus") { model.draft.tickets.append(.init()) }
                        .disabled(!model.fullEdit).accessibilityIdentifier("projectEdit.addTicket")
                    // MP step3.wxml F12: 亲子票（1 大 1 小） template right under 添加票种.
                    Button("mpPublish.ticket.addFamily", systemImage: "plus") {
                        let name = String(localized: LocalizedStringResource("mpPublish.ticket.familyName", locale: locale))
                        model.draft.tickets.append(.family(named: name))
                    }
                    .disabled(!model.fullEdit).accessibilityIdentifier("projectEdit.addFamilyTicket")
                } header: {
                    // MP step3.wxml:143 票务 header: red `* 还有 N 项未填` (ticketMissing.tickets) beside the title.
                    ProjectEditSectionGapHeader(title: "projectEdit.tickets", missing: ticketGap.tickets, identifier: "mpPublish.ticketSettings.tickets.missing") {
                        ProjectEditTicketSummaryLabel(summary: EditorTicketSummary(prices: model.draft.tickets.map { Int($0.price) }))
                    }
                }
                .id("project-issue-anchor-tickets")
                selfPlayTicketSection
                // MP step3 RUN-52: 发布者实名 is the last section of 票务设置, only for a paid topic.
                ProjectEditIdentitySection(model: model)
            }
            .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .modifier(ProjectEditIssueInitialScroll(anchor: anchor))
        .navigationTitle(Text("mpPublish.ticketSettings.title"))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .toolbar { EditButton().disabled(!model.fullEdit) }
        .scrollDismissesKeyboard(.interactively)
        .cyCreatorAuthoringRoot()
    }

    @ViewBuilder
    private var merchantPoolSection: some View {
        // MP step3.wxml:66-92: 商家招商 (开放给商家承接), gated off for merchant scope.
        if model.draft.owner != .merchant {
            Section {
                Toggle(isOn: $model.draft.openMerchantPool) {
                    Label {
                        Text(verbatim: isChinese ? "开放给商家承接" : "Open to Merchants")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    } icon: {
                        Image(systemName: "storefront")
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .disabled(!model.fullEdit)
                .accessibilityIdentifier("projectEdit.openMerchantPool")
                if model.draft.openMerchantPool {
                    Label {
                        Text(verbatim: isChinese ? "开放招商需要俱乐部主理人身份，发布时会再核一次" : "Requires club owner role; verified again on publish")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    } icon: {
                        Image(systemName: "info.circle")
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                }
            } header: {
                Text(verbatim: isChinese ? "商家招商" : "Merchant Recruitment")
            }
            .id("project-issue-anchor-merchantPool")
        }
    }

    @ViewBuilder
    private var selfPlayTicketSection: some View {
        // MP step3.wxml:319-343: 自玩票 only for non-merchant topics with city-mode tickets (mode == 1).
        if model.draft.owner != .merchant, !model.draft.tickets.isEmpty, model.draft.product == .city {
            Section {
                Toggle(isOn: model.rewards.selfPlay) {
                    Label {
                        Text("publishModes.selfPlay")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    } icon: {
                        Image(systemName: "figure.walk")
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .accessibilityIdentifier("projectEdit.ticketSettings.selfPlay")
                if model.rewards.wrappedValue.selfPlay {
                    LabeledContent {
                        TextField("publishModes.price", text: Binding(
                            get: { model.rewards.wrappedValue.selfPlayPrice },
                            set: { model.rewards.wrappedValue.selfPlayPrice = ProjectEditValidation.typingPrice($0) }
                        ), prompt: Text("contentGaps.price.example"))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("projectEdit.ticketSettings.selfPlayPrice")
                    } label: {
                        Text(verbatim: isChinese ? "自玩票价格 (¥)" : "Self-Play Price (¥)")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    LabeledContent {
                        TextField("publishModes.quota", text: model.rewards.selfPlayQuota, prompt: Text(verbatim: isChinese ? "不限" : "Unlimited"))
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("projectEdit.ticketSettings.selfPlayQuota")
                    } label: {
                        Text(verbatim: isChinese ? "自玩票数 (张)" : "Self-Play Quota")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                }
            } header: {
                Text(verbatim: isChinese ? "自玩票" : "Self-Play Pass")
            }
            .disabled(!model.fullEdit)
            .id("project-issue-anchor-selfPlay")
        }
    }
    private var scheduleFields: some View {
        // MP step3 档期: 开始日期 → 结束日期 → 招商截止日期 (the mode stays on page 1's 模式 row).
        Section {
            ProjectEditDateField(title: "projectEdit.startDate", value: $model.draft.startDate, identifier: "projectEdit.startDate").dateEditing(.init(model: model, field: .start)).id("project-issue-anchor-start")
            ProjectEditDateField(title: "projectEdit.endDate", value: $model.draft.endDate, identifier: "projectEdit.endDate").dateEditing(.init(model: model, field: .end)).id("project-issue-anchor-end")
            ProjectEditScheduleSpan(start: model.draft.startDate, end: model.draft.endDate)
            if model.draft.product == .freeExplore {
                ProjectEditDateField(title: "projectEdit.deadline", value: $model.draft.recruitDeadline, identifier: "projectEdit.deadline").dateEditing(.init(model: model, field: .deadline)).id("project-issue-anchor-deadline")
                if let topicID = model.coordinator.publicationTopicID, let visit = model.coordinator.visitConfigModel(topicID: topicID) {
                    NavigationLink { FreeExplorationVisitConfigView(model: visit) } label: { Text("feVisitConfig.title") }
                        .accessibilityIdentifier("feVisitConfig.open")
                }
            }
        } header: {
            // MP step3.wxml:24 档期 header: red `* 还有 N 项未填` (ticketMissing.dates) beside the title.
            ProjectEditSectionGapHeader(title: "mpPublish.ticketSettings.schedule", missing: ticketGap.dates, identifier: "mpPublish.ticketSettings.schedule.missing") {
                EmptyView()
            }
        }.disabled(!model.fullEdit)
    }

    /// The one delete rule: tickets go at once, with 撤销 (toast and `UndoManager`).
    private func removeTickets(at offsets: IndexSet) {
        guard model.fullEdit, offsets.allSatisfy({ model.draft.tickets.indices.contains($0) }) else { return }
        let previous = model.draft.tickets
        let names = offsets.map { model.draft.tickets[$0].name }
        withAnimation(EditorKitMotion.move(reduceMotion: reduceMotion)) { model.draft.tickets.remove(atOffsets: offsets) }
        let name = names.count == 1 ? (names[0].isEmpty ? OpsR3Text.string("editor.deleted.untitledTicket", locale: locale) : names[0]) : String(names.count)
        undoCenter.recordDelete(message: String(format: OpsR3Text.string("editor.deleted.item", locale: locale), name),
                                actionName: OpsR3Text.string("editor.undo.deleteTicket", locale: locale)) {
            guard model.fullEdit else { return false }
            withAnimation(EditorKitMotion.move(reduceMotion: reduceMotion)) { model.draft.tickets = previous }
            return true
        }
    }
    /// Chapters are removed by `ProjectChapterRemovalController` (a local draft write); undo writes the previous draft back.
    private func recordChapterRemoval(previous: ProjectEditDraft, removed: [ProjectEditChapter]) {
        let name = removed.count == 1
            ? (removed[0].name.isEmpty ? appLocalized("projectEdit.untitledChapter", locale: locale) : removed[0].name)
            : String(removed.count)
        undoCenter.recordDelete(message: String(format: OpsR3Text.string("editor.deleted.item", locale: locale), name),
                                actionName: OpsR3Text.string("editor.undo.deleteChapter", locale: locale)) {
            guard let lease = model.captureStarterLease() else { return false }
            return model.persistLocalChange(previous, lease: lease)
        }
    }
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }

    private var studioSaveState: CYPublishSaveState {
        if model.coordinator.state == .blocked {
            let reason = model.coordinator.messageKey.map { appLocalized(String.LocalizationValue($0), locale: locale) }
                ?? (isChinese ? "加载失败" : "Load failed")
            return .saveFailed(reason: reason) { Task { await model.load(force: true) } }
        }
        // The autosave (400 ms after an edit) ends in `projectEdit.localSaved`; until then the chip says 未存.
        if model.draftMutationRevision > 0 && !model.coordinator.savedCloudDraft && model.canSaveLocal &&
            model.coordinator.messageKey != "projectEdit.localSaved" {
            return .unsavedChanges
        }
        return .savedDraft(updatedAt: isChinese ? "本地草稿" : "Local draft")
    }

    private var overviewSaveState: EditorSaveState {
        switch studioSaveState {
        case .savedDraft: return chapterRemoval.saveUnconfirmed ? .unsaved : .saved
        case .unsavedChanges: return .unsaved
        case .saveFailed: return .failed
        }
    }

    private var overviewSaveDetail: Text? {
        switch studioSaveState {
        case .savedDraft: return OpsR3Text.text("editor.save.local")
        case .unsavedChanges: return nil
        case .saveFailed(let reason, _): return Text(verbatim: reason)
        }
    }

}

struct ProjectEditReferenceField: View {
    let title: LocalizedStringKey
    @Binding var value: String
    let identifier: String
    /// Kept for call sites; the deferred-media caption is no longer shown.
    var showsDeferredHint = false
    var body: some View {
        TextField(title, text: $value).textInputAutocapitalization(.never).autocorrectionDisabled()
            .accessibilityIdentifier(identifier)
    }
}
/// Manual IDs remain available when the scoped category reader is unavailable.
@MainActor struct ProjectEditCategoryField: View {
    @Binding var selection: [Int]
    @Environment(\.projectCategoryReader) private var categoryReader
    var categoryModel: ProjectEditModel? = nil
    func categoryEditing(_ model: ProjectEditModel) -> Self { var result = self; result.categoryModel = model; return result }
    @State private var text = ""
    @State private var invalid = false
    @FocusState private var focused: Bool
    var body: some View {
        // The category picker is the normal way in; typed IDs only when no category list can be read.
        if let categoryModel, categoryReader != nil {
            HStack {
                ProjectCategoryPickerEntry(model: categoryModel)
                Spacer()
                Text(verbatim: selection.isEmpty ? "—" : appLocalized("publishModes.selectedCount \(selection.count)", locale: locale))
                    .foregroundStyle(.secondary)
            }
        } else {
            manualEntry
        }
    }
    @Environment(\.locale) private var locale
    private var manualEntry: some View {
        VStack(alignment: .leading) {
            TextField("projectEdit.categories", text: $text).keyboardType(.numbersAndPunctuation).focused($focused)
                .accessibilityIdentifier("projectEdit.categories")
                .onChange(of: text) { _, value in
                    let parts = value.split(separator: ",", omittingEmptySubsequences: false)
                    let ids = parts.compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                    invalid = !value.isEmpty && (ids.count != parts.count || ids.contains { $0 <= 0 })
                    // Invalid text clears selection; review must not silently send old IDs.
                    selection = invalid ? [] : ids
                }
            if invalid { Text("projectEdit.validation.categories").font(.footnote).foregroundStyle(CYColor.dangerText) }
            if let categoryModel { ProjectCategoryPickerEntry(model: categoryModel) }
        }.onAppear { text = selection.map(String.init).joined(separator: ",") }
            .onChange(of: selection) { _, value in if !focused { text = value.map(String.init).joined(separator: ",") } }
    }
}
@MainActor struct ProjectEditDateField: View {
    let title: LocalizedStringKey
    @Binding var value: String
    let identifier: String
    var dateContext: ProjectEditDatePickerContext? = nil
    func dateEditing(_ context: ProjectEditDatePickerContext) -> Self {
        var result = self; result.dateContext = context; return result
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(title, text: $value).textInputAutocapitalization(.never).autocorrectionDisabled()
                .accessibilityIdentifier(identifier)
            if let dateContext { ProjectEditDatePickerEntry(context: dateContext).id(dateContext.id) }
        }
    }
}

struct ProjectEditName: View {
    let value: String
    let fallback: LocalizedStringKey
    var body: some View { if value.isEmpty { Text(fallback) } else { Text(verbatim: value) } }
}

/// Shared only by the P02 editor family; system groups and rows expand with type.
struct ProjectEditorFormSurface: ViewModifier {
    func body(content: Content) -> some View {
        content.formStyle(.grouped)
            .environment(\.defaultMinListRowHeight, 44)
            .scrollDismissesKeyboard(.interactively)
    }
}

/// A visible label remains after entry. The original text field owns its
/// accessibility label, binding, keyboard, focus and validation identity.
struct ProjectEditorField<Content: View>: View {
    let title: LocalizedStringKey
    let content: Content
    init(title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title; self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
            content
        }.padding(.vertical, 4)
    }
}

private extension View {
    func cyCreatorLightSheet() -> some View {
        self
            .cyCreatorAuthoringRoot()
    }
}

/// U02-03 替换地点 (MP location-todos `replacePlace`): the stop whose place the author changes in its own editor page.
struct ProjectEditPlaceTarget: Hashable {
    let chapterID: String
    let nodeID: String
}

/// `POST api/club/my`, injected beside the category reader. Empty when the host has no session.
struct ProjectEditClubCatalog {
    var load: () async -> [ProjectEditClubOption]
    init(load: @escaping () async -> [ProjectEditClubOption]) { self.load = load }
}

private struct ProjectEditClubCatalogKey: EnvironmentKey {
    static let defaultValue: ProjectEditClubCatalog? = nil
}

extension EnvironmentValues {
    var projectEditClubCatalog: ProjectEditClubCatalog? {
        get { self[ProjectEditClubCatalogKey.self] }
        set { self[ProjectEditClubCatalogKey.self] = newValue }
    }
}

extension ProjectEditModel {
    func placeTarget(nodeID: String) -> ProjectEditPlaceTarget? {
        for chapter in draft.chapters where chapter.nodes.contains(where: { $0.id == nodeID }) {
            return ProjectEditPlaceTarget(chapterID: chapter.id, nodeID: nodeID)
        }
        return nil
    }
}

/// MP fabu .slopes-tag: icon and words 6rpx apart (the tag's `gap`).
private struct VFTPFabuTagLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: VFTP.rpx(6)) { configuration.icon; configuration.title }
    }
}
