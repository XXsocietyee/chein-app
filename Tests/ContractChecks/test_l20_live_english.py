"""L20Play pages a live player sees (poi-challenge, play-circle, studio2-test) never fall back to Chinese for an
English player. Every Chinese text in their sources outside `#if DEBUG` either carries its own English
(`CheinCopy(zh:en:)`, `Txt(_, en:)`, `L20Copy.both`) or is a key of the lane's English tables (`L20EN.table`: the
prototype table `I18N.swift` and the lane's `*English.swift` entries). Source contract only; it does not compile Swift."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
LANE = ROOT / 'CheinUI' / 'Sources' / 'L20Play'
LIVE = ['Poi.swift', 'L20PoiLive.swift', 'Fid5Circle.swift', 'Studio2TestPage.swift', 'Studio2TestGate.swift']
HAN = re.compile(r'[\u4e00-\u9fff]')
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
ENTRY = re.compile(r'^\s*"((?:[^"\\]|\\.)*)"\s*:\s*"(?:[^"\\]|\\.)*"\s*,?\s*$', re.M)


def english_keys():
    keys = set()
    for path in LANE.glob('*.swift'):
        keys.update(ENTRY.findall(path.read_text()))
    return keys


def release_code(text):
    text = re.sub(r'(?ms)^\s*#if DEBUG\b.*?^\s*#endif', '', text)
    return '\n'.join(line for line in text.splitlines() if not line.lstrip().startswith('//'))


def untranslated(name, keys):
    missing = []
    for number, line in enumerate(release_code((LANE / name).read_text()).splitlines(), 1):
        for match in LITERAL.finditer(line):
            text = match.group(1)
            if not HAN.search(text) or '\\(' in text or text in keys:
                continue
            before, after = line[:match.start()], line[match.end():]
            if re.search(r'zh:\s*$', before) or re.match(r'\s*,\s*(en:\s*)?"', after) or re.search(r'hasPrefix\($', before):
                continue
            missing.append(f'{name}: {text}')
    return missing


class L20LiveEnglish(unittest.TestCase):
    def test_live_pages_have_english(self):
        keys = english_keys()
        missing = [entry for name in LIVE for entry in untranslated(name, keys)]
        self.assertEqual(missing, [], 'add the English to the lane table or next to the text')

    def test_place_challenge_texts_keep_the_prototype_english(self):
        # Removed from L20PoiLive.swift's own table in #939; the prototype table carries them.
        table = (LANE / 'I18N.swift').read_text()
        self.assertIn('"官方地点挑战": "Official spot challenge"', table)
        self.assertIn('"拍下你到达这里的样子": "Capture how you look arriving here"', table)

    def test_the_scan_sees_a_missing_text(self):
        keys = english_keys()
        self.assertIn('官方地点挑战', keys)
        self.assertNotIn('这句没有英文', keys)


if __name__ == '__main__':
    unittest.main()
