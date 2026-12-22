#!/usr/bin/env python3
"""Find functions and getters that promise a result but end without one (Swift: "missing return in ... expected to return").

A Mac build of batch 14 (22 December 2026) stopped after 37 minutes because `func discard(_:) -> Bool` ended with
`push()`. Parsing does not see this fault, so this check looks at the last statement of every body with more than one
statement. It needs no Mac and no compiler.

Reported: the last statement is neither `return`, `throw`, a call that never returns (fatalError, preconditionFailure),
nor a statement that can itself end the function (if, switch, do, guard ... else, while true, repeat, #if).
A closing `if` or `switch` is looked into: every branch has to end the function, and an `if` needs its `else`. Batch 21
had `if live { return a }` followed by `switch id { case "me": b ... }`: such a switch gives a value only when it is the
whole body or stands after `return`.
Not looked at: bodies with one statement (implicit return); result builders (an attribute ending in Builder, `some View`
and other `some` results, `[AppShortcut]`); closures; bodies whose end is inside `#if`.

    python3 check_missing_return.py [repo root]        exit 1 when something is found
"""
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_design_names import strip_swift  # noqa: E402

SCAN_DIRS = ("App", "Core", "CheinUI/Sources", "CheinUI/Tests", "Tests")
_FUNC = re.compile(r"\bfunc\s+(?:[A-Za-z_`][\w`]*|[^\s\w(]+)")
_VAR = re.compile(r"\bvar\s+([A-Za-z_`][\w`]*)\s*:\s*([^={}\n]+?)\s*\{")
_ENDS = re.compile(r"(?:^|;\s*|\n)\s*(?:return\b|throw\b|(?:Swift\.)?(?:fatalError|preconditionFailure)\b|if\b|switch\b|do\b"
                   r"|repeat\b|while\s+true\b|guard\b|#)|^\w+:\s*(?:for|while|repeat)\b")
_GOES_ON = re.compile(r"^(?:[.?:)\]}&|+*/=<>,]|-\s|!=|else\b|catch\b|as\b|is\b|in\b|where\b)")
_WANTS_MORE = re.compile(r"(?:[=,(\[&|+*/?:<>]|\s-|->|\breturn|\bin|\btry|\bawait)$")
_NO_RESULT = re.compile(r"^(?:Void|Never|\(\s*\)|Swift\.Void|Swift\.Never)\s*(?:where\b.*)?$", re.S)


def _close(text, i, opening, closing):
    """text[i] is `opening`: index after its partner."""
    depth = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c == opening:
            depth += 1
        elif c == closing:
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    return n


def _attributes(text, start):
    """The attributes and modifiers written before text[start]."""
    before = text[max(0, start - 300):start]
    cut = max(before.rfind("}"), before.rfind("{"), before.rfind(";"), before.rfind("\n\n"))
    return before[cut + 1:]


def statements(body):
    """The statements at the top level of a body, roughly: one per line that does not continue the line before."""
    found, depth = [], 0
    for line in body.split("\n"):
        text = line.strip()
        if text:
            in_string = bool(found) and found[-1].count('"""') % 2 == 1
            if depth == 0 and not in_string and not (found and (_GOES_ON.match(text) or _WANTS_MORE.search(found[-1]))):
                found.append(text)
            elif found:
                found[-1] += "\n" + text
        depth += sum(c in "([{" for c in line) - sum(c in ")]}" for c in line)
    return found


def _missing(body):
    if "\n" not in body.strip():
        return None
    found = statements(body)
    if len(found) < 2 or any(s.startswith("#") for s in found):
        return None
    return _open_end(found[-1])


def _open_end(statement):
    """None when the statement ends the function in every branch, else the line where it runs on."""
    statement = _after_last_semicolon(statement)
    if not _ends(statement):
        return statement
    kind = re.match(r"(if|switch)\b", statement)
    if not kind or "\n#" in statement or re.search(r"\n\s*#(?:if|else)", statement):
        return None
    if kind.group(1) == "switch":
        brace = _block(statement, 0)
        if brace < 0:
            return None
        inside = statement[brace + 1:_close(statement, brace, "{", "}") - 1]
        for branch in _cases(inside):
            last = _branch(branch)
            if last:
                return last
        return None
    i = 0
    while True:
        brace = _block(statement, i)
        if brace < 0:
            return None
        end = _close(statement, brace, "{", "}")
        last = _branch(statement[brace + 1:end - 1])
        if last:
            return last
        rest = re.compile(r"\s*else\b\s*(if\b)?").match(statement, end)
        if not rest:
            return statement  # no else: the function runs on
        i = rest.end()
        if not rest.group(1):
            brace = statement.find("{", i)
            return _branch(statement[brace + 1:_close(statement, brace, "{", "}") - 1])


def _after_last_semicolon(statement):
    """`if a { return b }; c(); return d` on one line: only the last part ends the function."""
    depth, start = 0, 0
    for i, c in enumerate(statement):
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == ";" and depth == 0 and statement[i + 1:].strip():
            start = i + 1
    return statement[start:].strip()


