"""Tests for check_duplicate_members.py: small in-memory modules, the repository itself, and one commit in history."""
import os
import subprocess
import textwrap
import unittest

import check_duplicate_members as dup

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
NOTCH_COMMIT = "d871e4dea6ce0f556f93e9d4d33c8f53a5d670b7"
NOTCH_FILE = "CheinUI/Sources/L01Frame/L01RoamTabTokens.swift"


def run(files):
    """files: {relative path: Swift source}. Returns [(path, line)]."""
    return [(p, line) for p, line, _ in dup.check_sources((p, textwrap.dedent(s)) for p, s in files.items())]


A = "CheinUI/Sources/L01Frame/A.swift"
B = "CheinUI/Sources/L01Frame/B.swift"


class Caught(unittest.TestCase):
    def test_notch_static_let_twice_in_one_enum(self):
        src = """
        enum RoamTabTokens {
            static let notch = grey(0x070707)
            static let ink = grey(0x111111)
            /// `notch` 12 at x 86
            static let notch: CGFloat = 12
        }
        """
        self.assertEqual(run({A: src}), [(A, 6)])

    def test_type_and_extension_in_another_file(self):
        self.assertEqual(run({A: "struct Card {\n    var title: String\n}\n",
                              B: "import SwiftUI\nextension Card {\n    var title: String { \"x\" }\n}\n"}),
                         [(B, 3)])

    def test_two_extensions_in_one_module(self):
        self.assertEqual(run({A: "extension Color {\n    static let brand = Color.red\n}\n",
                              B: "public extension Color {\n    static var brand: Color { .blue }\n}\n"}),
                         [(B, 2)])

    def test_duplicate_enum_case(self):
        src = """
        enum Tab: String {
            case home, chat
            case profile = "me"
            case chat
        }
        """
        self.assertEqual(run({A: src}), [(A, 5)])

    def test_duplicate_case_with_same_labels(self):
        self.assertEqual(run({A: "enum E {\n    case a(x: Int)\n    case a(x: String)\n}\n"}), [(A, 3)])

    def test_comma_list_and_modifiers(self):
        src = """
        struct S {
            @State private(set) var a = 1, b = 2
            nonisolated(unsafe) static var c = 0
            static nonisolated(unsafe) var c = 1
            public let b: Int
        }
        """
        self.assertEqual(run({A: src}), [(A, 5), (A, 6)])

    def test_private_members_in_one_file(self):
        self.assertEqual(run({A: "struct S {\n    private let a = 1\n}\nextension S {\n    private var a: Int { 2 }\n}\n"}),
                         [(A, 5)])

    def test_same_if_condition_in_two_files(self):
        self.assertEqual(run({A: "#if DEBUG\nextension S {\n    static let demo = 1\n}\n#endif\n",
                              B: "#if DEBUG\nextension S {\n    static let demo = 2\n}\n#endif\n"}), [(B, 3)])

    def test_conditional_and_unconditional(self):
        self.assertEqual(run({A: "struct S {\n    let a = 1\n    #if DEBUG\n    let a = 2\n    #endif\n}\n"}),
                         [(A, 4)])

    def test_nested_type(self):
        src = "enum Outer {\n    enum Inner {\n        static let x = 1\n    }\n}\nextension Outer.Inner {\n    static let x = 2\n}\n"
        self.assertEqual(run({A: src}), [(A, 7)])

    def test_same_function_twice(self):
        """Two PRs each added this function on 22 December 2026; git merged both without a conflict."""
        src = """
        enum LinkPage {
            static func request(_ link: PageLink) -> OpenRequest? {
                nil
            }

            static func request(
                _ page: PageLink
            ) -> OpenRequest? {
                nil
            }
        }
        """
        self.assertEqual(run({"App/Link.swift": src}), [("App/Link.swift", 7)])

    def test_same_function_or_init_in_an_extension(self):
        self.assertEqual(run({A: "struct S {\n    func f(_ x: Int = 1) async throws {}\n    init(a: Int) {}\n}\n",
                              B: "extension S {\n    func f(_ y: Int) async throws {}\n    init(a b: Int) {}\n}\n"}),
                         [(B, 2), (B, 3)])

    def test_same_function_in_a_test_target(self):
        path = "Tests/AppUnitTests/LinkTests.swift"
        self.assertEqual(run({path: "final class LinkTests: XCTestCase {\n    func testA() {}\n    func testA() {}\n}\n"}),
                         [(path, 3)])


