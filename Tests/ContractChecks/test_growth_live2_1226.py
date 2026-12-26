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


class RoleCard(unittest.TestCase):
    """我的角色卡 opens with a theme id and shows the card the server sends."""

    def setUp(self) -> None:
        self.page = read(L16 / "CharacterPage.swift")
        self.chrome = read(L16 / "L16Chrome.swift")
        self.live = read(ROOT / "App/CheinDataL16GrowthLive.swift")

    def test_a_theme_id_opens_the_page_itself(self) -> None:
        self.assertIn('case "character": characterTopic == nil ? "participation-list" : pageID', self.chrome)
        self.assertIn("CharacterPage(state: dest.state, topicID: dest.characterTopic)", self.chrome)

    def test_the_read_is_the_apps_topic_scoped_card(self) -> None:
        body = block(self.live, "func character(topicID: String)")
        self.assertIn("characterCardReadback(topicID: topic, activityID: nil, scope: .topic(topic))", body)
        self.assertIn("defer { model.dismiss() }", body)
        self.assertIn('return .failed(message: "not-open")', body)
        self.assertIn("return Self.interrupted()", body)

    def test_a_player_never_sees_the_sample_card(self) -> None:
        self.assertIn('_phase = State(initialValue: Self.readsLive ? "loading" : state)', self.page)
        self.assertIn("return Self.readsLive ? [] : l16CharAttrs", self.page)
        self.assertIn("if let live { liveMomentum(live) } else { sampleMomentum }", self.page)
        for use in ("外滩夜行计划", "午夜钟声", "老城区的眼睛"):
            self.assertEqual(self.page.count(use), 1)

    def test_every_failure_of_the_adapter_is_a_state_of_the_page(self) -> None:
        failure = block(self.live, "static func characterFailure(")
        blocked = block(self.page, "private var blockedStatus: L16CharStatus?")
        refusals = self.page[self.page.index("static let refusals"):].splitlines()[0]
        for state in ("signed-out", "session-changed", "no-permission", "unavailable", "missing-param", "upgrade"):
            self.assertIn(f'"{state}"', failure)
            self.assertIn(f'"{state}"', refusals)
            self.assertIn(f'case "{state}":', blocked)

    def test_reload_reads_again(self) -> None:
        blocked = block(self.page, "private var blockedStatus: L16CharStatus?")
        self.assertEqual(blocked.count("busy: true, action: reload)"), 3)
        self.assertNotIn('phase = "normal"', blocked)
        self.assertIn("if Self.readsLive { liveTick += 1 }", block(self.page, "private func reload()"))

    def test_refreshed_is_said_after_the_answer(self) -> None:
        load = block(self.page, "private func loadLive(")
        self.assertRegex(load, r"case \.loaded\(let card\):[^}]*if says \{ bus\.say\(")

    def test_the_play_button_carries_the_theme(self) -> None:
        self.assertIn('params: ["topicId": topicID]', block(self.page, "private var play: (() -> Void)?"))


if __name__ == "__main__":
    unittest.main()
