import SwiftUI
import UIKit

struct ProfileEditReloadConfirmation: Identifiable {
    let id = UUID()
    fileprivate let identity: ProfileReadIdentity
    fileprivate let viewerRevision: UInt64?
    fileprivate let generation: Int
    fileprivate let modelRevision: Int
    fileprivate let reloadContextRevision: UInt64
    fileprivate let snapshot: ProfileEditSnapshot
    fileprivate let draft: ProfileEditDraft
}

/// A local navigation decision, never permission to save or retry a write.
struct ProfileEditExitConfirmation: Identifiable {
    let id = UUID()
    fileprivate let identity: ProfileReadIdentity
    fileprivate let viewerRevision: UInt64?
    fileprivate let generation: Int
    fileprivate let modelRevision: Int
    fileprivate let contextRevision: UInt64
    fileprivate let snapshot: ProfileEditSnapshot
    fileprivate let draft: ProfileEditDraft
    fileprivate let writeWasLocked: Bool
}

/// One local category-picker session. This carries no permission to read or save.
struct ProfilePreferencePickerEdit: Identifiable {
    let context: ProfileTextFieldEdit
    let reader: (any DiscoveryReading)?
    let readerIdentity: String?
    let readerConfigured: Bool
    let selected: [Int]
    var id: UUID { context.id }
}

