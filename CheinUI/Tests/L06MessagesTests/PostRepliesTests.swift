import Testing
import CheinDesign
import CheinRoute
@testable import L06Messages

/// Batch 29: the heart and reply under a live comment (`L06CommentWrites`, `PostDetailView.liveReplies`).
@MainActor
struct PostRepliesTests {
    @Test func likeIsSentToTheServer() async {
        let fake = FakeCommunity()
        let writes = L06CommentWrites()
        let seen = Counter()
        let result = await writes.like(fake, postID: 5, commentID: 9, liked: true, show: { seen.shown += 1 }, undo: { seen.undone += 1 })
        #expect(result == .done)
        #expect(fake.likes.count == 1)
        #expect(fake.likes.first?.postID == 5)
        #expect(fake.likes.first?.commentID == 9)
        #expect(fake.likes.first?.liked == true)
        #expect(seen.shown == 1)
        #expect(seen.undone == 0)
        #expect(!writes.isLiking(9))
    }

    @Test func likeIsTakenBackAfterARefusal() async {
        let fake = FakeCommunity()
        fake.answer = .failed(message: nil)
        let writes = L06CommentWrites()
        let seen = Counter()
        let result = await writes.like(fake, postID: 5, commentID: 9, liked: false, show: { seen.shown += 1 }, undo: { seen.undone += 1 })
        #expect(result == .failed(message: nil))
        #expect(fake.likes.first?.liked == false)
        #expect(seen.shown == 1)
        #expect(seen.undone == 1)
    }

    @Test func aSecondTapWhileTheFirstIsSendingSendsNothing() async {
        let fake = FakeCommunity()
        fake.holds = true
        let writes = L06CommentWrites()
        let seen = Counter()
        let first = Task { @MainActor in
            await writes.like(fake, postID: 5, commentID: 9, liked: true, show: { seen.shown += 1 }, undo: {})
        }
        while !fake.isHeld { await Task.yield() }
        #expect(writes.isLiking(9))
        let second = await writes.like(fake, postID: 5, commentID: 9, liked: false, show: { seen.shown += 1 }, undo: {})
        #expect(second == nil)
        #expect(fake.likes.count == 1)
        fake.release()
        #expect(await first.value == .done)
        #expect(seen.shown == 1)
        #expect(!writes.isLiking(9))
    }

    @Test func aReplyGoesWithTheCommentAsParent() async {
        let fake = FakeCommunity()
        let writes = L06CommentWrites()
        let result = await writes.reply(fake, postID: 5, commentID: 9, text: "第三站在哪")
        #expect(result == .done)
        #expect(fake.replies.count == 1)
        #expect(fake.replies.first?.postID == 5)
        #expect(fake.replies.first?.commentID == 9)
        #expect(fake.replies.first?.text == "第三站在哪")
        #expect(fake.comments.isEmpty)
        #expect(!writes.isReplying)
    }

    @Test func theTypedTextStaysAfterAFailure() {
        #expect(L06CommentWrites.draft(after: .failed(message: nil), typed: "第三站在哪") == "第三站在哪")
        #expect(L06CommentWrites.draft(after: .failed(message: "评论已关闭"), typed: "第三站在哪") == "第三站在哪")
        #expect(L06CommentWrites.draft(after: .signedOut, typed: "第三站在哪") == "第三站在哪")
        #expect(L06CommentWrites.draft(after: .done, typed: "第三站在哪") == "")
    }

