"""QA-1226: a system alert at the largest text size has room for about seven lines of title and message.

On an iPhone 17 (402 pt) "Can't reach the server" (two lines) with "You're still signed in on this device. Try again
once the connection is back." (six lines) lost its last word above two stacked buttons; five message lines fit.
This check reads the Swift source, estimates the lines of every system alert in Chinese and English and fails when one
needs more than that. The estimate: a line is 8 em wide (8 Chinese characters, about 17 Latin ones), with the character
widths of a typeface close to the system one. It gives exactly the two and six lines seen on the phone.

BASELINE counts, for each file, the texts that are too long today. It may only shrink: shorten a text and lower its number.
Never raise one. docs/qa/qa-1226-largest-text.md has a shorter text for each that a player can reach. Print the list with `python3 -B Tests/ContractChecks/test_qa1226_alert_length.py --list`.
"""
import json
import re
import sys
import unittest
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
KIT = ROOT / "CheinUI/Sources"

# --- lines -----------------------------------------------------------------------------------------------------------

LINE = 8000  # thousandths of the font size
ROOM = {1: 8, 2: 7, 3: 5}  # buttons: lines of title and message together. Two is measured; one and three are estimates.
NARROW = {**dict.fromkeys("ijl.,:;'!|’‘·", 260), **dict.fromkeys(" ftr()[]-/I\"“”", 340), **dict.fromkeys("mwMW@%—", 860),
          **dict.fromkeys("ABCDEFGHKLNOPQRSTUVXYZ", 670)}


def width(text):
    return sum(NARROW.get(c, 570 if ord(c) < 0x2000 else 1000) for c in text)


def lines(text):
    """Greedy line breaks: between words, and between any two Chinese characters."""
    count = 0
    for part in text.split("\n"):
        count += 1
        used = 0
        for token in re.findall(r"[^\s\u2e80-\uffef]+|[\u2e80-\uffef]|\s+", part):
            size = width(token)
            if used and used + size > LINE and not token.isspace():
                count += 1
                used = 0
            used += size
            while used > LINE and not token.isspace():  # a word wider than the alert breaks inside
                count += 1
                used -= LINE
    return count


# --- reading Swift ---------------------------------------------------------------------------------------------------

IN_STRING = re.compile(r'\\|"')
IN_CODE = re.compile(r'["(\[{)\]}]|//')


def string_end(source, start):
    quote = '"""' if source.startswith('"""', start) else '"'
    i = start + len(quote)
    while match := IN_STRING.search(source, i):
        i = match.start()
        if source.startswith("\\(", i):
            i = closing(source, i + 1) + 1
        elif source[i] == "\\":
            i += 2
        elif source.startswith(quote, i):
            return i + len(quote)
        else:
            i += 1
    return len(source)


def closing(source, start):
    """Index of the bracket that closes the one at `start`; strings and comments are skipped."""
    depth, i = 0, start
    while match := IN_CODE.search(source, i):
        i, found = match.start(), match[0]
        if found == '"':
            i = string_end(source, i)
        elif found == "//":
            i = source.find("\n", i)
            if i < 0:
                break
        else:
            depth += 1 if found in "([{" else -1
            if depth == 0:
                return i
            i += 1
    return len(source) - 1


def arguments(body):
    """Top-level arguments as (label or None, text)."""
    found, start, i = [], 0, 0
    while i <= len(body):
        if i == len(body) or body[i] == ",":
            text = body[start:i].strip()
            if text:
                label = re.match(r"(\w+):\s*(?=\S)", text)
                found.append((label[1], text[label.end():]) if label else (None, text))
            start = i + 1
        elif body[i] == '"':
            i = string_end(body, i)
            continue
        elif body[i] in "([{":
            i = closing(body, i)
        i += 1
    return found


def literals(text):
    found, i = [], 0
    while i < len(text):
        if text.startswith("//", i):
            i = text.find("\n", i)
            if i < 0:
                break
        elif text[i] == '"':
            end = string_end(text, i)
            found.append((i, end))
            i = end
        else:
            i += 1
    return found