@MainActor
final class ProfileEditModel: ObservableObject {
    let coordinator: ProfileEditCoordinator
    @Published var draft = ProfileEditDraft() { didSet { retirePreferencePicker(); retireSavedReturn(); retireTextEdit(); avatarDraftRevision &+= 1; if draft.avatarReplacement == nil { avatarPreview = nil }; retireReload() } }
    @Published var confirmation: ProfileEditConfirmation?
    @Published private(set) var reloadConfirmation: ProfileEditReloadConfirmation?
    @Published private(set) var exitConfirmation: ProfileEditExitConfirmation?
    @Published private(set) var textEdit: ProfileTextFieldEdit?
    @Published private(set) var preferencePicker: ProfilePreferencePickerEdit?
    private struct ReviewedDraft {
        let reviewID: UUID
        let generation: Int
        let modelRevision: Int
        let draftRevision: UInt64
        let draft: ProfileEditDraft
        let identity: ProfileReadIdentity?
        let viewerRevision: UInt64?
    }
    private var reviewedDraft: ReviewedDraft?
    private var savedReturnRevision: UInt64 = 0
    private struct SavedReturnOwner {
        let receipt: ProfileSavedReturn
        let generation: Int
        let revision: UInt64
        let draft: ProfileEditDraft
    }
    private var savedReturnOwner: SavedReturnOwner?
    func retireSavedReturn() { savedReturnRevision &+= 1; savedReturnOwner = nil }
    /// The view invokes its navigation callback only after this synchronous fence.
    func consumeSavedReturn(_ value: ProfileSavedReturn) -> Bool {
        guard let owner = savedReturnOwner, owner.receipt == value else { return false }
        savedReturnOwner = nil
        guard !Task.isCancelled, !exitCommitted, !busy, !coordinator.isBusy,
              owner.generation == generation, owner.revision == savedReturnRevision,
              Self.sameDraft(draft, owner.draft), coordinator.consumeSavedReturn(value) else { return false }
        return true
    }
    private var exitCommitted = false
    @Published private(set) var busy = false
    @Published private(set) var revision = 0
    @Published private(set) var contractShownName: String?
    @Published private(set) var contractPhoneMask: String?
    @Published private(set) var contractIntroduction: String?
    let avatarEditorID = UUID()
    @Published private(set) var avatarLifetimeID = UUID()
    @Published private(set) var avatarPreview: RetainedSelectedImage?
    /// A3-01: local previews of staged 探索作品 / 联系二维码 uploads, keyed by the staged replacement id.
    @Published private(set) var mediaPreviews: [UUID: RetainedSelectedImage] = [:]
    private(set) var avatarDraftRevision: UInt64 = 0
    var avatarPresentationActive = false
    private var avatarActive = true
    private var avatarRetirement: (() -> Void)?
    private var mediaRetirements: [ProfileMediaKind: () -> Void] = [:]
    private var generation = 0
    private var reloadContextRevision: UInt64 = 0
    private var contextIdentity: ProfileReadIdentity?
    private var contextViewerRevision: UInt64?
    init(coordinator: ProfileEditCoordinator) {
        self.coordinator = coordinator
        contextIdentity = coordinator.identity; contextViewerRevision = coordinator.viewerRevision
    }
    /// Compare the typed bytes, including whitespace and Unicode normalization.
    private static func sameDraft(_ lhs: ProfileEditDraft, _ rhs: ProfileEditDraft) -> Bool {
        lhs.name.utf8.elementsEqual(rhs.name.utf8) && lhs.introduction.utf8.elementsEqual(rhs.introduction.utf8)
        && lhs.routePreferenceIDs == rhs.routePreferenceIDs && lhs.avatarReplacement == rhs.avatarReplacement
        && ProfileCasePortfolio.sameText(lhs.caseIntroduction, rhs.caseIntroduction)
        && lhs.removesContactQR == rhs.removesContactQR
        && lhs.removesCasePictures == rhs.removesCasePictures && lhs.casePictureSubset == rhs.casePictureSubset
        && lhs.addedCasePictures == rhs.addedCasePictures && lhs.contactQRReplacement == rhs.contactQRReplacement
    }
    private static func sameSnapshot(_ lhs: ProfileEditSnapshot, _ rhs: ProfileEditSnapshot) -> Bool {
        lhs.id == rhs.id && ProfileCasePortfolio.sameText(lhs.caseIntroduction, rhs.caseIntroduction) && zip([lhs.nickname, lhs.introduction, lhs.avatar, lhs.wechat, lhs.casePics, lhs.tagIds],
                              [rhs.nickname, rhs.introduction, rhs.avatar, rhs.wechat, rhs.casePics, rhs.tagIds])
            .allSatisfy { $0.0.utf8.elementsEqual($0.1.utf8) }
    }
    /// Row text is the committed profile. An unchanged draft shows the loaded shown name
    /// (non-blank name, otherwise nickname). A local sheet confirm replaces that row.
    var displayedName: String {
        let loaded = coordinator.snapshot?.nickname ?? ""
        if !draft.name.utf8.elementsEqual(loaded.utf8) { return draft.name }
        let shown = contractShownName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return shown.isEmpty ? draft.name : shown
    }
    var displayedIntroduction: String {
        let loaded = coordinator.snapshot?.introduction ?? ""
        if !draft.introduction.utf8.elementsEqual(loaded.utf8) { return draft.introduction }
        return contractIntroduction ?? draft.introduction
    }
    private var hasUnsavedDraft: Bool {
        guard let snapshot = coordinator.snapshot else { return false }
        let sameText = draft.name.utf8.elementsEqual(snapshot.nickname.utf8)
            && draft.introduction.utf8.elementsEqual(snapshot.introduction.utf8)
        let samePreferences = draft.routePreferenceIDs.map { $0.map(String.init).joined(separator: ",").utf8.elementsEqual(snapshot.tagIds.utf8) } ?? true
        return !sameText || !samePreferences || draft.avatarReplacement != nil
            || !draft.addedCasePictures.isEmpty || draft.contactQRReplacement != nil
            || (draft.caseIntroduction.map { !ProfileCasePortfolio.sameText($0, snapshot.caseIntroduction) } ?? false)
            || (draft.removesContactQR && !snapshot.wechat.isEmpty)
            || (draft.removesCasePictures && ProfileCasePortfolio(casePics: snapshot.casePics).imageCount > 0)
            || draft.casePictureSubset?.hasChanges == true
    }
    /// Saved-image access only. Existing draft/save/clear logic remains unchanged.
    var savedAvatarReadSnapshot: ProfileEditSnapshot? {
        guard canBeginTextEdit else { return nil }
        return coordinator.currentAvatarReadSnapshot
    }
    func currentMediaReadSnapshot(for value: ProfileTextFieldEdit) -> ProfileEditSnapshot? {
        guard textEdit?.id == value.id, value.field == .casePictures || value.field == .contactQR,
              avatarActive, !exitCommitted, !busy, !coordinator.isBusy, !coordinator.isLocked,
              confirmation == nil, coordinator.confirmation == nil, reloadConfirmation == nil,
              exitConfirmation == nil, !avatarPresentationActive, preferencePicker == nil,
              coordinator.identity == value.identity, coordinator.viewerRevision == value.viewerRevision,
              generation == value.generation, revision == value.modelRevision,
              avatarDraftRevision == value.draftRevision, Self.sameDraft(draft, value.draft),
              let snapshot = coordinator.currentAvatarReadSnapshot,
              ProfileSavedMediaExact.snapshot(snapshot) == ProfileSavedMediaExact.snapshot(value.snapshot) else { return nil }
        return snapshot
    }
    /// This is local scratch editing, never an independent server save.
    var canBeginTextEdit: Bool {
        avatarActive && !exitCommitted && !busy && !coordinator.isBusy && !coordinator.isLocked
            && coordinator.isConfigured && coordinator.snapshot != nil
            && confirmation == nil && coordinator.confirmation == nil
            && reloadConfirmation == nil && exitConfirmation == nil
            && textEdit == nil && preferencePicker == nil && !avatarPresentationActive
    }
    func beginPreferencePicker(reader: (any DiscoveryReading)?) {
        guard avatarActive, !exitCommitted else { return }
        synchronizeContext()
        guard canBeginTextEdit, let identity = coordinator.identity,
              let snapshot = coordinator.snapshot, snapshot.id == identity.accountID else { return }
        let context = ProfileTextFieldEdit(field: .preferences, identity: identity,
            viewerRevision: coordinator.viewerRevision, generation: generation, modelRevision: revision,
            draftRevision: avatarDraftRevision, snapshot: snapshot, draft: draft)
        guard let selected = ProfilePreferenceRemoval.selection(draft: draft, snapshot: snapshot) else { return }
        preferencePicker = .init(context: context, reader: reader,
            readerIdentity: reader?.discoveryPresentationIdentity, readerConfigured: reader?.isConfigured == true,
            selected: selected)
    }
    func retirePreferencePicker() { preferencePicker = nil }
    func cancelPreferencePicker(_ value: ProfilePreferencePickerEdit) {
        guard preferencePicker?.id == value.id else { return }
        retirePreferencePicker()
    }
    private func ownsPreferencePicker(_ value: ProfilePreferencePickerEdit) -> Bool {
        let context = value.context
        guard preferencePicker?.id == value.id, avatarActive, !exitCommitted, !busy,
              !coordinator.isBusy, !coordinator.isLocked, coordinator.isConfigured,
              textEdit == nil, confirmation == nil, coordinator.confirmation == nil,
              reloadConfirmation == nil, exitConfirmation == nil, !avatarPresentationActive,
              coordinator.identity == context.identity, coordinator.viewerRevision == context.viewerRevision,
              generation == context.generation, revision == context.modelRevision,
              avatarDraftRevision == context.draftRevision, Self.sameDraft(draft, context.draft),
              let snapshot = coordinator.snapshot, Self.sameSnapshot(snapshot, context.snapshot),
              (value.reader?.isConfigured == true) == value.readerConfigured,
              ProfileCasePortfolio.sameText(value.reader?.discoveryPresentationIdentity, value.readerIdentity) else { return false }
        return true
    }
    /// Shared picker reads and Done both consult this live, captured owner gate.
    func preferencePickerIdentity(_ value: ProfilePreferencePickerEdit) -> ProfileReadIdentity? {
        guard ownsPreferencePicker(value) else { cancelPreferencePicker(value); return nil }
        return value.context.identity
    }
    func preferencePickerPresentation(for value: ProfilePreferencePickerEdit?) -> Binding<ProfilePreferencePickerEdit?> {
        Binding(get: {
            guard let value, self.ownsPreferencePicker(value) else { return nil }
            return self.preferencePicker
        }, set: { next in
            if next == nil, let value { self.cancelPreferencePicker(value) }
        })
    }
    @discardableResult func confirmPreferencePicker(_ value: ProfilePreferencePickerEdit, selectedIDs: [Int]) -> Bool {
        guard ownsPreferencePicker(value), value.readerConfigured,
              ProfilePreferenceRemoval.validIDs(selectedIDs) else { cancelPreferencePicker(value); return false }
        // Consume synchronously before handing the existing picker result to the local draft.
        retirePreferencePicker()
        draft.routePreferenceIDs = selectedIDs
        return true
    }
    func beginTextEdit(_ field: ProfileTextField) {
        guard !exitCommitted else { return }
        synchronizeContext()
        guard canBeginTextEdit, let identity = coordinator.identity,
              let snapshot = coordinator.snapshot else { return }
        textEdit = .init(field: field, identity: identity, viewerRevision: coordinator.viewerRevision,
            generation: generation, modelRevision: revision, draftRevision: avatarDraftRevision,
            snapshot: snapshot, draft: draft)
    }
    func cancelTextEdit(_ value: ProfileTextFieldEdit) {
        guard textEdit?.id == value.id else { return }
        retireTextEdit()
    }
    private func retireTextEdit() { textEdit = nil }
    /// A previously retained sheet binding cannot observe or dismiss a later editor.
    func textEditPresentation(for presented: ProfileTextFieldEdit?) -> Binding<ProfileTextFieldEdit?> {
        return .init(get: {
            guard let presented, self.textEdit?.id == presented.id else { return nil }
            return self.textEdit
        }, set: { value in
            if value == nil, let presented { self.cancelTextEdit(presented) }
        })
    }
    @discardableResult func confirmTextEdit(_ value: ProfileTextFieldEdit, text: String) -> Bool {
        guard textEdit?.id == value.id else { return false }
        guard avatarActive, !exitCommitted, !busy, !coordinator.isBusy, !coordinator.isLocked,
              confirmation == nil, coordinator.confirmation == nil,
              reloadConfirmation == nil, exitConfirmation == nil, !avatarPresentationActive,
              coordinator.identity == value.identity, coordinator.viewerRevision == value.viewerRevision,
              generation == value.generation, revision == value.modelRevision,
              avatarDraftRevision == value.draftRevision, Self.sameDraft(draft, value.draft),
              let snapshot = coordinator.snapshot, Self.sameSnapshot(snapshot, value.snapshot) else {
            cancelTextEdit(value); return false
        }
        // Consume before assigning: a repeated or late action cannot touch a newer field.
        retireTextEdit()
        var next = draft
        switch value.field {
        case .name: next.name = text
        case .introduction: next.introduction = text
        case .caseIntroduction:
            guard snapshot.caseIntroduction != nil else { return false }
            next.caseIntroduction = ProfileCasePortfolio.sameText(text, snapshot.caseIntroduction) ? nil : text
        case .contactQR:
            // A QR editor may retain original bytes or clear them, never supply a replacement URL.
            guard text.isEmpty || text.utf8.elementsEqual(snapshot.wechat.utf8) else { return false }
            next.removesContactQR = text.isEmpty && !snapshot.wechat.isEmpty
        case .casePictures:
            guard text.isEmpty || text.utf8.elementsEqual(snapshot.casePics.utf8) else { return false }
            next.removesCasePictures = text.isEmpty && ProfileCasePortfolio(casePics: snapshot.casePics).imageCount > 0
            next.casePictureSubset = nil
        case .preferences:
            guard let original = ProfilePreferenceRemoval.selection(draft: draft, snapshot: snapshot),
                  let selected = ProfilePreferenceRemoval.parse(text),
                  ProfilePreferenceRemoval.isOrderedSubset(selected, of: original) else { return false }
            // No-op confirmation must keep nil/raw preservation and existing staged edits.
            if selected != original { next.routePreferenceIDs = selected }
        }
        draft = next
        return true
    }
    @discardableResult func confirmContactQR(_ value: ProfileTextFieldEdit, remove: Bool) -> Bool {
        guard value.field == .contactQR else { return false }
        return confirmTextEdit(value, text: remove ? "" : value.snapshot.wechat)
    }
    @discardableResult func confirmPreferenceRemoval(_ value: ProfileTextFieldEdit, selectedIDs: [Int]) -> Bool {
        guard value.field == .preferences,
              ProfilePreferenceRemoval.validIDs(selectedIDs) else { return false }
        return confirmTextEdit(value, text: selectedIDs.map(String.init).joined(separator: ","))
    }
    @discardableResult func confirmCasePictureRemoval(_ value: ProfileTextFieldEdit, remove: Bool) -> Bool {
        guard value.field == .casePictures else { return false }
        return confirmTextEdit(value, text: remove ? "" : value.snapshot.casePics)
    }
    @discardableResult func confirmCasePictureSubset(_ value: ProfileTextFieldEdit, retainedIndices: [Int]) -> Bool {
        guard value.field == .casePictures,
              let subset = try? ProfileCasePictureSubset(source: value.snapshot.casePics, retainedIndices: retainedIndices) else { return false }
        if retainedIndices.isEmpty, subset.originalCount > 0 {
            return confirmCasePictureRemoval(value, remove: true)
        }
        // Reuse the entire one-use field/source/draft/session fence before staging.
        guard confirmTextEdit(value, text: value.snapshot.casePics) else { return false }
        var next = draft; next.casePictureSubset = subset.hasChanges ? subset : nil
        draft = next
        return true
    }
    func ownsAvatarScope(_ scope: ProfileAvatarScope) -> Bool {
        avatarActive && scope.editorID == avatarEditorID && scope.lifetimeID == avatarLifetimeID &&
            coordinator.identity == scope.identity && coordinator.viewerRevision == scope.viewerRevision
    }
    func avatarTarget(source: ProfileAvatarUploadClient) -> ProfileAvatarTarget? {
        guard avatarActive, !busy, confirmation == nil, reloadConfirmation == nil, exitConfirmation == nil, textEdit == nil, draft.avatarReplacement == nil,
              let snapshot = coordinator.snapshot,
              let scope = coordinator.avatarScope(source: source, editorID: avatarEditorID, lifetimeID: avatarLifetimeID) else { return nil }
        return try? .init(scope: scope, snapshot: snapshot, draft: draft, draftRevision: avatarDraftRevision)
    }
    func stageAvatar(_ replacement: ProfileAvatarReplacement, preview: RetainedSelectedImage?) {
        // Flow checked this exact owner, snapshot, draft and revision immediately before calling.
        draft = draft.stagingAvatar(replacement); avatarPreview = preview
    }
    func discardAvatar(id: UUID) {
        guard !busy, !coordinator.isLocked, draft.avatarReplacement?.id == id else { return }
        draft = .init(name: draft.name, introduction: draft.introduction, routePreferenceIDs: draft.routePreferenceIDs, caseIntroduction: draft.caseIntroduction, removesContactQR: draft.removesContactQR, removesCasePictures: draft.removesCasePictures, casePictureSubset: draft.casePictureSubset).carryingUploads(of: draft)
    }
    /// A3-01: a 探索作品 / 联系二维码 upload target. Unlike the avatar, a staged avatar does not block it;
    /// 探索作品 stops at the mini-program's 9 pictures, 联系二维码 takes one staged replacement.
    func mediaTarget(source: ProfileAvatarUploadClient, kind: ProfileMediaKind) -> ProfileAvatarTarget? {
        guard kind != .avatar else { return avatarTarget(source: source) }
        guard avatarActive, !busy, confirmation == nil, reloadConfirmation == nil, exitConfirmation == nil, textEdit == nil,
              let snapshot = coordinator.snapshot,
              kind != .casePicture || draft.casePictureCount(keeping: snapshot) < ProfileMediaKind.casePictureLimit,
              kind != .contactQR || draft.contactQRReplacement == nil,
              let scope = coordinator.avatarScope(source: source, editorID: avatarEditorID, lifetimeID: avatarLifetimeID) else { return nil }
        return try? .init(mediaScope: scope, snapshot: snapshot, draft: draft, draftRevision: avatarDraftRevision)
    }
    func stageMedia(_ replacement: ProfileAvatarReplacement, kind: ProfileMediaKind, preview: RetainedSelectedImage?) {
        // Flow checked this exact owner, snapshot, draft and revision immediately before calling.
        switch kind {
        case .avatar: stageAvatar(replacement, preview: preview); return
        case .casePicture: draft = draft.stagingCasePicture(replacement)
        case .contactQR: draft = draft.stagingContactQR(replacement)
        }
        pruneMediaPreviews()
        if let preview { mediaPreviews[replacement.id] = preview }
    }
    func discardMedia(id: UUID) {
        guard !busy, !coordinator.isLocked else { return }
        if draft.contactQRReplacement?.id == id { draft = draft.removingContactQRReplacement() }
        else if draft.addedCasePictures.contains(where: { $0.id == id }) { draft = draft.removingAddedCasePicture(id: id) }
        pruneMediaPreviews()
    }
    private func pruneMediaPreviews() {
        let live = Set((draft.addedCasePictures + [draft.contactQRReplacement].compactMap { $0 }).map(\.id))
        if mediaPreviews.keys.contains(where: { !live.contains($0) }) { mediaPreviews = mediaPreviews.filter { live.contains($0.key) } }
    }
    func observeAvatarRetirement(_ action: @escaping () -> Void) { avatarRetirement = action }
    func observeMediaRetirement(_ kind: ProfileMediaKind, _ action: @escaping () -> Void) { mediaRetirements[kind] = action }
    func retireAvatar() {
        if avatarActive { suspendForBackground() } else { retireTextEdit(); retireAvatarResources() }
    }
    /// App suspension is not an explicit cancellation of same-owner text scratch.
    /// Removal/media editors retain the stricter retirement behavior.
    func suspendForBackground() {
        let retainsText: Bool
        if let edit = textEdit, [.name, .introduction, .caseIntroduction].contains(edit.field),
           edit.identity == coordinator.identity, edit.viewerRevision == coordinator.viewerRevision,
           edit.generation == generation, edit.modelRevision == revision,
           edit.draftRevision == avatarDraftRevision, Self.sameDraft(edit.draft, draft),
           let snapshot = coordinator.snapshot, Self.sameSnapshot(edit.snapshot, snapshot) {
            retainsText = true
        } else { retainsText = false }
        if !retainsText { retireTextEdit() }
        // The existing confirmTextEdit avatarActive guard denies late Apply while suspended.
        retireAvatarResources()
    }
    private func retireAvatarResources() { retirePreferencePicker(); retireSavedReturn(); cancelExit(); reviewedDraft = nil; avatarActive = false; avatarLifetimeID = UUID(); avatarPreview = nil; avatarRetirement?(); mediaPreviews = [:]; mediaRetirements.values.forEach { $0() } }
    func activateAvatar() { avatarActive = true }
    private func avatarSaveValidity(for captured: ProfileEditDraft) -> ProfileAvatarSaveValidity? {
        let uploads = captured.stagedUploads
        guard !uploads.isEmpty else { return nil }
        let revision = avatarDraftRevision, fingerprint = ProfileAvatarExact.draft(captured)
        return ProfileAvatarSaveValidity { [weak self] in
            guard let self else { return false }
            return uploads.allSatisfy({ self.ownsAvatarScope($0.receipt.target.scope) }) && self.avatarDraftRevision == revision &&
                ProfileAvatarExact.draft(self.draft) == fingerprint
        }
    }
    /// Disable unreviewed modal dismissal while local changes or an operation exist.
    /// The explicit Back action remains available after an unknown save has settled.
    var blocksInteractiveExit: Bool { !exitCommitted && (hasUnsavedDraft || textEdit != nil || busy || coordinator.isBusy) }
    var canRequestExit: Bool {
        !exitCommitted && !busy && !coordinator.isBusy && confirmation == nil
            && coordinator.confirmation == nil && reloadConfirmation == nil && textEdit == nil && !avatarPresentationActive
    }
    func cancelExit() { exitConfirmation = nil }
    /// True means the caller may dismiss now; false either presents a review or blocks
    /// a competing operation. Nothing in this path dispatches a read or a write.
    @discardableResult func requestExit() -> Bool {
        synchronizeContext()
        guard canRequestExit else { return false }
        cancelExit()
        guard hasUnsavedDraft else { return commitExit() }
        guard let identity = coordinator.identity, let snapshot = coordinator.snapshot else { return false }
        exitConfirmation = .init(identity: identity, viewerRevision: coordinator.viewerRevision,
            generation: generation, modelRevision: revision, contextRevision: reloadContextRevision,
            snapshot: snapshot, draft: draft, writeWasLocked: coordinator.isLocked)
        return false
    }
    private func canExit(_ value: ProfileEditExitConfirmation) -> Bool {
        guard canRequestExit, coordinator.identity == value.identity,
              coordinator.viewerRevision == value.viewerRevision, generation == value.generation,
              revision == value.modelRevision, reloadContextRevision == value.contextRevision,
              coordinator.isLocked == value.writeWasLocked,
              Self.sameDraft(draft, value.draft), let snapshot = coordinator.snapshot else { return false }
        return Self.sameSnapshot(snapshot, value.snapshot)
    }
    /// Validate and consume synchronously, so a stale or repeated dialog action cannot
    /// navigate a newer editor. The coordinator's pending-write lock is never cleared.
    @discardableResult func confirmExit(_ value: ProfileEditExitConfirmation) -> Bool {
        guard exitConfirmation?.id == value.id else { return false }
        guard canExit(value) else { cancelExit(); return false }
        return commitExit()
    }
    private func commitExit() -> Bool {
        guard !exitCommitted else { return false }
        exitCommitted = true
        retireReload(); retireAvatar()
        coordinator.leaveScreen()
        draft = .init()
        return true
    }
    func cancelReload() { reloadConfirmation = nil }
    func retireReload() { reloadContextRevision &+= 1; cancelReload(); cancelExit() }
    func requestReload() async {
        retireSavedReturn()
        guard !exitCommitted else { return }
        guard textEdit == nil else { return }
        synchronizeContext()
        guard !busy, !coordinator.isBusy, confirmation == nil, coordinator.confirmation == nil else { return }
        retireReload()
        // A locked write uses the original read-only reconciliation path unchanged.
        guard !coordinator.isLocked, hasUnsavedDraft else { await load(); return }
        guard let identity = coordinator.identity, let snapshot = coordinator.snapshot,
              coordinator.isConfigured else { return }
        reloadConfirmation = .init(identity: identity, viewerRevision: coordinator.viewerRevision,
            generation: generation, modelRevision: revision, reloadContextRevision: reloadContextRevision,
            snapshot: snapshot, draft: draft)
    }
    private func canReload(_ value: ProfileEditReloadConfirmation) -> Bool {
        guard !busy, !coordinator.isBusy, !coordinator.isLocked, coordinator.isConfigured,
              confirmation == nil, coordinator.confirmation == nil,
              coordinator.identity == value.identity, coordinator.viewerRevision == value.viewerRevision,
              generation == value.generation, revision == value.modelRevision,
              reloadContextRevision == value.reloadContextRevision,
              Self.sameDraft(draft, value.draft), let snapshot = coordinator.snapshot else { return false }
        return Self.sameSnapshot(snapshot, value.snapshot)
    }
    /// Consume the dialog synchronously before SwiftUI dismisses it; recheck again
    /// when the task starts so a queued action cannot reload another context.
    @discardableResult func confirmReload(_ value: ProfileEditReloadConfirmation) -> Task<Void, Never>? {
        guard reloadConfirmation?.id == value.id else { return nil }
        guard canReload(value) else { cancelReload(); return nil }
        reloadConfirmation = nil
        return Task { [weak self] in
            guard let self, !Task.isCancelled, self.canReload(value) else { return }
            await self.load()
        }
    }
    private func synchronizeContext() {
        guard contextIdentity != coordinator.identity || contextViewerRevision != coordinator.viewerRevision else { return }
        retireTextEdit()
        retireReload(); retireAvatar(); activateAvatar()
        generation += 1; draft = .init(); confirmation = nil; busy = false
        contextIdentity = coordinator.identity; contextViewerRevision = coordinator.viewerRevision
        coordinator.synchronizeSession()
    }
    func resetAndLoad() async {
        // A committed exit ends this model's lifetime. Only a new navigation
        // destination/model may reopen; a delayed or cancelled .task may not.
        guard !exitCommitted, !Task.isCancelled else { return }
        retireTextEdit()
        retireReload(); retireAvatar(); activateAvatar()
        generation += 1; draft = .init(); confirmation = nil; busy = false
        coordinator.synchronizeSession()
        await load()
    }
    func load() async {
        retireSavedReturn()
        guard !exitCommitted else { return }
        guard textEdit == nil else { return }
        retireReload()
        synchronizeContext()
        guard !busy else { return }
        let identity = coordinator.identity, viewerRevision = coordinator.viewerRevision
        let request = generation; busy = true
        let loaded = await coordinator.load()
        guard request == generation else { return }
        guard retainContext(identity: identity, viewerRevision: viewerRevision) else { return }
        // Failed refresh keeps all unsaved fields, including route preferences.
        if loaded, let snapshot = coordinator.snapshot { draft = snapshot.draft }
        if loaded, let editor = await AccountPublishContractLane.profileEditor() {
            guard request == generation, retainContext(identity: identity, viewerRevision: viewerRevision) else { return }
            contractShownName = editor.shownName
            contractPhoneMask = editor.phoneMasked
            contractIntroduction = editor.introduction
        }
        busy = false; revision += 1
    }
    // Retain drafts only within the exact viewer context, including role/token ABA fences.
    private func retainContext(identity: ProfileReadIdentity?, viewerRevision: UInt64?) -> Bool {
        guard coordinator.identity == identity, coordinator.viewerRevision == viewerRevision else {
            synchronizeContext(); revision += 1
            return false
        }
        return true
    }
    func prepare() async {
        retireSavedReturn()
        guard !exitCommitted else { return }
        guard textEdit == nil else { return }
        retireReload()
        synchronizeContext()
        let identity = coordinator.identity, viewerRevision = coordinator.viewerRevision
        let request = generation; busy = true
        let captured = draft, capturedRevision = avatarDraftRevision
        reviewedDraft = nil
        await coordinator.prepare(draft, avatarValidity: avatarSaveValidity(for: draft))
        guard request == generation else { return }
        guard retainContext(identity: identity, viewerRevision: viewerRevision) else { return }
        confirmation = coordinator.confirmation; busy = false; revision += 1
        if coordinator.messageKey == "profile.edit.changed", let snapshot = coordinator.snapshot { draft = snapshot.draft }
        if let value = confirmation, avatarDraftRevision == capturedRevision, Self.sameDraft(draft, captured) {
            reviewedDraft = .init(reviewID: value.id, generation: generation, modelRevision: revision,
                draftRevision: capturedRevision, draft: captured, identity: identity, viewerRevision: viewerRevision)
        }
    }
    func canRestoreReviewedDraft(_ value: ProfileEditConfirmation) -> Bool {
        guard !exitCommitted, !busy, !coordinator.isBusy, !coordinator.isLocked,
              textEdit == nil, !avatarPresentationActive, reloadConfirmation == nil, exitConfirmation == nil,
              confirmation == value, coordinator.confirmation == value,
              let captured = reviewedDraft, captured.reviewID == value.id,
              captured.generation == generation, captured.modelRevision == revision,
              captured.draftRevision == avatarDraftRevision, Self.sameDraft(draft, captured.draft),
              captured.identity == coordinator.identity, captured.viewerRevision == coordinator.viewerRevision else { return false }
        return true
    }
    /// Restore every field atomically from the latest reviewed self read and remain here.
    @discardableResult func restoreReviewedDraft(_ value: ProfileEditConfirmation) -> Bool {
        guard canRestoreReviewedDraft(value), let snapshot = coordinator.discardReviewedDraft(value) else { return false }
        reviewedDraft = nil; confirmation = nil
        retireReload(); retireAvatar(); activateAvatar()
        draft = snapshot.draft; revision += 1
        return true
    }
    @discardableResult func save(_ value: ProfileEditConfirmation) async -> ProfileSavedReturn? {
        let returnsReviewedDraft = canRestoreReviewedDraft(value)
        retireSavedReturn()
        guard !exitCommitted else { return nil }
        guard textEdit == nil else { return nil }
        retireReload()
        synchronizeContext()
        let identity = coordinator.identity, viewerRevision = coordinator.viewerRevision
        let request = generation, returnRevision = savedReturnRevision
        let capturedDraft = draft, capturedDraftRevision = avatarDraftRevision
        reviewedDraft = nil; confirmation = nil; busy = true
        let receipt = await coordinator.save(value)
        guard request == generation else { return nil }
        guard retainContext(identity: identity, viewerRevision: viewerRevision) else { return nil }
        let mayReturn = returnsReviewedDraft && !Task.isCancelled && !exitCommitted && returnRevision == savedReturnRevision
            && capturedDraftRevision == avatarDraftRevision && Self.sameDraft(draft, capturedDraft)
        if coordinator.messageKey == "profile.edit.saved" || coordinator.messageKey == "profile.edit.changed",
           let snapshot = coordinator.snapshot { draft = snapshot.draft }
        busy = false; revision += 1
        if coordinator.messageKey == "profile.edit.nicknameTaken" || coordinator.messageKey == "profile.edit.nicknameInvalid" {
            reopenNicknameAfterRejection()
        }
        guard mayReturn, let receipt else { return nil }
        savedReturnOwner = .init(receipt: receipt, generation: generation,
            revision: savedReturnRevision, draft: draft)
        return receipt
    }
    /// A3-07: a save the server refused for the nickname reopens the nickname sheet (its live check then
    /// shows 已被占用 and the suggestions), once the review sheet has finished leaving.
    private func reopenNicknameAfterRejection() {
        let request = generation, current = revision
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard let self, self.generation == request, self.revision == current, self.textEdit == nil, self.confirmation == nil else { return }
            self.beginTextEdit(.name)
        }
    }
}