    @Test func hiddenWhenNotOffered() {
        let none = L06CommentWrites.Offer(like: false, reply: false)
        func offer(legacy: Bool = false, commentID: Int? = 9, visible: Bool = true, guest: Bool = false, writer: Bool = true,
                   commentsOpen: Bool = true) -> L06CommentWrites.Offer {
            L06CommentWrites.offer(live: true, legacy: legacy, commentID: commentID, visible: visible, guest: guest,
                                   writer: writer, commentsOpen: commentsOpen)
        }
        #expect(offer() == L06CommentWrites.Offer(like: true, reply: true))
        #expect(offer(legacy: true) == none)
        #expect(offer(commentID: nil) == none)
        #expect(offer(commentID: 0) == none)
        #expect(offer(visible: false) == none)
        #expect(offer(writer: false) == none)
        // Comments OFF, a post not published or no viewerCanComment: the heart stays, the reply goes.
        #expect(offer(commentsOpen: false) == L06CommentWrites.Offer(like: true, reply: false))
        // The sample page keeps both.
        #expect(L06CommentWrites.offer(live: false, legacy: false, commentID: nil, visible: true, guest: false, writer: false,
                                       commentsOpen: false) == L06CommentWrites.Offer(like: true, reply: true))
    }

    @Test func aGuestSeesBothAndIsAskedToSignIn() {
        // Sign-in itself is the page's `asksSignIn()`, as for the post's own heart.
        #expect(L06CommentWrites.offer(live: true, legacy: false, commentID: 9, visible: true, guest: true, writer: false,
                                       commentsOpen: false) == L06CommentWrites.Offer(like: true, reply: true))
        #expect(L06CommentWrites.offer(live: true, legacy: false, commentID: 9, visible: false, guest: true, writer: false,
                                       commentsOpen: true) == L06CommentWrites.Offer(like: false, reply: false))
    }

    @Test func anotherWriterAnswersFailedByDefault() async {
        let other = PostOnlyCommunity()
        #expect(other.sendsCommentActions == false)
        #expect(await other.setCommentLike(postID: 5, commentID: 9, liked: true) == .failed(message: nil))
        #expect(await other.reply(postID: 5, commentID: 9, text: "hi") == .failed(message: nil))
    }

    private static let thread: [L06LiveComment] = [
        L06LiveComment(id: 1, authorID: 31, authorName: "lemira_88", body: "越走越喜欢", when: "", likes: 12, liked: false),
        L06LiveComment(id: 2, authorID: 32, authorName: "parkera16", body: "人有点多", when: "", likes: nil, liked: true),
        L06LiveComment(id: 4, authorID: 33, authorName: " ", body: "同感", when: "", likes: 0, liked: false, parentID: 3, rootID: 1),
        L06LiveComment(id: 3, authorID: 21, authorName: "chein.official", body: "谢谢喜欢", when: "", likes: 3, liked: false,
                       parentID: 1, rootID: 1),
        L06LiveComment(id: 5, authorID: 34, authorName: "matt.ong", body: "回复不在这一页的评论", when: "", likes: 0, liked: false,
                       parentID: 99, rootID: 99)
    ]

    @Test func anAnswerKeepsItsOwnIDAndAuthor() {
        let rows = PostDetailView.liveReplies(Self.thread)
        #expect(rows.map(\.id) == ["live-c1", "live-c2", "live-c5"])
        let answers = rows[0].answers
        // Oldest first.
        #expect(answers.map(\.commentID) == [3, 4])
        #expect(answers.map(\.authorID) == ["u21", "u33"])
        #expect(answers[0].who.zh == "chein.official")
        #expect(answers[0].text.zh == "谢谢喜欢")
        #expect(answers[1].who.zh == "城瘾玩家")
        #expect(answers[0].line.zh == "↳ chein.official：谢谢喜欢")
        #expect(answers[0].line.en == "↳ chein.official: 谢谢喜欢")
        #expect(rows[1].answers.isEmpty)
        #expect(rows[1].liked)
        #expect(rows[2].text.zh == "回复不在这一页的评论")
    }

    // all-in 10 posts: the replies after the first page.
    @Test func aFurtherPageIsAddedUnderTheShownRows() {
        let shown: [ThreadReply] = PostDetailView.liveReplies(Self.thread)
        let next: [L06LiveComment] = [
            L06LiveComment(id: 2, authorID: 32, authorName: "parkera16", body: "人有点多", when: "", likes: nil, liked: true),
            L06LiveComment(id: 7, authorID: 35, authorName: "dana", body: "第二页", when: "", likes: 1, liked: false),
            L06LiveComment(id: 8, authorID: 36, authorName: "eli", body: "回复第二页", when: "", likes: 0, liked: false,
                           parentID: 7, rootID: 7)
        ]
        let rows: [ThreadReply] = PostDetailView.nextReplies(next, after: shown)
        // A row already on the page is not added twice; the new page's answers stay on their own comment.
        #expect(rows.map(\.id) == ["live-c7"])
        #expect(rows[0].answers.map(\.commentID) == [8])
        // Numbered on after the shown rows, so the newest sort keeps them under the first page.
        let lastShown: Int = shown.map(\.age).max() ?? 0
        #expect(rows[0].age > lastShown)
    }

    @Test func pagingStopsWhenTheServerHasNoMore() {
        #expect(PostDetailView.pageAfter(2, hasMore: true) == 3)
        #expect(PostDetailView.pageAfter(2, hasMore: false) == nil)
        #expect(PostDetailView.pageAfter(100, hasMore: true) == nil)
        #expect(PostDetailView.firstNextPage(total: 120, firstPage: 50) == 2)
        #expect(PostDetailView.firstNextPage(total: 3, firstPage: 3) == nil)
        #expect(PostDetailView.firstNextPage(total: nil, firstPage: 50) == nil)
    }

    @Test func theCommentsCopyTextHasOnlyItsOwnWords() {
        let rows = PostDetailView.liveReplies(Self.thread)
        #expect(rows[0].text.zh == "越走越喜欢")
        #expect(rows[0].text.en == "越走越喜欢")
        #expect(!rows.contains { $0.text.zh.contains("↳") || $0.text.en.contains("↳") })
    }

    @Test func reportOnAnAnswerTargetsTheAnswer() {
        let rows = PostDetailView.liveReplies(Self.thread)
        #expect(PostDetailView.answerTarget(rows[0].answers[0]) == .comment(id: 3))
        #expect(PostDetailView.answerTarget(rows[0].answers[1]) == .comment(id: 4))
        #expect(PostDetailView.answerTarget(ThreadAnswer(id: "s", authorID: "", who: CheinCopy(zh: "a", en: "a"),
                                                         text: CheinCopy(zh: "b", en: "b"))) == nil)
    }

    @Test func aBlockedAuthorsAnswerIsGoneAndTheCountFollows() {
        let row = PostDetailView.liveReplies(Self.thread)[0]
        #expect(PostDetailView.shownReplyCount(row) { _ in false } == 2)
        let shown = PostDetailView.shownAnswers(row) { $0 == 33 }
        #expect(shown.map(\.commentID) == [3])
        #expect(PostDetailView.shownReplyCount(row) { $0 == 33 } == 1)
        #expect(PostDetailView.shownReplyCount(row) { $0 == 21 || $0 == 33 } == 0)
    }

    @Test func ownCommentAndOwnAnswerOfferDeleteNotReport() {
        #expect(L06CommentWrites.menuEnd(live: true, authorID: "u1", mine: true, deletable: true, writer: true) == .delete)
        let rows = PostDetailView.liveReplies([
            L06LiveComment(id: 1, authorID: 1, authorName: "探索者", body: "我的评论", when: "", likes: 0, liked: false,
                           mine: true, deletable: true),
            L06LiveComment(id: 2, authorID: 1, authorName: "探索者", body: "我的回复", when: "", likes: 0, liked: false,
                           parentID: 1, rootID: 1, mine: true, deletable: true)
        ])
        // The author keeps u<id> for the picture and the profile.
        #expect(rows[0].authorID == "u1")
        #expect(rows[0].mine && rows[0].deletable)
        #expect(rows[0].answers[0].mine && rows[0].answers[0].deletable)
        #expect(L06CommentWrites.menuEnd(live: true, authorID: rows[0].authorID, mine: rows[0].mine,
                                         deletable: rows[0].deletable, writer: true) == .delete)
        let own = rows[0].answers[0]
        #expect(L06CommentWrites.menuEnd(live: true, authorID: own.authorID, mine: own.mine, deletable: own.deletable,
                                         writer: true) == .delete)
    }

    @Test func someoneElsesOffersReportNotDelete() {
        #expect(L06CommentWrites.menuEnd(live: true, authorID: "u9", mine: false, deletable: false, writer: true) == .report)
        // Not one's own: `deletable` from the source cannot make it deletable.
        let other = L06LiveComment(id: 3, authorID: 9, authorName: "lin", body: "x", when: "", likes: 0, liked: false,
                                   mine: false, deletable: true)
        #expect(!other.deletable)
        // The sample page keeps its rule (删除 for me, with 撤销).
        #expect(L06CommentWrites.menuEnd(live: false, authorID: "me", mine: false, deletable: false, writer: false) == .delete)
        #expect(L06CommentWrites.menuEnd(live: false, authorID: "lin", mine: false, deletable: false, writer: false) == .report)
    }

    @Test func notOfferedMeansNoDeleteRow() {
        #expect(L06CommentWrites.menuEnd(live: true, authorID: "u1", mine: true, deletable: false, writer: true) == .nothing)
        #expect(L06CommentWrites.menuEnd(live: true, authorID: "u1", mine: true, deletable: true, writer: false) == .nothing)
        #expect(PostOnlyCommunity().deletesComments == false)
    }

    @Test func aGuestHasNeitherDeleteNorACrash() async {
        // A guest reads no comment as their own.
        let rows = PostDetailView.liveReplies([
            L06LiveComment(id: 1, authorID: 1, authorName: "x", body: "y", when: "", likes: 0, liked: false)
        ])
        #expect(!rows[0].mine)
        #expect(L06CommentWrites.menuEnd(live: true, authorID: rows[0].authorID, mine: rows[0].mine,
                                         deletable: rows[0].deletable, writer: false) == .report)
        #expect(await PostOnlyCommunity().deleteComment(postID: 5, commentID: 1, legacy: false) == .failed(message: nil))
    }

    @Test func nothingIsRemovedBeforeDoneAndAFailureKeepsTheLine() async {
        let fake = FakeCommunity()
        fake.holds = true
        fake.answer = .failed(message: nil)
        let writes = L06CommentWrites()
        let first = Task { @MainActor in await writes.delete(fake, postID: 5, commentID: 9, legacy: false) }
        while !fake.isHeld { await Task.yield() }
        // One request per comment while it runs.
        #expect(await writes.delete(fake, postID: 5, commentID: 9, legacy: false) == nil)
        #expect(fake.deletes.count == 1)
        fake.release()
        #expect(await first.value == .failed(message: nil))
        #expect(!writes.isDeleting(9))
    }

    @Test func afterDoneTheCommentGoesWithItsAnswersOrTheOneAnswer() {
        var rows = PostDetailView.liveReplies(Self.thread)
        let answer = L06CommentWrites.remove(commentID: 4, from: &rows)
        #expect(answer == L06CommentWrites.Removal(rowID: nil, count: 1))
        #expect(rows[0].answers.map(\.commentID) == [3])
        let comment = L06CommentWrites.remove(commentID: 1, from: &rows)
        #expect(comment == L06CommentWrites.Removal(rowID: "live-c1", count: 2))
        #expect(rows.map(\.id) == ["live-c2", "live-c5"])
        #expect(L06CommentWrites.remove(commentID: 77, from: &rows).count == 0)
    }

    @Test func aCommentInReviewOffersNothing() {
        let rows = PostDetailView.liveReplies([
            L06LiveComment(id: 7, authorID: 1, authorName: "探索者", body: "审核中", when: "", likes: 0, liked: false, visible: false)
        ])
        #expect(rows.first?.visible == false)
    }

    @Test func theReplyPictureHasOneAnswer() async {
        #expect(L06LiveSample.make(pageID: "post-detail", state: "live-reply") != nil)
        #expect(L06LiveSample.make(pageID: "im-list", state: "live-reply") == nil)
        guard let data = L06LiveSample.make(pageID: "post-detail", state: "live-reply"),
              case .loaded(let detail) = await data.postDetail(id: L06LiveSample.postID, community: true) else {
            Issue.record("no post")
            return
        }
        #expect(detail.comments.filter { $0.parentID != nil }.count == 1)
        let rows = PostDetailView.liveReplies(detail.comments)
        #expect(rows.count == 3)
        #expect(rows.filter { $0.answers.count == 1 }.count == 1)
        #expect(data.sendsCommentActions)
    }
}

