import AVFoundation
import CheinDesign
import CheinRoute
import Foundation
import L15Account
import SwiftUI
import UIKit

/// Live data for L15Account part a: follow-list (关注 / 粉丝), the own profile (个人主页), profile-edit (个人资料)
/// and the participant pages (参与人信息). Each read and write goes through the same Core reader / coordinator the
/// old screens used (`ProfileFollowListView`, `SocialPublicProfileView`, `ProfileEditView`, `ProfileParticipantsView`).
@MainActor final class L15AccountProfileLive: L15AccountProfileData {
    private weak var session: AppSession?
    /// One retained flow per tab, so 加载更多 continues from the server cursor.
    private var followFlows: [ProfileFollowListKind: ProfileFollowListFlow] = [:]
    private var followAccountID: Int?
    /// Profile photo uploads (头像 / 探索作品 / 联系二维码): one editor model owns the upload scope, the staged
    /// replacements and the save that carries them, exactly as `ProfileEditView` + `ProfileAvatarDraftSection` do.
    private var media: ProfileEditModel?
    private var mediaAccountID: Int?
    private var pendingPhotos: [String: L15APendingPhoto] = [:]
    /// JPEG previews of staged uploads, keyed by the staged replacement id.
    private var stagedPreviews: [UUID: Data] = [:]
    /// The profile read, save or upload that runs now; the next one waits for it (`inOrder`).
    private var profileWork: Task<Void, Never>?
    /// The photo being sent. Closing its flow now would leave an open upload that refuses every later photo.
    private var uploadingPhotoID: String?
    /// A new participant whose answer never came: 重试保存 sends exactly this request again.
    private var openCreate: L15AOpenCreate?
    /// A read that failed without a network path says so: 个人资料 and 参与人信息 have a page of their own for it.
    private let path = L09DirectorPath()

    init(session: AppSession) {
        self.session = session
    }

    private var readFailure: String { path.offline ? "offline" : "load" }

    var isSignedIn: Bool {
        guard let session else { return false }
        return session.isSignedIn
    }

    private var accountID: Int? {
        guard let id = session?.account?.id, id > 0 else { return nil }
        return id
    }

    // MARK: 手机号

    func phoneLinkOffered() async -> Bool {
        guard let session else { return false }
        return await session.phoneLinkOffered()
    }

    func phoneLinkForm(finish: @escaping (CheinPhoneLinkResult) -> Void) -> AnyView? {
        guard let session, accountID != nil, session.phoneLinkFlow.isAvailable else { return nil }
        return AnyView(ProfilePhoneLinkSheet(flow: session.phoneLinkFlow, finish: finish))
    }

    // MARK: 关注 / 粉丝

    func followPage(followers: Bool, more: Bool) async -> CheinLoad<L15AFollowPage> {
        guard let session, let owner = accountID else { return .failed(message: "signed-out") }
        if followAccountID != owner {
            for flow in followFlows.values { flow.retire() }
            followFlows = [:]
            followAccountID = owner
        }
        let kind: ProfileFollowListKind = followers ? .followers : .following
        let flow: ProfileFollowListFlow
        if more, let retained = followFlows[kind], retained.hasLoaded {
            flow = retained
            // After a failed page `more()` starts nothing; only `retry()` reads that page again.
            if let task = flow.canRetry ? flow.retry() : flow.more() { await task.value }
        } else {
            followFlows[kind]?.retire()
            flow = session.makeProfileFollowListFlow(initialKind: kind)
            followFlows[kind] = flow
            guard flow.isConfigured else { return .failed(message: "unavailable") }
            if let task = flow.appear(foreground: true) { await task.value }
        }
        if flow.error != nil || !flow.hasLoaded { return .failed(message: "load") }
        let rows: [L15APerson] = flow.rows.map { member in
            L15APerson(id: String(member.id), name: Self.trimmed(member.nickname) ?? "",
                       avatarURL: Self.trimmed(member.avatar), followed: member.isFollow)
        }
        if rows.isEmpty { return .empty }
        return .loaded(L15AFollowPage(rows: rows, hasMore: flow.hasMore))
    }

    func setFollow(memberID: String, follow: Bool) async -> L15AWriteResult {
        guard let session, accountID != nil else { return .signedOut }
        guard let id = Int(memberID), id > 0 else { return .notSent }
        let coordinator: SocialActionCoordinator = session.socialActionCoordinator
        let identity: SocialAccountIdentity = coordinator.identity
        guard identity.accountID != nil else { return .signedOut }
        let target: SocialActionTarget = .member(id)
        let review: SocialActionReview
        do {
            review = try await coordinator.prepare(.toggleFollow, target: target, ownerID: UUID(), expectedIdentity: identity)
        } catch {
            return coordinator.identity == identity ? .notSent : .signedOut
        }
        // The toggle flips the server state; if it already matches, do not send anything.
        if let current = review.snapshot.profile?.isFollowed, current == follow {
            coordinator.cancel(review)
            return .done
        }
        guard coordinator.identity == identity else {
            coordinator.cancel(review)
            return .signedOut
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: target) {
        case .acknowledged(let receipt):
            if let followed = receipt.followed, followed != follow { return .unknown }
            return .done
        case .notSent:
            return .notSent
        case .rejected:
            return .rejected(message: nil)
        default:
            return .unknown
        }
    }

    // MARK: 个人主页 (self)

