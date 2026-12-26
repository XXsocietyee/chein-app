"""ui-3 all-in 10, area eventops.

(1) 主办控制台: a command that never left (console off, no valid token, bad id) is not kept as "unknown" with a
stored request id that locks the controls; a missing token is the sign-in state; any other failure stays unknown.
(eventops2, for 35) `OfficialOrganizerHTTPAccess.command`: a gate refusal is not sent; HTTP 200 with a clear refusal is a
REJECTED receipt with the server's sentence (closes the request) for submit, query and cancel; AUTH_EXPIRED / 401 / 403 are
signed out; INTERNAL_ERROR, UPSTREAM_UNAVAILABLE, retryable, 5xx, timeout and unreadable stay unknown.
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


class OrganizerAccessReadsTheServersAnswer(unittest.TestCase):
    def setUp(self) -> None:
        core = read("Core/OfficialOrganizer.swift")
        self.command = section(core, "    public func command(_ command: OfficialOrganizerCommand,", "\n    }\n")

    def test_the_send_is_no_longer_swallowed(self) -> None:
        self.assertNotIn("try? await send(req)", self.command)
        gate = section(self.command, "} catch APIError.notConfigured {", "} catch {")
        self.assertIn("throw OfficialOrganizerFailure.disabled", gate)
        self.assertIn("return nil", section(self.command, "        } catch {\n", "}"))

    def test_signed_out_comes_before_the_refusal(self) -> None:
        self.assertIn("if status == 401 || status == 403 { throw OfficialOrganizerFailure.unauthorized }", self.command)
        refusal = section(self.command, "guard code.intValue == 200 else {", "\n        }\n")
        auth = refusal.index('"AUTH_EXPIRED"')
        rejected = refusal.index("guard let refusal = OfficialAttendanceCommandRefusal(envelope: root) else { return nil }")
        self.assertLess(auth, rejected)
        self.assertIn("state: .rejected, message: refusal.message", refusal)

    def test_infrastructure_marks_stay_unknown(self) -> None:
        marks = section(read("Core/OfficialAttendanceService.swift"), "public init?(envelope root:", "\n    }\n")
        for mark in ['"INTERNAL_ERROR"', '"UPSTREAM_UNAVAILABLE"', '(root["retryable"] as? Bool) == true']:
            self.assertIn(mark, marks)
        self.assertIn("guard (200..<300).contains(status),", self.command)

    def test_the_english_page_keeps_its_own_line(self) -> None:
        console = read("App/OfficialOrganizerConsoleView.swift")
        self.assertIn("Label(rejectedLine(message),", console)
        line = section(console, "private func rejectedLine(", "\n    }\n")
        self.assertIn("L11ServerSentence.usable(message)", line)
        self.assertIn("c.isChinese || shown != sentence ? shown : own", line)

    def test_the_core_tests_exist(self) -> None:
        tests = read("Tests/CoreTests/OfficialOrganizerTests.swift")
        for name in ["testClearRefusalIsARejectedReceiptInEveryMode", "testAnswersThatProveNothingStayUnknown",
                     "testGateRefusalIsNotSentAndSignedOutIsUnauthorized"]:
            self.assertIn("func %s()" % name, tests)


if __name__ == "__main__":
    unittest.main()