@MainActor
private final class Counter {
    var shown = 0
    var undone = 0
}

/// Records what the page asks the community writer for; `holds` keeps a like or reply on its way until `release()`.
@MainActor
private final class FakeCommunity: CheinCommunityData {
    var viewerID: Int? { 7 }
    var sendsCommentActions: Bool { true }
    var answer: CheinSafetyResult = .done
    var holds = false
    private(set) var likes: [(postID: Int, commentID: Int, liked: Bool)] = []
    private(set) var replies: [(postID: Int, commentID: Int, text: String)] = []
    private(set) var comments: [String] = []
    private(set) var deletes: [(postID: Int, commentID: Int, legacy: Bool)] = []
    private var gate: CheckedContinuation<Void, Never>?
    var isHeld: Bool { gate != nil }

    func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult { .done }
    func comment(postID: Int, text: String) async -> CheinSafetyResult {
        comments.append(text)
        return .done
    }
    func delete(postID: Int) async -> CheinSafetyResult { .done }

    func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult {
        likes.append((postID: postID, commentID: commentID, liked: liked))
        await hold()
        return answer
    }

    func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult {
        replies.append((postID: postID, commentID: commentID, text: text))
        await hold()
        return answer
    }

    func deleteComment(postID: Int, commentID: Int, legacy: Bool) async -> CheinSafetyResult {
        deletes.append((postID: postID, commentID: commentID, legacy: legacy))
        await hold()
        return answer
    }

