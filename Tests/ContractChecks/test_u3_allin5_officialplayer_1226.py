"""ui-3 all-in 5, area officialplayer (12-26).

1. GATE A1: `GET api/official/my-events` and `GET api/official/can-publish` had no `guardedSend` branch, so 我的 on
   activity-list always failed in Release. `ReviewedOfficialPlayerReadRoute` admits exactly these two signed-in reads.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def block(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class OfficialPlayerReadAdmission(unittest.TestCase):
    def test_route_matches_only_the_two_bodiless_signed_in_reads(self):
        route = block(read("App/ReviewedProductionRoutes.swift"), "enum ReviewedOfficialPlayerReadRoute", "\n}\n")
        self.assertIn('static let paths: [String] = ["api/official/my-events", "api/official/can-publish"]', route)
        self.assertIn('request.httpMethod == "GET", request.httpBody == nil, request.httpBodyStream == nil', route)
        self.assertIn('request.value(forHTTPHeaderField: "Content-Type") == nil', route)
        self.assertIn('parts.query == nil', route)
        self.assertIn('request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true', route)
        self.assertNotIn("hasPrefix", route)

    def test_composition_admits_it_signed_in_in_china(self):
        root = read("App/AppCompositionRoot.swift")
        branch = block(root, "} else if ReviewedOfficialPlayerReadRoute.accepts(request, baseURL: api.baseURL, token: captured.token) {",
                       "} else if ReviewedSeatClaimPhoneRoute.accepts")
        for gate in ("deployment.regional.market == .china", "deployment.reads.contains(.officialPublicEventCatalogAndDetail)",
                     "captured.isSignedInContentViewer"):
            self.assertIn(gate, branch)
        self.assertEqual(root.count("ReviewedOfficialPlayerReadRoute"), 1)

    def test_reader_still_drafts_the_mini_program_shapes(self):
        contract = read("Core/PlayerContentMPContract.swift")
        self.assertIn('officialMyEventsPath = "api/official/my-events"', contract)
        self.assertIn('officialCanPublishPath = "api/official/can-publish"', contract)
        reader = block(read("App/GlobalSearchLinksAndTemplates.swift"), "final class PlayerContentOfficialReader", "\n}\n")
        self.assertIn("stripContentType: true", reader)


if __name__ == "__main__":
    unittest.main()
