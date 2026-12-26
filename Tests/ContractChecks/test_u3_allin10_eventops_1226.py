"""ui-3 all-in 10, area eventops.

(1) 主办控制台: a command that never left (console off, no valid token, bad id) is not kept as "unknown" with a
stored request id that locks the controls; a missing token is the sign-in state; any other failure stays unknown.
(2) QA-557: the three order sheets of the sign-up sheet (候补 查看订单, the result, a recovered request) open the
native order-detail; the old read-only detail is only the fallback where no lane owns the page.
"""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def section(text: str, start: str, end: str) -> str:
    head = text.index(start)
    return text[head:text.index(end, head + len(start))]


class OrganizerNeverSentIsNotUnknown(unittest.TestCase):
    def setUp(self) -> None:
        self.console = read("App/OfficialOrganizerConsoleView.swift")
        self.send = section(self.console, "    func send(_ mode: OfficialOrganizerCommandMode) async {", "\n    }\n")

    def test_the_thrown_failure_is_not_swallowed_into_unknown(self) -> None:
        self.assertNotIn("try? await access.command", self.send)
        self.assertIn("where Self.provesNotSent(failure)", self.send)
        self.assertIn('unconfirmedMessage = "unknown"', self.send)

    def test_only_a_first_submit_drops_its_request_id(self) -> None:
        never = section(self.send, "where Self.provesNotSent(failure)", "} catch {")
        self.assertIn("if freshSubmit {", never)
        self.assertIn("saveIntent(nil)", never)
        self.assertIn("phase = .signedOut", never)
        self.assertNotIn('unconfirmedMessage = "unknown"', never)

    def test_network_stays_unknown(self) -> None:
        rule = section(self.console, "static func provesNotSent(", "\n    }\n")
        self.assertIn("case .disabled, .invalid, .unauthorized: return true", rule)
        self.assertIn("case .network: return false", rule)

    def test_the_swift_tests_exist(self) -> None:
        tests = read("Tests/AppUnitTests/QA201LiveEventDetailTests.swift")
        self.assertIn("func testPublishThatNeverLeftIsNotKeptAsUnknown()", tests)
        self.assertIn("func testQueryThatNeverLeftKeepsTheEarlierRequestOpen()", tests)



class SignupSheetsOpenTheNativeOrderDetail(unittest.TestCase):
    def test_each_sheet_routes_to_order_detail(self) -> None:
        sheets = read("App/RegistrationWaitlistOrderSheet.swift")
        self.assertIn("import CheinRoute", sheets)
        for name, ident in [("RegistrationWaitlistOrderSheet", "reader.destination.registrationID"),
                            ("RegistrationResultOrderSheet", "reader.presentation.destination.registrationID"),
                            ("RegistrationRecoveredOrderSheet", "reader.presentation.destination.registrationID")]:
            body = section(sheets, "struct %s: View {" % name, "\n}\n")
            routed = 'CheinRoutedPage(id: "order-detail", params: ["id": String(%s)]) {' % ident
            self.assertIn(routed, body, name)
            fallback = section(body, routed, "}")
            self.assertIn("ProfileOrderDetailView(id: %s, reader: reader)" % ident, fallback, name)
            self.assertIn(".environment(\\.cheinPushedPage, true)", body, name)
            self.assertEqual(body.count("ProfileOrderDetailView("), 1, name)


if __name__ == "__main__":
    unittest.main()