    func selfProfile() async -> CheinLoad<L15ASelfProfile> {
        guard let session, let owner = accountID else { return .failed(message: "signed-out") }
        let reader: SocialAccountSessionReader = session.socialAccountReader
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        do {
            let profile: SocialPublicProfile = try await reader.publicProfile(memberID: owner)
            guard profile.id == owner, accountID == owner else { return .failed(message: "changed") }
            let value = L15ASelfProfile(
                id: String(profile.id),
                name: Self.trimmed(profile.nickname) ?? "",
                avatarURL: Self.trimmed(profile.avatar),
                intro: Self.trimmed(profile.introduction) ?? "",
                level: profile.level,
                city: Self.trimmed(profile.city),
                following: profile.following,
                followers: profile.followers,
                likes: profile.likes,
                interests: profile.interests.map { $0.name }
            )
            return .loaded(value)
        } catch {
            return .failed(message: "load")
        }
    }

    /// The growth reads 我的 takes its level from (`L01FrameLive.l01Profile`), in the same order. Without them there is no
    /// level: the profile's `levelId` counts something else.
    func explorationLevel() async -> Int? {
        guard let session, let owner = accountID else { return nil }
        let reader = session.growthCenterReader
        guard reader.isAuthenticated, let overview = try? await reader.overview(), accountID == owner else { return nil }
        return GrowthCenterFormatting.nonnegative(overview.center.value?.level ?? overview.progress.value?.level)
    }

    func selfPosts() async -> CheinLoad<[L15APost]> {
        guard let session, let owner = accountID else { return .failed(message: "signed-out") }
        let accountReader: SocialAccountSessionReader = session.socialAccountReader
        let squareReader = session.squareReader
        let controller = ProfileAuthorPostsRefreshController()
        await controller.refresh(memberID: owner, accountReader: accountReader, squareReader: squareReader)
        if controller.error != nil { return .failed(message: "load") }
        let context = ProfileAuthorPostsContext(memberID: owner, accountReader: accountReader, squareReader: squareReader)
        let posts: [SquarePost] = controller.visibleRows(for: context)
        let rows: [L15APost] = posts.map { post in
            let place: String? = Self.trimmed(post.clubName) ?? Self.trimmed(post.address)
            return L15APost(id: String(post.id), whereWhen: L15APost.line(place: place, created: post.createTime),
                            text: post.contents ?? "", pictureURL: post.images.first)
        }
        if rows.isEmpty { return .empty }
        return .loaded(rows)
    }

    /// MP cy/profile `loadMyClubPosts` (`api/club/post/feed`, author = me): the request of the old own profile.
    func selfClubPosts() async -> [L15APost]? {
        guard let session, let owner = accountID, let token = session.token, AuthRequestBuilder.isValidToken(token),
              let base = session.regionalConfiguration?.apiConfiguration?.baseURL,
              let request = try? AccountPublishMPContract.ownClubPostsRequest(baseURL: base, token: token),
              let (data, status) = try? await session.runtimeHTTPTransport.send(request),
              (200..<300).contains(status), accountID == owner else { return nil }
        let posts: [AccountPublishMPContract.ClubFeedPost] = AccountPublishMPContract.ownClubPosts(from: data)
        return posts.compactMap { (post: AccountPublishMPContract.ClubFeedPost) -> L15APost? in
            // Without its club a post has no page to open.
            guard let id = post.id, id > 0, let club = post.clubID, club > 0 else { return nil }
            let when: CheinCopy = L15APost.line(place: nil, created: post.createTime)
            let line = CheinCopy(zh: when.zh.isEmpty ? "俱乐部" : "俱乐部 · " + when.zh,
                                 en: when.en.isEmpty ? "Club" : "Club · " + when.en)
            let picture: String? = post.images.first { $0.hasPrefix("https://") }
            return L15APost(id: String(id), whereWhen: line, text: post.content, pictureURL: picture, clubID: club)
        }
    }

    // MARK: 个人资料

    /// Profile reads, saves and uploads share one coordinator, and a page can be left or opened again while one of
    /// them runs. So each runs to its end (a cancelled upload or save counts as unknown, and Core then refuses every
    /// later one), and the next one starts after it.
    private func inOrder<Value: Sendable>(_ work: @escaping @MainActor () async -> Value) async -> Value {
        let before = profileWork
        let task = Task { @MainActor () async -> Value in
            await before?.value
            return await work()
        }
        profileWork = Task { @MainActor in _ = await task.value }
        return await task.value
    }

    func editableProfile() async -> CheinLoad<L15AEditableProfile> {
        await inOrder { await self.readProfile() }
    }

    private func readProfile() async -> CheinLoad<L15AEditableProfile> {
        guard let session, accountID != nil else { return .failed(message: "signed-out") }
        let coordinator: ProfileEditCoordinator = session.profileEditCoordinator
        guard coordinator.isConfigured else { return .failed(message: "unavailable") }
        let open: Bool = coordinator.isLocked
        let fresh: Bool = await coordinator.load()
        if open, !coordinator.isLocked, coordinator.messageKey != "profile.edit.saveFailed" {
            // This read shows the save whose answer never came: its photos are saved and wait no longer.
            retireMedia()
        }
        guard fresh, let snapshot = coordinator.snapshot, snapshot.id == accountID else { return .failed(message: readFailure) }
        let phone: String
        switch snapshot.phoneDisplay {
        case .masked(let value): phone = value
        case .unbound, .unavailable: phone = ""
        }
        let ids: [Int] = ProfilePreferenceRemoval.parse(snapshot.tagIds) ?? []
        let preferences: [L15APreference] = ids.compactMap { id in
            guard let name = snapshot.preferenceNames[id] else { return nil }
            return L15APreference(id: id, name: name)
        }
        // The server joins them with ";" (`ProfileCasePortfolio`): split by "," two pictures were one broken address.
        let pictures: [String] = Self.workPictures(snapshot)
        if let model = media, mediaAccountID == accountID,
           model.draft.casePictureSubset?.matches(source: snapshot.casePics) == false {
            // The saved pictures changed since: the positions chosen before would name others.
            model.draft.casePictureSubset = nil
        }
        let value = L15AEditableProfile(
            name: snapshot.nickname,
            intro: snapshot.introduction,
            avatarURL: Self.trimmed(snapshot.avatar),
            maskedPhone: phone,
            hasContactQR: !snapshot.wechat.trimmingCharacters(in: .whitespaces).isEmpty,
            workPictureURLs: pictures,
            preferences: preferences,
            contactQRURL: Self.trimmed(snapshot.wechat)
        )
        return .loaded(value)
    }

