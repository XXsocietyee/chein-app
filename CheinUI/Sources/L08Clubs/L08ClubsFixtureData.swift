#if DEBUG
import CoreImage
import Foundation
import CheinRoute
import CheinDesign

// MARK: - Fixture world for the clubs lane (DEBUG only)
//
// `handoff/fixtures/fixture-clubs-1224.json`, role block already merged by `CheinFixtureWorld.document(json:role:)`.
// The role block carries the viewer: `viewerMemberID`, `hostStatus`, `createEligibility`, `home` (owned / joined /
// nearby club ids), `viewer` (per-club owner / admin / joined / joinStatus) and `perms` (which owner tools are open).
// A tool is open on a club only when the viewer governs it (owner or admin) AND the role's `perms` flag is on.
// Writes succeed locally and change in-memory state only; nothing reaches the network, Core or disk.

/// The parsed fixture, shared by `L08ClubsFixtureData` and `L08ClubAdminFixtureData` (via `init(sharing:)`).
@MainActor
final class L08FXWorld {
    struct Viewer {
        var owner = false
        var admin = false
        var joined = false
        var joinStatus: Int? = nil
        var governs: Bool { owner || admin }
    }

    struct Perms {
        var roster = false
        var review = false
        var roles = false
        var notify = false
        var badges = false
        var edit = false
        var upload = false
        var dissolve = false
        var groupCode = false
        /// "plans", "quota" or anything else (unavailable).
        var aiPlan = "unavailable"
    }

    struct ClubBase {
        var id: String
        var name: String
        var type: String
        var city: String
        var leader: String
        var intro: String
        var welcome: String
        var logoURL: String
        var coverURL: String
        var members: Int
        var joinPolicy: Int
    }

    struct ProfileExtras {
        var keywords: String
        var style: String
        var clubType: String
        var prefs: [String]
        var memberFirst: Bool
        var quota: Int
    }

    var clubOrder: [String] = []
    var clubs: [String: ClubBase] = [:]
    var viewers: [String: Viewer] = [:]
    var owned: [String] = []
    var joined: [String] = []
    var nearby: [String] = []
    var perms = Perms()
    var viewerMemberID: String?
    var hostStatus = L08HostStatus(role: .player)
    var eligibility: L08CreateEligibility = .notHost

    var members: [String: [L08LiveMember]] = [:]
    var posts: [String: [L08LivePost]] = [:]
    var events: [String: [L08LiveEvent]] = [:]
    var board: [String: [L08LiveBoardRow]] = [:]
    var joinRequests: [String: [L08LiveJoinRequest]] = [:]
    var roleOwners: [String: String] = [:]
    var assignments: [String: [L08LiveRoleAssignment]] = [:]
    var audiences: [String: [L08NotifyAudience]] = [:]
    /// A club without a `badges` key has badges closed (`L08LiveFail.unavailable`).
    var badges: [String: [L08LiveBadge]] = [:]
    var teams: [String: [L08EnrollTeamRow]] = [:]
    var rosters: [String: L08EnrollRoster] = [:]
    var profiles: [String: ProfileExtras] = [:]
    var blockers: [String: [L08DissolveBlocker]] = [:]
    var aiPlans: [L08AIPlanCard] = []
    var codeSessions: [L08CodeSession] = []

    var lastPreview: String?
    var campaigns: [String: L08NotifyCampaign] = [:]
    var counter = 0

