"""Profile functions with live data (ui-1, all-in 2 / 05, 12-26).

Each test pins one repaired fault or one function that the live page left out; every one fails on b009814ca.
"""
from __future__ import annotations

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI" / "Sources" / "L15Account"
LIVE = ROOT / "App" / "CheinDataL15AccountProfileLive.swift"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def func_body(text: str, header: str) -> str:
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class FollowListLoadMore(unittest.TestCase):
    def test_a_page_asked_before_a_new_list_is_dropped(self) -> None:
        # 关注 → 粉丝 → 关注 during the read: the tab is the same again, but its list was read anew. The old answer said
        # 加载失败, and until it came 加载更多 did nothing in either tab.
        text = read(L15 / "FollowListScreen.swift")
        load = func_body(text, "@MainActor private func liveLoad(")
        self.assertIn("listRead += 1\n        liveLoadingMore = false", load)
        self.assertLess(load.index("listRead += 1"), load.index("await data.followPage("))
        more = text[text.index("private var moreButton"):text.index("private var search")]
        self.assertIn("let read = listRead", more)
        self.assertLess(more.index("guard read == listRead else { return }"), more.index("liveLoadingMore = false"))


class RefusalInEnglish(unittest.TestCase):
    def test_a_chinese_reason_has_an_english_line_of_our_own(self) -> None:
        text = read(L15 / "L15AccountProfileData.swift")
        copy = func_body(text, "static func copy(_ result: L15AWriteResult)")
        self.assertNotIn("C(message, message)", copy)
        self.assertEqual(copy.count("serverCopy(message, or:"), 2)
        self.assertIn("return C(message, chinese ? own.en : message)", func_body(text, "static func serverCopy("))


class RemovePictures(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read(L15 / "ProfileEditScreen.swift")
        self.live = read(LIVE)

    def test_the_live_sheets_can_take_a_picture_out(self) -> None:
        pics = func_body(self.page, "private func picsSheet()")
        self.assertIn("hub.present(LivePicsSheet(", pics)
        qr = func_body(self.page, "private func wechatSheet()")
        self.assertIn("hub.present(LiveQRSheet(", qr)
        self.assertIn('C("删除这张作品图", "Delete this photo")', func_body(self.page, "private struct LivePicsSheet: View"))
        self.assertIn('C("清除联系二维码", "Remove contact QR code")', func_body(self.page, "private struct LiveQRSheet: View"))

    def test_a_removal_names_the_pictures_the_player_saw(self) -> None:
        keep = func_body(self.live, "private func keepWorkPictures(")
        self.assertIn("Self.workPictures(snapshot) == shown", keep)
        self.assertIn("ProfileCasePictureSubset(source: snapshot.casePics, retainedIndices: keeping)", keep)
        # Bound to the pictures seen; the clear-all flag of Core is not.
        self.assertNotIn("next.removesCasePictures", keep)
        load = func_body(self.live, "private func readProfile()")
        self.assertIn("casePictureSubset?.matches(source: snapshot.casePics) == false", load)

    def test_a_removal_alone_is_saved(self) -> None:
        send = func_body(self.live, "private func sendProfile(")
        self.assertIn("!model.draft.stagedUploads.isEmpty || Self.removesPhotos(model.draft)", send)
        self.assertIn("draft.removesContactQR || draft.casePictureSubset != nil", func_body(self.live, "private static func removesPhotos("))
        save = func_body(self.live, "private func saveWithPhotos(")
        self.assertIn("removesContactQR: base.removesContactQR", save)
        self.assertIn("casePictureSubset: base.casePictureSubset", save)

    def test_removals_wait_in_line_with_reads_and_saves(self) -> None:
        for name in ("func stageWorkPictures(", "func stageContactQRRemoval("):
            with self.subTest(name):
                self.assertIn("await inOrder {", func_body(self.live, name))

    def test_a_removal_survives_the_way_back_from_crop(self) -> None:
        load = func_body(self.page, "@MainActor private func liveLoad() async")
        self.assertIn("ProfileStagedPictures.show(data.stagedPhotos(), of: value, in: profile)", load)


class PhotosGivenUp(unittest.TestCase):
    def test_the_next_save_does_not_claim_them(self) -> None:
        # Core drops staged photos when the profile changed elsewhere; the page kept showing them, and the retry then
        # said 新头像审核中 for a photo that was never sent.
        page = read(L15 / "ProfileEditScreen.swift")
        save = func_body(page, "@MainActor private func liveSave() async")
        self.assertIn("let staged: L15AStagedPhotos = data.stagedPhotos()", save)
        self.assertIn("L15ALive.saveCopy(result, before: staged, after: left)", save)
        self.assertIn("showStaged(left)", save)
        form = func_body(page, "    private func save() {")
        self.assertIn("if staged.avatar != nil { hub.profile.avatarReview = true }", form)


if __name__ == "__main__":
    unittest.main()
