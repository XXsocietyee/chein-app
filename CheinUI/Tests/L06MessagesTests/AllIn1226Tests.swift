import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L06Messages

// ui-3 all-in tests2 (12-26): existing behaviour of the L06 pages that no other test file pins. What a tap opens
// (`L06Session`), the comment writer under post-detail (`L06CommentWrites`), the live values the app hands in
// (`L06LiveComment`, `L06LiveLine`, `L06TeamInvite`) and the im-requests gate (`U3ImRequestsRules`).

// MARK: - What a tap opens (L06Session)

@MainActor
struct AllIn06NavigationTests {
    @Test func aPageOfThisLaneIsPushedWithItsContext() {
        let session = L06Session(pageID: "im-list", state: "normal")
        session.go("im-chat", context: ["conversation": "801", "peer": "13"])
        #expect(session.stack.count == 2)
        #expect(session.stack.last?.pageID == "im-chat")
        #expect(session.stack.last?.state == "normal")
        #expect(session.stack.last?.params["conversation"] == "801")
        #expect(session.context["peer"] == "13")
        #expect(session.toastText == nil)
        #expect(session.haptic == .selection)
    }

    @Test func aFaceAlwaysOpensTheAppsMemberProfile() {
        // `member-profile` belongs to the app, not to this lane, and opens from every page.
        let session = L06Session(pageID: "post-detail", state: "normal")
        session.go("member-profile", context: ["id": "31"])
        #expect(session.stack.count == 2)
        #expect(session.stack.last?.pageID == "member-profile")
        #expect(session.stack.last?.routedParams["id"] == "31")
    }

    @Test func aPageNobodyOwnsIsNotPushedAndSaysItCannotOpen() {
        let session = L06Session(pageID: "im-list", state: "normal")
        session.go("allin06-no-such-page")
        #expect(session.stack.count == 1)
        #expect(session.toastText == "暂时无法打开")
        session.go("allin06-no-such-page", outcome: CheinCopy(zh: "已退出群聊", en: "You left the group"))
        #expect(session.stack.count == 1)
        #expect(session.toastText == "已退出群聊")
        // The context of the page on screen is left as it was.
        #expect(session.context.isEmpty)
    }

    @Test func theOtherPageReadsItsIDFromTheKindTheLaneNamesIt() {
        let post = L06Route(pageID: "post-detail", state: "normal", params: ["post": "5101"])
        #expect(post.routedParams["id"] == "5101")
        // An explicit id wins over the kind.
        let both = L06Route(pageID: "topic-detail", state: "normal", params: ["id": "9", "topic": "4"])
        #expect(both.routedParams["id"] == "9")
        // The first kind in the lane's order is used: a topic before a post.
        let two = L06Route(pageID: "topic-detail", state: "normal", params: ["post": "2", "topic": "4"])
        #expect(two.routedParams["id"] == "4")
        let none = L06Route(pageID: "im-list", state: "normal", params: ["q": "x"])
        #expect(none.routedParams["id"] == nil)
    }

    @Test func backPopsOnePageAndAtTheRootLeavesOnce() {
        let session = L06Session(pageID: "im-list", state: "normal")
        var left = 0
        session.leave = { left += 1 }
        session.go("im-new")
        session.go("im-requests")
        session.back()
        #expect(session.stack.map(\.pageID) == ["im-list", "im-new"])
        session.back()
        #expect(session.stack.map(\.pageID) == ["im-list"])
        #expect(left == 0)
        session.back()
        #expect(session.stack.count == 1)
        #expect(left == 1)
    }

    @Test func aDialogRunsItsActionOnlyWhenConfirmed() {
        let session = L06Session(pageID: "im-list", state: "normal")
        var removed = 0
        session.ask(CheinCopy(zh: "从列表里移除？", en: "Remove from your list?"), confirm: CheinCopy(zh: "移除", en: "Remove")) {
            removed += 1
        }
        #expect(session.dialog != nil)
        #expect(session.haptic == .warning)
        #expect(removed == 0)
        session.dialog?.action()
        #expect(removed == 1)
    }

    @Test func aMenuRowClosesTheMenuAndRunsOnce() {
        let session = L06Session(pageID: "channel-chat", state: "normal")
        var muted = 0
        let item = L06MenuItem("免打扰", "Mute") { muted += 1 }
        session.showMenu(items: [item])
        #expect(session.menu?.items.count == 1)
        #expect(session.haptic == .medium)
        session.run(item)
        #expect(session.menu == nil)
        #expect(muted == 1)
    }

    @Test func undoPutsBackOnceAndSaysSo() {
        let session = L06Session(pageID: "blocked-users", state: "normal")
        var restored = 0
        session.offerUndo(CheinCopy(zh: "已移出黑名单", en: "Removed from blocked list")) { restored += 1 }
        #expect(session.undo != nil)
        session.performUndo()
        #expect(restored == 1)
        #expect(session.undo == nil)
        #expect(session.toastText == "已撤销")
    }

