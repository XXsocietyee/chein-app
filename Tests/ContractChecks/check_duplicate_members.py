#!/usr/bin/env python3
"""Find Swift members declared twice in the same type, before a Mac compiles anything.

A 10-minute Mac build once failed because one enum declared `static let notch` twice (a `Color` and a `CGFloat`).
`swiftc -parse` does not see that; this scan does, in seconds on Linux. It reports `file:line` for:

1. two stored or computed `let`/`var` with the same name, both `static`/`class` or both instance, in the same type of
   the same module: the type's own body and all its extensions (in any file of the module) count together;
2. two enum `case`s with the same full name (`a`, `a(_:)`, `a(x:)`) in one enum;
3. two functions or initialisers with the same signature: name, generics, labels, parameter types, `async`/`throws`,
   result type and `where` clause are all written the same. On 22 December 2026 two PRs each added
   `static func request(_ link: MiniProgramPageLink) -> CheinOpenRequest?` to one enum, and git merged both cleanly.

It stays silent on what Swift allows: a protocol requirement plus its default in an extension; private or fileprivate
members in different files; private types with the same name in different files; the same nested type name inside
different outer types; local variables inside functions, closures and accessors; declarations in different branches
of `#if` / `#else` (or under different `#if` conditions it cannot compare); extensions with different `where` clauses
or generic arguments; overloads (any difference in the signature as written); operators and subscripts; functions with
`@available` or `@_disfavoredOverload`, which may exist twice.

A module is one folder under CheinUI/Sources or CheinUI/Tests, one folder under Tests, or App, or Core.
Comments and string literals are ignored (the stripper of check_design_names.py is reused).

Usage: check_duplicate_members.py [ROOT] [--quiet]   (exit 1 when there is a finding)
"""
import argparse
import bisect
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_design_names import MODIFIERS, STMT_START, _TOKEN_RE, _ident, strip_swift  # noqa: E402

# (folder, depth): depth 0 = the folder is one module, 1 = each sub-folder is one module.
SCAN_DIRS = (("CheinUI/Sources", 1), ("CheinUI/Tests", 1), ("Tests", 1), ("App", 0), ("Core", 0))
TYPE_KW = {"enum", "struct", "class", "actor", "protocol"}
PRIVATE = {"private", "fileprivate"}
BODY_TOKENS = TYPE_KW | {"extension", "{", "}", "#if", "#elseif", "#else", "#endif"}
ACCESS = {"public", "open", "internal", "fileprivate", "private", "package"}


class TypeFrame:
    """A type body or an extension body."""
    __slots__ = ("kind", "name", "parent", "access", "where", "local", "pos", "_key")

    def __init__(self, kind, name, parent, access, where, local, pos):
        self.kind, self.name, self.parent, self.access = kind, name, parent, access
        self.where, self.local, self.pos = where, local, pos
        self._key = None

    def qualified(self):
        """Qualified name parts and the `where`/generic texts along the chain."""
        parts, wheres = list(self.name), [self.where]
        p = self.parent
        while p is not None:
            parts[:0] = p.name
            wheres.insert(0, p.where)
            p = p.parent
        return tuple(parts), tuple(w for w in wheres if w)

    def file_local(self):
        """True when this type (or an enclosing one) is private/fileprivate."""
        p = self
        while p is not None:
            if p.kind != "extension" and p.access in PRIVATE:
                return True
            p = p.parent
        return False


class Member:
    __slots__ = ("frame", "group", "label", "path", "line", "private", "cond")

    def __init__(self, frame, group, label, path, line, private, cond):
        self.frame, self.group, self.label, self.path = frame, group, label, path
        self.line, self.private, self.cond = line, private, cond


def _skip(toks, j, open_t, close_t):
    """j at open_t: index after the matching close_t."""
    depth, n = 0, len(toks)
    while j < n:
        t = toks[j][0]
        if t == open_t:
            depth += 1
        elif t == close_t:
            depth -= 1
            if depth == 0:
                return j + 1
        j += 1
    return j


def _modifiers(toks, i):
    """Modifiers written before toks[i] (`public static`, `nonisolated(unsafe) static`, `private(set)` -> 'set')."""
    mods = set()
    j = i - 1
    while j >= 0:
        t = toks[j][0]
        if t == ")":
            k = j
            depth = 0
            while k >= 0:
                if toks[k][0] == ")":
                    depth += 1
                elif toks[k][0] == "(":
                    depth -= 1
                    if depth == 0:
                        break
                k -= 1
            if k <= 0:
                break
            head = toks[k - 1][0]
            if head in MODIFIERS:
                if head in ACCESS:
                    mods.add(head + "(set)")  # setter access only: the getter keeps the default access
                else:
                    mods.add(head)
                j = k - 2
                continue
            if head.startswith("@"):
                j = k - 2
                continue
            break
        if t in MODIFIERS or t.startswith("@") or t == "\n":
            if t in MODIFIERS:
                mods.add(t)
            j -= 1
            continue
        break
    return mods


