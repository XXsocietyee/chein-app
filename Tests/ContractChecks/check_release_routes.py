#!/usr/bin/env python3
"""Release route check (release route review 12-22). Python standard library only; reads files, calls no server.

    python3 -B Tests/ContractChecks/check_release_routes.py [--root DIR] [--update-baseline] [--list-missing]

Inputs:
  Tests/ContractChecks/server-routes-master.json   `METHOD /path` routes of chengyin origin/master
                                                   (written by tools/export_server_routes.py)
  Core/TestHostOnlyRouteAdmission.swift            routes opened only on the TEST host (constant false in Release)
  Core/ReleaseReviewedRouteAdmission.swift         routes opened in Release
  Tests/ContractChecks/release-routes-allowlist.json  TEST-only routes that Release code may name, each with a reason
  Tests/ContractChecks/release-routes-baseline.json   how many app route literals master does not serve

Fails when
  1. a TEST-only route is served by master (it belongs in ReleaseReviewedRouteAdmission);
  2. a Release-reviewed route is not served by master (it must not be open in Release);
  3. a TEST-only route is named by code that ships in Release (App, Core, CheinUI/Sources outside `#if DEBUG`, and not
     in the Release `EXCLUDED_SOURCE_FILE_NAMES`),
     outside the route tables, and is not on the allow list (or an allow-list entry is no longer needed);
  4. code that ships in Release names a route the Release route table refuses (a `.missing` row or a
     `backendAbsentGrantPaths` row in Core/ChinaReviewedRouteCapability.swift) and that route and file are not in
     release-refused-known.json; or a known entry is gone (the list may only get shorter: remove it);
  5. the number of app route literals master does not serve is above the baseline (it may only go down).

`--update-known` rewrites release-refused-known.json from the current tree; use it only to drop entries.
"""
import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
CHECKS = 'Tests/ContractChecks'
SERVER = f'{CHECKS}/server-routes-master.json'
ALLOWLIST = f'{CHECKS}/release-routes-allowlist.json'
BASELINE = f'{CHECKS}/release-routes-baseline.json'
KNOWN_REFUSED = f'{CHECKS}/release-refused-known.json'
CAPABILITY = 'Core/ChinaReviewedRouteCapability.swift'
TEST_ONLY = 'Core/TestHostOnlyRouteAdmission.swift'
REVIEWED = 'Core/ReleaseReviewedRouteAdmission.swift'
RELEASE_DIRS = ('App', 'Core', 'CheinUI/Sources')
# Route tables: they list routes (including `.missing` rows), they do not call them.
# AgeSessionGate lists writes a closed session does not send; it opens and calls none.
ROUTE_TABLES = {TEST_ONLY, REVIEWED, 'Core/ChinaReviewedRouteCapability.swift', 'Core/RePoint10Routes.swift',
                'Core/AgeSessionGate.swift'}
METHODS = ('GET', 'POST', 'PUT', 'DELETE', 'PATCH')


def normalize(path):
    """Same rules as ChinaReviewedRouteCapability.normalized and tools/export_server_routes.py."""
    raw = path.split('?', 1)[0].split('#', 1)[0]
    raw = re.sub(r'\{[^{}]*\}', '{}', raw)
    if not raw.startswith('/'):
        raw = '/' + raw
    while '//' in raw:
        raw = raw.replace('//', '/')
    parts = []
    for segment in raw.split('/'):
        if segment.isascii() and segment.isdigit():
            segment = '{}'
        elif 32 <= len(segment) <= 36 and re.fullmatch(r'[0-9A-Fa-f-]+', segment):
            segment = '{}'
        parts.append(segment)
    joined = '/'.join(parts)
    return joined[:-1] if len(joined) > 1 and joined.endswith('/') else joined