    private static func workPictures(_ snapshot: ProfileEditSnapshot) -> [String] {
        ProfileCasePortfolio(casePics: snapshot.casePics).images
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    func preferenceOptions() async -> [L15APreference] {
        guard let session else { return [] }
        guard let values = try? await session.discoveryCategories(type: 1) else { return [] }
        return values.filter { $0.id > 0 }.map { L15APreference(id: $0.id, name: $0.name) }
    }

    func saveProfile(name: String, intro: String, preferenceIDs: [Int]?) async -> L15AWriteResult {
        await inOrder { await self.sendProfile(name: name, intro: intro, preferenceIDs: preferenceIDs) }
    }

    private func sendProfile(name: String, intro: String, preferenceIDs: [Int]?) async -> L15AWriteResult {
        guard let session, accountID != nil else { return .signedOut }
        if session.profileEditCoordinator.isLocked {
            // 重试保存 after an unknown answer: only a fresh read can tell. If it shows the save, that one is done (with
            // its photos), and what was typed since is saved now. If not, the waiting photos and removals go out again.
            _ = await session.profileEditCoordinator.load(resendsPhotos: true)
            guard !session.profileEditCoordinator.isLocked else { return .unknown }
            if session.profileEditCoordinator.messageKey != "profile.edit.saveFailed" {
                retireMedia()
            } else if let model = media, !Self.stillFits(model.draft, session.profileEditCoordinator.snapshot) {
                // The profile changed elsewhere: Core refuses these photos at every try, so the page asks for them again.
                retireMedia()
                return .notSent
            }
        }
        if let model = media, mediaAccountID == accountID,
           !model.draft.stagedUploads.isEmpty || Self.removesPhotos(model.draft) {
            return await saveWithPhotos(model: model, name: name, intro: intro, preferenceIDs: preferenceIDs)
        }
        let coordinator: ProfileEditCoordinator = session.profileEditCoordinator
        guard coordinator.isConfigured else { return .notSent }
        if coordinator.snapshot == nil {
            let loaded: Bool = await coordinator.load()
            guard loaded else { return .notSent }
        }
        if coordinator.isLocked { return .unknown }
        let draft = ProfileEditDraft(name: name, introduction: intro, routePreferenceIDs: preferenceIDs)
        await coordinator.prepare(draft)
        guard let confirmation = coordinator.confirmation else {
            if coordinator.messageKey == "profile.edit.unchanged" { return .done }
            if coordinator.messageKey == "profile.edit.nameRequired" {
                return .rejected(message: nil)
            }
            return .notSent
        }
        let saved: ProfileSavedReturn? = await coordinator.save(confirmation)
        let key: String? = coordinator.messageKey
        let remote: String? = coordinator.remoteMessage
        coordinator.leaveScreen()
        if saved != nil { return .done }
        switch key {
        case "profile.edit.saved":
            return .done
        case "profile.edit.nicknameTaken":
            return .nameRefused(taken: true, message: remote)
        case "profile.edit.nicknameInvalid":
            return .nameRefused(taken: false, message: remote)
        case "profile.edit.rejected":
            return .rejected(message: remote)
        case "profile.edit.notSent", "profile.edit.changed", "profile.edit.loadFailed":
            return .notSent
        default:
            return coordinator.isLocked ? .unknown : .notSent
        }
    }

    // MARK: 昵称

    /// Core gives the reader only while the app holds a nickname read approval for this member.
    var checksNicknames: Bool {
        session?.profileNicknameReader?.isConfigured == true
    }

    func checkNickname(_ name: String) async -> L15ANicknameCheck {
        guard let reader = session?.profileNicknameReader else { return .failed }
        do {
            switch try await reader.check(name) {
            case .available: return .available
            case .taken: return .taken
            case .invalid: return .invalid
            }
        } catch {
            return .failed
        }
    }

    /// The server gives one name for each cursor; three make a batch, as in the old editor.
    func nicknameSuggestions(for name: String, after cursor: Int?) async -> L15ANicknameSuggestions? {
        guard let reader = session?.profileNicknameReader else { return nil }
        var names: [String] = []
        var next: Int? = cursor
        for _ in 0..<3 {
            guard let offer = try? await reader.suggest(name, cursor: next) else { break }
            if !names.contains(offer.nickname) { names.append(offer.nickname) }
            next = offer.cursor
            if next == nil { break }
        }
        return names.isEmpty ? nil : L15ANicknameSuggestions(names: names, cursor: next)
    }

    // MARK: 头像 / 探索作品 / 联系二维码 uploads

    func pickPhoto(kind: L15AMediaKind) async -> L15APickResult {
        // The row that asks for a picture stands in a menu that is still closing: the picker opens after it (QA-575).
        await CheinSystemPopupGate.closed()
        guard let session, accountID != nil else { return .signedOut }
        guard let dependencies: ProfileAvatarDependencies = session.profileAvatarDependencies,
              let host: RetainedImagePickerHost = dependencies.pickerHost else { return .unavailable }
        return await pick(kind, with: dependencies) { permitted in
            try await host.makePicker(selectionApproval: permitted).select()
        }
    }

    var avatarCameraOffered: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    /// The avatar from the camera: the same upload, crop and save as a picture from the library.
    func takeAvatarPhoto() async -> L15APickResult {
        await CheinSystemPopupGate.closed()
        guard let session, accountID != nil else { return .signedOut }
        guard avatarCameraOffered, let dependencies: ProfileAvatarDependencies = session.profileAvatarDependencies,
              let host: RetainedImagePickerHost = dependencies.pickerHost else { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            // The app's own question first, as before every other camera.
            guard await CYPermissionSystemPrompt.precede(.camera) else { return .cancelled }
            guard await AVCaptureDevice.requestAccess(for: .video) else { return .cameraOff }
        default:
            return .cameraOff
        }
        let camera = L15AAvatarCamera()
        return await pick(.avatar, with: dependencies) { permitted in
            try await camera.take(over: host, permitted: permitted)
        }
    }

    /// One choice from the library or the camera (`choose`), kept until it is uploaded or given up.
    private func pick(_ kind: L15AMediaKind, with dependencies: ProfileAvatarDependencies,
                      choose: @MainActor (@escaping () -> Bool) async throws -> RetainedSelectedImage?) async -> L15APickResult {
        guard let model: ProfileEditModel = await mediaModel() else { return .unavailable }
        let coreKind: ProfileMediaKind = Self.coreKind(kind)
        guard let target: ProfileAvatarTarget = model.mediaTarget(source: dependencies.source, kind: coreKind),
              dependencies.source.permitsPicker(target.scope) else { return .unavailable }
        let box = L15AStagedBox()
        let flow = ProfileAvatarFlow(
            target: target, source: dependencies.source, journal: dependencies.journal,
            currentSnapshot: { [weak model] in
                guard let model, !model.busy, !model.coordinator.isBusy else { return nil }
                return model.coordinator.snapshot
            },
            currentDraft: { [weak model] in model?.draft },
            currentRevision: { [weak model] in model?.avatarDraftRevision ?? 0 },
            ownerCurrent: { [weak model] in model?.ownsAvatarScope(target.scope) == true },
            kind: coreKind,
            apply: { [weak model] replacement in
                box.id = replacement.id
                model?.stageMedia(replacement, kind: coreKind, preview: nil)
            })
        guard let pickID: UUID = flow.beginPicking() else {
            flow.close()
            return .unavailable
        }
        let source: ProfileAvatarUploadClient = dependencies.source
        let permitted: () -> Bool = { [weak flow] in
            guard let flow else { return false }
            return flow.ownsTarget && source.permitsPicker(flow.target.scope)
        }
        let image: RetainedSelectedImage?
        do {
            image = try await choose(permitted)
        } catch {
            flow.endPicking(pickID)
            flow.close()
            return .unavailable
        }
        flow.endPicking(pickID)
        guard let image else {
            flow.close()
            return .cancelled
        }
        guard flow.ownsTarget else {
            flow.close()
            return .unavailable
        }
        let id: String = UUID().uuidString
        pendingPhotos[id] = L15APendingPhoto(flow: flow, image: image, kind: coreKind, box: box)
        return .picked(L15APickedPhoto(id: id, kind: kind, jpeg: image.jpeg, width: image.width, height: image.height))
    }

    func uploadPhoto(id: String, crop: L15ACrop?) async -> L15AWriteResult {
        await inOrder { () async -> L15AWriteResult in
            self.uploadingPhotoID = id
            defer { self.uploadingPhotoID = nil }
            return await self.sendPhoto(id: id, crop: crop)
        }
    }

    private func sendPhoto(id: String, crop: L15ACrop?) async -> L15AWriteResult {
        guard session != nil, accountID != nil else { return .signedOut }
        guard let item: L15APendingPhoto = pendingPhotos[id] else { return .notSent }
        let flow: ProfileAvatarFlow = item.flow
        var image: RetainedSelectedImage = item.image
        if item.kind == .avatar {
            // Same 1:1 crop the old editor drew (MerchantImageCropRect .logo → MerchantImageCropRenderer).
            let value: L15ACrop = crop ?? .centred
            let horizontal: Double = min(1, max(0, value.horizontal.isFinite ? value.horizontal : 0.5))
            let vertical: Double = min(1, max(0, value.vertical.isFinite ? value.vertical : 0.5))
            let zoom: Double = min(4, max(1, value.zoom.isFinite ? value.zoom : 1))
            guard let rect = try? MerchantImageCropRect(sourceWidth: image.width, sourceHeight: image.height, aspect: .logo,
                                                        horizontal: horizontal, vertical: vertical, zoom: zoom),
                  let rendered = try? MerchantImageCropRenderer.render(image, rect: rect),
                  rendered.width == rendered.height else { return .notSent }
            image = rendered
        }
        flow.prepare(image)
        guard let review: ProfileAvatarFlow.Review = flow.review else {
            if flow.state == .unknown {
                dropPhoto(id)
                return .unknown
            }
            return .notSent
        }
        await flow.confirm(review)
        switch flow.state {
        case .uploaded:
            break
        case .failed:
            // Not sent or refused; the journal allows choosing this photo again.
            return .notSent
        case .unknown:
            dropPhoto(id)
            return .unknown
        default:
            dropPhoto(id)
            return .notSent
        }
        flow.stage()
        guard flow.state == .staged, let stagedID: UUID = item.box.id else {
            dropPhoto(id)
            return .unknown
        }
        stagedPreviews[stagedID] = image.jpeg
        dropPhoto(id)
        return .done
    }

    func cancelPhoto(id: String) {
        guard uploadingPhotoID != id else { return }
        dropPhoto(id)
    }

    func stagedPhotos() -> L15AStagedPhotos {
        guard let model = media, let owner = accountID, mediaAccountID == owner else { return .none }
        let draft: ProfileEditDraft = model.draft
        let avatar: Data? = draft.avatarReplacement.map { stagedPreviews[$0.id] ?? Data() }
        let works: [Data] = draft.addedCasePictures.map { stagedPreviews[$0.id] ?? Data() }
        let qr: Data? = draft.contactQRReplacement.map { stagedPreviews[$0.id] ?? Data() }
        return L15AStagedPhotos(avatar: avatar, workPictures: works, contactQR: qr,
                                keptWorkPictures: draft.casePictureSubset?.retainedIndices,
                                removesContactQR: draft.removesContactQR)
    }

    private static func removesPhotos(_ draft: ProfileEditDraft) -> Bool {
        draft.removesContactQR || draft.casePictureSubset != nil
    }

    /// The waiting photos and removals were made for this profile.
    private static func stillFits(_ draft: ProfileEditDraft, _ snapshot: ProfileEditSnapshot?) -> Bool {
        guard let snapshot else { return false }
        let profile: String = ProfileAvatarExact.snapshot(snapshot)
        return draft.stagedUploads.allSatisfy { $0.receipt.target.snapshotHash == profile }
            && draft.casePictureSubset?.matches(source: snapshot.casePics) != false
    }

    func stageWorkPictures(shown: [String], keeping: [Int], uploads: [Int]) async -> L15AWriteResult {
        await inOrder { await self.keepWorkPictures(shown: shown, keeping: keeping, uploads: uploads) }
    }

    private func keepWorkPictures(shown: [String], keeping: [Int], uploads: [Int]) async -> L15AWriteResult {
        guard accountID != nil else { return .signedOut }
        guard let model: ProfileEditModel = await mediaModel(), let snapshot = model.coordinator.snapshot,
              Self.workPictures(snapshot).map(ProfileStoredMedia.stable) == shown.map(ProfileStoredMedia.stable),
              let subset = try? ProfileCasePictureSubset(source: snapshot.casePics, retainedIndices: keeping) else { return .notSent }
        let waiting: [ProfileAvatarReplacement] = model.draft.addedCasePictures
        var next: ProfileEditDraft = model.draft
        // An empty choice is a subset too: unlike `removesCasePictures` it stays bound to the pictures the player saw.
        next.casePictureSubset = subset.hasChanges ? subset : nil
        for (index, picture) in waiting.enumerated() where !uploads.contains(index) {
            next = next.removingAddedCasePicture(id: picture.id)
        }
        model.draft = next
        return .done
    }

    func stageContactQRRemoval() async -> L15AWriteResult {
        await inOrder { await self.dropContactQR() }
    }

    private func dropContactQR() async -> L15AWriteResult {
        guard accountID != nil else { return .signedOut }
        guard let model: ProfileEditModel = await mediaModel(), let snapshot = model.coordinator.snapshot else { return .notSent }
        var next: ProfileEditDraft = model.draft.removingContactQRReplacement()
        next.removesContactQR = !snapshot.wechat.isEmpty
        model.draft = next
        return .done
    }

    func discardStagedPhotos() {
        guard uploadingPhotoID == nil else { return }
        retireMedia()
    }

    /// The editor model that owns upload scopes for the signed-in viewer; a new one after each save or sign-in change.
    private func mediaModel() async -> ProfileEditModel? {
        guard let session, let owner = accountID else { return nil }
        let coordinator: ProfileEditCoordinator = session.profileEditCoordinator
        guard coordinator.isConfigured else { return nil }
        if let model = media, mediaAccountID == owner, coordinator.identity?.accountID == owner,
           coordinator.snapshot?.id == owner, !model.busy {
            return model
        }
        retireMedia()
        let model = ProfileEditModel(coordinator: coordinator)
        await model.resetAndLoad()
        guard accountID == owner, coordinator.snapshot?.id == owner, !model.busy else { return nil }
        media = model
        mediaAccountID = owner
        return model
    }

    private func dropPhoto(_ id: String) {
        guard let item = pendingPhotos[id] else { return }
        item.flow.close()
        pendingPhotos[id] = nil
    }

    private func retireMedia() {
        for item in pendingPhotos.values { item.flow.close() }
        pendingPhotos = [:]
        stagedPreviews = [:]
        media?.retireAvatar()
        media = nil
        mediaAccountID = nil
    }

    /// Save through the editor model, so the staged uploads pass the same validity fences as in `ProfileEditView`.
    private func saveWithPhotos(model: ProfileEditModel, name: String, intro: String, preferenceIDs: [Int]?) async -> L15AWriteResult {
        let coordinator: ProfileEditCoordinator = model.coordinator
        if coordinator.isLocked { return .unknown }
        let base: ProfileEditDraft = model.draft
        let next: ProfileEditDraft = ProfileEditDraft(
            name: name, introduction: intro, routePreferenceIDs: preferenceIDs,
            avatarReplacement: base.avatarReplacement, caseIntroduction: base.caseIntroduction,
            removesContactQR: base.removesContactQR, removesCasePictures: base.removesCasePictures,
            casePictureSubset: base.casePictureSubset
        ).carryingUploads(of: base)
        model.draft = next
        await model.prepare()
        guard let confirmation: ProfileEditConfirmation = model.confirmation else {
            switch coordinator.messageKey {
            case "profile.edit.unchanged":
                return .done
            case "profile.edit.nameRequired":
                return .rejected(message: nil)
            default:
                return coordinator.isLocked ? .unknown : .notSent
            }
        }
        _ = await model.save(confirmation)
        let key: String? = coordinator.messageKey
        let remote: String? = coordinator.remoteMessage
        switch key {
        case "profile.edit.saved":
            coordinator.leaveScreen()
            retireMedia()
            return .done
        case "profile.edit.nicknameTaken":
            return .nameRefused(taken: true, message: remote)
        case "profile.edit.nicknameInvalid":
            return .nameRefused(taken: false, message: remote)
        case "profile.edit.rejected":
            return .rejected(message: remote)
        case "profile.edit.notSent", "profile.edit.changed", "profile.edit.loadFailed":
            return .notSent
        default:
            return coordinator.isLocked ? .unknown : .notSent
        }
    }

    private static func coreKind(_ kind: L15AMediaKind) -> ProfileMediaKind {
        switch kind {
        case .avatar: return .avatar
        case .workPicture: return .casePicture
        case .contactQR: return .contactQR
        }
    }

    // MARK: 参与人信息

    func participants() async -> CheinLoad<[L15AParticipant]> {
        guard let session, accountID != nil else { return .failed(message: "signed-out") }
        let reader = session.participantReader
        guard reader.isConfigured, reader.identity != nil else { return .failed(message: "unavailable") }
        do {
            let rows: [ProfileParticipant] = try await reader.profileParticipants()
            if rows.isEmpty { return .empty }
            return .loaded(rows.map { Self.participant($0) })
        } catch {
            return .failed(message: "load")
        }
    }

    func participant(id: String) async -> CheinLoad<L15AParticipant> {
        guard let session, accountID != nil else { return .failed(message: "signed-out") }
        guard let value = Int(id), value > 0 else { return .failed(message: "missing") }
        let reader = session.participantReader
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        do {
            let row: ProfileParticipant = try await reader.profileParticipant(id: value)
            return .loaded(Self.participant(row))
        } catch {
            // Deleted on another device: 这位参与人已不存在, not a failure that 重新加载 could repair.
            if Self.isGone(error) { return .empty }
            return .failed(message: readFailure)
        }
    }

    /// A participant write runs to its end also when the page is left: Core counts a cancelled one as unknown and
    /// then takes no other participant change from this account.
    private func toTheEnd(_ work: @escaping @MainActor () async -> L15AWriteResult) async -> L15AWriteResult {
        let task = Task { @MainActor () async -> L15AWriteResult in await work() }
        return await task.value
    }

    func saveParticipant(id: String?, name: String, phone: String) async -> L15AWriteResult {
        await toTheEnd { await self.sendParticipant(id: id, name: name, phone: phone) }
    }

    private func sendParticipant(id: String?, name: String, phone: String) async -> L15AWriteResult {
        guard let session, accountID != nil else { return .signedOut }
        let coordinator: ParticipantMutationCoordinator = session.participantCoordinator
        let owner = coordinator.identity
        let settled: Bool = await settleLostWrite(coordinator)
        guard coordinator.identity == owner else { return .signedOut }
        if id == nil, let open = openCreate, open.name == name, open.phone == phone,
           coordinator.canRetryOriginalCreate(open.original) {
            // 重试保存 after an unknown answer: the same request with its own id, so the server never adds two.
            return outcome(of: await coordinator.retryOriginalCreate(open.original), coordinator)
        }
        var draft: ParticipantFormDraft
        if let id {
            guard let value = Int(id), value > 0 else { return .notSent }
            // Hidden address / default metadata comes from a fresh detail read, as in ParticipantFormView.
            do {
                let detail: ProfileParticipant = try await session.participantReader.profileParticipant(id: value)
                draft = ParticipantFormDraft(detail: detail)
            } catch {
                if case .outcomeUnknown = coordinator.state { return .unknown }
                return .notSent
            }
            guard coordinator.identity == owner else { return .signedOut }
        } else {
            draft = ParticipantFormDraft()
        }
        draft.fullName = name
        draft.mobilePhone = phone
        if draft.validation != nil { return .rejected(message: nil) }
        return await participantWrite(.save(draft), settled: settled)
    }

    func deleteParticipant(id: String) async -> L15AWriteResult {
        guard session != nil, accountID != nil else { return .signedOut }
        guard let value = Int(id), value > 0 else { return .notSent }
        return await toTheEnd { await self.sendDelete(id: value) }
    }

    private func sendDelete(id: Int) async -> L15AWriteResult {
        guard let session else { return .signedOut }
        let coordinator: ParticipantMutationCoordinator = session.participantCoordinator
        let owner = coordinator.identity
        let settled: Bool = await settleLostWrite(coordinator)
        guard coordinator.identity == owner else { return .signedOut }
        return await participantWrite(.delete(id: id), settled: settled)
    }

    /// An earlier participant write without an answer locks the account until the server's state was read. True when
    /// this read settled it. If the lock stays, Core still lets only the same content go out again, under its first id.
    private func settleLostWrite(_ coordinator: ParticipantMutationCoordinator) async -> Bool {
        guard case .outcomeUnknown = coordinator.state else { return false }
        _ = await coordinator.readBackUncertainOutcome()
        if case .outcomeUnknown = coordinator.state { return false }
        return true
    }

    private func participantWrite(_ mutation: ParticipantMutation, settled: Bool) async -> L15AWriteResult {
        guard let session else { return .signedOut }
        let coordinator: ParticipantMutationCoordinator = session.participantCoordinator
        // 重试 of a write that did arrive: the read just showed it, so nothing goes out again.
        if settled, coordinator.readShows(mutation) { return .done }
        guard let identity = coordinator.identity else { return .signedOut }
        let confirmation: ParticipantConfirmation
        do {
            confirmation = try coordinator.prepare(mutation, expectedIdentity: identity)
        } catch let block as ParticipantCoordinatorBlock {
            switch block {
            case .signedOut, .accountChanged: return .signedOut
            case .invalidForm: return .rejected(message: nil)
            case .pendingOperation: return .unknown
            default: return .notSent
            }
        } catch {
            return .notSent
        }
        if case .save(let draft) = mutation, draft.id == nil {
            openCreate = ParticipantOriginalCreateRetry(confirmation: confirmation)
                .map { L15AOpenCreate(original: $0, name: draft.fullName, phone: draft.mobilePhone) }
        }
        return outcome(of: await coordinator.confirm(confirmation), coordinator)
    }

    private func outcome(of action: ParticipantCoordinatorAction,
                         _ coordinator: ParticipantMutationCoordinator) -> L15AWriteResult {
        if case .blocked = action { return .notSent }
        if case .outcomeUnknown = coordinator.state {} else { openCreate = nil }
        switch coordinator.state {
        case .succeeded: return .done
        case .notSent: return .notSent
        case .rejected(let failure): return .rejected(message: failure.message)
        case .outcomeUnknown: return .unknown
        default: return .unknown
        }
    }

    // MARK: helpers

    /// Only an explicit 404 (status or envelope code) says that the row is gone.
    private static func isGone(_ error: Error) -> Bool {
        if let failure = error as? ProfileReadFailure { return failure.httpStatus == 404 || failure.code == 404 }
        if let api = error as? APIError { return api == .httpStatus(404) || api == .businessCode(404) }
        return false
    }

    private static func participant(_ row: ProfileParticipant) -> L15AParticipant {
        L15AParticipant(id: String(row.id), name: row.fullName, phone: row.mobilePhone)
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

/// One picked photo waiting for 选取 / upload.
@MainActor private struct L15APendingPhoto {
    let flow: ProfileAvatarFlow
    let image: RetainedSelectedImage
    let kind: ProfileMediaKind
    let box: L15AStagedBox
}

/// The request of a new participant, with the text it was made from.
private struct L15AOpenCreate {
    let original: ParticipantOriginalCreateRetry
    let name: String
    let phone: String
}

/// Receives the id of the replacement the flow staged into the editor draft.
@MainActor private final class L15AStagedBox {
    var id: UUID?
}

/// The app's system camera (`MerchantEvidenceCameraCapture`) for one avatar, over the page on top. The picture is drawn
/// again before it is used, so it leaves the phone without place, time and device.
@MainActor private final class L15AAvatarCamera {
    private var pending: CheckedContinuation<Data?, Never>?
    private weak var shown: UIViewController?

    func take(over host: RetainedImagePickerHost, permitted: () -> Bool) async throws -> RetainedSelectedImage? {
        guard permitted(), let controller = host.controller, controller.viewIfLoaded?.window != nil,
              let top = RetainedImagePickerHost.presenter(above: controller) else { throw RetainedImageFailure.disabled }
        let bytes: Data? = await withCheckedContinuation { (continuation: CheckedContinuation<Data?, Never>) in
            pending = continuation
            let page = MerchantEvidenceCameraCapture { [weak self] data in self?.finish(data) }
                .ignoresSafeArea()
                // Closed from outside (signed out meanwhile): that is a choice not made, never an open wait.
                .onDisappear { [weak self] in self?.finish(nil) }
            let camera = UIHostingController(rootView: page)
            camera.modalPresentationStyle = .fullScreen
            shown = camera
            top.present(camera, animated: true)
        }
        guard let bytes else { return nil }
        return try RetainedImageSanitizer.sanitize(bytes)
    }

    private func finish(_ data: Data?) {
        guard let waiting = pending else { return }
        pending = nil
        shown?.dismiss(animated: true)
        shown = nil
        waiting.resume(returning: data)
    }
}

@MainActor enum L15AccountProfileLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any L15AccountProfileData).self, L15AccountProfileLive(session: session))
        CheinData.register((any L15AccountMemberData).self, L15AccountMemberLive(session: session))
    }
}

