"""Profile, crop, follow list and participants with live data (ui-1, all-in 10, 12-26).

Each test pins one repaired fault; every one of them fails on 915faa21f.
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


class FollowList(unittest.TestCase):
    def test_a_failed_page_can_be_read_again(self) -> None:
        # Core: `more()` returns nil while `error` is set, so 加载更多 failed for ever after one lost page.
        flow = read(ROOT / "Core" / "ProfileFollowListFlow.swift")
        self.assertIn("guard error == nil, hasLoaded, let nextCursor else { return nil }", flow)
        body = func_body(read(LIVE), "func followPage(")
        self.assertIn("flow.canRetry ? flow.retry() : flow.more()", body)


class Showcase(unittest.TestCase):
    def test_pictures_are_split_as_the_server_joins_them(self) -> None:
        self.assertIn('casePics.split(separator: ";"', read(ROOT / "Core" / "ProfileCasePortfolio.swift"))
        live = read(LIVE)
        self.assertIn("ProfileCasePortfolio(casePics: snapshot.casePics).images", live)
        self.assertNotIn('casePics.split(separator: ",")', live)


class WritesRunToTheirEnd(unittest.TestCase):
    """A view's task ends when its page leaves the screen. Core counts a cancelled write as unknown and then refuses
    every later one, so the adapter runs each write in its own task."""

    def test_profile_save_and_upload(self) -> None:
        live = read(LIVE)
        order = func_body(live, "private func inOrder<")
        self.assertIn("await before?.value", order)
        self.assertIn("profileWork = Task { @MainActor in _ = await task.value }", order)
        for name in ("func editableProfile(", "func saveProfile(", "func uploadPhoto("):
            with self.subTest(name):
                self.assertIn("await inOrder {", func_body(live, name))

    def test_a_running_upload_is_not_closed(self) -> None:
        live = read(LIVE)
        self.assertIn("guard uploadingPhotoID != id else { return }", func_body(live, "func cancelPhoto("))
        self.assertIn("guard uploadingPhotoID == nil else { return }", func_body(live, "func discardStagedPhotos()"))
        crop = read(L15 / "CropScreen.swift")
        self.assertIn('private var sendingLive: Bool { L15ALive.data != nil && phase == "submitting" }', crop)
        bar = crop[crop.index("private func bar(safeBottom: CGFloat) -> some View"):crop.index("private var rightTitle")]
        self.assertLess(bar.index("dropLivePhoto()"), bar.index(".disabled(sendingLive)"))
        self.assertLess(bar.index(".disabled(sendingLive)"), bar.index('C("还原", "Restore")'))


class ParticipantWrites(unittest.TestCase):
    def test_a_left_page_does_not_cancel_the_write(self) -> None:
        live = read(LIVE)
        self.assertIn("Task { @MainActor () async -> L15AWriteResult in await work() }", func_body(live, "private func toTheEnd("))
        for name in ("func saveParticipant(", "func deleteParticipant("):
            with self.subTest(name):
                self.assertIn("await toTheEnd {", func_body(live, name))

    def test_retry_after_an_unknown_answer_sends_the_same_request(self) -> None:
        live = read(LIVE)
        send = func_body(live, "private func sendParticipant(")
        self.assertIn("coordinator.canRetryOriginalCreate(open.original)", send)
        self.assertIn("await coordinator.retryOriginalCreate(open.original)", send)
        # Only for the text it was made from: other text is another person.
        self.assertIn("open.name == name, open.phone == phone", send)
        self.assertLess(send.index("retryOriginalCreate"), send.index("participantWrite(.save(draft)"))
        self.assertIn("openCreate = nil", func_body(live, "private func outcome(of"))


class ParticipantPages(unittest.TestCase):
    def test_a_deleted_participant_is_not_a_network_error(self) -> None:
        live = read(LIVE)
        self.assertIn("if Self.isGone(error) { return .empty }", func_body(live, "func participant(id: String)"))
        self.assertIn('case .empty:\n            // proto missing-param: 这位参与人已不存在.\n            phase = "missing-param"',
                      read(L15 / "AddressScreens.swift"))


class OnlyAPageOnScreenClosesItself(unittest.TestCase):
    def test_a_late_answer_does_not_close_the_page_below(self) -> None:
        address = read(L15 / "AddressScreens.swift")
        save = func_body(address, "@MainActor private func liveSave()")
        self.assertEqual((save.count("finish()"), save.count("hub.back()")), (1, 0))
        remove = func_body(address, "private func remove()")
        self.assertIn("if result == .done {", remove)
        self.assertEqual(remove[:remove.index("let id = existing?.id")].count("hub.back()"), 0)
        self.assertIn("onScreen: presence.onScreen", func_body(address, "private func close()"))
        form = read(L15 / "ProfileEditScreen.swift")
        self.assertIn("if presence.onScreen, !hub.stack.isEmpty { hub.back(haptic: false) }", form)
        for text in (address, form):
            self.assertIn(".onAppear { presence.appeared() }\n        .onDisappear { presence.left() }", text)

    def test_delete_is_sent_once(self) -> None:
        remove = func_body(read(L15 / "AddressScreens.swift"), "private func remove()")
        self.assertIn("!removing, !saving, !finished else { return }", remove)
        self.assertLess(remove.index("removing = true"), remove.index("data.deleteParticipant"))
        self.assertIn("removing = false", remove)


class ParticipantPhoneCountry(unittest.TestCase):
    def test_a_us_number_is_not_saved_as_a_mainland_one(self) -> None:
        # Core stores +1 and ten digits; the form kept the digits only, and 11 of them starting with 1 passed as +86.
        self.assertIn("PhoneCountryCode.isValidUnitedStatesWire(phone)", read(ROOT / "Core" / "ParticipantForm.swift"))
        address = read(L15 / "AddressScreens.swift")
        self.assertIn("let stored = phoneRegion.stored(phone)", func_body(address, "@MainActor private func liveSave()"))
        self.assertIn("show(stored: row.phone)", func_body(address, "@MainActor private func liveLoad() async {\n        guard let data = L15ALive.data else { return }\n        // proto signed-out"))
        self.assertIn("prefix: phoneRegion.dialCode", address)

    def test_the_country_is_asked_only_where_it_can_be_the_us(self) -> None:
        address = read(L15 / "AddressScreens.swift")
        self.assertIn("if asksCountry {", address)
        self.assertIn("ParticipantPhone.start(market: CheinRoutePrice.market())", func_body(address, "private func seed()"))


class RefusedNickname(unittest.TestCase):
    def test_an_invalid_name_is_not_called_taken(self) -> None:
        live = read(LIVE)
        self.assertEqual(live.count("return .nameRefused(taken: true, message: remote)"), 2)
        self.assertEqual(live.count("return .nameRefused(taken: false, message: remote)"), 2)
        form = read(L15 / "ProfileEditScreen.swift")
        self.assertIn('["占用", "已被使用", "已存在", "taken"]', func_body(form, "static func isTaken("))


class ProfileEditLive(unittest.TestCase):
    def setUp(self) -> None:
        self.text = read(L15 / "ProfileEditScreen.swift")

    def test_unsaved_preferences_survive_the_way_back(self) -> None:
        # `.task` runs again when a pushed page is left: the fresh read replaced what 点保存后生效 had promised.
        load = func_body(self.text, "@MainActor private func liveLoad() async")
        self.assertIn("let unsaved: Bool = liveLoaded && profile.prefs != L15AProfileCache.savedPrefs", load)
        self.assertIn("if !unsaved { profile.prefs = stored }", load)
        self.assertIn("L15AProfileCache.savedPrefs = stored", load)
        self.assertRegex(load, r'if liveLoaded \{\s*hub\.say\(C\("刷新失败，请重试"')

    def test_another_account_never_keeps_them(self) -> None:
        self.assertIn("liveLoaded = false\n                reloadTick += 1", func_body(self.text, "private func linkFinished("))


class SavedPhotos(unittest.TestCase):
    def setUp(self) -> None:
        self.text = read(L15 / "ProfileEditScreen.swift")

    def test_saved_photos_are_no_longer_unsaved(self) -> None:
        # The avatar stayed "staged" after 保存: the menu offered to discard it, and every later save claimed a review.
        saved = func_body(self.text, "@MainActor private func showSavedPhotos(")
        self.assertIn("await data.editableProfile()", saved)
        self.assertIn("profile.stagedAvatar = nil", saved)
        self.assertIn("profile.pics = value.workPictureURLs", saved)
        save = func_body(self.text, "@MainActor private func liveSave() async")
        self.assertLess(save.index("await showSavedPhotos(data)"), save.index('phase = "success"'))
        self.assertIn("hub.profile.stagedAvatar = nil", func_body(self.text, "    private func save() {"))

    def test_saved_banner_goes_with_the_next_change(self) -> None:
        self.assertIn('if unsaved, phase == "success" { phase = "normal" }', self.text)

    def test_a_second_avatar_is_not_offered_while_one_waits(self) -> None:
        # Core has no avatar target while one is staged: the pick ended in 暂时无法上传图片.
        self.assertIn("draft.avatarReplacement == nil,", read(ROOT / "App" / "ProfileEditView.swift"))
        sheet = func_body(self.text, "private func avatarSheet()")
        self.assertRegex(sheet, r"if !waiting \{\s*items\.append\(AccountAction\(title: C\(\"从相册选择\"")


class OnePhotoAtATime(unittest.TestCase):
    def test_no_save_and_no_second_pick_during_an_upload(self) -> None:
        text = read(L15 / "ProfileEditScreen.swift")
        pick = func_body(text, "private func livePick(")
        self.assertIn('!sendingPhoto, phase != "submitting" else { return }', pick)
        self.assertIn("defer { sendingPhoto = false }", pick)
        self.assertIn('enabled: phase != "submitting" && !sendingPhoto', text)
        self.assertIn("guard !sendingPhoto", func_body(text, "private func liveDiscard()"))


class PreferenceSheet(unittest.TestCase):
    def test_a_failed_category_read_is_an_error_with_a_retry(self) -> None:
        text = read(L15 / "ProfileEditScreen.swift")
        sheet = text[text.index("private struct PrefsSheet: View"):text.index("private struct FlowChips")]
        self.assertIn("if optionsFailed {", sheet)
        self.assertIn("{ optionsTick += 1 }", sheet)
        self.assertIn(".task(id: optionsTick)", sheet)
        self.assertIn("var names = liveOptions", sheet)


class CropMatchesTheUpload(unittest.TestCase):
    def test_a_picked_photo_moves_to_its_own_edges(self) -> None:
        crop = read(L15 / "CropScreen.swift")
        self.assertEqual(crop.count("AccountMetrics.cropPan * scale"), 2)
        self.assertIn("CropWindow.pan(drawn:", func_body(crop, "private func pan(at scale: CGFloat)"))
        self.assertEqual(crop.count("settle()"), 3)


class FollowListAnswers(unittest.TestCase):
    def setUp(self) -> None:
        self.text = read(L15 / "FollowListScreen.swift")

    def test_an_answer_counts_only_for_its_tab(self) -> None:
        load = func_body(self.text, "@MainActor private func liveLoad(")
        self.assertEqual(load.count("guard !Task.isCancelled, asked == tab else { return }"), 2)
        more = self.text[self.text.index("private var moreButton"):self.text.index("private var search")]
        self.assertIn("followers: asked == 1, more: true", more)
        self.assertIn("guard asked == tab else { return }", more)

    def test_a_fresh_read_replaces_earlier_taps(self) -> None:
        self.assertIn("for row in page.rows where row.id != busyID { hub.following[row.id] = nil }",
                      func_body(self.text, "@MainActor private func applyLive("))

    def test_the_numbers_follow_a_confirmed_change(self) -> None:
        flip = func_body(self.text, "private func flip(")
        self.assertIn("guard busyID == nil else { return }", flip)
        self.assertLess(flip.index("if result == .done {"), flip.index("await readCounts(data)"))


class NothingWithoutAnAnswer(unittest.TestCase):
    def test_a_search_without_a_match_says_so(self) -> None:
        text = read(L15 / "FollowListScreen.swift")
        self.assertIn('C("没有找到这位玩家", "Can\'t find this player")', text)
        self.assertIn('phase == "normal", query.isEmpty || visible.isEmpty {', text)

    def test_a_participant_row_has_an_action(self) -> None:
        text = read(L15 / "AddressScreens.swift")
        self.assertRegex(text, r'if L15ALive\.data != nil, !choosing \{\s*hub\.go\(CheinLink\.to\("address-edit"\), params: \["id": person\.id\]\)')


class OwnPostsAndUnblock(unittest.TestCase):
    def setUp(self) -> None:
        self.text = read(L15 / "UserProfileScreen.swift")

    def test_own_posts_go_past_the_first_page(self) -> None:
        self.assertIn("liveMemberID ?? (isLive ? memberData?.viewerID : nil)", self.text)
        self.assertIn("await loadMemberPosts(id: id, data: paged, more: false)", func_body(self.text, "@MainActor private func liveLoad() async"))
        self.assertIn("guard let id = pagedPostsID", func_body(self.text, "private func loadMoreMemberPosts("))
        self.assertRegex(self.text, r"\} else if tab == 0, pagedPostsID != nil \{\s*pagedPosts")

    def test_unblock_reads_the_follow_state_again(self) -> None:
        self.assertIn("if isLiveMember { reloadTick += 1 }", func_body(self.text, "private func unblock()"))


class OpenSave(unittest.TestCase):
    def test_retry_reads_before_it_gives_up(self) -> None:
        send = func_body(read(LIVE), "private func sendProfile(")
        self.assertRegex(send, r"isLocked \{[^}]*profileEditCoordinator\.load\(resendsPhotos: true\)")
        self.assertIn("else { return .unknown }", send)


if __name__ == "__main__":
    unittest.main()