    @Test func aReportFromAMenuClosesTheMenuAndKeepsItsServerTarget() {
        let session = L06Session(pageID: "post-detail", state: "normal")
        session.showMenu(items: [L06MenuItem("举报", "Report") {}])
        session.ask(CheinCopy(zh: "删除？", en: "Delete?"), confirm: CheinCopy(zh: "删除", en: "Delete")) {}
        session.report(CheinCopy(zh: "评论", en: "comment"), target: .comment(id: 9003))
        #expect(session.menu == nil)
        #expect(session.dialog == nil)
        #expect(session.reportTarget == .comment(id: 9003))
        // A sample row has no server target and reports nothing.
        session.report(CheinCopy(zh: "内容", en: "content"))
        #expect(session.reportTarget == nil)
    }
}

// MARK: - post-detail: the comment writer

@MainActor
private final class AllIn06Community: CheinCommunityData {
    var viewerID: Int? { 7 }
    var sendsCommentActions: Bool { true }
    var deletesComments: Bool { true }
    var answer: CheinSafetyResult = .done
    var holds = false
    private(set) var replies: [(postID: Int, commentID: Int, text: String)] = []
    private(set) var likes: [(commentID: Int, liked: Bool)] = []
    private(set) var deletes: [Int] = []
    private var gates: [CheckedContinuation<Void, Never>] = []
    var heldCount: Int { gates.count }
    /// Waits at most about two seconds, so a request that never comes fails the test instead of hanging the run.
    func waitUntilHeld(_ count: Int) async {
        for _ in 0..<400 where heldCount < count { try? await Task.sleep(nanoseconds: 5_000_000) }
        #expect(heldCount >= count)
    }

    func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult { .done }
    func comment(postID: Int, text: String) async -> CheinSafetyResult { .done }
    func delete(postID: Int) async -> CheinSafetyResult { .done }

    func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult {
        likes.append((commentID: commentID, liked: liked))
        await hold()
        return answer
    }

    func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult {
        replies.append((postID: postID, commentID: commentID, text: text))
        await hold()
        return answer
    }

    func deleteComment(postID: Int, commentID: Int, legacy: Bool) async -> CheinSafetyResult {
        deletes.append(commentID)
        await hold()
        return answer
    }

    func releaseAll() {
        let waiting = gates
        gates = []
        for gate in waiting { gate.resume() }
    }

    private func hold() async {
        guard holds else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in gates.append(continuation) }
    }
}

@MainActor
struct AllIn06CommentWriterTests {
    @Test func aSecondReplyWhileTheFirstIsOnItsWaySendsNothing() async {
        let fake = AllIn06Community()
        fake.holds = true
        let writes = L06CommentWrites()
        let first = Task { @MainActor () -> CheinSafetyResult? in
            await writes.reply(fake, postID: 5, commentID: 9, text: "第三站在哪")
        }
        await fake.waitUntilHeld(1)
        #expect(writes.isReplying)
        // Also a reply to another comment waits: one reply at a time.
        let second: CheinSafetyResult? = await writes.reply(fake, postID: 5, commentID: 10, text: "第三站在哪")
        #expect(second == nil)
        #expect(fake.replies.count == 1)
        fake.releaseAll()
        let answer: CheinSafetyResult? = await first.value
        #expect(answer == .done)
        #expect(!writes.isReplying)
    }

    @Test func aReplyRefusedWithAReasonGivesThePageTheServersSentenceAndFreesTheField() async {
        let fake = AllIn06Community()
        fake.answer = .failed(message: "评论已关闭")
        let writes = L06CommentWrites()
        let answer: CheinSafetyResult? = await writes.reply(fake, postID: 5, commentID: 9, text: "第三站在哪")
        #expect(answer == .failed(message: "评论已关闭"))
        #expect(L06CommentWrites.draft(after: .failed(message: "评论已关闭"), typed: "第三站在哪") == "第三站在哪")
        // Not confirmed is neither sent nor failed: the text is not cleared as if it had arrived.
        #expect(L06CommentWrites.draft(after: .unconfirmed, typed: "第三站在哪") == "第三站在哪")
        // The next reply may go out: a refusal never blocks the writer.
        #expect(!writes.isReplying)
        let next: CheinSafetyResult? = await writes.reply(fake, postID: 5, commentID: 9, text: "那第四站呢")
        #expect(next == .failed(message: "评论已关闭"))
        #expect(fake.replies.map { $0.text } == ["第三站在哪", "那第四站呢"])
    }

