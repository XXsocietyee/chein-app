"""feed-1226 (all-in 5): the 帖文 feed as the mini-program has it (pages/talent/list)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PAGE = "CheinUI/Sources/L01Frame/L01PostFeed.swift"
LIVE = "App/CheinDataL01FrameLive.swift"


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class NextPagesTests(unittest.TestCase):
    """(1) next pages: the cursor goes out, a row never shows twice, a failed page keeps the rows and offers 重试."""

    def test_the_adapter_sends_the_community_cursor(self):
        src = read(LIVE)
        self.assertIn("final class L01FrameLive: L01FrameData, L01PostFeedData", src)
        lane = body(src, "private func readCommunityLane(")
        self.assertIn("cursor: feedCommunityCursor", lane)
        self.assertIn("feedCommunityCursor = page.nextCursor", lane)
        page = body(src, "func l01FeedPage(more: Bool)")
        self.assertIn("guard generation == feedGeneration", page)
        self.assertIn("rounds < 4", page)
        self.assertIn("feedLanes.take(L01FeedLanes.pageSize - taken.count)", page)

    def test_the_page_reads_more_and_keeps_rows_on_failure(self):
        src = read(PAGE)
        more = body(src, "private func loadMore() async {")
        self.assertIn("guard hasMore, !loadingMore, !reloading", more)
        self.assertIn("guard ticket == generation else { return }", more)
        self.assertIn("feedRows = Self.appending(page.rows, to: feedRows)", more)
        self.assertIn("moreFailed = true", more)
        self.assertNotIn("feedRows = []", more)
        footer = body(src, "private var moreFooter: some View {")
        self.assertIn('CheinCopy(zh: "重试", en: "Retry")', footer)
        self.assertIn(".task(id: feedRows.count) { await loadMore() }", footer)

    def test_lanes_never_give_a_row_twice(self):
        src = read(PAGE)
        fill = body(src, "public mutating func fill(")
        self.assertIn("seen.insert(row.id).inserted", fill)
        self.assertIn("hasMore && !rows.isEmpty", fill)
        row = body(src, "public var id: String {")
        self.assertIn('"club-r\\(repostID)"', row)
        self.assertIn('"club-" + post.id', row)


class ClubLaneTests(unittest.TestCase):
    """(2) club posts of the whole site in the same feed, signed in where the club read is approved; club rows act on
    the club post, never on a community post with the same number."""

    def test_the_club_lane_is_the_site_feed_and_only_where_admitted(self):
        src = read(LIVE)
        gate = body(src, "private func clubFeedOpen(")
        self.assertIn("session.account != nil", gate)
        self.assertIn("ClubCommunityReadRoute.feedPath", gate)
        lane = body(src, "private func readClubLane(")
        self.assertIn("AccountPublishMPContract.clubPostFeedRequest(", lane)
        self.assertIn("beforeID: feedClubBefore", lane)
        self.assertIn("session.runtimeHTTPTransport.send(request)", lane)
        self.assertIn("if error as? APIError == .notConfigured { return .rows([], hasMore: false) }", lane)
        self.assertIn("feedLanes = L01FeedLanes(club: clubFeedOpen(session))", src)

    def test_a_club_write_keeps_four_results(self):
        src = read(LIVE)
        answer = body(src, "static func clubWriteAnswer(")
        self.assertIn("if status >= 500 { return (.unconfirmed, nil) }", answer)
        self.assertIn("guard let code else { return (.unconfirmed, nil) }", answer)
        self.assertIn("if code == 401 { return (.signedOut, nil) }", answer)
        like = body(src, "func l01ClubLike(postID: Int, liked: Bool)")
        self.assertIn('"api/club/post/like"', like)
        self.assertIn('["liked": liked, "postId": postID]', like)
        self.assertIn("return .unconfirmed", like)

    def test_a_club_card_opens_its_club_and_likes_the_club_post(self):
        src = read(PAGE)
        self.assertIn('session.open("club-detail", params: ["id": String(clubID)])', body(src, "private func openPost() {"))
        self.assertIn('"pages/club/detail/index?id=\\(clubID)&postId=\\(id)"', body(src, "private func linkPath("))
        like = body(src, "private func toggleLiveLike() {")
        self.assertIn("clubFeed.l01ClubLike(postID: id, liked: !was)", like)
        menu = body(src, "private func liveMenu() -> L01Menu {")
        self.assertIn("!club || $0 == .copyLink || $0 == .block", menu)
        self.assertNotIn('session.open("post-detail", params: card.detailParams) } }', src)


class FollowTests(unittest.TestCase):
    """(3) follow the author from a card: 「+」 only when the server says not followed, one request per author, the
    badge turns only after the server's answer, the reason otherwise."""

    def test_the_adapter_follows_through_the_social_coordinator(self):
        src = read(LIVE)
        follow = body(src, "func l01FollowAuthor(memberID: Int)")
        self.assertIn("coordinator.prepare(.toggleFollow", follow)
        self.assertIn("followsAuthor: post.isFollowTheUser.map { $0 != 0 }", src)
        self.assertIn("review.snapshot.profile?.isFollowed == true", follow)
        self.assertIn("coordinator.refusal(target: target)", follow)
        self.assertIn("return .unconfirmed", follow)

    def test_the_page_follows_once_and_turns_after_the_answer(self):
        src = read(PAGE)
        self.assertIn("row.followsAuthor == false && !post.mine", src)
        follow = body(src, "private func follow(_ member: Int) {")
        self.assertIn("guard !followingAuthors.contains(member), !followedAuthors.contains(member)", follow)
        self.assertIn("if result == .done {", follow)
        self.assertIn("CheinSafety.failureText(result)", follow)
        self.assertIn("card.liveID == nil || onFollow != nil", src)