    init(_ doc: CheinFixtureNode) {
        for n in doc.list("clubs") {
            let id = n.str("id")
            guard !id.isEmpty else { continue }
            clubOrder.append(id)
            clubs[id] = ClubBase(id: id, name: n.str("name"), type: n.str("type"), city: n.str("city"),
                                 leader: n.str("leader"), intro: n.str("intro"), welcome: n.str("welcome"),
                                 logoURL: n.str("logoURL"), coverURL: n.str("coverURL"),
                                 members: n.int("members"), joinPolicy: n.int("joinPolicy"))
        }

        let viewerNode = doc["viewer"] ?? .null
        for id in viewerNode.keys {
            let v = viewerNode[id] ?? .null
            viewers[id] = Viewer(owner: v.bool("owner"), admin: v.bool("admin"), joined: v.bool("joined"),
                                 joinStatus: v.optInt("joinStatus"))
        }
        let home = doc["home"] ?? .null
        owned = home.strings("owned")
        joined = home.strings("joined")
        nearby = home.strings("nearby")

        let p = doc["perms"] ?? .null
        perms = Perms(roster: p.bool("roster"), review: p.bool("review"), roles: p.bool("roles"),
                      notify: p.bool("notify"), badges: p.bool("badges"), edit: p.bool("edit"),
                      upload: p.bool("upload"), dissolve: p.bool("dissolve"), groupCode: p.bool("groupCode"),
                      aiPlan: p.str("aiPlan", "unavailable"))
        viewerMemberID = doc.optStr("viewerMemberID")

        let host = doc["hostStatus"] ?? .null
        let hostRole: L08HostRole
        switch host.str("role", "player") {
        case "merchant": hostRole = .merchant
        case "host": hostRole = .host
        case "signedOut": hostRole = .signedOut
        default: hostRole = .player
        }
        hostStatus = L08HostStatus(role: hostRole, allowance: host.optInt("allowance"))

        let create = doc["createEligibility"] ?? .null
        switch create.str("kind", "notHost") {
        case "allowed": eligibility = .allowed(ownedCount: create.int("ownedCount"))
        case "limit": eligibility = .limit
        case "signedOut": eligibility = .signedOut
        case "closed": eligibility = .closed
        default: eligibility = .notHost
        }

        for (id, rows) in Self.byClub(doc, "members") {
            members[id] = rows.map {
                L08LiveMember(id: $0.str("id"), name: $0.str("name"), avatarURL: $0.str("avatarURL"),
                              role: $0.str("role", "member"), level: $0.int("level"), joinTime: $0.optStr("joinTime"))
            }
        }
        for (id, rows) in Self.byClub(doc, "posts") {
            posts[id] = rows.map {
                L08LivePost(id: $0.str("id"), author: $0.str("author"), when: $0.str("when"), text: $0.str("text"),
                            imageURL: $0.str("imageURL"), likes: $0.int("likes"), liked: $0.bool("liked"),
                            pinned: $0.bool("pinned"), edited: $0.bool("edited"), notice: $0.bool("notice"),
                            authorID: $0.optInt("authorID"))
            }
        }
        for (id, rows) in Self.byClub(doc, "events") {
            events[id] = rows.map {
                L08LiveEvent(id: $0.str("id"), name: $0.str("name"), address: $0.str("address"),
                             coverURL: $0.str("coverURL"), start: $0.str("start"), status: $0.str("status", "recruiting"),
                             orienteering: $0.bool("orienteering"), signups: $0.optInt("signups"),
                             stations: $0.optInt("stations"), kilometres: $0["kilometres"]?.doubleValue,
                             timeZone: $0.optStr("timeZone"), startAt: $0.optStr("startAt"))
            }
        }
        for (id, rows) in Self.byClub(doc, "board") {
            board[id] = rows.enumerated().map { index, n -> L08LiveBoardRow in
                if n.bool("fold") {
                    return L08LiveBoardRow(id: "fold-\(index)", memberID: 0, rank: 0, name: "", avatarURL: "",
                                           detailZH: "", detailEN: "", pointsZH: "", pointsEN: "", me: false,
                                           hidden: n.int("hidden"))
                }
                let detail = n.copy("detail")
                let points = n.copy("points")
                let memberID = n.int("memberID")
                return L08LiveBoardRow(id: "row-\(n.int("rank"))-\(memberID)", memberID: memberID, rank: n.int("rank"),
                                       name: n.str("name"), avatarURL: n.str("avatarURL"),
                                       detailZH: detail.zh, detailEN: detail.en, pointsZH: points.zh, pointsEN: points.en,
                                       me: false, hidden: nil)
            }
        }
        for (id, rows) in Self.byClub(doc, "joinRequests") {
            joinRequests[id] = rows.map {
                L08LiveJoinRequest(id: $0.str("id"), name: $0.str("name"), avatarURL: $0.str("avatarURL"),
                                   when: $0.str("when"), note: $0.str("note"))
            }
        }
        let roleBoards = doc["roleBoards"] ?? .null
        for id in roleBoards.keys {
            let b = roleBoards[id] ?? .null
            if let owner = b.optStr("ownerName") { roleOwners[id] = owner }
            assignments[id] = b.list("assignments").map { a -> L08LiveRoleAssignment in
                let memberID = a.str("memberID")
                return L08LiveRoleAssignment(id: a.str("id"), memberID: memberID,
                                             memberName: members[id]?.first { $0.id == memberID }?.name,
                                             roleCode: a.str("roleCode"), roleName: a.optStr("roleName"),
                                             until: a.optStr("until"), phoneVisible: a.bool("phoneVisible"))
            }
        }
        for (id, rows) in Self.byClub(doc, "audiences") {
            audiences[id] = rows.map { L08NotifyAudience(id: $0.str("id"), count: $0.optInt("count")) }
        }
        for (id, rows) in Self.byClub(doc, "badges") {
            badges[id] = rows.map { L08LiveBadge(id: $0.str("id"), name: $0.str("name"), detail: $0.str("detail")) }
        }
        for (id, rows) in Self.byClub(doc, "enrollTeams") {
            teams[id] = rows.map {
                L08EnrollTeamRow(id: $0.str("id"), name: $0.str("name"), date: $0.str("date"),
                                 signups: $0.optInt("signups"), imageURL: $0.str("imageURL"))
            }
        }
        let rosterNode = doc["rosters"] ?? .null
        for teamID in rosterNode.keys {
            let r = rosterNode[teamID] ?? .null
            let money = r.list("money").map {
                L08EnrollMoneyRow(id: $0.str("id"), label: $0.optStr("label"), received: $0.str("received"),
                                  refunded: $0.str("refunded"), net: $0.str("net"), cancelled: $0.bool("cancelled"))
            }
            let tickets = r.list("tickets").map { t in
                L08EnrollTicketRow(id: t.str("id"), name: t.str("name"), signups: t.int("signups"),
                                   capacity: t.optInt("capacity"),
                                   registrants: t.list("registrants").map {
                                       L08EnrollRegistrant(id: $0.str("id"), nickname: $0.str("nickname"),
                                                           avatarURL: $0.str("avatarURL"), redeemed: $0.bool("redeemed"))
                                   })
            }
            rosters[teamID] = L08EnrollRoster(paidCount: r.int("paidCount"), refundableCount: r.optInt("refundableCount"),
                                              deadline: r.optStr("deadline"), money: money, tickets: tickets)
        }
        let profileNode = doc["profiles"] ?? .null
        for id in profileNode.keys {
            let n = profileNode[id] ?? .null
            profiles[id] = ProfileExtras(keywords: n.str("keywords"), style: n.str("style"),
                                         clubType: n.str("clubType", clubs[id]?.type ?? ""), prefs: n.strings("prefs"),
                                         memberFirst: n.bool("memberFirst"), quota: n.int("quota"))
        }
        for (id, rows) in Self.byClub(doc, "blockers") {
            blockers[id] = rows.map {
                L08DissolveBlocker(id: $0.str("id"), title: CheinCopy(zh: $0.str("title"), en: $0.str("title")),
                                   detail: CheinCopy(zh: $0.str("detail"), en: $0.str("detail")),
                                   settlement: $0.bool("settlement"))
            }
        }
        aiPlans = doc.list("aiPlans").map {
            L08AIPlanCard(title: $0.str("title"), meta: $0.strings("meta"), steps: $0.strings("steps"))
        }
        codeSessions = doc.list("codeSessions").map {
            L08CodeSession(id: $0.str("id"), label: $0.str("label"), name: $0.optStr("name"),
                           startDate: $0.optStr("startDate"), startTime: $0.optStr("startTime"))
        }
    }

