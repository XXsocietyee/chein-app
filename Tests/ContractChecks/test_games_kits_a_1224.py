"""Play tasks A (answers, sorting, timed) to the page standard, 12-24.

Pins the repairs: haptics only through cyHaptic / HapticsService, the limit bar is not read every second,
and a fresh fail is spoken.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAMES = ROOT / "App/NativeR2/Games"
KIT_FILES = ["NativeGameShell", "NativeGameHUD", "NativeGameLimitBar", "NativeGameAnswerKits", "NativeGameSortKits",
             "NativeGameTimedKit", "NativeGameKitsB", "NativeGameKitsC", "ChoiceKits"]
DIRECT = re.compile(r"\.sensoryFeedback\s*\(|\bUI(?:Impact|Notification|Selection)FeedbackGenerator\b")


def src(name):
    return (GAMES / f"{name}.swift").read_text(encoding="utf-8")


def code(text):
    return "\n".join(line.split("//", 1)[0] for line in text.splitlines())


class GamesKitsA(unittest.TestCase):
    def test_kits_play_haptics_only_through_the_service(self):
        hits = [f"{name}:{n}" for name in KIT_FILES for n, line in enumerate(code(src(name)).splitlines(), 1)
                if DIRECT.search(line)]
        self.assertEqual(hits, [], "use cyHaptic(_:trigger:) / CYHaptics.play(), which follow the haptics setting")

    def test_no_closure_literal_haptic_conditions(self):
        for name in KIT_FILES:
            self.assertNotRegex(code(src(name)), r"\.cyHaptic\([^{\n]*where:\s*\{", name)

    def test_stopwatch_measured_haptic_goes_through_the_service(self):
        timed = src("NativeGameTimedKit")
        self.assertIn("func measuredHaptic(_ old: Bool, _ now: Bool) -> CYHaptics?", timed)
        self.assertIn("measuredHaptic(old, now)?.play()", timed)

    def test_limit_bar_speaks_in_steps(self):
        bar = src("NativeGameLimitBar")
        self.assertIn('playkit.limit.secondsLeft \\(Self.spokenSeconds(remaining))', bar)
        self.assertNotIn('playkit.limit.secondsLeft \\(remaining)', bar)

        def spoken(remaining):  # mirror of NativeGameLimitBar.spokenSeconds
            if remaining <= 0:
                return 0
            step = 10 if remaining > 10 else 5
            return (remaining + step - 1) // step * step
        self.assertEqual([spoken(s) for s in (0, 1, 5, 6, 10, 11, 29, 60)], [0, 5, 5, 10, 10, 20, 30, 60])
        self.assertIn("let step = remaining > 10 ? 10 : 5", bar)

    def test_fresh_fail_is_spoken_once(self):
        shell = src("NativeGameShell")
        self.assertIn("guard next == .notPassed, old != .notPassed, (wrongReply ?? \"\").isEmpty else { return nil }", shell)
        self.assertIn('return timedOut ? "playVerdict.timeUp" : "playVerdict.failed"', shell)
        self.assertEqual(shell.count("celebrate: celebrate, timedOut: timedOut))"), 2)


if __name__ == "__main__":
    unittest.main()
