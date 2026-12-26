"""QA-596: a closed account's 主页 says 找不到这个玩家, not a network error with 重试."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class MemberGone(unittest.TestCase):
    live = (ROOT / "App/CheinDataL15AccountProfileLive.swift").read_text()
    page = (ROOT / "CheinUI/Sources/L15Account/UserProfileScreen.swift").read_text()

    def test_the_servers_sentence_means_no_such_player(self) -> None:
        self.assertIn('static let memberGone = "用户不存在或不可用"', self.live)
        load = self.live[self.live.index("static func load(_ error: Error) -> L15AMemberLoad"):]
        self.assertLess(load.index("case .rejected(_, memberGone): return .notFound"), load.index("case .rejected(let code, _)"))

    def test_that_page_offers_no_retry(self) -> None:
        part = self.page[self.page.index('phase == "not-found" {'):]
        part = part[:part.index("} else if")]
        self.assertIn("找不到这个玩家", part)
        self.assertNotIn("重试", part)


if __name__ == "__main__":
    unittest.main()
