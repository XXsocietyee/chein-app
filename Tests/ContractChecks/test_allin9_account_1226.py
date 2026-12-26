"""Account pages (ui-1, all-in 9, part 04, 12-26): member link tab, English, largest text and mini-program parity.

Each test pins one repaired fault; every one of them fails on 2eec969e2.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI" / "Sources" / "L15Account"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def body(text: str, header: str) -> str:
    """The source of one declaration, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class MemberLinkTab(unittest.TestCase):
    def test_the_profile_opens_on_the_tab_of_its_link(self) -> None:
        page = read(L15 / "UserProfileScreen.swift")
        self.assertIn("_tab = State(initialValue: L15AMember.tab(params: params))", page)
        route = read(L15 / "Catalog.swift")
        route = route[route.index('case "user-profile":\n            if let scripted'):route.index('case "follow-list":\n            if L15ALive')]
        self.assertIn('route.params.filter { $0.key == "tab" }', route)
        self.assertEqual(route.count("tab.merging("), 2)


class ServerWordsInEnglish(unittest.TestCase):
    def test_every_theme_category_has_an_english_word(self) -> None:
        # sys_category type 1 on the server (migration_20261101_theme_categories.sql), sent in Chinese only.
        words = body(read(L15 / "ProfileEditScreen.swift"), "enum ProfilePrefs")
        for name in ("城市漫步", "历史人文", "美食探店", "解谜冒险", "夜游", "摄影打卡",
                     "艺术展览", "城市运动", "户外徒步", "亲子同行", "娱乐休闲", "生活美学"):
            with self.subTest(name):
                self.assertRegex(words, f'"{name}": "[A-Z][A-Za-z -]+"')

    def test_the_profile_translates_the_preferences(self) -> None:
        page = read(L15 / "UserProfileScreen.swift")
        self.assertNotIn("C(joined, joined)", page)
        self.assertEqual(page.count("ProfilePrefs.line("), 2)

    def test_the_profile_translates_the_city(self) -> None:
        page = read(L15 / "UserProfileScreen.swift")
        self.assertNotIn("C(city, city)", page)
        self.assertEqual(page.count("ProfileCityName.copy(city)"), 3)

class ProfileFormLimits(unittest.TestCase):
    def test_the_live_form_takes_24_and_140_characters(self) -> None:
        # gerenziliao.wxml: maxlength 24 for the nickname, 140 for the introduction; NicknameSuggestionServiceImpl MAX_LENGTH 24.
        form = read(L15 / "ProfileEditScreen.swift")
        self.assertIn("live ? (nick: 24, bio: 140) : (nick: 16, bio: 60)", form)
        fill = body(form, "private func fill(name: String")
        self.assertIn("Self.caps(live: L15ALive.data != nil)", fill)
        self.assertNotIn("max(16", fill)


class LanguageOfTheApp(unittest.TestCase):
    def test_chat_times_follow_the_language_of_the_app(self) -> None:
        live = read(ROOT / "App" / "CheinDataL15ChatsLive.swift")
        self.assertIn("LocaleDisplay.dayTime($0, locale: cheinLiveLocale)", live)
        self.assertNotIn("locale: .current", live)


class LargestText(unittest.TestCase):
    def test_a_tab_never_breaks_inside_a_word(self) -> None:
        tabs = body(read(L15 / "AccountSupport.swift"), "struct AccountTabs: View")
        self.assertIn(".lineLimit(oneWord ? 1 : nil)", tabs)
        self.assertIn(".minimumScaleFactor(oneWord ? 0.6 : 1)", tabs)


    def test_a_long_state_button_is_not_cut_off(self) -> None:
        button = body(read(L15 / "AccountSupport.swift"), "struct AccountStateButton: View")
        self.assertIn(".minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.7)", button)


    def test_the_settings_rows_stack(self) -> None:
        page = read(L15 / "SettingsScreen.swift")
        self.assertIn("AccountRowLayout.line(typeSize, spacing: CheinSpace.side)", body(page, "struct SettingsMeHeader: View"))
        self.assertIn("AccountRowLayout.line(typeSize, spacing: 12)", body(page, "private struct HowToSheet: View"))
        row = body(read(L15 / "L15SettingsChats.swift"), "struct L15SettingsChatRow: View")
        self.assertIn("AccountRowLayout.line(typeSize, spacing: 12, alignment: .top)", row)
        self.assertLess(row.index(".cheinBarText()"), row.index("width: AccountMetrics.tile"))


    def test_the_time_of_the_deletion_stacks(self) -> None:
        card = body(read(L15 / "DeregisterScreen.swift"), "private var cooling: some View")
        row = card[card.index("AccountRowLayout.line(typeSize"):card.index("Text(liveExecuteAfter")]
        self.assertNotIn("Spacer(", row)


    def test_the_profile_rows_read_from_the_leading_edge_when_stacked(self) -> None:
        form = read(L15 / "ProfileEditScreen.swift")
        line = body(form, "private struct ProfileLine: View")
        self.assertIn(".multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)", line)
        self.assertIn("VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing", line)
        names = body(form, "private var nicknameSuggestions: some View")
        self.assertIn("AccountRowLayout.line(typeSize, spacing: CheinSpace.side)", names)


