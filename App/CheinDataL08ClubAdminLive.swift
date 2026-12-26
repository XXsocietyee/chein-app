import Foundation
import UIKit
import CheinRoute
import L08Clubs

/// Live data for the wave-3 club owner tools (club-edit, club-ai-plan, club-group-code). Built from the same Core
/// services the retired host screens behind `pages/club/workbench/index` used:
/// - club-edit: `ClubOperationsSessionAccess.snapshot(.club(id))` and `.update(draft, original:)` through
///   `ClubOperationsCoordinator.prepare/confirm` (was `ClubOperationsWorkspaceView(target: .club(id))`); logo / cover
///   through `ClubOperationsAccess.profileMedia` (`AppSession+ClubProfileMedia`, `api/common/uploadOSS`), staged into
///   the draft with `stageMedia` exactly like `ClubProfileMediaSection`. Dissolve: `.dissolutionBlockers` read and the
///   `.dissolve` command through `ClubGovernanceCoordinator.prepare/confirm` (the coordinator re-reads the blockers and
///   refuses while any deposit or settlement is open) — no new money paths; the blocker rows only link to the
///   existing settlement / workbench pages.
/// - club-ai-plan: `ClubAIDesignFlow` with `ClubAIDesignGenerator(makePublishingAuxiliaryService(.publishingAIClub))`
///   (was `SessionClubAIDesignView`).
/// - club-group-code: `.topicOverview` (`api/topic/info-to-user` activityList) for the sessions and `.issueGroupCode`
///   (`api/verify/groupcode/issue`) through the governance coordinator, decoded by `ClubGovernanceGroupCode`
///   (was `ClubGovernanceCommandForm(.issueGroupCode)`).
@MainActor
final class L08ClubAdminLive: L08ClubAdminData {
    private weak var session: AppSession?
    /// Owner of this provider's operations reviews and media scopes.
    private let ownerID = UUID()
    /// The snapshot each edit page loaded (the save's `original`, and the media scope's source).
    private var editSnapshots: [Int: ClubOperationsSnapshot] = [:]
    /// Uploaded images waiting for the next save, per club.
    private var stagedMedia: [Int: [ClubProfileMediaField: ClubProfileMediaReceipt]] = [:]
    /// club-create: the create snapshot the uploads are scoped to, and the pictures waiting for 创建俱乐部.
    private var createSnapshot: ClubOperationsSnapshot?
    private var createMedia: [ClubProfileMediaField: ClubProfileMediaReceipt] = [:]

    init(session: AppSession) {
        self.session = session
    }

    // MARK: club-edit

    private static func operationsFailure(_ error: Error) -> String {
        if let block = error as? ClubOperationsBlock {
            switch block {
            case .signedOut: return L08LiveFail.signedOut
            case .forbidden: return L08LiveFail.forbidden
            default: return "club.ops.readFailed"
            }
        }
        if let failure = error as? ClubReadFailure {
            switch failure {
            case .unauthorized: return L08LiveFail.signedOut
            case .forbidden, .membershipRequired: return L08LiveFail.forbidden
            case .httpStatus(let status, _) where status == 404: return L08LiveFail.gone
            default: return "club.ops.readFailed"
            }
        }
        if error is URLError { return L08LiveFail.offline }
        return "club.ops.readFailed"
    }

    func editProfile(clubID: String?) async -> CheinLoad<L08EditProfile> {
        guard let session else { return .failed(message: "club.ops.readFailed") }
        guard session.account != nil else { return .failed(message: L08LiveFail.signedOut) }
        let access = session.clubOperationsAccess
        guard access.identity != nil else { return .failed(message: L08LiveFail.signedOut) }
        guard access.isConfigured else { return .failed(message: "club.ops.readFailed") }
        var target: Int? = clubID.flatMap { (text: String) -> Int? in Int(text) }.flatMap { (value: Int) -> Int? in value > 0 ? value : nil }
        if target == nil {
            do {
                let owned: [ClubRecord] = try await session.clubOwned()
                guard let first = owned.first else { return .empty }
                target = first.id
            } catch {
                return .failed(message: Self.operationsFailure(error))
            }
        }
        guard let id = target else { return .empty }
        do {
            let snapshot: ClubOperationsSnapshot = try await access.snapshot(target: .club(id))
            guard snapshot.target == .club(id), let profile = snapshot.profile, profile.club.id == id else {
                return .failed(message: "club.ops.readFailed")
            }
            guard profile.club.canGovern, profile.club.isOwner || profile.club.viewerIsAdmin else {
                return .failed(message: L08LiveFail.forbidden)
            }
            if editSnapshots[id] != snapshot { stagedMedia[id] = nil }
            editSnapshots[id] = snapshot
            let club: ClubRecord = profile.club
            let draft = ClubOperationsDraft(profile: profile)
            var canUpload = false
            if let service = access.profileMedia, let identity = access.identity,
               let scope = service.scope(snapshot: snapshot, identity: identity, ownerID: ownerID) {
                canUpload = service.permitsAlbum(scope)
            }
            let canDissolve: Bool = ClubEditDissolveAccess.isAvailable(snapshot: snapshot) && session.clubGovernanceAccess.isConfigured
            return .loaded(L08EditProfile(
                clubID: String(id), name: draft.name, city: draft.city, keywords: draft.keywords, style: draft.style,
                intro: draft.description, clubType: draft.clubType, prefs: draft.activityPrefs,
                logoURL: club.logo ?? "", coverURL: club.cover ?? "",
                memberFirst: profile.prioritySignupEnabled, quota: profile.memberReservedQuota,
                needsReview: club.joinPolicy == 1, joinPolicySupported: club.joinPolicySupported,
                owner: club.isOwner, admin: club.viewerIsAdmin && !club.isOwner,
                canDissolve: canDissolve, canUpload: canUpload,
                openSettings: openSettings(profile: profile, clubID: id)
            ))
        } catch {
            return .failed(message: Self.operationsFailure(error))
        }
    }