def _case_label(toks, j, end):
    """toks[j] is '(' of an enum case's associated values: the labels as `(a:_:)`."""
    labels, depth, start = [], 0, True
    k = j
    while k < end:
        t = toks[k][0]
        if t in "([<":
            depth += 1
            if depth == 1:
                k += 1
                start = True
                continue
        elif t in ")]>":
            depth -= 1
        elif depth == 1 and t == ",":
            start = True
            k += 1
            continue
        if depth == 1 and start and t != "\n":
            nm = _ident(t)
            nxt = toks[k + 1][0] if k + 1 < end else ""
            labels.append(nm + ":" if nm and nxt == ":" else "_:")
            start = False
        k += 1
    return "(" + "".join(labels) + ")"


def _signature(toks, i):
    """toks[i] is `func` or `init`: (index after the head, signature text, label for the message), or None when it cannot be read."""
    n = len(toks)
    j = i + 1
    name = "init"
    if toks[i][0] == "func":
        name = _ident(toks[j][0]) if j < n else ""
        if not name:
            return None  # an operator
        j += 1
    elif j < n and toks[j][0] in ("?", "!"):
        name += toks[j][0]
        j += 1
    generics = ""
    if j < n and toks[j][0] == "<":
        k = _skip(toks, j, "<", ">")
        generics = "".join(x[0] for x in toks[j:k] if x[0] != "\n")
        j = k
    if j >= n or toks[j][0] != "(":
        return None
    end = _skip(toks, j, "(", ")")
    params, current, depth = [], [], 0
    for tok, _ in toks[j + 1:end - 1]:
        if tok == "\n":
            continue
        if tok in "([{<":
            depth += 1
        elif tok in ")]}>":
            depth -= 1
        if tok == "," and depth == 0:
            params.append(current)
            current = []
        else:
            current.append(tok)
    if current:
        params.append(current)
    parts, labels = [], []
    for param in params:
        depth, colon, default = 0, None, len(param)
        for x, tok in enumerate(param):
            if tok in "([{<":
                depth += 1
            elif tok in ")]}>":
                depth -= 1
            elif depth == 0 and tok == ":" and colon is None:
                colon = x
            elif depth == 0 and tok == "=" and colon is not None:
                default = x
                break
        if not colon:
            return None
        names = [x for x in param[:colon] if not x.startswith("@")]
        labels.append(names[0] + ":")
        parts.append(names[0] + ":" + " ".join(param[colon + 1:default]))
    k, tail = end, []
    while k < n and toks[k][0] not in ("{", "}", ";"):
        if toks[k][0] == "\n":
            after = k + 1
            while after < n and toks[after][0] == "\n":
                after += 1
            goes_on = after < n and toks[after][0] in ("->", "where", "async", "throws", "rethrows")
            if not goes_on and not (tail and tail[-1] in ("->", "where", ",", "&")):
                break
        else:
            tail.append(toks[k][0])
        k += 1
    return k, f"{name}{generics}({', '.join(parts)}) {' '.join(tail)}", f"{name}({''.join(labels)})"


def _attributes(toks, i):
    """Names of the attributes written before toks[i], on the same or the lines above."""
    found = set()
    j = i - 1
    while j >= 0:
        t = toks[j][0]
        if t == ")":
            depth = 0
            while j >= 0:
                depth += (toks[j][0] == ")") - (toks[j][0] == "(")
                if depth == 0:
                    break
                j -= 1
        elif t.startswith("@"):
            found.add(t)
        elif t != "\n" and t not in MODIFIERS:
            break
        j -= 1
    return found