    private static func byClub(_ doc: CheinFixtureNode, _ key: String) -> [String: [CheinFixtureNode]] {
        let node = doc[key] ?? .null
        var out: [String: [CheinFixtureNode]] = [:]
        for id in node.keys { out[id] = node[id]?.arrayValue ?? [] }
        return out
    }

    // MARK: viewer helpers

    func viewer(_ clubID: String) -> Viewer { viewers[clubID] ?? Viewer() }

    /// The viewer governs `clubID` and the role has this tool open.
    func allows(_ tool: KeyPath<Perms, Bool>, _ clubID: String) -> Bool {
        viewer(clubID).governs && perms[keyPath: tool]
    }

    /// `clubID` nil → the first owned club, then the first governed club, then (so a plain member sees the
    /// no-permission state rather than an empty page) the first joined club. Nil when the viewer has no club.
    func resolve(_ clubID: String?) -> String? {
        if let clubID { return clubID }
        if let id = owned.first(where: { clubs[$0] != nil }) { return id }
        if let id = clubOrder.first(where: { viewer($0).governs }) { return id }
        return joined.first { clubs[$0] != nil }
    }

    func liveClub(_ clubID: String) -> L08LiveClub? {
        guard let base = clubs[clubID] else { return nil }
        let v = viewer(clubID)
        let pending: Int? = allows(\.review, clubID) ? (joinRequests[clubID]?.count ?? 0) : nil
        return L08LiveClub(id: base.id, name: base.name, type: base.type, city: base.city, leader: base.leader,
                           intro: base.intro, welcome: base.welcome, logoURL: base.logoURL, coverURL: base.coverURL,
                           members: base.members, joinPolicy: base.joinPolicy, owner: v.owner, admin: v.admin,
                           joined: v.joined, joinStatus: v.joinStatus, pendingRequests: pending)
    }

