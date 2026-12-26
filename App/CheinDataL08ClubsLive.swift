import Foundation
import SwiftUI
import CheinRoute
import L08Clubs

/// Live data for the clubs lane (club-apply, club-create, club-enroll; wave 2: club-mine, club-detail, club-members). Built from the same Core services
/// the retired screens used:
/// - club-apply: `ClubGovernanceSessionAccess.read(.hostStatus)` (`api/publisher/identity/status`) and the
///   `hostApply` command (`api/club/become-leader`) through `ClubGovernanceCoordinator.prepare/confirm`
///   (was `ClubGovernanceReadView(operation: .hostStatus)` + `ClubGovernanceCommandForm`).
/// - club-create: `ClubOperationsSessionAccess.snapshot(.create)`, `checkClubName` and `.create` through
///   `ClubOperationsCoordinator.prepare/confirm` (was `ClubOperationsWorkspaceView(target: .create)`).
/// - club-enroll: `club/access/me` permission, `api/club/topics`, `api/club/topic-registrations`
///   decoded by `ClubEnrollmentTeam` / `ClubEnrollmentRoster` (was `ClubEnrollmentView` + `ClubEnrollmentReader`).
@MainActor
final class L08ClubsLive: L08ClubsData {
    weak var session: AppSession?
    /// Wave 3 (club-roles / club-notify / club-badges) state: revoke anchors, the pending notice review, badge flows.
    let adminState = L08AdminLiveState()
    /// Owner of this lane's create reviews in the retained operations coordinator.
    private let ownerID = UUID()
    private static let rosterPermission = "club:member:list:read"

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    // MARK: club-detail 进入频道

    /// The club's group chat through the session's `ClubChatCoordinator`, which also checks that the conversation is
    /// this club's group (same as `L06MessagesLive.clubChat(clubID:)`). nil when nothing came back.
    func clubConversationID(clubID: String) async -> Int? {
        guard let id = Int(clubID), id > 0, String(id) == clubID, let session, let account = session.account?.id,
              let owner = session.clubChatCoordinator(clubID: id), owner.canEnter else { return nil }
        await owner.enter()
        guard session.account?.id == account, case .ready(let conversation) = owner.visiblePhase, conversation.id > 0 else { return nil }
        return conversation.id
    }

    // MARK: club-apply