/// Live data for another player's 个人主页 (`member-profile/<id>` → `user-profile`). Every read and write is the
/// one the old `SocialPublicProfileView` made: `api/user/public-info` through `socialAccountReader`, the author's
/// posts through `ProfileAuthorPostsRefreshController`, 发消息 through `socialActionCoordinator` `.startChat`
/// (the old screen's `ProfileIMStartWire` is installed by no host, so the coordinator path is the one that ran),
/// the share link from `PublicContentShareLink.playerProfile`. Follow stays in `L15AccountProfileLive.setFollow`,
/// report and block in `CheinSafetyLive`: the same coordinator and the same UGC safety context as before.
@MainActor final class L15AccountMemberLive: L15AccountMemberData {
    private weak var session: AppSession?
    /// One retained feed per player on screen, so 帖文 continue from the server cursor.
    private var feeds: [Int: ProfileAuthorPostsRefreshController] = [:]
    private var feedsAccountID: Int?

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool {
        guard let session else { return false }
        return session.isSignedIn
    }

    var viewerID: Int? {
        guard let id = session?.account?.id, id > 0 else { return nil }
        return id
    }

    func memberProfile(id: Int) async -> L15AMemberLoad {
        guard let session else { return .failed }
        guard id > 0 else { return .notFound }
        let reader: SocialAccountSessionReader = session.socialAccountReader
        guard reader.isConfigured else { return .failed }
        do {
            let profile: SocialPublicProfile = try await reader.publicProfile(memberID: id)
            guard profile.id == id else { return .failed }
            return .loaded(Self.value(profile))
        } catch {
            return Self.load(error)
        }
    }

