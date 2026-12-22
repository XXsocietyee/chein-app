"""English text in CheinUI is English: no Chinese characters, no blank next to a Chinese text (check_english_copy.py)."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_english_copy as gate


def kinds(source):
    return [(line, kind) for line, kind, _, _ in gate.problems(source)]


class EnglishCopyTests(unittest.TestCase):
    def test_the_app_has_no_untranslated_english(self):
        left, _ = gate.check(gate.ROOT, gate.DEFAULT_PATHS)
        self.assertEqual(left, [])

    def test_every_allowed_text_says_why(self):
        self.assertTrue(all(reason.strip() for reason in gate.ALLOW.values()))

    def test_bad_labels_are_caught(self):
        self.assertEqual(kinds('let a = CheinCopy(zh: "已分享", en: "已 Share")'), [(1, "chinese")])
        self.assertEqual(kinds('let a = CheinCopy(zh: "人", en: "")'), [(1, "empty")])
        self.assertEqual(kinds('let a = CheinCopy(\n  zh: "第 \\(n) 站",\n  en: "第 \\(n) stop"\n)'), [(3, "chinese")])
        self.assertEqual(kinds('CheinCopy(zh: on ? "跟随" : "回到", en: on ? "跟随" : "Recenter")'), [(1, "chinese")])
        self.assertEqual(kinds('CheinCopy(zh: """\n故事\n""", en: """\n故事\n""")'), [(3, "chinese")])

    def test_bad_helper_calls_are_caught(self):
        helper = 'func t(_ zh: String, _ en: String) -> String { "" }\n'
        self.assertEqual(kinds(helper + 't("到达", "到达")'), [(2, "chinese")])
        self.assertEqual(kinds(helper + 't("到达", "")'), [(2, "empty")])

    def test_bad_dictionary_entries_are_caught(self):
        table = 'static let extra: [String: String] = [\n  "到达": "Arrived",\n  "冰雪": "冰雪 Themes",\n  "名": "",\n]'
        self.assertEqual(kinds(table), [(3, "chinese"), (4, "empty")])

    def test_good_copy_code_and_comments_pass(self):
        for source in (
            'CheinCopy(zh: "到达", en: "Arrived")',
            'CheinCopy(zh: "\\(n) 站", en: n == 1 ? "1 stop" : "\\(n) stops")',
            '// CheinCopy(zh: "到达", en: "到达")',
            'CheinCopy(zh: "主题", en: kind == "主题" ? "Theme" : "Event")',
            'switch role { case "群主", "管理员": return ["领队"] }',
            'let label = on ? "跟随" : "回到"',
        ):
            self.assertEqual(kinds(source), [], source)


if __name__ == "__main__":
    unittest.main()