def spoken(literal):
    """The words of a string literal; a value put in at run time counts as six characters."""
    text, out, i = literal.strip('"'), "", 0
    while i < len(text):
        if text.startswith("\\(", i):
            i = closing(text, i + 1) + 1
            out += "000000"
        elif text.startswith("\\u{", i):
            end = text.index("}", i)
            out += chr(int(text[i + 3:end], 16))
            i = end + 1
        elif text[i] == "\\":
            out += "\n" if text[i + 1:i + 2] == "n" else text[i + 1:i + 2]
            i += 2
        else:
            out += text[i]
            i += 1
    return out


CHINESE = re.compile(r"[\u3400-\u9fff]")


def pairs(text):
    """Every (Chinese, English) pair written side by side in `text`."""
    spans, found = literals(text), []
    for (a, b), (c, d) in zip(spans, spans[1:]):
        if re.fullmatch(r"\s*,\s*(en:\s*)?", text[b:c]) and CHINESE.search(text[a:b]) and not CHINESE.search(text[c:d]):
            found.append((spoken(text[a:b]), spoken(text[c:d])))
    if not found:  # CheinCopy(zh: name + "…", en: one ? "…" : "…")
        for match in re.finditer(r"\bCheinCopy\(", text):
            given = dict(arguments(text[match.end():closing(text, match.end() - 1)]))
            if "zh" in given and "en" in given:
                found.append((composed(given["zh"]), composed(given["en"])))
    return found


def composed(expression):
    """The words of an expression: the longer branch of a choice, else its strings joined."""
    parts = [spoken(expression[a:b]) for a, b in literals(expression)]
    choice = "?" in "".join(expression[b:c] for b, c in zip([0] + [b for _, b in literals(expression)], [a for a, _ in literals(expression)] + [len(expression)]))
    return max(parts, key=width, default="") if choice else "".join(parts)


@lru_cache(maxsize=None)
def files():
    kept = {}
    for base in ("CheinUI/Sources", "App", "Core"):
        for path in sorted((ROOT / base).rglob("*.swift")):
            kept[path.relative_to(ROOT).as_posix()] = path.read_text(encoding="utf-8")
    return kept


@lru_cache(maxsize=None)
def catalog():
    """Key of a string catalog → (Chinese, English)."""
    found = {}
    for path in sorted((ROOT / "Resources").rglob("*.xcstrings")):
        for key, entry in json.loads(path.read_text(encoding="utf-8")).get("strings", {}).items():
            values = {lang: unit.get("stringUnit", {}).get("value") for lang, unit in entry.get("localizations", {}).items()}
            if values.get("zh-Hans") and values.get("en"):
                found.setdefault(key, (values["zh-Hans"], values["en"]))
    return found


@lru_cache(maxsize=None)
def types():
    """Name of an enum, struct or class → its bodies (extensions too), so `SomeCopy.title` finds its own words."""
    found = {}
    for source in files().values():
        for match in re.finditer(r"^[ \t]*(?:@\w+ )*(?:(?:public|private|fileprivate|final|nonisolated) )*(?:enum|struct|class|extension) (\w+)[^{\n]*\{", source, re.M):
            found.setdefault(match[1], []).append(source[match.end():closing(source, match.end() - 1)])
    return found


@lru_cache(maxsize=None)
def member(owner, name, path):
    """The declaration of `name`, in the type `owner` or else in the file `path`."""
    for body in (types().get(owner, []) if owner else [files()[path]]):
        match = re.search(r"func " + re.escape(name) + r"\(", body) or re.search(r"(?:let|var|case) " + re.escape(name) + r"\b", body)
        if not match:
            continue
        line_end = body.find("\n", match.end())
        opening = re.compile(r"[({\[]").search(body, match.end())
        end = line_end if line_end > 0 else len(body)
        while opening and opening.start() < end:  # through every bracket that opens on the declaration's last line
            close = closing(body, opening.start())
            after = body.find("\n", close)
            end = max(end, after if after > 0 else len(body))
            opening = re.compile(r"[({\[]").search(body, close + 1)
        return body[match.start():end]
    return ""


