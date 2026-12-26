"""Dead ends of the account and growth pages in Release (ui-1, batch 28, agent A).

Rule E: no success message before the server answered, no button without an action. Each test pins one row of
`handoff/review-1222/dead-ends-ui1-1224.md`; every one of them fails on 3abe46617.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI" / "Sources"
L15 = SOURCES / "L15Account"
L16 = SOURCES / "L16Growth"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def type_body(text: str, header: str) -> str:
    """The source of one top-level type, from `header` to the next top-level declaration."""
    start = text.index(header)
    following = re.search(r"\n(?:private |fileprivate |public |@MainActor )*(?:struct|final class|class|enum|extension) ",
                          text[start + len(header):])
    end = start + len(header) + following.start() if following else len(text)
    return text[start:end]


def func_body(text: str, header: str) -> str:
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    open_at = text.index("{", start)
    depth = 0
    for index in range(open_at, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class PrivacyLocationSheetWrites(unittest.TestCase):
    """L15-1 / L15-2: settings › 隐私与定位 says 已关闭 / 已撤回 only after the live write confirmed."""

    def setUp(self) -> None:
        self.sheet = type_body(read(L15 / "SettingsScreen.swift"), "private struct PrivacyLocationSheet")

    def test_l15_2_withdraw_roam_calls_the_server(self) -> None:
        body = func_body(self.sheet, "private func withdrawRoam()")
        self.assertIn("privacyWithdrawRoam()", body)
        self.assertRegex(body, r"if done \{\s*hub\.say\(C\(\"已撤回漫游定位同意\"")
        self.assertEqual(self.sheet.count('hub.say(C("已撤回漫游定位同意"'), 1)

    def test_l15_1_disable_nearby_calls_the_server(self) -> None:
        body = func_body(self.sheet, "private func closePresence()")
        self.assertIn("privacyDisableNearby()", body)
        self.assertRegex(body, r"if done \{\s*hub\.say\(C\(\"已关闭附近的人位置分享\"")
        self.assertEqual(self.sheet.count('hub.say(C("已关闭附近的人位置分享"'), 1)

    def test_the_sample_timer_is_only_the_fallback_without_live_data(self) -> None:
        body = func_body(self.sheet, "private func run(")
        self.assertIn("L15SettingsSource.data", body)
        self.assertRegex(body, r"if let live \{\s*confirmed = await write\(live\)\s*\} else \{\s*try\? await Task\.sleep")


class PrivacySwitchesWaitForTheRead(unittest.TestCase):
    """privacy › 首页城市自动定位 / 附近的人位置分享: no tap before the first read, a refusal goes back and says so,
    a setting the server cannot read draws no switch."""

    def setUp(self) -> None:
        self.text = read(L15 / "PrivacyScreen.swift")

    def test_switches_are_disabled_until_the_first_read(self) -> None:
        self.assertIn("fileprivate var switchesReady: Bool { L15SettingsSource.data == nil || livePrivacy != nil }",
                      self.text)
        self.assertIn("homeCityReady: Bool { switchesReady && livePrivacy?.homeCityReadFailed != true }", self.text)
        self.assertIn("nearbyReady: Bool { switchesReady && livePrivacy?.nearby != nil || L15SettingsSource.data == nil }", self.text)
        for title, ready in (('C("首页城市自动定位"', "homeCityReady"),
                             ('C("附近的人位置分享", "Location sharing with people nearby"), subtitle', "nearbyReady")):
            start = self.text.index("AccountToggleRow(title: " + title)
            closing = self.text.index("\n                }", start)
            self.assertIn(f".disabled(!{ready})", self.text[start:closing], title)

    def test_the_typed_save_properties_of_batch_27_stay(self) -> None:
        self.assertIn("save: homeCitySave)", self.text)
        self.assertIn("save: nearbySave)", self.text)

    def test_nothing_to_read_draws_no_switch(self) -> None:
        self.assertIn("if showsHomeCitySwitch {", self.text)
        self.assertIn("if showsNearbySwitch {", self.text)
        self.assertIn("livePrivacy.map { $0.homeCity != nil || $0.homeCityReadFailed } ?? true", self.text)
        # 12-26 (owner's review): Release refuses the read and 关闭 of 附近的人位置分享, so without an answer there is no row.
        self.assertIn("L15NotInV1.nearbySharing && (L15SettingsSource.data == nil || livePrivacy?.nearby != nil)", self.text)

    def test_a_failed_read_keeps_the_switch_and_offers_a_new_read(self) -> None:
        load = func_body(self.text, "fileprivate func loadLive() async")
        # 12-26 (QA of 32, F4): the server's gate refuses the read of 附近的人位置分享, so that one is no error of the page.
        self.assertRegex(load, r'if settings\.homeCityReadFailed \{\s*phase = "location-read-error"')
        self.assertNotIn("nearbyOffRow", self.text)
        self.assertIn('case "location-read-error":\n            return C("定位设置加载失败，请重试"', self.text)
        self.assertRegex(self.text, r'if phase == "location-read-error", L15SettingsSource\.data != nil \{\s*//[^\n]*\n\s*Task \{ @MainActor in await loadLive\(\) \}')
        model = read(L15 / "L15SettingsData.swift")
        self.assertIn("homeCityReadFailed: Bool = false, nearbyReadFailed: Bool = false", model)
        live = read(ROOT / "App" / "CheinDataL15SettingsLive.swift")
        self.assertIn("homeCityReadFailed = true", live)
        self.assertIn("nearbyReadFailed: nearby == nil && hasRoamSession", live)

    def test_a_refused_home_city_save_says_so(self) -> None:
        body = func_body(self.text, "@MainActor fileprivate func saveHomeCity(")
        self.assertIn('if confirmed != on { phase = "home-city-error" }', body)


class SystemPermissionRowOpensSettings(unittest.TestCase):
    """L15-3: privacy › 系统权限设置 opens iPhone 设置 › 城瘾 instead of only saying so."""

    def test_l15_3_row_opens_the_settings_url(self) -> None:
        text = read(L15 / "PrivacyScreen.swift")
        row = text[text.index('AccountRow(title: C("系统权限设置"'):]
        row = row[:row.index("\n")]
        self.assertIn("action: openSystemSettings)", row)
        body = func_body(text, "private func openSystemSettings()")
        self.assertIn("URL(string: UIApplication.openSettingsURLString)", body)
        self.assertIn("UIApplication.shared.open(url)", body)


class HowToStepsArePlainRows(unittest.TestCase):
    """L15-4: settings › 城瘾玩法: the four step tiles are no buttons; 开始探索 stays."""

    def test_l15_4_steps_have_no_button(self) -> None:
        sheet = type_body(read(L15 / "SettingsScreen.swift"), "private struct HowToSheet")
        loop = sheet[sheet.index("ForEach(steps.indices"):sheet.index('CheinButton(hub.text(C("开始探索"')]
        self.assertNotIn("Button", loop)
        self.assertNotIn("hub.say", sheet)
        self.assertIn('hub.go(CheinLink.to("roam"))', sheet)


class ComplaintRefreshReadsTheServer(unittest.TestCase):
    """L16-1: complaint › 处理进展 › 刷新 says 进展已刷新 only after the live history read loaded."""

    def test_l16_1_refresh_runs_the_history_read(self) -> None:
        text = read(L16 / "ComplaintPage.swift")
        block = func_body(text, "private var historyBlock: some View")
        live = block[block.index("if let data = L16Live.data {"):block.index("} else {")]
        self.assertIn("work: { await refreshLiveHistory(data) }", live)
        self.assertIn('done: { bus.say(CheinCopy(zh: "进展已刷新"', live)
        self.assertIn('failed: { bus.say(CheinCopy(zh: "刷新失败，请重试"', live)
        refresh = func_body(text, "private func refreshLiveHistory(")
        self.assertRegex(refresh, r"case \.failed, \.loading:\s*return false")

    def test_the_busy_button_runs_real_work_before_done(self) -> None:
        kit = read(L16 / "L16ComplKit.swift")
        self.assertIn("var work: (@MainActor () async -> Bool)? = nil", kit)
        self.assertRegex(kit, r"let ok: Bool = await work\(\)\s*busy = false\s*if ok \{\s*finished \+= 1\s*done\(\)")


class ComplaintCopyNeedsANote(unittest.TestCase):
    """complaint › 复制处理说明: no copy action while the note is empty (a pending complaint)."""

    def test_copy_action_only_with_a_note(self) -> None:
        menu = func_body(read(L16 / "ComplaintPage.swift"), "private func historyMenu(")
        guard_at = menu.index("if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {")
        self.assertLess(guard_at, menu.index('"复制处理说明"'))
        self.assertIn("CheinShareTargets.copy(note)", menu)


class SharesHaveTheirOwnTarget(unittest.TestCase):
    """Legal page 分享 and profile post 分享 shared the general app text and link."""

    def test_profile_post_shares_its_own_link(self) -> None:
        text = read(L15 / "UserProfileScreen.swift")
        card = type_body(text, "private struct PostCard")
        share = func_body(card, "private func sharePost()")
        self.assertIn("link: postLink", share)
        self.assertIn('CheinShareLink.link("pages/square/detail/index?id=\\(post.id)")', card)

    def test_a_post_with_nothing_to_share_has_no_share(self) -> None:
        card = type_body(read(L15 / "UserProfileScreen.swift"), "private struct PostCard")
        self.assertIn("private var sharesPost: Bool { !isLive || !postBody.isEmpty || postLink != nil }", card)
        # Batch 29: live, the gated 分享 opens the system share sheet at once with the post's own link.
        self.assertRegex(card, r"if sharesPost \{\s*if isLive \{")
        self.assertRegex(card, r"CheinShareNow\(title: name, text: String\(body\.prefix\(80\)\), link: postLink\)")
        self.assertRegex(card, r"\} else \{\s*Button \{ sharePost\(\) \}")

    def test_the_share_sheet_takes_the_item_target(self) -> None:
        support = read(L15 / "AccountSupport.swift")
        self.assertIn("func share(title: CheinCopy? = nil, text: String? = nil, link: String? = nil)", support)
        self.assertIn("link: title == nil && link == nil ? CheinShareLink.link() : link", support)

    def test_legal_page_has_no_share_without_a_document_link(self) -> None:
        text = read(L15 / "LegalScreen.swift")
        self.assertIn("private var sharesDocument: Bool { L15SettingsSource.data == nil && CheinData.samplesAllowed }", text)
        self.assertIn("AccountNav(trailing: sharesDocument ? AnyView(", text)


class AppealRowsOpenOnlyWhatTheyName(unittest.TestCase):
    """appeal: a live row opened the general participation list instead of its own session."""

    def test_live_appeal_rows_have_no_tap_and_no_arrow(self) -> None:
        text = read(L16 / "AppealPage.swift")
        self.assertIn("private var opensScore: Bool { L16Live.data == nil }", text)
        row = func_body(text, "private func row(_ item: L16AppealItem)")
        self.assertRegex(row, r'if opensScore \{\s*Image\(systemName: "chevron\.right"\)')
        self.assertRegex(row, r'if opensScore \{\s*Button \{\s*bus\.push\(CheinLink\.to\("orient-score"\)')
        self.assertEqual(row.count("bus.push("), 1)


if __name__ == "__main__":
    unittest.main()
