#!/usr/bin/env python3
"""Find uses of design-system names that no source declares, before a Mac compiles anything.

A 33-minute Mac build once failed on `.font(.chein(.headline))`: `CheinTextStyle` has no `headline`. This scan finds
that class of typo in seconds on Linux. It reports `file:line` for:

1. `.chein(.x)` and `CheinTextStyle = .x` where `x` is not a member of `CheinTextStyle`;
2. `style: .x` in a call of `Text(...)` or of a view whose `style` (stored property or init parameter) is always a
   `CheinTextStyle` (the lane text views `L01Text`, `L13Text`, ...). `Text` also accepts its own `Text.DateStyle`;
3. `Type.member` where `Type` is a public enum, struct, class or actor named `Chein*` declared in
   `CheinUI/Sources/CheinDesign`, `CheinAssets` or `CheinRoute`, and `member` is declared neither in the type, in an
   extension anywhere, in a protocol or class it inherits, nor synthesised (`init`, `self`, `Type`, `allCases`,
   `rawValue`, ...). Nested type chains (`CheinPalette.Side.player`) are followed.

Names resolve the way Swift resolves them: a declaration in the same file wins (`private enum CheinColor`,
`private typealias CheinColor = L18TpmInk`), then one in the same module, then the public one. Comments and string
literals are ignored; code inside string interpolation is checked. Anything the scan cannot resolve (a type that
inherits from an SDK protocol or class, an attached macro, an ambiguous name, a complex expression) stays silent:
no false alarm matters more than catching everything.

Usage: check_design_names.py [ROOT] [--quiet]   (exit 1 when there is a finding)
"""
import argparse
import os
import re
import sys
import time

SCAN_DIRS = ("CheinUI/Sources", "App", "CheinHost")
# Declarations only (never reported): modules the scanned code imports that may declare competing names.
INDEX_ONLY_DIRS = ("Core",)
DESIGN_MODULES = ("CheinDesign", "CheinAssets", "CheinRoute")
TEXT_STYLE = "CheinTextStyle"
DATE_STYLES = {"date", "time", "relative", "offset", "timer"}
ALWAYS = {"self", "Type", "Protocol", "init"}

# Protocols and raw types whose members are known; any other SDK conformance makes a type "open" (silent).
KNOWN_INHERIT = {
    "Sendable": set(), "AnyObject": set(), "Equatable": set(), "Hashable": {"hashValue", "hash"},
    "Comparable": set(), "CaseIterable": {"allCases", "AllCases"}, "Identifiable": {"id", "ID"},
    "Codable": {"encode"}, "Encodable": {"encode"}, "Decodable": set(),
    "Error": {"localizedDescription"}, "CustomStringConvertible": {"description"},
    "CustomDebugStringConvertible": {"debugDescription"},
}
for _raw in ("String", "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32", "UInt64",
             "Double", "Float", "CGFloat", "Character"):
    KNOWN_INHERIT[_raw] = {"rawValue", "RawValue"}
KNOWN_INHERIT["RawRepresentable"] = {"rawValue", "RawValue"}
# SwiftUI / Combine protocols: what a caller can name on the conforming type (plus any `_`-prefixed SDK member).
KNOWN_INHERIT.update({
    "View": {"body", "Body"}, "ViewModifier": {"body", "Body", "Content"},
    "ButtonStyle": {"makeBody", "Body", "Configuration"}, "PrimitiveButtonStyle": {"makeBody", "Body", "Configuration"},
    "ToggleStyle": {"makeBody", "Body", "Configuration"}, "LabelStyle": {"makeBody", "Body", "Configuration"},
    "PreferenceKey": {"defaultValue", "reduce", "Value"}, "EnvironmentKey": {"defaultValue", "Value"},
    "ObservableObject": {"objectWillChange", "ObjectWillChangePublisher"},
})
UNDERSCORE_OK = {"View", "ViewModifier", "ButtonStyle", "PrimitiveButtonStyle", "ToggleStyle", "LabelStyle",
                 "PreferenceKey", "EnvironmentKey", "ObservableObject"}
# Attributes that never add members a caller could name.
KNOWN_ATTRS = {"MainActor", "frozen", "available", "preconcurrency", "usableFromInline", "unchecked", "Sendable",
               "Observable", "_spi", "objc", "nonobjc", "propertyWrapper", "resultBuilder", "testable",
               "_exported", "_implementationOnly"}