    func nextID(_ prefix: String) -> String {
        counter += 1
        return "\(prefix)-fx-\(counter)"
    }

    func viewerName(in clubID: String) -> String {
        if let me = viewerMemberID, let row = members[clubID]?.first(where: { $0.id == me }) { return row.name }
        for list in members.values {
            if let me = viewerMemberID, let row = list.first(where: { $0.id == me }) { return row.name }
        }
        return "测试玩家"
    }

    func addMember(_ clubID: String, id: String, name: String, role: String = "member") {
        guard members[clubID]?.contains(where: { $0.id == id }) != true else { return }
        members[clubID, default: []].append(L08LiveMember(id: id, name: name, avatarURL: "", role: role, level: 0,
                                                          joinTime: "2026-12-24 12:00"))
        clubs[clubID]?.members += 1
    }

    func dropMember(_ clubID: String, id: String) {
        guard let index = members[clubID]?.firstIndex(where: { $0.id == id }) else { return }
        members[clubID]?.remove(at: index)
        if let count = clubs[clubID]?.members, count > 0 { clubs[clubID]?.members = count - 1 }
    }

    static let refused = CheinFixtureCopy.refused.zh
}

// MARK: - L08ClubsData

/// Fixture provider for `L08ClubsData`. Register with `CheinData.register(L08ClubsData.self, L08ClubsFixtureData(doc))`.
@MainActor
public final class L08ClubsFixtureData: L08ClubsData {
    let world: L08FXWorld

    public init(_ doc: CheinFixtureNode) {
        world = L08FXWorld(doc)
    }

    public var isSignedIn: Bool { true }
    public var viewerMemberID: String? { world.viewerMemberID }

    // club-apply

    public func hostStatus() async -> CheinLoad<L08HostStatus> { .loaded(world.hostStatus) }

    public func applyHost(_ application: L08HostApplication) async -> L08HostApplyResult {
        switch world.hostStatus.role {
        case .merchant:
            return .rejected(message: "商户账号不能申请成为主理人（测试数据）")
        case .signedOut:
            return .signedOut
        case .host:
            return .accepted(allowance: world.hostStatus.allowance)
        case .player:
            world.hostStatus = L08HostStatus(role: .host, allowance: 2)
            world.eligibility = .allowed(ownedCount: world.owned.count)
            return .accepted(allowance: 2)
        }
    }

    // club-create

    public func createEligibility() async -> CheinLoad<L08CreateEligibility> { .loaded(world.eligibility) }

    public func checkClubName(_ name: String) async -> L08NameCheck {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if world.clubs.values.contains(where: { $0.name == trimmed }) {
            return .taken(message: "名称已被使用（测试数据）")
        }
        return .available
    }

    public func createClub(_ draft: L08ClubDraft) async -> L08CreateResult {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if world.clubs.values.contains(where: { $0.name == name }) { return .nameTaken(message: "名称已被使用（测试数据）") }
        guard case .allowed(let count) = world.eligibility else { return .rejected(message: L08FXWorld.refused) }
        let id = world.nextID("club")
        world.clubOrder.append(id)
        world.clubs[id] = L08FXWorld.ClubBase(id: id, name: name, type: draft.clubType, city: draft.city,
                                              leader: world.viewerName(in: id), intro: draft.about, welcome: "",
                                              logoURL: "", coverURL: "", members: 0, joinPolicy: 0)
        world.viewers[id] = L08FXWorld.Viewer(owner: true, admin: false, joined: true, joinStatus: nil)
        world.owned.append(id)
        world.addMember(id, id: world.viewerMemberID ?? "0", name: world.viewerName(in: id), role: "owner")
        world.profiles[id] = L08FXWorld.ProfileExtras(keywords: draft.keywords, style: draft.style,
                                                      clubType: draft.clubType, prefs: draft.prefs,
                                                      memberFirst: false, quota: 30)
        world.eligibility = .allowed(ownedCount: count + 1)
        return .created(clubID: id)
    }

    // club-enroll

    public func enrollBoard(clubID: String?) async -> CheinLoad<L08EnrollBoard> {
        guard let id = world.resolve(clubID) else { return .empty }
        guard let club = world.clubs[id] else { return .failed(message: L08LiveFail.gone) }
        let permitted = world.allows(\.roster, id)
        return .loaded(L08EnrollBoard(clubID: id, clubName: club.name, permitted: permitted,
                                      teams: permitted ? (world.teams[id] ?? []) : []))
    }