def strip_comments(text):
    out, i, n = [], 0, len(text)
    while i < n:
        if text.startswith('"""', i):
            end = text.find('"""', i + 3)
            end = n if end < 0 else end + 3
            out.append(text[i:end]); i = end
        elif text[i] == '"':
            j = i + 1
            while j < n and text[j] not in '"\n':
                j += 2 if text[j] == '\\' else 1
            out.append(text[i:j + 1]); i = j + 1
        elif text.startswith('//', i):
            j = text.find('\n', i)
            j = n if j < 0 else j
            i = j
        elif text.startswith('/*', i):
            j = text.find('*/', i + 2)
            j = n if j < 0 else j + 2
            out.append('\n' * text.count('\n', i, j)); i = j
        else:
            out.append(text[i]); i += 1
    return ''.join(out)


def release_source(text):
    """The lines a Release build compiles: drops `#if DEBUG` (and `#if DEBUG || TEST`) branches, keeps their `#else`.
    Other `#if` conditions are kept whole, since they can be true in Release."""
    out, stack = [], []   # stack of [debug_block, in_else]
    for line in text.split('\n'):
        stripped = line.strip()
        if stripped.startswith('#if'):
            cond = stripped[3:].strip()
            stack.append([bool(re.fullmatch(r'DEBUG(\s*\|\|\s*TEST)?', cond)), False])
            out.append(''); continue
        if stripped.startswith('#elseif') and stack:
            stack[-1][1] = True if stack[-1][0] else stack[-1][1]
            out.append(''); continue
        if stripped.startswith('#else') and stack:
            stack[-1][1] = True
            out.append(''); continue
        if stripped.startswith('#endif') and stack:
            stack.pop()
            out.append(''); continue
        dropped = any(debug and not in_else for debug, in_else in stack)
        out.append('' if dropped else line)
    return '\n'.join(out)


LITERAL_RE = re.compile(r'"((?:/)?api/(?:[^"\\\n]|\\\([^)]*\)|\\.)*)"')


def route_literals(text):
    """Swift string literals that are API paths. `\\(x)` interpolation becomes `{}`; a literal that ends with `/`
    is a prefix the code appends to, not a route, and is skipped."""
    found = []
    for m in LITERAL_RE.finditer(text):
        raw = re.sub(r'\\\([^)]*\)', '{}', m.group(1))
        if raw.endswith('/') or '\\' in raw or ' ' in raw:
            continue
        found.append((normalize(raw), text.count('\n', 0, m.start()) + 1))
    return found


def release_excluded_names(root):
    """File names the Release configuration leaves out (`EXCLUDED_SOURCE_FILE_NAMES` in Questify.xcodeproj)."""
    project = root / 'Questify.xcodeproj' / 'project.pbxproj'
    if not project.exists():
        return set()
    names = set()
    for value in re.findall(r'"EXCLUDED_SOURCE_FILE_NAMES" = "([^"]*)";', project.read_text(errors='replace')):
        names.update(name for name in value.split() if not name.startswith('$('))
    return names


def swift_files(root):
    for folder in RELEASE_DIRS:
        base = root / folder
        if base.is_dir():
            yield from sorted(base.rglob('*.swift'))


class Server:
    def __init__(self, routes):
        self.routes = set(routes)
        self.paths = {}
        for route in routes:
            method, path = route.split(' ', 1)
            self.paths.setdefault(len(path.split('/')), []).append((path.split('/'), method))

    def methods(self, path):
        """Methods master serves for `path`. A server `{}` matches any one segment; an app `{}` (an interpolated or
        numeric segment) matches any one segment as well."""
        parts = path.split('/')
        return {method for segments, method in self.paths.get(len(parts), [])
                if all(a == b or a == '{}' or b == '{}' for a, b in zip(segments, parts))}

    def serves(self, method, path):
        return method in self.methods(path)


