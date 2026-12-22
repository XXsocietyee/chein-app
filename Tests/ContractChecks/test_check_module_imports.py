import unittest

from check_module_imports import missing_imports

ROUTE = {"CheinUI/Sources/CheinRoute/CheinSafety.swift": "public enum CheinReportReason { case spam }\nenum CheinInternalOnly {}\n"}


def check(path, source, extra=None):
    return missing_imports({**ROUTE, **(extra or {}), path: source}).get(path, [])


class ModuleImportTests(unittest.TestCase):
    copy = "CheinUI/Sources/L19Games/Copy.swift"

    def test_a_type_of_another_module_needs_its_import(self):
        self.assertEqual(check(self.copy, "import SwiftUI\nlet r: [CheinReportReason] = []\n"), ["CheinReportReason (CheinRoute)"])
        self.assertEqual(check(self.copy, "import CheinRoute\nlet r: [CheinReportReason] = []\n"), [])

    def test_the_app_and_its_tests_are_read_too(self):
        for path in ("App/Report.swift", "Tests/AppUnitTests/ReportTests.swift"):
            self.assertEqual(check(path, "@testable import Questify\nlet r = CheinReportReason.spam\n"), ["CheinReportReason (CheinRoute)"])
            self.assertEqual(check(path, "@testable import CheinRoute\nlet r = CheinReportReason.spam\n"), [])

    def test_the_ui_tests_are_read_too(self):
        """Batch 20: Studio2ResultsModelTests.swift used Studio2Chapter (CheinRoute) with only `@testable import L18Publish`."""
        path = "CheinUI/Tests/L18PublishTests/ResultsTests.swift"
        self.assertEqual(check(path, "@testable import L18Publish\nlet r = CheinReportReason.spam\n"), ["CheinReportReason (CheinRoute)"])
        self.assertEqual(check(path, "import CheinRoute\n@testable import L18Publish\nlet r = CheinReportReason.spam\n"), [])
        other = {"CheinUI/Tests/L19GamesTests/Helper.swift": "public enum CheinTestHelper {}\n"}
        self.assertEqual(check(path, "enum CheinTestHelper {}\nlet h = CheinTestHelper.self\n", other), [])

    def test_comments_strings_and_members_do_not_count(self):
        self.assertEqual(check(self.copy, '// CheinReportReason\n/* CheinReportReason */\nlet a = "CheinReportReason"\nlet b = Other.CheinReportReason.self\n'), [])

    def test_the_same_module_and_an_own_type_need_no_import(self):
        self.assertEqual(check("CheinUI/Sources/CheinRoute/Other.swift", "let r = CheinReportReason.spam\n"), [])
        self.assertEqual(check(self.copy, "enum CheinReportReason {}\nlet r = CheinReportReason.self\n"), [])

    def test_a_reexported_module_counts_as_imported(self):
        extra = {"CheinUI/Sources/CheinApp/Exports.swift": "@_exported import CheinRoute\n"}
        self.assertEqual(check("App/Report.swift", "import CheinApp\nlet r = CheinReportReason.spam\n", extra), [])


if __name__ == "__main__":
    unittest.main()
