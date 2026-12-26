#!/usr/bin/env python3
"""check_empty_host_triggers.py — a trigger modifier must not hang on a view that can be empty (QA-520).

SwiftUI runs `onAppear`, `task`, `onChange`, `onReceive`, preference / toolbar publishing, `sheet`, `alert` and the
like only for a view that is there. A Group, a Section without a header or footer, or a `@ViewBuilder` property /
function whose content is only an `if` without `else` (or a `switch` with an empty case) is nothing in that state, so
a modifier on it never runs: in QA-520 the start button of several games was published from `kickerSection.onAppear`
/ `.onChange(initial: true)` and a stop without a kicker line had no start button (repaired in PR #1305 by moving the
modifiers onto the whole game screen).

  python3 check_empty_host_triggers.py App CheinUI/Sources

A finding is `path:line: NAME can be empty; .trigger never runs then`. Move the modifier onto a view that is always
there (the screen, the List, a VStack), or give the host an `else`. Escape hatch for a host that is empty only where
the trigger is not needed: `// empty-host-ok: <reason>` on the line of the host or the line above it.
Exit codes: 0 ok, 1 found, 2 usage.

The scan is textual and conservative: emptiness is followed through Group, header-less Section, EmptyView, `if`
without `else`, `switch` with an empty case and builder properties / functions declared in the same file (with the same
arity: `name`, `name()` or `name(args)`). ForEach is not counted (a row's own `onAppear` is the usual paging idiom).
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_default_styling import skip_ws, strip_code  # noqa: E402

TRIGGERS = (
    "onAppear", "task", "onChange", "onReceive", "onPreferenceChange", "preference", "transformPreference",
    "anchorPreference", "toolbar", "sheet", "fullScreenCover", "popover", "alert", "confirmationDialog",
    "navigationDestination", "onOpenURL", "onDisappear",
)
TRIGGER_IN_CHAIN = re.compile(r"\.\s*(" + "|".join(TRIGGERS) + r")\b")
EXEMPT = "empty-host-ok:"
DECL = re.compile(r"\b(?:var|func)\s+([A-Za-z_]\w*)\s*(\([^{}]*?\))?\s*(?:->|:)\s*some\s+View\s*\{")
SKIP_PARTS = ("/Tests/", "/Previews/", "/Preview/", "/DesignFixtures/", "/Fixtures/")
SKIP_NAME = re.compile(r"(Preview|Previews|Fixture|Fixtures|Gallery)\.swift$")


WORD = re.compile(r"[A-Za-z_][\w.]*")
NAME = re.compile(r"\.\s*[A-Za-z_]\w*")
_PAIRS = {}


def _pairs(code):
    """Matching close index for every `(`, `[` and `{` of `code`, computed once per string."""
    found = _PAIRS.get(code)
    if found is None:
        found, stack = {}, []
        for m in re.finditer(r"[(){}\[\]]", code):
            c = m.group(0)
            if c in "([{":
                stack.append(m.start())
            elif stack:
                found[stack.pop()] = m.start()
        if len(_PAIRS) > 4096:
            _PAIRS.clear()
        _PAIRS[code] = found
    return found


def skip_balanced(code, i, open_ch=None, close_ch=None):
    """`code[i]` opens a bracket; the index just past its match (the end of `code` when it is unbalanced)."""
    close = _pairs(code).get(i)
    return len(code) if close is None else close + 1


def call_and_chain(code, i):
    """check_default_styling.call_and_chain on the bracket table: (the call, the modifier chain after it)."""
    i = skip_ws(code, i)
    begin, n = i, len(code)
    if i < n and code[i] == "(":
        i = skip_balanced(code, i)
    while True:
        j = skip_ws(code, i)
        if j < n and code[j] == "{":
            i = skip_balanced(code, j)
            continue
        m = LABEL_OPEN.match(code, j)
        if m and j > 0 and code[i - 1] == "}":
            i = skip_balanced(code, m.end() - 1)
            continue
        break
    start = i
    while True:
        j = skip_ws(code, i)
        if j >= n or code[j] != ".":
            break
        m = NAME.match(code, j)
        if not m:
            break
        i = m.end()
        while True:
            k = skip_ws(code, i)
            if k < n and code[k] in "({":
                i = skip_balanced(code, k)
            else:
                break
    return code[begin:start], code[start:i]


CLOSURE_PARAMS = re.compile(r"[ \t]*(?:\[[^\]\n]*\][ \t]*)?\(?[\w \t,]*\)?[ \t]+in\b")
LABEL_OPEN = re.compile(r"\w+\s*:\s*\{")


def _match_if(code, i):
    """`code[i:]` starts with `if`; return (end, has_final_else, [branch bodies])."""
    branches, has_else = [], False
    while True:
        # condition: up to the first `{` outside parens / brackets
        j, depth = i, 0
        while j < len(code):
            c = code[j]
            if c in "([":
                depth += 1
            elif c in ")]":
                depth -= 1
            elif c == "{" and depth == 0:
                break
            j += 1
        end = skip_balanced(code, j, "{", "}")
        branches.append(code[j + 1:end - 1])
        k = skip_ws(code, end)
        if code.startswith("else", k) and not re.match(r"\w", code[k + 4:k + 5]):
            k = skip_ws(code, k + 4)
            if code.startswith("if", k) and not re.match(r"\w", code[k + 2:k + 3]):
                i = k
                continue
            end = skip_balanced(code, k, "{", "}")
            branches.append(code[k + 1:end - 1])
            has_else = True
        return end, has_else, branches


LABELLED = re.compile(r"\s*[A-Za-z_]\w*\s*:\s*\{")
MEMBER = re.compile(r"\s*(?:#(?:if|elseif|else|endif)[^\n]*\s*)*\.\s*[A-Za-z_]\w*")


def _call_end(code, i):
    """Index just past the call at `i` and its modifier chain (`call_and_chain` skips leading whitespace)."""
    content, chain = call_and_chain(code, i)
    return content, skip_ws(code, i) + len(content) + len(chain)


def call_chain(code, i):
    """`call_and_chain`, plus labelled trailing closures inside the chain (`.onGeometryChange(…) { … } action: { … }`)
    and `#if` lines between modifiers. Returns (call, chain)."""
    content, end = _call_end(code, i)
    while True:
        m = LABELLED.match(code, end)
        if m and code[:end].rstrip().endswith("}"):
            _, end = _call_end(code, skip_balanced(code, m.end() - 1, "{", "}"))
            continue
        m = MEMBER.match(code, end)
        if not m:
            break
        _, end = _call_end(code, m.end())
    begin = skip_ws(code, i)
    return content, code[begin + len(content):end]


def statements(body):
    """Top-level statements of a builder body: (kind, offset, head, content, chain)."""
    out, i, n = [], 0, len(body)
    while True:
        i = skip_ws(body, i)
        if i >= n:
            return out
        word = WORD.match(body, i)
        if word and word.group(0) == "if":
            end, has_else, branches = _match_if(body, i)
            out.append(("if", i, "if", (has_else, branches), ""))
            i = end
        elif word and word.group(0) == "switch":
            j = body.find("{", i)
            end = skip_balanced(body, j, "{", "}")
            cases = re.split(r"(?m)^\s*(?:case\b[^\n:]*|default)\s*:", body[j + 1:end - 1])[1:]
            out.append(("switch", i, "switch", cases, ""))
            i = end
        elif word and word.group(0) in ("let", "var", "return"):
            if word.group(0) == "return":
                i += 6
                continue
            j = body.find("\n", i)
            j = n if j < 0 else j
            # a declaration may continue in an open bracket
            while body[i:j].count("(") > body[i:j].count(")") or body[i:j].count("{") > body[i:j].count("}"):
                k = body.find("\n", j + 1)
                if k < 0:
                    j = n
                    break
                j = k
            out.append(("decl", i, word.group(0), "", ""))
            i = j
        elif word:
            head = word.group(0)
            start = word.end()
            content, chain = call_chain(body, start)
            out.append(("expr", i, head, content, chain))
            i = skip_ws(body, start) + len(content) + len(chain)
            if i == start:
                i += 1
        else:
            # anything else (operators, closures, literals): skip one balanced token
            c = body[i]
            if c in "({[":
                i = skip_balanced(body, i, c, {"(": ")", "{": "}", "[": "]"}[c])
            else:
                i += 1


class Tree:
    def __init__(self, files):
        self.files = files  # path -> stripped code
        self.decls = {}  # name -> [(path, body)]
        for path, code in files.items():
            for m in DECL.finditer(code):
                body_end = skip_balanced(code, m.end() - 1, "{", "}")
                params = m.group(2)
                arity = None if params is None else (0 if re.fullmatch(r"\(\s*\)", params) else 1)
                self.decls.setdefault(m.group(1), []).append((path, code[m.end():body_end - 1], arity))
        self._memo = {}

    def decl_body(self, name, path, arity):
        """Bodies of the builder `name` that the reference can mean. `arity` is None for a bare name, 0 for `name()`,
        1 for `name(args)`; a `var` builder has arity None. A mismatch is a stored closure or another member."""
        found = [(p, body) for p, body, a in self.decls.get(name, []) if a == arity]
        return [body for p, body in found if p == path]

    def name_may_be_empty(self, name, path, seen=(), arity=None):
        key = (name, path, arity)
        if key in self._memo:
            return self._memo[key]
        if name in seen:
            return False
        bodies = self.decl_body(name, path, arity)
        result = bool(bodies) and all(self.body_may_be_empty(b, path, seen + (name,)) for b in bodies)
        self._memo[key] = result
        return result

    def body_may_be_empty(self, body, path, seen=()):
        stmts = [s for s in statements(body) if s[0] != "decl"]
        return all(self.stmt_may_be_empty(s, path, seen) for s in stmts)

    def stmt_may_be_empty(self, stmt, path, seen=()):
        kind, _, head, content, chain = stmt
        if kind == "if":
            has_else, branches = content
            return not has_else or any(self.body_may_be_empty(b, path, seen) for b in branches)
        if kind == "switch":
            return any(re.fullmatch(r"\s*(EmptyView\(\)|break)?\s*", c) or self.body_may_be_empty(c, path, seen)
                       for c in content)
        return self.root_may_be_empty(head, content, path, seen)

    def root_may_be_empty(self, head, content, path, seen=()):
        name = head[5:] if head.startswith("self.") else head
        if name == "EmptyView":
            return True
        if name in ("Group", "Section"):
            if content.lstrip().startswith("("):
                return False  # Section("Title") / Section(header: …): always a header
            k = content.find("{")
            if k < 0:
                return False
            # the content closure, then a Section's `header:` / `footer:` closures: empty only when all are
            closures, i = [], k
            while i >= 0 and i < len(content):
                close = skip_balanced(content, i, "{", "}")
                closures.append(content[i + 1:close - 1])
                m = re.match(r"\s*(header|footer)\s*:\s*\{", content[close:])
                i = close + m.end() - 1 if m else -1
            return all(self.body_may_be_empty(inner, path, seen) for inner in closures)
        if "." in name or not name[:1].islower() or content.lstrip().startswith("{"):
            return False
        args = re.match(r"\s*\((\s*\))?", content)
        arity = None if not args else (0 if args.group(1) else 1)
        return self.name_may_be_empty(name, path, seen, arity)

    def findings(self, path):
        code = self.files[path]
        for body_match in DECL.finditer(code):
            body_end = skip_balanced(code, body_match.end() - 1, "{", "}")
            # a parameter (`func body(content: Content)`) shadows a builder of the same name
            params = set(re.findall(r"(\w+)\s*:", body_match.group(2) or "")) | set(
                re.findall(r"\w+\s+(\w+)\s*:", body_match.group(2) or ""))
            yield from self._scan_block(code, body_match.end(), body_end - 1, path, shadow=params)
        # `var body: some View` is matched by DECL as well; nested containers are scanned recursively.

    def _scan_block(self, code, begin, end, path, depth=0, shadow=frozenset()):
        if depth > 12:
            return
        body = code[begin:end]
        for kind, off, head, content, chain in statements(body):
            at = begin + off
            if kind == "expr":
                hit = TRIGGER_IN_CHAIN.search(chain)
                if hit and head not in shadow and self.root_may_be_empty(head, content, path):
                    yield at, head, hit.group(1)
                # look inside the content's closures (VStack { … }, List { … }, Section { … })
                yield from self._scan_closures(code, at + len(head), at + len(head) + len(content), path, depth, shadow)
            elif kind == "if":
                yield from self._scan_closures(code, at, at + self._if_len(body, off), path, depth, shadow)
            elif kind == "switch":
                j = body.find("{", off)
                yield from self._scan_closures(code, begin + j, begin + skip_balanced(body, j, "{", "}"), path, depth, shadow)

    def _if_len(self, body, off):
        return _match_if(body, off)[0] - off

    def _scan_closures(self, code, begin, end, path, depth, shadow=frozenset()):
        i = begin
        while i < end:
            c = code[i]
            if c == "{":
                close = skip_balanced(code, i, "{", "}")
                # skip a closure's parameter list (`{ _, value in`, `{ [weak x] (a, b) in`)
                params = CLOSURE_PARAMS.match(code, i + 1, close)
                start = params.end() if params else i + 1
                yield from self._scan_block(code, start, close - 1, path, depth + 1, shadow)
                i = close
            else:
                i += 1


def skipped(name):
    rel = "/" + name.replace(os.sep, "/")
    return any(part in rel for part in SKIP_PARTS) or bool(SKIP_NAME.search(rel))


DIRECTIVE = re.compile(r"(?m)^[ \t]*#(?:if|elseif|else|endif)\b[^\n]*")


LITERAL = re.compile(r'//[^\n]*|/\*[\s\S]*?\*/|"""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"?')


