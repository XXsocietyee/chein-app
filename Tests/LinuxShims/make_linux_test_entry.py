#!/usr/bin/env python3
"""Linux only: build the XCTest entry point for QuestifyCoreTests from SwiftPM's own test list.

usage: make_linux_test_entry.py BUILD_DIR OUT_DIR

SwiftPM finds every XCTest method (from the index store) and writes them to
<BUILD_DIR>/**/QuestifyCorePackageDiscoveredTests.derived/QuestifyCoreTests.swift as
`static let __allTests__X = [("a", a), ("b", asyncTest(b))]`. In a @MainActor class that has both
sync and async tests, the elements have two types and that file does not compile (Swift 6.3).
This script copies the file into OUT_DIR (the source folder of the Linux-only runner target),
writes the element type out for each list (the type XCTest's testCase(_:) takes anyway), adds an
XCTMain entry point, and writes tests.json (class -> test names) for run_linux_tests.py. No test
is added, dropped or renamed: the script checks that the copy names exactly the tests SwiftPM
found, and fails otherwise.
"""
import pathlib
import re
import sys

import json

build, out_dir = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
found = [p for p in build.glob('**/QuestifyCorePackageDiscoveredTests.derived/QuestifyCoreTests.swift')]
if len(found) != 1:
    sys.exit(f'expected one generated QuestifyCoreTests.swift under {build}, found {len(found)}')
text = found[0].read_text()

head = re.compile(r'static nonisolated\(unsafe\) let __allTests__(\w+) = \[')
patched, lists = head.subn(lambda m: f'static nonisolated(unsafe) let __allTests__{m.group(1)}: [(String, ({m.group(1)}) -> () throws -> Void)] = [', text)
if lists == 0 or 'func __QuestifyCoreTests__allTests()' not in patched:
    sys.exit('generated test list has an unexpected shape; SwiftPM changed its output')

entry_re = re.compile(r'^\s+\("(test\w*)", ', re.M)
if entry_re.findall(text) != entry_re.findall(patched):
    sys.exit('patched list differs from the generated one')

patched += '''
import Foundation
#if canImport(Testing)
import Testing
#endif

@main
struct QuestifyCoreLinuxTestMain {
    static func main() {
        #if canImport(Testing)
        // The swift-testing tests (@Test) of the same module, the way `swift test` starts them.
        if ProcessInfo.processInfo.environment["QUESTIFY_SWIFT_TESTING"] == "1" {
            Task { let code: CInt = await Testing.__swiftPMEntryPoint(); exit(code) }
            dispatchMain()
        }
        #endif
        XCTMain(__QuestifyCoreTests__allTests())
    }
}
'''
tests = {}
for block in re.finditer(r'let __allTests__(\w+)[^=]*= \[(.*?)\n    \]', text, re.S):
    tests[block.group(1)] = re.findall(r'\("(\w+)", ', block.group(2))
if sum(map(len, tests.values())) != len(entry_re.findall(text)) or len(tests) != lists:
    sys.exit('could not read the class/test list back from the generated file')
out_dir.mkdir(parents=True, exist_ok=True)
(out_dir / 'QuestifyCoreLinuxTestMain.swift').write_text(patched)
(out_dir / 'tests.json').write_text(json.dumps(tests, indent=0, sort_keys=True))
print(f'{lists} test classes, {sum(map(len, tests.values()))} test methods -> {out_dir}')
