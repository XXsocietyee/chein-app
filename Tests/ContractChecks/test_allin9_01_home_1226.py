"""allin9-01 (12-26): English, large text and mini-program parity of 首页, 帖文, 登录 and the 漫游 root, held at the source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


def live():
    return (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")


def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


class Home(unittest.TestCase):
    def test_no_card_shows_the_servers_time_text(self):
        home = frame("L01HomeA1.swift")
        self.assertNotIn("CheinPaperDot(card.time", home)
        self.assertNotIn("parts.append(card.time)", home)
        self.assertNotIn('"Always open").text(lang) : card.time', home)
        self.assertNotIn("Locale.current", live())

    def test_an_upcoming_event_says_how_long_until_it_starts(self):
        self.assertIn("L01FrameLive.homeCard($0, upcoming: section == .upcoming)", live())
        self.assertIn("if let opensAt = card.opensAt { return opens(opensAt).text(lang) }", frame("L01HomeA1.swift"))


class Roam(unittest.TestCase):
    def test_a_nearby_event_names_its_time_beside_the_place(self):
        roam = frame("L01Roam.swift")
        self.assertIn("when: L01Live.startCopy(item.startDate),", roam)
        self.assertNotIn("if !activity.place.zh.isEmpty { return activity.place }", roam)

    def test_themes_stand_in_the_band_when_no_event_is_near(self):
        self.assertIn("if nearby?.isEmpty == true { activities = await publicThemes(session) }", live())
        roam = frame("L01Roam.swift")
        self.assertIn('session.open(activity.page, params: ["id": activity.id])', roam)
        self.assertNotIn('"activity-detail"', roam)


if __name__ == "__main__":
    unittest.main()
