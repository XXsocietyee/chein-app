import Combine
import Foundation
import CheinRoute

/// Report and block for every CheinUI lane, over the same UGC safety context the old screens use
/// (`makeUGCSafetyContext`): community posts and comments, members, clubs and events through the community
/// report routes, topics through `api/topic/report`, blocks through `api/im/block` / `api/im/unblock`.
/// Club posts and their comments go to `api/club/post/report` and `api/club/post/comment/report`, which take a
/// JSON body `{id}`.
@MainActor
final class CheinSafetyLive: CheinSafetyData {
    private weak var session: AppSession?
    private let context: UGCSafetyContext
    private var sink: AnyCancellable?

    init(session: AppSession) {
        self.session = session
        context = session.makeUGCSafetyContext()
        _ = context.isBlocked(memberID: nil)
        sink = context.blockedStore.$blockedMemberIDs.sink { ids in
            CheinBlocked.shared.replace(ids)
        }
    }

    var isSignedIn: Bool { session?.account != nil && session?.token != nil }
    var viewerID: Int? { session?.account?.id }

    func report(_ target: CheinReportTarget, reason: String, note: String) async -> CheinSafetyResult {
        guard isSignedIn else { return .signedOut }
        let label = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = CheinReportReason.matching(label).rawValue
        switch target {
        case .clubPost(_, let postID):
            return await clubReport(path: "api/club/post/report", id: postID)
        case .clubPostComment(let id):
            return await clubReport(path: "api/club/post/comment/report", id: id)
        default:
            break
        }
        let option = UGCReportReasonOption(code: code, label: label.isEmpty ? "其他" : label)
        do {
            _ = try await context.submitReport(target: Self.ugcTarget(target), reason: option, details: note,
                                               policyVersion: UGCReportReasonOption.fallbackPolicyVersion)
            return .done
        } catch {
            return Self.result(error)
        }
    }

    func block(memberID: Int, name: String) async -> CheinSafetyResult {
        guard isSignedIn else { return .signedOut }
        guard memberID > 0, context.canActOnAuthor(memberID: memberID) else { return .failed(message: nil) }
        do {
            try await context.blockUser(memberID: memberID, authorName: nil)
            rememberName(name, for: memberID)
            return .done
        } catch {
            return Self.result(error)
        }
    }

    func unblock(memberID: Int) async -> CheinSafetyResult {
        guard isSignedIn else { return .signedOut }
        do {
            try await context.unblockUser(memberID: memberID, authorName: nil)
            return .done
        } catch {
            return Self.result(error)
        }
    }

    /// The backend stores blocks (`im_block`) but has no route that lists them, so this is the set this device
    /// blocked or unblocked through the server, newest name first.
    func blockedMembers() async -> CheinLoad<CheinBlockedList> {
        guard isSignedIn else { return .failed(message: "signed-out") }
        _ = context.isBlocked(memberID: nil)
        let names = storedNames()
        let members = context.blockedStore.blockedMemberIDs.sorted().map { id in
            CheinBlockedMember(id: id, name: names[String(id)] ?? "")
        }
        if members.isEmpty { return .empty }
        return .loaded(CheinBlockedList(members: members, deviceOnly: true))
    }

    // MARK: - Helpers

    private static func ugcTarget(_ target: CheinReportTarget) -> UGCSafetyReportTarget {
        switch target {
        case .post(let id): return .community(targetType: .content, targetID: id)
        case .comment(let id): return .community(targetType: .comment, targetID: id)
        case .clubPost(let clubID, let postID): return .clubPost(clubID: clubID, postID: postID)
        case .clubPostComment(let id): return .clubPostComment(commentID: id)
        case .topic(let id): return .topic(id: id)
        case .member(let id): return .member(memberID: id)
        case .club(let id): return .community(targetType: .club, targetID: id)
        case .activity(let id): return .activity(activityID: id)
        }
    }

    private static func result(_ error: Error) -> CheinSafetyResult {
        switch error as? UGCContentSafetyError {
        case .signedOut?: return .signedOut
        case .serverRejected(let message)?: return .failed(message: message)
        default: return .failed(message: nil)
        }
    }

    private func clubReport(path: String, id: Int) async -> CheinSafetyResult {
        guard id > 0 else { return .failed(message: nil) }
        guard let session, let token = session.token,
              let base = session.regionalConfiguration?.apiConfiguration?.baseURL else { return .signedOut }
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["id": id], options: [.sortedKeys])
        do {
            let (data, status) = try await session.runtimeHTTPTransport.send(request)
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let code = (json?["code"] as? Int) ?? (json?["code"] as? String).flatMap(Int.init)
            let message = json?["msg"] as? String
            guard (200..<300).contains(status), code == nil || code == 200 else {
                return status == 401 || code == 401 ? .signedOut : .failed(message: message)
            }
            return .done
        } catch {
            return .failed(message: nil)
        }
    }

    private var namesKey: String {
        let realm = session?.regionalConfiguration?.apiConfiguration?.baseURL.absoluteString ?? "default"
        return "questify.chein.blocked.names.\(realm).\(viewerID ?? 0)"
    }

    private func storedNames() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: namesKey) as? [String: String] ?? [:]
    }

    private func rememberName(_ name: String, for memberID: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var names = storedNames()
        names[String(memberID)] = trimmed
        UserDefaults.standard.set(names, forKey: namesKey)
    }
}

@MainActor
enum CheinSafetyLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any CheinSafetyData).self, CheinSafetyLive(session: session))
    }
}
