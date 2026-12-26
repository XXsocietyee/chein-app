"""u3 all-in 4 scan 12-26: a scan takes every link form a tap takes, with the same gates (source checks; no Swift compiler here)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def router():
    s = read("Core/ScanPayload.swift")
    return s[s.index("public struct ScanRouter {"):]


class ScanTakesTheTappedForms(unittest.TestCase):
    def test_https_scan_falls_back_to_the_app_link_router_on_a_trusted_host_only(self):
        body = router()
        self.assertIn("guard let intent = links.parse(url) ?? appLinkIntent(url) else { return .unrecognized }", body)
        self.assertIn("let destination = router.route(url) ?? router.fallback(url) else { return nil }", body)
        probe = body[body.index("private func appLinkRouter(for url: URL)"):]
        self.assertIn("links.parse(probe) != nil else { return nil }", probe[:probe.index("\n    }\n")])

    def test_player_scheme_scan_uses_the_tapped_grammar_and_gate(self):
        body = router()
        player = body[body.index("static func player(_ text: String)"):body.index("static func intent(_ destination")]
        self.assertIn("CheinDeepLink.canonicalURL(raw)", player)
        closed = player.index("if closed { return .routeError(.unsupported) }")
        self.assertLess(closed, player.index("MiniProgramPageLink(cheinURL: url)"))
        self.assertLess(closed, player.index("CheinDeepLink(url: url)"))
        self.assertLess(closed, player.index("AppUniversalLinkRouter.cheinContent(url)"))
        self.assertIn("!DeepLinkAndUniversalLinkSafetyAudit.isDisplayOnlyWithdrawalLink(url)", player)

    def test_deep_links_map_to_the_page_the_tap_opens_and_nothing_is_guessed(self):
        body = router()
        mapping = body[body.index("static func intent(_ destination"):body.index("private static func homeQuery")]
        self.assertIn("return .miniProgramPage(MiniProgramPageLink(journey: intake))", mapping)
        self.assertIn("if case .clubJoin(let id) = link, let club = NativeContentTarget(kind: .club, id: id) { return .content(club) }", mapping)
        self.assertNotIn("ticket", mapping.split("case .deepLink", 1)[1].split("return nil", 1)[0])

    def test_every_scanned_intent_still_passes_lane_g(self):
        body = router()
        route = body[body.index("public func route(_ payload: String?)"):body.index("private func appLinkIntent")]
        self.assertEqual(route.count(".entry(PlayerLaunch.gate(intent))"), 2)
        self.assertNotIn(".entry(intent)", body)

    def test_swift_tests_cover_the_new_forms(self):
        tests = read("Tests/CoreTests/ScanRouterTests.swift")
        for name in ["testScanTakesTheAppUniversalLinkFormsOnTheVerifiedOriginOnly",
                     "testScannedShareLinkThatWentThroughWeChatStillOpensItsPage",
                     "testScanTakesTheCheinAndChengyinForms",
                     "testClosedOrMalformedCheinCodeSaysSoAndOpensNothingClosed",
                     "testEveryShareLinkTheAppMakesScansBackToItsPage"]:
            self.assertIn("func " + name + "()", tests)


if __name__ == "__main__":
    unittest.main()