def _block(text, i):
    """The brace that opens the branch: the first one outside brackets that closes at the end of a line or before `else`."""
    while i < len(text):
        c = text[i]
        if c in "([":
            i = _close(text, i, c, ")" if c == "(" else "]")
            continue
        if c == "{":
            end = _close(text, i, "{", "}")
            if re.match(r"[ \t]*(?:\n|$|else\b|;)|\s*else\b", text[end:]):
                return i
            i = end
            continue
        i += 1
    return -1


def _cases(inside):
    """The bodies of the cases of one switch, also of cases written side by side on one line."""
    inside = re.sub(r";[ \t]*(?=(?:@unknown\s+)?(?:case\b|default\s*:))", "\n", inside)
    found, depth, starts = [], 0, []
    offset = 0
    for line in inside.split("\n"):
        if depth == 0 and re.match(r"\s*(?:@unknown\s+)?(?:case\b|default\s*:)", line):
            starts.append(offset)
        depth += sum(c in "([{" for c in line) - sum(c in ")]}" for c in line)
        offset += len(line) + 1
    for n, start in enumerate(starts):
        text = inside[start:starts[n + 1] if n + 1 < len(starts) else len(inside)]
        i, colon, ternary = 0, -1, 0
        while i < len(text):
            c = text[i]
            if c in "([{":
                i = _close(text, i, c, {"(": ")", "[": "]", "{": "}"}[c])
                continue
            if c == "?" and i and text[i - 1] == " ":
                ternary += 1
            elif c == ":":
                if not ternary:
                    colon = i
                    break
                ternary -= 1
            i += 1
        if colon >= 0:
            found.append(text[colon + 1:])
    return found


def _branch(body):
    found = statements(body)
    if not found or any(s.startswith("#") for s in found):
        return None
    if re.match(r"(?:fallthrough|break|continue)\b", found[-1]):
        return None if found[-1].startswith("fallthrough") else found[-1]
    return _open_end(found[-1])


def _ends(statement):
    """True when the statement can end the function: it starts so, or a `; return x` follows on its line."""
    if _ENDS.match(statement):
        return True
    depth = 0
    for i, c in enumerate(statement):
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == ";" and depth == 0 and _ENDS.match(statement[i + 1:].strip()):
            return True
    return False


def check_source(path, raw):
    text = strip_swift(raw)
    findings = []

    def report(start, name, last):
        findings.append((path, text.count("\n", 0, start) + 1, f"{name} promises a result but ends with: {last.splitlines()[0][:80]}"))

    for m in _FUNC.finditer(text):
        i = m.end()
        while i < len(text) and text[i] not in "(<{\n":
            i += 1
        if i < len(text) and text[i] == "<":
            i = _close(text, i, "<", ">")
        i = text.find("(", i - 1 if i else 0)
        if i < 0:
            continue
        params_end = _close(text, i, "(", ")")
        head = re.compile(r"\s*(?:async\b\s*)?(?:(?:re)?throws(?:\([^)]*\))?\s*)?->\s*").match(text, params_end)
        if not head:
            continue
        brace = head.end()
        while brace < len(text) and text[brace] not in "{}":
            if text[brace] == "(":
                brace = _close(text, brace, "(", ")")
            elif text[brace] == "\n" and not re.match(r"\s*(?:where\b|\{|[,&])", text[brace:brace + 200]) \
                    and not re.search(r"[,&]\s*$", text[head.end():brace]) and "where" not in text[head.end():brace]:
                break  # a protocol requirement
            else:
                brace += 1
        if brace >= len(text) or text[brace] != "{":
            continue
        result = text[head.end():brace].strip()
        if _NO_RESULT.match(result) or re.match(r"(?:some|any\s+View)\b", result) or "Builder" in _attributes(text, m.start()):
            continue
        last = _missing(text[brace + 1:_close(text, brace, "{", "}") - 1])
        if last:
            report(m.start(), m.group(), last)
    for m in _VAR.finditer(text):
        if _NO_RESULT.match(m.group(2)) or m.group(2).startswith("some ") or m.group(2) == "[AppShortcut]" or "Builder" in _attributes(text, m.start()):
            continue
        body = text[m.end():_close(text, m.end() - 1, "{", "}") - 1]
        if re.match(r"\s*(?:@\w+\s*)*(?:get|set|didSet|willSet|mutating|nonmutating|_read|_modify)\b", body):
            continue
        last = _missing(body)
        if last:
            report(m.start(), f"var {m.group(1)}", last)
    return findings


def check(root):
    findings, files = [], 0
    for base in SCAN_DIRS:
        for folder, dirs, names in os.walk(os.path.join(root, base)):
            dirs[:] = sorted(d for d in dirs if not d.startswith(".") and d not in ("Fixtures", "fixtures"))
            for name in sorted(names):
                if name.endswith(".swift"):
                    path = os.path.join(folder, name)
                    with open(path, encoding="utf-8") as handle:
                        findings += check_source(os.path.relpath(path, root), handle.read())
                    files += 1
    return findings, files


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    start = time.time()
    findings, files = check(root)
    print(f"check_missing_return: {len(findings)} finding(s) in {files} files, {time.time() - start:.1f}s")
    for path, line, message in findings:
        print(f"{path}:{line}: {message}")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
