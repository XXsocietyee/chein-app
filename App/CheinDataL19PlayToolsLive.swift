import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// v4 (owner 12-19): the play-session 更多 tools sheet on the readers the old play screen already uses.
/// - 联系主办 / 联系商家: `PlayContact.read` → GET api/play/contact (dial only; nothing about the player is sent).
/// - 同行者榜: `PlayExperienceCoordinator.readLeaderboard()` → GET api/play/leaderboard.
/// - 队伍位置 / pinned 广播: `loadLead()` → GET api/club/lead/team-progress (arrived / total / members / broadcast).
///   There is no per-member position endpoint, so members carry no map point.
/// - 队伍广播: leaders only, `performLead(.broadcast)` → POST api/club/lead/broadcast. Players have no endpoint.
@MainActor final class L19PlayToolsLive: L19PlayToolsData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func l19Contact(scope: L19PlayScope) async -> L19PlayContactInfo? {
        guard let session, let accountID = session.account?.id, accountID > 0,
              let token = session.token, AuthRequestBuilder.isValidToken(token),
              let api = session.regionalConfiguration?.apiConfiguration,
              let client = try? PlayRuntimeClient(configuration: api, transport: session.runtimeHTTPTransport, token: token),
              let contact = await PlayContact.read(client: client, scope: Self.core(scope), currentNodeID: nil) else { return nil }
        return L19PlayContactInfo(merchant: contact.merchant, name: contact.name, phone: contact.phone)
    }

    func l19Board(scope: L19PlayScope) async -> CheinLoad<L19BoardRead> {
        guard let runtime = await runtime(scope) else { return .empty }
        do {
            let board = try await runtime.readLeaderboard()
            let rows = board.entries.map { L19BoardRow(id: $0.id, rank: $0.rank, name: $0.name ?? "", score: $0.score) }
            let me = L19BoardRow(id: board.me.id, rank: board.me.rank, name: board.me.name ?? "", score: board.me.score)
            return .loaded(L19BoardRead(rows: rows, me: me))
        } catch {
            return .failed(message: "")
        }
    }

    func l19Team(scope: L19PlayScope) async -> CheinLoad<L19TeamRead> {
        guard case .activity = scope, let runtime = await runtime(scope) else { return .empty }
        await runtime.loadLead()
        guard let lead = runtime.lead else { return runtime.leadReadFailed ? .failed(message: "") : .empty }
        guard lead.exists else { return .empty }
        let me = session?.account?.id
        let members = lead.members.map { member in
            L19TeamMember(
                id: member.id,
                name: member.name ?? "",
                leader: member.isLeader,
                me: member.id == me,
                arrived: member.arrived,
                detail: member.done.map { CheinCopy(zh: "已完成 \($0) 站", en: "\($0) stops done") }
            )
        }
        return .loaded(L19TeamRead(
            teamName: lead.chapterName ?? "",
            arrived: lead.arrived ?? members.filter(\.arrived).count,
            total: lead.total ?? members.count,
            isLeader: lead.isLeader,
            members: members,
            broadcast: lead.broadcast.flatMap { $0.isEmpty ? nil : $0 }
        ))
    }

    func l19Broadcast(scope: L19PlayScope, text: String) async -> L19BroadcastOutcome {
        guard case .activity = scope, let runtime = await runtime(scope) else { return .unavailable }
        if runtime.lead == nil { await runtime.loadLead() }
        guard runtime.lead?.isLeader == true else { return .unavailable }
        await runtime.performLead(.broadcast, text: text)
        if runtime.leaderOutcomeUnknown { return .unknown }
        if runtime.lead?.broadcast == text { return .sent(reached: runtime.lead?.total ?? 0) }
        return .refused("没发出，请稍后再试")
    }

    private func runtime(_ scope: L19PlayScope) async -> PlayExperienceCoordinator? {
        guard let session, scope.id > 0, let runtime = session.playExperience(for: Self.core(scope)) else { return nil }
        if runtime.snapshot == nil { await runtime.load() }
        return runtime.snapshot == nil ? nil : runtime
    }

    private static func core(_ scope: L19PlayScope) -> PlaySessionScope {
        switch scope {
        case .activity(let id): return .activity(id)
        case .topic(let id): return .topic(id)
        }
    }
}
