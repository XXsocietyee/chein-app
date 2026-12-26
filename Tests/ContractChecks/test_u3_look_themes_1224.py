"""ui-3 look, themes (batch 29): L17 themes, templates and guide pages against the approved HTML.

Rows refer to handoff/review-1222/native-briefs-1224/look-themes.md. One test per repaired point; each fails when
that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L17 = "CheinUI/Sources/L17Topics/"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


class SignedOutStatusWord(unittest.TestCase):
    """1: template-detail@signed-out says only 未登录 (proto r2a-status R.dot(C.idle, '未登录'))."""

    def test_status_word_is_signed_out_only(self):
        line = between(read(L17 + "Templates.swift"), "} else if signedOut {", "session.go(\"login\")")
        self.assertIn('word: L17Copy("未登录", "Signed out")', line)
        self.assertNotIn("登录后", line)


class StatusLineSpacing(unittest.TestCase):
    """2: template-detail stars -> status -> numbers follow .r2-hero-meta{margin-top:14px}, .r2a-status{margin:18px 20px 0}
    and margin-top:26px; the 44 pt hit areas of the rating and the status link do not add to the line height."""

    def test_status_link_does_not_grow_the_row(self):
        line = between(read(L17 + "TemplatesFidKit.swift"), "struct L17TplStatusLine: View {", "\n}\n")
        self.assertNotIn("minHeight", line)
        self.assertIn(".padding(.vertical, L17TplHit.outset)\n                        .contentShape(Rectangle())\n                        .padding(.vertical, -L17TplHit.outset)", line)
        self.assertIn(".padding(.top, 18)", line)

    def test_rating_meta_keeps_its_line_height(self):
        meta = between(read(L17 + "Templates.swift"), "private var heroMeta: some View {", "private var stats:")
        self.assertNotIn("minHeight", meta)
        self.assertIn(".padding(.vertical, -L17TplHit.outset)", meta)
        self.assertIn(".padding(.top, 14)", meta)

    def test_numbers_sit_26_under_the_status(self):
        page = between(read(L17 + "Templates.swift"), "private var content: some View {", "private var publisher:")
        self.assertLess(page.index("statusLine"), page.index("L17TplStats(items: stats)\n                    .padding(.top, 26)"))


class MissingCoverIsDarkCard(unittest.TestCase):
    """3: a cover that is missing, still loads or failed is CheinPaper.card with the symbol in ink2, never a light fill."""

    LIGHT = ("CheinColor.secondaryFill", "CheinColor.tertiaryFill", "CheinColor.primaryFill", "CheinColor.textSecondary")

    def check(self, body):
        self.assertIn("CheinPaper.card", body)
        self.assertIn("color: CheinPaper.ink2", body)
        for light in self.LIGHT:
            self.assertNotIn(light, body)

    def test_topic_art(self):
        art = between(read(L17 + "TopicsFidKit.swift"), "struct L17TdArt: View {", "struct L17TdStepper: View {")
        self.check(art)
        # Loading draws the same card and symbol as failed: the placeholder does not branch on the state.
        self.assertIn("CheinRemotePicture(url: url) { _ in", art)

    def test_mark(self):
        self.check(between(read(L17 + "Chrome.swift"), "struct L17Mark: View {", "\n}\n"))


class TicketStatesUseTheModuleStateView(unittest.TestCase):
    """4: topic-tickets empty and error (sample and live share ticketContent) use L17EmptyState / L17ErrorState."""

    def content(self):
        return between(read(L17 + "Topics.swift"), "@ViewBuilder private var ticketContent: some View {", "private var lead: some View {")

    def test_error_is_the_state_view(self):
        error = between(self.content(), 'case "error":', 'case "empty":')
        self.assertIn('L17ErrorState(title: L17Copy("主题票加载失败", "Couldn’t load tickets"))', error)
        self.assertNotIn("stateBox", error)
        self.assertNotIn("L17Text(", error)

    def test_empty_is_the_state_view(self):
        empty = between(self.content(), 'case "empty":', "default:")
        self.assertIn('L17EmptyState(symbol: "ticket", title: L17Copy("这座城市还没有主题", "This city has no themes yet"), actionTitle: L17Copy("换个城市", "Change city"))', empty)
        self.assertIn('session.go(CheinLink.to("city-picker"))', empty)
        self.assertNotIn("stateBox", empty)


class InfoDetailPointsFollowAt36(unittest.TestCase):
    """5: info-detail list points: 28 pt lines (17/1.65) with li{margin:0 0 8px}; a two-line point keeps its leading."""

    def test_point_pitch(self):
        bullets = between(read(L17 + "Info.swift"), "case .bullets(let items):", "case .link(let copy, let page):")
        self.assertIn("VStack(alignment: .leading, spacing: L17Metric.tight)", bullets)
        self.assertIn(".lineSpacing(L17Metric.tight)", bullets)
        row = bullets.index("HStack(alignment: .firstTextBaseline")
        half = bullets.index(".padding(.vertical, L17Metric.tight / 2)")
        self.assertLess(row, half)
        self.assertNotIn("frame(height", bullets)


# (name, file, struct start, end marker)
SWITCHABLE = (
    ("L17Commit", "Chrome.swift", "struct L17Commit: View {", "struct L17TextLink: View {"),
    ("L17TdBusyPill", "TopicsFidKit.swift", "struct L17TdBusyPill: View {", "/// proto `.topic-template-tpd-spoil`"),
    ("L17ProjCommit", "ProjectsFidKit.swift", "struct L17ProjCommit: View {", "private func warn()"),
    ("L17EarnPill", "EarningsFidKit.swift", "struct L17EarnPill: View {", "private func tap()"),
)


class SwitchedOffButtonFadesOnce(unittest.TestCase):
    """Sweep: a switched-off main button keeps its fill and word and fades once, at the kit's CheinButton.disabledOpacity."""

    def test_one_composited_fade(self):
        chrome = read(L17 + "Chrome.swift")
        helper = between(chrome, "func l17SwitchedOff(_ off: Bool) -> some View {", "}")
        self.assertIn("self.compositingGroup().opacity(off ? CheinButton.disabledOpacity : 1)", helper)

    def test_each_switchable_button(self):
        for name, rel, start, end in SWITCHABLE:
            with self.subTest(button=name):
                body = between(read(L17 + rel), start, end)
                self.assertEqual(body.count(".l17SwitchedOff("), 1)
                # No colour of its own for the off state, and no second fade of the parts.
                self.assertNotIn("isComplete ? CheinColor", body)
                self.assertNotIn("if !isComplete { return", body)
                self.assertNotIn(".opacity(0.5)", body)