OBSERVABLE_MEMBERS = {"_$observationRegistrar", "access", "withMutation", "shouldNotifyObservers"}
TYPE_KW = {"enum", "struct", "class", "actor", "protocol"}
MODIFIERS = {"public", "open", "internal", "fileprivate", "private", "final", "static", "class", "override",
             "indirect", "nonisolated", "mutating", "nonmutating", "lazy", "weak", "unowned", "dynamic",
             "required", "convenience", "optional", "package", "consuming", "borrowing", "distributed"}
STMT_START = {"\n", "{", "}", ";", None}


# ---------------------------------------------------------------------------------------------------------------
# 1. Strip comments and string literals (keeping newlines, quote marks and interpolated code).
# ---------------------------------------------------------------------------------------------------------------
_CODE_RE = re.compile(r'//|/\*|#*"""|#*"')
_CODE_PAREN_RE = re.compile(r'//|/\*|#*"""|#*"|[()]')
_BLOCK_RE = re.compile(r'/\*|\*/')
_STRING_RES = {}


def _string_re(hashes, multi):
    key = (hashes, multi)
    if key not in _STRING_RES:
        h = "#" * hashes
        close = '"""' + h if multi else '"' + h
        alts = [r'\\' + h + r'\(', r'\\' + h + r'.', re.escape(close)]
        if not multi:
            alts.append(r'\n')
        _STRING_RES[key] = (re.compile("|".join(alts), re.S), close)
    return _STRING_RES[key]


def _blank(s):
    return re.sub(r"[^\n]", " ", s)


def strip_swift(src):
    out = []
    i, n = 0, len(src)
    stack = []  # ("code", paren_depth) for interpolation frames, ("str", hashes, multi) for strings
    while i < n:
        top = stack[-1] if stack else None
        if top is None or top[0] == "code":
            m = (_CODE_PAREN_RE if top else _CODE_RE).search(src, i)
            if not m:
                out.append(src[i:])
                break
            out.append(src[i:m.start()])
            tok = m.group()
            if tok == "//":
                end = src.find("\n", m.end())
                end = n if end < 0 else end
                out.append(_blank(src[m.start():end]))
                i = end
            elif tok == "/*":
                depth, j = 1, m.end()
                while depth and j < n:
                    b = _BLOCK_RE.search(src, j)
                    if not b:
                        j = n
                        break
                    depth += 1 if b.group() == "/*" else -1
                    j = b.end()
                out.append(_blank(src[m.start():j]))
                i = j
            elif tok == "(":
                stack[-1] = ("code", top[1] + 1)
                out.append(tok)
                i = m.end()
            elif tok == ")":
                if top[1] == 0:
                    stack.pop()  # end of interpolation, back in the string
                else:
                    stack[-1] = ("code", top[1] - 1)
                out.append(tok)
                i = m.end()
            else:
                hashes = len(tok) - len(tok.lstrip("#"))
                multi = tok.endswith('"""')
                out.append(" " * hashes + ('"""' if multi else '"'))
                stack.append(("str", hashes, multi))
                i = m.end()
        else:
            _, hashes, multi = top
            rx, close = _string_re(hashes, multi)
            m = rx.search(src, i)
            if not m:
                out.append(_blank(src[i:]))
                break
            out.append(_blank(src[i:m.start()]))
            tok = m.group()
            if tok == close or tok == "\n":
                stack.pop()
                out.append(("\"\"\"" if multi else '"') + " " * hashes if tok != "\n" else "\n")
            elif tok.endswith("(") and len(tok) == hashes + 2:
                out.append(" " * (len(tok) - 1) + "(")
                stack.append(("code", 0))
            else:
                out.append(_blank(tok))
            i = m.end()
    return "".join(out)


# ---------------------------------------------------------------------------------------------------------------
# 2. Declarations.
# ---------------------------------------------------------------------------------------------------------------
_TOKEN_RE = re.compile(r"`[^`\n]*`|[A-Za-z_][A-Za-z_0-9]*|@[A-Za-z_]\w*|#\w+|->|\n|[{}()\[\]<>,:;=.&?~!]")
_QUICK_DECL_RE = re.compile(r"(?<![\w.])(enum|struct|class|actor|protocol|typealias|extension)\s+([A-Za-z_]\w*)")
_IMPORT_RE = re.compile(r"^[ \t]*(?:@\w+[ \t]+)*import[ \t]+(?:(?:class|struct|enum|func|var|protocol)[ \t]+)?(\w+)",
                        re.M)