def _blank(match):
    token = match.group(0)
    if token.startswith('"'):
        quotes = 3 if token.startswith('"""') else 1
        inner = token[quotes:-quotes] if len(token) >= 2 * quotes and token.endswith('"' * quotes) else token[quotes:]
        return '"' * quotes + re.sub(r"[^\n]", " ", inner) + ('"' * quotes if len(token) > len(inner) + quotes else "")
    return re.sub(r"[^\n]", " ", token)


def fast_strip(text):
    """`strip_code` (comments and string contents blanked, offsets kept) with one regular expression, a fraction of the
    time. Multi-line literals keep their three quotes; their contents are blanked as before."""
    return LITERAL.sub(_blank, text)


def prepare(text):
    """Comments and strings blanked, and `#if` / `#else` / `#endif` lines blanked so both branches read as content."""
    return DIRECTIVE.sub(lambda m: " " * len(m.group(0)), fast_strip(text))


def collect(paths):
    files = {}
    for path in paths:
        names = [path] if os.path.isfile(path) else [os.path.join(d, f) for d, _, fs in os.walk(path) for f in fs]
        for name in sorted(names):
            if name.endswith(".swift") and not skipped(name):
                with open(name, encoding="utf-8", errors="replace") as handle:
                    text = handle.read()
                if TRIGGER_IN_CHAIN.search(text):  # a file without a trigger cannot have a finding
                    files[name] = prepare(text)
    return files


