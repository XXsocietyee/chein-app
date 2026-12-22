#!/usr/bin/env python3
"""Finds names that were removed while something still uses them: `Type.name`, and whole types with our own prefixes.

Batch 16 stopped after 38 minutes on a Mac because a page still used `L01PhoneLinkCopy.subtitle`, which another branch
had removed. Both branches were fine alone. This check needs no Mac and takes about 20 seconds.

It only reports what it is sure of, so it stays quiet about
- a type name that is also a generic parameter or a typealias, or that Apple uses too (`SYSTEM`);
- a type with a superclass or protocol from outside the repository, unless the protocol is in `SAFE`;
- instance members and `.name` without its type: these need a real type check;
- types that share a name (`Copy`, `Phase` inside several pages): they count as one, with the names of all of them.

    python3 check_missing_names.py [repo root]        exit 1 when something is found
"""
import os
import re
import sys
import time

FOLDERS = ("App", "Core", "CheinUI/Sources", "CheinUI/Tests", "CheinHost", "Tests/AppUnitTests", "Tests/CoreTests")
DECLARATION = re.compile(r"\b(enum|struct|class|actor|extension|protocol|typealias)\s+([A-Z]\w*(?:\.[A-Z]\w*)*)\b([^{\n=]*)")
NAME = re.compile(r"\b(?:let|var|func|case|class|struct|enum|actor|typealias)\s+`?([A-Za-z_]\w*)`?")
# `case a, b(Int), c` and `static let a = 1, b = 2`; also takes in call arguments, which only makes the check quieter.
LISTED = re.compile(r",\s*`?([A-Za-z_]\w*)`?")
# Types only this repository can declare, by prefix, and every way to declare one.
OURS = re.compile(r"(?<![\w.`])((?:L\d\d[A-Z]?|U3|Studio2|Chein|CY|Native|Reviewed|Release)[A-Z]\w*)\b")
ANY_TYPE = re.compile(r"\b(?:enum|struct|class|actor|protocol|typealias|macro|associatedtype|let|var|func|case)\s+`?([A-Z]\w*)")
USE = re.compile(r"(?<![\w.`])([A-Z]\w+)\.([a-z_]\w*)\b")
TEXT = re.compile(r'(#+)"(?:.|\n)*?"\1|"""(?:.|\n)*?"""|"(?:\\\((?:[^()]|\([^()]*\))*\)|\\.|[^"\\\n])*"|//[^\n]*|/\*(?:.|\n)*?\*/')
BUILT_IN = {"self", "init", "allCases", "none", "some", "hash", "description", "_printChanges"}
SAFE = set("""Sendable Equatable Hashable Codable Decodable Encodable CaseIterable Identifiable String Int Int8 UInt8 Int32
UInt32 Double Character Error Comparable CustomStringConvertible LocalizedError RawRepresentable CodingKey OptionSet View
ViewModifier Shape ButtonStyle ObservableObject Animatable""".split())
SYSTEM = set("""Activity Bundle Calendar Color Darwin Data Date Duration Edge Font Image Locale Product Task Text Transaction
URL Visibility""".split())


def without_text(source):
    """Comments and strings out, the code inside `\\(…)` kept, the line numbers unchanged."""
    def cut(match):
        found = match.group(0)
        code = " ".join(re.findall(r"\\\(((?:[^()]|\([^()]*\))*)\)", found)) if found.startswith('"') else ""
        return " " + code.replace("\n", " ") + " " + "\n" * found.count("\n")
    return TEXT.sub(cut, source)


def parents(head):
    """The names after the colon of `struct A: B, C<D>`."""
    head = re.split(r"\bwhere\b", head)[0]
    if ":" not in head:
        return set()
    names = re.sub(r"<[^<>]*>|@\w+|\bnonisolated\b|[()]", " ", head.split(":", 1)[1]).replace("&", ",").split(",")
    return {name.strip().split(".")[-1] for name in names if name.strip()}


def declarations(source):
    """(kind, type, names declared directly in the body, parents) of every type in cleaned source."""
    found, stack, waiting, last = [], [], None, 0
    heads = list(DECLARATION.finditer(source))
    position = 0
    for brace in re.finditer(r"[{}]", source):
        at = brace.start()
        if stack and stack[-1]:
            stack[-1][2].append(source[last:at])
        while position < len(heads) and heads[position].start() < at:
            waiting = heads[position]
            position += 1
        if brace.group(0) == "{":
            entry = None
            if waiting is not None and waiting.start() >= last:
                entry = [waiting.group(1), waiting.group(2).split(".")[-1], [], parents(source[waiting.start(3):at])]
                found.append(entry)
            stack.append(entry)
            waiting = None
        elif stack:
            stack.pop()
        last = brace.end()
    result = []
    for kind, name, parts, over in found:
        body = "\n".join(parts)
        result.append((kind, name, set(NAME.findall(body)) | set(LISTED.findall(body)), over))
    result += [("other", head.group(2), set(), set()) for head in heads if head.group(1) == "typealias"]
    result += [("other", name, set(), set()) for name in re.findall(r"<\s*([A-Z]\w*)\s*[:,>]", source)
               if re.search(r"\b(?:struct|class|enum|actor|func|init)\b[^\n{]*<[^>\n]*\b" + name + r"\b\s*[:,>]", source)]
    return result


def check_sources(sources, modules=frozenset()):
    """`sources`: {path: text}; `modules`: names after `import`. Returns [(path, line, "Type.name" or "Type")]."""
    kinds, names, over, uses, types, ours = {}, {}, {}, [], set(modules), []
    for path, text in sources.items():
        text = without_text(text)
        for kind, name, declared, above in declarations(text):
            kinds.setdefault(name, set()).add(kind)
            names.setdefault(name, set()).update(declared)
            over.setdefault(name, set()).update(above)
        types.update(ANY_TYPE.findall(text))
        for use in USE.finditer(text):
            uses.append((path, text, use))
        for use in OURS.finditer(text):
            ours.append((path, text, use))

    known = {}

    def all_names(name, seen):
        if name in seen:
            return set()
        seen.add(name)
        total = set(names[name])
        for parent in over[name] - SAFE:
            more = all_names(parent, seen) if parent in kinds and "other" not in kinds[parent] else None
            if more is None:
                return None
            total |= more
        return total

    found = [(path, text.count("\n", 0, use.start()) + 1, use.group(1)) for path, text, use in ours if use.group(1) not in types]
    for path, text, use in uses:
        name, member = use.groups()
        kind = kinds.get(name, set())
        if name in SYSTEM or member in BUILT_IN or "other" in kind or not kind & {"enum", "struct", "class", "actor"}:
            continue
        if name not in known:
            known[name] = all_names(name, set())
        if known[name] is not None and member not in known[name]:
            found.append((path, text.count("\n", 0, use.start()) + 1, f"{name}.{member}"))
    return sorted(set(found))


def main(root):
    start, sources = time.time(), {}
    for folder in FOLDERS:
        for at, _, files in os.walk(os.path.join(root, folder)):
            for file in files:
                if file.endswith(".swift"):
                    path = os.path.join(at, file)
                    with open(path, encoding="utf-8", errors="replace") as handle:
                        sources[os.path.relpath(path, root)] = handle.read()
    modules = {name for part in ("Sources", "Tests") for name in os.listdir(os.path.join(root, "CheinUI", part))}
    found = check_sources(sources, modules)
    for path, line, name in found:
        print(f"{path}:{line}: {name} is not declared")
    print(f"check_missing_names: {len(found)} finding(s) in {len(sources)} files, {time.time() - start:.1f}s")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))))
