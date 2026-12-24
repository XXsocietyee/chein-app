"""Column D (native behaviour) of the ui-1 pages, half B (batch 28, 12-24).

One source guard per kind of repair on the pages of L05Journey, L15Account, L16Growth and the L20Play kits.
Nothing here needs a view or a compiler.
"""
from __future__ import annotations

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI" / "Sources"
L15 = SOURCES / "L15Account"
L05 = SOURCES / "L05Journey"
L16 = SOURCES / "L16Growth"
L20 = SOURCES / "L20Play"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


class ProfileShareCarriesTheProfile(unittest.TestCase):
    """The 分享 in the head of another player's page shares that player's public link, or is not drawn live."""

    def test_live_share_uses_the_profile_link(self) -> None:
        text = read(L15 / "UserProfileScreen.swift")
        self.assertIn("if let id = liveMemberID, let url = memberData?.shareURL(id: id) {", text)

    def test_general_app_share_only_on_sample_pages(self) -> None:
        text = read(L15 / "UserProfileScreen.swift")
        nav = text[text.index("@ViewBuilder private var navButtons"):text.index("private var shareTitle")]
        self.assertIn("} else if CheinData.samplesAllowed {", nav)
        self.assertNotIn("} else {\n                AccountIconButton(systemImage: \"square.and.arrow.up\"", nav)

    def test_profile_link_parses_back(self) -> None:
        text = read(ROOT / "Core" / "PublicContentShareLink.swift")
        self.assertIn('reviewedPage("pages/userinfo/userinfo", items: [URLQueryItem(name: "userId"', text)


class HiddenBarKeepsTheSwipeBack(unittest.TestCase):
    """Check 1: a pushed page that hides the bar gets the kit's edge swipe back."""

    def test_crop(self) -> None:
        text = read(L15 / "CropScreen.swift")
        self.assertIn(".accountBarHidden()\n                    // The bar is hidden", text)
        self.assertIn('.cheinSystemSwipeBack(phase != "submitting")', text)


class DragsLeaveTheLeadingEdge(unittest.TestCase):
    """Check 1: a drag on the page does not start at the leading edge, where the system swipe back lives."""

    def test_journey_report_ruler(self) -> None:
        text = read(L05 / "JourneyReportScrubber.swift")
        self.assertIn("locked = value.startLocation.x < CheinSpace.sectionTop ? .vertical", text)


if __name__ == "__main__":
    unittest.main()
