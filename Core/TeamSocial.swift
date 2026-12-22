import Foundation
import Observation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// r17 L15 team social layer (roadmap #19), mirroring the mini-program
// `pages/playkit/utils/team-social.js` and `pages/play/utils/team-social.js`:
// synced session (leader pause / follow the leader), team accusation (one vote per member + recap),
// imposter mode (server picks one member in secret; reveal at the vote) and rendezvous beats.
// Every secret stays on the server: only the imposter receives the goal, and ballots arrive after the reveal.
// The team vote never judges a case: each member still confirms their own accusation through SUBMIT_QA.

/// `GET /api/team/social/state`, validated. `available == false` means not in a team: draw nothing.
public struct TeamSocialState: Equatable {
    public struct Option: Equatable, Identifiable { public let id: String; public let label: String }
    public struct Tally: Equatable, Identifiable { public let id: String; public let label: String; public let count: Int }
    public struct Ballot: Equatable, Identifiable { public let id: Int; public let name: String; public let label: String }
    public struct Reveal: Equatable { public let name: String; public let goal: String; public let caught: Bool }
    public struct Result: Equatable {
        public let choice: String?
        public let label: String?
        public let tie: Bool
        public let tally: [Tally]
        public let ballots: [Ballot]
        public let imposter: Reveal?
    }
    public enum VoteKind: String, Equatable { case accuse = "ACCUSE", imposter = "IMPOSTER" }
    public struct Vote: Equatable {
        public let id: String
        public let kind: VoteKind
        public let options: [Option]
        public let closed: Bool
        public let voted: Int
        public let total: Int
        public let myChoice: String?
        public let result: Result?
    }
    public enum ImposterRole: String, Equatable { case imposter = "IMPOSTER", crew = "CREW" }

    public let available: Bool
    public let isLeader: Bool
    public let memberCount: Int
    public let paused: Bool
    public let leaderName: String?
    public let leaderNodeID: Int?
    public let leaderNodeName: String?
    public let imposterEligible: Bool
    public let imposterOn: Bool
    /// The club director took over imposter mode: the leader can no longer change it.
    public let imposterManaged: Bool
    public let imposterRole: ImposterRole?
    /// Only for the imposter.
    public let imposterGoal: String?
    public let imposterRevealed: Bool
    public let vote: Vote?

    public static let unavailable = TeamSocialState(available: false, isLeader: false, memberCount: 0, paused: false, leaderName: nil,
        leaderNodeID: nil, leaderNodeName: nil, imposterEligible: false, imposterOn: false, imposterManaged: false,
        imposterRole: nil, imposterGoal: nil, imposterRevealed: false, vote: nil)

    init(available: Bool, isLeader: Bool, memberCount: Int, paused: Bool, leaderName: String?, leaderNodeID: Int?,
         leaderNodeName: String?, imposterEligible: Bool, imposterOn: Bool, imposterManaged: Bool,
         imposterRole: ImposterRole?, imposterGoal: String?, imposterRevealed: Bool, vote: Vote?) {
        self.available = available; self.isLeader = isLeader; self.memberCount = memberCount; self.paused = paused
        self.leaderName = leaderName; self.leaderNodeID = leaderNodeID; self.leaderNodeName = leaderNodeName
        self.imposterEligible = imposterEligible; self.imposterOn = imposterOn; self.imposterManaged = imposterManaged
        self.imposterRole = imposterRole; self.imposterGoal = imposterGoal; self.imposterRevealed = imposterRevealed; self.vote = vote
    }

