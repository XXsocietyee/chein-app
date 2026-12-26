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
    indent = source[:start].rsplit("\n", 1)[-1]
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
        self.assertIn("final class L06MessagesLive: L06MessagesData, L06ViewerPicture {", live)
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


if __name__ == "__main__":
    unittest.main()
