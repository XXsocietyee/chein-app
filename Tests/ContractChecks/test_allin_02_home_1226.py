"""allin-02 (12-26): faults a real player met on 首页, 我的, 俱乐部, 帖文 and 模板, held at the source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


class AllinHome(unittest.TestCase):
    def test_home_offers_a_club_only_where_hosting_is_open(self):
        home = frame("L01HomeA1.swift")
        self.assertEqual(home.count('session.open("club-apply")'), 1)
        gate = home.index("if L01Live.clubHostingOpen {")
        self.assertLess(gate, home.index('session.open("club-apply")'))

    def test_me_starts_over_for_another_account(self):
        me = frame("L01Me.swift")
        self.assertRegex(me, r"L01MeLive\(account: account, reload: reload\)\s+\.id\(account\.id\)")

    def test_me_keeps_the_shown_profile_when_a_later_read_fails(self):
        live = frame("L01MeLive.swift")
        load = live[live.index("private func load() async {"):live.index("private func refresh() async -> Bool {")]
        self.assertIn("if profile != nil && !L01MeReload.replaces(result) { return }", load)
        self.assertLess(load.index("L01MeReload.replaces(result)"), load.index("live = result"))


if __name__ == "__main__":
    unittest.main()