    func hostStatus() async -> CheinLoad<L08HostStatus> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        guard session.account != nil else { return .loaded(L08HostStatus(role: .signedOut)) }
        let access = session.clubGovernanceAccess
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        do {
            let snapshot = try await access.read(.hostStatus, scope: ClubGovernanceScope(), options: [:])
            guard snapshot.operation == .hostStatus else { return .failed(message: "club.gov.unknownValue") }
            let value = snapshot.value
            let allowance = ClubHostApplyCount.parse(value["allowance"]).literal
            guard case .bool(let registered) = value["registered"] else { return .failed(message: "club.gov.unknownValue") }
            // Not registered yet: the form opens and the application creates the profile (mini-program
            // pages/club/apply/index.js; only a failed read shows 暂时无法确认当前账号的主理人资格).
            guard registered else { return .loaded(L08HostStatus(role: .player, allowance: allowance)) }
            switch value["accountRole"].string {
            case "player"?:
                return .loaded(L08HostStatus(role: .player, allowance: allowance))
            case "merchant"?:
                return .loaded(L08HostStatus(role: .merchant, allowance: allowance))
            case "club"?:
                return .loaded(L08HostStatus(role: .host, allowance: allowance))
            default:
                return .failed(message: "club.gov.unknownValue")
            }
        } catch let failure as ClubGovernanceFailure {
            if failure == .signedOut { return .loaded(L08HostStatus(role: .signedOut)) }
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            return .failed(message: "club.gov.unknown")
        }
    }

    func applyHost(_ application: L08HostApplication) async -> L08HostApplyResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let command: ClubGovernanceCommand = Self.hostApplyCommand(application) else { return .notSent(message: nil) }
        let coordinator = session.clubGovernanceCoordinator
        guard coordinator.canDispatch(command) else { return .notSent(message: nil) }
        var dispatched = false
        do {
            let review = try await coordinator.prepare(command)
            dispatched = true
            let value = try await coordinator.confirm(review)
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

    func checkHostApply(_ application: L08HostApplication) async -> Bool {
        guard let session, session.account != nil,
              let command: ClubGovernanceCommand = Self.hostApplyCommand(application) else { return false }
        let settlement: ClubGovernanceSettlement = await session.clubGovernanceCoordinator.settleUnconfirmed(command)
        return settlement != .unknown
    }

    private static func hostApplyCommand(_ application: L08HostApplication) -> ClubGovernanceCommand? {
        var draft = ClubGovernanceFormDraft(operation: .hostApply, scope: ClubGovernanceScope())
        draft.text["leaderName"] = application.leaderName
        draft.text["phone"] = application.phone
        draft.text["identity"] = application.identity
        draft.text["coFounders"] = application.coFounders
        draft.text["experience"] = application.experience
        draft.text["maxEventSize"] = application.maxEventSize
        draft.text["avgEventSize"] = application.avgEventSize
        // The native page has no credential upload yet; the old screen also sends "" without photos.
        draft.text["certImages"] = ""
        for key in ClubHostApplyPort.capabilityKeys {
            draft.flags[key] = application.capabilities.contains(key)
        }
        draft.flags["hasGuideCert"] = application.hasGuideCert
        return try? draft.command()
    }

    // MARK: club-create

    /// The answer known before any read: where hosting is closed for the market (`L15SettingsLive.clubHostingOpen`,
    /// the check of 设置, 俱乐部 and the channel rail) creating is closed for everyone, a guest and a member included;
    /// then a guest is signed out. Nil: read the account's snapshot.
    static func createAnswerBeforeRead(hostingOpen: Bool, signedIn: Bool) -> L08CreateEligibility? {
        guard hostingOpen else { return .closed }
        guard signedIn else { return .signedOut }
        return nil
    }

    func createEligibility() async -> CheinLoad<L08CreateEligibility> {
        guard let session else { return .failed(message: "club.ops.readFailed") }
        let access = session.clubOperationsAccess
        let signedIn: Bool = session.account != nil && access.identity != nil
        if let answer = Self.createAnswerBeforeRead(hostingOpen: L15SettingsLive.clubHostingOpen(session), signedIn: signedIn) {
            return .loaded(answer)
        }
        guard access.isConfigured else { return .loaded(.closed) }
        do {
            let snapshot = try await access.snapshot(target: .create)
            guard snapshot.target == .create else { return .failed(message: "club.ops.readFailed") }
            if snapshot.accountRole.isEmpty { return .failed(message: "club.ops.create.unknownCount") }
            if snapshot.accountRole != "club" { return .loaded(.notHost) }
            let ids = snapshot.ownedClubIDs
            guard ids.allSatisfy({ $0 > 0 }), Set(ids).count == ids.count else { return .failed(message: "club.ops.create.unknownCount") }
            if ids.count >= 2 { return .loaded(.limit) }
            guard snapshot.canCreate else { return .loaded(.notHost) }
            guard ClubCreationGate(access: access).isCreationAllowed else { return .loaded(.closed) }
            return .loaded(.allowed(ownedCount: ids.count))
        } catch let block as ClubOperationsBlock {
            if block == .signedOut { return .loaded(.signedOut) }
            return .failed(message: "club.ops.readFailed")
        } catch {
            return .failed(message: "club.ops.readFailed")
        }
    }

    func checkClubName(_ name: String) async -> L08NameCheck {
        guard let session, ClubNameCheck.shouldQuery(name) else { return .unchecked }
        switch await session.clubOperationsAccess.checkClubName(name) {
        case .available:
            return .available
        case .taken(let message):
            let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return .taken(message: text.isEmpty ? ClubNameCheck.takenFallback : text)
        case .unchecked:
            return .unchecked
        }
    }

    func createClub(_ form: L08ClubDraft) async -> L08CreateResult {
        guard let session else { return .notSent(message: nil) }
        let coordinator = session.clubOperationsCoordinator
        guard session.account != nil, let identity = coordinator.identity else { return .signedOut }
        var draft = ClubOperationsDraft()
        draft.name = form.name
        draft.city = form.city
        draft.description = form.about
        draft.keywords = form.keywords
        draft.style = form.style
        draft.clubType = form.clubType
        draft.activityPrefs = form.prefs
        let review: ClubOperationsReview
        do {
            review = try await coordinator.prepare(.create(draft), target: .create, expectedIdentity: identity, ownerID: ownerID)
        } catch let block as ClubOperationsBlock {
            switch block {
            case .signedOut:
                return .signedOut
            case .pending:
                return .unknown(message: nil)
            default:
                return .notSent(message: nil)
            }
        } catch {
            return .notSent(message: nil)
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: .create) {
        case .acknowledged(let receipt):
            let clubID = receipt.clubID.map { String($0) }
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
        case .outcomeUnknown:
            return .unknown(message: nil)
        default:
            return .unknown(message: nil)
        }
    }

    // MARK: club-enroll

    func enrollBoard(clubID: String?) async -> CheinLoad<L08EnrollBoard> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        let access = session.clubGovernanceAccess
        guard session.account != nil, access.identity?.isSignedIn == true else { return .failed(message: "club.gov.signedOut") }
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        var target: Int? = clubID.flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
        var name: String?
        do {
            // CLB-enroll-08: no clubId → the first owned club. The owned list also names the club in the header.
            let owned = try await session.clubOwned()
            if target == nil {
                guard let first = owned.first else { return .empty }
                target = first.id
            }
            name = owned.first(where: { $0.id == target })?.name
        } catch {
            if target == nil { return .failed(message: "club.enroll.ownedFailed") }
        }
        guard let club = target else { return .empty }
        let scope = ClubGovernanceScope(clubID: club)
        let denied = L08EnrollBoard(clubID: String(club), clubName: name, permitted: false, teams: [])
        do {
            let permission = try await access.read(.access, scope: scope, options: [:])
            guard permission.operation == .access, permission.scope == scope else { return .failed(message: "club.gov.changed") }
            guard permission.permissions?.allows(Self.rosterPermission, scope: scope) == true else { return .loaded(denied) }
            let snapshot = try await access.read(.topics, scope: scope, options: [:])
            guard snapshot.operation == .topics, snapshot.scope == scope else { return .failed(message: "club.gov.changed") }
            guard snapshot.permissions?.allows(Self.rosterPermission, scope: scope) == true else { return .loaded(denied) }
            let teams = try ClubEnrollmentTeam.list(snapshot.value, clubID: club)
            let rows: [L08EnrollTeamRow] = teams.map { team in
                L08EnrollTeamRow(id: String(team.id), name: team.name ?? "—", date: team.date ?? "",
                                 signups: team.signupCount, imageURL: team.image ?? "")
            }
            return .loaded(L08EnrollBoard(clubID: String(club), clubName: name, permitted: true, teams: rows))
        } catch let failure as ClubGovernanceFailure {
            if ClubEnrollmentReader.failureTitle(for: failure) != nil { return .loaded(denied) }
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            return .failed(message: "club.gov.unknown")
        }
    }

    func enrollRoster(clubID: String, teamID: String) async -> CheinLoad<L08EnrollRoster> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        guard let club = Int(clubID), club > 0, let topic = Int(teamID), topic > 0 else { return .failed(message: "club.gov.invalid") }
        let access = session.clubGovernanceAccess
        let scope = ClubGovernanceScope(clubID: club, topicID: topic)
        do {
            let snapshot = try await access.read(.registrations, scope: scope, options: [:])
            guard snapshot.operation == .registrations, snapshot.scope == scope else { return .failed(message: "club.gov.changed") }
            guard snapshot.permissions?.allows(Self.rosterPermission, scope: scope) == true else {
                return .failed(message: ClubEnrollmentReader.permissionDeniedTitle)
            }
            let roster = try ClubEnrollmentRoster(value: snapshot.value, scope: scope)
            let money: [L08EnrollMoneyRow] = roster.sessionMoney.map { row in
                L08EnrollMoneyRow(id: String(row.id), label: row.label, received: row.paidText,
                                  refunded: row.refundedText, net: row.netText, cancelled: row.cancelled)
            }
            let tickets: [L08EnrollTicketRow] = roster.tickets.map { ticket in
                let people: [L08EnrollRegistrant] = ticket.registrants.map { person in
                    L08EnrollRegistrant(id: String(person.id), nickname: person.nickname ?? "—",
                                        avatarURL: person.avatar ?? "", redeemed: person.checkin == .done)
                }
                return L08EnrollTicketRow(id: String(ticket.id), name: ticket.name ?? "—", signups: ticket.signups,
                                          capacity: ticket.capacity, registrants: people)
            }
            return .loaded(L08EnrollRoster(paidCount: roster.paidCount, refundableCount: roster.refundableCount,
                                           deadline: roster.deadline, money: money, tickets: tickets))
        } catch let failure as ClubGovernanceFailure {
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            return .failed(message: "club.gov.unknown")
        }
    }

    // MARK: wave 2 — club-mine / club-detail / club-members
    //
    // Same readers the retired host club screens used (`pages/talent/list/index` → `ClubHomeView`, `ClubDetailView`,
    // `ClubMembersView`): `AppSession.clubHome()`, `clubDetail(id:)`, `clubMembers(id:)` (`ClubSessionReader`), club posts
    // through `clubCommunityContext.service.read(.posts)`, public topics through `makeClubPublicTopicsReader(clubID:)`,
    // join / apply / leave through `clubActionCoordinator.prepare/confirm`, and ban / report through
    // `clubGovernanceCoordinator.prepare/confirm` (the same `ClubGovernanceFormDraft` commands the old forms sent).

    /// Fixed reason for the native one-tap ban (the ban sheet has no reason field). Same idea as
    /// `ClubGovernanceFormDraft.revokeRoleReason`.
    private static let banReason = "主理人在成员页临时封禁"

    static func liveClub(_ record: ClubRecord) -> L08LiveClub {
        let type: String = (record.clubType ?? record.clubTypes ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let admin: Bool = !record.isOwner && record.canGovern
        return L08LiveClub(
            id: String(record.id), name: record.name, type: type, city: record.city ?? "",
            leader: record.leaderName ?? "", intro: record.description ?? "", welcome: record.welcomeNote ?? "",
            logoURL: record.logo ?? "", coverURL: record.cover ?? "", members: record.memberCount,
            joinPolicy: record.joinPolicy, owner: record.isOwner, admin: admin,
            joined: record.isOwner || record.isJoined, joinStatus: record.myJoinStatus,
            pendingRequests: record.pendingJoinRequestCount
        )
    }

    static func readFailure(_ error: Error) -> String {
        if let failure = error as? ClubReadFailure {
            switch failure {
            case .unauthorized: return L08LiveFail.signedOut
            case .forbidden, .membershipRequired: return L08LiveFail.forbidden
            case .httpStatus(let status, _) where status == 404: return L08LiveFail.gone
            default: return failure.message ?? "club.read.failed"
            }
        }
        if error is URLError { return L08LiveFail.offline }
        return "club.read.failed"
    }

    func clubHome() async -> CheinLoad<L08LiveClubHome> {
        guard let session else { return .failed(message: "club.read.failed") }
        guard session.account != nil else { return .failed(message: L08LiveFail.signedOut) }
        do {
            let home: ClubHome = try await session.clubHome()
            let owned: [L08LiveClub] = home.owned.map { (row: ClubRecord) -> L08LiveClub in Self.liveClub(row) }
            let ownedIDs: Set<String> = Set(owned.map { (club: L08LiveClub) -> String in club.id })
            let joined: [L08LiveClub] = home.joined.map { (row: ClubRecord) -> L08LiveClub in Self.liveClub(row) }
                .filter { (club: L08LiveClub) -> Bool in !ownedIDs.contains(club.id) }
            let nearby: [L08LiveClub] = home.nearby.map { (row: ClubRecord) -> L08LiveClub in Self.liveClub(row) }
            if owned.isEmpty && joined.isEmpty && nearby.isEmpty { return .empty }
            return .loaded(L08LiveClubHome(owned: owned, joined: joined, nearby: nearby))
        } catch {
            return .failed(message: Self.readFailure(error))
        }
    }

    func clubDetail(clubID: String) async -> CheinLoad<L08LiveClub> {
        guard let session else { return .failed(message: "club.read.failed") }
        guard let id = Int(clubID), id > 0 else { return .failed(message: L08LiveFail.gone) }
        do {
            let record: ClubRecord = try await session.clubDetail(id: id)
            guard record.id == id else { return .failed(message: "club.read.failed") }
            return .loaded(Self.liveClub(record))
        } catch {
            return .failed(message: Self.readFailure(error))
        }
    }

    func clubPosts(clubID: String) async -> CheinLoad<[L08LivePost]> {
        guard let session else { return .failed(message: "club.community.loadError") }
        guard let id = Int(clubID), id > 0 else { return .failed(message: L08LiveFail.gone) }
        let context: ClubCommunityContext = session.clubCommunityContext
        do {
            let community: ClubCommunitySession = try context.currentSession()
            let snapshot: ClubCommunitySnapshot = try await context.service.read(.posts(clubID: id, page: 1), session: community) {
                guard try context.currentSession() == community else { throw ClubCommunityFailure.stale }
            }
            let rows: [L08LivePost] = snapshot.posts.filter { (post: ClubCommunityPost) -> Bool in post.hasContent }
                .map { (post: ClubCommunityPost) -> L08LivePost in
                    L08LivePost(id: String(post.id), author: post.nickname, when: post.createTime, text: post.content,
                                imageURL: post.images.first ?? "", likes: post.likeCount, liked: post.liked,
                                pinned: post.pinned, edited: post.edited, notice: post.type == 2,
                                authorID: (post.authorMemberID ?? post.followMemberID).flatMap { $0 > 0 ? $0 : nil },
                                reposted: post.reposted, reposts: post.repostCount,
                                followsAuthor: post.followsAuthor, followMemberID: post.followMemberID,
                                themeID: post.navigableTopicID, themeTitle: post.sportName)
                }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            if error is URLError { return .failed(message: L08LiveFail.offline) }
            return .failed(message: "club.community.loadError")
        }
    }

    func clubEvents(clubID: String) async -> CheinLoad<[L08LiveEvent]> {
        guard let session else { return .failed(message: "club.topics.failed") }
        guard let id = Int(clubID), id > 0 else { return .failed(message: L08LiveFail.gone) }
        guard let reader: ClubPublicTopicsReader = session.makeClubPublicTopicsReader(clubID: id) else { return .empty }
        do {
            let snapshot: ClubPublicTopicsSnapshot = try await reader.read(clubID: id, isCurrent: { true })
            let rows: [L08LiveEvent] = snapshot.rows.map { (row: ClubActivityRow) -> L08LiveEvent in
                L08LiveEvent(id: String(row.id), name: row.name ?? "—", address: row.address ?? "", coverURL: row.cover ?? "",
                             start: row.sourceStart ?? "", status: row.status.rawValue,
                             orienteering: row.category == .orientation,
                             signups: row.signups.flatMap { (value: Double) -> Int? in value.isFinite ? Int(value) : nil },
                             stations: row.stations.flatMap { (value: Double) -> Int? in value.isFinite ? Int(value) : nil },
                             kilometres: row.mileageKM, timeZone: row.timeZone, startAt: row.startAt,
                             dateOnly: row.dateOnly)
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            if error is URLError { return .failed(message: L08LiveFail.offline) }
            return .failed(message: "club.topics.failed")
        }
    }

    func clubAction(clubID: String, kind: L08ClubActionKind, message: String) async -> L08WriteResult {
        guard let session else { return .notSent(message: nil) }
        guard let id = Int(clubID), id > 0 else { return .notSent(message: nil) }
        let coordinator: ClubActionCoordinator = session.clubActionCoordinator
        guard coordinator.isConfigured else { return .notSent(message: nil) }
        guard let identity: ClubReadIdentity = coordinator.identity else { return .signedOut }
        let action: ClubAction
        switch kind {
        case .join: action = .join
        case .apply: action = .apply
        case .leave: action = .leave
        }
        let confirmation: ClubActionConfirmation
        do {
            confirmation = try await coordinator.prepare(clubID: id, action: action, expectedIdentity: identity, ownerID: ownerID,
                                                         joinMessage: action == .apply ? ClubApplicationMessage.trimmed(message) : "")
        } catch let block as ClubActionBlock {
            return block == .signedOut ? .signedOut : .notSent(message: nil)
        } catch {
            return .notSent(message: nil)
        }
        let result: ClubActionResult = await coordinator.confirm(confirmation)
        if case .blocked(let block) = result {
            return block == .signedOut || block == .accountChanged ? .signedOut : .notSent(message: nil)
        }
        switch coordinator.state(clubID: id) {
        case .acknowledged:
            return .done
        case .rejected(let failure):
            return failure.isUnauthorized ? .signedOut : .rejected(message: failure.message)
        case .notSent:
            return .notSent(message: nil)
        default:
            return .unknown(message: nil)
        }
    }

    func clubMembers(clubID: String) async -> CheinLoad<L08LiveMembers> {
        guard let session else { return .failed(message: "club.read.failed") }
        guard let id = Int(clubID), id > 0 else { return .failed(message: L08LiveFail.gone) }
        do {
            let directory: ClubMemberDirectory = try await session.clubMembers(id: id)
            let club: L08LiveClub = Self.liveClub(directory.club)
            // QA-242: the list's levelId is player_growth.level, while 主页 shows the growth-center level
            // (member_growth.level_no, e.g. Lv.48). The viewer's own row reads the 主页 source so the two agree.
            let viewerID: Int? = session.account?.id
            var viewerLevel: Int?
            if let viewerID, directory.members.contains(where: { $0.memberId == viewerID }) {
                viewerLevel = await homeLevel(session)
            }
            let rows: [L08LiveMember] = directory.members.map { (member: ClubMember) -> L08LiveMember in
                let role: String = member.isOwner ? "owner" : (member.isAdmin ? "admin" : "member")
                let level: Int = (member.memberId == viewerID ? viewerLevel : nil) ?? member.displayedLevel ?? 0
                return L08LiveMember(id: String(member.memberId), name: member.trimmedNickname ?? "—",
                                     avatarURL: member.avatar ?? "", role: role, level: level,
                                     joinTime: member.displayedJoinTime)
            }
            return .loaded(L08LiveMembers(club: club, members: rows, listUnavailable: directory.isReportedListUnavailable))
        } catch {
            return .failed(message: Self.readFailure(error))
        }
    }

    /// QA-243: 本团贡献榜 from `api/club/leaderboard` (MP detail js loadLeaderboard), folded by the same
    /// `ClubInlineLeaderboardModel.fold` the native club page uses; copy and numbers as that page formats them.
    func clubBoard(clubID: String, sort: Int) async -> CheinLoad<[L08LiveBoardRow]> {
        guard let session, let id = Int(clubID), id > 0 else { return .failed(message: "") }
        let access = session.clubGovernanceAccess
        guard access.isConfigured else { return .failed(message: "") }
        let sorts: [ClubInlineLeaderboardModel.Sort] = [.composite, .mileage, .duration]
        let mode = sorts[min(max(sort, 0), sorts.count - 1)]
        do {
            let snapshot = try await access.read(.leaderboard, scope: ClubGovernanceScope(clubID: id),
                                                 options: ["sortBy": .string(mode.rawValue)])
            let values = snapshot.value.array ?? snapshot.value["rows"].array ?? []
            let rows = ClubInlineLeaderboardModel.fold(values, myMemberID: session.account?.id)
            guard !rows.isEmpty else { return .empty }
            let zh = Locale(identifier: "zh_Hans_CN"), en = Locale(identifier: "en_US")
            return .loaded(rows.map { row in
                L08LiveBoardRow(id: row.id, memberID: row.memberID, rank: row.rank, name: row.nickname,
                                avatarURL: row.avatar ?? "",
                                detailZH: Self.boardMeta(row, locale: zh), detailEN: Self.boardMeta(row, locale: en),
                                pointsZH: Self.boardPrimary(row, mode, locale: zh), pointsEN: Self.boardPrimary(row, mode, locale: en),
                                me: row.isMe, hidden: row.hiddenCount)
            })
        } catch {
            return .failed(message: "")
        }
    }

    private static func boardMileage(_ row: ClubInlineLeaderboardModel.Row, locale: Locale) -> String {
        row.mileage.formatted(.number.precision(.fractionLength(1)).locale(locale)) + " km"
    }

    private static func boardDuration(_ row: ClubInlineLeaderboardModel.Row, locale: Locale) -> String {
        guard row.durationMin > 0 else { return "—" }
        let hours = row.durationMin / 60, minutes = row.durationMin % 60
        return hours > 0 ? String(format: appLocalized("clubR8.lb.hoursMinutes %lld %lld", locale: locale), hours, minutes)
            : String(format: appLocalized("clubR8.lb.minutes %lld", locale: locale), minutes)
    }

    private static func boardMeta(_ row: ClubInlineLeaderboardModel.Row, locale: Locale) -> String {
        let mileage = boardMileage(row, locale: locale), duration = boardDuration(row, locale: locale)
        return appLocalized("clubR8.lb.meta \(row.clearCount) \(mileage) \(duration)", locale: locale)
    }

    private static func boardPrimary(_ row: ClubInlineLeaderboardModel.Row, _ sort: ClubInlineLeaderboardModel.Sort,
                                     locale: Locale) -> String {
        switch sort {
        case .mileage: return boardMileage(row, locale: locale)
        case .duration: return boardDuration(row, locale: locale)
        case .composite:
            return String(format: appLocalized("clubR8.lb.points %@", locale: locale),
                          row.score.formatted(.number.precision(.fractionLength(1)).locale(locale)))
        }
    }

    /// The level 主页 shows (CheinDataL01FrameLive profile: growth center, then play progress). Nil when neither answers.
    private func homeLevel(_ session: AppSession) async -> Int? {
        let reader = session.growthCenterReader
        guard reader.isAuthenticated, let overview = try? await reader.overview() else { return nil }
        guard let level = overview.center.value?.level ?? overview.progress.value?.level, level > 0 else { return nil }
        return level
    }

    func banMember(clubID: String, memberID: String, days: Int) async -> L08WriteResult {
        guard let club = Int(clubID), club > 0, let member = Int(memberID), member > 0 else { return .notSent(message: nil) }
        let seed: [String: ClubGovernanceValue] = ["targetMemberId": .integer(member), "banDays": .string(String(days))]
        var draft = ClubGovernanceFormDraft(operation: .ban, scope: ClubGovernanceScope(clubID: club), seed: seed)
        draft.text["reason"] = Self.banReason
        return await governanceSend(draft)
    }

    var viewerMemberID: String? {
        guard let id = session?.account?.id, id > 0 else { return nil }
        return String(id)
    }

    func reportMember(clubID: String, memberID: String, reason: String) async -> L08WriteResult {
        let reason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let club = Int(clubID), club > 0, let member = Int(memberID), member > 0, !reason.isEmpty,
              memberID != viewerMemberID else { return .notSent(message: nil) }
        let seed: [String: ClubGovernanceValue] = ["targetType": .string("MEMBER"), "targetId": .integer(member)]
        var draft = ClubGovernanceFormDraft(operation: .report, scope: ClubGovernanceScope(clubID: club), seed: seed)
        draft.text["reason"] = reason
        return await governanceSend(draft)
    }

    /// One governance write: build the command, review it against a fresh read, then confirm (as the old forms did).
    func governanceSend(_ draft: ClubGovernanceFormDraft) async -> L08WriteResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        let command: ClubGovernanceCommand
        do {
            command = try draft.command()
        } catch {
            return .notSent(message: nil)
        }
        let coordinator = session.clubGovernanceCoordinator
        guard coordinator.canDispatch(command) else { return .notSent(message: nil) }
        var dispatched = false
        do {
            let review = try await coordinator.prepare(command)
            dispatched = true
            _ = try await coordinator.confirm(review)
            return .done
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

    // MARK: club management (remove member, join requests) — `ClubManagementSessionAccess` / `ClubManagementCoordinator`
    // (was `ClubManagementView` / `ClubMembersView` behind `pages/club/workbench/index`).

    func removeMember(clubID: String, memberID: String) async -> L08WriteResult {
        guard let club = Int(clubID), club > 0, let member = Int(memberID), member > 0 else { return .notSent(message: nil) }
        return await managementSend(.remove, clubID: club, memberID: member, reason: nil)
    }

    func joinRequests(clubID: String?) async -> CheinLoad<L08LiveJoinBoard> {
        guard let session else { return .failed(message: "club.read.failed") }
        guard session.account != nil else { return .failed(message: L08LiveFail.signedOut) }
        let access = session.clubManagementAccess
        guard access.isConfigured else { return .failed(message: "club.read.failed") }
        var target: Int? = clubID.flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
        if target == nil {
            do {
                let owned: [ClubRecord] = try await session.clubOwned()
                guard let first = owned.first else { return .empty }
                target = first.id
            } catch {
                return .failed(message: Self.readFailure(error))
            }
        }
        guard let club = target else { return .empty }
        do {
            let snapshot: ClubManagementSnapshot = try await access.snapshot(clubID: club)
            guard snapshot.club.id == club else { return .failed(message: "club.read.failed") }
            let rows: [L08LiveJoinRequest] = snapshot.requests.map { (request: ClubManagementRequest) -> L08LiveJoinRequest in
                let name: String = request.nickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let note: String = request.joinMessage?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                return L08LiveJoinRequest(id: String(request.memberId), name: name.isEmpty ? "—" : name,
                                          avatarURL: request.avatar ?? "", when: request.requestTimeText ?? "", note: note)
            }
            return .loaded(L08LiveJoinBoard(clubID: String(club), canReview: snapshot.club.canGovern, requests: rows))
        } catch {
            return .failed(message: Self.readFailure(error))
        }
    }

    func reviewJoin(clubID: String, memberID: String, approve: Bool, reason: String?) async -> L08WriteResult {
        guard let club = Int(clubID), club > 0, let member = Int(memberID), member > 0 else { return .notSent(message: nil) }
        return await managementSend(approve ? .approve : .reject, clubID: club, memberID: member, reason: reason)
    }

    /// One management write: fresh snapshot check (`prepare`), then the write (`confirm`), outcome from the coordinator.
    private func managementSend(_ action: ClubManagementAction, clubID: Int, memberID: Int, reason: String?) async -> L08WriteResult {
        guard let session else { return .notSent(message: nil) }
        let coordinator: ClubManagementCoordinator = session.clubManagementCoordinator
        guard coordinator.isConfigured else { return .notSent(message: nil) }
        guard let identity: ClubReadIdentity = coordinator.identity else { return .signedOut }
        var confirmation: ClubManagementConfirmation
        do {
            confirmation = try await coordinator.prepare(clubID: clubID, action: action, memberID: memberID,
                                                         expectedIdentity: identity, ownerID: ownerID)
        } catch let block as ClubActionBlock {
            return block == .signedOut ? .signedOut : .notSent(message: nil)
        } catch {
            return .notSent(message: nil)
        }
        if action == .reject, let reason {
            confirmation = confirmation.reviewing(reason: reason)
        }
        let result: ClubActionResult = await coordinator.confirm(confirmation)
        if case .blocked(let block) = result {
            return block == .signedOut || block == .accountChanged ? .signedOut : .notSent(message: nil)
        }
        switch coordinator.state(clubID: clubID) {
        case .acknowledged:
            return .done
        case .rejected(let failure):
            return failure.isUnauthorized ? .signedOut : .rejected(message: failure.message)
        case .notSent:
            return .notSent(message: nil)
        default:
            return .unknown(message: nil)
        }
    }
}

/// club-mine's club-creation check (`createEligibility()`) for the lanes that cannot import L08 (the club office and
/// the topic editor): true only when it answered `.closed`, false when it answered anything else, nil when it failed
/// or no clubs provider is registered (a failed check is not closed).
@MainActor
enum L08ClubCreationCheck {
    static func closed() async -> Bool? {
        guard let clubs = CheinData.resolve(L08ClubsData.self) else { return nil }
        switch await clubs.createEligibility() {
        case .loaded(.closed): return true
        case .loaded: return false
        case .empty, .failed, .loading: return nil
        }
    }
}

@MainActor
enum L08ClubsLiveRegistration {
    static func register(_ session: AppSession) {
        let clubs: L08ClubsLive = L08ClubsLive(session: session)
        CheinData.register(L08ClubsData.self, clubs)
        // club-detail post edit / pin / delete / history, through the same coordinator as like and repost.
        CheinData.register(L08PostManageData.self, clubs)
        // club-detail · 管理 → 活动导演台 → 选择场次 (the approved way into `club-director`).
        CheinData.register(L08DirectorEntryData.self, L08DirectorEntryLive(session: session))
        // Wave 3 (L08-admin-b): club-edit, club-ai-plan, club-group-code.
        L08ClubAdminLiveRegistration.register(session)
    }
}

// MARK: - club-detail post actions (like, repost, follow the author)

/// The club page's post actions through the same reviewed paths as `ClubCommunityViews`: like and repost through the
/// session's `ClubCommunityCoordinator` (fresh membership and post read, one pending record per post, an unconfirmed
/// send stays locked), follow through `clubFollowAuthorAction`. Each is offered only where its route is admitted.
extension L08ClubsLive {
    func postActions(clubID: String) -> L08PostActionsOpen {
        guard let session, let id = Int(clubID), id > 0, let regional = session.regionalConfiguration else { return .closed }
        let writes: Bool = session.clubCommunityContext.coordinator?.permitsInjectedWrites == true
        let like: Bool = writes && regional.showsRoute("/api/club/post/like")
        let repost: Bool = writes && regional.showsRoute("/api/club/post/repost") && regional.showsRoute("/api/club/post/repost/undo")
        let follow: Bool = session.clubFollowAuthorAction != nil
        return L08PostActionsOpen(like: like, repost: repost, follow: follow)
    }

    func setPostLike(clubID: String, postID: String, liked: Bool) async -> L08WriteResult {
        await postWrite(clubID: clubID, postID: postID) { (fresh: ClubCommunityPost) -> L08PostWritePlan in
            // `toggleLike` sends `liked: !fresh.liked`: only when the server is not already at the target.
            fresh.liked == liked ? .already : .send(.toggleLike)
        }
    }

    func setPostRepost(clubID: String, postID: String, reposted: Bool) async -> L08WriteResult {
        await postWrite(clubID: clubID, postID: postID) { (fresh: ClubCommunityPost) -> L08PostWritePlan in
            fresh.reposted == reposted ? .already : .send(.repost(reposted))
        }
    }

    func followPostAuthor(clubID: String, memberID: Int) async -> L08WriteResult {
        guard let session else { return .notSent(message: nil) }
        guard let account = session.account?.id else { return .signedOut }
        guard memberID > 0, memberID != account, let follow = session.clubFollowAuthorAction else { return .notSent(message: nil) }
        do {
            try await follow(memberID)
        } catch let error as APIError {
            switch error {
            case .unauthorized: return .signedOut
            case .invalidRequest, .notConfigured, .invalidConfiguration: return .notSent(message: nil)
            case .httpStatus(let status) where status >= 500: return .unknown(message: nil)
            case .httpStatus, .businessCode: return .rejected(message: nil)
            case .malformedResponse: return .unknown(message: nil)
            }
        } catch is MPGapServerRefusal {
            return .rejected(message: nil)
        } catch {
            return .unknown(message: nil)
        }
        guard session.account?.id == account else { return .notSent(message: nil) }
        return .done
    }

    /// One post write: the exact post as the server has it now, then review and send through the coordinator.
    /// `operation` says what to send for that fresh post, that the server already has it (`.done` with nothing sent),
    /// or that the post changed since the page read it (`.notSent`, nothing sent).
    private func postWrite(clubID: String, postID: String,
                           operation: (ClubCommunityPost) -> L08PostWritePlan) async -> L08WriteResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let club = Int(clubID), club > 0, let post = Int(postID), post > 0 else { return .notSent(message: nil) }
        let context: ClubCommunityContext = session.clubCommunityContext
        guard let coordinator: ClubCommunityCoordinator = context.coordinator, coordinator.permitsInjectedWrites else {
            return .notSent(message: nil)
        }
        let community: ClubCommunitySession
        do {
            community = try context.currentSession()
        } catch {
            return .signedOut
        }
        guard community.identity.isSignedIn else { return .signedOut }
        let evidence: ClubCommunityEvidence
        do {
            // `evidence` reads the club and finds this post by id; the probe carries only the id.
            let probe: ClubCommunityPost = try ClubCommunityPost(json: ["id": post, "clubId": club])
            evidence = try await context.evidence(club, probe, nil)
        } catch {
            return .notSent(message: nil)
        }
        guard (try? context.currentSession()) == community, let fresh: ClubCommunityPost = evidence.post else {
            return .notSent(message: nil)
        }
        // The fresh read shows the state a lost like or repost left: its lock ends here.
        try? coordinator.releaseRepeatableLock(for: evidence)
        // A lost edit or pin: the page read the posts again after it, and the person chose to save or pin once more.
        // The fresh read above decides what is sent now, so nothing goes twice by itself.
        if let pending: ClubCommunityPendingRecord = coordinator.pendingRecord(for: evidence),
           L08PostWritePlan.personRetryKinds.contains(pending.operationKind) {
            try? coordinator.releaseAfterPersonConfirmed(for: evidence)
        }
        let write: ClubCommunityOperation
        switch operation(fresh) {
        case .already: return .done
        case .changed: return .notSent(message: nil)
        case .send(let next): write = next
        }
        let review: ClubCommunityReview
        do {
            review = try await coordinator.prepare(write, evidence: evidence)
        } catch ClubCommunityFailure.locked {
            // An earlier send for this post is still unconfirmed.
            return .unknown(message: nil)
        } catch ClubCommunityFailure.forbidden {
            return .rejected(message: nil)
        } catch {
            return .notSent(message: nil)
        }
        guard (try? context.currentSession()) == community else {
            coordinator.cancel()
            return .notSent(message: nil)
        }
        do {
            try await coordinator.confirm(review)
        } catch let failure as ClubCommunityFailure {
            if coordinator.outcome == .unknownLocked { return .unknown(message: nil) }
            switch failure {
            case .rejected: return .rejected(message: nil)
            case .unknown, .locked: return .unknown(message: nil)
            case .invalid, .unavailable, .stale, .forbidden: return .notSent(message: nil)
            }
        } catch {
            return coordinator.outcome == .unknownLocked ? .unknown(message: nil) : .notSent(message: nil)
        }
        return .done
    }
}

/// What one post write sends for the post as the server has it now.
enum L08PostWritePlan {
    case send(ClubCommunityOperation)
    /// The server already has the wanted state.
    case already
    /// The post changed since the page read it: nothing is sent.
    case changed

    /// Lost writes (edit, pin) a person may send once more after the page read the posts again.
    static let personRetryKinds: Set<String> = ["edit", "pin"]
}

// MARK: - club-detail post management (edit, pin as notice, delete, edit history)

/// Same operations and coordinator as `ClubCommunityViews` (`.update`, `.pin`, `.delete`, the `.history` read). The
/// coordinator re-reads membership and the post before each write and decides who may send it; each control is offered
/// only where its route is admitted on this build.
extension L08ClubsLive: L08PostManageData {
    func postManage(clubID: String) -> L08PostManageOpen {
        guard let session, let id = Int(clubID), id > 0, let regional = session.regionalConfiguration else { return .closed }
        let writes: Bool = session.clubCommunityContext.coordinator?.permitsInjectedWrites == true
        return L08PostManageOpen(
            edit: writes && regional.showsRoute("/api/club/post/update"),
            pin: writes && regional.showsRoute("/api/club/post/pin"),
            delete: writes && regional.showsRoute("/api/club/post/delete"),
            history: regional.showsRoute("/api/club/post/history")
        )
    }

    func editPost(clubID: String, postID: String, base: String, text: String) async -> L08WriteResult {
        let content: String = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let request: String = UUID().uuidString
        return await postWrite(clubID: clubID, postID: postID) { (fresh: ClubCommunityPost) -> L08PostWritePlan in
            if fresh.content == content { return .already }
            // Someone saved another text since the page read it: nothing is sent over it.
            guard fresh.content == base.trimmingCharacters(in: .whitespacesAndNewlines) else { return .changed }
            // Only the text changes: the pictures go back as the server has them.
            return .send(.update(content: content, images: fresh.images, requestID: request))
        }
    }

    func setPostPinned(clubID: String, postID: String, pinned: Bool) async -> L08WriteResult {
        let request: String = UUID().uuidString
        return await postWrite(clubID: clubID, postID: postID) { (fresh: ClubCommunityPost) -> L08PostWritePlan in
            fresh.pinned == pinned ? .already : .send(.pin(pinned, requestID: request))
        }
    }

    func deletePost(clubID: String, postID: String) async -> L08WriteResult {
        await postWrite(clubID: clubID, postID: postID) { (_: ClubCommunityPost) -> L08PostWritePlan in .send(.delete) }
    }

    func postHistory(clubID: String, postID: String) async -> CheinLoad<[L08LivePostRevision]> {
        guard let session else { return .failed(message: "club.community.loadError") }
        guard let club = Int(clubID), club > 0, let post = Int(postID), post > 0 else { return .failed(message: L08LiveFail.gone) }
        let context: ClubCommunityContext = session.clubCommunityContext
        do {
            let community: ClubCommunitySession = try context.currentSession()
            let snapshot: ClubCommunitySnapshot = try await context.service.read(.history(postID: post), session: community) {
                guard try context.currentSession() == community else { throw ClubCommunityFailure.stale }
            }
            let rows: [L08LivePostRevision] = snapshot.history.map { (row: ClubCommunityRevision) -> L08LivePostRevision in
                L08LivePostRevision(id: String(row.id), version: row.snapshotVersion, when: row.createTime, text: row.content,
                                    pictures: row.images.count)
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            if error is URLError { return .failed(message: L08LiveFail.offline) }
            return .failed(message: "club.community.loadError")
        }
    }
}
