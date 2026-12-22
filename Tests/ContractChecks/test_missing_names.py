"""Tests for check_missing_names.py: small sources, the fault of batch 16, and the repository itself."""
import os
import textwrap
import unittest

import check_missing_names as missing

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def names(*sources):
    return [name for _, _, name in missing.check_sources({f"{i}.swift": textwrap.dedent(s) for i, s in enumerate(sources)})]


class Caught(unittest.TestCase):
    def test_the_fault_of_batch_16(self):
        """L01Login.swift, 22 December 2026: `type 'L01PhoneLinkCopy' has no member 'subtitle'`."""
        found = missing.check_sources({
            "CheinCopy.swift": "public struct CheinCopy {}\n",
            "L01PhoneLink.swift": 'public enum L01PhoneLinkCopy {\n    static let title = CheinCopy(zh: "绑定手机号", en: "Link your phone")\n}\n',
            "L01Login.swift": "struct Login {\n    var title: String { L01PhoneLinkCopy.title.text(lang) }\n"
                              "    var line: String { L01PhoneLinkCopy.subtitle.text(lang) }\n}\n",
        })
        self.assertEqual(found, [("L01Login.swift", 3, "L01PhoneLinkCopy.subtitle")])

    def test_a_removed_case_a_removed_function_and_a_use_inside_a_string(self):
        self.assertEqual(names("enum Step: String { case one, two }\nstruct Reader { static func read() {} }",
                               'let a = Step.three\nlet b = Reader.write()\nlet c = "\\(Step.four)"'),
                         ["Step.three", "Reader.write", "Step.four"])

    def test_a_removed_type(self):
        self.assertEqual(names("struct L01Header: View {}", "let a = L01Header()\nlet b = L01Footer()\nlet c: CheinGone? = nil"),
                         ["L01Footer", "CheinGone"])


class Quiet(unittest.TestCase):
    def test_every_way_to_declare_a_name(self):
        self.assertEqual(names("""
        enum Kind { case a, b(Int), c; case d
            static let e = 1, f = 2
            static let raw = #"{"id": "}"}"#, g = 3
            static func h() {} }
        extension Kind { static var i: Int { 1 } }
        """, "let all = [Kind.a, .b(1), Kind.c, Kind.d, Kind.e, Kind.f, Kind.g, Kind.h, Kind.i, Kind.self, Kind.b(2)]"), [])

    def test_names_from_a_protocol_or_superclass_in_the_repository(self):
        self.assertEqual(names("protocol P {}\nextension P { static var shared: Int { 1 } }\nstruct S: P {}\nclass A { static let x = 1 }\nclass B: A {}",
                               "let a = S.shared + B.x"), [])

    def test_modules_and_types_of_others(self):
        self.assertEqual(missing.check_sources({"A.swift": "import L01Frame\nlet a = L01Frame.Thing()\nlet b = UnknownKit()"}, {"L01Frame"}), [])

    def test_a_parent_this_check_cannot_see(self):
        self.assertEqual(names("final class Page: UIViewController {}", "let a = Page.anything"), [])

    def test_generic_names_typealiases_apple_types_and_comments(self):
        self.assertEqual(names("struct Item {}\nfunc load<Item: Decodable>(_ type: Item.Type) { Item.decode() }", "// Item.gone"), [])
        self.assertEqual(names("struct Row {}\ntypealias Row = Other", "let a = Row.gone"), [])
        self.assertEqual(names("struct Host { enum Color { case mine } }", "let a = Color.clear"), [])


class Repository(unittest.TestCase):
    def test_no_name_is_missing(self):
        self.assertEqual(missing.main(ROOT), 0)


if __name__ == "__main__":
    unittest.main()