def words(expression, path, depth=0):
    """Every (Chinese, English) text an expression can show."""
    found = pairs(expression)
    for a, b in literals(expression):
        if expression[a + 1:b - 1] in catalog():
            found.append(catalog()[expression[a + 1:b - 1]])
    if found or depth > 2:
        return found
    for owner, name in re.findall(r"\b([A-Z]\w+)\.(\w+)", expression):
        found += words(member(owner, name, path), path, depth + 1)
    if not found:
        for name in re.findall(r"(?<![\w.:])([a-z]\w+)\b(?!:)", re.sub(r'"[^"]*"', "", expression)):
            if name not in {"text", "lang", "hub", "in", "let", "if", "else", "switch", "case", "return", "value", "nil", "self", "title", "message"} or \
                    (depth == 0 and name in {"title", "message"} and re.search(r"(var " + name + r": (String|CheinCopy)\??\s*\{|func " + name + r"\()", files()[path])):
                found += words(member(None, name, path), path, depth + 1)
    return found


# --- alerts ----------------------------------------------------------------------------------------------------------

SPECS = ("AccountDialog L01Ask L02ConfirmCard L02SNDialog L02SCDialog L03Dialog L03Confirm L04Confirm L05Ask L06Dialog L06PeopleAlert "
         "L06ChannelPrompt L08Dialog OfficeDialog L10Dialog L11Confirm L12DialogCover L13Dialog L16DialogSpec L17Dialog L18Ask L18DialogCard "
         "L18TopicEdDialog L18TpmDialog L19Dialog DiscordDialog DiscordPopConfirm stageAsk CheinAlertHost").split()
CALL = re.compile(r"(?:(?<!\w)(?P<spec>" + "|".join(SPECS) + r")(?:<\w+>)?|\.(?P<view>alert|cheinAlert)|\.(?P<asks>ask|dialog)(?=\(\s*(?:title:|CheinCopy\(|C\(|\.\w+,\s*title:|\w+(?:Copy|Text)\.)))\(")


def alerts():
    """(file, line, title, message, buttons): title and message are expressions."""
    for path, source in files().items():
        for match in CALL.finditer(source):
            line_start = source.rfind("\n", 0, match.start()) + 1
            if "//" in source[line_start:match.start()] or source[:match.start()].endswith("func "):
                continue
            end = closing(source, match.end() - 1)
            given = arguments(source[match.end():end])
            named = {label: text for label, text in given if label}
            free = [text for label, text in given if not label]
            title = named.get("title") or next((t for t in free if not t.startswith(".")), "")
            message = named.get("message", "").removeprefix("nil")
            actions = named.get("actions", "")
            rest = end + 1
            closures = []
            while True:
                more = re.compile(r"\s*(?:(\w+):)?\s*\{").match(source, rest)
                if not more or match["view"] != "alert":
                    break
                stop = closing(source, more.end() - 1)
                closures.append((more[1], source[more.end():stop]))
                rest = stop + 1
            if match["view"] == "alert":
                actions = closures[0][1] if closures else actions
                message = next((body for label, body in closures if label == "message"), message)
                buttons = len(re.findall(r"\bButton\b", actions)) or 1
            elif match["view"] == "cheinAlert" or match["spec"] == "CheinAlertHost":
                buttons = min(2, len(re.findall(r"CheinPopupAction\(", actions))) + (named.get("showsCancel") != "false")
            else:
                buttons = 1 if named.get("cancelTitle", named.get("cancel")) == "nil" else 2
            yield path, source.count("\n", 0, match.start()) + 1, title, message, max(1, min(3, buttons))


@lru_cache(maxsize=None)
def measured():
    """One entry for each alert and language: (file, line, language, title, message, lines, room)."""
    return tuple(estimates())


