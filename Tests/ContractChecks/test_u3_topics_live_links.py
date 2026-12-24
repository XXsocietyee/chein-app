"""ui-3 topic pages (12-23): live links of L17Topics end on a real page or are not there.

- play-session reads a real play only with `topicId` / `activityId`: every topic push takes its params from
  `L17PlayLink`, and template chapter cards leave 开始这一章 out in live.
- poi-detail works live only with a city node `poiId`: topic stops open it only through `L17TdStopLink`, which is
  plain in live.
- roam-map shows the city map, not the topic's route: 查看路线地图 and the route map card are previews only.
- Error titles use 加载失败 (#943).
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L17 = ROOT / "CheinUI" / "Sources" / "L17Topics"
MINE = ["Topics.swift", "Templates.swift", "TemplatesFidPreview.swift", "TemplatesFidFlip.swift", "TopicsFidKit.swift",
        "MyTemplates.swift", "Info.swift"]


def read(name):
    return (L17 / name).read_text(encoding="utf-8")


class TopicsLiveLinks(unittest.TestCase):
    def test_topic_play_pushes_carry_params(self):
        text = read("Topics.swift")
        bare = re.findall(r'session\.go\(CheinLink\.to\("play-session"\)\)', text)
        self.assertEqual(bare, [], "play-session without topicId shows 链接已失效 in a real play")
        self.assertGreaterEqual(text.count("L17PlayLink.params(topicLaneID:"), 3)

    def test_template_chapter_cards_have_no_live_play(self):
        for name in ["Templates.swift", "TemplatesFidPreview.swift"]:
            text = read(name)
            self.assertIn("onStart: chapterPlay", text, name)
            self.assertIn("if L17PlayLink.params(topicLaneID: nil) == nil { return nil }", text, name)
        self.assertIn("let onStart: (() -> Void)?", read("TemplatesFidFlip.swift"))

    def test_play_link_rule(self):
        data = read("L17TopicsData.swift")
        self.assertIn('return ["topicId": "\\(id)"]', data)
        self.assertIn("guard live else { return [:] }", data)

    def test_stops_open_poi_detail_only_outside_live(self):
        text = read("Topics.swift")
        pushes = [m.start() for m in re.finditer(r'CheinLink\.to\("poi-detail"\)', text)]
        self.assertTrue(pushes)
        for at in pushes:
            line = text[text.rfind("\n", 0, at) + 1:text.find("\n", at)]
            self.assertIn("L17TdStopLink(opens: !liveMode", line)

    def test_route_map_is_preview_only(self):
        text = read("Topics.swift")
        self.assertIn('if !liveMode { items.append(L17MenuItem(id: "tdt-map"', text)
        at = text.index('session.go(CheinLink.to("roam-map"), params:')
        self.assertIn("if !liveMode {", text[at - 400:at])

    def test_no_closed_self_play_message(self):
        self.assertNotIn("自助开玩暂未开放", read("Topics.swift"))
        self.assertNotIn("场次暂未开放", read("Topics.swift"))

    def test_phone_link_support_has_a_way_on(self):
        text = read("Topics.swift")
        at = text.index("isPresented: $asksSupport")
        block = text[at:at + 900]
        self.assertIn("CheinPhoneLinkText.feedback", block)
        self.assertIn('session.go(CheinLink.to("complaint"))', block)

    def test_error_titles_use_the_app_wording(self):
        for name in MINE:
            text = read(name)
            for old in ["没能加载", "网络开小差了", "没有加载出来"]:
                self.assertNotIn(old, text, f"{name}: {old}")


if __name__ == "__main__":
    unittest.main()
