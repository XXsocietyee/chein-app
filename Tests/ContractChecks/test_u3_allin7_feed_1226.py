"""feed (all-in 7, 12-26): the rebuild of #1430 on ui-1's paging. ONE paging (`l01PostsPage`, `L01FeedPages`),
extended by the community and club lanes on its cursor; the theme card, follow and club repost of #1430; the four faults
of #1430 repaired."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PAGE = "CheinUI/Sources/L01Frame/L01PostFeed.swift"
DATA = "CheinUI/Sources/L01Frame/L01FrameData.swift"
LIVE = "App/CheinDataL01FrameLive.swift"


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class OnePagingTests(unittest.TestCase):
    """One paging, ui-1's: no second protocol, the cursor carries both lanes, back from a page keeps the place."""

    def test_there_is_no_second_paging(self):
        page = read(PAGE)
        live = read(LIVE)
        for gone in ("func l01FeedPage(", "L01FeedPage(", "moreReads", "loadMore()", "feedLanes", "feedGeneration"):
            self.assertNotIn(gone, page + live, gone)
        self.assertIn("func l01PostsPage(after cursor: L01PostsCursor?) async -> CheinLoad<L01LivePostsPage>", read(DATA))
        self.assertEqual(page.count("provider.l01PostsPage("), 2)

    def test_the_cursor_carries_both_lanes(self):
        data = read(DATA)
        cursor = body(data, "public struct L01PostsCursor: Sendable, Hashable {", "\n}\n")
        for field in ("public let club: Int?", "public let communityEnded: Bool", "public let clubEnded: Bool"):
            self.assertIn(field, cursor)
        # ui-1's community-only cursor keeps its meaning.
        self.assertIn("clubEnded: Bool = true", cursor)
        live = body(read(LIVE), "func l01PostsPage(after cursor: L01PostsCursor?)")
        self.assertIn("cursor.map { !$0.clubEnded } ?? clubFeedOpen(session)", live)
        self.assertIn("readClubLane(session, before: cursor?.club, viewer: viewer)", live)
        self.assertIn("L01FeedLanes.merge(community: community, club: club, after: cursor)", live)

    def test_back_from_a_page_keeps_the_place(self):
        page = read(PAGE)
        load = page[page.index("private func load(restart"):page.index("private func loadOlder(")]
        self.assertIn("let shownRows = restart ? [] : rows", load)
        self.assertIn("L01FeedPages.below(fresh, shownRows: shownRows, next: next)", load)


class FaultTests(unittest.TestCase):
    """The four faults of #1430."""

    def test_1_a_failed_pull_never_stops_the_next_page(self):
        older = body(read(PAGE), "private func loadOlder(from cursor: L01PostsCursor) async {")
        self.assertNotIn("reloading", older)
        self.assertIn(".task(id: cursor) { await loadOlder(from: cursor) }", read(PAGE))

    def test_2_a_cancelled_read_says_nothing(self):
        page = read(PAGE)
        self.assertIn("cancelled: Task.isCancelled) else { return }", body(page, "private func loadOlder(from cursor: L01PostsCursor) async {"))
        older = body(page, "    static func older(")
        self.assertIn("guard !cancelled, cursor == current else { return nil }", older)

    def test_3_lanes_sort_by_the_real_time(self):
        newer = body(read(PAGE), "    static func newer(")
        self.assertIn("CheinPostTime.date(time) ?? .distantPast", newer)
        self.assertNotIn("replacingOccurrences", newer)
        self.assertNotIn(".prefix(19)", read(PAGE))

    def test_4_a_page_without_new_rows_moves_on(self):
        page = read(PAGE)
        older = body(page, "    static func older(")
        self.assertIn("page.next == cursor ? nil : page.next", older)
        merge = body(page, "    public static func merge(")
        self.assertIn("next == cursor ? nil : next", merge)
        # Rows the feed leaves out keep their place for the cursor.
        self.assertIn("post.showsSelfOnlyRejection ? nil : feedRow(post, viewer: viewer)", read(LIVE))


class ClubLaneTests(unittest.TestCase):
    """Club posts of the whole site, signed in where the club read is approved; club rows act on the club post."""

    def test_the_club_lane_is_the_site_feed_and_only_where_admitted(self):
        src = read(LIVE)
        gate = body(src, "private func clubFeedOpen(")
        self.assertIn("session.account != nil", gate)
        self.assertIn("ClubCommunityReadRoute.feedPath", gate)
        lane = body(src, "private func readClubLane(")
        self.assertIn("AccountPublishMPContract.clubPostFeedRequest(", lane)
        self.assertIn("beforeID: before", lane)
        self.assertIn("session.runtimeHTTPTransport.send(request)", lane)
        self.assertIn("if error as? APIError == .notConfigured { return nil }", lane)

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