TYPE_DECL = re.compile(r"\b(?:struct|class|enum|extension|actor)\s+([A-Za-z_]\w*)")


def owner_type(code, offset):
    """The innermost type (or extension) whose braces hold `offset`, for a key that survives line moves."""
    best = None
    for m in TYPE_DECL.finditer(code, 0, offset):
        k = code.find("{", m.end())
        if 0 <= k < offset and skip_balanced(code, k, "{", "}") > offset:
            best = m.group(1)
    return best or "-"


def scan(paths):
    """Every finding as (path, line, host, trigger, type), escape hatches applied."""
    files = collect(paths)
    tree = Tree(files)
    out = set()
    for path in sorted(files):
        code = files[path]
        with open(path, encoding="utf-8", errors="replace") as handle:
            raw = handle.read().split("\n")
        for offset, host, trigger in tree.findings(path):
            line = code.count("\n", 0, offset) + 1
            if any(EXEMPT in row for row in raw[max(0, line - 2):line]):
                continue
            out.add((path, line, host, trigger, owner_type(code, offset)))
    return sorted(out), len(files)


def main(paths):
    if not paths:
        print(__doc__)
        return 2
    found, scanned = scan(paths)
    if not scanned:
        print("no Swift files found")
        return 2
    for path, line, host, trigger, owner in found:
        print(f"{path}:{line}: {host} in {owner} can be empty; .{trigger} never runs then")
    print(f"files scanned: {scanned}  empty hosts with a trigger: {len(found)}  {'FAIL' if found else 'PASS'}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