    func memberPosts(id: Int, more: Bool) async -> CheinLoad<L15AMemberPosts> {
        guard let session, let viewer = viewerID else { return .failed(message: "signed-out") }
        if feedsAccountID != viewer {
            for feed in feeds.values { feed.retire() }
            feeds = [:]
            feedsAccountID = viewer
        }
        let accountReader: SocialAccountSessionReader = session.socialAccountReader
        let squareReader = session.squareReader
        let controller: ProfileAuthorPostsRefreshController
        if more, let retained = feeds[id] {
            controller = retained
            await controller.loadMore(memberID: id, accountReader: accountReader, squareReader: squareReader)
        } else {
            feeds[id]?.retire()
            controller = ProfileAuthorPostsRefreshController()
            feeds[id] = controller
            await controller.refresh(memberID: id, accountReader: accountReader, squareReader: squareReader)
        }
        if controller.error != nil { return .failed(message: "load") }
        let context = ProfileAuthorPostsContext(memberID: id, accountReader: accountReader, squareReader: squareReader)
        let posts: [SquarePost] = controller.visibleRows(for: context)
        let rows: [L15APost] = posts.map { post in
            let place: String? = Self.trimmed(post.clubName) ?? Self.trimmed(post.address)
            return L15APost(id: String(post.id), whereWhen: L15APost.line(place: place, created: post.createTime),
                            text: post.contents ?? "", pictureURL: post.images.first)
        }
        if rows.isEmpty { return .empty }
        return .loaded(L15AMemberPosts(rows: rows, hasMore: controller.pagination.hasMore))
    }