class Allowed(unittest.TestCase):
    def assertSilent(self, files):
        self.assertEqual(run(files), [])

    def test_protocol_requirement_and_default(self):
        self.assertSilent({A: "protocol P {\n    var title: String { get }\n    static var kind: Int { get }\n}\n",
                           B: "extension P {\n    var title: String { \"\" }\n    static var kind: Int { 0 }\n}\n"})

    def test_private_members_in_different_files(self):
        self.assertSilent({A: "extension String {\n    private var trimmed: String { self }\n}\n",
                           B: "private extension String {\n    var trimmed: String { self }\n}\n"
                              "extension String {\n    fileprivate static let x = 1\n}\n",
                           "CheinUI/Sources/L01Frame/C.swift": "extension String {\n    static let x = 2\n}\n"})

    def test_private_types_with_same_name_in_different_files(self):
        self.assertSilent({A: "private enum Tokens {\n    static let gap = 1\n    case a\n}\n"
                              "extension Tokens {\n    static let line = 1\n}\n",
                           B: "fileprivate enum Tokens {\n    static let gap = 2\n    case a\n}\n"
                              "extension Tokens {\n    static let line = 2\n}\n",
                           "CheinUI/Sources/L01Frame/C.swift":
                               "struct Host {\n    private struct Row {\n        let id: Int\n    }\n}\n",
                           "CheinUI/Sources/L01Frame/D.swift":
                               "extension Host {\n    private struct Row {\n        let id: Int\n    }\n}\n"})

    def test_same_nested_type_name_in_different_outer_types(self):
        self.assertSilent({A: "enum L01 {\n    enum Tokens {\n        static let gap = 1\n    }\n}\n"
                              "enum L02 {\n    enum Tokens {\n        static let gap = 2\n    }\n}\n",
                           B: "extension L01.Tokens {\n    static let line = 1\n}\nextension L02.Tokens {\n"
                              "    static let line = 2\n}\n"})

    def test_local_variables(self):
        src = """
        struct V: View {
            let size: CGFloat
            var body: some View {
                let size = 2
                return Text("\\(size)")
            }
            var width: CGFloat {
                get { let size = 1; return size }
                set { var size = newValue; size += 1 }
            }
            func f() {
                let size = 3
                struct Local { let size = 4; let size2 = 5 }
                items.forEach { item in let size = item }
            }
            init(size: CGFloat) { self.size = size; let size = 0 }
            let action: () -> Void = { let size = 1; _ = size }
        }
        """
        self.assertSilent({A: src})

    def test_if_else_branches(self):
        src = """
        struct S {
            #if canImport(UIKit)
            @State private var pressing = false
            static let edge: CGFloat = 1
            #elseif os(macOS)
            @GestureState private var pressing = false
            static let edge: CGFloat = 2
            #else
            var pressing = false
            static let edge: CGFloat = 3
            #endif
        }
        #if DEBUG
        extension S { static let demo = 1 }
        #endif
        #if !DEBUG
        extension S { static let demo = 2 }
        #endif
        """
        self.assertSilent({A: src, B: "#if os(iOS)\nextension S {\n    static let demo = 3\n}\n#else\n"
                                      "extension S {\n    static let demo = 4\n}\n#endif\n"})

    def test_extensions_with_different_where_clauses(self):
        self.assertSilent({A: "struct Box<T> {\n    let value: T\n}\nextension Box where T == Int {\n"
                              "    var label: String { \"int\" }\n}\n",
                           B: "extension Box where T == String {\n    var label: String { value }\n}\n"
                              "extension Box<Double> {\n    var label: String { \"d\" }\n}\n"})

    def test_overloaded_functions_and_inits(self):
        self.assertSilent({A: "struct S {\n    func f(_ x: Int) {}\n    func f(_ x: String) {}\n    init() {}\n"
                              "    init(a: Int) {}\n    subscript(i: Int) -> Int { i }\n    subscript(s: String) -> Int { 0 }\n}\n"})

    def test_functions_that_may_exist_twice(self):
        self.assertSilent({A: "struct S {\n    func f(_ x: Int) -> Int { 0 }\n    func f(_ x: Int) -> String { \"\" }\n"
                              "    func f(_ x: Int) async -> Int { 0 }\n    static func f(_ x: Int) -> Int { 0 }\n"
                              "    func f(x: Int) -> Int { 0 }\n    func g<T: P>(_ x: T) {}\n    func g<T: Q>(_ x: T) {}\n"
                              "    func h<T>(_ x: T) where T: P {}\n    func h<T>(_ x: T) where T: Q {}\n"
                              "    @available(iOS 26, *)\n    func k() {}\n    @available(iOS, obsoleted: 26)\n    func k() {}\n}\n"})

    def test_function_requirement_default_and_if_branches(self):
        self.assertSilent({A: "protocol P {\n    func load() async\n}\nstruct S {\n#if DEBUG\n    func d() {}\n#else\n"
                              "    func d() {}\n#endif\n}\n",
                           B: "extension P {\n    func load() async {}\n}\n"})

    def test_private_functions_and_types_in_different_files(self):
        self.assertSilent({A: "extension String {\n    private func cut() {}\n}\nprivate struct Row {\n    func body() {}\n}\n",
                           B: "private extension String {\n    func cut() {}\n}\nprivate struct Row {\n    func body() {}\n}\n"})

    def test_static_and_instance_with_same_name(self):
        self.assertSilent({A: "struct S {\n    static let shared = S()\n    let shared = 1\n    class var c: Int { 1 }\n}\n"})

    def test_enum_cases_with_different_labels(self):
        self.assertSilent({A: "enum E {\n    case a(x: Int)\n    case a(y: Int)\n    case b\n    case b(Int)\n}\n"})

    def test_different_modules_and_comments(self):
        self.assertSilent({A: "extension Color {\n    static let brand = Color.red\n}\n",
                           "CheinUI/Sources/L02Discover/A.swift": "extension Color {\n    static let brand = Color.blue\n}\n",
                           "App/X.swift": "extension Color {\n    static let brand = Color.blue\n    // static let brand\n"
                                          "    var s: String { \"static let brand = 1\" }\n}\n",
                           "Core/X.swift": "extension Color {\n    static let brand = Color.blue\n}\n",
                           "Tests/CoreTests/X.swift": "extension Color {\n    static let brand = 1\n}\n",
                           "Tests/AppUnitTests/X.swift": "extension Color {\n    static let brand = 1\n}\n"})

    def test_same_names_in_types_with_same_name_inside_functions(self):
        self.assertSilent({A: "func a() {\n    struct Row { let id = 1 }\n}\nfunc b() {\n    struct Row { let id = 2 }\n}\n"})


