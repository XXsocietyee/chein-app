"""English gaps (QA 12-26, agent H): what an English player or host can still meet in Chinese, or broken.

Settled elsewhere, not repeated here:
  tools/check_en_strings.py                  Resources/*.xcstrings: English missing or with Chinese (blocking)
  tools/localization_usage_audit.py          App/ keys without a catalog entry (English-shaped keys only)
  test_view_literal_localization.py          plain Chinese literals in App/ SwiftUI calls
  check_english_copy.py                      Swift pairs (zh:/en:, helpers, `== .en ?`, tables): Han in the English
  TRANSLATION.md                             ¥ and km in both languages, seal glyphs ("城", "签") are pictures

What this file adds:
  1. catalog placeholders  every English string (plural/device variations and %#@sub@ substitutions resolved by
                           argNum and formatSpecifier) uses the same arguments, with the same kind (object / integer /
                           float), as the zh-Hans string. A different kind is a crash or garbage; a dropped one loses a
                           number. Also covers LiveActivityWidget/Localizable.xcstrings, which check_en_strings skips.
  2. Chinese implicit keys Text("… \\(n) 米"), Button("删除"), .accessibilityLabel("…") with a Chinese key in
                           CheinUI/Sources (a Swift package: SwiftUI looks the key up in the app's Localizable table) and
                           App/, plain or interpolated. The key must exist in Resources/Localizable.xcstrings in its
                           %lld/%@ form with an English value. No other check reads Chinese or interpolated keys.
  3. pair punctuation      the English side of a Swift pair must not carry full-width punctuation (，。：；、「」？！（）);
                           check_english_copy only looks for Han characters.
  4. new bare Chinese      a ratchet on Chinese literals in CheinUI/Sources (the live player/host UI) that are not one of
                           the bilingual forms above (not a zh:/en: pair, a `lang == .en ?` branch, a table key, a
                           compared value, a catalog key, a seal glyph, preview or DEBUG code). A pair counts also when
                           its English is chosen by a condition (`"\\(n) 张", n == 1 ? "1 photo" : …`), stands in the first
                           branch of an `if lang == .en { … } else { … }`, or in the `en…` twin of a `let zh…`. Counts per file may only
                           go down (english-gaps-1226-baseline.json); a new file must have none.

ALLOWED: right as it is, with the reason. KNOWN_OPEN: real gaps reported in docs/qa/qa-1226-english-gaps.md; delete the
entry when it is fixed (the test fails on a stale entry so the lists stay true). Standard library only; reads files,
compiles nothing, calls no server.

    python3 -B -m unittest Tests.ContractChecks.test_english_gaps_1226     (from the repository root)
    python3 -B Tests/ContractChecks/test_english_gaps_1226.py --update-baseline   (only after counts went down)
"""
import glob
import json
import os
import re
import sys
import unittest
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import check_english_copy as swift  # noqa: E402  (the Swift literal reader shared with the English copy check)

HAN = re.compile(r'[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]')
FULLWIDTH_PUNCT = re.compile(r'[\u3001\u3002\u300c-\u300f\u3010\u3011\uff01\uff08\uff09\uff0c\uff1a\uff1b\uff1f]')
NOT_SHIPPED = re.compile(r'Fixture|Harness|Preview|Sample|Stub|Demo|Mock|Gallery|DesignFixtures')
CATALOGS = sorted(glob.glob(os.path.join(ROOT, 'Resources', '*.xcstrings'))) + [
    os.path.join(ROOT, 'LiveActivityWidget', 'Localizable.xcstrings')]
BASELINE = os.path.join(HERE, 'english-gaps-1226-baseline.json')

# ---------------------------------------------------------------------------------------------------------------
# 1. Catalog placeholders

# (catalog file name, key): reason
PLACEHOLDER_ALLOWED = {}
PLACEHOLDER_KNOWN_OPEN = {}

SPEC = re.compile(r'%#@(\w+)@|%(?:(\d+)\$)?[-+0#]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|z|t|j)?([@dDiuUxXoOfeEgGcCsSpaA])')


def kind(conversion):
    if conversion == '@':
        return 'object'
    if conversion in 'feEgGaA':
        return 'float'
    if conversion in 'sScC':
        return 'cstring'
    return 'integer'