    func messageOffered(id: Int) -> Bool {
        guard let session, let viewer = viewerID, viewer != id, id > 0 else { return false }
        return session.socialActionCoordinator.identity.accountID != nil
    }

    func startChat(id: Int) async -> L15AChatStart {
        guard let session, viewerID != nil, id > 0 else { return .signedOut }
        let coordinator: SocialActionCoordinator = session.socialActionCoordinator
        let identity: SocialAccountIdentity = coordinator.identity
        guard identity.accountID != nil else { return .signedOut }
        let target: SocialActionTarget = .member(id)
        do {
            let review: SocialActionReview = try await coordinator.prepare(.startChat, target: target, ownerID: UUID(),
                                                                           expectedIdentity: identity)
            guard !Task.isCancelled, coordinator.identity == identity else {
                coordinator.cancel(review)
                return coordinator.identity == identity ? .failed : .signedOut
            }
            await coordinator.confirm(review)
            guard coordinator.identity == identity else { return .signedOut }
            if case .acknowledged(let receipt) = coordinator.state(target: target),
               let conversation = receipt.conversationID, conversation > 0 {
                return .opened(conversationID: conversation)
            }
            return .failed
        } catch {
            return coordinator.identity == identity ? .failed : .signedOut
        }
    }

    func shareURL(id: Int) -> URL? {
        PublicContentShareLink.playerProfile(memberID: id)
    }

