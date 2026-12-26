"""12-26, wave 6: passport and journey pages in English, at the largest text and against the mini-program.
Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L04 = 'CheinUI/Sources/L04Passport/'
L05 = 'CheinUI/Sources/L05Journey/'


def code(path):
    text = re.sub(r'/\*.*?\*/', '', (ROOT / path).read_text(encoding='utf-8'), flags=re.S)
    return '\n'.join(line if '://' in line else line.split('//', 1)[0] for line in text.splitlines())


def body(text, head):
    """From `head` to the end of that member (four spaces and a brace)."""
    return text.split(head, 1)[1].split('\n    }\n', 1)[0]


class EnglishTests(unittest.TestCase):
    def test_export_has_one_name_and_its_button_is_an_action(self):
        copy = code(L04 + 'L04Copy.swift')
        self.assertIn('c("导出探索记录", "Export exploration log")', copy)
        self.assertIn('c("准备导出", "Prepare export")', copy)
        self.assertNotIn('exploration records', copy)


if __name__ == '__main__':
    unittest.main()