    public func enrollRoster(clubID: String, teamID: String) async -> CheinLoad<L08EnrollRoster> {
        guard world.clubs[clubID] != nil else { return .failed(message: L08LiveFail.gone) }
        guard world.allows(\.roster, clubID) else { return .failed(message: L08LiveFail.forbidden) }
        guard world.teams[clubID]?.contains(where: { $0.id == teamID }) == true,
              let roster = world.rosters[teamID] else { return .failed(message: L08LiveFail.gone) }
        return .loaded(roster)
    }

    // club-mine

    public func clubHome() async -> CheinLoad<L08LiveClubHome> {
        let home = L08LiveClubHome(owned: world.owned.compactMap(world.liveClub),
                                   joined: world.joined.compactMap(world.liveClub),
                                   nearby: world.nearby.compactMap(world.liveClub))
        if home.owned.isEmpty && home.joined.isEmpty && home.nearby.isEmpty { return .empty }
        return .loaded(home)
    }

    // club-detail

    public func clubDetail(clubID: String) async -> CheinLoad<L08LiveClub> {
        guard let club = world.liveClub(clubID) else { return .failed(message: L08LiveFail.gone) }
        return .loaded(club)
    }

    public func clubPosts(clubID: String) async -> CheinLoad<[L08LivePost]> {
        guard world.clubs[clubID] != nil else { return .failed(message: L08LiveFail.gone) }
        let rows = world.posts[clubID] ?? []
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    public func clubEvents(clubID: String) async -> CheinLoad<[L08LiveEvent]> {
        guard world.clubs[clubID] != nil else { return .failed(message: L08LiveFail.gone) }
        let rows = world.events[clubID] ?? []
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    public func clubAction(clubID: String, kind: L08ClubActionKind, message: String) async -> L08WriteResult {
        guard let club = world.clubs[clubID] else { return .rejected(message: "俱乐部不存在（测试数据）") }
        var v = world.viewer(clubID)
        let me = world.viewerMemberID ?? "0"
        switch kind {
        case .join where club.joinPolicy == 1, .apply:
            guard !v.joined else { return .notSent(message: nil) }
            v.joinStatus = 0
        case .join:
            guard !v.joined else { return .notSent(message: nil) }
            v.joined = true
            v.joinStatus = nil
            world.addMember(clubID, id: me, name: world.viewerName(in: clubID))
            if !world.joined.contains(clubID) { world.joined.append(clubID) }
            world.nearby.removeAll { $0 == clubID }
        case .leave:
            guard v.joined else { return .notSent(message: nil) }
            if v.owner { return .rejected(message: "主理人不能退出自己的俱乐部（测试数据）") }
            v.joined = false
            v.admin = false
            world.dropMember(clubID, id: me)
            world.joined.removeAll { $0 == clubID }
        }
        world.viewers[clubID] = v
        return .done
    }

    // club-members

    public func clubMembers(clubID: String) async -> CheinLoad<L08LiveMembers> {
        guard let club = world.liveClub(clubID) else { return .failed(message: L08LiveFail.gone) }
        let v = world.viewer(clubID)
        guard v.joined || v.governs else { return .failed(message: L08LiveFail.forbidden) }
        let rows = world.members[clubID] ?? []
        return .loaded(L08LiveMembers(club: club, members: rows, listUnavailable: club.members > 0 && rows.isEmpty))
    }

    public func clubBoard(clubID: String, sort: Int) async -> CheinLoad<[L08LiveBoardRow]> {
        guard world.clubs[clubID] != nil else { return .failed(message: L08LiveFail.gone) }
        let me = world.viewerMemberID.flatMap { Int($0) }
        let rows = (world.board[clubID] ?? []).map { row in
            L08LiveBoardRow(id: row.id, memberID: row.memberID, rank: row.rank, name: row.name, avatarURL: row.avatarURL,
                            detailZH: row.detailZH, detailEN: row.detailEN, pointsZH: row.pointsZH,
                            pointsEN: row.pointsEN, me: row.hidden == nil && me == row.memberID, hidden: row.hidden)
        }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    public func banMember(clubID: String, memberID: String, days: Int) async -> L08WriteResult {
        world.viewer(clubID).governs ? .done : .rejected(message: L08FXWorld.refused)
    }

    public func reportMember(clubID: String, memberID: String, reason: String) async -> L08WriteResult {
        world.clubs[clubID] == nil ? .rejected(message: L08FXWorld.refused) : .done
    }

    public func removeMember(clubID: String, memberID: String) async -> L08WriteResult {
        guard world.viewer(clubID).owner else { return .rejected(message: L08FXWorld.refused) }
        guard world.members[clubID]?.contains(where: { $0.id == memberID }) == true else { return .notSent(message: nil) }
        world.dropMember(clubID, id: memberID)
        return .done
    }

    // club-join-requests

    public func joinRequests(clubID: String?) async -> CheinLoad<L08LiveJoinBoard> {
        guard let id = world.resolve(clubID) else { return .empty }
        guard world.clubs[id] != nil else { return .failed(message: L08LiveFail.gone) }
        let canReview = world.allows(\.review, id)
        return .loaded(L08LiveJoinBoard(clubID: id, canReview: canReview,
                                        requests: canReview ? (world.joinRequests[id] ?? []) : []))
    }

    public func reviewJoin(clubID: String, memberID: String, approve: Bool, reason: String?) async -> L08WriteResult {
        guard world.allows(\.review, clubID) else { return .rejected(message: L08FXWorld.refused) }
        guard let index = world.joinRequests[clubID]?.firstIndex(where: { $0.id == memberID }),
              let request = world.joinRequests[clubID]?.remove(at: index) else { return .notSent(message: nil) }
        if approve { world.addMember(clubID, id: request.id, name: request.name) }
        return .done
    }

    // club-roles

    public func clubRoles(clubID: String?, activityID: String?) async -> CheinLoad<L08LiveRoleBoard> {
        guard let id = world.resolve(clubID) else { return .empty }
        guard world.clubs[id] != nil else { return .failed(message: L08LiveFail.gone) }
        guard world.allows(\.roles, id) else { return .failed(message: L08LiveFail.forbidden) }
        var rows = world.assignments[id] ?? []
        if activityID != nil { rows = rows.filter { $0.roleCode.hasPrefix("EVENT_") } }
        let list = world.members[id] ?? []
        let ownerName = world.roleOwners[id] ?? list.first { $0.role == "owner" }?.name
        let pickable = list.filter { $0.role != "owner" }.map { L08LiveRoleMember(id: $0.id, name: $0.name) }
        return .loaded(L08LiveRoleBoard(clubID: id, activityID: activityID, ownerName: ownerName, assignments: rows,
                                        members: pickable, membersKnown: true))
    }

    public func assignRole(clubID: String, activityID: String?, memberID: String, roleCode: String,
                           phoneVisible: Bool) async -> L08WriteResult {
        guard world.allows(\.roles, clubID) else { return .rejected(message: L08FXWorld.refused) }
        if activityID != nil && !roleCode.hasPrefix("EVENT_") {
            return .rejected(message: "场次角色只能是活动负责人或签到员（测试数据）")
        }
        guard let member = world.members[clubID]?.first(where: { $0.id == memberID }) else { return .notSent(message: nil) }
        let row = L08LiveRoleAssignment(id: world.nextID("ra"), memberID: memberID, memberName: member.name,
                                        roleCode: roleCode, roleName: nil, until: nil,
                                        phoneVisible: roleCode == "EVENT_CHECKIN" && phoneVisible)
        world.assignments[clubID, default: []].append(row)
        return .done
    }

    public func revokeRole(clubID: String, activityID: String?, assignmentID: String) async -> L08WriteResult {
        guard world.allows(\.roles, clubID) else { return .rejected(message: L08FXWorld.refused) }
        guard let index = world.assignments[clubID]?.firstIndex(where: { $0.id == assignmentID }) else {
            return .notSent(message: nil)
        }
        world.assignments[clubID]?.remove(at: index)
        return .done
    }

    // club-notify

    public func notifyBoard(clubID: String?, activityID: String?) async -> CheinLoad<L08NotifyBoard> {
        guard let id = world.resolve(clubID) else { return .empty }
        guard world.clubs[id] != nil else { return .failed(message: L08LiveFail.gone) }
        guard world.allows(\.notify, id) else { return .failed(message: L08LiveFail.forbidden) }
        return .loaded(L08NotifyBoard(clubID: id, activityID: activityID, audiences: world.audiences[id] ?? []))
    }

    private func previewKey(_ clubID: String, _ activityID: String?, _ audience: String, _ title: String,
                            _ content: String) -> String {
        [clubID, activityID ?? "", audience, title, content].joined(separator: "\u{1F}")
    }

    private func recipients(_ clubID: String, _ audience: String) -> Int? {
        world.audiences[clubID]?.first { $0.id == audience }?.count
    }

    public func notifyPreview(clubID: String, activityID: String?, audience: String, title: String,
                              content: String) async -> L08NotifyPreview {
        guard world.allows(\.notify, clubID) else { return .failed(message: L08LiveFail.forbidden) }
        world.lastPreview = previewKey(clubID, activityID, audience, title, content)
        return .ready(recipients: recipients(clubID, audience))
    }

    public func notifySend(clubID: String, activityID: String?, audience: String, title: String,
                           content: String) async -> L08NotifySendResult {
        guard world.allows(\.notify, clubID) else { return .rejected(message: L08FXWorld.refused) }
        guard world.lastPreview == previewKey(clubID, activityID, audience, title, content) else {
            return .notSent(message: nil)
        }
        world.lastPreview = nil
        let total = recipients(clubID, audience) ?? 0
        let failed = total > 1 ? 1 : 0
        let campaign = L08NotifyCampaign(id: world.nextID("campaign"), total: total, delivered: total - failed,
                                         failed: failed, pending: 0, finished: true)
        world.campaigns[campaign.id] = campaign
        return .sent(campaign)
    }

    public func notifyStatus(clubID: String, activityID: String?, campaignID: String) async -> CheinLoad<L08NotifyCampaign> {
        guard let campaign = world.campaigns[campaignID] else { return .failed(message: L08LiveFail.gone) }
        return .loaded(campaign)
    }

    public func notifyRetry(clubID: String, activityID: String?, campaignID: String) async -> L08NotifySendResult {
        guard let old = world.campaigns[campaignID] else { return .notSent(message: nil) }
        let campaign = L08NotifyCampaign(id: old.id, total: old.total, delivered: old.total, failed: 0, pending: 0,
                                         finished: true)
        world.campaigns[campaignID] = campaign
        return .sent(campaign)
    }

    // club-badges

    private func canManageBadges(_ clubID: String) -> Bool {
        world.viewer(clubID).owner && world.perms.badges
    }

    public func clubBadges(clubID: String) async -> CheinLoad<L08LiveBadgeBoard> {
        guard world.clubs[clubID] != nil else { return .failed(message: L08LiveFail.gone) }
        guard let list = world.badges[clubID] else { return .failed(message: L08LiveFail.unavailable) }
        return .loaded(L08LiveBadgeBoard(clubID: clubID, owner: world.viewer(clubID).owner,
                                         canManage: canManageBadges(clubID), badges: list, notice: nil))
    }

    public func createBadge(clubID: String, name: String, about: String) async -> L08BadgeWriteResult {
        guard canManageBadges(clubID) else { return .needsReview(message: L08FXWorld.refused) }
        world.badges[clubID, default: []].append(L08LiveBadge(id: world.nextID("B"), name: name, detail: about))
        return .done(message: "徽章已创建（测试数据）")
    }

    public func badgeMembers(clubID: String, badgeID: String) async -> CheinLoad<[L08LiveBadgeMember]> {
        guard canManageBadges(clubID) else { return .failed(message: L08LiveFail.forbidden) }
        guard world.badges[clubID]?.contains(where: { $0.id == badgeID }) == true else {
            return .failed(message: L08LiveFail.gone)
        }
        let rows = (world.members[clubID] ?? []).map {
            L08LiveBadgeMember(id: $0.id, name: $0.name, avatarURL: $0.avatarURL, owner: $0.role == "owner")
        }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    public func grantBadge(clubID: String, badgeID: String, memberID: String) async -> L08BadgeWriteResult {
        guard canManageBadges(clubID),
              world.badges[clubID]?.contains(where: { $0.id == badgeID }) == true,
              world.members[clubID]?.contains(where: { $0.id == memberID }) == true else {
            return .needsReview(message: L08FXWorld.refused)
        }
        return .done(message: "徽章已发放（测试数据）")
    }
}

// MARK: - L08ClubAdminData

/// Fixture provider for `L08ClubAdminData`. `init(sharing:)` reuses a clubs provider's world, so edits show on the
/// club pages too; `init(_:)` builds its own.
@MainActor
public final class L08ClubAdminFixtureData: L08ClubAdminData {
    let world: L08FXWorld

    public init(_ doc: CheinFixtureNode) {
        world = L08FXWorld(doc)
    }

    public init(sharing clubs: L08ClubsFixtureData) {
        world = clubs.world
    }

    // club-edit

    public func editProfile(clubID: String?) async -> CheinLoad<L08EditProfile> {
        guard let id = world.resolve(clubID) else { return .empty }
        guard let base = world.clubs[id] else { return .failed(message: L08LiveFail.gone) }
        guard world.allows(\.edit, id) else { return .failed(message: L08LiveFail.forbidden) }
        let v = world.viewer(id)
        let extras = world.profiles[id]
        return .loaded(L08EditProfile(clubID: id, name: base.name, city: base.city, keywords: extras?.keywords ?? "",
                                      style: extras?.style ?? "", intro: base.intro,
                                      clubType: extras?.clubType ?? base.type, prefs: extras?.prefs ?? [],
                                      logoURL: base.logoURL, coverURL: base.coverURL,
                                      memberFirst: extras?.memberFirst ?? false, quota: extras?.quota ?? 0,
                                      needsReview: base.joinPolicy == 1, joinPolicySupported: true,
                                      owner: v.owner, admin: v.admin, canDissolve: v.owner && world.perms.dissolve,
                                      canUpload: world.perms.upload))
    }

    public func uploadClubImage(clubID: String, field: L08ImageField, image: Data) async -> L08ImageUploadResult {
        guard world.allows(\.edit, clubID), world.perms.upload else { return .unreadable }
        guard !image.isEmpty else { return .unreadable }
        let url = "https://example.com/fixture/upload-\(clubID)-\(field.rawValue).png"
        switch field {
        case .logo: world.clubs[clubID]?.logoURL = url
        case .cover: world.clubs[clubID]?.coverURL = url
        }
        return .staged(url: url)
    }

    public func saveProfile(clubID: String, form: L08EditForm) async -> L08WriteResult {
        guard world.clubs[clubID] != nil, world.allows(\.edit, clubID) else { return .rejected(message: L08FXWorld.refused) }
        world.clubs[clubID]?.name = form.name
        world.clubs[clubID]?.city = form.city
        world.clubs[clubID]?.intro = form.intro
        world.clubs[clubID]?.type = form.clubType
        world.clubs[clubID]?.joinPolicy = form.needsReview ? 1 : 0
        world.profiles[clubID] = L08FXWorld.ProfileExtras(keywords: form.keywords, style: form.style,
                                                          clubType: form.clubType, prefs: form.prefs,
                                                          memberFirst: form.memberFirst, quota: form.quota)
        return .done
    }

    private func canDissolve(_ clubID: String) -> Bool {
        world.viewer(clubID).owner && world.perms.dissolve
    }

    public func dissolveBlockers(clubID: String) async -> CheinLoad<[L08DissolveBlocker]> {
        guard world.clubs[clubID] != nil else { return .failed(message: L08LiveFail.gone) }
        guard canDissolve(clubID) else { return .failed(message: L08LiveFail.forbidden) }
        let rows = world.blockers[clubID] ?? []
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    public func dissolveClub(clubID: String) async -> L08WriteResult {
        guard world.clubs[clubID] != nil, canDissolve(clubID) else { return .rejected(message: L08FXWorld.refused) }
        if !(world.blockers[clubID] ?? []).isEmpty {
            return .rejected(message: "还有未处理的退款或结算（测试数据）")
        }
        world.owned.removeAll { $0 == clubID }
        world.joined.removeAll { $0 == clubID }
        world.nearby.removeAll { $0 == clubID }
        world.clubOrder.removeAll { $0 == clubID }
        world.clubs[clubID] = nil
        world.viewers[clubID] = nil
        return .done
    }

    // club-ai-plan

    public var offersAIPlan: Bool { false }

    public func aiPlan(clubID: String?, idea: String, people: Int?) async -> L08AIPlanResult {
        switch world.perms.aiPlan {
        case "plans": return world.aiPlans.isEmpty ? .failed : .plans(world.aiPlans)
        case "quota": return .quota
        default: return .unavailable
        }
    }

    // club-group-code

    public func codeSessions(clubID: String?, topicID: String) async -> CheinLoad<[L08CodeSession]> {
        guard world.perms.groupCode, !world.codeSessions.isEmpty else { return .empty }
        return .loaded(world.codeSessions)
    }

    public func issueGroupCode(clubID: String?, topicID: String?, activityID: String) async -> L08GroupCodeResult {
        guard world.perms.groupCode else { return .noPermission }
        // As the server answers: a long signed code and its picture inline, for five minutes.
        let code = "fixture-group-code-\(activityID)-not-signed"
        return .issued(L08GroupCodeTicket(code: code, imagePNG: L08FXCodePicture.png(code), imageURL: "", seconds: 300))
    }
}

/// The inline QR picture of a scripted group code.
enum L08FXCodePicture {
    static func png(_ text: String) -> Data? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let small: CIImage = filter.outputImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let large: CIImage = small.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        return CIContext().pngRepresentation(of: large, format: .RGBA8, colorSpace: space)
    }
}
#endif