class OneWordPerTerm(unittest.TestCase):
    """One English word for one Chinese term on the account pages."""

    @staticmethod
    def pages() -> str:
        return "\n".join(read(path) for path in sorted(L15.glob("*.swift")))

    def test_retry(self) -> None:
        self.assertNotIn('C("重试", "Try again")', self.pages())


    def test_verification_code(self) -> None:
        # Get verification code also left the field beside it about 110 pt on a 320 pt page.
        text = self.pages()
        self.assertNotIn("Get verification code", text)
        self.assertNotIn("Wrong or expired code", text)


    def test_mini_program(self) -> None:
        self.assertNotIn("mini program", self.pages())


    def test_cancelling_the_deletion(self) -> None:
        # Withdraw is 提现 and 撤回 in the app; 撤销注销申请 is Cancel.
        page = read(L15 / "DeregisterScreen.swift")
        self.assertNotIn("You can withdraw the request", page)
        self.assertNotRegex(page, r'"[^"]*[Ww]ithdrawal didn\'t finish"')
        self.assertIn('C("已撤销注销申请", "Deletion request canceled")', read(L15 / "AddressScreens.swift"))


    def test_a_settings_row_and_its_sheet_have_one_name(self) -> None:
        text = self.pages()
        for zh in ("隐私与定位", "城瘾玩法", "成为商家", "处置记录暂未取回"):
            with self.subTest(zh):
                self.assertEqual(len(set(re.findall(rf'C\("{zh}", "([^"]+)"\)', text))), 1)


class OwnClubPosts(unittest.TestCase):
    """MP cy/profile loadMyClubPosts: the own 帖文 end with the posts made in clubs; a tap opens the club."""

    def test_they_are_read_and_shown(self) -> None:
        live = body(read(ROOT / "App" / "CheinDataL15AccountProfileLive.swift"), "func selfClubPosts() async")
        self.assertIn("AccountPublishMPContract.ownClubPostsRequest(", live)
        self.assertIn("accountID == owner", live)
        page = read(L15 / "UserProfileScreen.swift")
        self.assertIn("await data.selfClubPosts()", body(page, "@MainActor private func liveLoad() async"))
        self.assertIn("guard isSelf, !memberPostsHasMore", body(page, "private var shownClubPosts: [L15APost]"))
        posts = body(page, "private var pagedPosts: some View")
        self.assertIn("memberPosts.isEmpty, shownClubPosts.isEmpty", posts)
        self.assertLess(posts.index("ForEach(Array(memberPosts.enumerated())"), posts.index("ForEach(shownClubPosts)"))

    def test_a_club_post_never_opens_as_a_community_post(self) -> None:
        card = body(read(L15 / "UserProfileScreen.swift"), "private struct PostCard: View")
        opening = body(card, "private func openPost()")
        self.assertLess(opening.index('hub.go("club-detail"'), opening.index('hub.go("post-detail"'))
        self.assertEqual(card.count('hub.go("post-detail"'), 1)
        self.assertIn('CheinShareLink.link("pages/club/detail/index?id=\\(clubID)&postId=\\(post.id)")', card)


    def test_the_reasons_against_a_deletion_have_english(self) -> None:
        page = read(L15 / "DeregisterScreen.swift")
        self.assertIn("title: DeregisterReason.copy(liveBlockers[index])", page)
        # AccountDeregistrationServiceImpl.collectBlockers sends these ten sentences, in Chinese only; the precheck of a
        # closed account sends one more.
        words = body(page, "enum DeregisterReason")
        self.assertEqual(len(re.findall(r'"[^"]*[\u4e00-\u9fff][^"]*": "[A-Z][^"\u4e00-\u9fff]+"', words)), 11)



if __name__ == "__main__":
    unittest.main()
