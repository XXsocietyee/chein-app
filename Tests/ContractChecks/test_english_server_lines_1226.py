"""English pages show their own line where the server's (or Core's) sentence is Chinese: 注销账号 and 设置."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


def read(path):
    return path.read_text(encoding="utf-8")


class EnglishServerLines(unittest.TestCase):
    def test_no_message_goes_to_both_languages(self):
        for name, lines in (("DeregisterScreen.swift", 4), ("SettingsScreen.swift", 4)):
            with self.subTest(name):
                text = read(L15 / name)
                self.assertNotIn("C(message, message)", text)
                self.assertNotRegex(text, r"(formNote|liveError) = message\b")
                own = re.findall(r'L15ALive\.serverCopy\(message, or: C\("[^"]+", "([^"]+)"\)\)', text)
                self.assertEqual(len(own), lines)
                for line in own:
                    self.assertNotRegex(line, "[\u3400-\u9fff]")

    def test_a_post_action_never_gets_a_message_from_app(self):
        """Square.swift shows `.failed(message)` in both languages; App sends an empty one, so its own line shows."""
        live = read(ROOT / "App/CheinDataL02DiscoverSocialLive.swift")
        for start in ("func squareLike(", "func squareComment(", "private func social("):
            body = live[live.index(start):]
            body = body[:body.index("\n    }\n")]
            self.assertEqual(re.findall(r'\.failed\(message: (?!""\))', body), [])


if __name__ == "__main__":
    unittest.main()