    @Test func heartsOfTwoCommentsGoOutSideBySide() async {
        let fake = AllIn06Community()
        fake.holds = true
        let writes = L06CommentWrites()
        let one = Task { @MainActor () -> CheinSafetyResult? in
            await writes.like(fake, postID: 5, commentID: 9, liked: true, show: {}, undo: {})
        }
        let two = Task { @MainActor () -> CheinSafetyResult? in
            await writes.like(fake, postID: 5, commentID: 10, liked: true, show: {}, undo: {})
        }
        await fake.waitUntilHeld(2)
        #expect(writes.isLiking(9))
        #expect(writes.isLiking(10))
        #expect(fake.likes.map { $0.commentID }.sorted() == [9, 10])
        fake.releaseAll()
        let first: CheinSafetyResult? = await one.value
        let second: CheinSafetyResult? = await two.value
        #expect(first == .done)
        #expect(second == .done)
        #expect(!writes.isLiking(9))
        #expect(!writes.isLiking(10))
    }

    @Test func aSignedOutDeleteKeepsTheCommentAndFreesIt() async {
        let fake = AllIn06Community()
        fake.answer = .signedOut
        let writes = L06CommentWrites()
        let answer: CheinSafetyResult? = await writes.delete(fake, postID: 5, commentID: 9, legacy: false)
        #expect(answer == .signedOut)
        #expect(!writes.isDeleting(9))
        // A later tap sends again; the comment was never taken off the page.
        let again: CheinSafetyResult? = await writes.delete(fake, postID: 5, commentID: 9, legacy: false)
        #expect(again == .signedOut)
        #expect(fake.deletes == [9, 9])
    }
}

// MARK: - Live values the app hands in

@MainActor
struct AllIn06LiveValueTests {
    @Test func onlyTheReadersOwnCommentIsDeletable() {
        let theirs = L06LiveComment(id: 1, authorID: 31, authorName: "lemira_88", body: "x", when: "", likes: 0, liked: false,
                                    mine: false, deletable: true)
        #expect(!theirs.deletable)
        let mine = L06LiveComment(id: 2, authorID: 7, authorName: "探索者", body: "y", when: "", likes: 0, liked: false,
                                  mine: true, deletable: true)
        #expect(mine.deletable)
        let mineNotAllowed = L06LiveComment(id: 3, authorID: 7, authorName: "探索者", body: "z", when: "", likes: 0, liked: false,
                                            mine: true, deletable: false)
        #expect(!mineNotAllowed.deletable)
    }

    @Test func aChatLineFollowsTheBlockListWithoutANewRead() {
        let line = L06LiveLine { (blocked: Set<Int>, zh: Bool) -> String? in
            if blocked.contains(13) { return nil }
            return zh ? "到了吗？" : "Here yet?"
        }
        #expect(line.copy(blocked: []) == CheinCopy(zh: "到了吗？", en: "Here yet?"))
        #expect(line.copy(blocked: [13]) == nil)
        // A line with only one language is no line: never half a row.
        let half = L06LiveLine { (_: Set<Int>, zh: Bool) -> String? in zh ? "到了吗？" : nil }
        #expect(half.copy(blocked: []) == nil)
    }

    @Test func aJoinedInvitationCountsThePlayerOnce() {
        var invite = L06TeamInvite(id: "inv-1", teamID: 31, teamName: "三队", topicName: "外滩夜行", sessionText: "",
                                   joined: 2, capacity: 4, memberPictures: ["a.webp", "b.webp"])
        #expect(invite.seatCount == 2)
        #expect(invite.seatPictures == ["a.webp", "b.webp"])
        // An empty session line is left out of the card line.
        #expect(invite.cardLine == "外滩夜行")
        invite.status = .joined
        #expect(invite.seatCount == 3)
        #expect(invite.seatPictures.count == 3)
        // A count the server did not send falls back to the faces.
        let unknown = L06TeamInvite(id: "inv-2", teamID: nil, teamName: "四队", memberPictures: ["a.webp"])
        #expect(unknown.seatCount == 1)
        #expect(unknown.cardLine.isEmpty)
    }
}

// MARK: - im-requests: the one request message

struct AllIn06RequestRuleTests {
    @Test func theOneRequestIsTextOnlyAndAtMostTwoHundredCharacters() {
        #expect(U3ImRequestsRules.canSend("你好，周末一起走武康路吗"))
        #expect(!U3ImRequestsRules.canSend("   \n "))
        #expect(U3ImRequestsRules.canSend(String(repeating: "走", count: 200)))
        #expect(!U3ImRequestsRules.canSend(String(repeating: "走", count: 201)))
        #expect(U3ImRequestsRules.trimmed(String(repeating: "走", count: 230)).count == 200)
        #expect(!U3ImRequestsRules.canSend("看这个 https://example.com/route"))
        #expect(!U3ImRequestsRules.canSend("加我 www.example.cn"))
        #expect(!U3ImRequestsRules.canSend("路线在 example.top 上"))
    }
}
