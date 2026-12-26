"""Growth, invitation, role card and report appeal: the functions that were missing with live data (ui-1, 12-26)."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L16 = ROOT / "CheinUI/Sources/L16Growth"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def block(text: str, header: str) -> str:
    """From `header` to the brace that closes its body."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class InviteShare(unittest.TestCase):
    """The invite link of the adapter reaches the player: the system share sheet from the bar of 邀请记录."""

    def setUp(self) -> None:
        self.page = read(L16 / "InvitePage.swift")

    def test_the_bar_shares_the_players_own_link(self) -> None:
        link = block(self.page, "private var shareLink: String?")
        self.assertIn("let link = L16Live.data?.inviteLink, !link.isEmpty", link)
        self.assertIn("liveInvitees != nil, Self.sharesLink(phase)", link)
        bar = block(self.page, "private var page: some View")
        self.assertIn("CheinShareNow(", bar)
        self.assertIn("link: shareLink", bar)

    def test_without_a_link_there_is_no_button(self) -> None:
        bar = block(self.page, "private var page: some View")
        self.assertIn("if let shareLink {", bar)
        self.assertIn("} else {\n            L16Page(title: Self.title) { states }", bar)

    def test_the_link_is_the_signed_in_players(self) -> None:
        live = block(read(ROOT / "App/CheinDataL16GrowthLive.swift"), "var inviteLink: String?")
        self.assertIn("guard let id = session?.account?.id, id > 0 else { return nil }", live)


if __name__ == "__main__":
    unittest.main()
