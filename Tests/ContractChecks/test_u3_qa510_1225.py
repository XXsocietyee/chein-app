import unittest
from pathlib import Path

POST = (Path(__file__).resolve().parents[2] / "CheinUI/Sources/L06Messages/PostViews.swift").read_text(encoding="utf-8")


class OwnNameOpensAPage(unittest.TestCase):
    """QA-510: the own name on a live post switched to the 我的 tab and lost the typed reply."""

    def test_a_live_post_never_leaves_for_the_tab(self):
        body = POST.split("private func openProfileID(_ id: String) {")[1].split("\n    }\n")[0]
        live = body.split("if livePost != nil {")[1].split("\n        }\n")[0]
        # makeLivePost names the own author "me", so the number comes from the account.
        self.assertIn('id == "me" ? L06Live.data?.accountID : Self.memberID(id)', live)
        self.assertIn('open("member-profile"', live)
        self.assertNotIn('open("me")', live)
        self.assertLess(body.index("if livePost != nil {"), body.index('open("me")'))


if __name__ == "__main__":
    unittest.main()
