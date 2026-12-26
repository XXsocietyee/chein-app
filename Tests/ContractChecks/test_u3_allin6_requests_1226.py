"""requests-1226 (all-in 6): the requests chat2 could not send in Release, and what the chat pages do with them."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


ADMISSION = "Core/ReleaseReviewedRouteAdmission.swift"
CONTRACTS = "Core/MessagingContracts.swift"


def signed_in_routes():
    src = read(ADMISSION)
    block = body(src, "public static let signedInRawRoutes: [String] = [", "\n    ]\n")
    return re.findall(r'^\s*"((?:GET|POST) /[^"]+)"', block, re.M)


class NoticeClickTests(unittest.TestCase):
    """Wish 4 of #1429: `POST api/official/broadcast/{id}/click`, JSON `{"channel":"inapp"}`, signed in."""

    def test_the_click_is_one_exact_signed_in_route(self):
        self.assertIn("POST /api/official/broadcast/{}/click", signed_in_routes())
        self.assertNotIn("GET /api/official/broadcast/{}/stats", signed_in_routes())
        self.assertNotIn("POST /api/official/broadcast", signed_in_routes())

    def test_the_body_is_the_one_the_app_writes(self):
        src = read(ADMISSION)
        self.assertIn('("POST /api/official/broadcast/{}/click", IMBroadcastClick.body)', src)
        self.assertIn("if let exact = exactJSONBodies[entry] { return body == exact }", src)
        contracts = body(read(CONTRACTS), "public enum IMBroadcastClick {", "\n}\n")
        self.assertIn('public static let body = Data(#"{"channel":"inapp"}"#.utf8)', contracts)
        self.assertIn("request.httpBody = body", contracts)

    def test_the_route_is_served_by_master(self):
        self.assertIn('"POST /api/official/broadcast/{}/click"', read("Tests/ContractChecks/server-routes-master.json"))


if __name__ == "__main__":
    unittest.main()
