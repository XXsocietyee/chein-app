#!/usr/bin/env python3
"""Gate for the core-linux job.

usage: check_known_failures.py XUNIT LOG KNOWN_LIST

Exit 0 when every failing test is in KNOWN_LIST; exit 1 when a test outside the list fails, when
the xUnit file is missing or empty, or when the log shows a crash/abort without a result.
A listed test that passes is reported as a warning (remove it from the list).
"""
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

xunit, log, known_path = map(pathlib.Path, sys.argv[1:4])


def load_known(path):
    known = {}
    for raw in path.read_text().splitlines():
        line = raw.split('#', 1)[0].strip()
        if not line:
            continue
        name, _, reason = raw.partition('#')
        known[name.strip()] = reason.strip()
    return known


known = load_known(known_path)
if not xunit.exists() or xunit.stat().st_size == 0:
    print(f'::error::no xUnit result at {xunit}; the test run did not finish')
    sys.exit(1)

ran, failed = set(), set()
for case in ET.parse(xunit).getroot().iter('testcase'):
    cls = case.get('classname', '')
    name = f"{cls.split('.')[-1]}.{case.get('name', '')}"
    ran.add(name)
    if case.find('failure') is not None or case.find('error') is not None:
        failed.add(name)

text = log.read_text(errors='replace') if log.exists() else ''
for m in re.finditer(r"Test Case '-?\[?(?:\S+\.)?(\w+)[ .](\w+)\]?' failed", text):
    failed.add(f'{m.group(1)}.{m.group(2)}')
if re.search(r'(Fatal error|Exited with (signal|unexpected) |Segmentation fault|Illegal instruction)', text):
    print('::error::the test process crashed; see the log')
    sys.exit(1)

unexpected = sorted(failed - set(known))
expected = sorted(failed & set(known))
now_passing = sorted(n for n in known if n in ran and n not in failed)
not_run = sorted(n for n in known if n not in ran)

print(f'tests run: {len(ran)}, failed: {len(failed)}, listed: {len(known)}')
for n in expected:
    print(f'known Linux-only failure: {n} ({known[n]})')
for n in now_passing:
    print(f'::warning title=Listed test passes on Linux::{n} passes now; remove it from {known_path}')
for n in not_run:
    print(f'::warning title=Listed test did not run::{n} is listed but was not in the result')
for n in unexpected:
    print(f'::error title=Linux test failure::{n}')
sys.exit(1 if unexpected else 0)