class Decl:
    __slots__ = ("name", "kind", "src", "access", "parent", "file_scope", "members", "nested", "inherits",
                 "attrs", "alias", "styles", "exts", "_members", "_open")

    def __init__(self, name, kind, src, access, parent, file_scope):
        self.name, self.kind, self.src, self.access = name, kind, src, access
        self.parent, self.file_scope = parent, file_scope
        self.members, self.nested, self.inherits, self.attrs = set(), [], [], []
        self.alias, self.styles, self.exts = None, [], []
        self._members = self._open = None


class Ext:
    __slots__ = ("target", "src", "members", "nested", "inherits", "attrs", "styles")

    def __init__(self, target, src):
        self.target, self.src = target, src
        self.members, self.nested, self.inherits, self.attrs, self.styles = set(), [], [], [], []


class Source:
    __slots__ = ("path", "module", "text", "decls", "exts", "parsed", "newlines", "report")

    def __init__(self, path, module, text, report):
        self.path, self.module, self.text, self.report = path, module, text, report
        self.decls, self.exts, self.parsed, self.newlines = [], [], False, None

    def line(self, pos):
        if self.newlines is None:
            self.newlines = [m.start() for m in re.finditer("\n", self.text)]
        lo, hi = 0, len(self.newlines)
        while lo < hi:
            mid = (lo + hi) // 2
            if self.newlines[mid] < pos:
                lo = mid + 1
            else:
                hi = mid
        return lo + 1


def _ident(tok):
    if tok and tok[0] == "`":
        return tok[1:-1]
    if tok and (tok[0].isalpha() or tok[0] == "_"):
        return tok
    return None


def _type_text(toks):
    return "".join(t for t in toks if t != "\n").strip()


def _split_inherits(toks):
    """`: A, B<C>, @unchecked Sendable, any P & Q` -> ['A', 'B', '@unchecked', 'Sendable', ...] (names only)."""
    names, depth, cur = [], 0, []
    for t in toks + [","]:
        if t in "<([":
            depth += 1
        elif t in ">)]":
            depth -= 1
        if depth == 0 and t in (",", "&"):
            parts = [p for p in cur if p != "\n"]
            if parts:
                names.append(parts)
            cur = []
        elif depth == 0 or t not in "<>":
            if depth == 0:
                cur.append(t)
    out = []
    for parts in names:
        attrs = [p[1:] for p in parts if p.startswith("@")]
        rest = [p for p in parts if not p.startswith("@") and p not in ("any", "some", "~")]
        out.append(("".join(rest), attrs))
    return out