    // MARK: club-edit 开放设置 / 入会欢迎语 (as ClubDetailOpenSettingsSection and ClubWelcomeNoteEditor did)

    /// A China reviewed host that takes player writes, with every path admitted. The US build has no such host.
    private func chinaWrites(_ paths: [String]) -> Bool {
        guard let session, L15SettingsLive.clubHostingOpen(session) else { return false }
        return paths.allSatisfy { (path: String) -> Bool in ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path) }
    }

    private static func setting(_ value: L08OpenSetting) -> ClubOpenSetting {
        switch value {
        case .publicVisible: return .publicVisible
        case .memberPost: return .memberPostAllowed
        }
    }

    /// The owner's switches and note from one operations profile.
    private func openSettings(profile: ClubOperationsProfile, clubID: Int) -> L08OpenSettings {
        guard let session, profile.club.isOwner else { return L08OpenSettings() }
        let access = session.clubOperationsAccess
        let switchPaths: [String] = [ClubOpenSetting.publicVisible.path, ClubOpenSetting.memberPostAllowed.path]
        let switches: Bool = access.writeAvailability != .unverified && chinaWrites(switchPaths)
        var noteWritable = false
        var notePending = false
        if let identity = access.identity, let service = access.welcomeNote, chinaWrites([ClubWelcomeNoteService.path]) {
            notePending = service.pending(clubID: clubID, identity: identity)
            noteWritable = !notePending && service.available(identity: identity)
        }
        return L08OpenSettings(publicVisible: profile.publicVisible, memberPost: profile.memberPostAllowed,
                               switchesWritable: switches, welcomeNote: profile.club.welcomeNote,
                               noteWritable: noteWritable, notePending: notePending)
    }

    func openSettings(clubID: String) async -> CheinLoad<L08OpenSettings> {
        guard let session else { return .failed(message: "club.ops.readFailed") }
        guard session.account != nil else { return .failed(message: L08LiveFail.signedOut) }
        guard let id = Int(clubID), id > 0 else { return .failed(message: L08LiveFail.gone) }
        let access = session.clubOperationsAccess
        guard access.identity != nil, access.isConfigured else { return .failed(message: "club.ops.readFailed") }
        do {
            let snapshot: ClubOperationsSnapshot = try await access.snapshot(target: .club(id))
            guard snapshot.target == .club(id), let profile = snapshot.profile, profile.club.id == id else {
                return .failed(message: "club.ops.readFailed")
            }
            return .loaded(openSettings(profile: profile, clubID: id))
        } catch {
            return .failed(message: Self.operationsFailure(error))
        }
    }

    func saveOpenSetting(clubID: String, setting: L08OpenSetting, on: Bool, previous: Bool) async -> L08WriteResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let id = Int(clubID), id > 0, on != previous else { return .notSent(message: nil) }
        let core: ClubOpenSetting = Self.setting(setting)
        let coordinator: ClubOperationsCoordinator = session.clubOperationsCoordinator
        guard let identity = coordinator.identity else { return .signedOut }
        guard coordinator.writeAvailability != .unverified, chinaWrites([core.path]) else { return .notSent(message: nil) }
        let target: ClubOperationsTarget = .club(id)
        let review: ClubOperationsReview
        do {
            review = try await coordinator.prepare(.openSetting(core, enabled: on, previous: previous), target: target,
                                                   expectedIdentity: identity, ownerID: ownerID)
        } catch let block as ClubOperationsBlock {
            switch block {
            case .signedOut: return .signedOut
            case .pending: return .unknown(message: nil)
            case .forbidden: return .rejected(message: nil)
            default: return .notSent(message: nil)
            }
        } catch {
            return .notSent(message: nil)
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: target) {
        case .acknowledged:
            // The profile save keeps its snapshot: its review re-reads the club and compares profile fields only.
            return .done
        case .rejected(let failure):
            return failure.isUnauthorized ? .signedOut : .rejected(message: failure.message)
        case .notSent:
            return .notSent(message: nil)
        default:
            return .unknown(message: nil)
        }
    }

    func saveWelcomeNote(clubID: String, note: String, previous: String?) async -> L08NoteResult {
        guard let session else { return .notSent }
        guard session.account != nil else { return .signedOut }
        guard let id = Int(clubID), id > 0 else { return .notSent }
        let access = session.clubOperationsAccess
        guard let identity = access.identity else { return .signedOut }
        guard let service = access.welcomeNote, chinaWrites([ClubWelcomeNoteService.path]) else { return .notSent }
        do {
            let saved: String = try await service.save(clubID: id, note: note, previous: previous, identity: identity, access: access,
                                                       ownerCurrent: { [weak self] in self?.session?.clubOperationsAccess.identity == identity })
            return .saved(saved)
        } catch let failure as ClubWelcomeNoteFailure {
            switch failure {
            case .revoked: return .signedOut
            // The welcome-note service keeps no server sentence for a refusal.
            case .rejected: return .rejected(message: nil)
            case .unknown, .locked: return .unknown
            default: return service.pending(clubID: id, identity: identity) ? .unknown : .notSent
            }
        } catch {
            return service.pending(clubID: id, identity: identity) ? .unknown : .notSent
        }
    }

    func uploadClubImage(clubID: String, field: L08ImageField, image: Data) async -> L08ImageUploadResult {
        guard let session else { return .notSent }
        guard session.account != nil else { return .signedOut }
        guard let id = Int(clubID), id > 0, let snapshot = editSnapshots[id] else { return .notSent }
        let access = session.clubOperationsAccess
        guard let identity = access.identity else { return .signedOut }
        guard let service = access.profileMedia,
              let scope = service.scope(snapshot: snapshot, identity: identity, ownerID: ownerID),
              service.permitsAlbum(scope) else { return .unreadable }
        let mediaField: ClubProfileMediaField = field == .logo ? .logo : .cover
        guard let selected = Self.l08Crop(image, square: field == .logo), mediaField.accepts(selected) else { return .unreadable }
        do {
            let receipt: ClubProfileMediaReceipt = try await service.upload(selected, field: mediaField, scope: scope, ownerCurrent: { [weak self] in
                guard let self, let live = self.session else { return false }
                return live.clubOperationsAccess.identity == identity && self.editSnapshots[id] == snapshot
            })
            var staged: [ClubProfileMediaField: ClubProfileMediaReceipt] = stagedMedia[id] ?? [:]
            staged[mediaField] = receipt
            stagedMedia[id] = staged
            return .staged(url: receipt.reference)
        } catch let failure as ClubProfileMediaFailure {
            switch failure {
            case .notSent, .disabled, .stale, .invalid: return .notSent
            // The upload service keeps no server sentence for a refusal.
            case .rejected: return .rejected(message: nil)
            case .revoked: return .signedOut
            case .reviewPending: return .underReview
            case .locked, .unknown: return .unknown
            }
        } catch {
            return .unknown
        }
    }

    func saveProfile(clubID: String, form: L08EditForm) async -> L08WriteResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let id = Int(clubID), id > 0, let snapshot = editSnapshots[id], let original = snapshot.profile else { return .notSent(message: nil) }
        let coordinator: ClubOperationsCoordinator = session.clubOperationsCoordinator
        guard let identity = coordinator.identity else { return .signedOut }
        var draft = ClubOperationsDraft(profile: original)
        draft.name = form.name
        draft.city = form.city
        draft.keywords = form.keywords
        draft.style = form.style
        draft.description = form.intro
        draft.clubType = form.clubType
        draft.activityPrefs = form.prefs
        if original.club.isOwner {
            // Owner-only operation settings; an admin's draft keeps the server values (validate refuses otherwise).
            draft.prioritySignupEnabled = form.memberFirst
            draft.memberReservedQuota = form.quota > 0 ? String(form.quota) : ""
            if original.club.joinPolicySupported { draft.joinPolicy = form.needsReview ? 1 : 0 }
        }
        for receipt in (stagedMedia[id] ?? [:]).values {
            do {
                try draft.stageMedia(receipt)
            } catch {
                stagedMedia[id] = nil
                return .notSent(message: nil)
            }
        }
        let target: ClubOperationsTarget = .club(id)
        let review: ClubOperationsReview
        do {
            review = try await coordinator.prepare(.update(draft, original: original), target: target, expectedIdentity: identity, ownerID: ownerID)
        } catch let block as ClubOperationsBlock {
            switch block {
            case .signedOut: return .signedOut
            case .pending: return .unknown(message: nil)
            case .forbidden: return .rejected(message: nil)
            default: return .notSent(message: nil)
            }
        } catch {
            return .notSent(message: nil)
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: target) {
        case .acknowledged:
            stagedMedia[id] = nil
            // The next read is the new baseline; a later save must not reuse the pre-save original.
            editSnapshots[id] = nil
            return .done
        case .rejected(let failure):
            return failure.isUnauthorized ? .signedOut : .rejected(message: failure.message)
        case .notSent:
            return .notSent(message: nil)
        default:
            return .unknown(message: nil)
        }
    }

    func dissolveBlockers(clubID: String) async -> CheinLoad<[L08DissolveBlocker]> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        guard session.account != nil else { return .failed(message: L08LiveFail.signedOut) }
        guard let id = Int(clubID), id > 0 else { return .failed(message: L08LiveFail.gone) }
        let access = session.clubGovernanceAccess
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        let scope = ClubGovernanceScope(clubID: id)
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.dissolutionBlockers, scope: scope, options: [:])
            guard snapshot.operation == .dissolutionBlockers, snapshot.scope == scope else { return .failed(message: "club.gov.changed") }
            let value: ClubGovernanceValue = snapshot.value
            guard let deposits = value["deposits"].array, let settlements = value["settlements"].array else {
                return .failed(message: "club.gov.malformed")
            }
            var rows: [L08DissolveBlocker] = []
            let refunds: Bool = chinaWrites([CoopFlowFinancialContract.refundRetryPath])
            // Each row carries ids, a status number and an amount only. A row without an id still blocks, so the read fails.
            for row in deposits {
                guard let rowID = row["id"].int else { return .failed(message: "club.gov.malformed") }
                rows.append(L08DissolveBlocker.deposit(id: rowID, status: row["depositStatus"].int, amount: row["amount"].number,
                                                       retryable: row["retryable"].bool == true, refunds: refunds))
            }
            for row in settlements {
                guard let rowID = row["id"].int else { return .failed(message: "club.gov.malformed") }
                rows.append(L08DissolveBlocker.openSettlement(id: rowID, amount: row["amount"].number))
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch let failure as ClubGovernanceFailure {
            if failure == .signedOut { return .failed(message: L08LiveFail.signedOut) }
            if failure == .forbidden { return .failed(message: L08LiveFail.forbidden) }
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            if error is URLError { return .failed(message: L08LiveFail.offline) }
            return .failed(message: "club.gov.unknown")
        }
    }

    func retryDepositRefund(clubID: String, inviteID: String) async -> L08RefundRetryResult {
        guard let session else { return .notSent }
        guard session.account != nil else { return .signedOut }
        guard let club = Int(clubID), club > 0, let invite = Int(inviteID), invite > 0,
              chinaWrites([CoopFlowFinancialContract.refundRetryPath]),
              let configuration = session.regionalConfiguration?.apiConfiguration,
              let token = session.token, AuthRequestBuilder.isValidToken(token) else { return .notSent }
        let client = MerchantGapOperationsClient(configuration: configuration, transport: session.runtimeHTTPTransport)
        do {
            guard let receipt: CoopDepositRefundReceipt = try await client.requestDepositRefund(
                inviteID: invite, token: token, allowsMoneyWrite: ReleaseMoneyWriteSwitch.refundEnabled) else { return .notSent }
            switch receipt.state {
            case .dispatchPending?: return .answered(.registered)
            case .processing?: return .answered(.processing)
            case .success?: return .answered(.refunded)
            case .paymentPending?: return .answered(.paymentPending)
            case .unpaid?: return .answered(.unpaid)
            case .notRequired?: return .answered(.notRequired)
            case .deducted?: return .answered(.deducted)
            case nil: return .unknown
            }
        } catch let refusal as MPGapServerRefusal {
            return .rejected(message: refusal.message)
        } catch let failure as APIError {
            switch failure {
            case .unauthorized: return .signedOut
            case .invalidRequest, .notConfigured, .invalidConfiguration: return .notSent
            default: return .unknown
            }
        } catch let failure as URLError {
            // Only a request that cannot have left the device is "not sent".
            switch failure.code {
            case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: return .notSent
            default: return .unknown
            }
        } catch {
            return .unknown
        }
    }

    func dissolveClub(clubID: String) async -> L08WriteResult {
        guard let id = Int(clubID), id > 0 else { return .notSent(message: nil) }
        // Same command the old 解散前待处理 form sent: both confirmations true, after the page's own confirm dialog.
        var draft = ClubGovernanceFormDraft(operation: .dissolve, scope: ClubGovernanceScope(clubID: id))
        draft.flags["dissolveConfirmed"] = true
        draft.flags["memberConsequencesConfirmed"] = true
        let outcome: (L08WriteResult, ClubGovernanceValue?) = await adminGovernanceSend(draft)
        if case .done = outcome.0 {
            editSnapshots[id] = nil
            stagedMedia[id] = nil
        }
        return outcome.0
    }

    /// One governance write: build the command, review it against a fresh read, then confirm (as the old forms did).
    private func adminGovernanceSend(_ draft: ClubGovernanceFormDraft) async -> (L08WriteResult, ClubGovernanceValue?) {
        guard let session else { return (.notSent(message: nil), nil) }
        guard session.account != nil else { return (.signedOut, nil) }
        let command: ClubGovernanceCommand
        do {
            command = try draft.command()
        } catch {
            return (.notSent(message: nil), nil)
        }
        let coordinator = session.clubGovernanceCoordinator
        guard coordinator.canDispatch(command) else { return (.notSent(message: nil), nil) }
        coordinator.cancelReview()
        var dispatched = false
        do {
            let review = try await coordinator.prepare(command)
            dispatched = true
            let value: ClubGovernanceValue = try await coordinator.confirm(review)
            return (.done, value)
        } catch let failure as ClubGovernanceFailure {
            switch failure {
            case .signedOut:
                return (.signedOut, nil)
            case .forbidden:
                return (.rejected(message: L08LiveFail.forbidden), nil)
            case .rejected(let code, let message):
                if ClubGroupCodePort.classify(code: code, message: message) == .noPermission {
                    return (.rejected(message: L08LiveFail.forbidden), nil)
                }
                return (.rejected(message: message), nil)
            case .conflict(let message):
                return (.rejected(message: message), nil)
            case .unknown(let message):
                return (.unknown(message: message), nil)
            case .outcomeLocked:
                return (.unknown(message: nil), nil)
            default:
                return (.notSent(message: failure.message), nil)
            }
        } catch {
            return (dispatched ? .unknown(message: nil) : .notSent(message: nil), nil)
        }
    }

    /// Centre-crops to 1:1 (logo) or 16:9 (cover) — the upload service takes exact ratios only — at most 1920 px wide,
    /// re-encoded as JPEG without metadata.
    static func l08Crop(_ data: Data, square: Bool) -> RetainedSelectedImage? {
        guard let image = UIImage(data: data) else { return nil }
        let size: CGSize = image.size
        let ratioW: CGFloat = square ? 1 : 16
        let ratioH: CGFloat = square ? 1 : 9
        guard size.width >= ratioW, size.height >= ratioH else { return nil }
        var crop = CGRect(origin: .zero, size: size)
        if size.width * ratioH > size.height * ratioW {
            let width: CGFloat = size.height * ratioW / ratioH
            crop = CGRect(x: (size.width - width) / 2, y: 0, width: width, height: size.height)
        } else {
            let height: CGFloat = size.width * ratioH / ratioW
            crop = CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
        }
        let step: Int = square ? 1 : 16
        let units: Int = max(1, min(square ? 1080 : 120, Int(crop.width) / step))
        let width: Int = units * step
        let height: Int = square ? width : units * 9
        let target = CGSize(width: width, height: height)
        let scale: CGFloat = target.width / crop.width
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let output: UIImage = UIGraphicsImageRenderer(size: target, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(x: -crop.minX * scale, y: -crop.minY * scale,
                                  width: size.width * scale, height: size.height * scale))
        }
        for quality in [0.9, 0.75, 0.55] {
            if let bytes = output.jpegData(compressionQuality: quality), bytes.count <= RetainedSelectedImage.maximumBytes {
                return try? RetainedSelectedImage(jpeg: bytes, width: width, height: height)
            }
        }
        return nil
    }

    // MARK: club-create pictures (the same reviewed upload as club-edit, scoped to the create target)

    func createPictures() async -> L08CreatePictures? {
        guard let session, session.account != nil else { return nil }
        let access = session.clubOperationsAccess
        guard let identity = access.identity, access.isConfigured, let service = access.profileMedia,
              chinaWrites([ClubProfileMediaService.path, ClubOperationsCommand.create(ClubOperationsDraft()).path]) else { return nil }
        do {
            let snapshot: ClubOperationsSnapshot = try await access.snapshot(target: .create)
            guard snapshot.target == .create, snapshot.canCreate,
                  let scope = service.scope(snapshot: snapshot, identity: identity, ownerID: ownerID),
                  service.permitsAlbum(scope) else { return nil }
            if createSnapshot != snapshot { createMedia = [:] }
            createSnapshot = snapshot
            return L08CreatePictures(cover: true, logo: true)
        } catch {
            return nil
        }
    }

    func uploadCreateImage(field: L08ImageField, image: Data) async -> L08ImageUploadResult {
        guard let session else { return .notSent }
        guard session.account != nil else { return .signedOut }
        guard let snapshot = createSnapshot else { return .notSent }
        let access = session.clubOperationsAccess
        guard let identity = access.identity else { return .signedOut }
        guard let service = access.profileMedia,
              let scope = service.scope(snapshot: snapshot, identity: identity, ownerID: ownerID),
              service.permitsAlbum(scope) else { return .unreadable }
        let mediaField: ClubProfileMediaField = field == .logo ? .logo : .cover
        guard let selected = Self.l08Crop(image, square: field == .logo), mediaField.accepts(selected) else { return .unreadable }
        do {
            let receipt: ClubProfileMediaReceipt = try await service.upload(selected, field: mediaField, scope: scope, ownerCurrent: { [weak self] in
                guard let self, let live = self.session else { return false }
                return live.clubOperationsAccess.identity == identity && self.createSnapshot == snapshot
            })
            createMedia[mediaField] = receipt
            return .staged(url: receipt.reference)
        } catch let failure as ClubProfileMediaFailure {
            switch failure {
            case .notSent, .disabled, .stale, .invalid: return .notSent
            // The upload service keeps no server sentence for a refusal.
            case .rejected: return .rejected(message: nil)
            case .revoked: return .signedOut
            case .reviewPending: return .underReview
            case .locked, .unknown: return .unknown
            }
        } catch {
            return .unknown
        }
    }

    func discardCreateImages() {
        createMedia = [:]
    }

    /// The club-create submit of `L08ClubsLive.createClub`, with the uploaded pictures staged into the draft.
    func createClubWithPictures(_ form: L08ClubDraft) async -> L08CreateResult? {
        guard !createMedia.isEmpty else { return nil }
        guard let session else { return .notSent(message: nil) }
        let coordinator: ClubOperationsCoordinator = session.clubOperationsCoordinator
        guard session.account != nil, let identity = coordinator.identity else { return .signedOut }
        var draft = ClubOperationsDraft()
        draft.name = form.name
        draft.city = form.city
        draft.description = form.about
        draft.keywords = form.keywords
        draft.style = form.style
        draft.clubType = form.clubType
        draft.activityPrefs = form.prefs
        for receipt in createMedia.values {
            do {
                try draft.stageMedia(receipt)
            } catch {
                createMedia = [:]
                return .notSent(message: nil)
            }
        }
        let review: ClubOperationsReview
        do {
            review = try await coordinator.prepare(.create(draft), target: .create, expectedIdentity: identity, ownerID: ownerID)
        } catch let block as ClubOperationsBlock {
            switch block {
            case .signedOut: return .signedOut
            case .pending: return .unknown(message: nil)
            default: return .notSent(message: nil)
            }
        } catch {
            return .notSent(message: nil)
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: .create) {
        case .acknowledged(let receipt):
            createMedia = [:]
            createSnapshot = nil
            let clubID: String? = receipt.clubID.map { (id: Int) -> String in String(id) }
            if receipt.pendingReview == true { return .pendingReview(clubID: clubID) }
            return .created(clubID: clubID)
        case .rejected(let failure):
            if failure.isUnauthorized { return .signedOut }
            if let message = failure.message, message.contains("名称") || message == ClubNameCheck.takenFallback {
                return .nameTaken(message: message)
            }
            return .rejected(message: failure.message)
        case .notSent:
            return .notSent(message: nil)
        default:
            return .unknown(message: nil)
        }
    }

    // MARK: club-apply 资质 / 案例图 (as ClubHostCertImagesSection: `api/common/uploadOSS`, sent as `certImages`)

    private static let hostApplyPath = "api/club/become-leader"

    var offersHostCertPhotos: Bool {
        guard let session, session.account != nil, session.makePlayerContentImageUploader() != nil else { return false }
        return chinaWrites([ClubProfileMediaService.path, Self.hostApplyPath])
    }

    func uploadHostCert(image: Data) async -> L08CertUploadResult {
        guard let session else { return .failed }
        guard session.account != nil else { return .signedOut }
        guard offersHostCertPhotos, let uploader = session.makePlayerContentImageUploader() else { return .failed }
        guard let jpeg = PlayerContentImageUploader.jpeg(from: image) else { return .failed }
        do {
            let url: String = try await uploader.upload(jpeg: jpeg)
            return .uploaded(url: url)
        } catch PlayerContentImageUploader.Failure.notSignedIn {
            return .signedOut
        } catch PlayerContentImageUploader.Failure.rejected(let message) {
            return .rejected(message: message)
        } catch {
            return .failed
        }
    }

    /// The same `.hostApply` command `L08ClubsLive` sends, with the uploaded photos in `certImages`.
    private static func hostApplyCommand(_ application: L08HostApplication, certImages: String) -> ClubGovernanceCommand? {
        var draft = ClubGovernanceFormDraft(operation: .hostApply, scope: ClubGovernanceScope())
        draft.text["leaderName"] = application.leaderName
        draft.text["phone"] = application.phone
        draft.text["identity"] = application.identity
        draft.text["coFounders"] = application.coFounders
        draft.text["experience"] = application.experience
        draft.text["maxEventSize"] = application.maxEventSize
        draft.text["avgEventSize"] = application.avgEventSize
        draft.text["certImages"] = certImages
        for key in ClubHostApplyPort.capabilityKeys {
            draft.flags[key] = application.capabilities.contains(key)
        }
        draft.flags["hasGuideCert"] = application.hasGuideCert
        return try? draft.command()
    }

    func applyHost(_ application: L08HostApplication, certImages: String) async -> L08HostApplyResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let command: ClubGovernanceCommand = Self.hostApplyCommand(application, certImages: certImages) else { return .notSent(message: nil) }
        let coordinator = session.clubGovernanceCoordinator
        guard coordinator.canDispatch(command) else { return .notSent(message: nil) }
        var dispatched = false
        do {
            let review = try await coordinator.prepare(command)
            dispatched = true
            let value: ClubGovernanceValue = try await coordinator.confirm(review)
            return .accepted(allowance: ClubHostApplyCount.parse(value["allowance"]).literal)
        } catch let failure as ClubGovernanceFailure {
            switch failure {
            case .signedOut:
                return .signedOut
            case .rejected(_, let message), .conflict(let message):
                return .rejected(message: message)
            case .unknown(let message):
                return .unknown(message: message)
            case .outcomeLocked:
                return .unknown(message: nil)
            default:
                return .notSent(message: failure.message)
            }
        } catch {
            return dispatched ? .unknown(message: nil) : .notSent(message: nil)
        }
    }

    func checkHostApply(_ application: L08HostApplication, certImages: String) async -> Bool {
        guard let session, session.account != nil,
              let command: ClubGovernanceCommand = Self.hostApplyCommand(application, certImages: certImages) else { return false }
        let settlement: ClubGovernanceSettlement = await session.clubGovernanceCoordinator.settleUnconfirmed(command)
        return settlement != .unknown
    }

    // MARK: club-ai-plan

    var offersAIPlan: Bool { PlayerLaunch.aiFeaturesEnabled }

    func aiPlan(clubID: String?, idea: String, people: Int?) async -> L08AIPlanResult {
        guard let session else { return .unavailable }
        guard session.account != nil, session.publishingSession != nil else { return .signedOut }
        guard let service = session.makePublishingAuxiliaryService(feature: .publishingAIClub) else { return .unavailable }
        // The old screen's idea field carried head count in the text; the native page has a separate 预计人数 field.
        var text: String = idea.trimmingCharacters(in: .whitespacesAndNewlines)
        if let people, people > 0 { text += "（预计 \(people) 人）" }
        let input: ClubAIDesignInput
        do {
            input = try ClubAIDesignInput(idea: text)
        } catch {
            return .failed
        }
        let flow = ClubAIDesignFlow(generator: ClubAIDesignGenerator(service: service), current: { [weak session] in session?.publishingSession })
        guard flow.canGenerate else { return .unavailable }
        await flow.generate(input)
        if let result = flow.result {
            var meta: [String] = []
            if let minutes = result.minutes, minutes > 0 {
                meta.append(minutes % 60 == 0 ? cheinLiveText("chein.live.hours \(minutes / 60)") : cheinLiveText("chein.live.minutes \(minutes)"))
            }
            meta.append(contentsOf: result.tags.prefix(3))
            var steps: [String] = result.nodes.map { (node: ClubAIDesignResult.Node) -> String in
                let parts: [String] = [node.name, node.task].filter { (part: String) -> Bool in !part.isEmpty }
                return parts.joined(separator: cheinLiveIsChinese ? "\u{FF1A}" : ": ")
            }.filter { (line: String) -> Bool in !line.isEmpty }
            if steps.isEmpty, !result.storyline.isEmpty { steps = [result.storyline] }
            let title: String = result.title.isEmpty ? result.subtitle : result.title
            return .plans([L08AIPlanCard(title: title.isEmpty ? "—" : title, meta: meta, steps: steps)])
        }
        switch flow.failure {
        case .quota?: return .quota
        case .identity?: return .signedOut
        case .unavailable?: return .unavailable
        default: return .failed
        }
    }

    // MARK: club-group-code

    func codeSessions(clubID: String?, topicID: String) async -> CheinLoad<[L08CodeSession]> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        guard session.account != nil else { return .failed(message: L08LiveFail.signedOut) }
        guard let topic = Int(topicID), topic > 0 else { return .failed(message: L08LiveFail.gone) }
        let access = session.clubGovernanceAccess
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        let club: Int? = clubID.flatMap { (text: String) -> Int? in Int(text) }.flatMap { (value: Int) -> Int? in value > 0 ? value : nil }
        let scope = ClubGovernanceScope(clubID: club, topicID: topic)
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.topicOverview, scope: scope, options: [:])
            guard snapshot.operation == .topicOverview else { return .failed(message: "club.gov.changed") }
            let rows: [ClubGovernanceValue] = snapshot.value["activityList"].array ?? []
            let zone: String? = snapshot.value["timezone"].string
            var sessions: [L08CodeSession] = []
            for row in rows {
                guard let id = row["id"].int, id > 0 else { continue }
                let label: String = ClubGroupCodePort.sessionLabel(id: id, name: row["name"].string,
                                                                   startDate: row["startDate"].string, startTime: row["startTime"].string)
                // A play's own zone and UTC start (absent when unknown); the topic's zone otherwise.
                let ownZone: String? = row["timezone"].string.flatMap { (text: String) -> String? in
                    text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
                }
                let playZone: String? = ownZone ?? zone
                sessions.append(L08CodeSession(id: String(id), label: label, name: row["name"].string,
                                               startDate: row["startDate"].string, startTime: row["startTime"].string,
                                               timezone: playZone, startAtUtc: row["startAtUtc"].string))
            }
            return sessions.isEmpty ? .empty : .loaded(sessions)
        } catch let failure as ClubGovernanceFailure {
            if failure == .signedOut { return .failed(message: L08LiveFail.signedOut) }
            if ClubGroupCodePort.classify(failure) == .noPermission { return .failed(message: L08LiveFail.forbidden) }
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            if error is URLError { return .failed(message: L08LiveFail.offline) }
            return .failed(message: "club.gov.unknown")
        }
    }

    /// Without a theme (a session link) the command has no review read (`ClubGovernanceCommand.skipsReviewRead`): the
    /// server checks the role, and the receipt is checked by its activityId.
    func issueGroupCode(clubID: String?, topicID: String?, activityID: String) async -> L08GroupCodeResult {
        guard let activity = Int(activityID), activity > 0 else { return .failed }
        var topic: Int?
        if let topicID {
            guard let value = Int(topicID), value > 0 else { return .failed }
            topic = value
        }
        let club: Int? = clubID.flatMap { (text: String) -> Int? in Int(text) }.flatMap { (value: Int) -> Int? in value > 0 ? value : nil }
        let draft = ClubGovernanceFormDraft(operation: .issueGroupCode, scope: ClubGovernanceScope(clubID: club, topicID: topic, activityID: activity))
        let outcome: (L08WriteResult, ClubGovernanceValue?) = await adminGovernanceSend(draft)
        switch outcome.0 {
        case .done:
            guard let value = outcome.1 else { return .failed }
            let received = Date()
            // Checked by activityId only: the issue body has no clubId (CLB-group-code-06).
            guard let code = try? ClubGovernanceGroupCode(receipt: value, receivedAt: received, expectedClubID: nil, expectedActivityID: activity) else {
                return .failed
            }
            let seconds: Int = max(1, Int(code.expiresAt.timeIntervalSince(received).rounded(.down)))
            return .issued(L08GroupCodeTicket(code: code.code, imagePNG: code.inlinePNG,
                                              imageURL: code.inlinePNG == nil ? code.imageURL.absoluteString : "", seconds: seconds))
        case .signedOut:
            return .signedOut
        case .rejected(let message):
            return message == L08LiveFail.forbidden ? .noPermission : .failed
        case .unknown:
            // Issuing stores nothing: a lock left by an older build is released, so 重试 issues a new code.
            if let session, let command: ClubGovernanceCommand = try? draft.command() {
                _ = await session.clubGovernanceCoordinator.settleUnconfirmed(command)
            }
            return .failed
        default:
            return .failed
        }
    }
}