/// Parent passes its live session revision and retains the coordinator outside navigation.
struct ProfileEditView: View {
    /// r11 A3-10: MP gerenziliao.wxml:36-38 更换背景 sits under the name in the first block. Hosts that know the local cover
    /// owner (AccountView) pass it with `localCover(owner:reader:)`; others keep the page without it.
    private(set) var localCoverOwner: ProfileLocalCoverOwner? = nil
    private(set) var localCoverReader: (any SocialAccountReading)? = nil
    func localCover(owner: ProfileLocalCoverOwner?, reader: any SocialAccountReading) -> Self {
        var copy = self; copy.localCoverOwner = owner; copy.localCoverReader = reader; return copy
    }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var model: ProfileEditModel
    @StateObject private var currentReviewNotice: ProfileCurrentReviewNoticeOwner
    let nicknameReader: (any ProfileNicknameAvailabilityReading)?
    let currentReviewReader: ProfileCurrentReviewReader?
    let sessionRevision: UInt64
    let categoryReader: (any DiscoveryReading)?
    let avatarDependencies: ProfileAvatarDependencies?
    let caseImageReader: (any RetainedPublicImageReading)?
    let savedMedia: ProfileSavedMediaReaders?
    private let onSaved: (() -> Void)?
    /// MP `gerenziliao?field=introduction|category` (A3-08): opens that editor once after the first load.
    private let initialField: String?
    @State private var openedInitialField = false
    @State private var showReloadConfirmation = false
    @State private var showExitConfirmation = false
    /// A3-11-r7: MP 正在保存资料 → 资料已保存 → back, or an inline error with 重试保存 (gerenziliao js:743-776).
    @State private var savingProfile = false
    @State private var saveFailed = false
    @State private var saveSucceeded = false
    @State private var savedTick = 0
    private var submitPhase: CYSubmitPhase {
        if savingProfile { return .working }
        if saveSucceeded { return .done }
        if saveFailed { return .failed }
        return .idle
    }
    /// A3-09: best-effort name lookup; a failed read leaves the count row alone (no chips, no error line).
    @MainActor private func loadPreferenceNames() async {
        guard let reader = categoryReader, reader.isConfigured else { preferenceNames = [:]; return }
        let identity = reader.discoveryPresentationIdentity
        guard let values = try? await reader.discoveryCategories(type: 1), !Task.isCancelled,
              reader.discoveryPresentationIdentity == identity else { return }
        preferenceNames = Dictionary(values.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
    }
    /// A3-09: names for the route-preference chips (`discoveryCategories(type: 1)`, the picker's own read).
    @State private var preferenceNames: [Int: String] = [:]
    /// Nil when the stored `tagIds` is unreadable. The row paints 未填写, the same as an empty list, never a count of 0.
    private var selectedPreferences: [Int]? {
        model.draft.routePreferenceIDs ?? ProfilePreferenceRemoval.parse(model.coordinator.snapshot?.tagIds ?? "")
    }
    init(coordinator: ProfileEditCoordinator, sessionRevision: UInt64, categoryReader: (any DiscoveryReading)? = nil, avatarDependencies: ProfileAvatarDependencies? = nil, caseImageReader: (any RetainedPublicImageReading)? = nil, currentReviewReader: ProfileCurrentReviewReader? = nil, nicknameReader: (any ProfileNicknameAvailabilityReading)? = nil, savedMedia: ProfileSavedMediaReaders? = nil, onSaved: (() -> Void)? = nil, initialField: String? = nil) {
        self.initialField = initialField
        _model = StateObject(wrappedValue: ProfileEditModel(coordinator: coordinator))
        _currentReviewNotice = StateObject(wrappedValue: ProfileCurrentReviewNoticeOwner())
        self.currentReviewReader = currentReviewReader
        self.nicknameReader = nicknameReader
        self.savedMedia = savedMedia
        self.onSaved = onSaved
        self.sessionRevision = sessionRevision; self.categoryReader = categoryReader; self.avatarDependencies = avatarDependencies; self.caseImageReader = caseImageReader
    }
    /// The first read failed: the state above carries 重新加载, so the form-bottom reload is not repeated.
    private var firstReadFailed: Bool { model.coordinator.snapshot == nil && !model.busy && model.coordinator.messageKey != nil }
    private func reloadTapped() { Task { await model.requestReload() } }
    private var editorForm: some View {
        let hasSnapshot = model.coordinator.snapshot != nil
        return ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if model.coordinator.identity == nil {
                    // mp-states r3: MP gerenziliao.wxml:3 cy-access-gate kind="login" = the global 登录, not a dead end.
                    CYGroupedSectionCard {
                        ContentUnavailableView {
                            Label("profile.edit.signIn", systemImage: "person.crop.circle.badge.exclamationmark")
                        } actions: { CYStateActions {
                            if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                                statePrimary(identifier: "profile.edit.signIn", action: signIn) { Text("mp.common.signIn") }
                            }
                        } }
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if !model.coordinator.isConfigured {
                    CYGroupedSectionCard {
                        ContentUnavailableView("profile.edit.unavailable", systemImage: "network.slash")
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    if !hasSnapshot {
                        // mp-settings r3: MP gerenziliao.wxml:8-13 — first read shows 正在读取个人资料; a failed first read shows
                        // 资料暂时不可用 · 请稍后重新加载 with 重新加载 (the reload button below).
                        if model.busy {
                            CYGroupedSectionCard {
                                CYSkeleton(variant: .formSection, label: "profile.edit.loadingFirst")
                                    .accessibilityIdentifier("profile.edit.loadingFirst")
                            }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else if model.coordinator.messageKey != nil {
                            // mp-states r3: MP gerenziliao.wxml:11-13 cy-state-shell primary 重新加载 sits inside the state.
                            CYGroupedSectionCard {
                                ContentUnavailableView {
                                    Label("profile.edit.loadUnavailable", systemImage: "person.crop.circle.badge.exclamationmark")
                                } description: { Text("profile.edit.loadUnavailableHint") } actions: { CYStateActions {
                                    statePrimary(identifier: "profile.edit.loadRetry", action: reloadTapped) { Text("mp.common.reload") }
                                } }
                                .accessibilityIdentifier("profile.edit.loadUnavailable")
                            }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    if hasSnapshot {
                        loadedProfileSections
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    editorStatusAndReloadSections
                }
            }
            .padding(.vertical, CYDS.Space.x3)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: hasSnapshot)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.busy)
        }
        .cyLiquidCanvas()
    }

    /// vf 12-11: gerenziliao.wxss `.rv-row + .rv-row::before` — a 1rpx --cy-border-line hairline from --cy-space-4 to the edge.
    private var rowDivider: some View {
        Divider()
            .overlay(Color.white.opacity(0.16))
            .padding(.leading, ProfileSettingsMP.space4)
            .accessibilityHidden(true)
    }

    private var trailingPencilBadge: some View {
        ZStack {
            Circle()
                .fill(CYDS.Tone.card)
                .frame(width: 28, height: 28)
                .overlay(Circle().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
            Image(systemName: "pencil")
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
        }
        .accessibilityHidden(true)
    }

    /// gerenziliao.wxml rv-row__cv: the whole row is the tap target and ends in a chevron (owner P-2: no per-row pen circle).
    private var rowChevron: some View {
        ProfileSettingsMPChevron() // .rv-row__cv: chevron-right 32rpx --cy-text-tertiary
    }

    @ViewBuilder private var loadedProfileSections: some View {
        // Mini-program pages/gerenziliao order: centered avatar and name, review line, 更换背景, then three
        // grouped cards (昵称 · 个人介绍 / 手机号 / 探索作品 · 联系二维码 · 路线偏好).
        // gerenziliao.wxml:21-24 `.rv-bg`: the head (avatar, name, review line, 更换背景) sits on the page-top hero image,
        // blurred and fading into the page (pq-member: was drawn on the bare canvas).
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            ProfileAvatarHeroView(model: model, reader: savedMedia?.avatar)
            if let avatarDependencies {
                ProfileAvatarDraftSection(model: model, dependencies: avatarDependencies)
                    .padding(.horizontal, CYDS.Space.pageX)
            }
            ProfileCurrentReviewNotice(model: model, reader: currentReviewReader, owner: currentReviewNotice)
            if let owner = localCoverOwner, let reader = localCoverReader {
                // gerenziliao.wxml:35-37: 更换背景 sits under the name. Other hosts keep their own cover label.
                ProfileLocalCoverSection(owner: owner, reader: reader, editTitle: "profile.edit.changeBackground", showsHeading: false)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) { ProfileEditHeroBackdrop() }

        // gerenziliao.wxml:39-78 (rv-group ×3): [昵称 · 个人介绍] / [手机号] / [探索作品 · 联系二维码 · 路线偏好].
        // Liquid Dark: each MP group is one CYGroupedCard; rows are separated by spacing, not hairlines.
        ProfileEditMPGroup {
            // 1. 昵称
            dividerTextFieldRow(.name, title: Text("profile.edit.name"), value: model.displayedName)
                .disabled(!model.canBeginTextEdit)
            rowDivider
            // 2. 个人介绍 (gerenziliao.wxml:44-50: stacked under its title once filled, 未填写 inline otherwise)
            dividerTextFieldRow(.introduction, title: Text("profile.edit.introduction"), value: model.displayedIntroduction, stacked: true)
                .disabled(!model.canBeginTextEdit)
        }
        .padding(.horizontal, CYDS.Space.pageX)

        ProfileEditMPGroup {
            // 3. 手机号 (gerenziliao.wxml:53-56). Gated: the bound phone stays read-only here (no rebind route).
            phoneRow
        }
        .padding(.horizontal, CYDS.Space.pageX)

        ProfileEditMPGroup {
            // 4. 探索作品
            worksRow
            rowDivider
            // 5. 联系二维码
            contactQRRow
            rowDivider
            // 6. 路线偏好
            routePreferencesRow
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var phoneRow: some View {
        // gerenziliao.wxml:54 `手机号 · 尾号 / 未绑定` on one line. No trailing edit icon: rebinding stays gated.
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
            Text("profile.phone.title")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x3)
            Group {
                if let mask = model.contractPhoneMask, !mask.isEmpty {
                    Text(verbatim: mask).monospacedDigit()
                } else if let phone = model.coordinator.phoneDisplay {
                    switch phone {
                    case .masked(let value):
                        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                        Text(verbatim: trimmed.isEmpty ? "—" : value).monospacedDigit()
                            .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: trimmed.isEmpty ? nil : value))
                    case .unbound:
                        Text("profile.phone.unbound")
                    case .unavailable:
                        Text("profile.phone.unavailable")
                    }
                } else {
                    Text("profile.phone.unbound")
                }
            }
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text2)
            .multilineTextAlignment(.trailing)
        }
        .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(104), alignment: .leading)
        // vf 12-11: .rv-row padding 0 --cy-space-3 0 --cy-space-4, min-height 104rpx.
        .padding(.leading, ProfileSettingsMP.space4)
        .padding(.trailing, ProfileSettingsMP.space3)
        .privacySensitive()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile.phone.value")
    }