def arguments(text, substitutions):
    """{position: kind} of one string; %#@name@ takes its argNum and formatSpecifier from `substitutions`."""
    found, position = {}, 0
    for match in SPEC.finditer(text.replace('%%', '')):
        if match.group(1):
            sub = substitutions.get(match.group(1), {})
            position += 1
            number = int(sub.get('argNum', position))
            found[number] = kind((sub.get('formatSpecifier') or '@')[-1])
            continue
        position += 1
        number = int(match.group(2)) if match.group(2) else position
        found[number] = kind(match.group(3))
    return found


def leaves(localization):
    """Every string of one language: the unit, each variation, each substitution's variations."""
    if 'stringUnit' in localization:
        yield localization['stringUnit'].get('value', '')
    for cases in localization.get('variations', {}).values():
        for case in cases.values():
            yield from leaves(case)


def string_arguments(localization):
    """The union of arguments over a language's strings. Plural forms may leave the count out ("one" = "a stop")."""
    substitutions = localization.get('substitutions', {})
    union = {}
    for text in leaves(localization):
        union.update(arguments(text, substitutions))
    for sub in substitutions.values():
        for text in leaves(sub):
            for number, what in arguments(text.replace('%arg', ''), {}).items():
                union.setdefault(number, what)
    return union


def placeholder_problems():
    problems = []
    for path in CATALOGS:
        name = os.path.basename(path) if 'LiveActivityWidget' not in path else 'LiveActivityWidget/Localizable.xcstrings'
        with open(path, encoding='utf-8') as handle:
            strings = json.load(handle)['strings']
        for key, entry in strings.items():
            if entry.get('shouldTranslate') is False:
                continue
            loc = entry.get('localizations', {})
            if 'en' not in loc or 'zh-Hans' not in loc:
                continue
            zh, en = string_arguments(loc['zh-Hans']), string_arguments(loc['en'])
            if zh != en:
                problems.append((name, key, f'zh-Hans {sorted(zh.items())} vs en {sorted(en.items())}'))
    return problems


def widget_english_problems():
    """LiveActivityWidget is not read by tools/check_en_strings.py: English missing, Chinese, or full-width punctuation."""
    path = os.path.join(ROOT, 'LiveActivityWidget', 'Localizable.xcstrings')
    with open(path, encoding='utf-8') as handle:
        strings = json.load(handle)['strings']
    problems = []
    for key, entry in strings.items():
        if entry.get('shouldTranslate') is False:
            continue
        loc = entry.get('localizations', {})
        english = list(leaves(loc.get('en', {})))
        if not english or not any(text.strip() for text in english):
            problems.append((key, 'no English'))
        elif any(HAN.search(text) or FULLWIDTH_PUNCT.search(text) for text in english):
            problems.append((key, 'Chinese in English'))
    return problems


# ---------------------------------------------------------------------------------------------------------------
# Swift sources

def blank(text):
    return re.sub(r'[^\n]', ' ', text)


def without_previews(src):
    """`#Preview { … }` blocks and `#if DEBUG … #endif` blanked out, lines kept."""
    src = re.sub(r'(?ms)^\s*#if DEBUG\b.*?^\s*#endif', lambda m: blank(m.group()), src)
    out, i = [], 0
    for match in re.finditer(r'(?m)^#Preview\b', src):
        if match.start() < i:
            continue
        brace = src.find('{', match.end())
        if brace < 0:
            break
        depth, j = 0, brace
        while j < len(src):
            if src[j] == '{':
                depth += 1
            elif src[j] == '}':
                depth -= 1
                if depth == 0:
                    break
            j += 1
        out.append(src[i:match.start()])
        out.append(blank(src[match.start():j + 1]))
        i = j + 1
    out.append(src[i:])
    return ''.join(out)


def swift_sources(roots):
    for root in roots:
        for folder, _, names in os.walk(os.path.join(ROOT, root)):
            for name in sorted(names):
                path = os.path.join(folder, name)
                rel = os.path.relpath(path, ROOT)
                if not name.endswith('.swift') or NOT_SHIPPED.search(rel):
                    continue
                with open(path, encoding='utf-8') as handle:
                    src = handle.read()
                if HAN.search(src):
                    yield rel, swift.blank_comments(without_previews(src))


def line_of(src, index):
    return src.count('\n', 0, index) + 1


# ---------------------------------------------------------------------------------------------------------------
# 2. Chinese implicit keys