@MainActor
enum L08ClubAdminLiveRegistration {
    static func register(_ session: AppSession) {
        let live = L08ClubAdminLive(session: session)
        CheinData.register(L08ClubAdminData.self, live)
        CheinData.register(L08PostTalkData.self, live)
    }
}

// MARK: - club-detail post comments and club post composer (L08PostTalkData)

/// Comments (`api/club/post/comment/list|create|delete`) and club posts (`api/club/post/create`, pictures through
/// `api/common/uploadOSS`, linked theme from `api/registration/my-joined`), through the same `ClubCommunityContext`
/// the retired `ClubCommunityFeedView` used: a fresh evidence read, `coordinator.prepare`, then `coordinator.confirm`
/// (its journal keeps a lost answer locked, so a second send cannot double-post). Only routes the regional
/// configuration shows are offered; elsewhere the controls stay hidden.
extension L08ClubAdminLive: L08PostTalkData {
    var talkScope: String {
        guard let session else { return "none" }
        let identity: ClubReadIdentity = session.clubIdentity
        return "\(identity.accountID ?? 0):\(identity.epoch)"
    }

    var talkSignedIn: Bool {
        guard let session else { return false }
        return session.account != nil && session.clubIdentity.isSignedIn
    }

    private func talkShows(_ path: String) -> Bool {
        session?.regionalConfiguration?.showsRoute(path) == true
    }