def parse(src):
    """Brace-tracking parse of one stripped file: type declarations, extensions and their direct members."""
    if src.parsed:
        return
    src.parsed = True
    toks = _TOKEN_RE.findall(src.text)
    n = len(toks)
    frames = []  # each: ("type", Decl|Ext) or ("other", None)
    attrs = []
    prev = None
    i = 0

    def owner():
        return frames[-1][1] if frames and frames[-1][0] == "type" else None

    def in_body():
        return frames and frames[-1][0] == "type"

    def access_of(start):
        j = start - 1
        while j >= 0 and toks[j] in MODIFIERS:
            if toks[j] in ("public", "open", "private", "fileprivate", "internal", "package"):
                return toks[j]
            j -= 1
        return "internal"

    def skip_group(j, open_t, close_t):
        depth = 0
        while j < n:
            if toks[j] == open_t:
                depth += 1
            elif toks[j] == close_t:
                depth -= 1
                if depth == 0:
                    return j + 1
            j += 1
        return j

    def params_style(j):
        """j at '(' of an init: record the type of a parameter labelled `style`."""
        end = skip_group(j, "(", ")")
        depth, k, found = 0, j, []
        while k < end:
            t = toks[k]
            if t in "([<":
                depth += 1
            elif t in ")]>":
                depth -= 1
            elif depth == 1 and t == "style" and toks[k - 1] in ("(", ",", "\n") and k + 1 < end:
                m = k + 1
                if toks[m] == ":" or (_ident(toks[m]) and m + 1 < end and toks[m + 1] == ":"):
                    m = m + 1 if toks[m] == ":" else m + 2
                    d2, ty = 0, []
                    while m < end:
                        u = toks[m]
                        if u in "([<":
                            d2 += 1
                        elif u in ")]>":
                            if d2 == 0:
                                break
                            d2 -= 1
                        elif d2 == 0 and u in (",", "="):
                            break
                        ty.append(u)
                        m += 1
                    found.append(_type_text(ty))
            k += 1
        return found, end

    while i < n:
        t = toks[i]
        if t == "{":
            frames.append(("other", None))
            prev = t
            i += 1
            continue
        if t == "}":
            if frames:
                frames.pop()
            attrs = []
            prev = t
            i += 1
            continue
        if t.startswith("@"):
            attrs.append(t[1:])
            if i + 1 < n and toks[i + 1] == "(":
                i = skip_group(i + 1, "(", ")")
            else:
                i += 1
            continue
        after_dot = prev == "."
        is_type_kw = t in TYPE_KW and not after_dot
        if t == "class" and i + 1 < n and (toks[i + 1] in MODIFIERS or toks[i + 1] in
                                           ("func", "var", "let", "subscript", "init")):
            is_type_kw = False
        if t == "actor" and (prev not in STMT_START and prev not in MODIFIERS or not _ident(toks[i + 1] if i + 1 < n
                                                                                              else "")):
            is_type_kw = False
        if (is_type_kw or (t == "extension" and not after_dot)) and i + 1 < n and _ident(toks[i + 1]):
            # Header: name, generic params, inheritance list, then '{'.
            j = i + 1
            name_parts = [_ident(toks[j])]
            j += 1
            while t == "extension" and j + 1 < n and toks[j] == "." and _ident(toks[j + 1]):
                name_parts.append(_ident(toks[j + 1]))
                j += 2
            if j < n and toks[j] == "<":
                j = skip_group(j, "<", ">")
            inh = []
            if j < n and toks[j] == ":":
                j += 1
                k = j
                depth = 0
                while k < n and not (depth == 0 and toks[k] in ("{", "where")):
                    if toks[k] in "<([":
                        depth += 1
                    elif toks[k] in ">)]":
                        depth -= 1
                    k += 1
                inh = _split_inherits(toks[j:k])
                j = k
            while j < n and toks[j] != "{" and toks[j] != "}":
                j += 1
            par = owner() if in_body() else None
            if t == "extension":
                obj = Ext(name_parts, src)
                src.exts.append(obj)
            else:
                obj = Decl(name_parts[0], t, src, access_of(i), par, not frames)
                src.decls.append(obj)
                if par is not None:
                    par.nested.append(obj)
            obj.attrs = attrs
            for nm, at in inh:
                obj.inherits.append(nm)
                obj.attrs = obj.attrs + at
            attrs = []
            if j < n and toks[j] == "{":
                frames.append(("type", obj))
                prev = "{"
                i = j + 1
            else:
                i = j
            continue
        if in_body() and not after_dot:
            body = frames[-1][1]
            if t == "case" and i + 1 < n and _ident(toks[i + 1]):
                j = i + 1
                while j < n:
                    nm = _ident(toks[j])
                    if not nm:
                        break
                    body.members.add(nm)
                    j += 1
                    if j < n and toks[j] == "(":
                        j = skip_group(j, "(", ")")
                    if j < n and toks[j] == "=":
                        j += 1
                        while j < n and toks[j] not in (",", "\n", ";", "}"):
                            j += 1
                    while j < n and toks[j] == "\n":
                        j += 1
                    if j < n and toks[j] == ",":
                        j += 1
                        while j < n and toks[j] == "\n":
                            j += 1
                        continue
                    break
                attrs = []
                prev = toks[j - 1]
                i = j
                continue
            if t in ("let", "var") and i + 1 < n and _ident(toks[i + 1]):
                nm = _ident(toks[i + 1])
                body.members.add(nm)
                j = i + 2
                if nm == "style" and j < n and toks[j] == ":":
                    k, d2, ty = j + 1, 0, []
                    while k < n:
                        u = toks[k]
                        if u in "([<":
                            d2 += 1
                        elif u in ")]>":
                            d2 -= 1
                        elif d2 == 0 and u in ("=", "\n", "{", ";", ","):
                            break
                        ty.append(u)
                        k += 1
                    body.styles.append(_type_text(ty))
                # `let a = 1, b = 2`: further names after commas on the same statement.
                depth = 0
                while j < n and toks[j] not in ("\n", ";", "{", "}"):
                    if toks[j] in "([<":
                        depth += 1
                    elif toks[j] in ")]>":
                        depth -= 1
                    elif depth == 0 and toks[j] == "," and j + 1 < n and _ident(toks[j + 1]):
                        body.members.add(_ident(toks[j + 1]))
                    j += 1
                attrs = []
                prev = toks[i + 1]
                i += 2
                continue
            if t == "func" and i + 1 < n:
                nm = _ident(toks[i + 1])
                if nm:
                    body.members.add(nm)
                attrs = []
                prev = t
                i += 2
                continue
            if t in ("typealias", "associatedtype") and i + 1 < n and _ident(toks[i + 1]):
                nm = _ident(toks[i + 1])
                body.members.add(nm)
                d = Decl(nm, t, src, access_of(i), body, False)
                j = i + 2
                if j < n and toks[j] == "<":
                    j = skip_group(j, "<", ">")
                if t == "typealias" and j < n and toks[j] == "=":
                    k = j + 1
                    while k < n and toks[k] not in ("\n", ";", "}", "{"):
                        k += 1
                    d.alias = _type_text(toks[j + 1:k])
                    j = k
                body.nested.append(d)
                src.decls.append(d)
                attrs = []
                prev = toks[j - 1]
                i = j
                continue
            if t in ("init", "subscript"):
                body.members.add(t)
                j = i + 1
                if j < n and toks[j] in ("?", "!"):
                    j += 1
                if j < n and toks[j] == "<":
                    j = skip_group(j, "<", ">")
                if t == "init" and j < n and toks[j] == "(":
                    found, j = params_style(j)
                    body.styles.extend(found)
                attrs = []
                prev = toks[j - 1]
                i = j
                continue
        if t == "typealias" and not after_dot and i + 1 < n and _ident(toks[i + 1]):
            # File-scope or local typealias.
            d = Decl(_ident(toks[i + 1]), "typealias", src, access_of(i), None, not frames)
            j = i + 2
            if j < n and toks[j] == "<":
                j = skip_group(j, "<", ">")
            if j < n and toks[j] == "=":
                k = j + 1
                while k < n and toks[k] not in ("\n", ";", "}", "{"):
                    k += 1
                d.alias = _type_text(toks[j + 1:k])
                j = k
            src.decls.append(d)
            attrs = []
            prev = toks[j - 1]
            i = j
            continue
        if t in ("let", "var", "func", "case", "init", "import", "return"):
            attrs = []
        prev = t
        i += 1


