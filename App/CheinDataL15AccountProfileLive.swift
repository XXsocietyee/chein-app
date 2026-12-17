import CheinRoute
import Foundation
import L15Account

/// Live data for L15Account part a: follow-list (关注 / 粉丝), the own profile (个人主页), profile-edit (个人资料)
/// and the participant pages (参与人信息). Each read and write goes through the same Core reader / coordinator the
/// old screens used (`ProfileFollowListView`, `SocialPublicProfileView`, `ProfileEditView`, `ProfileParticipantsView`).
@MainActor final class L15AccountProfileLive: L15AccountProfileData {
    private weak var session: AppSession?
    /// One retained flow per tab, so 加载更多 continues from the server cursor.
    private var followFlows: [ProfileFollowListKind: ProfileFollowListFlow] = [:]
    private var followAccountID: Int?

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool {
        guard let session else { return false }
        return session.isSignedIn
    }

    private var accountID: Int? {
        guard let id = session?.account?.id, id > 0 else { return nil }
        return id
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
            if let task = flow.more() { await task.value }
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
            let date: String = String(post.createTime.prefix(16))
            let place: String? = Self.trimmed(post.clubName) ?? Self.trimmed(post.address)
            let parts: [String] = [place, date.isEmpty ? nil : date].compactMap { $0 }
            return L15APost(id: String(post.id), whereWhen: parts.joined(separator: " · "),
                            text: post.contents ?? "", pictureURL: post.images.first)
        }
        if rows.isEmpty { return .empty }
        return .loaded(rows)
    }

    // MARK: 个人资料

    func editableProfile() async -> CheinLoad<L15AEditableProfile> {
        guard let session, accountID != nil else { return .failed(message: "signed-out") }
        let coordinator: ProfileEditCoordinator = session.profileEditCoordinator
        guard coordinator.isConfigured else { return .failed(message: "unavailable") }
        let fresh: Bool = await coordinator.load()
        guard fresh, let snapshot = coordinator.snapshot, snapshot.id == accountID else { return .failed(message: "load") }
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
        let pictures: [String] = snapshot.casePics.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let value = L15AEditableProfile(
            name: snapshot.nickname,
            intro: snapshot.introduction,
            avatarURL: Self.trimmed(snapshot.avatar),
            maskedPhone: phone,
            hasContactQR: !snapshot.wechat.trimmingCharacters(in: .whitespaces).isEmpty,
            workPictureURLs: pictures,
            preferences: preferences
        )
        return .loaded(value)
    }

    func preferenceOptions() async -> [L15APreference] {
        guard let session else { return [] }
        guard let values = try? await session.discoveryCategories(type: 1) else { return [] }
        return values.filter { $0.id > 0 }.map { L15APreference(id: $0.id, name: $0.name) }
    }

    func saveProfile(name: String, intro: String, preferenceIDs: [Int]?) async -> L15AWriteResult {
        guard let session, accountID != nil else { return .signedOut }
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
        case "profile.edit.rejected", "profile.edit.nicknameTaken", "profile.edit.nicknameInvalid":
            return .rejected(message: remote)
        case "profile.edit.notSent", "profile.edit.changed", "profile.edit.loadFailed":
            return .notSent
        default:
            return coordinator.isLocked ? .unknown : .notSent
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
            return .failed(message: "load")
        }
    }

    func saveParticipant(id: String?, name: String, phone: String) async -> L15AWriteResult {
        guard let session, accountID != nil else { return .signedOut }
        var draft: ParticipantFormDraft
        if let id {
            guard let value = Int(id), value > 0 else { return .notSent }
            // Hidden address / default metadata comes from a fresh detail read, as in ParticipantFormView.
            do {
                let detail: ProfileParticipant = try await session.participantReader.profileParticipant(id: value)
                draft = ParticipantFormDraft(detail: detail)
            } catch {
                return .notSent
            }
        } else {
            draft = ParticipantFormDraft()
        }
        draft.fullName = name
        draft.mobilePhone = phone
        if draft.validation != nil { return .rejected(message: nil) }
        return await participantWrite(.save(draft))
    }

    func deleteParticipant(id: String) async -> L15AWriteResult {
        guard session != nil, accountID != nil else { return .signedOut }
        guard let value = Int(id), value > 0 else { return .notSent }
        return await participantWrite(.delete(id: value))
    }

    private func participantWrite(_ mutation: ParticipantMutation) async -> L15AWriteResult {
        guard let session else { return .signedOut }
        let coordinator: ParticipantMutationCoordinator = session.participantCoordinator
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
        let action: ParticipantCoordinatorAction = await coordinator.confirm(confirmation)
        if case .blocked = action { return .notSent }
        switch coordinator.state {
        case .succeeded: return .done
        case .notSent: return .notSent
        case .rejected(let failure): return .rejected(message: failure.message)
        case .outcomeUnknown: return .unknown
        default: return .unknown
        }
    }

    // MARK: helpers

    private static func participant(_ row: ProfileParticipant) -> L15AParticipant {
        L15AParticipant(id: String(row.id), name: row.fullName, phone: row.mobilePhone)
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

@MainActor enum L15AccountProfileLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any L15AccountProfileData).self, L15AccountProfileLive(session: session))
    }
}