KEY_CALL = re.compile(
    r'(?<![\w.])(?:Text|Button|Label|Toggle|Section|TextField|SecureField|Picker|Menu|Link|DisclosureGroup|LabeledContent|'
    r'ContentUnavailableView|ProgressView|LocalizedStringKey|LocalizedStringResource)\(\s*(?=#*")'
    r'|\.(?:navigationTitle|accessibilityLabel|accessibilityHint|accessibilityValue|help|alert|confirmationDialog|badge)'
    r'\(\s*(?=#*")|String\(localized:\s*(?=#*")')
FORMAT = r'%(?:\d\$)?(?:@|lld|ld|d|lf|f|\.\d+f|u|llu)'

# (file, key as written with \() for each interpolation): reason
KEY_ALLOWED = {
    # Seal glyphs: one carved character drawn as a stamp, the same in every language (TRANSLATION.md, check_english_copy).
    ('CheinUI/Sources/L02Discover/L02MIParts.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L17Topics/TopicsFidKit.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L01Frame/L01Template.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L01Frame/L01ClubsKit.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L10Teams/Support.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L20Play/Explore.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L20Play/Chrome.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L20Play/Team.swift', '印'): 'seal glyph',
    ('CheinUI/Sources/L19Games/L19Xmas.swift', '樹'): 'seal glyph',
    # Chinese branch of an `if lang == .en { … } else/return` pair; the English branch has its own words.
    ('CheinUI/Sources/L01Frame/L01ImpactMonthLive.swift', '去了'): 'zh branch',
    ('CheinUI/Sources/L01Frame/L01ImpactMonthLive.swift', '个地点'): 'zh branch',
    ('CheinUI/Sources/L01Frame/ImpactSafety.swift', '光顾了'): 'zh branch',
    ('CheinUI/Sources/L01Frame/ImpactSafety.swift', '一路光顾了'): 'zh branch',
    ('CheinUI/Sources/L01Frame/ImpactSafety.swift', '家独立小店'): 'zh branch',
    # PIPL (China) consent sentence, shown only when the UI is Chinese (`if lang == .zh`).
    ('CheinUI/Sources/L05Journey/RecapPages.swift', '依据《个人信息保护法》，行踪轨迹属于敏感个人信息，这里需要你单独同意。'): 'zh only',
    ('CheinUI/Sources/L05Journey/U3CrewDiaryConsent.swift', '依据《个人信息保护法》，行踪轨迹属于敏感个人信息，这里需要你单独同意。'): 'zh only',
    # Placeholder text under `.redacted(reason: .placeholder)`: grey bars, never read.
    ('CheinUI/Sources/L03RoamLive/PlaceCardSheet.swift', '00 分钟'): 'redacted placeholder',
    ('CheinUI/Sources/L18Publish/Studio2EditorScreen.swift', '章节名称占位'): 'redacted placeholder',
    ('CheinUI/Sources/L18Publish/Studio2EditorScreen.swift', '故事 · 第 1 章 · 000 字'): 'redacted placeholder',
    ('CheinUI/Sources/L18Publish/Studio2ResultsScreen.swift', '卡在第 3 章'): 'redacted placeholder',
    ('CheinUI/Sources/L18Publish/Studio2ResultsScreen.swift', '12月7日–13日'): 'redacted placeholder',
    ('CheinUI/Sources/L18Publish/Studio2ResultsScreen.swift', '靠窗的位子 · 一半左右'): 'redacted placeholder',
}
# Design-system sample screens (CheinDesign kit catalogue pages), not reachable by a player in Release.
KEY_ALLOWED_FILES = {
    'CheinUI/Sources/CheinDesign/CheinDefaultsKit.swift': 'design kit sample page',
    'CheinUI/Sources/CheinDesign/CheinSerifFace.swift': 'design kit sample page',
    'CheinUI/Sources/CheinDesign/CheinPaperParts.swift': 'design kit sample page',
}
KEY_KNOWN_OPEN = {
    # games: turn-by-turn sheet, the distance to the next turn reads "180 米" in English (no catalog key).
    ('CheinUI/Sources/L19Games/L19TurnNav.swift', '\\() 米'): 'qa-1226 H-G2',
    # App/ engineering dashboards (old Questify sections) with Chinese format keys; not traced as reachable.
    ('App/UnifiedOPT001To003FoundationSectionView.swift', '优先级 \\() · 关联线索 \\() 条'): 'qa-1226 H-S5',
    ('App/UnifiedOPT010To014CommerceLedgerSectionView.swift', '实现: \\() -> \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT020To023PrivacyModerationSectionView.swift', '旧52单映射: \\() 项 · 切片: \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT030To033AuthorCreatorSectionView.swift', '实现: \\() -> \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT040To043PlayGPSPassportSectionView.swift', '旧52单: \\() 项 · 切片: \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT050To053ClubScheduleBroadcastSectionView.swift', '旧52单: \\() 项 · 决策: \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT060To062MerchantAggregateCRMSectionView.swift', '实现: \\() -> \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT070To072ReceiptAndTraceSectionView.swift', '切片: \\() · 视图: \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT080To082AISafetyAndDraftSectionView.swift', '实现: \\() -> \\()'): 'qa-1226 H-S5',
    ('App/UnifiedOPT090To092AndEXT01To11SectionView.swift', '7层签收: \\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalComposition.swift', '供给 #\\() · \\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '原供给 #\\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '原章 #\\() · 主题 #\\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '原 status \\() · 原条款 \\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '原总人次 \\() / 已用 \\() · 每人次计酬 \\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '原主题生命周期 \\() · userStatus \\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '原章 required 配置：\\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '原供给 #\\() / 原章 #\\()'): 'qa-1226 H-S5',
    ('App/MerchantOfferWithdrawalOriginalView.swift', '写入时原必选标记 \\() · 原主题 userStatus \\()。不冒充此刻公开/报名状态。'): 'qa-1226 H-S5',
}


def load_localizable():
    with open(os.path.join(ROOT, 'Resources', 'Localizable.xcstrings'), encoding='utf-8') as handle:
        return json.load(handle)['strings']


def english_of(entry):
    loc = entry.get('localizations', {}).get('en', {})
    texts = [text for text in leaves(loc) if text.strip()]
    for sub in loc.get('substitutions', {}).values():
        texts += [text for text in leaves(sub) if text.strip()]
    return texts


def chinese_key_calls(roots=('CheinUI/Sources', 'App')):
    """(file, line, key as written) for every SwiftUI/Foundation lookup whose literal key contains Chinese."""
    for rel, src in swift_sources(roots):
        for match in KEY_CALL.finditer(src):
            text, _, end = swift.read_string(src, match.end())
            if not HAN.search(text) or re.match(r'\s*\+', src[end:end + 20]):
                continue  # concatenated text never reaches the catalog as one key
            yield rel, line_of(src, match.start()), text


def key_problems(catalog=None):
    catalog = load_localizable() if catalog is None else catalog
    chinese_keys = [key for key in catalog if HAN.search(key)]
    problems, seen = [], set()
    for rel, number, text in chinese_key_calls():
        entry_id = (rel, text)
        seen.add(entry_id)
        if entry_id in KEY_ALLOWED or rel in KEY_ALLOWED_FILES or entry_id in KEY_KNOWN_OPEN:
            continue
        if '\\()' in text:
            pattern = re.compile('^' + re.escape(text).replace(re.escape('\\()'), FORMAT) + '$')
            keys = [key for key in chinese_keys if pattern.match(key)]
        else:
            keys = [text] if text in catalog else []
        if not keys:
            problems.append((rel, number, text, 'no catalog key: English shows the Chinese key'))
            continue
        for key in keys:
            english = english_of(catalog[key])
            if not english or any(HAN.search(value) for value in english):
                problems.append((rel, number, text, f'catalog key {key!r} has no English or Chinese in it'))
    return problems, seen


# ---------------------------------------------------------------------------------------------------------------
# 3. Full-width punctuation on the English side of Swift pairs

# (file name, English text): reason
PUNCT_ALLOWED = {}
PUNCT_KNOWN_OPEN = {
    ('OfficialDetailView.swift', 'Call 「\\()」?'): 'qa-1226 H-U3-05',
    ('Chrome.swift', 'Enter multiple, separated by 、'): 'qa-1226 H-U2-03',
    ('TemplateEditorScreen.swift', 'Enter multiple, separated by 、'): 'qa-1226 H-U2-03',
    ('L19Xmas.swift', ' ； '): 'qa-1226 H-G5',
}


def punctuation_problems():
    original = swift.judge

    def judge(zh, en):
        for text in en:
            if FULLWIDTH_PUNCT.search(text) and not HAN.search(text):
                return 'punctuation', text
        return None

    swift.judge = judge
    try:
        problems, _ = swift.check([os.path.join(ROOT, 'CheinUI', 'Sources'), os.path.join(ROOT, 'App')])
    finally:
        swift.judge = original
    return [(os.path.basename(file), number, text) for file, number, _, _, text in problems]


# ---------------------------------------------------------------------------------------------------------------
# 4. Ratchet on bare Chinese literals in CheinUI/Sources

KEY_PREFIX = re.compile(
    r'(?:(?<![\w.])(?:Text|Button|Label|Toggle|Section|TextField|SecureField|Picker|Menu|Link|DisclosureGroup|LabeledContent|'
    r'ContentUnavailableView|ProgressView|LocalizedStringKey|LocalizedStringResource)|\.(?:navigationTitle|accessibilityLabel|'
    r'accessibilityHint|accessibilityValue|help|alert|confirmationDialog|badge)|String)\(\s*(?:localized:\s*)?$')
LANG_WORDS = re.compile(r'\blang\b|\benglish\b|\bisEnglish\b|\.en\b|\bzh\b|\bisChinese\b|\bchinese\b')


# The English side of a pair picked by a condition: `"已关注" : "已取消关注", next ? "Following" : "Unfollowed"`.
CHOSEN_ENGLISH = re.compile(r'\s*,\s*(?:en:\s*)?[^",?\n]{1,60}\?\s*"[^"\n\u3400-\u9fff]*"\s*:\s*"[^"\n\u3400-\u9fff]*"')
# The last word of a list that is only compared with: `["审核中", "已结束"].contains(status)`.
COMPARED_LIST = re.compile(r'\s*\]\s*\.contains\(')
ENGLISH_BRANCH = re.compile(r'\bif\s+lang\s*==\s*\.en\s*\{')

# (file, text): reason. Words that are never drawn: read in a server sentence, or sent to the server.
BARE_ALLOWED = {
    ('CheinUI/Sources/L09ClubOffice/CheckinScan.swift', '重复验票'): 'mark looked for in the server refusal, never shown',
    ('CheinUI/Sources/L09ClubOffice/CheckinScan.swift', '超时'): 'mark looked for in the server refusal, never shown',
    ('CheinUI/Sources/L09ClubOffice/CheckinScan.swift', '不属于'): 'mark looked for in the server refusal, never shown',
    ('CheinUI/Sources/L09ClubOffice/CheckinScan.swift', '不支持'): 'mark looked for in the server refusal, never shown',
    ('CheinUI/Sources/L17Topics/TopicReviews.swift', '垃圾广告'): 'report reason sent to the server; the menu row has its pair',
    ('CheinUI/Sources/L17Topics/TopicReviews.swift', '不实内容'): 'report reason sent to the server; the menu row has its pair',
    ('CheinUI/Sources/L17Topics/TopicReviews.swift', '辱骂攻击'): 'report reason sent to the server; the menu row has its pair',
    ('CheinUI/Sources/L17Topics/TopicReviews.swift', '其他原因'): 'report reason sent to the server; the menu row has its pair',
}


def closing_brace(src, brace):
    """Index of the `}` that closes `src[brace]`; braces inside string literals do not count."""
    depth, i = 0, brace
    while i < len(src):
        if src[i] == '"':
            try:
                i = swift.read_string(src, i)[2]
            except IndexError:
                return len(src)
            continue
        depth += {'{': 1, '}': -1}.get(src[i], 0)
        if depth == 0:
            return i
        i += 1
    return len(src)


def chinese_branches(src):
    """Spans of the `else { … }` of every `if lang == .en { … }` whose English branch has words and no Chinese."""
    spans = []
    for match in ENGLISH_BRANCH.finditer(src):
        end = closing_brace(src, match.end() - 1)
        other = re.match(r'\}\s*else\s*\{', src[end:end + 40])
        english = src[match.end():end]
        if other and '"' in english and not HAN.search(english):
            start = end + other.end()
            spans.append((start, closing_brace(src, start - 1)))
    return spans


def english_twin(src, line, end):
    """`let zhName = … "下一期"` with `let enName = … "Next edition"` in the three lines after it."""
    name = re.match(r'\s*let zh([A-Z]\w*)\b', line)
    if not name:
        return False
    following = '\n'.join(src[end:].split('\n')[1:4])
    twin = re.search(r'^\s*let en' + name.group(1) + r'\b[^\n]*"[^\n]*$', following, re.M)
    return bool(twin) and not HAN.search(twin.group())


TABLE_ENTRY = re.compile(r'"((?:[^"\\\n]|\\.)*)"\s*:\s*"((?:[^"\\\n]|\\.)*)"')


def translated_texts(sources):
    """Chinese texts some English table (`"中文": "English"`, e.g. L20EN, L18 Chrome) or the catalog translates."""
    keys = {key for key in load_localizable() if HAN.search(key)}
    for _, src in sources:
        for key, value in TABLE_ENTRY.findall(src):
            if HAN.search(key) and value and not HAN.search(value):
                keys.add(key)
    return keys


def bare_chinese(src, translated=frozenset()):
    """Chinese literals in one blanked source that are none of the bilingual or non-shown forms."""
    lines = src.split('\n')
    branches = chinese_branches(src)
    found = []
    for token in swift.TOKEN.finditer(src):
        if token.group().startswith('/'):
            continue
        try:
            text, _, end = swift.read_string(src, token.start())
        except IndexError:
            continue
        if not HAN.search(text) or text in translated:
            continue
        before, after = src[max(0, token.start() - 80):token.start()], src[end:end + 160]
        line = lines[line_of(src, token.start()) - 1]
        if (re.search(r'(?:zh|zhHans|chinese)\s*:\s*$', before) or re.search(r'en\s*:\s*$', before)
                or re.match(r'\s*,\s*(?:en:\s*)?#*"', after)            # ("中文", "English") helpers
                or re.match(r'\s*(?:==|!=)', after) or re.search(r'(?:==|!=|case\s|hasPrefix\(|hasSuffix\(|contains\(|range\(of:\s*)$', before)
                or re.match(r'\s*:\s*#*"', after)                        # ["中文": "English"] tables
                or CHOSEN_ENGLISH.match(after)
                or COMPARED_LIST.match(after)
                or any(a <= token.start() < b for a, b in branches)
                or english_twin(src, line, end)
                or KEY_PREFIX.search(before)                             # a catalog key: checked by part 2
                or LANG_WORDS.search(line)                               # a line that branches on the language
                or len(text) == 1                                        # seal / avatar glyph
                or 'CheinPageSpec(' in line):
            continue
        found.append(text)
    return found


def bare_counts(allowed_seen=None):
    counts = {}
    sources = [(rel, src) for rel, src in swift_sources(['CheinUI/Sources'])
               if not rel.endswith('Catalog.swift')]  # page catalogues for the review host, not shown to players
    translated = translated_texts(sources)
    for rel, src in sources:
        texts = bare_chinese(src, translated)
        if allowed_seen is not None:
            allowed_seen.update((rel, text) for text in texts if (rel, text) in BARE_ALLOWED)
        number = sum((rel, text) not in BARE_ALLOWED for text in texts)
        if number:
            counts[rel] = number
    return counts


# ---------------------------------------------------------------------------------------------------------------

def describe(rows):
    return '\n'.join('  ' + ' | '.join(str(part) for part in row) for row in rows[:40])


class EnglishGaps1226(unittest.TestCase):
    def test_catalog_placeholders_match_between_english_and_chinese(self):
        rows = [row for row in placeholder_problems() if (row[0], row[1]) not in PLACEHOLDER_ALLOWED
                and (row[0], row[1]) not in PLACEHOLDER_KNOWN_OPEN]
        self.assertEqual([], rows, 'English and zh-Hans use different arguments (crash or wrong number):\n' + describe(rows))

    def test_live_activity_widget_catalog_has_english(self):
        rows = widget_english_problems()
        self.assertEqual([], rows, 'LiveActivityWidget strings without real English:\n' + describe(rows))

    def test_chinese_implicit_keys_have_english(self):
        rows, _ = key_problems()
        self.assertEqual([], rows, 'Chinese keys an English player would see as they are:\n' + describe(rows))

    def test_key_lists_are_not_stale(self):
        _, seen = key_problems()
        stale = sorted(set(KEY_ALLOWED) | set(KEY_KNOWN_OPEN))
        stale = [entry for entry in stale if entry not in seen]
        self.assertEqual([], stale, 'ALLOWED / KNOWN_OPEN entries no longer found: delete them')

    def test_english_pair_texts_use_ascii_punctuation(self):
        rows, used = [], set()
        for name, number, text in punctuation_problems():
            if (name, text) in PUNCT_ALLOWED or (name, text) in PUNCT_KNOWN_OPEN:
                used.add((name, text))
                continue
            rows.append((name, number, text))
        self.assertEqual([], rows, 'full-width punctuation in English (TRANSLATION.md: ASCII with one space):\n'
                         + describe(rows))
        stale = sorted((set(PUNCT_ALLOWED) | set(PUNCT_KNOWN_OPEN)) - used)
        self.assertEqual([], stale, 'punctuation entries no longer found: delete them')

    def test_no_new_bare_chinese_literals_in_live_ui(self):
        with open(BASELINE, encoding='utf-8') as handle:
            baseline = json.load(handle)['files']
        seen = set()
        grown = [(rel, number, baseline.get(rel, 0)) for rel, number in sorted(bare_counts(seen).items())
                 if number > baseline.get(rel, 0)]
        self.assertEqual([], grown, 'new Chinese literals without English (file, now, baseline); give them a '
                         'zh/en pair or a catalog key:\n' + describe(grown))
        self.assertEqual([], sorted(set(BARE_ALLOWED) - seen), 'BARE_ALLOWED entries no longer found: delete them')

    def test_scanners_see_a_gap(self):
        self.assertEqual({1: 'integer', 2: 'object'}, arguments('%1$lld/%#@x@', {'x': {'argNum': 2, 'formatSpecifier': '@'}}))
        self.assertNotEqual(arguments('%lld 站', {}), arguments('%@ stops', {}))
        sample = swift.blank_comments('let a = "这句没有英文"\nlet b = CheinCopy(zh: "有", en: "Yes")\n'
                                      'Text(lang == .en ? "Hi" : "你好")\n')
        self.assertEqual(['这句没有英文'], bare_chinese(sample))
        paired = swift.blank_comments(
            'let a = C("\\(n) 张", n == 1 ? "1 photo" : "\\(n) photos")\n'
            'toast(on ? "已开启" : "已关闭", on ? "On" : "Off")\n'
            'if ["审核中", "已结束"].contains(status) { }\n'
            'if lang == .en {\n  parts = ["Nearby"]\n} else {\n  parts = ["附近"]\n}\n'
            'let zhName = name ?? "下一期"\nlet enName = name ?? "Next edition"\n')
        self.assertEqual([], bare_chinese(paired))
        gaps = swift.blank_comments(
            'let a = C("\\(n) 张", n == 1 ? "一张" : "\\(n) photos")\n'
            'if lang == .en {\n  parts = ["近处"]\n} else {\n  parts = ["附近"]\n}\n'
            'let zhName = name ?? "下一期"\nlet other = 1\n')
        self.assertEqual({'\\() 张', '近处', '附近', '下一期'}, set(bare_chinese(gaps)) - {'一张'})
        self.assertEqual('', without_previews('#Preview {\n  Text("中文")\n}\n').strip())


def update_baseline():
    counts = bare_counts()
    with open(BASELINE, encoding='utf-8') as handle:
        old = json.load(handle)['files']
    grown = [rel for rel, number in counts.items() if number > old.get(rel, 0)]
    if grown:
        print('refused: counts went up in ' + ', '.join(grown))
        return 1
    with open(BASELINE, 'w', encoding='utf-8') as handle:
        json.dump({'note': 'test_english_gaps_1226.py: bare Chinese literals per CheinUI file; may only go down',
                   'total': sum(counts.values()), 'files': dict(sorted(counts.items()))}, handle, ensure_ascii=False,
                  indent=1)
        handle.write('\n')
    print(f'baseline: {sum(counts.values())} in {len(counts)} files')
    return 0


if __name__ == '__main__':
    if '--update-baseline' in sys.argv:
        sys.exit(update_baseline())
    if '--write-initial-baseline' in sys.argv:
        counts = bare_counts()
        with open(BASELINE, 'w', encoding='utf-8') as handle:
            json.dump({'note': 'test_english_gaps_1226.py: bare Chinese literals per CheinUI file; may only go down',
                       'total': sum(counts.values()), 'files': dict(sorted(counts.items()))}, handle,
                      ensure_ascii=False, indent=1)
            handle.write('\n')
        print(f'baseline: {sum(counts.values())} in {len(counts)} files')
        sys.exit(0)
    unittest.main()
