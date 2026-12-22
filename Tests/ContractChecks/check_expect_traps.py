#!/usr/bin/env python3
"""Swift Testing lines that do not compile, found without a Mac.

`#expect(...)` and `#require(...)` take a call apart, so two forms fail to compile although they look right:

1. a changing (mutating) call:     #expect(model.take())            -> write #expect(model.take() == true)
2. a key path in a call that can   #expect(list.allSatisfy(\\.done))  -> write #expect(list.allSatisfy { $0.done })
   rethrow

One such line stops the whole CheinUI test target. This is a text scan: a call counts as changing when its name is
declared `mutating func` in CheinUI, Core or the test file, and the value is a `var` in the test file.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
RETHROWING = r"(?:allSatisfy|contains|first|last|firstIndex|lastIndex|filter|map|compactMap|flatMap|min|max|sorted|drop|prefix)"
STANDARD = {"insert", "remove", "removeFirst", "removeLast", "popFirst", "popLast", "updateValue"}
OPERATOR = re.compile(r"==|!=|<=|>=|<|>|&&|\|\||\?\?| as | is ")


def argument(text, start):
    """The first argument of the call whose '(' is at `start`, and the same text without nested parts and strings."""
    depth, quoted, inner, flat = 0, False, [], []
    for i in range(start, len(text)):
        c = text[i]
        if c == '"' and text[i - 1] != "\\":
            quoted = not quoted
        elif not quoted:
            if c in "([{":
                depth += 1
                if depth == 1:
                    continue
            elif c in ")]}":
                depth -= 1
                if depth == 0:
                    break
            elif c == "," and depth == 1:
                break
        inner.append(c)
        if depth == 1 and not quoted and c not in ')]}"':
            flat.append(c)
    return "".join(inner).strip(), "".join(flat)


def findings(name, text, changing):
    local = changing | set(re.findall(r"mutating\s+func\s+(\w+)", text))
    for match in re.finditer(r"#(?:expect|require)\(", text):
        expression, flat = argument(text, match.end() - 1)
        if OPERATOR.search(flat):
            continue
        line = text.count("\n", 0, match.start()) + 1
        call = re.sub(r"^(?:!|try\s+|await\s+)+", "", expression)
        if re.search(r"\." + RETHROWING + r"\((?:\w+:\s*)?\\\.[\w.?!]+\)$", call):
            yield f"{name}:{line}: key path inside the macro, write a closure: {expression[:110]}"
            continue
        head = re.match(r"([A-Za-z_]\w*)[\w.?!\[\]\"]*\.(\w+)\(", call)
        if head and head[2] in local and re.search(r"\bvar\s+" + re.escape(head[1]) + r"\b", text):
            yield f"{name}:{line}: changing call inside the macro, add == true or == false: {expression[:110]}"


def self_test():
    bad = 'var m = Model()\n#expect(m.take())\n#expect(!m.take(at: 2), "x")\n#expect(l.prefix(6).allSatisfy(\\.done))\n#require(try g().first(where: \\.on))\n'
    good = 'var m = Model()\nlet k = Model()\n#expect(m.take() == true)\n#expect(k.take())\n#expect(l.allSatisfy { $0.done })\n#expect(l.map(\\.id) == [1])\n#expect(l.filter(\\.on).count == 1)\n#expect(m.ready)\n'
    assert len(list(findings("bad", bad, {"take"}))) == 4, list(findings("bad", bad, {"take"}))
    assert not list(findings("good", good, {"take"})), list(findings("good", good, {"take"}))


def main():
    self_test()
    changing = set(STANDARD)
    for folder in ("CheinUI/Sources", "Core"):
        for path in (ROOT / folder).rglob("*.swift"):
            changing.update(re.findall(r"mutating\s+func\s+(\w+)", path.read_text(encoding="utf-8")))
    files = sorted((ROOT / "CheinUI/Tests").rglob("*.swift")) + sorted((ROOT / "Tests").rglob("*.swift"))
    found = [f for p in files for f in findings(str(p.relative_to(ROOT)), p.read_text(encoding="utf-8"), changing)]
    print("\n".join(found) if found else f"PASS expect traps: {len(files)} test files, none")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
