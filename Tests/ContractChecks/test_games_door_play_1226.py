"""QA-553: a door code that starts a play opens the native play page, from a link and from the scan page."""
from pathlib import Path
import unittest

APP = Path(__file__).resolve().parents[2] / "App"


class DoorPlayTests(unittest.TestCase):
    def read(self, name):
        return (APP / name).read_text(encoding="utf-8")

    def test_the_landing_opens_the_native_page_after_the_check_in(self):
        landing = self.read("NativeEntryLandingView.swift")
        resolved = landing.index("await model.resolve()")
        opened = landing.index("NativeSessionLinkPage.request(door: model.destination)")
        self.assertLess(resolved, opened)
        self.assertLess(opened, landing.index("destination = model.destination; failure"))

    def test_the_door_table_names_the_native_pages(self):
        table = self.read("NativeSessionLinkIntake.swift").split("static func request(door", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn('"play-session", params: ["activityId"', table)
        self.assertIn('"play-session", params: ["topicId"', table)
        self.assertIn('"topic-detail", params: ["id"', table)

    def test_both_ways_in_hand_the_page_over(self):
        self.assertIn("openPage: { request in", self.read("NativeSessionLinkIntake.swift"))
        scan = self.read("CheinDataL02DiscoverSocialLive.swift").split("struct L02DiscoverSocialLanding", 1)[1]
        self.assertIn("QuestAppIntentInbox.shared.post(request)", scan)


if __name__ == "__main__":
    unittest.main()