    var commentsOpen: Bool {
        guard let session, talkShows("/api/club/post/comment/list"),
              let context: RuntimeDependencyContext = session.clubCommunityRuntimeContext else { return false }
        return session.selectClubCommunityReadApproval(context) != nil
    }

    private var talkWritesOpen: Bool {
        session?.clubCommunityContext.coordinator?.permitsInjectedWrites == true
    }

    var commentWritesOpen: Bool {
        commentsOpen && talkWritesOpen && talkShows("/api/club/post/comment/create") && talkShows("/api/club/post/comment/delete")
    }

    func composeOpen(clubID: String) -> Bool {
        guard let id = Int(clubID), id > 0 else { return false }
        return talkWritesOpen && talkShows("/api/club/post/create")
    }

    func picturesOpen(clubID: String) -> Bool {
        guard let session, let id = Int(clubID), id > 0, talkShows("/api/common/uploadOSS"),
              let approval: ClubPostImageUploadApproval = session.selectClubPostImageUploadApproval(clubID: id) else { return false }
        return approval.nativePicker
    }

    var themesOpen: Bool { session?.clubPostRefLoader != nil }

    func comments(clubID: String, postID: String) async -> CheinLoad<[L08TalkComment]> {
        guard let session else { return .failed(message: "club.community.loadError") }
        guard let post = Int(postID), post > 0, Int(clubID).map({ (value: Int) -> Bool in value > 0 }) == true else {
            return .failed(message: L08LiveFail.gone)
        }
        let context: ClubCommunityContext = session.clubCommunityContext
        do {
            let community: ClubCommunitySession = try context.currentSession()
            let snapshot: ClubCommunitySnapshot = try await context.service.read(.comments(postID: post, page: 1), session: community) {
                guard try context.currentSession() == community else { throw ClubCommunityFailure.stale }
            }
            let viewer: Int? = community.identity.accountID
            // The account's block list, as the messages list uses it: a blocked person's comments are not listed.
            let safety = session.makeUGCSafetyContext()
            let rows: [L08TalkComment] = snapshot.comments
                .filter { (comment: ClubCommunityComment) -> Bool in comment.postID == nil || comment.postID == post }
                .filter { (comment: ClubCommunityComment) -> Bool in !safety.isBlocked(memberID: comment.memberID, authorName: comment.nickname) }
                .map { (comment: ClubCommunityComment) -> L08TalkComment in
                    L08TalkComment(id: String(comment.id), author: comment.nickname.isEmpty ? "—" : comment.nickname,
                                   text: comment.content, mine: viewer != nil && comment.memberID == viewer)
                }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            if error is URLError { return .failed(message: L08LiveFail.offline) }
            return .failed(message: "club.community.loadError")
        }
    }