def swift_list(text, name):
    """The string entries of `name: [String] = [...]`, plus `"PREFIX/" + ...map` additions as `PREFIX/{}`."""
    text = strip_comments(text)
    head = re.search(r'\b' + re.escape(name) + r':\s*\[String\]\s*=\s*\[', text)
    if not head:
        raise SystemExit(f'check_release_routes: {name} not found')
    end = balanced_end(text, head.end() - 1)
    entries = re.findall(r'"([^"]+)"', text[head.end():end - 1])
    tail = text[end:text.find('\n    public', end) if '\n    public' in text[end:] else len(text)]
    entries += [m + '{}' for m in re.findall(r'"([A-Z]+ /api/[^"]*/)"\s*\+', tail)]
    return entries


def balanced_end(text, start):
    depth, i = 0, start
    while i < len(text):
        c = text[i]
        if c == '"':
            j = i + 1
            while j < len(text) and text[j] != '"':
                j += 2 if text[j] == '\\' else 1
            i = j + 1
            continue
        depth += {'[': 1, ']': -1}.get(c, 0)
        if depth == 0:
            return i + 1
        i += 1
    raise SystemExit('check_release_routes: unbalanced list')


def test_only_routes(root):
    text = (root / TEST_ONLY).read_text()
    routes = [('*', normalize(p)) for p in swift_list(text, 'rawPaths')]
    for entry in swift_list(text, 'signedInRawRoutes'):
        method, path = entry.split(' ', 1)
        routes.append((method, normalize(path)))
    return routes


def reviewed_routes(root):
    text = (root / REVIEWED).read_text()
    routes = [('*', normalize(p)) for p in swift_list(text, 'rawPaths')]
    for name in ('signedInRawRoutes', 'communityReadRawRoutes', 'guestCommunityReadRawRoutes'):
        if name == 'guestCommunityReadRawRoutes' and name not in text:
            continue
        for entry in swift_list(text, name):
            method, path = entry.split(' ', 1)
            routes.append((method, normalize(path)))
    return routes


class RefusedTable:
    """`ChinaReviewedRouteCapability.isBackendMissing`: an exact `.missing` row, else (unless the exact row is live) a
    `.missing` or `backendAbsentGrantPaths` row where `{}` matches one segment and a trailing `/` covers every child."""
    def __init__(self, text):
        self.marks = dict(re.findall(r'^\s*"(/api/[^"]*)": \.(liveInProduction|missing|newBackendOnly)', text, re.M))
        block = re.search(r'backendAbsentGrantPaths: Set<String> = \[(.*?)\n    \]', text, re.S)
        absent = re.findall(r'"([^"]+)"', strip_comments(block.group(1))) if block else []
        self.patterns = []
        for key in [k for k, v in self.marks.items() if v == 'missing'] + sorted(absent):
            prefix = len(key) > 1 and key.endswith('/')
            self.patterns.append(((key[:-1] if prefix else key).split('/'), prefix))

    def refuses(self, path):
        if self.marks.get(path) == 'missing':
            return True
        if self.marks.get(path) == 'liveInProduction':
            return False
        parts = path.split('/')
        for segments, prefix in self.patterns:
            if (len(parts) > len(segments)) if prefix else (len(parts) == len(segments)):
                if all(a == '{}' or a == b for a, b in zip(segments, parts)):
                    return True
        return False