    /// gerenziliao.wxml:59-64 rv-row: `探索作品 · up to 3 thumbnails (or 未填写) · ›`; the whole row opens the 探索作品 editor
    /// (MP openPop2). 作品描述 is the native-only portfolio text; it stays as a second line in the same group.
    private var worksRow: some View {
        let description = (model.draft.caseIntroduction ?? model.coordinator.snapshot?.caseIntroduction ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let savedCount = ProfileCasePortfolio(casePics: model.coordinator.snapshot?.casePics ?? "").imageCount
        let addedPreviews: [UIImage] = model.draft.addedCasePictures.compactMap { added in
            model.mediaPreviews[added.id].flatMap { UIImage(data: $0.jpeg) }
        }
        let keptSaved = model.draft.removesCasePictures ? 0 : (model.draft.casePictureSubset?.retainedCount ?? savedCount)
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Button { model.beginTextEdit(.casePictures) } label: {
                HStack(alignment: .center, spacing: CYDS.Space.x3) {
                    Text("profile.case.title")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: CYDS.Space.x3)
                    if model.draft.removesCasePictures {
                        Text("profile.caseRemoval.staged")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                            .multilineTextAlignment(.trailing)
                    } else if let subset = model.draft.casePictureSubset {
                        LabeledContent("profile.caseSubset.remaining", value: String(subset.retainedCount))
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("profile.caseSubset.stagedCount")
                    } else if keptSaved + addedPreviews.count > 0 {
                        HStack(spacing: CYDS.Space.x1) {
                            ProfileRowSavedThumbnails(model: model, kind: .caseImage, reader: savedMedia?.work,
                                                      limit: ProfileRowSavedThumbnails.rowLimit)
                            ForEach(Array(addedPreviews.prefix(max(0, ProfileRowSavedThumbnails.rowLimit - keptSaved)).enumerated()), id: \.offset) { _, image in
                                ProfileRowThumbnail(image: image)
                            }
                        }
                    } else {
                        Text("profile.fieldEdit.empty")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                    rowChevron
                }
                .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(104), alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!model.canBeginTextEdit)
            .accessibilityLabel(Text("pqMember.profile.editWorks"))
            .accessibilityIdentifier("profile.caseRemoval.open")

            Button { model.beginTextEdit(.caseIntroduction) } label: {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
                    Text("profile.case.description")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                    Spacer(minLength: CYDS.Space.x3)
                    if description.isEmpty {
                        Text("profile.fieldEdit.empty")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text3)
                    } else {
                        Text(verbatim: description)
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    rowChevron
                }
                .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(104), alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!model.canBeginTextEdit)
            .accessibilityIdentifier("profile.fieldEdit.open.caseIntroduction")
            if let avatarDependencies {
                ProfileMediaUploadRows(model: model, dependencies: avatarDependencies, kind: .casePicture)
            }
        }
        // vf 12-11: .rv-row padding 0 --cy-space-3 0 --cy-space-4, min-height 104rpx.
        .padding(.leading, ProfileSettingsMP.space4)
        .padding(.trailing, ProfileSettingsMP.space3)
    }

    /// gerenziliao.wxml:65-70 rv-row: `联系二维码 · QR thumbnail (or 未填写) · ›` on one line.
    private var contactQRRow: some View {
        let hasSavedQR = !(model.coordinator.snapshot?.wechat.isEmpty ?? true)
        let stagedPreviewImage: UIImage? = model.draft.contactQRReplacement.flatMap { replacement in
            model.mediaPreviews[replacement.id].flatMap { UIImage(data: $0.jpeg) }
        }
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Button { model.beginTextEdit(.contactQR) } label: {
                HStack(alignment: .center, spacing: CYDS.Space.x3) {
                    Text("profile.contactQR.title")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: CYDS.Space.x3)
                    if let stagedPreviewImage {
                        ProfileRowThumbnail(image: stagedPreviewImage)
                            .accessibilityLabel(Text("profile.contactQR.replaced"))
                    } else if model.draft.contactQRReplacement != nil {
                        Text("profile.contactQR.replaced")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                    } else if model.draft.removesContactQR {
                        Text("profile.contactQR.staged")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                    } else if hasSavedQR {
                        // The saved QR image when the exact saved-media read is approved; the qrcode glyph otherwise.
                        ZStack {
                            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                                .fill(CYDS.Tone.raised)
                                .frame(width: ProfileRowThumbnail.side, height: ProfileRowThumbnail.side)
                            Image(systemName: "qrcode")
                                .cyText(.meta, weight: .medium)
                                .foregroundStyle(CYDS.Tone.text2)
                            ProfileRowSavedThumbnails(model: model, kind: .contactQR, reader: savedMedia?.contactQR, limit: 1)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("profile.contactQR.available"))
                    } else {
                        Text("profile.fieldEdit.empty")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                    rowChevron
                }
                .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(104), alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!model.canBeginTextEdit)
            .accessibilityIdentifier("profile.contactQR.open")

            if let avatarDependencies {
                ProfileMediaUploadRows(model: model, dependencies: avatarDependencies, kind: .contactQR)
            }
        }
        // vf 12-11: .rv-row padding 0 --cy-space-3 0 --cy-space-4, min-height 104rpx.
        .padding(.leading, ProfileSettingsMP.space4)
        .padding(.trailing, ProfileSettingsMP.space3)
    }

    private var routePreferencesRow: some View {
        let named = (selectedPreferences ?? []).compactMap { preferenceNames[$0] }
        let selectedCount = selectedPreferences?.count ?? 0
        return HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Button { model.beginPreferencePicker(reader: categoryReader) } label: {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("context.preferences.title")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                    if !named.isEmpty {
                        // gerenziliao.wxml:73 rv-chips: one small grey capsule per selected category name.
                        // vf 12-11: .rv-chip — 4rpx × --cy-space-2 padding, pill, --cy-bg-subtle, --cy-font-caption secondary;
                        // --cy-space-1-5 between chips.
                        TemplateChipFlow(spacing: ProfileSettingsMP.rpx(12)) {
                            ForEach(Array(named.enumerated()), id: \.offset) { _, name in
                                Text(verbatim: name)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .padding(.horizontal, ProfileSettingsMP.space2)
                                    .padding(.vertical, ProfileSettingsMP.rpx(4))
                                    .background(Capsule().fill(Color.white.opacity(0.04)))
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: named.joined(separator: ", ")))
                        .accessibilityIdentifier("profile.edit.preferenceChips")
                    } else if selectedCount > 0 {
                        Text(verbatim: "\(selectedCount)")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: String(selectedCount)))
                    } else {
                        Text("profile.fieldEdit.empty")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(104), alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!model.canBeginTextEdit)
            .accessibilityIdentifier("profile.edit.preferences")

            Button { model.beginTextEdit(.preferences) } label: {
                trailingPencilBadge
                    .frame(width: CYDS.Size.touch, height: CYDS.Size.touch, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!model.canBeginTextEdit)
            .accessibilityLabel(Text("profile.preferenceRemoval.open"))
            .accessibilityIdentifier("profile.preferenceRemoval.open")
        }
        // vf 12-11: .rv-row padding 0 --cy-space-3 0 --cy-space-4, min-height 104rpx.
        .padding(.leading, ProfileSettingsMP.space4)
        .padding(.trailing, ProfileSettingsMP.space3)
    }

    @ViewBuilder private var editorStatusAndReloadSections: some View {
        let hasStatus = model.coordinator.messageKey != nil || savingProfile || model.coordinator.remoteMessage != nil || (saveFailed && !savingProfile)
        if hasStatus {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if let key = model.coordinator.messageKey {
                    Text(LocalizedStringKey(key))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("profile.edit.status")
                }
                if savingProfile {
                    Label { Text("profile.edit.saving") } icon: { ProgressView() }
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("profile.edit.saving")
                }
                if savingProfile || saveSucceeded {
                    // gerenziliao.wxml:81-82: the save progress keeps this line under 正在保存资料 and 资料已保存.
                    Text("profile.edit.stayOnPage")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("profile.edit.stayOnPage")
                }
                if let remote = model.coordinator.remoteMessage {
                    Text(verbatim: remote).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                if saveFailed, !savingProfile {
                    Label { Text("profile.edit.saveFailed") } icon: { Image(systemName: "exclamationmark.triangle").accessibilityHidden(true) }
                        .cyText(.meta)
                        .foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("profile.edit.saveFailed")
                    Button { Task { await saveProfile() } } label: {
                        Text("profile.edit.retrySave").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(model.busy || model.textEdit != nil)
                    .accessibilityIdentifier("profile.edit.retrySave")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
        }
        if !firstReadFailed {
            Button(action: reloadTapped) {
                Text(LocalizedStringKey(model.coordinator.isLocked ? "profile.edit.check" : "profile.edit.reload"))
            }
            .buttonStyle(.cy(.text, fullWidth: false))
            .disabled(model.busy || model.textEdit != nil)
            .accessibilityIdentifier("profile.edit.reload")
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, CYDS.Space.pageX)
        }
        if model.busy, model.coordinator.snapshot != nil {
            // gerenziliao.wxml:16 / js getUserData: a refresh of an already loaded profile paints this line and keeps the form.
            CYLoadingState("profile.edit.confirming", messageIdentifier: "profile.edit.busy")
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CYDS.Space.pageX)
        }
    }

    /// The page's one white primary (§5) for the exclusive states: sign in (signed out), reload (first read failed)
    /// and the 保存中… bar (a loaded profile saving). They never render together.
    private func statePrimary<L: View>(identifier: String, fullWidth: Bool = true, action: @escaping () -> Void,
                                           @ViewBuilder label: () -> L) -> some View {
        Button(action: action, label: label)
            .buttonStyle(.cy(.primary, fullWidth: fullWidth))
            .accessibilityIdentifier(identifier)
    }

    private var editorNavigation: some View {
        editorForm
        .cyPushedChrome(domain: .player)
        .cyFloatingPrimary {
            if model.coordinator.identity != nil, model.coordinator.isConfigured, model.coordinator.snapshot != nil {
                // gerenziliao.wxml:94-95: the bar reads 保存, and 保存中… while saveInfo is in flight.
                if savingProfile {
                    statePrimary(identifier: "profile.edit.review", fullWidth: true, action: {}) {
                        HStack(spacing: CYDS.Space.x2) {
                            ProgressView()
                            Text("profile.edit.savingButton")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .disabled(true)
                } else {
                    CYSubmitButton("profile.edit.review", doneTitle: "profile.edit.saved", phase: submitPhase, kind: .primary, fullWidth: true) {
                        Task { await saveProfile() }
                    }
                    .disabled(model.busy || model.coordinator.isLocked || !model.draft.isValid
                              || model.textEdit != nil || !(model.coordinator.snapshot.map { model.draft.hasChanges(comparedTo: $0) } ?? false))
                    .accessibilityIdentifier("profile.edit.review")
                    .sensoryFeedback(.selection, trigger: model.confirmation?.id)
                }
            }
        }
        .background(ProfileAvatarOwnerAnchor(model: model).frame(width: 0, height: 0))
        .sensoryFeedback(.success, trigger: savedTick)
        // A3-03: pushed page → inline title. A3-02 (T&C §3): the system back and its swipe while nothing is unsaved;
        // only while the draft is dirty does the same-looking guarded back ask first.
        .cyPageTitle("profile.edit.title")
        .interactiveDismissDisabled(model.blocksInteractiveExit)
        .cyGuardedBack(when: model.blocksInteractiveExit) {
            guard model.canRequestExit else { return }
            if model.requestExit() { dismiss() }
        }
        .memberConfirmAlert(isPresented: $showExitConfirmation) {
            if let value = model.exitConfirmation {
                MemberProfileDiscardConfirmSheet(kind: .exitDiscard, onCancel: { model.cancelExit() }) {
                    showExitConfirmation = false
                    if model.confirmExit(value) { dismiss() }
                }
            }
        }
        .onChange(of: model.exitConfirmation?.id) { _, id in showExitConfirmation = id != nil }
        .onChange(of: showExitConfirmation) { _, showing in if !showing { model.cancelExit() } }
        .onChange(of: model.preferencePicker?.id) { _, _ in model.cancelExit() }
        .memberConfirmAlert(isPresented: $showReloadConfirmation) {
            if let value = model.reloadConfirmation {
                MemberProfileDiscardConfirmSheet(kind: .reloadDiscard, onCancel: { model.cancelReload() }) {
                    showReloadConfirmation = false
                    _ = model.confirmReload(value)
                }
            }
        }
        .onChange(of: model.reloadConfirmation?.id) { _, id in showReloadConfirmation = id != nil }
        .onChange(of: showReloadConfirmation) { _, showing in if !showing { model.cancelReload() } }
        .onChange(of: model.confirmation?.id) { _, _ in model.retireReload() }
        .onChange(of: sessionRevision) { _, _ in model.retireSavedReturn(); model.retireReload() }
        .onChange(of: sessionRevision) { _, _ in
            if let value = model.textEdit { model.cancelTextEdit(value) }
        }
    }
    var body: some View {
        editorNavigation
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.retireReload(); model.suspendForBackground() } else { model.activateAvatar() }
        }
        .modifier(ProfileCurrentReviewNoticeLifecycle(model: model, reader: currentReviewReader, owner: currentReviewNotice))
        .task(id: sessionRevision) { model.retirePreferencePicker(); await model.resetAndLoad(); openInitialFieldOnce() }
        .task(id: categoryReader?.discoveryPresentationIdentity) { await loadPreferenceNames() }
        .background {
            if let edit = model.textEdit {
                ProfileTextEditPresentationOwner(model: model, edit: edit, caseImageReader: caseImageReader, nicknameReader: nicknameReader, savedMedia: savedMedia)
                    .id(edit.id)
            }
        }
        .background {
            if let edit = model.preferencePicker {
                ProfilePreferencePickerPresentationOwner(model: model, edit: edit)
                    .id(edit.id)
            }
        }
        .onChange(of: categoryReader.map { ObjectIdentifier($0) }) { _, _ in model.retirePreferencePicker() }
        .onChange(of: categoryReader?.discoveryPresentationIdentity) { _, _ in model.retirePreferencePicker() }
        .onChange(of: categoryReader?.isConfigured) { _, _ in model.retirePreferencePicker() }
        .onDisappear(perform: handleEditorDisappear)
    }
    // A3-06 (r9): MP pages/gerenziliao/gerenziliao.wxml:94 `saveInfo` saves on tap, with no review modal.
    // 保存 prepares (fresh read + conflict fence, unchanged) and commits the prepared payload straight away.
    private func saveProfile() async {
        saveFailed = false
        saveSucceeded = false
        await model.prepare()
        guard let value = model.confirmation else { return }
        await commitSave(value)
    }
    private func commitSave(_ value: ProfileEditConfirmation) async {
        savingProfile = true; saveFailed = false; saveSucceeded = false
        let receipt = await model.save(value)
        savingProfile = false
        guard let receipt, model.consumeSavedReturn(receipt) else {
            let key = model.coordinator.messageKey
            if key != "profile.edit.saved", key != "profile.edit.nicknameTaken", key != "profile.edit.nicknameInvalid" { saveFailed = true }
            return
        }
        // The page's status line reads 资料已保存 for a beat before going back (MP toast then navigateBack).
        saveSucceeded = true
        savedTick += 1
        try? await Task.sleep(for: .milliseconds(900))
        if let onSaved { onSaved() } else { dismiss() }
    }
    /// gerenziliao.wxml rv-row: `字段名 · 当前值 · ›`, the whole row tappable. 个人介绍 (`stacked`) puts a filled
    /// introduction under its title line; an empty field reads 未填写 inline like the other rows.
    private func dividerTextFieldRow(_ field: ProfileTextField, title: Text, value: String, stacked: Bool = false) -> some View {
        Button { model.beginTextEdit(field) } label: {
            Group {
                if stacked, !value.isEmpty {
                    // .rv-row--stack: --cy-space-1 between the title line and the intro, --cy-space-3 above and below;
                    // .rv-row__intro --cy-font-label secondary, three lines at most.
                    VStack(alignment: .leading, spacing: ProfileSettingsMP.space1) {
                        HStack(alignment: .center, spacing: ProfileSettingsMP.space2) {
                            title
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: ProfileSettingsMP.space2)
                            rowChevron
                        }
                        Text(verbatim: value)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(3)
                    }
                    .padding(.vertical, ProfileSettingsMP.space3)
                    .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(104), alignment: .leading)
                } else {
                    // .rv-row: --cy-space-2 gap; key --cy-font-body title colour, value --cy-font-body secondary
                    // (未填写 tertiary), right-aligned.
                    HStack(alignment: .center, spacing: ProfileSettingsMP.space2) {
                        title
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: ProfileSettingsMP.space2)
                        if value.isEmpty {
                            Text("profile.fieldEdit.empty")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text3)
                        } else {
                            Text(verbatim: value)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text2)
                                .multilineTextAlignment(.trailing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        rowChevron
                    }
                    .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(104), alignment: .leading)
                }
            }
            // vf 12-11: .rv-row padding 0 --cy-space-3 0 --cy-space-4, min-height 104rpx.
            .padding(.leading, ProfileSettingsMP.space4)
            .padding(.trailing, ProfileSettingsMP.space3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.fieldEdit.open.\(field.rawValue)")
    }

    private func openInitialFieldOnce() {
        guard !openedInitialField, let initialField, model.coordinator.snapshot != nil else { return }
        openedInitialField = true
        switch initialField {
        case "introduction": model.beginTextEdit(.introduction)
        case "category": model.beginPreferencePicker(reader: categoryReader)
        default: break
        }
    }

    private func handleEditorDisappear() {
        if model.preferencePicker == nil, model.textEdit == nil, model.confirmation == nil, !model.avatarPresentationActive { model.retireAvatar() }
        model.retireReload()
        if let value = model.confirmation { model.coordinator.cancel(value) }
    }

}

