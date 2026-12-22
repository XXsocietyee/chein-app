import Foundation
import CheinDesign
import CheinRoute
import L10Teams

/// Live 找队友 (pick-up teams) for the L10 lane over Core `ClubLoopClient`, behind the `pickupTeams` switch.
/// Join retries after an unknown outcome reuse the same `requestId` (kept by the client per team).
@MainActor final class L10PickupLive: L10PickupData {
    private let flags: ClubLoopFlags
    private let client: ClubLoopClient

    init(session: AppSession, flags: ClubLoopFlags) {
        self.flags = flags
        self.client = ClubLoopFlags.client(session: session, flags: flags)
    }

    func isOn() async -> Bool { await flags.isOn(.pickupTeams) }

    func pickupBoard(activityID: Int) async -> CheinLoad<L10PickupBoard> {
        do {
            let list = try await client.pickupTeams(activityID: activityID)
            let teams = list.teams.map { team in
                L10PickupBoardTeam(id: team.teamId, title: team.title ?? "", joinedCount: team.joinedCount,
                              maxMembers: min(team.maxMembers, L10PickupRule.memberRange.upperBound),
                              full: team.full ?? (team.joinedCount >= team.maxMembers), mine: team.mine == true,
                              members: (team.members ?? []).map {
                                  L10PickupMember(name: $0.nickname ?? "", avatarURL: $0.avatar ?? "", verified: $0.verified == true,
                                                  leader: $0.leader == true)
                              },
                              canJoin: team.canJoin == true, joinBlockers: team.joinBlockers ?? [])
            }
            return .loaded(L10PickupBoard(activityID: list.activity.activityId, activityName: list.activity.name ?? "",
                                          startsAt: list.activity.startAt.map(ClubLoopTime.date(epochMs:)),
                                          dissolvesAt: list.activity.dissolveAt.map(ClubLoopTime.date(epochMs:)),
                                          recruitOpen: list.activity.recruitOpen, hasTicket: list.viewer.hasTicket,
                                          verified: list.viewer.verified, myTeamID: list.viewer.myTeamId,
                                          canCreate: list.viewer.canCreate == true,
                                          maxMembers: L10PickupRule.clampedMax(list.maxMembersLimit), teams: teams))
        } catch {
            switch ClubLoopMapping.failure(error) {
            case .featureOff, .notConfigured, .productionRefused: return .failed(message: L10PickupFail.off)
            case .signedOut: return .failed(message: L10PickupFail.signedOut)
            default: return .failed(message: L10PickupFail.offline)
            }
        }
    }

    func createPickupTeam(activityID: Int, maxMembers: Int, title: String?) async -> L10PickupWrite {
        guard L10PickupRule.memberRange.contains(maxMembers) else {
            return .notSent(message: CheinCopy(zh: "找队友队伍人数须为 2–4 人", en: "Pick-up teams hold 2–4 people"))
        }
        do {
            let created = try await client.createPickupTeam(activityID: activityID, maxMembers: maxMembers, title: title)
            return .done(teamID: created.teamId, inviteCode: created.inviteCode, alreadyJoined: false)
        } catch {
            return Self.write(ClubLoopMapping.failure(error))
        }
    }

    func joinPickupTeam(teamID: Int) async -> L10PickupWrite {
        do {
            let joined = try await client.joinPickupTeam(teamID: teamID)
            return .done(teamID: joined.teamId, inviteCode: nil, alreadyJoined: joined.alreadyJoined == true)
        } catch {
            return Self.write(ClubLoopMapping.failure(error))
        }
    }

    private static func write(_ failure: ClubLoopFailure) -> L10PickupWrite {
        switch failure {
        case .featureOff: return .off
        case .signedOut: return .signedOut
        case .rejected(_, let reason, _, _): return .rejected(code: reason, message: ClubLoopMapping.copy(failure))
        case .unknown, .offline, .malformed: return .unknown(message: ClubLoopMapping.copy(failure))
        case .notConfigured, .productionRefused, .invalidInput: return .notSent(message: ClubLoopMapping.copy(failure))
        }
    }
}

@MainActor
enum L10PickupLiveRegistration {
    static func register(_ session: AppSession, flags: ClubLoopFlags) {
        CheinData.register(L10PickupData.self, L10PickupLive(session: session, flags: flags))
    }
}
