import Combine
import Foundation
import UIKit
import CheinRoute

/// Report and block for every CheinUI lane, over the same UGC safety context the old screens use
/// (`makeUGCSafetyContext`): community posts and comments, members, clubs and events through the community
/// report routes, topics through `api/topic/report`, blocks through `api/im/block` / `api/im/unblock`.
/// Club posts and their comments go to `api/club/post/report` and `api/club/post/comment/report`, which take a
/// JSON body `{id}`.
///
/// Blocked list: when `api/native/blacklist/list` is offered on this host (route capability + the session's blacklist
/// approval, chengyin #385) the list is the server's own paged list and unblock goes through the versioned
/// `api/native/blacklist/unblock` with receipt recovery. When the route is absent (not allowlisted, no approval, or a
/// 404 from the host) it falls back to the blocks this device made, with the "this device only" footnote.
///
/// The list is also read once for each sign-in without the page, so people blocked on another phone are hidden here too.
@MainActor
final class CheinSafetyLive: CheinSafetyData {
    private weak var session: AppSession?
    private let context: UGCSafetyContext
    private var sink: AnyCancellable?
    /// The server list visit that backs the rows on screen, so a row's unblock uses its exact block version.
    private var blacklist: NativeBlacklistFlow?
    private var blacklistRouteAbsent = false
    private var reads = CheinBlocklistReads()
    private var readTriggers: AnyCancellable?
    private var backgroundRead: Task<Void, Never>?
    /// Report, block and unblock requests that are running, by account, kind and target.
    private var runningWrites: [String: Task<CheinSafetyResult, Never>] = [:]
    /// Reports whose result was not confirmed, with the requestId they went out with.
    private var unconfirmedReports: [String: String] = [:]