def parse_file(path, module, raw):
    text = strip_swift(raw)
    toks = [(m.group(), m.start()) for m in _TOKEN_RE.finditer(text)]
    newlines = [m.start() for m in re.finditer("\n", text)]

    def line_of(pos):
        return bisect.bisect_left(newlines, pos) + 1

    n = len(toks)
    frames = []          # TypeFrame or None ("other": function, accessor, closure, ...)
    parens = [0]         # paren/bracket depth per frame level
    conds = []           # open #if blocks: [pos, text, branch, saved frames, saved parens]
    members, frames_seen = [], []
    prev = None
    i = 0
    while i < n:
        t, pos = toks[i]
        if frames and frames[-1] is None and t not in BODY_TOKENS:
            prev = t  # inside a function, accessor or closure body: only braces, #if and local types matter
            i += 1
            continue
        if t in ("#if", "#elseif", "#else", "#endif"):
            eol = text.find("\n", pos)
            eol = len(text) if eol < 0 else eol
            if t == "#if":
                conds.append([pos, " ".join(text[pos + 3:eol].split()), 0, list(frames), list(parens)])
            elif conds:
                c = conds[-1]
                if t == "#endif":
                    conds.pop()
                else:
                    c[2] += 1
                    if t == "#elseif":
                        c[1] += " | " + " ".join(text[pos + 7:eol].split())
                    # Each branch starts from the state at `#if` (branches may open a body differently).
                    frames[:] = list(c[3])
                    parens[:] = list(c[4])
            while i < n and toks[i][0] != "\n":
                i += 1
            prev = "\n"
            continue
        if t == "{":
            frames.append(None)
            parens.append(0)
            prev = t
            i += 1
            continue
        if t == "}":
            if frames:
                frames.pop()
                parens.pop()
            prev = t
            i += 1
            continue
        if t in "([":
            parens[-1] += 1
        elif t in ")]":
            parens[-1] = max(0, parens[-1] - 1)
        after_dot = prev == "."
        nxt = toks[i + 1][0] if i + 1 < n else ""
        is_type_kw = t in TYPE_KW and not after_dot
        if t == "class" and (nxt in MODIFIERS or nxt in ("func", "var", "let", "subscript", "init")):
            is_type_kw = False
        if t == "actor" and (prev not in STMT_START and prev not in MODIFIERS):
            is_type_kw = False
        if (is_type_kw or (t == "extension" and not after_dot)) and _ident(nxt) and parens[-1] == 0:
            j = i + 1
            name = [_ident(nxt)]
            j += 1
            while t == "extension" and j + 1 < n and toks[j][0] == "." and _ident(toks[j + 1][0]):
                name.append(_ident(toks[j + 1][0]))
                j += 2
            generic = ""
            if j < n and toks[j][0] == "<":
                k = _skip(toks, j, "<", ">")
                if t == "extension":  # `extension Foo<Int>` is a constrained extension
                    generic = "".join(x[0] for x in toks[j:k])
                j = k
            where = []
            while j < n and toks[j][0] not in ("{", "}"):
                if where or toks[j][0] == "where":
                    if toks[j][0] != "\n":
                        where.append(toks[j][0])
                j += 1
            top = frames[-1] if frames else None
            local = bool(frames) and (top is None or top.local)
            parent = top if isinstance(top, TypeFrame) else None
            mods = _modifiers(toks, i)
            access = next((m for m in mods if m in ACCESS), "internal")
            fr = TypeFrame(t, name, parent, access, generic + " ".join(where), local, pos)
            frames_seen.append(fr)
            if j < n and toks[j][0] == "{":
                frames.append(fr)
                parens.append(0)
                prev = "{"
                i = j + 1
            else:
                prev = toks[j - 1][0]
                i = j
            continue
        top = frames[-1] if frames else None
        if isinstance(top, TypeFrame) and not after_dot and parens[-1] == 0:
            cond = tuple((c[0], c[1], c[2]) for c in conds)
            if t == "case" and top.kind == "enum" and _ident(nxt):
                j = i + 1
                while j < n:
                    nm = _ident(toks[j][0])
                    if not nm:
                        break
                    npos = toks[j][1]
                    j += 1
                    label = ""
                    if j < n and toks[j][0] == "(":
                        k = _skip(toks, j, "(", ")")
                        label = _case_label(toks, j, k)
                        j = k
                    members.append(Member(top, ("case", nm + label), f"case {nm}{label}", path, line_of(npos),
                                          False, cond))
                    if j < n and toks[j][0] == "=":
                        j += 1
                        while j < n and toks[j][0] not in (",", "\n", ";", "}"):
                            j += 1
                    while j < n and toks[j][0] == "\n":
                        j += 1
                    if j < n and toks[j][0] == ",":
                        j += 1
                        while j < n and toks[j][0] == "\n":
                            j += 1
                        continue
                    break
                prev = toks[j - 1][0]
                i = j
                continue
            if t == "func" or (t == "init" and nxt in ("(", "<", "?", "!")):
                signature = _signature(toks, i)
                if signature and not _attributes(toks, i) & {"@available", "@_disfavoredOverload"}:
                    mods = _modifiers(toks, i)
                    static = bool(mods & {"static", "class"})
                    private = bool(mods & PRIVATE) or (top.kind == "extension" and top.access in PRIVATE
                                                       and not mods & {"public", "open", "internal", "package"})
                    origin = "requirement" if top.kind == "protocol" else "member"
                    members.append(Member(top, ("function", static, origin, signature[1]),
                                          f"{'static ' if static else ''}func {signature[2]}".replace("func init", "init"),
                                          path, line_of(pos), private, cond))
                    prev = toks[signature[0] - 1][0]
                    i = signature[0]
                    continue
            if t in ("let", "var") and _ident(nxt):
                mods = _modifiers(toks, i)
                static = bool(mods & {"static", "class"})
                private = bool(mods & PRIVATE) or (top.kind == "extension" and top.access in PRIVATE
                                                   and not mods & {"public", "open", "internal", "package"})
                origin = "requirement" if top.kind == "protocol" else "member"
                kw = ("static " if static else "") + t
                names = [(nxt, toks[i + 1][1])]
                # `let a = 1, b = 2`: further names after commas on the same statement.
                j, depth = i + 2, 0
                while j < n and toks[j][0] not in ("\n", ";", "{", "}"):
                    u = toks[j][0]
                    if u in "([<":
                        depth += 1
                    elif u in ")]>":
                        depth -= 1
                    elif depth == 0 and u == "," and j + 1 < n and _ident(toks[j + 1][0]):
                        names.append((toks[j + 1][0], toks[j + 1][1]))
                    j += 1
                for raw_nm, npos in names:
                    nm = _ident(raw_nm)
                    members.append(Member(top, ("property", static, origin, nm), f"{kw} {nm}", path,
                                          line_of(npos), private, cond))
                prev = nxt
                i += 2
                continue
        prev = t
        i += 1

    # A private type (or one nested in it) is file-local, and so is an extension of it in this file.
    local_parts = {fr.qualified()[0] for fr in frames_seen if fr.kind != "extension" and fr.file_local()}
    file_local = {}
    for fr in frames_seen:  # source order: a parent comes before its children
        q = fr.qualified()
        file_local[id(fr)] = ((fr.parent is not None and file_local[id(fr.parent)]) or
                              (fr.kind != "extension" and fr.access in PRIVATE) or
                              (fr.kind == "extension" and q[0] in local_parts))
        if fr.local:
            fr._key = (module, path, fr.pos)
        else:
            fr._key = (module, path if file_local[id(fr)] else None, q)
    return members