class Index:
    def __init__(self, root):
        self.root = root
        self.sources = []
        self.by_name = {}  # name -> [Source] declaring or extending it (quick regex index)
        self.module_names = {}  # module -> set of names declared at any scope (quick index)
        self.modules = {}  # module -> [Source]
        for base, report in [(d, True) for d in SCAN_DIRS] + [(d, False) for d in INDEX_ONLY_DIRS]:
            top = os.path.join(root, base)
            for dirpath, dirnames, filenames in os.walk(top):
                dirnames[:] = sorted(d for d in dirnames if not d.startswith(".") and d != "build")
                for fn in sorted(filenames):
                    if not fn.endswith(".swift"):
                        continue
                    path = os.path.join(dirpath, fn)
                    rel = os.path.relpath(path, root).replace(os.sep, "/")
                    if rel.startswith("CheinUI/Sources/"):
                        module = rel.split("/")[2]
                    else:
                        module = base
                    with open(path, encoding="utf-8", errors="replace") as handle:
                        text = strip_swift(handle.read())
                    s = Source(rel, module, text, report)
                    self.sources.append(s)
                    self.modules.setdefault(module, []).append(s)
                    names = self.module_names.setdefault(module, set())
                    for m in _QUICK_DECL_RE.finditer(text):
                        self.by_name.setdefault(m.group(2), []).append(s)
                        if m.group(1) != "extension":
                            names.add(m.group(2))
        self._resolve_cache = {}
        self._ext_done = set()

    # -- lookup -------------------------------------------------------------------------------------------------
    def decls_named(self, name):
        out = []
        for s in self.by_name.get(name, ()):
            parse(s)
        for s in dict.fromkeys(self.by_name.get(name, ())):
            out.extend(d for d in s.decls if d.name == name and d.parent is None)
        return out

    def resolve(self, name, src, depth=0):
        """Top-level name as seen from `src` -> list of type Decls (aliases followed), or None if unresolvable."""
        key = (name, src.path)
        if key in self._resolve_cache:
            return self._resolve_cache[key]
        self._resolve_cache[key] = None  # cycle guard
        result = self._resolve(name, src, depth)
        self._resolve_cache[key] = result
        return result

    def _resolve(self, name, src, depth):
        if depth > 8:
            return None
        cands = self.decls_named(name)
        parse(src)
        # Same file: top-level, local (function-scope) and nested declarations all count (union = permissive).
        local = [d for d in cands if d.src is src] + [d for d in src.decls if d.name == name and d.parent is not None]
        if local and any(d.file_scope for d in local):
            chosen = local
        else:
            same = [d for d in cands if d.src is not src and d.src.module == src.module
                    and d.access not in ("private", "fileprivate") and d.file_scope]
            if same:
                chosen = local + same
            else:
                public = [d for d in cands if d.src.module != src.module and d.access in ("public", "open")
                          and d.file_scope]
                if len({d.src.module for d in public}) > 1:
                    return None
                chosen = local + public
        if not chosen:
            return None
        out = []
        for d in chosen:
            if d.kind == "typealias":
                target = self.resolve_path(d.alias, d.src, depth + 1) if d.alias else None
                if target is None:
                    return None
                out.extend(target)
            else:
                out.append(d)
        return out

    def resolve_path(self, text, src, depth=0):
        if not re.fullmatch(r"[A-Za-z_]\w*(\.[A-Za-z_]\w*)*", text or ""):
            return None
        parts = text.split(".")
        decls = self.resolve(parts[0], src, depth)
        for p in parts[1:]:
            if decls is None:
                return None
            decls = self.nested(decls, p, depth)
        return decls

    def nested(self, decls, name, depth=0):
        out = []
        for d in decls:
            self.attach_exts(d)
            for holder in [d] + d.exts:
                for nd in holder.nested:
                    if nd.name == name:
                        if nd.kind == "typealias":
                            if not nd.alias:
                                return None
                            r = self.resolve_path(nd.alias, nd.src, depth + 1)
                            if r is None:
                                return None
                            out.extend(r)
                        else:
                            out.append(nd)
        return out or None

    def attach_exts(self, d):
        """Find every extension of `d` (by its outermost name, resolved from the extension's own file)."""
        if id(d) in self._ext_done:
            return
        self._ext_done.add(id(d))
        chain = []
        p = d
        while p is not None:
            if isinstance(p, Ext):
                chain = p.target + chain
                break
            chain.insert(0, p.name)
            p = p.parent
        if d.kind == "typealias":
            return
        for s in dict.fromkeys(self.by_name.get(chain[0], ())):
            parse(s)
            for e in s.exts:
                if e.target != chain:
                    continue
                r = self.resolve_path(".".join(e.target), s)
                if r and any(x is d for x in r):
                    d.exts.append(e)

    def members(self, d, seen=None):
        """(names, open) for one type declaration."""
        if d._members is not None:
            return d._members, d._open
        seen = set() if seen is None else seen
        if id(d) in seen:
            return set(), True
        seen.add(id(d))
        self.attach_exts(d)
        names = set(ALWAYS)
        is_open = False
        for holder in [d] + d.exts:
            names |= holder.members
            names |= {nd.name for nd in holder.nested}
            for a in holder.attrs:
                if a == "Observable":
                    names |= OBSERVABLE_MEMBERS
                elif a not in KNOWN_ATTRS:
                    is_open = True
            for inh in holder.inherits:
                if inh in KNOWN_INHERIT:
                    names |= KNOWN_INHERIT[inh]
                    if inh in UNDERSCORE_OK:
                        names.add("_*")
                    continue
                r = self.resolve_path(inh, holder.src)
                if not r:
                    is_open = True
                    continue
                for base in r:
                    bn, bo = self.members(base, seen)
                    names |= bn
                    is_open = is_open or bo
        if d.kind in ("enum",) and any(i in KNOWN_INHERIT and "rawValue" in KNOWN_INHERIT[i] for h in [d] + d.exts
                                       for i in h.inherits):
            names.add("init")
        d._members, d._open = names, is_open
        return names, is_open