class Tree(unittest.TestCase):
    def test_repository_has_no_finding(self):
        findings = dup.check(ROOT)
        self.assertEqual(findings, [], "\n".join(f"{p}:{line}: {m}" for p, line, m in findings))

    def test_notch_commit_reports_exactly_the_notch_line(self):
        """At d871e4dea a Mac build failed on the second `static let notch`; the check must report it and only it."""
        try:
            listing = subprocess.run(["git", "-C", ROOT, "ls-tree", "-r", "--name-only", NOTCH_COMMIT],
                                     capture_output=True, text=True, check=True).stdout.split("\n")
        except (OSError, subprocess.CalledProcessError):
            self.skipTest(f"commit {NOTCH_COMMIT[:9]} is not in this clone (shallow checkout)")
        paths = [p for p in listing if p.endswith(".swift") and dup.module_of(p)]
        batch = subprocess.run(["git", "-C", ROOT, "cat-file", "--batch"], input="".join(
            f"{NOTCH_COMMIT}:{p}\n" for p in paths).encode(), capture_output=True, check=True).stdout
        sources, k = [], 0
        for p in paths:
            header_end = batch.index(b"\n", k)
            size = int(batch[k:header_end].split()[2])
            sources.append((p, batch[header_end + 1:header_end + 1 + size].decode("utf-8", "replace")))
            k = header_end + 1 + size + 1
        findings = dup.check_sources(sources)
        self.assertEqual([(p, line) for p, line, _ in findings], [(NOTCH_FILE, 75)], findings)
        self.assertIn("static let notch", findings[0][2])


if __name__ == "__main__":
    unittest.main()