    func sendComment(clubID: String, postID: String, text: String, again: Bool) async -> L08TalkWrite {
        guard let post: ClubCommunityPost = Self.talkPost(postID) else { return .notSent }
        return await talkWrite(.comment(text.trimmingCharacters(in: .whitespacesAndNewlines)), clubID: clubID, post: post, comment: nil, again: again)
    }

    func deleteComment(clubID: String, postID: String, commentID: String) async -> L08TalkWrite {
        guard let post: ClubCommunityPost = Self.talkPost(postID),
              let id = Int(commentID), id > 0, let postNumber = Int(postID),
              let comment: ClubCommunityComment = try? ClubCommunityComment(json: ["id": id, "postId": postNumber]) else { return .notSent }
        return await talkWrite(.deleteComment, clubID: clubID, post: post, comment: comment)
    }

    func postThemes() async -> CheinLoad<[L08TalkTheme]> {
        guard let session, let load = session.clubPostRefLoader else { return .empty }
        let scope: String = talkScope
        do {
            let options: [ClubPostRefOption] = try await load()
            guard talkScope == scope else { return .failed(message: "club.community.loadError") }
            let rows: [L08TalkTheme] = options.map { (option: ClubPostRefOption) -> L08TalkTheme in
                L08TalkTheme(refType: option.refType, refID: option.refID, title: option.title, subtitle: option.subtitle)
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: "club.community.loadError")
        }
    }