# ---------------------------------------------------------------------------------------------------------------
# 3. Use sites.
# ---------------------------------------------------------------------------------------------------------------
_CHEIN_CALL_RE = re.compile(r"(?<![\w])\.chein\(\s*\.([A-Za-z_]\w*)\s*(?=[,)])")
_CHEIN_DECL_RE = re.compile(r"(?<![\w.])(?:func|case)[ \t]+chein\s*(?:<[^>\n]*>)?\(\s*(?:_\s+\w+\s*:)?\s*([^,)=\n]*)")
_STYLE_DEFAULT_RE = re.compile(r"(?<![\w.])" + TEXT_STYLE + r"\s*\??\s*(?<![=!<>])=(?!=)\s*\.([A-Za-z_]\w*)\s*(?=[,)\n;])")
_STYLE_ARG_RE = re.compile(r"(?:^|[(,])\s*style\s*:\s*\.([A-Za-z_]\w*)\s*$")


_BRACKET_RE = re.compile(r"[()\[\]{}]")
_ARG_RE = re.compile(r"[()\[\]{},]")


def _find_close(text, start):
    """start at '(' -> index of the matching ')', or -1."""
    depth = 0
    for m in _BRACKET_RE.finditer(text, start):
        c = m.group()
        if c in "([{":
            depth += 1
        else:
            depth -= 1
            if depth == 0:
                return m.start() if c == ")" else -1
    return -1