    /// `api/user/public-info` → the page's values; nothing invented for what the server left out.
    static func value(_ profile: SocialPublicProfile) -> L15AMemberProfile {
        let badge: L15AMemberBadge?
        switch profile.role {
        case "club": badge = .club
        case "official": badge = .official
        default: badge = nil
        }
        return L15AMemberProfile(
            id: profile.id,
            name: trimmed(profile.nickname),
            avatarURL: trimmed(profile.avatar),
            intro: trimmed(profile.introduction),
            badge: badge,
            city: trimmed(profile.city),
            following: profile.following,
            followers: profile.followers,
            likes: profile.likes,
            published: profile.published,
            interests: profile.interests.map { $0.name },
            workPictureURLs: profile.workImages,
            isFollowed: profile.isFollowed
        )
    }

    /// A refused read: sign-in asked, no such player, or a failure to retry. Only an explicit 404 (status, envelope code
    /// or `SocialAccountFailure`) or `memberUnavailable` means no such player. An answer that cannot be read
    /// (`malformedResponse`) is a failure: no backend contract says an unknown id comes back as success with empty data.
    /// QA-596: for a closed, disabled or unknown member `ApiUmsMemberController.getPublicUserInfo` answers HTTP 200 with
    /// code 500 and one fixed sentence, so that sentence is the only sign.
    static let memberGone = "用户不存在或不可用"

    static func load(_ error: Error) -> L15AMemberLoad {
        if let api = error as? APIError {
            switch api {
            case .unauthorized: return .signedOut
            case .httpStatus(404), .businessCode(404): return .notFound
            default: return .failed
            }
        }
        if let failure = error as? SocialAccountFailure {
            switch failure {
            case .memberUnavailable: return .notFound
            case .rejected(_, memberGone): return .notFound
            case .rejected(let code, _): return code == 401 ? .signedOut : (code == 404 ? .notFound : .failed)
            }
        }
        return .failed
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
