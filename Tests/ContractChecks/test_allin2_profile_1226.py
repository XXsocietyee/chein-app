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
        self.assertIn("Self.workPictures(snapshot).map(ProfileStoredMedia.stable) == shown.map(ProfileStoredMedia.stable)", keep)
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


class NicknameCheck(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read(L15 / "ProfileEditScreen.swift")
        self.form = self.page[self.page.index("struct ProfileKitForm: View"):]

    def test_the_form_asks_while_the_player_types(self) -> None:
        self.assertIn(".onChange(of: trimmed) { _, _ in checkNickname() }", self.form)
        self.assertIn("trimmed != original", func_body(self.form, "private func checkNickname()"))
        self.assertIn('C("换一批", "Shuffle")', func_body(self.form, "private var nicknameSuggestions: some View"))

    def test_an_old_answer_is_dropped(self) -> None:
        model = read(L15 / "NicknameChecker.swift")
        ask = func_body(model, "private func ask(")
        self.assertEqual(ask.count("self.run == asked else { return }"), 2)
        self.assertLess(ask.index("Task.sleep(for: pause)"), ask.index("await reads.check(text)"))
        self.assertIn("run += 1", func_body(model, "private func restart("))

    def test_a_failed_check_does_not_block_the_save(self) -> None:
        error = func_body(self.form, "private var nickError: CheinCopy?")
        self.assertIn("case .idle, .checking, .available, .failed: break", error)
        ready = func_body(self.form, "private var ready: Bool")
        self.assertNotIn("checker", ready)
        self.assertNotIn("checked", ready)

    def test_the_answers_come_from_the_core_reader_only(self) -> None:
        live = read(LIVE)
        self.assertIn("session?.profileNicknameReader?.isConfigured == true", func_body(live, "var checksNicknames: Bool"))
        # The page never lends itself the read approval.
        self.assertNotIn("ProfileNicknameReadApproval(", live)
        self.assertIn("data.checksNicknames else { return nil }", func_body(self.form, "private var nicknameReads"))


class OwnPage(unittest.TestCase):
    def test_the_level_is_the_one_of_the_me_tab(self) -> None:
        # QA-552: 个人主页 showed the account level (`levelId`), 我的 the exploration level.
        level = func_body(read(LIVE), "func explorationLevel() async -> Int?")
        self.assertIn("overview.center.value?.level ?? overview.progress.value?.level", level)
        self.assertIn("center?.level ?? progress?.level", read(ROOT / "App" / "CheinDataL01FrameLive.swift"))
        page = read(L15 / "UserProfileScreen.swift")
        self.assertIn("guard let level = explorationLevel else", func_body(page, "private var selfLevel: CheinCopy"))
        self.assertNotIn("liveSelf.level", page)

    def test_another_player_has_no_level(self) -> None:
        data = read(L15 / "L15AMemberProfileData.swift")
        self.assertNotIn("level", data[data.index("public struct L15AMemberProfile:"):data.index("public enum L15AMemberLoad")])
        self.assertNotIn("城市探索者", func_body(read(L15 / "UserProfileScreen.swift"), "private var subCopy: CheinCopy?"))

    def test_one_photo_is_singular(self) -> None:
        self.assertIn('count == 1 ? "1 photo"', func_body(read(L15 / "UserProfileScreen.swift"), "static func photoCount("))


if __name__ == "__main__":
    unittest.main()