class ThemeCardTests(unittest.TestCase):
    """(4) the theme card of a post opens the theme (MP onPostReference → pages/topic/index?id=)."""

    def test_rows_carry_the_theme_and_the_card_opens_it(self):
        live = read(LIVE)
        self.assertIn("topicID: post.sportTopicID, topicTitle: nonempty(post.referenceTitle)", live)
        self.assertIn("topicID: post.navigableTopicID", live)
        src = read(PAGE)
        self.assertIn("play: Self.topicPlay(row)", src)
        card = body(src, "private func playCard(")
        self.assertIn('session.open("topic-detail", params: ["id": String(liveTopic)])', card)
        self.assertIn("L01LivePicture(.live(url: row?.topicCover)", card)
        self.assertIn("if liveTopic == nil {", card)


class RepostTests(unittest.TestCase):
    """(5) repost and undo of a club post, as the approved HTML draws 转发: one request per post, the server's state
    only, the four results."""

    def test_the_adapter_uses_the_repost_toggle(self):
        src = read(LIVE)
        repost = body(src, "func l01ClubRepost(postID: Int, reposted: Bool, count: Int)")
        self.assertIn("repostToggle.begin(postID: key", repost)
        self.assertIn("else { return .busy }", repost)
        self.assertIn("ticket.endpoint.rawValue", repost)
        self.assertIn('["postId": postID]', repost)
        self.assertIn("return .failed(.unconfirmed)", repost)
        self.assertIn("result: .networkFailure", repost)
        self.assertIn('case repost = "api/club/post/repost"', read("Core/ClubPostRepostToggle.swift"))
        self.assertIn('case undo = "api/club/post/repost/undo"', read("Core/ClubPostRepostToggle.swift"))

    def test_the_card_turns_with_the_answer_only(self):
        src = read(PAGE)
        repost = body(src, "private func repost(_ id: Int, from row: L01FeedRow) {")
        self.assertIn("guard !repostPending.contains(id)", repost)
        self.assertIn("repostStates[id] = state", repost)
        self.assertIn("CheinSafety.failureText(result)", repost)
        act = body(src, "private func clubRepostAct(")
        self.assertIn("action: onRepost", act)
        self.assertIn(".isSelected", act)
        self.assertIn('CheinCopy(zh: "撤销转发", en: "Undo repost")', act)


if __name__ == "__main__":
    unittest.main()
