#!/usr/bin/env python3
"""Export the HTTP routes a chengyin (server) checkout serves, as `METHOD /normalized/path` entries.

    python3 tools/export_server_routes.py /path/to/chengyin [--ref origin/master] [--out FILE]

Reads the Java sources of `--ref` straight from the git object store (the working tree of the checkout does not
matter), so the result is exactly what that commit holds. Only `src/main/java` sources count; tests and the admin UI
do not ship in the server jar.

Writes `Tests/ContractChecks/server-routes-master.json` (default) with two keys and nothing else:
  "commit": the full hash `--ref` resolved to
  "routes": sorted unique `METHOD /path` strings

Rules (Spring MVC semantics, read from source, no server is called):
  * a class counts when it carries @RestController or @Controller;
  * class-level @RequestMapping is joined with every method-level mapping (@Get/@Post/@Put/@Delete/@PatchMapping,
    @RequestMapping); arrays of paths (`{"/a", "/b"}`), `value =` / `path =` and bare annotations (no path) work;
  * @RequestMapping without `method =` answers every method, so it is written once per GET, POST, PUT, DELETE, PATCH;
  * a `static final String` constant (same class, or `Other.NAME` from any class) and `"a" + NAME` concatenation are
    resolved; an unresolvable expression is reported on stderr and skipped;
  * a path variable `{id}` / `{id:\\d+}` becomes `{}`, numeric and 32-36 char hex segments become `{}` (the app's
    `ChinaReviewedRouteCapability.normalized`), `//` collapses and a trailing `/` is dropped.

A controller switched off by a feature flag (@ConditionalOnProperty, a runtime switch) is still in the source and is
listed: the route exists in that build.
"""
import argparse
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
DEFAULT_OUT = ROOT / 'Tests' / 'ContractChecks' / 'server-routes-master.json'
ALL_METHODS = ('GET', 'POST', 'PUT', 'DELETE', 'PATCH')
SHORTCUTS = {'GetMapping': 'GET', 'PostMapping': 'POST', 'PutMapping': 'PUT', 'DeleteMapping': 'DELETE',
             'PatchMapping': 'PATCH'}
MAPPING_RE = re.compile(r'@(?:org\.springframework\.web\.bind\.annotation\.)?'
                        r'(RequestMapping|GetMapping|PostMapping|PutMapping|DeleteMapping|PatchMapping)\b')
CONTROLLER_RE = re.compile(r'@(?:org\.springframework\.stereotype\.|org\.springframework\.web\.bind\.annotation\.)?'
                           r'(RestController|Controller)\b')
CLASS_RE = re.compile(r'\b(class|interface|enum|record)\s+([A-Za-z_]\w*)')
CONST_RE = re.compile(r'\bstatic\s+final\s+String\s+([A-Za-z_]\w*)\s*=\s*([^;]+);|'
                      r'\bfinal\s+static\s+String\s+([A-Za-z_]\w*)\s*=\s*([^;]+);')


def strip_comments(text):
    """Blank out // and /* */ comments; keep string and char literals (and line count) intact."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c == '"' and text.startswith('"""', i):
            end = text.find('"""', i + 3)
            end = n if end < 0 else end + 3
            out.append(text[i:end]); i = end
        elif c in '"\'':
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == '\\' else 1
            out.append(text[i:j + 1]); i = j + 1
        elif text.startswith('//', i):
            j = text.find('\n', i)
            j = n if j < 0 else j
            out.append(' ' * (j - i)); i = j
        elif text.startswith('/*', i):
            j = text.find('*/', i + 2)
            j = n if j < 0 else j + 2
            out.append(re.sub(r'[^\n]', ' ', text[i:j])); i = j
        else:
            out.append(c); i += 1
    return ''.join(out)


def balanced(text, start, open_char='(', close_char=')'):
    """`text[start]` is `open_char`; returns the index after the matching close, skipping string literals."""
    depth, i, n = 0, start, len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == '\\' else 1
            i = j + 1
            continue
        if c == open_char:
            depth += 1
        elif c == close_char:
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    raise ValueError('unbalanced')


