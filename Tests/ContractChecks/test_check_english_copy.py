"""English copy written in Swift: the repo is clean, and check_english_copy.py catches bad examples."""
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "check_english_copy.py")

HELPERS = '''
func pick(_ zh: String, _ en: String) -> String { en }
struct Item { init(_ zh: String, _ en: String, destructive: Bool = false) {} }
'''


def run(*args):
    out = subprocess.run([sys.executable, SCRIPT, *args], capture_output=True, text=True)
    return out.returncode, out.stdout + out.stderr


def run_source(body, name="Sample.swift"):
    with tempfile.TemporaryDirectory() as folder:
        with open(os.path.join(folder, name), "w", encoding="utf-8") as handle:
            handle.write(HELPERS + body)
        return run(folder)


class EnglishCopyTests(unittest.TestCase):
    def test_the_repo_has_no_chinese_or_empty_english_text(self):
        code, out = run()
        self.assertEqual(code, 0, out)

    def test_bad_examples_are_caught(self):
        bad = {
            "chinese (pair)": [
                'CheinCopy(zh: "已分享到朋友圈", en: "已 Share to Moments")',
                'CheinCopy(\n  zh: "已同意", // done\n  en: "已同意"\n)',
                'CheinCopy(zh: on ? "跟随" : "回到", en: on ? "跟随" : "Recenter")',
                'CheinCopy(zh: "共 \\(n) 人", en: "Total \\(n == 1 ? "一人" : "many")")',
                'CheinCopy(zh: """\n傍晚\n""", en: """\nEvening 六点半\n""")',
            ],
            "empty (pair)": ['CheinCopy(zh: "年", en: "")'],
            "chinese (call)": ['pick("导航", "导航")', 'Item("举报", "举报", destructive: true)', 'Txt("站点", en: "站点")'],
            "empty (call)": ['pick("人", "")'],
            "chinese (branch)": ['let a = lang == .en ? "周五" : "周五"'],
            "empty (branch)": ['let a = lang == .en ? "" : "枚"'],
            "chinese (table)": ['static let hits: [String: String] = [\n  "点唱机树": "Jukebox tree",\n  "幸运星": "Lucky 星",\n]'],
            "empty (table)": ['static let hits: [String: String] = ["名": ""]'],
        }
        for expected, sources in bad.items():
            for source in sources:
                with self.subTest(source=source):
                    code, out = run_source(source)
                    self.assertEqual(code, 1, out)
                    self.assertIn(expected, out)
                    self.assertIn("problems: 1 ", out)

    def test_good_examples_pass(self):
        good = '''
        let a = CheinCopy(zh: "已同意", en: "Agreed")
        let none = CheinCopy(zh: "", en: "")
        let b = CheinCopy(zh: "搜索\\(name.zh)", en: "Search \\(name.zh == "城市探索" ? "City exploration" : name.en)")
        // CheinCopy(zh: "旧", en: "旧")
        /* pick("旧", "旧") */
        let link = "https://example.com" // 中文
        let c = pick("导航", "Directions")
        let d = row("主题", "城市定向 · 约 90 分钟")
        let e = lang == .en ? "d" : "天"
        static let raw: [String: String] = ["说": #"Say "hi""#, "完": "The end"]
        static let slugs: [String: String] = ["key": "值"]
        '''
        code, out = run_source(good)
        self.assertEqual(code, 0, out)

    def test_an_allowed_text_is_allowed_only_in_its_own_file(self):
        source = 'static let mark = CheinCopy(zh: "城", en: "城")'
        self.assertEqual(run_source(source, "Copy.swift")[0], 0)
        self.assertEqual(run_source(source, "Other.swift")[0], 1)


if __name__ == "__main__":
    unittest.main()