    func release() {
        gate?.resume()
        gate = nil
    }

    private func hold() async {
        guard holds else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in gate = continuation }
    }
}

/// A writer that only knows the post's own writes: it still compiles and answers `.failed` for the comment's.
@MainActor
private final class PostOnlyCommunity: CheinCommunityData {
    var viewerID: Int? { nil }
    func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult { .done }
    func comment(postID: Int, text: String) async -> CheinSafetyResult { .done }
    func delete(postID: Int) async -> CheinSafetyResult { .done }
}

/// community-1226: a live post carries its photos to post-detail; only absolute https ones are kept.
struct L06LivePostPhotosTests {
    @Test func onlyHTTPSPhotosAreKept() {
        let post = L06LivePost(id: 7, authorID: 2, authorName: "A", verified: false, topic: "", body: "b", when: "",
                               likes: 0, comments: 0, reposts: 0, liked: false, mine: false, canComment: true,
                               photos: ["https://img.example/a.jpg", " http://img.example/b.jpg", "relative/c.jpg", "", "https://"])
        #expect(post.photos == ["https://img.example/a.jpg"])
        let none = L06LivePost(id: 7, authorID: 2, authorName: "A", verified: false, topic: "", body: "b", when: "",
                               likes: 0, comments: 0, reposts: 0, liked: false, mine: false, canComment: true)
        #expect(none.photos.isEmpty)
        #expect(L06PostPhoto.remoteURL("fe-night.jpg") == nil)
    }
}