/// The stable form mounts a separate presenter only after an exact editor exists.
/// Every callback keeps that UUID even if another editor is opened before dismissal completes.
@MainActor private struct ProfileTextEditPresentationOwner: View {
    @ObservedObject var model: ProfileEditModel
    let edit: ProfileTextFieldEdit
    let caseImageReader: (any RetainedPublicImageReading)?
    let nicknameReader: (any ProfileNicknameAvailabilityReading)?
    let savedMedia: ProfileSavedMediaReaders?
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .cySheet(item: model.textEditPresentation(for: edit), onDismiss: { model.cancelTextEdit(edit) }) { value in Group {
            NavigationStack {
                if value.field == .contactQR {
                    ProfileContactQREditor(edit: value, reader: caseImageReader,
                        savedPreview: { AnyView(ProfileCurrentMediaPreview(model: model, edit: value, kind: .contactQR, reader: savedMedia?.contactQR)) },
                        cancel: { model.cancelTextEdit(value) },
                        confirm: { _ = model.confirmContactQR(value, remove: $0) })
                        .id(value.id)
                } else if value.field == .casePictures {
                    ProfileCasePictureRemovalEditor(edit: value, reader: caseImageReader,
                        savedPreview: { AnyView(ProfileCurrentMediaPreview(model: model, edit: value, kind: .caseImage, reader: savedMedia?.work)) },
                        cancel: { model.cancelTextEdit(value) },
                        confirm: { _ = model.confirmCasePictureRemoval(value, remove: $0) },
                        confirmSubset: { _ = model.confirmCasePictureSubset(value, retainedIndices: $0) })
                        .id(value.id)
                } else if value.field == .preferences {
                    ProfilePreferenceRemovalEditor(edit: value,
                        cancel: { model.cancelTextEdit(value) },
                        confirm: { _ = model.confirmPreferenceRemoval(value, selectedIDs: $0) })
                        .id(value.id)
                } else {
                    ProfileTextFieldEditor(edit: value, caseImageReader: caseImageReader, nicknameReader: value.field == .name ? nicknameReader : nil,
                        cancel: { model.cancelTextEdit(value) },
                        confirm: { _ = model.confirmTextEdit(value, text: $0) })
                        .id(value.id)
                }
            }.interactiveDismissDisabled(false)
        }
        .cySheet(detents: [.large])
        }
    }
}

