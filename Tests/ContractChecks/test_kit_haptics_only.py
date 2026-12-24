"""设置 › 触感反馈 turns every haptic of the CheinUI pages off (U10 kit, batch 28).

Only the kit asks the switch (`CheinHapticSetting`), so a page plays haptics only through the kit:
`cheinHaptic(_:trigger:)` or `cheinHaptic(trigger:_:)` in CheinDesign. A page outside CheinDesign that calls
`.sensoryFeedback(`, a UIKit feedback generator or CoreHaptics itself would play while the switch is off.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"
KIT = SOURCES / "CheinDesign"
# Moves to the kit on its own branch: #1069 (games) rebuilds the story card with the kit haptics; drop the line then.
PENDING = {"CheinUI/Sources/L19Games/L19StoryFork.swift"}
DIRECT = re.compile(
    r"\.sensoryFeedback\s*\("
    r"|\bUIImpactFeedbackGenerator\b|\bUINotificationFeedbackGenerator\b|\bUISelectionFeedbackGenerator\b"
    r"|\bimport\s+CoreHaptics\b|\bCHHaptic\w*"
)


def code(line):
    """The line without its `//` comment (a `//` inside a string literal is rare in these files and only hides more)."""
    return line.split("//", 1)[0]


class KitHapticsOnly(unittest.TestCase):
    def test_pages_play_haptics_only_through_the_kit(self):
        direct = []
        for path in sorted(SOURCES.rglob("*.swift")):
            if KIT in path.parents or path.relative_to(ROOT).as_posix() in PENDING:
                continue
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if DIRECT.search(code(line)):
                    direct.append(f"{path.relative_to(ROOT)}:{number}: {line.strip()}")
        self.assertEqual(direct, [], "use cheinHaptic(_:trigger:) or cheinHaptic(trigger:_:) from CheinDesign")

    def test_both_kit_haptics_ask_the_switch(self):
        kit = (KIT / "CheinTokens.swift").read_text(encoding="utf-8")
        plain = kit[kit.index("public func cheinHaptic(_ haptic: CheinHaptic, trigger:"):]
        self.assertIn("CheinHapticSetting.isOn()", plain[:plain.index("#else")])
        changing = kit[kit.index("public func cheinHaptic<T: Equatable>(\n        trigger: T,"):]
        self.assertIn("CheinHapticSetting.resolve(oldValue, newValue, haptic)", changing[:changing.index("#else")])
        resolve = kit[kit.index("public static func resolve<T>("):]
        self.assertIn("guard isOn(defaults) else { return nil }", resolve[:resolve.index("\n    }\n")])


if __name__ == "__main__":
    unittest.main()