def estimates():
    for path, line, title, message, buttons in alerts():
        titles, messages = words(title, path), words(message, path) if message else []
        together = list(zip(titles, messages)) if len(titles) == len(messages) else None
        if together is None:  # words chosen at run time: each message with the shortest title, so nothing is overstated
            short = min(titles, key=lambda pair: lines(pair[1]), default=("", ""))
            together = [(short, message) for message in messages] or [(title, ("", "")) for title in titles]
        for one, two in together:
            for index, lang in enumerate(("zh", "en")):
                need = (lines(one[index]) if one[index] else 0) + (lines(two[index]) if two[index] else 0)
                yield path, line, lang, one[index], two[index], need, ROOM[buttons]


def too_long():
    """The alerts that need more lines than they have, one entry for each file, title and message."""
    found = {}
    for path, line, lang, title, message, need, room in measured():
        if need > room:
            found.setdefault((path, title, message), (line, lang, need, room))
    return found


def by_file(found):
    counts = {}
    for path, _, _ in found:
        counts[path] = counts.get(path, 0) + 1
    return counts


# Texts that are too long today, by file (Chinese and English count apiece). Only ever lower a number or delete a line.
BASELINE = {
    "App/ModUpgradeView.swift": 2,
    "App/PlayPhotoModelConsent.swift": 2,
    "App/PlayStoreDayMerchantView.swift": 3,
    "App/ProjectNodePhotoRemovalField.swift": 1,
    "App/RegistrationSheetView.swift": 3,
    "App/SessionRestorationRetrySection.swift": 1,
    "CheinUI/Sources/L01Frame/ImpactSafety.swift": 2,
    "CheinUI/Sources/L01Frame/L01PhoneLink.swift": 1,
    "CheinUI/Sources/L01Frame/Shell.swift": 1,
    "CheinUI/Sources/L02Discover/MapCity.swift": 2,
    "CheinUI/Sources/L02Discover/SavedNotify.swift": 4,
    "CheinUI/Sources/L02Discover/Square.swift": 1,
    "CheinUI/Sources/L03RoamLive/RoamNearbyView.swift": 1,
    "CheinUI/Sources/L03RoamLive/RoamSessionView.swift": 3,
    "CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift": 1,
    "CheinUI/Sources/L04Passport/RecordPage.swift": 1,
    "CheinUI/Sources/L04Passport/RecordShareSheet.swift": 1,
    "CheinUI/Sources/L05Journey/RecapPages.swift": 1,
    "CheinUI/Sources/L05Journey/U3CrewDiaryConsent.swift": 1,
    "CheinUI/Sources/L06Messages/ChannelAdmin.swift": 1,
    "CheinUI/Sources/L06Messages/PostComposeSheet.swift": 1,
    "CheinUI/Sources/L08Clubs/ClubDetail.swift": 2,
    "CheinUI/Sources/L08Clubs/ClubForms.swift": 1,
    "CheinUI/Sources/L08Clubs/ClubRest.swift": 2,
    "CheinUI/Sources/L09ClubOffice/CheckinScreen.swift": 1,
    "CheinUI/Sources/L09ClubOffice/DirectorMerchants.swift": 1,
    "CheinUI/Sources/L09ClubOffice/EventOpsScreen.swift": 1,
    "CheinUI/Sources/L09ClubOffice/PayoutScreen.swift": 2,
    "CheinUI/Sources/L10Teams/TopicDetailView.swift": 1,
    "CheinUI/Sources/L11Checkout/CheckoutView.swift": 2,
    "CheinUI/Sources/L11Checkout/L11LiveHostCancel.swift": 2,
    "CheinUI/Sources/L11Checkout/L11OfficialOps.swift": 8,
    "CheinUI/Sources/L11Checkout/Sheets.swift": 7,
    "CheinUI/Sources/L13Orders/L13PublishedCoupons.swift": 2,
    "CheinUI/Sources/L13Orders/OrderDetailView.swift": 3,
    "CheinUI/Sources/L13Orders/OrderListView.swift": 1,
    "CheinUI/Sources/L13Orders/TicketViews.swift": 1,
    "CheinUI/Sources/L15Account/DeregisterScreen.swift": 1,
    "CheinUI/Sources/L15Account/MinorScreens.swift": 1,
    "CheinUI/Sources/L15Account/PrivacyScreen.swift": 5,
    "CheinUI/Sources/L16Growth/OrientScorePage.swift": 6,
    "CheinUI/Sources/L16Growth/VideoBountyPage.swift": 1,
    "CheinUI/Sources/L17Topics/Earnings.swift": 2,
    "CheinUI/Sources/L17Topics/Projects.swift": 14,
    "CheinUI/Sources/L17Topics/Templates.swift": 1,
    "CheinUI/Sources/L17Topics/Topics.swift": 1,
    "CheinUI/Sources/L18Publish/TopicEditorScreen.swift": 7,
    "CheinUI/Sources/L18Publish/TopicMerchantScreen.swift": 3,
    "CheinUI/Sources/L19Games/L19TeamPanel.swift": 1,
    "CheinUI/Sources/L20Play/Arrive.swift": 2,
}