def _top_level_args(text, open_pos, close_pos):
    """Yield (arg_text, arg_start) for the arguments at depth 1 of a call."""
    depth, start = 0, open_pos + 1
    for m in _ARG_RE.finditer(text, open_pos + 1, close_pos):
        c = m.group()
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif depth == 0:
            yield text[start:m.start()], start
            start = m.end()
    yield text[start:close_pos], start


def check(root):
    idx = Index(root)
    findings = []

    def text_style_members(src):
        r = idx.resolve(TEXT_STYLE, src)
        if not r:
            return None
        names, is_open = set(), False
        for d in r:
            nm, op = idx.members(d)
            names |= nm
            is_open = is_open or op
        return None if is_open else names

    # Rule 1 needs every `chein(` overload to take a CheinTextStyle first.
    chein_ok = {}
    for s in idx.sources:
        for m in _CHEIN_DECL_RE.finditer(s.text):
            ty = m.group(1).strip().rstrip("?")
            if ty != TEXT_STYLE:
                chein_ok[s.module] = False
                chein_ok["*"] = False

    # Trigger names for rule 3: public Chein* enums/structs/classes/actors declared in the design modules.
    triggers = {}
    for mod in DESIGN_MODULES:
        for s in idx.modules.get(mod, ()):
            if any(n.startswith("Chein") for n in idx.module_names.get(mod, ())):
                parse(s)
            for d in s.decls:
                if (d.file_scope and d.name.startswith("Chein") and d.kind in ("enum", "struct", "class", "actor")
                        and d.access in ("public", "open")):
                    triggers.setdefault(d.name, []).append(d)
    trigger_re = re.compile(r"(?<![\w.$\\])(" + "|".join(sorted(map(re.escape, triggers), key=len, reverse=True))
                            + r")[ \t]*\.[ \t]*(`?[A-Za-z_]\w*`?)") if triggers else None

    # Rule 2 candidates: types whose `style` is declared as a CheinTextStyle somewhere.
    style_types = set()
    for s in idx.sources:
        if re.search(r"\bstyle\s*:\s*" + TEXT_STYLE + r"\b", s.text):
            parse(s)
            for d in s.decls:
                if TEXT_STYLE in d.styles and d.kind in ("struct", "class", "enum", "actor"):
                    style_types.add(d.name)
    call_re = re.compile(r"(?<![\w.])(" + "|".join(sorted(style_types | {"Text"}, key=len, reverse=True))
                         + r")\s*\(")

    text_ok = {}

    def text_module_ok(module):
        for s in idx.modules.get(module, ()):
            if re.search(r"(?<![\w.])(?:extension|struct|class|enum|typealias)\s+(?:SwiftUI\.)?Text\b", s.text):
                parse(s)
                for e in s.exts:
                    if e.target in (["Text"], ["SwiftUI", "Text"]) and e.styles:
                        if any(t.rstrip("?") != TEXT_STYLE for t in e.styles):
                            return False
                if any(d.name == "Text" for d in s.decls):
                    return False
        return True

    def call_allowed(name, src):
        """Allowed `.x` for `style:` in a call of `name`, or None when any `style` is not a CheinTextStyle."""
        base = text_style_members(src)
        if base is None:
            return None
        if name == "Text":
            # SwiftUI's Text(date, style: Text.DateStyle); give up where a module adds its own Text inits.
            if src.module not in text_ok:
                text_ok[src.module] = text_module_ok(src.module)
            return base | DATE_STYLES if text_ok[src.module] else None
        decls = idx.resolve(name, src)
        if not decls:
            return None
        styles = []
        for d in decls:
            idx.attach_exts(d)
            for h in [d] + d.exts:
                styles.extend(h.styles)
        if not styles or any(t.rstrip("?") != TEXT_STYLE for t in styles):
            return None
        return base

    for s in idx.sources:
        if not s.report:
            continue
        text = s.text
        # Rule 1: .chein(.x) and `CheinTextStyle = .x`.
        if chein_ok.get(s.module, True) and chein_ok.get("*", True) and (".chein(" in text or TEXT_STYLE in text):
            allowed = text_style_members(s)
            if allowed is not None:
                for rx, label in ((_CHEIN_CALL_RE, ".chein(.{})"), (_STYLE_DEFAULT_RE, TEXT_STYLE + " = .{}")):
                    for m in rx.finditer(text):
                        if m.group(1) not in allowed:
                            findings.append((s.path, s.line(m.start(1)),
                                             f"{label.format(m.group(1))}: {TEXT_STYLE} has no case '{m.group(1)}'"))
        # Rule 2: style: .x in Text(...) and the lane text views.
        if "style" in text:
            cache = {}
            for m in call_re.finditer(text):
                name = m.group(1)
                before = text[max(0, m.start() - 12):m.start()].rstrip()
                if re.search(r"\b(func|struct|class|enum|init|case|extension)$", before):
                    continue
                open_pos = m.end() - 1
                if text.find("style", open_pos, open_pos + 4000) < 0:
                    continue
                close_pos = _find_close(text, open_pos)
                if close_pos < 0 or "style" not in text[open_pos:close_pos]:
                    continue
                for arg, start in _top_level_args(text, open_pos, close_pos):
                    a = re.fullmatch(r"\s*style\s*:\s*\.([A-Za-z_]\w*)\s*", arg)
                    if not a:
                        continue
                    if name not in cache:
                        cache[name] = call_allowed(name, s)
                    allowed = cache[name]
                    if allowed is not None and a.group(1) not in allowed:
                        findings.append((s.path, s.line(start + a.start(1)),
                                         f"{name}(style: .{a.group(1)}): {TEXT_STYLE} has no case '{a.group(1)}'"))
        # Rule 3: Type.member.
        if trigger_re is None:
            continue
        cache = {}
        for m in trigger_re.finditer(text):
            name, member = m.group(1), m.group(2).strip("`")
            if name not in cache:
                cache[name] = idx.resolve(name, s)
            decls = cache[name]
            if not decls:
                continue
            pos_member, cursor, label = m.start(2), m.end(), name
            while True:
                names, is_open = set(), False
                for d in decls:
                    nm, op = idx.members(d)
                    names |= nm
                    is_open = is_open or op
                if label == name and name in idx.modules:
                    names |= idx.module_names.get(name, set())  # `CheinAssets.X` may be module-qualified
                if is_open:
                    break
                if member not in names and not (member.startswith("_") and "_*" in names):
                    findings.append((s.path, s.line(pos_member),
                                     f"{label}.{member}: no declaration of '{member}' in {label}"))
                    break
                # Follow a nested type (`CheinPalette.Side.player`) unless the name is also a value member.
                if any(member in h.members for d in decls for h in [d] + d.exts):
                    break
                nxt = re.match(r"[ \t]*\.[ \t]*(`?[A-Za-z_]\w*`?)", text[cursor:cursor + 200])
                sub = idx.nested(decls, member) if nxt else None
                if not sub:
                    break
                pos_member, cursor = cursor + nxt.start(1), cursor + nxt.end()
                label, member, decls = f"{label}.{member}", nxt.group(1).strip("`"), sub
    findings = sorted(set(findings))
    return findings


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
        print(f"check_design_names: {len(findings)} finding(s) in {time.monotonic() - started:.1f}s",
              file=sys.stderr)
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
