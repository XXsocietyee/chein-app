#!/usr/bin/env python3
r"""check_english_copy.py: English text in CheinUI must be English.

Fails when an English text
  chinese  still contains Chinese characters, or
  empty    is blank while its Chinese text is not.

It reads three shapes in Swift source (comments are skipped):
  1. labels        `zh: …, en: …`, in CheinCopy and every helper with the same labels
  2. helpers       `t("中文", "English")`, for functions declared as `name(_ zh: String, _ en: String …)`
  3. dictionaries  `"中文": "English"`, the shared translation tables (L20EN*, L20I18N, L19Xmas, …)
An English side may be an expression (`n == 1 ? "1 stop" : "\(n) stops"`); every string in it is checked.
Text that code builds at run time (a server value, a variable) cannot be read here.

usage: python3 Tests/ContractChecks/check_english_copy.py [PATH ...] [--root DIR]
Default path: CheinUI/Sources. Exit codes: 0 ok, 1 problems found, 2 usage error.
Python 3.8+, standard library only.
"""
import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_PATHS = ["CheinUI/Sources"]
HAN = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]")

# (file under the root, Chinese text, English text): why it is allowed. Keep this short; fix the copy first.
_SRC = "CheinUI/Sources/"
_WECHAT = "城瘾 is the mini program's own name: people type it into WeChat search"
_LANGUAGE = "a language is listed under its own name"
_PR606 = "sample line; open PR #606 changes it, delete this entry after that merge"
ALLOW = {
    (_SRC + "L02Discover/Merchant.swift", "在微信里搜索「城瘾」小程序，进入 我的 › 设置 › 成为商家 提交入驻申请。审核通过后，店铺经营也在小程序商家端完成。",
     "In WeChat, search for the 城瘾 mini program and go to Me › Settings › Become a merchant to apply. Once approved, you run your shop from the mini program's merchant side."): _WECHAT,
    (_SRC + "L02Discover/Merchant.swift", "已复制「城瘾」。没有打开微信，请手动打开微信搜索。",
     "Copied 城瘾. WeChat didn't open; open WeChat and search for it."): _WECHAT,
    (_SRC + "L02Discover/Merchant.swift", "已复制「城瘾」，在微信搜索框粘贴即可",
     "Copied 城瘾. Paste it into WeChat search."): _WECHAT,
    (_SRC + "L12Passes/Copy.swift", "城", "城"): "stamp mark: a seal glyph, drawn as a graphic",
    (_SRC + "L04Passport/L04Copy.swift", "签", "签"): "seal glyph: the page always draws the Chinese character",
    (_SRC + "L15Account/SettingsScreen.swift", "简体中文", "简体中文"): _LANGUAGE,
    (_SRC + "L15Account/SettingsScreen.swift", "已切换为简体中文", "已切换为简体中文"):
        "shown only after the switch to Chinese",
    (_SRC + "L17Topics/Topics.swift", "站", ""): "unit of a count whose label already says Stops",
    (_SRC + "L20Play/English.swift", "名", ""): "unit of a rank number; English shows the number alone",
    (_SRC + "L03RoamLive/L03NearbyStates.swift", "队长 玩家 · 已组 3 人 · 还差 1 人满员",
     "Captain 玩家 · 3 joined · 1 more to fill"): _PR606,
    (_SRC + "L03RoamLive/L03NearbyStates.swift", "队长 玩家 · 已组 2 人 · 还差 3 人满员",
     "Captain 玩家 · 2 joined · 3 more to fill"): _PR606,
}

# Tokens: ("code", char, line) for one character of code, ("string", text, line, parts) for a literal, where
# parts are the token lists of its interpolations.
QUOTE = re.compile(r'(#*)("""|")')
HELPER = re.compile(r"(?:func\s+(\w+)|\b(init))\s*\(\s*_ zh: String\??,\s*_ en: String\b")
TYPE = re.compile(r"\b(?:struct|class|enum|extension)\s+([\w.]+)")
WORD = re.compile(r"(\w+)$")
OPEN, CLOSE = "([{", ")]}"


