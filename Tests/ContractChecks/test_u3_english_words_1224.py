import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MODULES = ('L02Discover', 'L06Messages', 'L07Discord', 'L11Checkout', 'L12Passes', 'L13Orders', 'L14Wallet', 'L17Topics')
CJK = re.compile('[\u4e00-\u9fff]')
TEXT = r'"((?:[^"\\\\]|\\\\.)*)"'
PAIR = re.compile(r'\((?:zh:\s*)?' + TEXT + r',\s*(?:en:\s*)?' + TEXT)

# One English word per term (word list of #1101), American spelling.
NEVER = re.compile(
    r'\b(?:[Ll]og in|[Ss]trongholds?|[Mm]edals?|City ?Mist|CityFog|[Gg]ameplay|[Tt]ickets wallet|[Oo]rganisers?|[Ll]icences?'
    r'|[Cc]ancell(?:ed|ing)|[Cc]olour|[Nn]eighbourhoods?|[Cc]ached|Battle report)\b')
# Chinese term -> English that must not stand for it.
WRONG = (
    ('主理人', re.compile(r'\b[Oo]rganizers?\b')),
    ('主办方', re.compile(r'\b[Hh]osts?\b')),
    ('主题', re.compile(r'\b[Tt]opics?\b')),
    ('据点', re.compile(r'\b(?:[Hh]ub|[Bb]ases?)\b')),
    ('战报', re.compile(r'\b[Rr]eports?\b')),
    ('印章', re.compile(r'\b[Ss]eals?\b')),
)
# The project pages of L17Topics are another lane.
OTHER_LANE = re.compile(r'^(?:Projects.*|U3MyProjects.*|L17ProjectsLiveSample|L17TopicsData)\.swift$')
# The topic of a chat channel (Discord), not a theme of ours.
KEPT = {('主题', 'Topic')}


def pairs():
    for module in MODULES:
        for path in sorted((ROOT / 'CheinUI/Sources' / module).rglob('*.swift')):
            if OTHER_LANE.match(path.name):
                continue
            for line, text in enumerate(path.read_text(encoding='utf-8').split('\n'), 1):
                if text.lstrip().startswith('//'):
                    continue
                for zh, en in PAIR.findall(text):
                    if CJK.search(zh) and not CJK.search(en):
                        yield f'{path.name}:{line}', zh, en


class EnglishWordsTests(unittest.TestCase):
    def test_one_english_word_per_term(self):
        found = list(pairs())
        self.assertGreater(len(found), 3000)
        bad = [f'{where} {en}' for where, zh, en in found if NEVER.search(en)]
        bad += [f'{where} {zh} = {en}' for where, zh, en in found for term, word in WRONG
                if term in zh and word.search(en) and (zh, en) not in KEPT]
        self.assertEqual(bad, [])


if __name__ == '__main__':
    unittest.main()
