"""Batch 29, one look for off, missing and empty in discover, messages, posts and channel (look-social 1224).

Each test pins one repair; it fails when the old drawing comes back.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "CheinUI/Sources"


def read(rel):
    return (SRC / rel).read_text(encoding="utf-8")


def body(text, start, length=2400):
    i = text.index(start)
    return text[i:i + length]


class OffButtonOneFade(unittest.TestCase):
    """A switched-off main button fades once, as one picture, after `.compositingGroup()`, at the kit's
    `CheinButton.disabledOpacity` (ui-3 correction 12-24 10:42: 46 %, not the brief's 40 %)."""

    def test_post_publish_pill(self):
        part = body(read("L06Messages/U3PostEditor.swift"), "private var publishButton: some View")
        self.assertNotRegex(part, r"Capsule\(style: \.continuous\)\)\s*\n\s*\.opacity\(", "no fade on the label inside the button")
        self.assertRegex(part, r"\.disabled\(!canPublish\)\s*\n(\s*//[^\n]*\n)*\s*\.compositingGroup\(\)\s*\n\s*\.opacity\(canPublish \|\| busy \? 1 : CheinButton\.disabledOpacity\)")

    def test_report_pill(self):
        part = body(read("L06Messages/PeopleKit.swift"), "struct L06PeoplePill: View")
        self.assertNotIn(".opacity(enabled ? 1 : 0.45)", part)
        self.assertNotIn(".opacity(enabled ? 1 : 0.4)", part)
        self.assertRegex(part, r"\.buttonStyle\(L06ChannelViewsPressStyle\(\)\)\s*\n(\s*//[^\n]*\n)*\s*\.compositingGroup\(\)\s*\n\s*\.opacity\(enabled \? 1 : CheinButton\.disabledOpacity\)")

    def test_channel_primary_bar(self):
        part = body(read("L07Discord/Chrome.swift"), "struct DiscordPrimaryBar: View")
        self.assertRegex(part, r"\.compositingGroup\(\)\s*\n\s*\.opacity\(saving \|\| isComplete \|\| !dimsIncomplete \? 1 : CheinButton\.disabledOpacity\)")

    def test_merchant_pill_label(self):
        part = body(read("L02Discover/L02MIParts.swift"), "struct L02MIPillLabel: View", 900)
        self.assertRegex(part, r"\.compositingGroup\(\)\s*\n\s*\.opacity\(dim \? CheinButton\.disabledOpacity : 1\)")


class MissingCoverDarkCard(unittest.TestCase):
    """A missing, loading or failed picture is the dark card colour with the symbol in ink2, never a light grey."""

    FILES = [
        "L02Discover/L02DiscoverData.swift", "L02Discover/L02InviteCard.swift", "L06Messages/U3PostEditor.swift",
        "L06Messages/ChatLive.swift", "L06Messages/L06TeamInvite.swift", "L06Messages/PostKit.swift",
        "L06Messages/U3ChannelInfoCluster.swift", "L06Messages/ChannelAdmin.swift",
    ]

    def test_placeholders_use_the_card(self):
        bad = []
        for rel in self.FILES:
            for n, line in enumerate(read(rel).splitlines(), 1):
                if "CheinPicturePlaceholder(" in line and "fill: CheinPaper.card, ink: CheinPaper.ink2" not in line:
                    bad.append(f"{rel}:{n}")
        self.assertEqual(bad, [])

    def test_no_light_fill_behind_a_picture(self):
        bad = []
        for rel in self.FILES:
            lines = read(rel).splitlines()
            for n, line in enumerate(lines):
                if "CheinPicture(" not in line and "CheinRemotePicture(" not in line:
                    continue
                window = "\n".join(lines[n:n + 4])
                if re.search(r"secondaryFill|CheinColor\.raised|CheinPaper\.raised", window):
                    bad.append(f"{rel}:{n + 1}")
        self.assertEqual(bad, [])

    def test_invite_cover_has_a_symbol(self):
        text = read("L06Messages/L06TeamInvite.swift")
        self.assertNotRegex(text, r"\} else \{\s*\n\s*CheinPaper\.raised\s*\n")
        self.assertEqual(text.count("CheinPicturePlaceholder(.noAddress, fill: CheinPaper.card, ink: CheinPaper.ink2)"), 2)


class StatesOneLook(unittest.TestCase):
    """Empty, error and signed out: the module's state view; an error names what failed, then 检查网络后重试, then 重试."""

    CHECK = 'CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again")'
    NETWORK = "L06StateCopy.network"

    def test_no_old_error_line_in_state_views(self):
        # Discover keeps 检查网络后重试 (`A1.error`); messages / channel went back to 网络异常 (ui-3 12-24 11:07).
        bad = []
        for folder in ("L02Discover", "L07Discord"):
            for path in sorted((SRC / folder).glob("*.swift")):
                if path.name in ("OfficialOps.swift", "L02SavedPaging.swift"):
                    continue
                for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                    if "网络异常，请稍后重试" in line and "destructive" not in line and "static let offline" not in line:
                        bad.append(f"{path.name}:{n}")
        self.assertEqual(bad, [])

    def test_messages_and_channel_say_network_error_once(self):
        bad = [p.name for p in sorted((SRC / "L06Messages").glob("*.swift")) if "检查网络后重试" in p.read_text(encoding="utf-8")]
        if "检查网络后重试" in read("L01Frame/U3ChannelLivePage.swift"):
            bad.append("U3ChannelLivePage.swift")
        self.assertEqual(bad, [])
        literal = 'CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")'
        users = {p.name: p.read_text(encoding="utf-8").count(literal) for p in sorted((SRC / "L06Messages").glob("*.swift"))}
        self.assertEqual({k: v for k, v in users.items() if v}, {"L06StateBox.swift": 1}, "the sentence stands once, as L06StateCopy.network")
        self.assertIn("static let network = " + literal, read("L06Messages/L06StateBox.swift"))
        self.assertIn("static let networkLine = " + literal, read("L01Frame/U3ChannelLivePage.swift"))

    def test_errors_name_what_failed(self):
        pages = {
            "L06Messages/U3ImListView.swift": ["消息加载失败", "通知加载失败"],
            "L06Messages/IMListView.swift": ["消息加载失败"],
            "L06Messages/U3ImNew.swift": ["联系人加载失败"],
            "L06Messages/U3ImRequests.swift": ["私信请求加载失败"],
            "L06Messages/People.swift": ["联系人加载失败"],
            "L02Discover/TopicActivity.swift": ["推荐主题加载失败", "活动加载失败"],
            "L02Discover/G1CMerchantIntro.swift": ["商户入驻加载失败"],
            "L02Discover/SavedNotify.swift": ["提醒设置加载失败"],
        }
        for rel, titles in pages.items():
            text = read(rel)
            self.assertNotRegex(text, r'title: CheinCopy\(zh: "加载失败"', rel)
            for title in titles:
                self.assertIn(f'CheinCopy(zh: "{title}"', text, rel)

    def test_featured_themes_title(self):
        # ui-3 12-24 11:07: topic-list and the home-feed theme rail fail with 推荐主题加载失败.
        self.assertIn('L02TARetryBox(title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn\'t load featured themes"))', read("L02Discover/TopicActivity.swift"))
        self.assertIn('(kind == 0 ? CheinCopy(zh: "推荐主题加载失败", en: "Couldn\'t load featured themes")', read("L02Discover/HomeFeed.swift"))

    def test_im_new_uses_the_state_box(self):
        part = body(read("L06Messages/U3ImNew.swift"), "@ViewBuilder private var content: some View", 1800)
        self.assertNotIn("ContentUnavailableView", part)
        self.assertIn(self.NETWORK, part)
        results = body(read("L06Messages/U3ImNew.swift"), "@ViewBuilder private var results: some View", 1400)
        self.assertRegex(results, r'L06StateBox\(icon: "magnifyingglass", title: CheinCopy\(zh: "没有找到「', "no grey line for no results")

    def test_im_requests_error_uses_the_state_box(self):
        part = body(read("L06Messages/U3ImRequests.swift"), 'case "error":', 500)
        self.assertNotIn("ContentUnavailableView", part)
        self.assertIn(self.NETWORK, part)


class CountsWritten(unittest.TestCase):
    """Counts of 1,000 and more: 1,284 / 1.2万 (threads.js `fmt`), never the bare 1284."""

    def test_my_likes_counts(self):
        part = body(read("L02Discover/SavedNotify.swift"), "struct L02MyLikes: View", 40000)
        self.assertNotRegex(part, r'lineLabel\([^\n]*"\\\(post\.(likes|comments)')
        self.assertEqual(part.count("L02Format.social("), 3)

    def test_social_formatter_rule(self):
        part = body(read("L02Discover/Session.swift"), "static func social(_ value: Int, lang: CheinLang) -> String", 1400)
        for piece in ("value >= 10_000", '+ "万"', '+ "K"', '+ "M"', "value >= 1_000", 'Locale(identifier: "en_US")'):
            self.assertIn(piece, part)

    def test_post_comment_likes(self):
        self.assertNotIn('Text("\\(comment.likes)")', read("L06Messages/PostViews.swift"))
        self.assertIn("Text(countText(comment.likes))", read("L06Messages/PostViews.swift"))


class BarButtonsDrawnOnce(unittest.TestCase):
    """Review 12-24 #1: a bar button with its own glass is not wrapped in the system capsule again (`l06OwnGlass`)."""

    def test_page_can_hide_the_shared_capsule(self):
        part = body(read("L06Messages/Components.swift"), "var body: some View {\n        content\n            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)", 1200)
        self.assertIn("ToolbarItem(placement: .l06Trail) { trailing }.l06OwnGlass()", part)

    def test_im_list_and_channel_create(self):
        self.assertIn("root: !requestsOnly, ownGlass: true, trailing: {", read("L06Messages/IMListView.swift"))
        admin = read("L06Messages/ChannelAdmin.swift")
        self.assertIn("ToolbarItem(placement: .l06Trail) { navCreate }.l06OwnGlass()", admin)
        self.assertIn('L06Page(title: title, ownGlass: true, trailing: { if phase == "signed-out" { navCreate } })', admin)


class LiveReplySpacing(unittest.TestCase):
    """Review 12-24 #3: a reply without the like / reply line keeps `.th2-post`'s 10 pt above its hairline.
    Batch 29 (#1137): a live comment draws that line when it is offered, so the room follows the line, not `livePost`."""

    def test_bottom_room(self):
        part = body(read("L06Messages/PostViews.swift"), "private func replyRow(_ reply: ThreadReply) -> some View", 6000)
        self.assertIn(".padding(.bottom, offersCommentLike(reply) || offersCommentReply(reply) ? 0 : L06PostMetric.replyBottom)", part)
        self.assertIn("static let replyBottom: CGFloat = CheinRadius.xs + CheinRadius.xs / 4", read("L06Messages/PostKit.swift"))


class PostDetailOneMore(unittest.TestCase):
    """Review 12-24 #4: post-detail has one ⋯, in the bar, with the whole post menu and no entry twice."""

    def test_one_more_button(self):
        text = read("L06Messages/PostViews.swift")
        self.assertNotIn("postMore", text)
        self.assertEqual(text.count('L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), glass: glass) { navMore() }'), 1)

    def test_menu_entries(self):
        text = read("L06Messages/PostViews.swift")
        menu = text[text.index("private func navMore() {"):text.index("/// The viewer's ⋯ items.")]
        branches = re.split(r"\n {12}return\n", menu)
        self.assertEqual(len(branches), 3, "own post, live post of someone else, sample post of someone else")
        expected = [
            ['L06MenuItem("编辑"', 'L06MenuItem("分享"', "session.copyLinkItem", 'L06MenuItem("删除"'],
            ["session.copyLinkItem", 'L06MenuItem("屏蔽"', 'L06MenuItem("举报"'],
            ['L06MenuItem("保存"', "session.copyLinkItem", 'L06MenuItem("不感兴趣"', 'L06MenuItem("屏蔽"', 'L06MenuItem("举报"'],
        ]
        for branch, entries in zip(branches, expected):
            for entry in entries:
                self.assertEqual(branch.count(entry), 1, entry)


class ChannelStateRoom(unittest.TestCase):
    """Review 12-24 #5: the channel's empty and failed list keep the 消息 empty state's room above the rings."""

    def test_clearance(self):
        text = read("L01Frame/U3ChannelLivePage.swift")
        self.assertIn("static let stateClearance: CGFloat = CheinRadius.l * 2 - CheinSpace.sectionTop", text)
        self.assertEqual(text.count(".padding(.top, Self.stateClearance)"), 3)


class ReviewCopy(unittest.TestCase):
    """Review 12-24 #6: the channel's signed-out line is not 登录后查看 twice; 编辑帖文 has no 只能修改正文 note."""

    def test_channel_signed_out_line(self):
        text = read("L01Frame/U3ChannelLivePage.swift")
        self.assertIn('detail: CheinCopy(zh: "俱乐部、频道和消息", en: "Clubs, channels and messages"),', text)
        self.assertNotIn("登录后查看俱乐部服务器", text)

    def test_channel_error_names_what_failed(self):
        part = body(read("L01Frame/U3ChannelLivePage.swift"), "private func unread(_ trouble: U3ChannelLiveStore.Trouble) -> some View", 700)
        self.assertIn('CheinCopy(zh: "消息加载失败", en: "Couldn’t load messages")', part)
        self.assertIn("detail: Self.networkLine,", part)

    def test_no_edit_note(self):
        self.assertNotIn("只能修改正文", read("L06Messages/PostComposeSheet.swift"))
        self.assertNotIn("editNote", read("L06Messages/U3PostEditor.swift"))

    def test_post_detail_keeps_its_own_titles(self):
        # ui-3 correction 12-24 10:42: 动态加载失败 and 回复没能加载 are the approved page's own words.
        text = read("L06Messages/PostViews.swift")
        self.assertIn('title: CheinCopy(zh: "动态加载失败", en: "Couldn\'t load updates"), detail: L06StateCopy.network', text)
        self.assertIn('title: CheinCopy(zh: "回复没能加载", en: "Couldn\'t load replies"), detail: L06StateCopy.network', text)


class FriendProfileHeroFade(unittest.TestCase):
    """Review 12-24 #7: the hero fade reaches the page ground before the cut picture ends (no edge under the tabs)."""

    def test_fade_ends_inside_the_picture(self):
        part = body(read("L06Messages/PeopleViews.swift"), "private var hero: some View {", 2200)
        self.assertIn(".frame(height: L06PeopleProfileMetrics.hero - L06PeopleProfileMetrics.fade)", part)
        self.assertIn(".init(color: CheinColor.ground, location: L06PeopleProfileMetrics.fadeSolid)", part)
        self.assertNotIn(".frame(height: L06PeopleProfileMetrics.fadeHeight)", part)
        self.assertIn("static let fadeSolid: CGFloat = 0.85", read("L06Messages/PeopleViews.swift"))


class DiscoverBarOwnGlass(unittest.TestCase):
    """Review 12-24 10:55 #1/#2: discover bar buttons with their own disc are not wrapped in the bar's glass again."""

    def test_bar_can_be_told(self):
        part = body(read("L02Discover/L02SNKit.swift"), "struct L02SNBar<Trailing: View>: ViewModifier {", 2400)
        self.assertIn("if showsTrailing && Trailing.self != EmptyView.self && ownGlass {", part)
        self.assertIn(".l02OwnGlass()", part)
        self.assertIn("if showsTrailing && Trailing.self != EmptyView.self && !ownGlass {", part)

    def test_topic_list_not_activity_list(self):
        text = read("L02Discover/TopicActivity.swift")
        self.assertIn('title: CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang),\n            onBack: { session.pop() },\n            ownGlass: true,', text)
        events = body(text, 'title: CheinCopy(zh: "官方活动", en: "Official events").text(lang),', 200)
        self.assertNotIn("ownGlass", events)


    def test_notifications_more(self):
        self.assertIn(".l02SNBar(L02SNCopy.notifications.text(lang), ownGlass: true, onBack: { session.pop() }) {", read("L02Discover/SavedNotify.swift"))


class DiscoverMargins(unittest.TestCase):
    """Review 12-24 10:55 #3/#4: topic-list head and the search 类别 heading start on the title's line (16 pt)."""

    def test_topic_list_head(self):
        text = read("L02Discover/TopicActivity.swift")
        self.assertIn("static let headSide: CGFloat = CheinSpace.side", text)
        head = body(text, "private var head: some View {", 700)
        self.assertIn(".padding(.horizontal, L02TALayout.headSide)", head)
        chips = body(text, "private var chipRow: some View {", 900)
        self.assertIn(".padding(.horizontal, L02TALayout.headSide)", chips)
        self.assertIn("static let paperSide: CGFloat = 20", text)


    def test_search_category_heading(self):
        part = body(read("L02Discover/Search.swift"), 'Text(CheinCopy(zh: "类别", en: "Category").l02(lang))', 500)
        self.assertNotIn(".padding(.horizontal, 36)", part)
        self.assertIn(".padding(.horizontal, CheinPaperMetric.side)", part)


class EdgeBackOnSystemPush(unittest.TestCase):
    """Review 12-24 10:55 #7: on a system push `l06EdgeBack` adds no gesture and reports no CheinInnerNavigation."""

    def test_system_push_passes_through(self):
        part = body(read("L06Messages/ChannelViews.swift"), "private struct L06EdgeBack: ViewModifier {", 1200)
        self.assertIn("@Environment(\\.cheinPushedPage) private var systemPushed", part)
        self.assertRegex(part, r"if systemPushed \{\s*\n\s*content\s*\n\s*\} else \{\s*\n\s*laneSwipe\(content\)")
        swipe = body(read("L06Messages/ChannelViews.swift"), "private func laneSwipe(_ content: Content) -> some View {", 600)
        self.assertIn(".preference(key: CheinInnerNavigation.self, value: true)", swipe)


class SearchMapRowInTheBar(unittest.TestCase):
    """Review 12-24 10:55 #6: search-map live: back, field and filter in the system bar; the map behind it."""

    def test_row_in_the_bar(self):
        text = read("L02Discover/L02SearchMapLive.swift")
        self.assertNotIn("private var topBar", text)
        items = body(text, "private var barItems: some ToolbarContent {", 1100)
        self.assertIn("if !pushed && !hostPushed {", items)
        self.assertIn("ToolbarItem(placement: .principal) {", items)
        self.assertIn("searchField.frame(width: L02SMLogic.fieldWidth(page: pageWidth))", items)
        self.assertIn("ToolbarItem(placement: .l02Trail) {", items)
        self.assertEqual(items.count(".l02OwnGlass()"), 3)
        main = body(text, "    var body: some View {\n        ZStack {\n            mapLayer", 700)
        self.assertIn(".toolbar { barItems }", main)
        self.assertIn(".padding(.top, CheinSpace.fieldHeight - CheinRadius.xs", text)
        self.assertIn("text: $query,", body(text, "private var searchField: some View {", 600))


if __name__ == "__main__":
    unittest.main()
