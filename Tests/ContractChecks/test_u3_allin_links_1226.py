"""u3 all-in links 12-26: every incoming URL ends where it belongs (source checks; no Swift compiler here)."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def audit_body():
    s = read("App/DeepLinkSafetyIntake.swift")
    start = s.index("func consumeDeepLinkSafetyAudit(_ url: URL) -> Bool {")
    end = s.index("\n    }\n}", start)
    return s[start:end]


class ProviderReturnsReachTheirDrivers(unittest.TestCase):
    def test_provider_return_is_handed_on_before_the_audit(self):
        body = audit_body()
        hand_on = body.index("DeepLinkSafetyIntake.isProviderReturn(scheme: scheme, alipayWaiting: alipayPay.adapter.acceptsURL(url))")
        self.assertLess(hand_on, body.index("DeepLinkAndUniversalLinkSafetyAudit.audit("))
        self.assertLess(hand_on, body.index("let closed ="))

    def test_rule_never_hands_on_player_or_web_schemes(self):
        s = read("App/DeepLinkSafetyIntake.swift")
        rule = s[s.index("static func isProviderReturn"):]
        self.assertIn('if CheinDeepLink.isPlayerScheme(value) || value == "https" || value == "http" { return false }', rule)
        self.assertIn('return value.hasPrefix("wx") || alipayWaiting', rule)

    def test_drivers_still_follow_the_intake(self):
        session = read("App/AppSession.swift")
        line = next(l for l in session.splitlines() if "consumeDeepLinkSafetyAudit(url)" in l)
        self.assertLess(line.index("consumeDeepLinkSafetyAudit(url)"), line.index("nativeWeChatPaymentDriver.handle(url"))
        self.assertLess(line.index("nativeWeChatPaymentDriver.handle(url"), line.index("handleAlipayReturn(url)"))

    def test_swift_test_names_the_case(self):
        t = read("Tests/AppUnitTests/WP08ReceiveNativeURLAuditTests.swift")
        self.assertIn("func testProviderReturnsReachThePaymentDrivers()", t)


class ClosedCheinLinkSaysSo(unittest.TestCase):
    def test_closed_player_link_raises_the_unsupported_page(self):
        body = audit_body()
        nav = body.index("receiveNativeIntent(intent)")
        said = body.index("} else if CheinDeepLink.isPlayerScheme(scheme) {")
        self.assertLess(nav, said)
        self.assertIn("receiveNativeIntent(.routeError(.unsupported))", body[said:])
        # Navigation still never follows a closed link.
        self.assertRegex(body, re.compile(r"allowReadOnly\(let destination\) = report\.decision,\s*!closed,"))

    def test_swift_test_names_the_case(self):
        t = read("Tests/AppUnitTests/WP08ReceiveNativeURLAuditTests.swift")
        self.assertIn("func testClosedCheinLinkSaysSoAndOpensNothingClosed()", t)
        # The older test of https / weixin payment routes (no page at all) is unchanged.
        self.assertIn('"weixin://wap/pay",', t)


if __name__ == "__main__":
    unittest.main()