/// The stable form mounts this presenter only after a concrete picker UUID exists.
@MainActor private struct ProfilePreferencePickerPresentationOwner: View {
    @ObservedObject var model: ProfileEditModel
    let edit: ProfilePreferencePickerEdit
    private var categoryReader: (any DiscoveryReading)? { edit.reader }
    private var selectedPreferences: [Int] { edit.selected }
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .cySheet(item: model.preferencePickerPresentation(for: edit),
                   onDismiss: { model.cancelPreferencePicker(edit) }) { offered in Group {
                NavigationStack {
                    ProfileRoutePreferencePicker(reader: categoryReader, selected: selectedPreferences,
                        currentIdentity: { model.preferencePickerIdentity(offered) }) {
                            _ = model.confirmPreferencePicker(offered, selectedIDs: $0)
                        }
                }
            }
            .cySheet(detents: [.large])
            }
    }
}

/// vf 12-11: gerenziliao.wxss `.rv-group` — --cy-bg-card (hex 0A0A0B), --cy-radius-lg corners, no inner padding; the rows
/// draw their own .rv-row padding and the 1rpx hairline between them.
private struct ProfileEditMPGroup<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.sRGB, red: 0x0A / 255.0, green: 0x0A / 255.0, blue: 0x0B / 255.0, opacity: 1))
            .clipShape(RoundedRectangle(cornerRadius: ProfileSettingsMP.radiusLG, style: .continuous))
    }
}