def scan(src, i=0, line=1, nested=False):
    """Tokenize from i; nested stops after the ')' that closes an interpolation. Returns (tokens, i, line)."""
    out, depth, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c == "/" and src.startswith("//", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
            continue
        if c == "/" and src.startswith("/*", i):
            level, i = 1, i + 2
            while i < n and level:
                if src.startswith("/*", i):
                    level, i = level + 1, i + 2
                elif src.startswith("*/", i):
                    level, i = level - 1, i + 2
                else:
                    line += src[i] == "\n"
                    i += 1
            continue
        quote = QUOTE.match(src, i) if c in '#"' else None
        if quote:
            token, i, line = scan_string(src, quote, line)
            out.append(token)
            continue
        if nested and c == "(":
            depth += 1
        elif nested and c == ")":
            if depth == 0:
                return out, i + 1, line
            depth -= 1
        out.append(("code", c, line))
        line += c == "\n"
        i += 1
    return out, i, line


def scan_string(src, match, line):
    hashes, quote = match.groups()
    end, esc = quote + hashes, "\\" + hashes
    i, n, first, text, parts = match.end(), len(src), line, [], []
    while i < n:
        if src.startswith(end, i):
            i += len(end)
            break
        if src.startswith(esc, i):
            i += len(esc)
            if src.startswith("(", i):
                part, i, line = scan(src, i + 1, line, nested=True)
                parts.append(part)
                text.append("\ufffc")
            elif src.startswith("u{", i):
                close = src.index("}", i)
                text.append(chr(int(src[i + 2:close], 16)))
                i = close + 1
            else:
                line += src[i:i + 1] == "\n"
                text.append({"n": "\n", "t": "\t", "r": "\r"}.get(src[i:i + 1], src[i:i + 1]))
                i += 1
            continue
        line += src[i] == "\n"
        text.append(src[i])
        i += 1
    return ("string", "".join(text), first, parts), i, line


def is_code(token, chars):
    return token[0] == "code" and token[1] in chars


def argument(toks, i):
    """Tokens of one argument or element starting at i, up to the ',' or bracket that ends it."""
    depth, start = 0, i
    while i < len(toks):
        if is_code(toks[i], OPEN):
            depth += 1
        elif is_code(toks[i], CLOSE):
            if depth == 0:
                break
            depth -= 1
        elif depth == 0 and is_code(toks[i], ","):
            break
        i += 1
    return toks[start:i], i


def code_before(toks, i, width=80):
    """The code text just before token i, back to the previous string."""
    out = []
    while i > 0 and toks[i - 1][0] == "code" and len(out) < width:
        i -= 1
        out.append(toks[i][1])
    return "".join(reversed(out))


def shown(toks):
    """(text, line) of each string an expression can show. Comparisons, subscripts and lookup arguments are not shown."""
    out, stack = [], []
    for k, token in enumerate(toks):
        if is_code(token, OPEN):
            before = code_before(toks, k)
            stack.append(token[1] != "{" and bool(re.search(r"[\w)\]?!]$", before)))
        elif is_code(token, CLOSE):
            if stack:
                stack.pop()
        elif token[0] == "string" and not any(stack):
            after = "".join(t[1] for t in toks[k + 1:k + 5] if t[0] == "code").lstrip()
            if re.search(r"[=!]=\s*$", code_before(toks, k)) or after.startswith(("==", "!=")):
                continue
            out.append((token[1], token[2]))
            for part in token[3]:
                out.extend(shown(part))
    return out


def chinese_side(toks):
    return " / ".join(text for text, _ in shown(toks))


def pairs(source, helpers=frozenset()):
    """Yield (line, chinese text, [english texts], english is one literal) for the three shapes."""
    yield from _pairs(scan(source)[0], helpers)


def _pairs(toks, helpers):
    stack = []
    for k, token in enumerate(toks):
        if is_code(token, OPEN):
            stack.append(token[1])
        elif is_code(token, CLOSE) and stack:
            stack.pop()
        if token[0] == "string":
            for part in token[3]:
                yield from _pairs(part, helpers)
            before = code_before(toks, k).rstrip()
            # Only inside [ … ], so `case "群主", "管理员":` is not read as an entry.
            if HAN.search(token[1]) and stack[-1:] == ["["] and before.endswith(("[", ",")) and k + 1 < len(toks):
                j = k + 1
                while j < len(toks) and is_code(toks[j], " \n\t"):
                    j += 1
                if j < len(toks) and is_code(toks[j], ":"):
                    english, _ = argument(toks, j + 1)
                    # `"中文": CheinCopy(…)` holds a labelled pair, which shape 1 reads.
                    yield from _entry(token[2], token[1], english)
            continue
        if token[1] == ":":
            if not re.search(r"\bzh$", code_before(toks, k).rstrip()):
                continue
            first = k + 1
        elif token[1] == "(":
            word = WORD.search(code_before(toks, k))
            if not word or word.group(1) not in helpers:
                continue
            first = k + 1
        else:
            continue
        chinese, i = argument(toks, first)
        if i >= len(toks) or not is_code(toks[i], ","):
            continue
        english, _ = argument(toks, i + 1)
        if token[1] == ":":
            label = re.match(r"\s*en\s*:", "".join(t[1] if t[0] == "code" else '"' for t in english))
            if not label:
                continue
            english = english[label.end():]
        yield from _entry(token[2], chinese_side(chinese), english)


def _entry(line, chinese, english):
    solid = [t for t in english if t[0] == "string" or not t[1].isspace()]
    texts = shown(english)
    if texts:
        yield (texts[0][1] if len(solid) == 1 else line), chinese, [t for t, _ in texts], len(solid) == 1


def helper_names(source):
    """Names of `f(_ zh: String, _ en: String …)` functions, and of types with such an init."""
    names = set()
    for match in HELPER.finditer(source):
        if match.group(1):
            names.add(match.group(1))
        else:
            types = TYPE.findall(source[:match.start()])
            if types:
                names.add(types[-1].split(".")[-1])
    return names


def problems(source, helpers=None):
    """[(line, kind, chinese, english)] for one Swift source text."""
    found = []
    for line, zh, english, single in pairs(source, helper_names(source) if helpers is None else helpers):
        bad = next((text for text in english if HAN.search(text)), None)
        if bad is not None:
            found.append((line, "chinese", zh, bad))
        elif single and not english[0].strip() and zh.strip():
            found.append((line, "empty", zh, english[0]))
    return found


def check(root, paths):
    """Return (problems not on the allow-list, allow-list entries that were not needed)."""
    files = []
    for path in paths:
        full = os.path.join(root, path)
        if os.path.isfile(full):
            files.append(full)
        for folder, _, names in os.walk(full):
            files += [os.path.join(folder, name) for name in names if name.endswith(".swift")]
    if not files:
        raise FileNotFoundError("no Swift files under " + ", ".join(paths))
    sources = {}
    for name in sorted(files):
        with open(name, encoding="utf-8") as handle:
            sources[os.path.relpath(name, root).replace(os.sep, "/")] = handle.read()
    # A helper is often declared once for its whole module folder.
    helpers = {}
    for name, source in sources.items():
        helpers.setdefault(os.path.dirname(name), set()).update(helper_names(source))
    left, unused = [], set(ALLOW)
    for name, source in sources.items():
        for line, kind, zh, english in problems(source, helpers[os.path.dirname(name)]):
            key = (name, zh, english)
            if key in ALLOW:
                unused.discard(key)
            else:
                left.append((name, line, kind, zh, english))
    return left, sorted(unused)


def main(argv=None):
    parser = argparse.ArgumentParser(description="English text in CheinUI must be English.")
    parser.add_argument("paths", nargs="*", default=DEFAULT_PATHS)
    parser.add_argument("--root", default=ROOT)
    args = parser.parse_args(argv)
    try:
        left, unused = check(args.root, args.paths or DEFAULT_PATHS)
    except FileNotFoundError as error:
        print(error, file=sys.stderr)
        return 2
    for name, line, kind, zh, english in left:
        print(f"{name}:{line}: {kind}: zh {zh[:80]!r} en {english[:80]!r}")
    for name, zh, _ in unused:
        print(f"note: allow-list entry no longer needed: {name} {zh[:40]!r}")
    print(f"English copy: {len(left)} problem(s), {len(ALLOW) - len(unused)} allowed")
    return 1 if left else 0


if __name__ == "__main__":
    sys.exit(main())