    /// Nil for a malformed reply (the caller keeps its last good state).
    public init?(_ data: PlayWireValue) {
        guard data.object != nil else { return nil }
        guard data["available"].bool == true else {
            self.init(available: false, isLeader: false, memberCount: 0, paused: false, leaderName: nil, leaderNodeID: nil,
                      leaderNodeName: nil, imposterEligible: false, imposterOn: false, imposterManaged: false,
                      imposterRole: nil, imposterGoal: nil, imposterRevealed: false, vote: nil)
            return
        }
        let sync = data["sync"], imp = data["imposter"]
        func text(_ v: PlayWireValue) -> String? {
            let t = (v.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        var vote: Vote?
        if data["vote"].object != nil {
            let raw = data["vote"]
            guard let id = text(raw["id"]), let kind = VoteKind(rawValue: raw["kind"].text ?? "") else { return nil }
            let options = (raw["options"].array ?? []).compactMap { o -> Option? in
                guard let oid = text(o["id"]) else { return nil }
                return Option(id: oid, label: text(o["label"]) ?? "")
            }
            var result: Result?
            if raw["closed"].bool == true, raw["result"].object != nil {
                let r = raw["result"]
                let tally = (r["tally"].array ?? []).compactMap { t -> Tally? in
                    guard let tid = text(t["id"]) else { return nil }
                    return Tally(id: tid, label: text(t["label"]) ?? "", count: max(0, t["count"].integer ?? 0))
                }
                let ballots = (r["ballots"].array ?? []).enumerated().map { index, b in
                    Ballot(id: index, name: text(b["name"]) ?? "", label: text(b["label"]) ?? "")
                }
                var reveal: Reveal?
                if r["imposter"].object != nil {
                    reveal = Reveal(name: text(r["imposter"]["name"]) ?? "", goal: text(r["imposter"]["goal"]) ?? "",
                                    caught: r["imposter"]["caught"].bool == true)
                }
                result = Result(choice: text(r["choice"]), label: text(r["label"]), tie: r["tie"].bool != false,
                                tally: tally, ballots: ballots, imposter: reveal)
            }
            vote = Vote(id: id, kind: kind, options: options, closed: raw["closed"].bool == true,
                        voted: max(0, raw["voted"].integer ?? 0), total: max(0, raw["total"].integer ?? 0),
                        myChoice: text(raw["myChoice"]), result: result)
        }
        let on = imp["on"].bool == true
        self.init(available: true, isLeader: data["isLeader"].bool == true, memberCount: max(0, data["memberCount"].integer ?? 0),
                  paused: sync["paused"].bool == true, leaderName: text(sync["leaderName"]),
                  leaderNodeID: sync["leaderNodeId"].integer.flatMap { $0 > 0 ? $0 : nil }, leaderNodeName: text(sync["leaderNodeName"]),
                  imposterEligible: imp["eligible"].bool == true, imposterOn: on, imposterManaged: imp["managed"].bool == true,
                  imposterRole: on ? ImposterRole(rawValue: imp["role"].text ?? "") : nil,
                  imposterGoal: on ? text(imp["goal"]) : nil, imposterRevealed: imp["revealed"].bool == true, vote: vote)
    }

    // MARK: the same decisions as the mini-program socialView

    /// A member (not the leader) on another station than the leader's: offer "follow the leader".
    public func follow(currentNodeID: Int?) -> Int? {
        guard available, !isLeader, let leaderNodeID, leaderNodeID != currentNodeID else { return nil }
        return leaderNodeID
    }
    /// The pause cover blocks members only; the leader keeps playing to resume.
    public var blocksMember: Bool { available && paused && !isLeader }
    /// Failed state reads in a row after which the member pause cover lifts (the leader's phone may be gone).
    public static let pauseCoverFailedReadLimit = 3
    /// The member pause cover shows only while the last good read said paused and fewer than
    /// `pauseCoverFailedReadLimit` reads in a row have failed since. A successful read resets the count.
    public func coversMember(failedReads: Int) -> Bool {
        blocksMember && failedReads < Self.pauseCoverFailedReadLimit
    }
    public var canToggleImposter: Bool { available && isLeader && imposterEligible && !imposterManaged }
    public var canOpenImposterVote: Bool {
        available && isLeader && imposterOn && !imposterRevealed && !imposterManaged && !(vote.map { !$0.closed } ?? false)
    }
    public var canCloseVote: Bool {
        guard available, isLeader, let vote, !vote.closed else { return false }
        return !(vote.kind == .imposter && imposterManaged)
    }
    /// The suspect id the team agreed on (nil on a tie or before the reveal).
    public var teamAccusationPick: String? {
        guard let vote, vote.kind == .accuse, vote.closed, let result = vote.result, !result.tie else { return nil }
        return result.choice
    }
}

/// `encounter.rendezvous`: the station opens when the whole team is here, or after `timeoutSec`.
public struct JourneyRendezvous: Equatable {
    public let open: Bool
    public let timedOut: Bool
    public let total: Int
    public let arrived: Int
    public let waiting: [String]
    public let waitSeconds: Int
    public let title: String?
    public let body: String?

    public init?(encounter: PlayWireValue) {
        let r = encounter["rendezvous"]
        guard r.object != nil else { return nil }
        func text(_ v: PlayWireValue) -> String? {
            let t = (v.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        open = r["open"].bool == true; timedOut = r["timedOut"].bool == true
        total = max(0, r["total"].integer ?? 0); arrived = max(0, r["arrived"].integer ?? 0)
        waiting = (r["waiting"].array ?? []).compactMap(text)
        waitSeconds = max(0, r["waitSeconds"].integer ?? 0)
        title = open ? text(r["title"]) : nil; body = open ? text(r["body"]) : nil
    }

    /// An open meeting point without author text draws nothing (mini-program meetView returns null).
    public var showsCard: Bool { !open || title != nil || body != nil }
    /// Whole minutes left, rounded up (mini-program `Math.ceil(sec / 60)`).
    public var waitMinutes: Int { (waitSeconds + 59) / 60 }
}

/// `encounter.roleView.requiredFragments`: how many clue pieces exist and how many this member holds.
public struct JourneyRoleFragments: Equatable {
    public let total: Int
    public let held: Int
}

/// Director console row (`GET /api/team/social/director`).
public struct TeamSocialDirectorTeam: Equatable, Identifiable {
    public struct Member: Equatable, Identifiable { public let id: Int; public let name: String }
    public let id: Int
    public let title: String
    public let memberCount: Int
    public let members: [Member]
    public let imposterOn: Bool
    public let imposterMemberID: Int?
    public let imposterName: String?
    public let goal: String?
    public let revealed: Bool
    public let paused: Bool
    public let voteOpen: Bool
    public let voted: Int
    public let voteTotal: Int

    public static func list(_ data: PlayWireValue) -> [TeamSocialDirectorTeam] {
        (data["teams"].array ?? []).compactMap { row in
            guard let id = row["teamId"].integer, id > 0 else { return nil }
            let imp = row["imposter"], vote = row["vote"]
            let members = (row["members"].array ?? []).compactMap { m -> Member? in
                guard let mid = m["memberId"].integer, mid > 0 else { return nil }
                return Member(id: mid, name: m["name"].text ?? "")
            }
            let open = vote.object != nil && vote["closed"].bool != true
            return TeamSocialDirectorTeam(id: id, title: row["title"].text ?? "", memberCount: max(0, row["memberCount"].integer ?? 0),
                members: members, imposterOn: imp["on"].bool == true, imposterMemberID: imp["memberId"].integer,
                imposterName: imp["name"].text, goal: imp["goal"].text, revealed: imp["revealed"].bool == true,
                paused: row["paused"].bool == true, voteOpen: open, voted: max(0, vote["voted"].integer ?? 0),
                voteTotal: max(0, vote["total"].integer ?? 0))
        }
    }
}

public enum TeamSocialDirectorAction: String, CaseIterable { case on = "ON", off = "OFF", assign = "ASSIGN", goal = "GOAL", openVote = "OPEN_VOTE", closeVote = "CLOSE_VOTE", resume = "RESUME" }

// MARK: routes (one request each, no retry)

extension PlayerGapService {
    /// Every r17 L15 route this service may build, relative to the API base.
    public static let teamSocialPaths: Set<String> = [
        "api/team/social/state", "api/team/social/sync", "api/team/social/imposter",
        "api/team/social/vote/open", "api/team/social/vote/cast", "api/team/social/vote/close",
        "api/team/social/director"
    ]
    public static let teamSocialPollSeconds: UInt64 = 6
    /// The server said this player has no team: look again once a minute instead of every 6 s.
    public static let teamSocialNoTeamPollSeconds: UInt64 = 60
    /// Seconds until the next state read, or nil to stop polling until the screen opens again (401).
    public static func teamSocialNextPollSeconds(unauthorized: Bool, noTeam: Bool) -> UInt64? {
        if unauthorized { return nil }
        return noTeam ? teamSocialNoTeamPollSeconds : teamSocialPollSeconds
    }
    public static let rendezvousRecheckSeconds: UInt64 = 8

    private func socialGet(_ path: String, query: [String: String]) async -> PlayerGapReply {
        guard let request = try? makeRequest(path, method: "GET", query: query) else { return .unknown }
        return await send(request)
    }
    private func socialPost(_ path: String, json: [String: PlayWireValue]) async -> PlayerGapReply {
        guard let request = try? makeRequest(path, method: "POST", json: json) else { return .unknown }
        return await send(request)
    }

    public func teamSocialState(activityID: Int) async -> PlayerGapReply {
        guard activityID > 0 else { return .unknown }
        return await socialGet("api/team/social/state", query: ["activityId": String(activityID)])
    }
    public enum TeamSyncAction: String { case pause = "PAUSE", resume = "RESUME", lead = "LEAD" }
    public func teamSocialSync(activityID: Int, action: TeamSyncAction, nodeID: Int? = nil) async -> PlayerGapReply {
        guard activityID > 0, action != .lead || (nodeID ?? 0) > 0 else { return .unknown }
        var body: [String: PlayWireValue] = ["activityId": .int(activityID), "action": .string(action.rawValue)]
        if let nodeID, nodeID > 0 { body["nodeId"] = .int(nodeID) }
        return await socialPost("api/team/social/sync", json: body)
    }
    public func teamSocialImposter(activityID: Int, on: Bool) async -> PlayerGapReply {
        guard activityID > 0 else { return .unknown }
        return await socialPost("api/team/social/imposter", json: ["activityId": .int(activityID), "on": .bool(on)])
    }
    /// ACCUSE options are the server's suspects from the accusation kit; IMPOSTER options come from the server.
    public func teamSocialOpenVote(activityID: Int, kind: TeamSocialState.VoteKind, nodeID: Int? = nil,
                                   options: [TeamSocialState.Option] = []) async -> PlayerGapReply {
        guard activityID > 0, kind == .imposter || options.count >= 2 else { return .unknown }
        var body: [String: PlayWireValue] = ["activityId": .int(activityID), "kind": .string(kind.rawValue)]
        if let nodeID, nodeID > 0 { body["nodeId"] = .int(nodeID) }
        if kind == .accuse {
            let rows: [PlayWireValue] = options.prefix(8).map { option in
                PlayWireValue.object(["id": .string(option.id), "label": .string(String(option.label.prefix(24)))])
            }
            body["options"] = .array(rows)
        }
        return await socialPost("api/team/social/vote/open", json: body)
    }
    public func teamSocialCast(activityID: Int, voteID: String, choice: String) async -> PlayerGapReply {
        guard activityID > 0, !voteID.isEmpty, !choice.isEmpty else { return .unknown }
        return await socialPost("api/team/social/vote/cast", json: ["activityId": .int(activityID), "voteId": .string(voteID), "choice": .string(choice)])
    }
    public func teamSocialClose(activityID: Int, voteID: String) async -> PlayerGapReply {
        guard activityID > 0, !voteID.isEmpty else { return .unknown }
        return await socialPost("api/team/social/vote/close", json: ["activityId": .int(activityID), "voteId": .string(voteID)])
    }
    public func teamSocialDirector(clubID: Int, activityID: Int) async -> PlayerGapReply {
        guard clubID > 0, activityID > 0 else { return .unknown }
        return await socialGet("api/team/social/director", query: ["clubId": String(clubID), "activityId": String(activityID)])
    }
    public func teamSocialDirectorAct(clubID: Int, activityID: Int, teamID: Int, action: TeamSocialDirectorAction,
                                      memberID: Int? = nil, goal: String? = nil) async -> PlayerGapReply {
        guard clubID > 0, activityID > 0, teamID > 0 else { return .unknown }
        var body: [String: PlayWireValue] = ["clubId": .int(clubID), "activityId": .int(activityID), "teamId": .int(teamID),
                                             "action": .string(action.rawValue)]
        if let memberID, memberID > 0 { body["memberId"] = .int(memberID) }
        if let goal = goal?.trimmingCharacters(in: .whitespacesAndNewlines), !goal.isEmpty { body["goal"] = .string(String(goal.prefix(60))) }
        return await socialPost("api/team/social/director", json: body)
    }
}

// MARK: coordinator

/// Memory-only team state for one activity. The host polls `refresh()` every 6 s while the scene is active.
@MainActor @Observable public final class TeamSocialCoordinator {
    public let activityID: Int
    public private(set) var state: TeamSocialState = .unavailable
    public private(set) var busy = false
    /// Server refusal text (or nil); the view shows it once.
    public private(set) var message: String?
    /// State reads that failed in a row (no reply, refusal, malformed body or 401); a good read sets it to 0.
    public private(set) var failedReads = 0
    /// The last good read said this player is not in a team.
    public private(set) var noTeam = false
    /// The server answered 401: polling stops until the screen opens again.
    public private(set) var unauthorized = false
    private let service: PlayerGapService
    private var lastLead: Int?

    public init(service: PlayerGapService, activityID: Int) { self.service = service; self.activityID = activityID }

    /// The member pause cover, lifted after `TeamSocialState.pauseCoverFailedReadLimit` failed reads in a row.
    public var coversMember: Bool { state.coversMember(failedReads: failedReads) }
    /// Seconds until the host polls again, or nil to stop.
    public var nextPollSeconds: UInt64? { PlayerGapService.teamSocialNextPollSeconds(unauthorized: unauthorized, noTeam: noTeam) }

    public func refresh() async {
        let reply = await service.teamSocialState(activityID: activityID)
        if case .ok(let data, _) = reply, let next = TeamSocialState(data) {
            failedReads = 0
            noTeam = !next.available
        } else {
            failedReads += 1
        }
        apply(reply, write: false)
    }

    /// The leader reports the station they opened, so members can follow.
    public func reportLeaderNode(_ nodeID: Int?) async {
        guard state.isLeader, let nodeID, nodeID > 0, nodeID != lastLead else { return }
        lastLead = nodeID
        apply(await service.teamSocialSync(activityID: activityID, action: .lead, nodeID: nodeID), write: false)
    }
    public func togglePause() async { await write { await $0.teamSocialSync(activityID: self.activityID, action: self.state.paused ? .resume : .pause) } }
    public func toggleImposter() async { await write { await $0.teamSocialImposter(activityID: self.activityID, on: !self.state.imposterOn) } }
    public func openImposterVote() async { await write { await $0.teamSocialOpenVote(activityID: self.activityID, kind: .imposter) } }
    public func openAccusation(options: [TeamSocialState.Option], nodeID: Int?) async {
        await write { await $0.teamSocialOpenVote(activityID: self.activityID, kind: .accuse, nodeID: nodeID, options: options) }
    }
    public func cast(_ choice: String) async {
        guard let vote = state.vote, !vote.closed else { return }
        await write { await $0.teamSocialCast(activityID: self.activityID, voteID: vote.id, choice: choice) }
    }
    public func closeVote() async {
        guard let vote = state.vote else { return }
        await write { await $0.teamSocialClose(activityID: self.activityID, voteID: vote.id) }
    }
    public func clearMessage() { message = nil }

    private func write(_ call: (PlayerGapService) async -> PlayerGapReply) async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        apply(await call(service), write: true)
    }
    private func apply(_ reply: PlayerGapReply, write: Bool) {
        switch reply {
        case .ok(let data, _):
            if let next = TeamSocialState(data) { state = next }
        case .refused(_, let text):
            if write { message = text }
        case .unauthorized:
            state = .unavailable
            unauthorized = true
        case .retryable(let text):
            // This line's PlayerGapReply: a server sentence that is not a proven refusal; show it, the player may retry.
            if write { message = text }
        case .unknown:
            break
        }
    }
}