/// gerenziliao.wxml:21-24 `.rv-bg` + wxss:134-137: page-top hero image, blurred, darkened and fading into the page.
/// The live default is `/pages/gerenziliao/images/mer1.jpg` (js:78); a personal hero is the 更换背景 local cover. Decorative.
@MainActor private struct ProfileEditHeroBackdrop: View {
    var body: some View {
        let photo = MPAsset.BannerCover.pagesGerenziliaoImagesMer1.resizable().scaledToFill().scaleEffect(1.06)
        // vf 12-11: .rv-bg 640rpx tall; .rv-bg__img blur(40rpx) over the whole image, scale 1.06.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: ProfileSettingsMP.rpx(640))
            .overlay { photo.blur(radius: ProfileSettingsMP.rpx(40)) }
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: CYDS.Tone.bg.opacity(0.35), location: 0),
                        .init(color: CYDS.Tone.bg.opacity(0.45), location: 0.55),
                        .init(color: CYDS.Tone.bg, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// gerenziliao.wxss:173 `.rv-thumb`: a 64 rpx (32 pt) rounded square.
private struct ProfileRowThumbnail: View {
    static let side: CGFloat = 32
    let image: UIImage
    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: Self.side, height: Self.side)
            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner * 0.5, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// gerenziliao.wxml:61 / 67 rv-thumbs: up to `limit` SAVED images at the row's trailing edge, read through the same exact
/// saved-media reader the editors use (approved lease, current self snapshot). An unconfigured or failed read draws nothing.
@MainActor private struct ProfileRowSavedThumbnails: View {
    static let rowLimit = 3
    @ObservedObject var model: ProfileEditModel
    let kind: ProfileCurrentMediaKind
    let reader: ProfileCurrentMediaReader?
    let limit: Int
    @Environment(\.scenePhase) private var scenePhase
    @State private var visibility = ProfileSavedMediaVisibility()
    @State private var images: [Int: UIImage] = [:]
    @State private var loadedKeys: [ProfileCurrentMediaReadKey?] = []

    private var keys: [ProfileCurrentMediaReadKey?] {
        guard visibility.active, scenePhase == .active, let reader, let snapshot = model.savedAvatarReadSnapshot else { return [] }
        let count = min(ProfileCurrentMediaReader.sources(snapshot: snapshot, kind: kind).count, limit)
        guard count > 0 else { return [] }
        return (0..<count).map { index in
            reader.key(snapshot: snapshot, kind: kind, originalIndex: index,
                       identity: model.coordinator.identity, viewerRevision: model.coordinator.viewerRevision)
        }
    }

    private struct Load: Hashable {
        let keys: [ProfileCurrentMediaReadKey?]
        let lifetime: UUID
    }

    var body: some View {
        let current = keys
        let shown: [Int: UIImage] = loadedKeys == current ? images : [:]
        let load = Load(keys: current, lifetime: visibility.lifetime)
        HStack(spacing: CYDS.Space.x1) {
            Color.clear.frame(width: 0, height: ProfileRowThumbnail.side)
            ForEach(shown.keys.sorted(), id: \.self) { index in
                if let image = shown[index] {
                    ProfileRowThumbnail(image: image)
                }
            }
        }
        .privacySensitive()
        .accessibilityHidden(true)
        .task(id: load) {
            images = [:]; loadedKeys = []
            let lifetime = load.lifetime, wanted = load.keys
            guard !Task.isCancelled, visibility.matches(lifetime), !wanted.isEmpty,
                  let reader, let snapshot = model.savedAvatarReadSnapshot else { return }
            var next: [Int: UIImage] = [:]
            for (index, key) in wanted.enumerated() {
                guard let key else { continue }
                do {
                    let bytes = try await reader.image(snapshot: snapshot, key: key,
                        currentSnapshot: { visibility.matches(lifetime) && self.keys == wanted ? model.savedAvatarReadSnapshot : nil })
                    try Task.checkCancellation()
                    let clean = try RetainedImageSanitizer.sanitize(bytes)
                    guard !Task.isCancelled, visibility.matches(lifetime), self.keys == wanted else { return }
                    guard let decoded = UIImage(data: clean.jpeg) else { continue }
                    next[index] = decoded
                    images = next; loadedKeys = wanted
                } catch {
                    if Task.isCancelled { return }
                    // A thumbnail that cannot be read is left out; the row still opens the editor.
                }
            }
        }
        .onAppear { visibility.appear(active: scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in
            visibility.scene(active: phase == .active); images = [:]; loadedKeys = []
        }
        .onDisappear { visibility.disappear(); images = [:]; loadedKeys = [] }
    }
}

/// Clean centered 104 pt avatar hero matching mini-program pages/gerenziliao (no cover banner or helper clutter).
@MainActor private struct ProfileAvatarHeroView: View {
    @ObservedObject var model: ProfileEditModel
    let reader: ProfileCurrentAvatarReader?
    @State private var visibility = ProfileSavedMediaVisibility()
    @State private var image: UIImage?
    @State private var loadedKey: ProfileCurrentAvatarReadKey?
    @Environment(\.scenePhase) private var scenePhase

    private var key: ProfileCurrentAvatarReadKey? {
        guard visibility.active, scenePhase == .active, let snapshot = model.savedAvatarReadSnapshot else { return nil }
        return reader?.key(snapshot: snapshot, identity: model.coordinator.identity,
                           viewerRevision: model.coordinator.viewerRevision)
    }

    private struct Load: Hashable {
        let key: ProfileCurrentAvatarReadKey?
        let lifetime: UUID
    }

    private var stagedPreview: UIImage? {
        model.avatarPreview.flatMap { UIImage(data: $0.jpeg) }
    }

    /// vf 12-11: gerenziliao.wxss `.rv-ava-edit__dot` — a 56rpx solid --cy-btn-solid-bg (hex F8F8F8) dot with the dark pen
    /// (--cy-btn-solid-fg), 4rpx --cy-bg-page border, pulled 44rpx up over the avatar's bottom edge.
    private var editBadge: some View {
        ZStack {
            Circle()
                .fill(CYDS.Tone.text)
                .frame(width: ProfileSettingsMP.rpx(56), height: ProfileSettingsMP.rpx(56))
                .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: ProfileSettingsMP.rpx(4)))
            Image(systemName: "pencil")
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.bg)
        }
        .accessibilityHidden(true)
    }

