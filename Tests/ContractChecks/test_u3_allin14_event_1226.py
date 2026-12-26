"""u3-allin14 event (12-26): activity-detail gaps against the mini-program, read from the source."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DETAIL = ROOT / "CheinUI/Sources/L11Checkout/L11LiveDetail.swift"
DATA = ROOT / "CheinUI/Sources/L11Checkout/L11CheckoutData.swift"
LIVE = ROOT / "App/CheinDataL11CheckoutLive.swift"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


class HostRowTests(unittest.TestCase):
    def test_host_row_opens_member_profile_from_first_collaborator(self):
        data = read(DATA)
        self.assertIn("public let hostMemberID: String?", data)
        self.assertIn("self.hostMemberID = L11LiveIDs.valid(hostMemberID)", data)
        live = read(LIVE)
        self.assertIn("hostMemberID: detail.people.host?.memberID.map { String($0) }", live)
        detail = read(DETAIL)
        self.assertIn('open(L11Dest("member-profile", params: ["id": member]))', detail)
        self.assertIn(".hostOpens(hostOpener(value))", detail)
        self.assertRegex(detail, r"chevron: openHost != nil, titleWeight: \.semibold, action: openHost\)")


if __name__ == "__main__":
    unittest.main()
