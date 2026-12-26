"""ui-3 all-in 5, area posts (12-26): contracts for the repairs on the post pages.

Each test reads the source it pins; the Swift type check runs on ui-3's Mac.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L06 = ROOT / "CheinUI/Sources/L06Messages"


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def body(source: str, signature: str) -> str:
    """The text from `signature` up to the next declaration at the same indent."""
    start = source.index(signature)
    indent = signature[: len(signature) - len(signature.lstrip(" "))] or source[:start].rsplit("\n", 1)[-1]
    rest = source[start + len(signature):]
    nxt = re.search(r"\n" + re.escape(indent) + r"(?:private |static |fileprivate |public |@MainActor|func |var |struct |enum |// MARK)", rest)
    return signature + (rest[: nxt.start()] if nxt else rest)


class MyOwnFace(unittest.TestCase):
    """(1) QA-550: "me" is the account's own picture on live pages, never the sample face."""

    def test_sample_face_only_with_samples(self):
        people = read("CheinUI/Sources/L06Messages/People.swift")
        self.assertIn('case "me": CheinData.samplesAllowed ? "avatar.jpg" : nil', people)
        face = body(people, "struct L06MeFace: View {")
        self.assertIn("if CheinData.samplesAllowed {", face)
        self.assertIn("me?.avatarData", face)
        self.assertIn("L06Me.pictureURL", face)
        self.assertIn('symbol: "person.fill"', face)

    def test_post_pages_draw_my_face(self):
        views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        self.assertNotIn('item.mine ? "avatar.jpg"', views)
        self.assertNotIn('L06Avatar(id: "me")', views)
        self.assertIn("L06MeFace(label: item.name.text(lang))", views)
        self.assertIn("reply.authorID == L06People.me || (livePost != nil && reply.mine)", views)
        self.assertGreaterEqual(views.count("L06MeFace("), 4)
        # Any remaining sample face in the file is behind the samples switch.
        for line in views.splitlines():
            if '"avatar.jpg"' in line:
                self.assertIn("CheinData.samplesAllowed", line)

    def test_invitation_seat_and_editor_rail(self):
        invite = read("CheinUI/Sources/L06Messages/L06TeamInvite.swift")
        self.assertNotIn('"avatar.jpg"', invite)
        self.assertIn("memberPictures + [Self.mySeat]", invite)
        self.assertIn("L06MeFace(size: size)", invite)
        editor = read("CheinUI/Sources/L06Messages/U3PostEditor.swift")
        self.assertIn("CheinRemotePicture(url: L06Me.pictureURL)", editor)

    def test_host_gives_the_account_picture(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        self.assertIn("final class L06MessagesLive: L06MessagesData, L06ViewerPicture", live)
        self.assertIn("var viewerAvatarURL: String? {", live)
        self.assertIn("session?.account?.avatar", live)


class RefusedEditCanBeSentAgain(unittest.TestCase):
    """(2) QA-541 (F10): after a clear refusal an edit gets a fresh draft, so 重试 works without closing the editor."""

    def test_rejected_confirm_renews_the_edit_draft(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        confirm = body(live, "    func confirmPost(acceptGuideline: Bool) async -> L06PostComposeResult {")
        rejected = confirm[confirm.index("case .rejected:"):]
        self.assertIn("composeDraft = nil", rejected[:400])
        self.assertIn("await renewEditDraft(postID: id, lane: draft.sourceLane ?? .communityV1, coordinator: coordinator)", rejected[:400])
        # No answer stays not confirmed and frees nothing.
        unknown = confirm[confirm.index("case .unknown:"):confirm.index("case .rejected:")]
        self.assertIn("return .unconfirmed", unknown)
        self.assertNotIn("renewEditDraft", unknown)
        renew = body(live, "    private func renewEditDraft(")
        self.assertIn("coordinator.editableDraft(postID: postID, lane: lane)", renew)
        self.assertIn("coordinator === session?.squareWorkspace()", renew)
        self.assertIn("editDrafts[postID] = fresh", renew)

    def test_core_test_pins_the_basis(self):
        tests = read("Tests/CoreTests/SquareWorkspaceTests.swift")
        self.assertIn("func testRefusedEditCanBePreparedAgainFromAFreshDraft()", tests)


class BookmarkFollowTheme(unittest.TestCase):
    """(3) FN 33, 60, 123: bookmark on and off, follow the author, open the theme a post names."""

    def setUp(self):
        self.views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        self.live = read("App/CheinDataL06MessagesLive.swift")

    def test_host_sends_the_old_screens_writes(self):
        self.assertIn("L06ViewerPicture, L06PostExtraData {", self.live)
        bookmark = body(self.live, "    func setBookmark(postID: Int, on: Bool) async -> CheinSafetyResult {")
        self.assertIn(".action(.bookmark, enabled: on)", bookmark)
        self.assertIn("bookmarking.insert(postID).inserted", bookmark)
        self.assertIn("coordinator.refusal(target: target", bookmark)
        self.assertIn("CheinCommunityLive.result(outcome, refusal: refusal)", bookmark)
        follow = body(self.live, "    func setFollow(memberID: Int, on: Bool) async -> CheinSafetyResult {")
        self.assertIn(".toggleFollow", follow)
        self.assertIn("== .outcomeUnknown { return .unconfirmed }", follow)
        self.assertIn("following.insert(memberID).inserted", follow)
        self.assertIn("current == on", follow)
        self.assertIn("return .failed(message: coordinator.refusal(target: target))", follow)
        self.assertIn("default:\n            return .unconfirmed", follow)
        extras = body(self.live, "    private static func extras(_ post: SquarePost, viewer: Int?) -> L06LivePostExtras {")
        self.assertIn("post.generation.showsBookmark ? post.isBookmarked == 1 : nil", extras)
        self.assertIn("post.topicID", extras)

    def test_page_changes_only_after_done(self):
        for name in ("    private func bookmarkLive() {", "    private func followLive() {"):
            fn = body(self.views, name)
            self.assertIn("if asksSignIn() { return }", fn)
            self.assertIn("guard result == .done else {", fn)
            self.assertIn("if result == .unconfirmed { await loadLive(id, keepShown: true) }", fn)
            self.assertLess(fn.index("guard result == .done else {"), fn.rindex("= next"))
        self.assertIn("if !item.mine, livePost == nil || liveFollowShown {", self.views)
        toggle = body(self.views, "    private func toggleFollow() {")
        self.assertIn("followLive()", toggle)
        self.assertNotIn("liveInteractionBlocked", toggle)

    def test_bookmark_in_both_menus_and_the_theme_card(self):
        self.assertEqual(self.views.count("liveBookmarkItem,"), 2)
        self.assertIn("livePost != nil ? liveBookmarkItem :", self.views)
        card = body(self.views, "    private func livePlayCard(topicID: Int) -> some View {")
        self.assertIn('session.go("topic-detail", context: ["topic": String(topicID)], zoom: true)', card)
        self.assertIn("if livePost != nil, let topicID = liveExtras?.topicID {", self.views)


class SavedOldSquarePost(unittest.TestCase):
    """(4) GATE B2: an old-square post from 我的收藏 reads through the saved list's scoped reader."""

    def test_legacy_route_uses_the_favourite_selection(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        detail = body(live, "    func postDetail(id: Int, community: Bool) async -> L06LivePostRead {")
        self.assertIn("let reader: any SquareReading = Self.reader(for: route, session: session)", detail)
        self.assertNotIn("let reader: SquareSessionReader = session.squareReader", detail)
        pick = body(live, "    private static func reader(for route: SquareContentRoute, session: AppSession) -> any SquareReading {")
        self.assertIn("guard route.generation == .legacySquare else { return session.squareReader }", pick)
        self.assertIn("favorites.selectPost(route, renderedScope: favorites.scope)", pick)
        self.assertIn("session.makeProfileFavoriteDetailReader(selection)", pick)

    def test_old_square_comment_offers_no_refused_delete(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        offer = body(live, "    private static func offersDelete(")
        # all-in 6 reasons: 删除 on an old-square comment is offered again only because the App gate now admits
        # exactly `POST api/comment/delete` (multipart `id`); without that admission it could only fail.
        self.assertIn('if comment.generation == .legacySquare { return comment.lifecycle != "DELETED" }', offer)
        routes = read("App/ReviewedProductionRoutes.swift")
        self.assertIn('case baseURL.appendingPathComponent("api/comment/delete").absoluteString:\n            requiredKeys = ["id"]; positiveKey = "id"; requiredTypeField = nil', routes)


class CommentLikeWithoutAnswer(unittest.TestCase):
    """(5) A comment like without an answer reads the post again, as a comment without one does."""

    def test_unconfirmed_like_rereads(self):
        views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        like = body(views, "    private func likeLiveComment(_ reply: ThreadReply) {")
        self.assertIn("if result == .unconfirmed { await loadLive(postID, keepShown: true) }", like)
        self.assertLess(like.index("session.toast(text.zh, text.en, haptic: .warning)"),
                        like.index("if result == .unconfirmed { await loadLive(postID, keepShown: true) }"))
        comment = body(views, "    private func commentLive(_ id: Int, text: String) {")
        self.assertIn("if result == .unconfirmed { await loadLive(id, keepShown: true) }", comment)


if __name__ == "__main__":
    unittest.main()
