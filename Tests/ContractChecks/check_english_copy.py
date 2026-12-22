#!/usr/bin/env python3
"""English copy check for text written in Swift (the .xcstrings catalogs have tools/check_en_strings.py).

An English text fails when it

  chinese   still contains Chinese characters
  empty     is empty while its Chinese text is not

Where it looks, in every Swift file under the given paths:

  pair      zh: "…", en: "…"                       (CheinCopy and every other labelled pair)
  call      toast("中文", "English"), Txt("中文", en: "English")
            (every helper declared as `(_ zh: String, _ en: String …)`, found by reading the declarations)
  branch    lang == .en ? "English" : "中文"
  table     [String: String] with Chinese keys     (the shared translation dictionaries, e.g. L20I18N.hits)

A text built from code is read literal by literal, including literals inside \\( … ). A literal that is only compared
(== "跟随") is not shown to anyone and is skipped. Comments are ignored.

Texts that are right as they are go in ALLOWED below, each with its reason. Match is by file name and exact text, so
an allowed text does not cover the same words elsewhere.

usage: python3 Tests/ContractChecks/check_english_copy.py [PATH …]     (default: CheinUI/Sources App)
exit 1 when a problem exists. Python 3.8+, standard library only.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_PATHS = ["CheinUI/Sources", "App"]
HAN = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]")

# (file name, exact English text, or the Chinese text when the English is empty): reason
ALLOWED = {
    # 城瘾 is the WeChat mini-program's name: people have to search for exactly these characters.
    ("Merchant.swift", "In WeChat, search for the 城瘾 mini program and go to Me › Settings › Become a merchant to apply. "
     "Once approved, you run your shop from the mini program's merchant side."): "mini-program name",
    ("Merchant.swift", "Copied 城瘾. WeChat didn't open; open WeChat and search for it."): "mini-program name",
    ("Merchant.swift", "Copied 城瘾. Paste it into WeChat search."): "mini-program name",
    # One carved character on a red seal is a picture, like the seal on a scroll; it is the same in every language.
    ("Copy.swift", "城"): "stamp mark",
    ("L04Copy.swift", "签"): "stamp mark",
    # A language is listed under its own name, and this toast only follows a switch to Chinese.
    ("SettingsScreen.swift", "简体中文"): "language name",
    ("SettingsScreen.swift", "已切换为简体中文"): "shown in Chinese only",
    # Chinese counts with a word after the number ("3 枚"); English shows "3" and the label says "Stamps", "Stops", "Rank".
    ("L01Me.swift", "枚"): "counter",
    ("L01MeLive.swift", "枚"): "counter",
    ("Topics.swift", "站"): "counter",
    ("English.swift", "名"): "counter",
    # A key handed to relationText(), which returns the English word.
    ("MinorScreens.swift", "父母"): "lookup key",
    # TEMPORARY: PR #606 translates these two sample lines. Delete both entries when it is merged.
    ("L03NearbyStates.swift", "Captain 玩家 · 3 joined · 1 more to fill"): "fixed in #606",
    ("L03NearbyStates.swift", "Captain 玩家 · 2 joined · 3 more to fill"): "fixed in #606",
}

STRING_START = re.compile(r'#*"')


def skip_blank(src, i):
    """Index of the next character that is neither white space nor part of a comment."""
    while i < len(src):
        if src[i].isspace():
            i += 1
        elif src.startswith("//", i):
            end = src.find("\n", i)
            i = len(src) if end < 0 else end
        elif src.startswith("/*", i):
            end = src.find("*/", i)
            i = len(src) if end < 0 else end + 2
        else:
            break
    return i


def read_string(src, i):
    """Read the literal that starts at src[i]. Returns (text, literals inside its interpolations, end index)."""
    hashes = 0
    while src[i] == "#":
        hashes += 1
        i += 1
    quote = '"""' if src.startswith('"""', i) else '"'
    close = quote + "#" * hashes
    escape = "\\" + "#" * hashes
    i += len(quote)
    text, nested = [], []
    while i < len(src) and not src.startswith(close, i):
        if src.startswith(escape + "(", i):
            literals, i = read_expression(src, i + len(escape) + 1, stop_at_comma=False)
            nested += literals
            text.append("\\()")
            i += 1
        elif src.startswith(escape, i):
            text.append(src[i:i + len(escape) + 1])
            i += len(escape) + 1
        else:
            text.append(src[i])
            i += 1
    body = "".join(text)
    return (body.strip("\n") if quote == '"""' else body), nested, i + len(close)


def read_expression(src, i, stop_at_comma=True, stop_at_colon=False):
    """Every literal shown by the expression at src[i], up to its closing bracket (or comma). Returns (literals, end)."""
    depth, literals, compared = 0, [], False
    while True:
        i = skip_blank(src, i)
        if i >= len(src):
            break
        if STRING_START.match(src, i):
            text, nested, i = read_string(src, i)
            if not compared and src[skip_blank(src, i):][:2] not in ("==", "!="):
                literals.append(text)
                literals += nested
            compared = False
            continue
        compared = src.startswith(("==", "!="), i)
        if compared:
            i += 2
            continue
        char = src[i]
        if char in "([{":
            depth += 1
        elif char in ")]}":
            if depth == 0:
                break
            depth -= 1
        elif depth == 0 and ((char == "," and stop_at_comma) or (char == ":" and stop_at_colon)):
            break
        i += 1
    return literals, i