def split_top(text, sep=','):
    parts, depth, cur, i = [], 0, [], 0
    while i < len(text):
        c = text[i]
        if c == '"':
            j = i + 1
            while j < len(text) and text[j] != '"':
                j += 2 if text[j] == '\\' else 1
            cur.append(text[i:j + 1]); i = j + 1
            continue
        if c in '({':
            depth += 1
        elif c in ')}':
            depth -= 1
        if c == sep and depth == 0:
            parts.append(''.join(cur)); cur = []
        else:
            cur.append(c)
        i += 1
    if ''.join(cur).strip():
        parts.append(''.join(cur))
    return [p.strip() for p in parts]


class Resolver:
    def __init__(self):
        self.by_class = {}   # (Class, NAME) -> raw expression
        self.by_name = {}    # NAME -> [(Class, raw)]

    def add_file(self, text):
        names = CLASS_RE.findall(text)
        owner = names[0][1] if names else ''
        for m in CONST_RE.finditer(text):
            name, raw = (m.group(1), m.group(2)) if m.group(1) else (m.group(3), m.group(4))
            self.by_class[(owner, name)] = (owner, raw.strip())
            self.by_name.setdefault(name, []).append((owner, raw.strip()))

    def value(self, expr, owner, depth=0):
        """Resolve a String expression to a str, or None."""
        expr = expr.strip()
        if depth > 8:
            return None
        while expr.startswith('(') and expr.endswith(')'):
            expr = expr[1:-1].strip()
        pieces = split_top(expr, '+')
        if len(pieces) > 1:
            values = [self.value(p, owner, depth + 1) for p in pieces]
            return None if None in values else ''.join(values)
        if expr.startswith('"') and expr.endswith('"') and len(expr) >= 2:
            return bytes(expr[1:-1], 'utf-8').decode('unicode_escape')
        m = re.fullmatch(r'(?:[\w.]*\.)?([A-Za-z_]\w*)\.([A-Za-z_]\w*)', expr)
        if m and (m.group(1), m.group(2)) in self.by_class:
            cls, raw = self.by_class[(m.group(1), m.group(2))]
            return self.value(raw, cls, depth + 1)
        if re.fullmatch(r'[A-Za-z_]\w*', expr):
            if (owner, expr) in self.by_class:
                cls, raw = self.by_class[(owner, expr)]
                return self.value(raw, cls, depth + 1)
            candidates = self.by_name.get(expr, [])
            if len(candidates) == 1:
                cls, raw = candidates[0]
                return self.value(raw, cls, depth + 1)
        return None

    def values(self, expr, owner):
        expr = expr.strip()
        if expr.startswith('{') and expr.endswith('}'):
            items = split_top(expr[1:-1])
        else:
            items = [expr]
        out = []
        for item in items:
            if not item:
                continue
            resolved = self.value(item, owner)
            if resolved is None:
                return None
            out.append(resolved)
        return out


def parse_mapping(kind, args, resolver, owner):
    """Returns (paths, methods) for one annotation; methods is None when the annotation names none."""
    paths, methods = [''], None
    args = (args or '').strip()
    if args:
        entries = split_top(args)
        named = {}
        for entry in entries:
            m = re.match(r'([A-Za-z_]\w*)\s*=(?!=)\s*(.*)\Z', entry, re.S)
            if m:
                named[m.group(1)] = m.group(2)
            else:
                named['value'] = entry
        expr = named.get('value', named.get('path'))
        if expr is not None:
            resolved = resolver.values(expr, owner)
            if resolved is None:
                raise ValueError(f'cannot resolve {expr!r}')
            paths = resolved or ['']
        if 'method' in named:
            raw = named['method'].strip()
            raw = raw[1:-1] if raw.startswith('{') else raw
            methods = [re.sub(r'.*\.', '', item.strip()).upper() for item in split_top(raw) if item.strip()]
    if kind in SHORTCUTS:
        methods = [SHORTCUTS[kind]]
    return paths, methods


