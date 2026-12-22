"""Tests for check_missing_return.py: small sources, the fault of batch 14, and the repository itself."""
import os
import textwrap
import unittest

import check_missing_return as missing

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def lines(source):
    return [line for _, line, _ in missing.check_source("A.swift", textwrap.dedent(source))]


class Caught(unittest.TestCase):
    def test_the_fault_of_batch_14(self):
        """U3ChatLive.swift, 22 December 2026: `error: missing return in instance method expected to return 'Bool'`."""
        self.assertEqual(lines("""
        final class Live {
            @discardableResult
            func discard(_ localID: String) -> Bool {
                guard let index = pending.firstIndex(where: { $0.localID == localID }) else { return false }
                pending.remove(at: index)
                push()
            }
        }
        """), [4])

    def test_getter(self):
        self.assertEqual(lines("""
        struct S {
            var total: Int {
                let a = 1
                a + 1
            }
        }
        """), [3])

    def test_async_throws_generic_and_tuple_results(self):
        self.assertEqual(lines("""
        func a<T: P>(_ x: T) async throws -> [T] {
            let y = try await load(x)
            [y]
        }
        func b(_ x: Int) -> (Int, String) {
            log(x)
            log(x + 1)
        }
        func c<T>(_ x: T) throws(Bad) -> T where T: P {
            log(x)
            x
        }
        """), [2, 6, 10])


class Allowed(unittest.TestCase):
    def test_one_expression(self):
        self.assertEqual(lines('''
        func a() -> Int { 1 }
        func b() -> [Int] {
            values
                .filter { $0 > 1 }
                .map { $0 + 1 }
        }
        func c(_ x: Bool) -> Int {
            x
                ? 1
                : 2
        }
        func d() -> String {
            """
            {"a": 1,
             "b": 2}
            """
        }
        func e() -> Int { log(); return 1 }
        '''), [])

    def test_ends_that_return(self):
        self.assertEqual(lines("""
        func a() -> Int {
            log()
            return 1
        }
        func b() throws -> Int {
            log()
            throw Bad.one
        }
        func c() -> Int {
            log()
            fatalError("no")
        }
        func d(_ x: Bool) -> Int {
            log()
            if x { return 1 } else { return 2 }
        }
        func e(_ x: K) -> Int {
            log()
            switch x {
            case .a: return 1
            case .b: return 2
            }
        }
        func f() -> Bool {
            log()
            state = .ready; changed?(); return true
        }
        func g() -> Int {
            log()
            return one
                + two
        }
        """), [])

    def test_no_result_builders_requirements_and_conditions(self):
        self.assertEqual(lines("""
        protocol P {
            func a() -> Int
            func b(_ x: Int) async throws -> String
            var c: Int { get }
        }
        struct V: View {
            var body: some View {
                Text("a")
                Text("b")
            }
            @ViewBuilder func rows(_ x: Int) -> some View {
                Text("a")
                Text("b")
            }
            @CheinRowBuilder
            private func more() -> [Row] {
                Row(1)
                Row(2)
            }
            func none() {
                log()
                log()
            }
            func void() -> Void {
                log()
                log()
            }
            var live: Bool {
                #if DEBUG
                return true
                #else
                return false
                #endif
            }
            var size: Int {
                get { 1 }
                set { log() }
            }
        }
        """), [])


class Tree(unittest.TestCase):
    def test_repository_has_no_finding(self):
        findings, _ = missing.check(ROOT)
        self.assertEqual(findings, [], "\n".join(f"{p}:{n}: {m}" for p, n, m in findings))


if __name__ == "__main__":
    unittest.main()