/// all-in 5 posts (QA-550): "me" is the account's own face. In a test run samples are allowed, so the sample face stays.
@MainActor
struct PostMyFaceTests {
    @Test func theJoinedSeatIsMyOwnFaceNotAPicturePath() {
        var invite = L06TeamInvite(id: "inv-9", teamID: 3, teamName: "三队", joined: 1, capacity: 4, memberPictures: ["a.webp"])
        #expect(!invite.seatPictures.contains(L06TeamInvite.mySeat))
        invite.status = .joined
        #expect(invite.seatPictures == ["a.webp", L06TeamInvite.mySeat])
        #expect(!invite.seatPictures.contains("avatar.jpg"))
    }

    @Test func theSampleFaceOnlyWhileSamplesAreAllowed() {
        #expect(CheinData.samplesAllowed)
        #expect(L06People.picture(L06People.me) == "avatar.jpg")
        // Without a host there is no account picture address.
        #expect(L06Me.pictureURL == nil)
    }
}

/// all-in 5 posts: what post-detail keeps from a live read beyond `L06LivePost`.
struct PostExtrasTests {
    @Test func aThemeIdOfZeroIsNoTheme() {
        let none = L06LivePostExtras(bookmarked: nil, followsAuthor: nil, topicID: 0)
        #expect(none.topicID == nil)
        #expect(none.bookmarked == nil)
        let named = L06LivePostExtras(bookmarked: true, followsAuthor: false, topicID: 42, topicTitle: "外滩夜行")
        #expect(named.topicID == 42)
        #expect(named.bookmarked == true)
        #expect(named.followsAuthor == false)
        #expect(named.topicTitle == "外滩夜行")
    }
}

/// All-in 14 posts: 改编 on post-detail opens the editor only on the server's draft; a refusal keeps a Chinese
/// sentence on the Chinese page; no answer asks the player to tap again (the client asks with the same request id).
@Test func postRemixSteps() {
    #expect(L06LivePostExtras(bookmarked: nil, followsAuthor: nil, topicID: 31, isTopicTemplate: true).isTopicTemplate)
    #expect(!L06LivePostExtras(bookmarked: nil, followsAuthor: nil, topicID: nil, isTopicTemplate: true).isTopicTemplate)
    #expect(!L06LivePostExtras(bookmarked: nil, followsAuthor: nil, topicID: 31).isTopicTemplate)
    #expect(L06TemplateRemixStep.of(.copied(topicID: 77)) == .open(["topicId": "77"]))
    #expect(L06TemplateRemixStep.of(.signIn) == .signIn)
    #expect(L06TemplateRemixStep.of(.busy) == .wait)
    #expect(L06TemplateRemixStep.of(.unconfirmed) == .say(L06TemplateRemixStep.unconfirmed))
    #expect(L06TemplateRemixStep.of(.refused(message: "模板已下架")) == .say(CheinCopy(zh: "模板已下架", en: L06TemplateRemixStep.refused.en)))
    #expect(L06TemplateRemixStep.of(.refused(message: "server error 500")) == .say(L06TemplateRemixStep.refused))
    #expect(L06TemplateRemixStep.of(.refused(message: nil)) == .say(L06TemplateRemixStep.refused))
}