    func uploadPicture(clubID: String, image: Data) async -> L08TalkPicture {
        guard let session else { return .failed }
        guard talkSignedIn else { return .signedOut }
        guard let id = Int(clubID), id > 0, picturesOpen(clubID: clubID),
              let approval: ClubPostImageUploadApproval = session.selectClubPostImageUploadApproval(clubID: id),
              let context: ClubPostImageUploadContext = session.currentClubPostImageUploadContext(clubID: id, postID: nil) else { return .failed }
        guard let selected: RetainedSelectedImage = Self.talkJPEG(image, maximumBytes: approval.maximumBytesPerImage) else { return .refused }
        let uploader: any ClubPostImageUploading = session.makeClubPostImagePickerContext().makeUploaderForClub(id, nil)
        do {
            let uploaded: ClubPostUploadedImage = try await uploader.upload(selected, attemptID: UUID(), context: context)
            guard let reference: String = uploader.permittedReference(uploaded, for: context) else { return .failed }
            return .uploaded(url: reference)
        } catch let failure as ClubPostImageUploadFailure {
            switch failure {
            case .reviewPending: return .underReview
            case .reviewRejected, .invalidImage, .limitReached: return .refused
            case .changedContext: return talkSignedIn ? .failed : .signedOut
            case .notConfigured, .invalidResponse, .outcomeUnknown, .alreadyAttempted: return .failed
            }
        } catch {
            return .failed
        }
    }

