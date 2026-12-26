import Foundation

/// Owner/draft validity remains dynamic through the checked transport's final forward.
@MainActor public final class ProfileAvatarSaveValidity: Equatable {
    private let current: () -> Bool
    public init(current: @escaping () -> Bool) { self.current = current }
    public var isCurrent: Bool { current() }
    nonisolated public static func == (lhs: ProfileAvatarSaveValidity, rhs: ProfileAvatarSaveValidity) -> Bool { lhs === rhs }
}

public struct ProfileEditConfirmation: Identifiable, Equatable {
    public let id: UUID
    public let payload: ProfileEditPayload
    fileprivate let snapshot: ProfileEditSnapshot
    fileprivate let session: ProfileEditSession
    fileprivate let avatarValidity: ProfileAvatarSaveValidity?
    public var reviewSummary: ProfileEditReviewSummary { .init(snapshot: snapshot, payload: payload) }
}
/// Retain in AppSession, not the navigation destination. A write without an answer stays locked through
/// navigation and same-account reauthentication until a read of the profile settles it. A read never repeats a POST.
@MainActor
public final class ProfileEditCoordinator {
    private let service: (any ProfileEditServing)?
    private let currentSession: () -> ProfileEditSession?
    private let onUnauthorized: (ProfileEditSession) -> Void
    private let onSaved: () -> Void
    private var session: ProfileEditSession?
    private var generation = 0
    private var savedReturn: ProfileSavedReturn?
    private struct PendingWrite {
        let payload: ProfileEditPayload
        /// The server answered 200, or its profile shows the save after the request had ended.
        var acknowledged: Bool = false
        /// The request itself has ended, with or without an answer. No read settles it before that.
        var ended: Bool = false
    }
    private var pending: [Int: PendingWrite] = [:]
    public private(set) var snapshot: ProfileEditSnapshot?
    /// Display-only snapshot, never a write receipt or an avatar moderation join.
    public var currentAvatarReadSnapshot: ProfileEditSnapshot? {
        guard let session, let current = currentSession(), current == session,
              current.token.utf8.elementsEqual(session.token.utf8),
              let snapshot, snapshot.id == session.identity.accountID else { return nil }
        return snapshot
    }
    public private(set) var confirmation: ProfileEditConfirmation?
    public private(set) var isBusy = false
    public private(set) var messageKey: String?
    public private(set) var remoteMessage: String?
    /// Hide private metadata immediately when the live context changes, even before
    /// the page's asynchronous reload calls synchronizeSession().
    public var phoneDisplay: ProfileBoundPhoneDisplay? {
        guard let session, currentSession() == session,
              let snapshot, snapshot.id == session.identity.accountID else { return nil }
        return snapshot.phoneDisplay
    }
    public var identity: ProfileReadIdentity? { currentSession()?.identity }
    public var viewerRevision: UInt64? { currentSession()?.viewerRevision }
    public var isConfigured: Bool { service != nil }
    public var avatarSavingAvailable: Bool { (service as? any ProfileAvatarEditServing)?.avatarSavingAvailable == true }
    public func avatarScope(source: ProfileAvatarUploadClient, editorID: UUID, lifetimeID: UUID) -> ProfileAvatarScope? {
        guard avatarSavingAvailable, !isBusy, !isLocked, let session = currentSession(), snapshot?.id == session.identity.accountID else { return nil }
        return source.scope(session: session, editorID: editorID, lifetimeID: lifetimeID)
    }
    public var isLocked: Bool { currentSession().map { pending[$0.identity.accountID] != nil } ?? false }
    public init(service: (any ProfileEditServing)?, currentSession: @escaping () -> ProfileEditSession?,
                onUnauthorized: @escaping (ProfileEditSession) -> Void = { _ in }, onSaved: @escaping () -> Void = {}) {
        self.service = service; self.currentSession = currentSession; self.onUnauthorized = onUnauthorized; self.onSaved = onSaved
    }
    public func synchronizeSession() {
        guard currentSession() != session else { return }
        savedReturn = nil
        generation += 1; session = currentSession(); snapshot = nil; confirmation = nil
        isBusy = false; messageKey = nil; remoteMessage = nil
    }
    public func leaveScreen() { confirmation = nil; savedReturn = nil }
    /// Consume synchronously in the same editor action; another read, review or
    /// session retires the receipt without turning it into permission to write.
    public func consumeSavedReturn(_ value: ProfileSavedReturn) -> Bool {
        guard savedReturn == value else { return false }
        savedReturn = nil
        guard !Task.isCancelled, !isBusy, !isLocked, generation == value.generation,
              session == value.session, let current = currentSession(), current == value.session,
              current.token.utf8.elementsEqual(value.session.token.utf8),
              let snapshot, snapshot == value.snapshot,
              ProfileAvatarExact.snapshot(snapshot) == ProfileAvatarExact.snapshot(value.snapshot) else { return false }
        return true
    }
    private func active(_ expected: ProfileEditSession, _ request: Int) -> Bool {
        generation == request && currentSession() == expected && !Task.isCancelled
    }
    private func read(_ expected: ProfileEditSession) async throws -> ProfileEditSnapshot {
        guard let service else { throw APIError.notConfigured }
        guard currentSession() == expected else { throw CancellationError() }
        do {
            let result: ProfileEditSnapshot
            if let concrete = service as? ProfileEditService {
                result = try await concrete.read(token: expected.token, memberID: expected.identity.accountID)
            } else {
                result = try await service.read(token: expected.token)
            }
            guard currentSession() == expected, !Task.isCancelled else { throw CancellationError() }
            guard result.id == expected.identity.accountID else { throw APIError.malformedResponse }
            return result
        } catch {
            guard currentSession() == expected, !Task.isCancelled else { throw CancellationError() }
            if let failure = error as? ProfileReadFailure, failure.isUnauthorized { onUnauthorized(expected) }
            throw error
        }
    }
    /// True only when this invocation publishes a fresh, same-session snapshot.
    /// A retained snapshot after an error must never be mistaken for a successful reload.
    @discardableResult public func load() async -> Bool { await load(resendsPhotos: false) }
    /// It also settles a save without an answer. `resendsPhotos`: the caller keeps the staged photos and photo removals
    /// and offers them again. Without it such a save that is not on the server stays locked, so none is lost silently.
    @discardableResult public func load(resendsPhotos: Bool) async -> Bool {
        savedReturn = nil
        synchronizeSession()
        guard !isBusy, let expected = session else { return false }
        generation += 1; let request = generation
        isBusy = true; confirmation = nil; messageKey = nil; remoteMessage = nil
        defer { if generation == request { isBusy = false } }
        do {
            let value = try await read(expected)
            guard active(expected, request) else { return false }
            snapshot = value
            acknowledgeShown(value)
            if !reconcile(value) { releaseUnsaved(value, resendsPhotos: resendsPhotos) }
            return true
        } catch {
            guard active(expected, request) else { return false }
            remoteMessage = Self.readFailureMessage(error)
            messageKey = isLocked ? "profile.edit.unknown"
                : (snapshot == nil ? "profile.edit.loadFailed" : "profile.edit.refreshFailed")
            return false
        }
    }
    public func prepare(_ draft: ProfileEditDraft, avatarValidity: ProfileAvatarSaveValidity? = nil) async {
        savedReturn = nil
        synchronizeSession()
        guard !isBusy, !isLocked, let expected = session, let original = snapshot else { return }
        // A3-01: every staged upload (avatar, work pictures, contact QR) passes the same checked fences.
        let uploads = draft.stagedUploads
        if !uploads.isEmpty {
            guard avatarSavingAvailable, avatarValidity?.isCurrent == true, uploads.allSatisfy({ $0.permits(session: expected, snapshot: original) }) else {
                messageKey = draft.avatarReplacement == nil ? "profile.media.changed" : "profile.avatar.changed"; return
            }
        }
        guard draft.isValid else { messageKey = "profile.edit.nameRequired"; return }
        guard draft.hasChanges(comparedTo: original) else { messageKey = "profile.edit.unchanged"; return }
        generation += 1; let request = generation; isBusy = true; confirmation = nil; messageKey = nil; remoteMessage = nil
        defer { if generation == request { isBusy = false } }
        do {
            let latest = try await read(expected)
            guard active(expected, request) else { return }
            guard latest.draft == original.draft,
                  draft.routePreferenceIDs == nil || latest.tagIds == original.tagIds,
                  draft.caseIntroduction == nil || ProfileCasePortfolio.sameText(latest.caseIntroduction, original.caseIntroduction),
                  !draft.removesContactQR || ProfileStoredMedia.same(latest.wechat, original.wechat),
                  !(draft.removesCasePictures || draft.casePictureSubset?.hasChanges == true) || ProfileStoredMedia.same(latest.casePics, original.casePics) else { snapshot = latest; messageKey = "profile.edit.changed"; return }
            if !uploads.isEmpty {
                guard avatarValidity?.isCurrent == true, uploads.allSatisfy({ $0.permits(session: expected, snapshot: latest) }) else {
                    messageKey = draft.avatarReplacement == nil ? "profile.media.changed" : "profile.avatar.changed"; return
                }
            }
            let payload = try ProfileEditPayload(draft: draft, preserving: latest)
            confirmation = .init(id: UUID(), payload: payload, snapshot: latest, session: expected,
                                 avatarValidity: uploads.isEmpty ? nil : avatarValidity)
        } catch {
            guard active(expected, request) else { return }
            remoteMessage = Self.readFailureMessage(error)
            messageKey = "profile.edit.loadFailed"
        }
    }
    public func cancel(_ value: ProfileEditConfirmation) { if confirmation == value { confirmation = nil } }
    /// Consume this live review and return its freshly read baseline, without a request.
    /// This discards only local intent; it cannot acknowledge or unlock any write.
    public func discardReviewedDraft(_ value: ProfileEditConfirmation) -> ProfileEditSnapshot? {
        synchronizeSession()
        guard !Task.isCancelled, !isBusy, !isLocked, confirmation == value,
              session == value.session, currentSession() == value.session else { return nil }
        confirmation = nil; snapshot = value.snapshot
        messageKey = "profile.reviewRestore.restored"; remoteMessage = nil
        return value.snapshot
    }
    @discardableResult public func save(_ value: ProfileEditConfirmation) async -> ProfileSavedReturn? {
        savedReturn = nil
        synchronizeSession()
        guard !isBusy, !isLocked, confirmation == value, session == value.session, let service else { return nil }
        let expected = value.session
        generation += 1; let request = generation; isBusy = true; confirmation = nil; messageKey = nil; remoteMessage = nil
        defer { if generation == request { isBusy = false } }
        // Re-read after the user confirms. A conflicting change requires a new review.
        do {
            let latest = try await read(expected)
            guard active(expected, request) else { return nil }
            guard latest == value.snapshot,
                  ProfileCasePortfolio.sameText(latest.caseIntroduction, value.snapshot.caseIntroduction),
                  !value.payload.removesContactQR || ProfileStoredMedia.same(latest.wechat, value.snapshot.wechat),
                  !value.payload.changesCasePictures || ProfileStoredMedia.same(latest.casePics, value.snapshot.casePics) else { snapshot = latest; messageKey = "profile.edit.changed"; return nil }
            if value.payload.carriesUpload {
                // Image-bearing full replacement preserves exact server values, not
                // only Swift's canonically equivalent ones. A renewed picture signature is no change.
                guard ProfileAvatarExact.snapshot(latest) == ProfileAvatarExact.snapshot(value.snapshot) else {
                    snapshot = latest; messageKey = "profile.edit.changed"; return nil
                }
            }
        } catch {
            guard active(expected, request) else { return nil }
            remoteMessage = Self.readFailureMessage(error)
            messageKey = "profile.edit.loadFailed"; return nil
        }
        pending[expected.identity.accountID] = PendingWrite(payload: value.payload)
        do {
            if value.payload.carriesUpload {
                let uploads = value.payload.stagedUploads
                guard let imageService = service as? any ProfileAvatarEditServing else { throw ProfileEditWriteError.notSent }
                try await imageService.saveAvatar(value.payload, token: expected.token) { [weak self] in
                    guard let self else { return false }
                    return self.active(expected, request) && value.avatarValidity?.isCurrent == true &&
                        uploads.allSatisfy { $0.permits(session: expected, snapshot: value.snapshot) }
                }
            } else {
                try await service.save(value.payload, token: expected.token)
            }
            pending[expected.identity.accountID]?.acknowledged = true
        }
        catch let error as ProfileEditWriteError {
            // Keep unknown outcomes locked even if the session changed while awaiting POST.
            switch error {
            case .notSent: pending[expected.identity.accountID] = nil
            case .rejected(let failure):
                pending[expected.identity.accountID] = nil
                if active(expected, request) {
                    remoteMessage = failure.message; messageKey = "profile.edit.rejected"
                    // A3-07 (MP gerenziliao js:752-768): the server refused the nickname itself.
                    if failure.errorCode == "NICKNAME_TAKEN" { messageKey = "profile.edit.nicknameTaken" }
                    else if failure.errorCode == "NICKNAME_INVALID" { messageKey = "profile.edit.nicknameInvalid" }
                    if failure.isUnauthorized { onUnauthorized(expected) }
                }
            case .outcomeUnknown: pending[expected.identity.accountID]?.ended = true
            }
            guard active(expected, request) else { return nil }
            if pending[expected.identity.accountID] == nil {
                if messageKey == nil { messageKey = "profile.edit.notSent" }; return nil
            }
        } catch { /* Unknown transport implementations must also fail closed. */ }
        pending[expected.identity.accountID]?.ended = true
        guard active(expected, request) else { return nil }
        do {
            let latest = try await read(expected)
            guard active(expected, request) else { return nil }
            snapshot = latest
            acknowledgeShown(latest)
            if reconcile(latest), active(expected, request),
               currentSession()?.token.utf8.elementsEqual(expected.token.utf8) == true {
                let receipt = ProfileSavedReturn(reviewID: value.id, session: expected,
                    snapshot: latest, generation: request)
                savedReturn = receipt
                return receipt
            }
        } catch {
            guard active(expected, request) else { return nil }
            remoteMessage = Self.readFailureMessage(error)
            messageKey = "profile.edit.unknown"
        }
        return nil
    }
    /// A save starts only with a change against the fresh profile, so its values on the server are this save.
    private func acknowledgeShown(_ value: ProfileEditSnapshot) {
        guard let unresolved = pending[value.id], unresolved.ended, unresolved.payload.matches(value) else { return }
        pending[value.id]?.acknowledged = true
    }
    /// A later read without the new values: the save is over and is not there, so the player may save again. The read right
    /// after the save does not come here, the server may still be working. Every save replaces the whole profile, so a
    /// second one never doubles anything.
    private func releaseUnsaved(_ value: ProfileEditSnapshot, resendsPhotos: Bool) {
        guard let unresolved = pending[value.id], unresolved.ended else { return }
        let photos = unresolved.payload.carriesUpload || unresolved.payload.removesContactQR || unresolved.payload.changesCasePictures
        guard unresolved.acknowledged || resendsPhotos || !photos else { return }
        pending[value.id] = nil
        messageKey = unresolved.acknowledged ? "profile.edit.changed" : "profile.edit.saveFailed"
    }
    /// Only the explicit server-facing explanation is presentable. Transport/debug
    /// descriptions can contain URLs or credentials and must never become UI text.
    /// A whitespace-only explanation falls back to the existing localized status.
    private static func readFailureMessage(_ error: Error) -> String? {
        guard let message = (error as? ProfileReadFailure)?.message,
              !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return message
    }
    @discardableResult private func reconcile(_ value: ProfileEditSnapshot) -> Bool {
        guard let unresolved = pending[value.id] else { return false }
        let matches = unresolved.payload.matches(value)
        if unresolved.acknowledged && matches {
            pending[value.id] = nil; messageKey = "profile.edit.saved"; onSaved()
            return true
        } else if matches {
            // The current fields may match while an unacknowledged request is still
            // running. Keep the lock across subsequent reads, navigation and reauth.
            messageKey = "profile.edit.readbackUnconfirmed"
        } else { messageKey = "profile.edit.unknown" }
        return false
    }

}
