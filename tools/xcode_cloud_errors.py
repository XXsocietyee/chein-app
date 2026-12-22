#!/usr/bin/env python3
"""Print the unique build errors of an Xcode result bundle as 'file:line: error: text'.

  python3 tools/xcode_cloud_errors.py <path.xcresult> [repository root]

Used by ci_scripts/ci_post_xcodebuild.sh after a failed Xcode Cloud build, so the errors sit at the very end of the
log. Reads the bundle with `xcrun xcresulttool` (Xcode 16+ `get build-results`, else the legacy JSON). Never fails:
anything unreadable prints one note and exits 0.
"""
import json
import subprocess
import sys
import urllib.parse

LIMIT = 200


def run(arguments):
    try:
        done = subprocess.run(arguments, capture_output=True, text=True, timeout=120)
    except (OSError, subprocess.SubprocessError):
        return None
    if done.returncode != 0 or not done.stdout.strip():
        return None
    try:
        return json.loads(done.stdout)
    except ValueError:
        return None


def location(url, root):
    """file:///repo/App/X.swift#StartingLineNumber=41&... -> App/X.swift:42 (xcresult lines start at 0)."""
    if not url:
        return ''
    parsed = urllib.parse.urlparse(url)
    path = urllib.parse.unquote(parsed.path) if parsed.scheme == 'file' else url.split('#')[0]
    if root and path.startswith(root.rstrip('/') + '/'):
        path = path[len(root.rstrip('/')) + 1:]
    fragment = urllib.parse.parse_qs(parsed.fragment)
    line = fragment.get('StartingLineNumber', [''])[0]
    if line.isdigit():
        return f'{path}:{int(line) + 1}'
    return path


def modern(bundle, root):
    data = run(['xcrun', 'xcresulttool', 'get', 'build-results', '--path', bundle, '--format', 'json'])
    if not isinstance(data, dict) or not isinstance(data.get('errors'), list):
        return None
    return [(location(item.get('sourceURL', ''), root), item.get('message', '')) for item in data['errors'] if isinstance(item, dict)]


def legacy(bundle, root):
    data = None
    for arguments in (['xcrun', 'xcresulttool', 'get', '--legacy', '--format', 'json', '--path', bundle],
                      ['xcrun', 'xcresulttool', 'get', '--format', 'json', '--path', bundle]):
        data = run(arguments)
        if data is not None:
            break
    if not isinstance(data, dict):
        return None
    summaries = ((data.get('issues') or {}).get('errorSummaries') or {}).get('_values') or []
    found = []
    for item in summaries:
        message = ((item.get('message') or {}).get('_value')) or ''
        url = (((item.get('documentLocationInCreatingWorkspace') or {}).get('url') or {}).get('_value')) or ''
        found.append((location(url, root), message))
    return found


def main(argv):
    if not argv:
        print('note: no result bundle path; no error summary.')
        return 0
    bundle = argv[0]
    root = argv[1] if len(argv) > 1 else ''
    errors = modern(bundle, root)
    if errors is None:
        errors = legacy(bundle, root)
    if errors is None:
        print(f'note: could not read {bundle} with xcresulttool; no error summary.')
        return 0
    lines, seen = [], set()
    for where, message in errors:
        message = ' '.join(str(message).split())
        line = f'{where}: error: {message}' if where else f'error: {message}'
        if line not in seen:
            seen.add(line)
            lines.append(line)
    print(f'==== {len(lines)} unique build error(s) ====')
    for line in lines[:LIMIT]:
        print(line)
    if len(lines) > LIMIT:
        print(f'... {len(lines) - LIMIT} more')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Exception as error:  # never fail the build because of the summary
        print(f'note: error summary failed ({type(error).__name__}); the build result is unchanged.')
        sys.exit(0)