    init(session: AppSession) {
        self.session = session
        context = session.makeUGCSafetyContext()
        _ = context.isBlocked(memberID: nil)
        sink = context.blockedStore.$blockedMemberIDs.sink { ids in
            CheinBlocked.shared.replace(ids)
        }
        // `account` publishes in willSet: the read starts on the next main turn, after the new account is set.
        let accounts = session.$account.map { $0?.id }.removeDuplicates().map { _ in () }
        let returns = NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification).map { _ in () }
        readTriggers = accounts.merge(with: returns)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                MainActor.assumeIsolated { self?.readListInBackground() }
            }
    }

    var isSignedIn: Bool { session?.account != nil && session?.token != nil }
    var viewerID: Int? { session?.account?.id }

    func report(_ target: CheinReportTarget, reason: String, note: String) async -> CheinSafetyResult {
        guard isSignedIn else { return .signedOut }
        let account = viewerID ?? 0
        return await once("\(account)|report|\(target)") { [weak self] in
            guard let self else { return .failed(message: nil) }
            return await self.sendReport(target, reason: reason, note: note, account: account)
        }
    }

    private func sendReport(_ target: CheinReportTarget, reason: String, note: String, account: Int) async -> CheinSafetyResult {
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
        // The same report again after "not confirmed" keeps its requestId, so the server stores it at most once.
        let fingerprint = "\(account)|\(target)|\(option.label)|\(note)"
        let requestID: String = unconfirmedReports[fingerprint] ?? UUID().uuidString.lowercased()
        // The community routes check the server's current policy version (`api/v1/community/capabilities`, as the old
        // report sheet reads it); the fixed one is used only when that read fails.
        var policyVersion: String = UGCReportReasonOption.fallbackPolicyVersion
        if Self.usesReportPolicy(target) {
            let policy: UGCContentSafetyCapabilities = await context.loadCapabilities()
            policyVersion = policy.policyVersion
        }
        let result: CheinSafetyResult
        do {
            _ = try await context.submitReport(target: Self.ugcTarget(target), reason: option, details: note,
                                               policyVersion: policyVersion, requestID: requestID)
            result = .done
        } catch {
            result = Self.result(error)
        }
        if result == .unconfirmed {
            unconfirmedReports[fingerprint] = requestID
        } else {
            unconfirmedReports[fingerprint] = nil
        }
        return result
    }

    func block(memberID: Int, name: String) async -> CheinSafetyResult {
        guard isSignedIn else { return .signedOut }
        guard memberID > 0, context.canActOnAuthor(memberID: memberID) else { return .failed(message: nil) }
        let account = viewerID ?? 0
        return await once("\(account)|block|\(memberID)") { [weak self] in
            guard let self else { return .failed(message: nil) }
            do {
                try await self.context.blockUser(memberID: memberID, authorName: nil)
                self.rememberName(name, for: memberID)
                return .done
            } catch {
                return Self.result(error)
            }
        }
    }

    func unblock(memberID: Int) async -> CheinSafetyResult {
        guard isSignedIn else { return .signedOut }
        let account = viewerID ?? 0
        return await once("\(account)|unblock|\(memberID)") { [weak self] in
            guard let self else { return .failed(message: nil) }
            return await self.sendUnblock(memberID: memberID)
        }
    }

    /// A second tap while the same write runs waits for it and gets its result: one request, never two.
    private func once(_ key: String, _ work: @escaping @MainActor () async -> CheinSafetyResult) async -> CheinSafetyResult {
        if let running = runningWrites[key] { return await running.value }
        let task: Task<CheinSafetyResult, Never> = Task { @MainActor in await work() }
        runningWrites[key] = task
        let result: CheinSafetyResult = await task.value
        runningWrites[key] = nil
        return result
    }

    private func sendUnblock(memberID: Int) async -> CheinSafetyResult {
        // A list read before this unblock would put the person back.
        await stopBackgroundRead()
        if let flow = blacklist, flow.isCurrent,
           let item = flow.items.first(where: { $0.peerID == Int64(memberID) }) {
            return await serverUnblock(item, flow: flow)
        }
        do {
            try await context.unblockUser(memberID: memberID, authorName: nil)
            return .done
        } catch {
            return Self.result(error)
        }
    }

    func blockedMembers() async -> CheinLoad<CheinBlockedList> {
        guard isSignedIn else { return .failed(message: "signed-out") }
        await stopBackgroundRead()
        _ = reads.starts(for: viewerID) // this read is the running one
        if let server = await readServerList() { return server }
        return deviceBlockedMembers()
    }

    /// Fallback while the list route is absent: the set this device blocked or unblocked through the server.
    private func deviceBlockedMembers() -> CheinLoad<CheinBlockedList> {
        _ = context.isBlocked(memberID: nil)
        let names = storedNames()
        let members = context.blockedStore.blockedMemberIDs.sorted().map { id in
            CheinBlockedMember(id: id, name: names[String(id)] ?? "")
        }
        if members.isEmpty { return .empty }
        return .loaded(CheinBlockedList(members: members, deviceOnly: true))
    }

    // MARK: - Server blocked list (chengyin #385)

    /// Another account, or a return to the app: this account's blocks on this phone apply at once, then the server's.
    private func readListInBackground() {
        _ = context.isBlocked(memberID: nil)
        let account = isSignedIn ? viewerID : nil
        if account != reads.account { backgroundRead?.cancel() }
        guard reads.starts(for: account) else { return }
        let earlier = backgroundRead
        backgroundRead = Task { [weak self] in
            await earlier?.value
            await ColdStartAfterFirstFrame.waitUntilOpen()
            guard !Task.isCancelled else {
                self?.reads.ended(for: account, read: false)
                return
            }
            _ = await self?.readServerList()
            // Only the page keeps a visit open for its rows.
            self?.blacklist = nil
        }
    }

    /// The page and an unblock never run beside the background read: they share `blacklist` and the device store.
    private func stopBackgroundRead() async {
        guard let running = backgroundRead else { return }
        backgroundRead = nil
        running.cancel()
        await running.value
    }

    private func readServerList() async -> CheinLoad<CheinBlockedList>? {
        let account = viewerID
        let result = await serverBlockedMembers()
        // Without the route on this host there is nothing to try again.
        let read = blacklist.map { $0.issue == nil } ?? blacklistRouteAbsent
        reads.ended(for: account, read: read && !Task.isCancelled)
        return result
    }

    /// nil when the route is absent here, so the caller falls back to the device list.
    private func serverBlockedMembers() async -> CheinLoad<CheinBlockedList>? {
        guard let session,
              CheinServerBlocklist.routeOffered(baseURL: session.regionalConfiguration?.apiConfiguration?.baseURL) else {
            blacklist = nil
            return nil
        }
        blacklistRouteAbsent = false
        let flow = session.makeNativeBlacklistFlow(observeResponse: { [weak self] body, status in
            if CheinServerBlocklist.isRouteAbsent(body: body, status: status) { self?.blacklistRouteAbsent = true }
        })
        // No approval for this account and host: the route is not allowlisted for it.
        guard flow.isCurrent else { blacklist = nil; return nil }
        blacklist = flow
        // Who was blocked on this device before the first read. Someone blocked while the list loads may be missing
        // from it, so the clean-up below only unblocks people from this set.
        _ = context.isBlocked(memberID: nil)
        let blockedBeforeRead = context.blockedStore.blockedMemberIDs
        await flow.load()
        // An unblock whose result never arrived: ask for its receipt before showing a list.
        if flow.phase == .unknown, flow.canRecover {
            await flow.recover()
            if flow.phase == .resolved { await flow.load() }
        }
        if blacklistRouteAbsent { blacklist = nil; return nil }
        guard isSignedIn else { blacklist = nil; return .failed(message: "signed-out") }
        // Read failure: the device list, so no one blocked here drops off the page because of an error.
        guard flow.phase == .ready else { blacklist = nil; return deviceBlockedMembers() }
        var pages = 1
        while flow.nextCursor != nil, pages < CheinServerBlocklist.maxPages, flow.issue == nil, flow.isCurrent {
            await flow.loadMore()
            pages += 1
        }
        // isCurrent: one account's list never changes another account's store on this phone.
        guard flow.phase == .ready, flow.isCurrent else { blacklist = nil; return deviceBlockedMembers() }
        _ = context.isBlocked(memberID: nil) // scope the device store to this account before reconciling
        let viewer = Int64(viewerID ?? 0)
        let names = storedNames()
        let members = CheinServerBlocklist.members(flow.items, viewer: viewer, names: names)
        for member in members where !member.name.isEmpty { rememberName(member.name, for: member.id) }
        // A complete server list is the truth: feeds hide exactly these people.
        let complete = flow.nextCursor == nil && flow.issue == nil
        let serverIDs = Set(members.map(\.id))
        for id in serverIDs { context.blockedStore.recordLocalBlock(memberID: id) }
        if complete {
            for id in CheinServerBlocklist.staleLocalBlocks(beforeRead: blockedBeforeRead,
                                                            current: context.blockedStore.blockedMemberIDs, server: serverIDs) {
                context.blockedStore.recordLocalUnblock(memberID: id)
            }
        }
        // A later page failed: keep the people blocked on this device that the read pages did not reach.
        let rows = CheinServerBlocklist.rows(server: members, complete: complete,
                                             local: context.blockedStore.blockedMemberIDs, names: names)
        if rows.isEmpty { return .empty }
        return .loaded(CheinBlockedList(members: rows, deviceOnly: false))
    }

    /// Versioned unblock: re-reads the row's current block, sends the original command once, and keeps it in the
    /// journal when the result is unknown so the next list load recovers it by receipt.
    private func serverUnblock(_ item: NativeBlacklistItem, flow: NativeBlacklistFlow) async -> CheinSafetyResult {
        var item = item
        // After an earlier unblock the visit sits on its result: re-read so this row's current version is reviewed.
        if flow.phase != .ready {
            await flow.load()
            var pages = 1
            while flow.phase == .ready, !flow.items.contains(where: { $0.peerID == item.peerID }), flow.nextCursor != nil,
                  pages < CheinServerBlocklist.maxPages, flow.issue == nil {
                await flow.loadMore()
                pages += 1
            }
            guard let fresh = flow.items.first(where: { $0.peerID == item.peerID }) else {
                // No longer on the server list: already unblocked.
                if flow.phase == .ready, flow.nextCursor == nil, flow.issue == nil {
                    context.blockedStore.recordLocalUnblock(memberID: Int(exactly: item.peerID))
                    return .done
                }
                return isSignedIn ? .failed(message: nil) : .signedOut
            }
            item = fresh
        }
        await flow.reviewUnblock(item)
        guard flow.phase == .reviewing, let command = flow.review else {
            return isSignedIn ? .failed(message: nil) : .signedOut
        }
        await flow.confirm(expected: command)
        switch CheinServerBlocklist.unblockOutcome(phase: flow.phase, receipt: flow.result) {
        case .removed:
            context.blockedStore.recordLocalUnblock(memberID: Int(exactly: item.peerID))
            return .done
        case .failed:
            if flow.phase == .failed || flow.phase == .unknown { blacklist = nil }
            guard isSignedIn else { return .signedOut }
            // The unblock went out and no receipt came back: its result is unknown, not a failure.
            return flow.phase == .unknown ? .unconfirmed : .failed(message: nil)
        }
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
        case .review(let id): return .comment(id: id)
        }
    }

    /// Targets sent to `api/v1/community/reports` or `api/community-trust/reports/submit`, which carry `policyVersion`.
    static func usesReportPolicy(_ target: CheinReportTarget) -> Bool {
        switch target {
        case .post, .comment, .member, .club, .activity: return true
        case .clubPost, .clubPostComment, .topic, .review: return false
        }
    }

    static func result(_ error: Error) -> CheinSafetyResult {
        if CheinSafety.isUnconfirmed(error) { return .unconfirmed }
        switch error as? UGCContentSafetyError {
        case .signedOut?: return .signedOut
        case .notConfirmed?: return .unconfirmed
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
            return Self.clubReportResult(data: data, status: status)
        } catch {
            return Self.result(error)
        }
    }

    /// 401 is signed out; HTTP 5xx or a body without a code is no answer, so the report is not confirmed.
    static func clubReportResult(data: Data, status: Int) -> CheinSafetyResult {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let code: Int? = (json?["code"] as? Int) ?? (json?["code"] as? String).flatMap(Int.init)
        let message = json?["msg"] as? String
        do {
            try UGCContentSafetyHTTPService.settleWrite(status: status, code: code)
        } catch {
            return result(error)
        }
        guard (200..<300).contains(status), code == 200 else { return .failed(message: message) }
        return .done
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

/// When the list is read without its page: once for each sign-in, and again on the next return to the app while no read
/// has worked.
struct CheinBlocklistReads: Equatable {
    private(set) var account: Int?
    private var running = false
    private var done = false

    init() {}

    /// The account signed in now; true when a read starts.
    mutating func starts(for account: Int?) -> Bool {
        if account != self.account {
            self = Self()
            self.account = account
        }
        guard account != nil, !running, !done else { return false }
        running = true
        return true
    }

    /// A read for `account` ended, from the page or in the background.
    mutating func ended(for account: Int?, read: Bool) {
        guard account == self.account else { return }
        running = false
        if read { done = true }
    }
}

/// Pure pieces of the server blocked list, kept apart for contract tests.
enum CheinServerBlocklist {
    static let listRoute = "/" + NativeBlacklistApproval.listPath
    /// 50 per page on the server; 20 pages is far beyond any real list and bounds one visit.
    static let maxPages = 20

    enum UnblockOutcome: Equatable { case removed, failed }

    /// The route capability system decides first: China production offers the route only once it is live there.
    static func routeOffered(baseURL: URL?) -> Bool {
        ChinaReviewedRouteCapability.offersFeature(listRoute, baseURL: baseURL)
    }

    /// The host has no such route: HTTP 404/405/501, or the framework's `{"code":404}` envelope.
    static func isRouteAbsent(body: Data, status: Int) -> Bool {
        if [404, 405, 501].contains(status) { return true }
        guard (200..<300).contains(status),
              let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else { return false }
        let code = (json["code"] as? Int) ?? (json["code"] as? String).flatMap(Int.init)
        return code == 404
    }

    /// Rows in server order (newest block first). A blank nickname (deleted or disabled account) falls back to the
    /// name this device remembered, then to the view's generic label.
    static func members(_ items: [NativeBlacklistItem], viewer: Int64, names: [String: String]) -> [CheinBlockedMember] {
        var seen = Set<Int>()
        return items.compactMap { item in
            guard item.peerID > 0, item.peerID != viewer, let id = Int(exactly: item.peerID), seen.insert(id).inserted else { return nil }
            let nickname = item.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
            return CheinBlockedMember(id: id, name: nickname.isEmpty ? (names[String(id)] ?? "") : nickname)
        }
    }

    /// Server rows first. While the list is incomplete (a later page failed or the page cap was hit), the people
    /// blocked on this device that are not among the read rows follow, so an error never drops a blocked person.
    static func rows(server: [CheinBlockedMember], complete: Bool, local: Set<Int>,
                     names: [String: String]) -> [CheinBlockedMember] {
        guard !complete else { return server }
        let shown = Set(server.map(\.id))
        return server + local.subtracting(shown).sorted().map { CheinBlockedMember(id: $0, name: names[String($0)] ?? "") }
    }

    /// The device blocks a complete server list clears: only people blocked here before the first read who are still
    /// blocked here and not on the server list. A block made while the list loaded stays.
    static func staleLocalBlocks(beforeRead: Set<Int>, current: Set<Int>, server: Set<Int>) -> Set<Int> {
        beforeRead.intersection(current).subtracting(server)
    }

    /// APPLIED/UNBLOCKED removed the row; REJECTED/BLOCK_ABSENT means it was already gone. BLOCK_CHANGED (re-blocked
    /// since the list was read) and FINALIZED_WITHOUT_CHANGE keep the person blocked.
    static func unblockOutcome(phase: NativeBlacklistFlow.Phase, receipt: NativeBlacklistReceipt?) -> UnblockOutcome {
        guard phase == .resolved, let receipt else { return .failed }
        if receipt.outcome == "APPLIED", receipt.reason == "UNBLOCKED" { return .removed }
        if receipt.outcome == "REJECTED", receipt.reason == "BLOCK_ABSENT" { return .removed }
        return .failed
    }
}
