#!/usr/bin/env python3
"""Run QuestifyCoreTests on Linux, one process per XCTest class, in parallel, then the swift-testing
tests in one process; write one xUnit file.

usage: run_linux_tests.py RUNNER TESTS_JSON XUNIT_OUT LOG_OUT [--jobs N] [--timeout S]

RUNNER is the QuestifyCoreLinuxTestRunner executable, TESTS_JSON the class -> tests list written by
make_linux_test_entry.py. Each class runs as `RUNNER QuestifyCoreTests.Class`. When a process dies
(signal, trap, timeout) the test that was running is recorded as failed with the reason, and the
tests of that class that had not run yet are started again, each in a process of its own, so one
crash costs one test. A test that never reports a result is a failure, never a pass.
"""
import argparse
import concurrent.futures as cf
import json
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

MODULE = 'QuestifyCoreTests'
ap = argparse.ArgumentParser()
ap.add_argument('runner'); ap.add_argument('tests'); ap.add_argument('xunit'); ap.add_argument('log')
ap.add_argument('--jobs', type=int, default=os.cpu_count() or 2)
ap.add_argument('--timeout', type=int, default=300)
args = ap.parse_args()
classes = json.load(open(args.tests))

case_re = re.compile(r"^Test Case '(\w+)\.(\w+)' (started at|passed|failed|skipped)(?: \((\d+(?:\.\d+)?) seconds\))?", re.M)
err_re = re.compile(r'^(.*?:\d+): error: (\w+)\.(\w+) : (.*)$', re.M)


# Apple's xctest sets this for every test process; Core (W8Text) reads it to know it runs under
# XCTest. On Linux nothing sets it and NSClassFromString("XCTestCase") is nil, so set it here.
ENV = dict(os.environ, XCTestConfigurationFilePath='/dev/null')


def run(filter_name):
    start = time.time()
    try:
        p = subprocess.run([args.runner, filter_name], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=ENV,
                           timeout=args.timeout, text=True, errors='replace')
        return p.returncode, p.stdout, time.time() - start, False
    except subprocess.TimeoutExpired as e:
        out = e.stdout.decode(errors='replace') if isinstance(e.stdout, bytes) else (e.stdout or '')
        return None, out, time.time() - start, True


def parse(out):
    results, started, messages = {}, None, {}
    for m in err_re.finditer(out):
        messages.setdefault(m.group(3), []).append(f'{m.group(1)}: {m.group(4)}')
    for m in case_re.finditer(out):
        name, what = m.group(2), m.group(3)
        if what == 'started at':
            started = name
        else:
            results[name] = (what, float(m.group(4) or 0))
            started = None
    return results, started, messages


def run_class(cls):
    pending = list(classes[cls])
    record, logs = {}, []
    filt = f'{MODULE}.{cls}'
    single = False
    while pending:
        code, out, secs, timed_out = run(filt)
        logs.append(f'### {filt} (exit {code}, {secs:.1f}s{", TIMEOUT" if timed_out else ""})\n{out}')
        results, started, messages = parse(out)
        for name, (what, t) in results.items():
            record[name] = (what, t, '\n'.join(messages.get(name, [])))
        died = timed_out or code is None or code < 0 or (code != 0 and started) or (code not in (0, 1))
        if died:
            victim = started or (pending[0] if single else None)
            if victim and victim not in record:
                why = 'timed out' if timed_out else f'process ended with {"signal " + str(-code) if code and code < 0 else "exit " + str(code)}'
                tail = '\n'.join(out.strip().splitlines()[-8:])
                record[victim] = ('failed', 0.0, f'{why} while this test ran\n{tail}')
        if single and pending[0] not in record:
            record[pending[0]] = ('failed', 0.0, f'no result from XCTest for this test (exit {code})')
        pending = [n for n in pending if n not in record]
        if not pending:
            break
        if not died and not single:
            # Exit 0/1 but some tests never reported: count them as failed (no result is not a pass).
            for n in pending:
                record[n] = ('failed', 0.0, 'no result from XCTest for this test')
            break
        # After a crash, the rest of the class runs one test per process.
        single = True
        filt = f'{MODULE}.{cls}/{pending[0]}'
    return cls, record, ''.join(logs)


t0 = time.time()
records, logs = {}, {}
with cf.ThreadPoolExecutor(max_workers=args.jobs) as pool:
    for i, (cls, record, log) in enumerate(pool.map(run_class, sorted(classes)), 1):
        records[cls], logs[cls] = record, log
        if i % 200 == 0:
            print(f'[{i}/{len(classes)}] classes done, {time.time() - t0:.0f}s', flush=True)

# swift-testing (@Test) tests of the same module: one process, as `swift test` runs them.
st_xml = args.xunit + '.swift-testing.xml'
st_start = time.time()
try:
    st = subprocess.run([args.runner, '--xunit-output', st_xml], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                        env=dict(ENV, QUESTIFY_SWIFT_TESTING='1'), timeout=args.timeout, text=True, errors='replace')
    st_code, st_out = st.returncode, st.stdout
except subprocess.TimeoutExpired as e:
    st_code, st_out = None, (e.stdout.decode(errors='replace') if isinstance(e.stdout, bytes) else (e.stdout or '')) + '\nTIMEOUT'
st_cases = []
if os.path.exists(st_xml):
    st_cases = list(ET.parse(st_xml).getroot().iter('testcase'))

with open(args.log, 'w') as f:
    for cls in sorted(logs):
        f.write(logs[cls])
    f.write(f'### swift-testing (exit {st_code}, {time.time() - st_start:.1f}s)\n{st_out}')

suites = ET.Element('testsuites')
suite = ET.SubElement(suites, 'testsuite', name=MODULE)
total = failed = skipped = 0
for cls in sorted(records):
    for name in classes[cls]:
        what, t, msg = records[cls].get(name, ('failed', 0.0, 'no result'))
        case = ET.SubElement(suite, 'testcase', classname=f'{MODULE}.{cls}', name=name, time=f'{t:.3f}')
        total += 1
        if what == 'failed':
            failed += 1
            ET.SubElement(case, 'failure', message=(msg.splitlines() or ['failed'])[0][:500]).text = msg
            print(f"Test Case '{cls}.{name}' failed: {(msg.splitlines() or [''])[0][:300]}")
        elif what == 'skipped':
            skipped += 1
            ET.SubElement(case, 'skipped')
for case in st_cases:
    suite.append(case)
    total += 1
    if case.find('failure') is not None or case.find('error') is not None:
        failed += 1
        print(f"Test '{case.get('classname')}.{case.get('name')}' failed (swift-testing)")
    elif case.find('skipped') is not None:
        skipped += 1
if st_code != 0 and not any(c.find('failure') is not None for c in st_cases):
    # The swift-testing process failed without naming a test (crash, timeout, no result file).
    case = ET.SubElement(suite, 'testcase', classname=f'{MODULE}.swift-testing', name='run', time='0')
    ET.SubElement(case, 'failure', message=f'swift-testing run ended with exit {st_code}').text = st_out[-4000:]
    total += 1; failed += 1
    print(f'swift-testing run failed (exit {st_code})')
suite.set('tests', str(total)); suite.set('failures', str(failed)); suite.set('errors', '0'); suite.set('skipped', str(skipped))
ET.ElementTree(suites).write(args.xunit, encoding='utf-8', xml_declaration=True)
print(f'Executed {total} tests ({len(st_cases)} swift-testing), with {failed} failures, {skipped} skipped, in {time.time() - t0:.0f}s ({args.jobs} jobs)')
