#!/usr/bin/env python3
"""Print a Markdown summary (counts + failing tests + compile errors) for one suite.

usage: xcresult_summary.py NAME RESULT LOG
RESULT is an .xcresult bundle (xcodebuild) or an xUnit .xml (swift test).
Counts that cannot be read are printed as UNKNOWN, never as zero.
"""
import json
import pathlib
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

name, result, log = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
counts = {}

if result.suffix == '.xcresult' and result.exists():
    try:
        raw = subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', str(result)],
                             capture_output=True, text=True, check=True).stdout
        d = json.loads(raw)
        counts = {k: d.get(k) for k in ('result', 'totalTestCount', 'passedTests', 'failedTests', 'skippedTests')}
    except Exception as e:  # noqa: BLE001
        counts = {'error': str(e)[:200]}
elif result.suffix == '.xml' and result.exists():
    total = failed = skipped = 0
    for suite in ET.parse(result).getroot().iter('testsuite'):
        total += int(suite.get('tests', 0))
        failed += int(suite.get('failures', 0)) + int(suite.get('errors', 0))
        skipped += int(suite.get('skipped', 0))
    counts = {'result': 'Failed' if failed else 'Passed', 'totalTestCount': total,
              'passedTests': total - failed - skipped, 'failedTests': failed, 'skippedTests': skipped}

text = log.read_text(errors='replace') if log.exists() else ''
failed_cases = sorted(set(re.findall(r"Test Case '-\[(\S+ \S+)\]' failed", text)))
failed_cases += sorted(set(re.findall(r"✘ Test (\S+) .*failed", text)))
errors = sorted(set(re.findall(r"^(\S+\.swift:\d+:\d+: error: .*)$", text, re.M)))

print(f'### {name}')
print('```')
print(json.dumps(counts) if counts else '{"result": "UNKNOWN (no result file)"}')
print('```')
if errors:
    print(f'<details><summary>{len(errors)} compile errors</summary>\n\n```')
    print('\n'.join(errors[:200]))
    print('```\n</details>')
if failed_cases:
    print(f'<details><summary>{len(failed_cases)} failing tests</summary>\n\n```')
    print('\n'.join(failed_cases[:500]))
    print('```\n</details>')
