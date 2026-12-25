"""QA-511: post cards on a profile show a date in words, never the server's raw time (2026-11-14T20:31)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class ProfilePostTime(unittest.TestCase):
    def test_both_profiles_use_the_shared_line(self):
        live = read("App/CheinDataL15AccountProfileLive.swift")
        self.assertNotIn("createTime.prefix", live)
        self.assertEqual(live.count("whereWhen: L15APost.line(place: place, created: post.createTime)"), 2)

    def test_the_line_uses_the_post_date_rule(self):
        data = read("CheinUI/Sources/L15Account/L15AccountProfileData.swift")
        self.assertIn("CheinPostTime.label(created)", data)

    def test_the_cards_keep_both_languages(self):
        self.assertNotIn("C(post.whereWhen, post.whereWhen)", read("CheinUI/Sources/L15Account/UserProfileScreen.swift"))

    def test_an_invitee_has_no_raw_time(self):
        self.assertIn('prefix(16)).replacingOccurrences(of: "T", with: " ")', read("CheinUI/Sources/L16Growth/L16LiveMap.swift"))


if __name__ == "__main__":
    unittest.main()