def run(root, update_baseline=False, list_missing=False, update_known=False):
    root = pathlib.Path(root)
    errors = []
    data = json.loads((root / SERVER).read_text())
    if set(data) != {'commit', 'routes'} or not re.fullmatch(r'[0-9a-f]{40}', data.get('commit', '')):
        errors.append(f'{SERVER}: expected exactly "commit" (a full hash) and "routes"')
    server = Server(data.get('routes', []))

    # 1 and 2
    for method, path in test_only_routes(root):
        served = server.methods(path) if method == '*' else ({method} & server.methods(path))
        if served:
            errors.append(f'TEST-only route is served by master: {"/".join(sorted(served))} {path} '
                          f'(move it to {REVIEWED})')
    for method, path in reviewed_routes(root):
        if not (server.methods(path) if method == '*' else server.serves(method, path)):
            errors.append(f'Release-reviewed route is not served by master: {method} {path} (remove it from {REVIEWED})')

    # 3
    allow = json.loads((root / ALLOWLIST).read_text())
    test_paths = {path for _, path in test_only_routes(root)}
    users = {}
    refused_users = {}
    table = RefusedTable((root / CAPABILITY).read_text()) if (root / CAPABILITY).exists() else None
    not_served = {}
    excluded = release_excluded_names(root)
    for file in swift_files(root):
        rel = file.relative_to(root).as_posix()
        text = strip_comments(file.read_text(errors='replace'))
        shipped = '' if file.name in excluded else release_source(text)
        for path, line in route_literals(shipped):
            if path in test_paths and rel not in ROUTE_TABLES:
                users.setdefault(path, set()).add(rel)
            elif table and rel not in ROUTE_TABLES and table.refuses(path):
                refused_users.setdefault(path, set()).add(rel)
        for path, line in route_literals(text):
            if not server.methods(path):
                not_served.setdefault(path, []).append(f'{rel}:{line}')
    for path, files in sorted(users.items()):
        entry = allow.get(path)
        if not entry or not str(entry.get('reason', '')).strip():
            errors.append(f'TEST-only route {path} is named by Release code {sorted(files)} and has no allow-list reason '
                          f'in {ALLOWLIST}')
            continue
        extra = files - set(entry.get('files', []))
        if extra:
            errors.append(f'TEST-only route {path} is named by Release code not on its allow list: {sorted(extra)}')
    for path in sorted(set(allow) - set(users)):
        errors.append(f'{ALLOWLIST}: {path} is no longer named by Release code (or no longer TEST-only); remove it')

    # 4
    known_file = root / KNOWN_REFUSED
    if update_known:
        known_file.write_text(json.dumps({p: sorted(f) for p, f in sorted(refused_users.items())}, indent=1) + '\n')
    known = json.loads(known_file.read_text()) if known_file.exists() else {}
    for path, files in sorted(refused_users.items()):
        extra = files - set(known.get(path, []))
        if extra:
            errors.append(f'Release code {sorted(extra)} names {path}, which the Release route table refuses; '
                          f'not in {KNOWN_REFUSED} (the list may only get shorter)')
    for path, files in sorted(known.items()):
        gone = set(files) - refused_users.get(path, set())
        if gone:
            errors.append(f'{KNOWN_REFUSED}: {path} in {sorted(gone)} is no longer a refused Release call; remove it')

    # 5
    count = len(not_served)
    baseline_file = root / BASELINE
    baseline = json.loads(baseline_file.read_text())['app_route_literals_not_on_master'] if baseline_file.exists() else None
    if update_baseline:
        baseline_file.write_text(json.dumps({'app_route_literals_not_on_master': count}, indent=1) + '\n')
        baseline = count
    if baseline is None:
        errors.append(f'{BASELINE} is missing')
    elif count > baseline:
        errors.append(f'{count} app route literals are not served by master, baseline {baseline} '
                      '(may only go down; --list-missing shows them)')
    if list_missing:
        for path in sorted(not_served):
            print(f'{path}\t{" ".join(not_served[path][:3])}')
    return errors, count, baseline


def main(argv=None):
    parser = argparse.ArgumentParser(description='Release route check')
    parser.add_argument('--root', default=str(ROOT))
    parser.add_argument('--update-baseline', action='store_true')
    parser.add_argument('--list-missing', action='store_true')
    parser.add_argument('--update-known', action='store_true')
    args = parser.parse_args(argv)
    errors, count, baseline = run(args.root, args.update_baseline, args.list_missing, args.update_known)
    for error in errors:
        print('FAIL:', error)
    if not errors:
        note = f' (below baseline {baseline}: lower it with --update-baseline)' if baseline is not None and count < baseline else ''
        print(f'check_release_routes: ok, {count} app route literals not on master{note}')
    return 1 if errors else 0


if __name__ == '__main__':
    sys.exit(main())