TOKEN = re.compile(r'#*"|//[^\n]*|/\*.*?\*/', re.S)


def blank_comments(src):
    """Same length and lines, comments replaced by spaces, so patterns never match inside them."""
    out, i = [], 0
    while True:
        token = TOKEN.search(src, i)
        if not token:
            return "".join(out) + src[i:]
        out.append(src[i:token.start()])
        if token.group().startswith("/"):
            i = token.end()
            out.append(re.sub(r"[^\n]", " ", token.group()))
        else:
            i = read_string(src, token.start())[2]
            out.append(src[token.start():i])


def judge(zh, en):
    """zh and en are lists of literals. Returns the kind of problem and the text to report, or None."""
    for text in en:
        if HAN.search(text):
            return "chinese", text
    if en and not any(en) and any(text.strip() for text in zh):
        return "empty", next(text for text in zh if text.strip())
    return None


PAIR = re.compile(r"\bzh:")
PAIR_LABEL = re.compile(r",\s*en:")
EN_LABEL = re.compile(r"en:\s*")
CALL = re.compile(r"\b([A-Za-z_]\w*)\(\s*(?=#*\")")
HELPER = re.compile(r"\b(?:func\s+(\w+)|init)\s*\(\s*_ zh: String,\s*_ en: String")
TYPE = re.compile(r"\b(?:struct|class|enum|extension)\s+(\w+)")
BRANCH = re.compile(r"==\s*\.en\s*\?")
TABLE = re.compile(r":\s*\[String\s*:\s*String\]\s*=\s*\[")


def helper_names(src):
    """Names of the functions and types whose first two arguments are the Chinese and the English text."""
    names = set()
    for match in HELPER.finditer(src):
        if match.group(1):
            names.add(match.group(1))
        else:
            names.update(TYPE.findall(src, 0, match.start())[-1:])
    return names


def scan(src, helpers=frozenset()):
    """Yield (line, form, problem, text) for one Swift source."""
    if not HAN.search(src):
        return
    src = blank_comments(src)

    def line(i):
        return src.count("\n", 0, i) + 1

    for match in PAIR.finditer(src):
        zh, i = read_expression(src, match.end())
        label = PAIR_LABEL.match(src, i)
        if label:
            en, _ = read_expression(src, label.end())
            problem = judge(zh, en)
            if problem:
                yield (line(label.end()), "pair") + problem

    for match in CALL.finditer(src):
        zh, _, i = read_string(src, match.end())
        i = skip_blank(src, i)
        if not HAN.search(zh) or src[i:i + 1] != ",":
            continue
        i = skip_blank(src, i + 1)
        labelled = EN_LABEL.match(src, i)
        if labelled:
            i = labelled.end()
        elif match.group(1) not in helpers:
            continue
        problem = judge([zh], read_expression(src, i)[0])
        if problem:
            yield (line(i), "call") + problem

    for match in BRANCH.finditer(src):
        en, i = read_expression(src, match.end(), stop_at_colon=True)
        zh = read_expression(src, i + 1)[0] if src[i:i + 1] == ":" else []
        problem = judge(zh, en)
        if problem:
            yield (line(match.end()), "branch") + problem

    for match in TABLE.finditer(src):
        i = match.end()
        while True:
            i = skip_blank(src, i)
            if not STRING_START.match(src, i):
                break
            start = i
            key, _, i = read_string(src, i)
            i = skip_blank(src, i)
            if src[i:i + 1] != ":":
                break
            value, i = read_expression(src, i + 1)
            if HAN.search(key):
                problem = judge([key], value)
                if problem:
                    yield (line(start), "table") + problem
            i += src[i:i + 1] == ","


def check(paths):
    """Return (problems, allow-list entries that matched)."""
    files = []
    for path in paths:
        if os.path.isfile(path):
            files.append(path)
        else:
            files += sorted(os.path.join(folder, name) for folder, _, names in os.walk(path)
                            for name in names if name.endswith(".swift"))
    sources = {}
    for file in files:
        with open(file, encoding="utf-8") as handle:
            sources[file] = handle.read()
    helpers = set().union(*map(helper_names, sources.values())) if sources else set()
    problems, used = [], set()
    for file, src in sources.items():
        for number, form, kind, text in scan(src, helpers):
            entry = (os.path.basename(file), text)
            if entry in ALLOWED:
                used.add(entry)
            else:
                problems.append((file, number, form, kind, text))
    return problems, used


def main(argv):
    paths = argv or [os.path.join(ROOT, path) for path in DEFAULT_PATHS]
    missing = [path for path in paths if not os.path.exists(path)]
    if missing:
        print("no such path: " + ", ".join(missing), file=sys.stderr)
        return 2
    problems, used = check(paths)
    for file, number, form, kind, text in problems:
        shown = text.replace("\n", " ")
        print(f"{os.path.relpath(file, ROOT)}:{number}: {kind} ({form}): {shown[:120]}")
    print(f"problems: {len(problems)} (allowed: {len(used)})")
    if not argv:
        for name, text in sorted(set(ALLOWED) - used):
            print(f"note: allow-list entry no longer needed: {name}: {text}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