def normalize(path):
    raw = path.split('?', 1)[0].split('#', 1)[0]
    raw = re.sub(r'\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}', '{}', raw)
    if not raw.startswith('/'):
        raw = '/' + raw
    while '//' in raw:
        raw = raw.replace('//', '/')
    parts = []
    for segment in raw.split('/'):
        if segment.isdigit() and segment.isascii():
            segment = '{}'
        elif 32 <= len(segment) <= 36 and re.fullmatch(r'[0-9A-Fa-f-]+', segment):
            segment = '{}'
        parts.append(segment)
    joined = '/'.join(parts)
    if len(joined) > 1 and joined.endswith('/'):
        joined = joined[:-1]
    return joined


def blank_strings(text):
    """Same length as `text`, with the inside of every string and char literal blanked, so a search for annotations
    or declarations never matches text inside a literal."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c in '"\'':
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == '\\' else 1
            out.append(c + ' ' * (min(j, n) - i - 1) + (c if j < n else '')); i = j + 1
        else:
            out.append(c); i += 1
    return ''.join(out)


def annotations(text):
    """Yield (offset, kind, args) for every mapping annotation outside string literals."""
    for m in MAPPING_RE.finditer(blank_strings(text)):
        j = m.end()
        while j < len(text) and text[j] in ' \t\r\n':
            j += 1
        args = None
        if j < len(text) and text[j] == '(':
            end = balanced(text, j)
            args = text[j + 1:end - 1]
        yield m.start(), m.group(1), args


def routes_in_file(text, resolver, warnings, label):
    text = strip_comments(text)
    code = blank_strings(text)
    if not CONTROLLER_RE.search(code):
        return set()
    decl = None
    for m in CLASS_RE.finditer(code):
        # The first type declaration that follows the controller annotation is the controller class.
        decl = m
        break
    if decl is None:
        return set()
    owner = decl.group(2)
    controller_at = CONTROLLER_RE.search(code).start()
    class_paths, class_methods = [''], None
    found = set()
    for offset, kind, args in annotations(text):
        try:
            paths, methods = parse_mapping(kind, args, resolver, owner)
        except ValueError as error:
            warnings.append(f'{label}: {error}')
            continue
        if offset < decl.start():
            if offset >= 0 and kind == 'RequestMapping' and controller_at < decl.start():
                class_paths, class_methods = paths, methods
            continue
        verbs = methods or class_methods or list(ALL_METHODS)
        for base in class_paths:
            for path in paths:
                for verb in verbs:
                    found.add(f'{verb} {normalize("/" + base + "/" + path)}')
    return found


def git(repo, *args, data=None):
    return subprocess.run(['git', '-C', str(repo), *args], input=data, capture_output=True, check=True).stdout


def read_sources(repo, ref):
    names = [n for n in git(repo, 'ls-tree', '-r', '--name-only', ref).decode().splitlines()
             if n.endswith('.java') and '/src/main/java/' in n]
    request = ''.join(f'{ref}:{name}\n' for name in names).encode()
    blob = git(repo, 'cat-file', '--batch', data=request)
    sources, i = {}, 0
    for name in names:
        header_end = blob.index(b'\n', i)
        size = int(blob[i:header_end].split()[2])
        sources[name] = blob[header_end + 1:header_end + 1 + size].decode('utf-8', 'replace')
        i = header_end + 1 + size + 1
    return sources


def export(repo, ref='origin/master'):
    commit = git(repo, 'rev-parse', ref + '^{commit}').decode().strip()
    sources = read_sources(repo, commit)
    resolver = Resolver()
    for text in sources.values():
        resolver.add_file(strip_comments(text))
    routes, warnings = set(), []
    for name, text in sorted(sources.items()):
        routes |= routes_in_file(text, resolver, warnings, pathlib.PurePosixPath(name).name)
    return {'commit': commit, 'routes': sorted(routes)}, warnings


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('repo', help='path to a chengyin git checkout')
    parser.add_argument('--ref', default='origin/master')
    parser.add_argument('--out', default=str(DEFAULT_OUT))
    args = parser.parse_args(argv)
    result, warnings = export(args.repo, args.ref)
    for warning in warnings:
        print('warning:', warning, file=sys.stderr)
    pathlib.Path(args.out).write_text(json.dumps(result, indent=1, ensure_ascii=False) + '\n')
    print(f'{len(result["routes"])} routes at {result["commit"][:12]} -> {args.out}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