class AlertLength(unittest.TestCase):
    def test_the_estimate_gives_the_lines_seen_on_the_phone(self):
        self.assertEqual(lines("Can't reach the server"), 2)
        self.assertEqual(lines("You're still signed in on this device. Try again once the connection is back."), 6)
        self.assertLessEqual(lines("暂时连不上服务器") + lines("你在这台设备上的登录仍然保留，连接恢复后重试即可。"), ROOM[2])

    def test_the_reader_finds_the_words_of_an_alert(self):
        call = 'L08Dialog(title: CheinCopy(zh: "退出「\\(club.name)」？", en: "Leave “\\(name("x"))”?"), message: nil, onConfirm: { go(")") })'
        self.assertEqual(closing(call, call.index("(")), len(call) - 1)
        given = dict(arguments(call[call.index("(") + 1:-1]))
        self.assertEqual(pairs(given["title"]), [("退出「000000」？", "Leave “000000”?")])
        self.assertEqual(composed('one ? "short" : "the longer one"'), "the longer one")
        self.assertEqual(composed('time + "after" + "wards"'), "afterwards")

    def test_the_check_still_reads_the_alerts(self):
        """A renamed dialog type must not make this check blind: 382 calls on 2026-12-26, words found for 334."""
        read = {(path, line) for path, line, *_ in measured()}
        self.assertGreater(len(read), 250)
        paths = {path for path, _ in read}
        for path in ("CheinUI/Sources/L13Orders/OrderDetailView.swift", "CheinUI/Sources/L18Publish/TopicEditorScreen.swift",
                     "CheinUI/Sources/L15Account/MinorScreens.swift", "App/RegistrationSheetView.swift"):
            self.assertIn(path, paths)

    def test_no_new_alert_is_longer_than_the_largest_text_allows(self):
        found = too_long()
        counts = by_file(found)
        for path, count in counts.items():
            with self.subTest(path):
                texts = [f"line {line} ({lang}, {need} lines, room for {room}): {title} | {message}"
                         for (file, title, message), (line, lang, need, room) in found.items() if file == path]
                self.assertLessEqual(count, BASELINE.get(path, 0), "shorten the new one (title and message: about 60 Latin "
                                     "characters together with a short title):\n" + "\n".join(texts))

    def test_the_baseline_only_shrinks(self):
        counts = by_file(too_long())
        for path, allowed in BASELINE.items():
            with self.subTest(path):
                self.assertGreaterEqual(counts.get(path, 0), allowed, f"well done: set BASELINE to {counts.get(path, 0)} (0: delete the line)")


if __name__ == "__main__":
    if "--list" in sys.argv:
        for (path, title, message), (line, lang, need, room) in too_long().items():
            print(f"{path}:{line} {lang} {need}/{room} {title} | {message}")
    else:
        unittest.main()
