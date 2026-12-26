#!/usr/bin/env python3
"""check_unfilled_closures.py — a visible control must not run a default closure that nobody fills in (QA-1226 G).

A view that declares its action with a do-nothing default

    var onRetry: () -> Void = {}            // or `= { _ in }`, or `var onRetry: (() -> Void)? = nil`
    ...
    Button("重试") { onRetry() }             // or `action: onRetry`, `.onTapGesture { onRetry() }`, `.refreshable`

draws a button, row, menu item, swipe action or pull-to-refresh that does nothing when no caller passes `onRetry:`.
The player taps and nothing happens. This checker finds such properties and looks for anyone who fills them in.

  python3 check_unfilled_closures.py CheinUI/Sources [App]

The first path is scanned for views. Every path is searched for fill sites. A property counts as filled when some
non-preview code:
  - passes it by label (`Name(… onRetry: …)`), or through a custom init parameter that assigns `self.onRetry`;
  - passes a trailing closure to `Name(…) { … }` and the property is the last closure parameter of the init;
  - assigns it (`.onRetry = …`), or calls a modifier method of the view that assigns it (`.onRetry(…)`).
An optional closure is skipped when the view hides the control while it is nil (`if let onRetry`, `onRetry != nil`,
`onRetry.map`, `guard let onRetry`).
It is also skipped when the view only hands it on (`Inner(action: onRetry)`) to a scanned view that hides its own
control while that parameter is nil.

A finding is `path:line: Type.name is shown as a control, but no caller fills it in`. Escape hatch for a control that is
meant to do nothing (a preview-only kit, a decorative row): `// noop-closure-ok: <reason>` on the declaration line or
the line above it. Exit codes: 0 ok, 1 found, 2 usage.

The scan is textual. It reads struct views (`struct Name: … View`), their stored closure properties at the top level of
the body, and calls of the property inside a control (Button, onTapGesture, refreshable, swipeActions, contextMenu,
Menu, NavigationLink, Toggle, onSubmit, `action:` / `perform:`). Type names are matched by spelling, so two views with
the same name share their fill sites (that can hide a finding, never invent one); `private` / `fileprivate` views are
looked up only in their own file.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_default_styling import strip_code  # noqa: E402

EXEMPT = "noop-closure-ok:"
SKIP_PARTS = ("/Tests/", "/Previews/", "/Preview/", "/DesignFixtures/", "/Fixtures/")
SKIP_NAME = re.compile(r"(Preview|Previews|Fixture|Fixtures|Gallery)\.swift$")

STRUCT = re.compile(
    r"^[ \t]*(?:@\w+(?:\([^)\n]*\))?\s+)*((?:(?:public|private|fileprivate|internal|nonisolated)\s+)*)struct\s+"
    r"([A-Za-z_]\w*)\s*(<[^{\n]*?>)?\s*:\s*([^{\n]*)\{",
    re.M,
)
# `var name: <closure type> = {}` / `= { _ in }` / `= { _, _ in }`
NOOP_DEFAULT = re.compile(
    r"^[ \t]*((?:@\w+\s+)*)(?:(?:public|private|fileprivate|internal)\s+)?(?:\(set\)\s+)?(var|let)\s+([A-Za-z_]\w*)\s*:\s*"
    r"(@\w+\s+)*(@escaping\s+)?([^=\n]*->[^=\n]*?)\s*=\s*\{\s*(?:_\s*(?:,\s*_\s*)*in\s*)?\}[ \t]*$",
    re.M,
)
# `var name: ((…) -> …)? = nil` or `var name: ((…) -> …)?`
OPTIONAL = re.compile(
    r"^[ \t]*((?:@\w+\s+)*)(?:(?:public|private|fileprivate|internal)\s+)?(var)\s+([A-Za-z_]\w*)\s*:\s*"
    r"(\((?:@\w+\s+)*\(.*?\)\s*(?:async\s*)?(?:throws\s*)?->[^\n]*?\))\?\s*(?:=\s*nil)?[ \t]*$",
    re.M,
)
CONTROL = re.compile(
    r"\bButton\b|\.onTapGesture\b|\.refreshable\b|\.swipeActions\b|\.contextMenu\b|\bMenu\b|\bNavigationLink\b|"
    r"\bToggle\b|\.onSubmit\b|\baction\s*:|\bperform\s*:|\.simultaneousGesture\b|\bTapGesture\b"
)
GATED = "(?:if\\s+let\\s+{n}\\b|,\\s*let\\s+{n}\\b|guard\\s+let\\s+{n}\\b|\\b{n}\\s*[!=]=\\s*nil|\\b{n}\\s*\\.map\\b|let\\s+\\w+\\s*=\\s*{n}\\s*[{{,]|" \
        "if\\s+let\\s+\\w+\\s*=\\s*{n}\\b|\\b{n}\\s*\\?\\?)"


def balanced(code, i):
    """`code[i]` opens `(`, `[` or `{`; the index of its match (len(code) when unbalanced)."""
    pairs = {"(": ")", "[": "]", "{": "}"}
    stack = []
    for j in range(i, len(code)):
        c = code[j]
        if c in pairs:
            stack.append(pairs[c])
        elif stack and c == stack[-1]:
            stack.pop()
            if not stack:
                return j
    return len(code)


def drop_previews(code):
    """Blank `#Preview { … }` blocks and `PreviewProvider` structs, keeping offsets."""
    out = list(code)
    for m in re.finditer(r"#Preview\b[^{\n]*\{", code):
        e = balanced(code, m.end() - 1)
        for k in range(m.start(), min(e + 1, len(code))):
            if out[k] != "\n":
                out[k] = " "
    for m in re.finditer(r"struct\s+\w+\s*:\s*[^{]*\bPreviewProvider\b[^{]*\{", code):
        e = balanced(code, m.end() - 1)
        for k in range(m.start(), min(e + 1, len(code))):
            if out[k] != "\n":
                out[k] = " "
    return "".join(out)


def top_level_spans(body):
    """Spans of `body` at brace depth 0 (the struct's own members, not nested bodies)."""
    spans, depth, start = [], 0, 0
    for i, c in enumerate(body):
        if c == "{":
            if depth == 0:
                spans.append((start, i))
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                start = i + 1
    spans.append((start, len(body)))
    return spans


class Source:
    def __init__(self, path, rel):
        self.path, self.rel = path, rel
        with open(path, encoding="utf-8", errors="replace") as f:
            self.raw = f.read()
        self.code = drop_previews(strip_code(self.raw))
        self.lines = self.raw.split("\n")

    def line_of(self, offset):
        return self.code.count("\n", 0, offset) + 1

    def exempt(self, line):
        for ln in (line, line - 1):
            if 1 <= ln <= len(self.lines) and EXEMPT in self.lines[ln - 1]:
                return True
        return False


def iter_swift(paths):
    for p in paths:
        if os.path.isfile(p):
            if p.endswith(".swift"):
                yield p
            continue
        for root, dirs, files in os.walk(p):
            dirs[:] = sorted(d for d in dirs if not d.startswith(".") and d not in ("build", "DerivedData", ".build"))
            for f in sorted(files):
                if f.endswith(".swift"):
                    yield os.path.join(root, f)


def live_file(path):
    norm = path.replace(os.sep, "/")
    return not any(s in norm for s in SKIP_PARTS) and not SKIP_NAME.search(os.path.basename(path))


class View:
    def __init__(self, src, name, private, start, body_start, body_end):
        self.src, self.name, self.private = src, name, private
        self.start, self.body_start, self.body_end = start, body_start, body_end
        self.body = src.code[body_start:body_end]


def views_of(src):
    for m in STRUCT.finditer(src.code):
        conform = m.group(4)
        if not re.search(r"\bView\b", conform):
            continue
        b = m.end() - 1
        e = balanced(src.code, b)
        private = bool(re.search(r"\b(private|fileprivate)\b", m.group(1) or ""))
        yield View(src, m.group(2), private, m.start(), b + 1, e)


def closure_props(view):
    """(name, offset in file, optional, settable_by_init, init_order_index) of top-level closure properties."""
    props, order = [], []
    spans = top_level_spans(view.body)
    top = "".join(view.body[a:b] if True else "" for a, b in spans)
    del top
    for a, b in spans:
        chunk = view.body[a:b]
        for m in re.finditer(r"^[ \t]*(?:@\w+(?:\([^)\n]*\))?\s+)*(?:(?:public|private|fileprivate|internal)\s+)?"
                             r"(?:\(set\)\s+)?(var|let)\s+([A-Za-z_]\w*)\s*:([^\n]*)$", chunk, re.M):
            # the whole source line: a span ends at the first `{`, which may be `= {}` or a computed body
            at = a + m.start()
            end = view.body.find("\n", at)
            line = view.body[at:len(view.body) if end < 0 else end]
            name = m.group(2)
            rest = line.split(":", 1)[1] if ":" in line else ""
            # stored property only: computed `var x: T {` has its brace in the next span, `{ get }` too
            if re.search(r"\{\s*$", line) and not re.search(r"=\s*\{", line):
                continue
            is_closure = "->" in rest
            has_default = "=" in rest
            private = bool(re.search(r"\b(private|fileprivate)\s+(var|let)\b", line))
            if not (m.group(1) == "let" and has_default) and not private:
                order.append((name, is_closure))
            off = view.body_start + a + m.start()
            nm = NOOP_DEFAULT.match(line)
            om = OPTIONAL.match(line)
            if nm and nm.group(3) == name:
                props.append((name, off, False))
            elif om and om.group(3) == name:
                props.append((name, off, True))
    return props, order


def callee_of(body, i):
    """The name before the innermost `(` that is still open at `i` ('' when there is none)."""
    depth = 0
    for j in range(i - 1, -1, -1):
        c = body[j]
        if c in ")]}":
            depth += 1
        elif c in "([{":
            if depth == 0:
                m = re.search(r"(?<![\w.])([A-Za-z_]\w*)\s*$", body[:j]) if c == "(" else None
                return m.group(1) if m else ""
            depth -= 1
    return ""


def hiding_views(sources):
    """{view name: {optional closure properties whose control the view hides while they are nil}}. A name that two views
    share keeps only what both hide."""
    out = {}
    for src in sources:
        for view in views_of(src):
            props, _ = closure_props(view)
            hidden = {n for n, _, optional in props if optional and gated(view, n)}
            out[view.name] = out[view.name] & hidden if view.name in out else hidden
    return out


def visible_use(view, name, hiding=None):
    """Offset of a call of `name` inside a control of `view`, or None. `hiding` (`hiding_views`) leaves out a plain
    hand-over to a view that hides the control while the closure is nil."""
    body = view.body
    pat = re.compile(r"(?<![\w.])" + re.escape(name) + r"\s*(?:\?\s*)?\(|(?:action|perform)\s*:\s*" + re.escape(name) +
                     r"\b|\{\s*" + re.escape(name) + r"\s*\(?\)?\s*\}")
    for m in pat.finditer(body):
        # the declaration itself, or a modifier method named like the property
        before = body[max(0, m.start() - 12):m.start()]
        if re.search(r"\bfunc\s*$", before) or re.search(r"\b(var|let)\s*$", before):
            continue
        label = re.match(r"(action|perform)\s*:", m.group(0))
        if label and label.group(1) in (hiding or {}).get(callee_of(body, m.start()), ()):
            continue
        window = body[max(0, m.start() - 400):m.start() + 1]
        if CONTROL.search(window):
            return view.body_start + m.start()
    return None


def gated(view, name):
    return re.search(GATED.format(n=re.escape(name)), view.body) is not None


def init_params(view, name):
    """The parameter lists of the view's custom inits as [(label, is_closure, fills_name)], or None without one."""
    inits = list(re.finditer(r"(?<![.\w])init\s*\(", view.body))
    lists = []
    for m in inits:
        p = view.body_start + m.end() - 1
        e = balanced(view.src.code, p)
        b = view.src.code.find("{", e)
        if b < 0:
            continue
        ibody = view.src.code[b:balanced(view.src.code, b)]
        am = re.search(r"self\." + re.escape(name) + r"\s*=\s*([A-Za-z_]\w*)", ibody)
        local = am.group(1) if am else None
        params = []
        for q in split_top(view.src.code[p + 1:e]):
            hm = re.match(r"\s*(?:(_)\s+|([A-Za-z_]\w*)\s+)?([A-Za-z_]\w*)\s*:", q)
            if not hm:
                continue
            label = "_" if hm.group(1) else (hm.group(2) or hm.group(3))
            params.append((label, "->" in q, local is not None and hm.group(3) == local))
        lists.append(params)
    return lists or None


def split_top(text):
    parts, depth, cur = [], 0, []
    for c in text:
        if c in "([{<":
            depth += 1
        elif c in ")]}>":
            depth -= 1
        if c == "," and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(c)
    if "".join(cur).strip():
        parts.append("".join(cur))
    return parts


def modifier_methods(view, name):
    """Names of methods of `view` (or its extensions in the same file) whose body assigns `.name` / `name =`."""
    out = set()
    code = view.src.code
    regions = [(view.body_start, view.body_end)]
    for m in re.finditer(r"\bextension\s+" + re.escape(view.name) + r"\b[^{]*\{", code):
        regions.append((m.end(), balanced(code, m.end() - 1)))
    for a, b in regions:
        seg = code[a:b]
        for m in re.finditer(r"\bfunc\s+([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*\(", seg):
            p = seg.find("{", m.end())
            if p < 0:
                continue
            fb = seg[p:balanced(seg, p)]
            if re.search(r"\." + re.escape(name) + r"\s*=|(?<![\w.])" + re.escape(name) + r"\s*=(?!=)", fb):
                out.add(m.group(1))
    return out


def fills(params, args, trailing):
    """Whether a call with `args` (and a trailing closure when `trailing`) fills the parameter marked in `params`.
    Swift matches an unlabeled trailing closure forward: to the first closure parameter after the last labeled
    argument."""
    labels = [lm.group(1) for lm in (re.match(r"\s*([A-Za-z_]\w*)\s*:", part) for part in split_top(args)) if lm]
    unlabeled = sum(1 for part in split_top(args) if part.strip() and not re.match(r"\s*[A-Za-z_]\w*\s*:", part))
    target = [i for i, (_, _, mark) in enumerate(params) if mark]
    if not target:
        return False
    t = target[0]
    label = params[t][0]
    if label != "_" and label in labels:
        return True
    if label == "_" and unlabeled:
        return True
    if trailing:
        last = -1
        for i, (lab, _, _) in enumerate(params):
            if lab in labels:
                last = i
        after = [i for i, (_, closure, _) in enumerate(params) if closure and i > last]
        if after and after[0] == t:
            return True
    return False


def filled(view, name, order, sources):
    custom = init_params(view, name)
    if custom is None:
        custom = [[(n, c, n == name) for n, c in order]]
    mods = modifier_methods(view, name)
    scope = [view.src] if view.private else sources
    call = re.compile(r"(?<![\w.])" + re.escape(view.name) + r"\s*(?:<[^>()]*>)?\s*\(")
    assign = re.compile(r"\." + re.escape(name) + r"\s*=(?!=)")
    modcall = re.compile(r"\.(" + "|".join(re.escape(m) for m in mods) + r")\s*[({]") if mods else None
    for src in scope:
        code = src.code
        if modcall and modcall.search(code):
            return True
        if assign.search(code) and (src is view.src or re.search(r"\b" + re.escape(view.name) + r"\b", code)):
            return True
        for m in call.finditer(code):
            p = m.end() - 1
            e = balanced(code, p)
            args = code[p + 1:e]
            k = e + 1
            while k < len(code) and code[k] in " \t":
                k += 1
            trailing = k < len(code) and code[k] == "{"
            if any(fills(params, args, trailing) for params in custom):
                return True
    return False


def scan(view_paths, search_paths, base=None):
    """Hits as (path relative to `base` or the working folder, line, view, property, line of the control)."""
    sources, seen = [], set()
    for p in list(view_paths) + list(search_paths):
        for f in iter_swift([p]):
            n = os.path.normpath(f)
            if n in seen or not live_file(f):
                continue
            seen.add(n)
            sources.append(Source(f, os.path.relpath(f, base or os.getcwd())))
    roots = [os.path.normpath(p) for p in view_paths]
    hits = []
    hiding = hiding_views(sources)
    for src in sources:
        if not any(os.path.normpath(src.path).startswith(r) for r in roots):
            continue
        for view in views_of(src):
            props, order = closure_props(view)
            for name, off, optional in props:
                line = src.line_of(off)
                if src.exempt(line):
                    continue
                use = visible_use(view, name, hiding if optional else None)
                if use is None:
                    continue
                if optional and gated(view, name):
                    continue
                if filled(view, name, order, sources):
                    continue
                hits.append((src.rel.replace(os.sep, "/"), line, view.name, name, src.line_of(use)))
    return hits


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if not argv:
        print(__doc__.strip().split("\n\n")[0], file=sys.stderr)
        print("usage: check_unfilled_closures.py VIEW_PATH [SEARCH_PATH …]", file=sys.stderr)
        return 2
    hits = scan(argv[:1], argv[1:])
    for rel, line, view, name, use in hits:
        print(f"{rel}:{line}: {view}.{name} is shown as a control (line {use}), but no caller fills it in")
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main())