def _cond_compatible(a, b):
    """Can both declarations be compiled together? Same file: compare #if blocks; else compare #if texts."""
    if a.path == b.path:
        pa, pb = a.cond, b.cond
    else:
        pa = tuple(c[1:] for c in a.cond)
        pb = tuple(c[1:] for c in b.cond)
    if not pa or not pb:
        return True
    short, long_ = (pa, pb) if len(pa) <= len(pb) else (pb, pa)
    return long_[:len(short)] == short  # otherwise different branches, or conditions the scan cannot compare


def module_of(rel):
    parts = rel.split("/")
    for folder, depth in SCAN_DIRS:
        fp = folder.split("/")
        if parts[:len(fp)] == fp:
            return "/".join(parts[:len(fp) + depth])
    return None


def swift_files(root):
    for folder, _ in SCAN_DIRS:
        base = os.path.join(root, folder)
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames.sort()
            for fn in sorted(filenames):
                if fn.endswith(".swift"):
                    full = os.path.join(dirpath, fn)
                    yield os.path.relpath(full, root).replace(os.sep, "/"), full


def check_sources(sources):
    """sources: iterable of (relative path, text). Returns sorted findings (path, line, message)."""
    groups = {}
    for rel, raw in sources:
        module = module_of(rel)
        if module is None:
            continue
        for m in parse_file(rel, module, raw):
            groups.setdefault((m.frame._key, m.group), []).append(m)
    findings = []
    for (key, _), ms in groups.items():
        if len(ms) < 2:
            continue
        ms.sort(key=lambda m: (m.path, m.line))
        reported = set()
        for j in range(1, len(ms)):
            b = ms[j]
            for a in ms[:j]:
                if (a.path == b.path or not (a.private or b.private)) and _cond_compatible(a, b):
                    if id(b) not in reported:
                        reported.add(id(b))
                        type_name = ".".join(b.frame.qualified()[0])
                        where = (f" {b.frame.where}" if b.frame.where else "")
                        findings.append((b.path, b.line, f"'{b.label}' is declared twice in {type_name}{where} "
                                                         f"(module {key[0]}); first at {a.path}:{a.line}"))
                    break
    return sorted(findings)


def check(root):
    def gen():
        for rel, full in swift_files(root):
            with open(full, encoding="utf-8", errors="replace") as fh:
                yield rel, fh.read()
    return check_sources(gen())


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("root", nargs="?", default=os.path.dirname(os.path.dirname(os.path.dirname(
        os.path.abspath(__file__)))))
    parser.add_argument("--quiet", action="store_true", help="print findings only")
    args = parser.parse_args()
    started = time.monotonic()
    findings = check(args.root)
    for path, line, msg in findings:
        print(f"{path}:{line}: {msg}")
    if not args.quiet:
        print(f"check_duplicate_members: {len(findings)} finding(s) in {time.monotonic() - started:.1f}s",
              file=sys.stderr)
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