    var body: some View {
        let load = Load(key: key, lifetime: visibility.lifetime)
        let shownName = model.displayedName.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(spacing: CYDS.Space.x3) {
            Group {
                if let stagedPreview {
                    Image(uiImage: stagedPreview)
                        .resizable()
                        .scaledToFill()
                } else if let key, loadedKey == key, let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    MPAsset.AvatarDefault.dProfile
                        .resizable()
                        .scaledToFill()
                }
            }
            // gerenziliao.wxml:25-30: a 208 rpx (104 pt) avatar with its edit pen centred right under it.
            .frame(width: ProfileSettingsMP.rpx(208), height: ProfileSettingsMP.rpx(208))
            .clipShape(Circle())
            .overlay(alignment: .bottom) { editBadge.offset(y: ProfileSettingsMP.rpx(56) / 2) }
            .padding(.bottom, ProfileSettingsMP.rpx(56) / 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("profile.currentAvatar.saved", tableName: "ProfileCurrentMediaUI"))
            .accessibilityIdentifier("profile.avatar.current")
            // gerenziliao.wxml:31 `userInfo.name || '城瘾玩家'`.
            Group {
                if shownName.isEmpty {
                    Text("member.card.defaultName", tableName: "MemberProfile")
                } else {
                    Text(verbatim: shownName)
                }
            }
            // .rv-name: --cy-font-title 700, --cy-space-3 under the avatar.
            .cyText(.sectionTitle, weight: .bold)
            .foregroundStyle(CYDS.Tone.text)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier("profile.avatar.current.name")
        }
        .frame(maxWidth: .infinity)
        // .rv-head padding-top --cy-space-4.
        .padding(.top, ProfileSettingsMP.space4)
        .privacySensitive()
        .task(id: load) {
            guard !Task.isCancelled, visibility.matches(load.lifetime), self.key == load.key else { return }
            image = nil; loadedKey = nil
            let lifetime = load.lifetime
            guard visibility.matches(lifetime), let key, let reader, let snapshot = model.savedAvatarReadSnapshot else { return }
            do {
                let bytes = try await reader.image(snapshot: snapshot, key: key,
                    currentSnapshot: { visibility.matches(lifetime) && self.key == key ? model.savedAvatarReadSnapshot : nil })
                try Task.checkCancellation()
                let clean = try RetainedImageSanitizer.sanitize(bytes)
                guard !Task.isCancelled, visibility.matches(lifetime), self.key == key else { return }
                guard let decoded = UIImage(data: clean.jpeg) else { throw RetainedImageFailure.invalid }
                image = decoded; loadedKey = key
            } catch {
                // Keep default avatar cleanly on load failure.
            }
        }
        .onAppear { visibility.appear(active: scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in
            visibility.scene(active: phase == .active); image = nil; loadedKey = nil
        }
        .onChange(of: key) { _, _ in image = nil; loadedKey = nil }
        .onDisappear { visibility.disappear(); image = nil; loadedKey = nil }
    }
}
