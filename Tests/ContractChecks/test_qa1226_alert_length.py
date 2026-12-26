"""QA-1226: a system alert at the largest text size has room for about seven lines of title and message.

On an iPhone 17 (402 pt) "Can't reach the server" (two lines) with "You're still signed in on this device. Try again
once the connection is back." (six lines) lost its last word above two stacked buttons; five message lines fit.
This check reads the Swift source, estimates the lines of every system alert in Chinese and English and fails when one
needs more than that. The estimate: a line is 8 em wide (8 Chinese characters, about 17 Latin ones), with the character
widths of a typeface close to the system one. It gives exactly the two and six lines seen on the phone.

BASELINE holds the alerts that are too long today. It may only shrink: shorten the text and delete its line. Never add one.
Print the list with `python3 -B Tests/ContractChecks/test_qa1226_alert_length.py --list`.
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

def string_end(source, start):
    quote = '"""' if source.startswith('"""', start) else '"'
    i = start + len(quote)
    while i < len(source):
        if source.startswith("\\(", i):
            i = closing(source, i + 1) + 1
        elif source[i] == "\\":
            i += 2
        elif source.startswith(quote, i):
            return i + len(quote)
        else:
            i += 1
    return i


def closing(source, start):
    """Index of the bracket that closes the one at `start`; strings and comments are skipped."""
    depth, i = 0, start
    while i < len(source):
        c = source[i]
        if c == '"':
            i = string_end(source, i)
            continue
        if source.startswith("//", i):
            i = source.find("\n", i)
            if i < 0:
                break
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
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
    for base in ("CheinUI/Sources", "App"):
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
        match = re.search(r"(?:let|var|func|case) " + re.escape(name) + r"\b", body)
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
                    (depth == 0 and name in {"title", "message"} and re.search(r"var " + name + r": (String|CheinCopy)\??\s*\{", files()[path])):
                found += words(member(None, name, path), path, depth + 1)
    return found


# --- alerts ----------------------------------------------------------------------------------------------------------

SPECS = ("AccountDialog L01Ask L02ConfirmCard L02SNDialog L02SCDialog L03Dialog L03Confirm L04Confirm L05Ask L06Dialog L06PeopleAlert "
         "L06ChannelPrompt L08Dialog OfficeDialog L10Dialog L11Confirm L12DialogCover L13Dialog L16DialogSpec L17Dialog L18Ask L18DialogCard "
         "L18TopicEdDialog L18TpmDialog L19Dialog L19Confirm L21MerchantAlert DiscordDialog DiscordPopConfirm CheinAlertHost").split()
CALL = re.compile(r"(?<![\w])(?:(?P<spec>" + "|".join(SPECS) + r")(?:<\w+>)?|\.(?P<view>alert|cheinAlert))\(")


def alerts():
    """(file, line, title, message, buttons): title and message are expressions."""
    for path, source in files().items():
        for match in CALL.finditer(source):
            line_start = source.rfind("\n", 0, match.start()) + 1
            if "//" in source[line_start:match.start()]:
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


def measured():
    """One entry for each alert and language: (file, line, language, title, message, lines, room)."""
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
    """`file | message (or title)` of every alert that needs more lines than it has."""
    return {f"{path} | {message or title}": (path, line, lang, title, message, need, room)
            for path, line, lang, title, message, need, room in measured() if need > room}
