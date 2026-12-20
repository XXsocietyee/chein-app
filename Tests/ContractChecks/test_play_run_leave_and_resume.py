import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = ROOT / "CheinUI/Sources/L19Games/L19LivePlay.swift"
ADVANCED = ROOT / "App/PlayAdvancedView.swift"


class PlayRunLeaveAndResumeChecks(unittest.TestCase):
    """QA-097: leaving an unfinished live run asks first; a 特殊玩法 opens on its current server state."""

    def test_live_run_back_asks_before_leaving(self):
        text = LIVE.read_text(encoding="utf-8")
        self.assertIn("back: askLeave)", text)
        self.assertNotIn("back: { model.back() })", text)
        self.assertIn(".alert(L19Copy.leaveRunTitle.text(lang), isPresented: $leaving)", text)
        self.assertIn("role: .destructive) { model.leaveGame() }", text)

    def test_advanced_play_starts_or_resumes_on_open(self):
        text = ADVANCED.read_text(encoding="utf-8")
        self.assertIn('.task { if model.state == nil, model.phase == "idle" { await model.start() } }', text)


if __name__ == "__main__":
    unittest.main()