class SessionSheetEmptyUsesTheStateView(unittest.TestCase):
    """Sweep: the session sheet without sessions uses L17EmptyState, not a line of small grey text."""

    def test_live_sample_body(self):
        body = between(read(L17 + "Topics.swift"), "private var sampleBody: some View {", 'label(L17Copy("日期", "Date"))')
        self.assertIn('symbol: "calendar",\n                            title: L17Copy("暂无可选场次"', body)
        self.assertNotIn("style: .footnote", body)


class RedOnlyForErrors(unittest.TestCase):
    """ui-3 1: red is for errors only. 已售罄 is textTertiary, closed hours (当前未开放) textSecondary."""

    def test_no_red_on_a_state(self):
        topics = read(L17 + "Topics.swift")
        for line in topics.splitlines():
            if "已售罄" in line or "当前未开放" in line:
                with self.subTest(line=line.strip()[:80]):
                    self.assertNotIn("destructive", line)
        hours = between(topics, 'L17Copy("可玩时段", "Hours you can play")', "}")
        self.assertNotIn("CheinColor.destructive", hours)
        self.assertEqual(len(re.findall(r'L17Copy\("已售罄", "Sold out"\)[^\n]*color: CheinColor\.textTertiary', topics)), 2)


class EdgeSwipeHeldUnderAnOverlay(unittest.TestCase):
    """ui-3 2: with an overlay open (stage sheet, presented layer, dialog) the system edge swipe does not pop the page.
    L17Host gates it once per page; no other probe in L17 overwrites that rule."""

    def test_host_gates_the_system_swipe(self):
        host = between(read(L17 + "Chrome.swift"), "struct L17Host<Content: View>: View {", "private func edgeSwipe(")
        overlay = between(host, "private var hasOverlay: Bool {", "}")
        for part in ("!session.stage.stack.isEmpty", "session.presented != nil", "!layers.isEmpty", "session.dialog != nil"):
            self.assertIn(part, overlay)
        self.assertEqual(host.count(".cheinSystemSwipeBack("), 1)
        self.assertIn(".cheinSystemSwipeBack(hasOverlay ? false : nil)", host)

    def test_no_second_probe_in_l17(self):
        for name in sorted(os.listdir(os.path.join(ROOT, L17))):
            if not name.endswith(".swift"):
                continue
            count = read(L17 + name).count(".cheinSystemSwipeBack(")
            with self.subTest(file=name):
                self.assertEqual(count, 1 if name == "Chrome.swift" else 0)


class ScriptedAnswersHavePictures(unittest.TestCase):
    """ui-3 3: the scripted (@live, DEBUG) answers show bundled covers; Release has no such map; one state keeps
    the cover-missing look (template-detail@live-no-cover)."""

    def test_map_is_debug_only_and_off_in_no_cover(self):
        sample = read(L17 + "L17LiveSample.swift")
        self.assertTrue(sample.startswith("#if DEBUG"))
        self.assertTrue(sample.rstrip().endswith("#endif"))
        fn = between(sample, "static func liveSampleCover(_ title: String) -> String? {", "}")
        self.assertIn("scenario != .noCover", fn)
        self.assertIn('case noCover = "live-no-cover"', sample)
        self.assertIn('"template-detail": ["live", "live-mine", "live-no-cover"]', sample)
        self.assertIn("template-detail@live-no-cover", read(L17 + "host-states.txt").split())
        # Every scripted title has a cover.
        for title in ("细节观察", "拍照时刻", "暗号接头", "门牌上的年份", "秘密问答", "街头拼图", "分支剧情",
                      "老建筑年份线索", "街头寻味猎人", "末日广播：最后一座电台"):
            with self.subTest(title=title):
                self.assertIn('"%s":' % title, between(sample, "liveSampleCovers: [String: String] = [", "]\n"))

    def test_readers_use_it_only_in_debug(self):
        pictures = read(L17 + "Pictures.swift")
        for start in ("extension L17Game {", "extension L17Theme {", "static func liveRowCover(_ title: String)"):
            with self.subTest(reader=start):
                body = between(pictures, start, "\n}\n")
                i = body.index("liveSampleCover(")
                self.assertLess(body.rindex("#if DEBUG", 0, i), i)
                self.assertGreater(body.index("#endif", i), i)
        self.assertIn("cover: L17Pic.liveRowCover(live.title)", read(L17 + "MyTemplates.swift"))
        self.assertIn("cover: L17Pic.liveRowCover(project.title)", read(L17 + "U3MyProjectsTemplatesModel.swift"))


if __name__ == "__main__":
    unittest.main()