    func publishPost(clubID: String, draft: L08TalkDraft, again: Bool) async -> L08TalkWrite {
        let ref: ClubPostRefOption? = draft.theme.map { (theme: L08TalkTheme) -> ClubPostRefOption in
            ClubPostRefOption(refType: theme.refType, refID: theme.refID, title: theme.title, subtitle: theme.subtitle)
        }
        let operation: ClubCommunityOperation = .create(content: draft.text.trimmingCharacters(in: .whitespacesAndNewlines), images: draft.pictures,
                                                        notice: false, ref: ref)
        return await talkWrite(operation, clubID: clubID, post: nil, comment: nil, again: again)
    }

    /// A post the evidence read looks up by id (it must be on the club's first page).
    private static func talkPost(_ postID: String) -> ClubCommunityPost? {
        guard let id = Int(postID), id > 0 else { return nil }
        return try? ClubCommunityPost(json: ["id": id])
    }

    /// One write: fresh evidence, prepare, confirm. A lost answer stays locked in the coordinator's journal until the
    /// person chose to send once more (`again`); a repeatable write (like, repost, delete) ends with the fresh read.
    private func talkWrite(_ operation: ClubCommunityOperation, clubID: String, post: ClubCommunityPost?,
                           comment: ClubCommunityComment?, again: Bool = false) async -> L08TalkWrite {
        guard let session else { return .notSent }
        guard talkSignedIn else { return .signedOut }
        guard let id = Int(clubID), id > 0 else { return .notSent }
        let context: ClubCommunityContext = session.clubCommunityContext
        guard let coordinator: ClubCommunityCoordinator = context.coordinator, coordinator.permitsInjectedWrites else { return .notSent }
        let review: ClubCommunityReview
        do {
            let community: ClubCommunitySession = try context.currentSession()
            let evidence: ClubCommunityEvidence = try await context.evidence(id, post, comment)
            guard try context.currentSession() == community else { return .notSent }
            if again { try coordinator.releaseAfterPersonConfirmed(for: evidence) } else { try coordinator.releaseRepeatableLock(for: evidence) }
            review = try await coordinator.prepare(operation, evidence: evidence)
            guard try context.currentSession() == community else {
                coordinator.cancel()
                return .notSent
            }
        } catch let failure as ClubCommunityFailure {
            return failure == .locked ? .unconfirmed : .notSent
        } catch {
            return .notSent
        }
        do {
            try await coordinator.confirm(review)
            return .done
        } catch let failure as ClubCommunityFailure {
            switch failure {
            case .rejected(let code): return code == 401 ? .signedOut : .refused
            case .unknown, .locked: return .unconfirmed
            case .invalid, .unavailable, .stale, .forbidden: return coordinator.outcome == .unknownLocked ? .unconfirmed : .notSent
            }
        } catch {
            return coordinator.outcome == .unknownLocked ? .unconfirmed : .notSent
        }
    }

    /// Any picked image as a JPEG without metadata, at most 2048 px on its long side and within the upload's limit.
    static func talkJPEG(_ data: Data, maximumBytes: Int) -> RetainedSelectedImage? {
        guard let image = UIImage(data: data) else { return nil }
        let size: CGSize = image.size
        guard size.width >= 1, size.height >= 1 else { return nil }
        let longSide: CGFloat = max(size.width, size.height)
        let scale: CGFloat = min(1, 2048 / longSide)
        let width: Int = max(1, Int((size.width * scale).rounded(.down)))
        let height: Int = max(1, Int((size.height * scale).rounded(.down)))
        let target = CGSize(width: width, height: height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let output: UIImage = UIGraphicsImageRenderer(size: target, format: format).image { (context: UIGraphicsImageRendererContext) in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        let limit: Int = min(maximumBytes, RetainedSelectedImage.maximumBytes)
        for quality in [0.86, 0.7, 0.5] as [CGFloat] {
            if let bytes: Data = output.jpegData(compressionQuality: quality), bytes.count <= limit {
                return try? RetainedSelectedImage(jpeg: bytes, width: width, height: height)
            }
        }
        return nil
    }
}
