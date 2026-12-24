"""The kit switch shows on and off without hue (owner review on #900).

Approved HTML: on = white track with a black knob, off = dark track with a light knob (merchant side the other way
round). On iOS `.toggleStyle(.chein)` draws the system's own `UISwitch` (`CheinSwitch`), coloured that way, and
VoiceOver reads a real `Toggle`. Both kit switch places use it; macOS keeps the tinted SwiftUI switch.
"""
import re
import unittest
from pathlib import Path

KIT = Path(__file__).resolve().parents[2] / "CheinUI/Sources/CheinDesign"


class CheinSwitchStates(unittest.TestCase):
    def test_switch_paints_both_states(self):
        src = (KIT / "CheinSwitch.swift").read_text(encoding="utf-8")
        self.assertIn("UIViewRepresentable", src)
        self.assertIn("UISwitch()", src)
        paint = re.search(r"static func paint\(.*?\n    \}", src, re.S).group(0)
        self.assertIn("let ink: UIColor = player ? .white : .black", paint)
        self.assertIn("let ground: UIColor = player ? .black : .white", paint)
        self.assertIn("control.onTintColor = ink", paint)
        self.assertIn("control.thumbTintColor = control.isOn ? ground : ink", paint)
        self.assertIn(".accessibilityRepresentation", src)

    def test_changed_reads_the_binding_back(self):
        # UISwitch flips by itself: after writing, it must show what the page kept, never write the read-back.
        src = (KIT / "CheinSwitch.swift").read_text(encoding="utf-8")
        changed = re.search(r"@objc func changed\(_ control: UISwitch\) \{(.*?)\n        \}\n", src, re.S).group(1)
        self.assertIn("isOn.wrappedValue = control.isOn", changed)
        self.assertIn("Task { @MainActor", changed)
        after = changed[changed.index("Task { @MainActor"):]
        self.assertIn("CheinSwitchSync.correction(shown: control.isOn, wanted: self.isOn.wrappedValue)", after)
        self.assertIn("control.setOn(value, animated: true)", after)
        self.assertNotIn("wrappedValue =", after)
        update = re.search(r"func updateUIView\(.*?\n    \}", src, re.S).group(0)
        self.assertIn("context.coordinator.isOn = $isOn", update)
        self.assertIn("CheinSwitchSync.correction(shown: control.isOn, wanted: isOn)", update)

    def test_both_kit_places_use_it(self):
        defaults = (KIT / "CheinDefaultsKit.swift").read_text(encoding="utf-8")
        body = re.search(r"private struct CheinToggleBody: View \{(.*?)\n\}", defaults, re.S).group(1)
        self.assertIn("CheinSwitch(isOn: configuration.$isOn)", body)
        self.assertIn("LabeledContent", body, "the label must hide under .labelsHidden() like the system switch")
        self.assertIn(".accessibilityRepresentation", body)
        form = (KIT / "CheinFormKit.swift").read_text(encoding="utf-8")
        field = re.search(r"public struct CheinToggleField: View \{(.*?)\n\}", form, re.S).group(1)
        self.assertIn(".toggleStyle(.chein)", field)

    def test_the_target_is_44_points_and_the_layout_keeps_the_switch(self):
        # QA-433: a tester missed the switch by 4 pt; the touch target is at least 44 pt, centred, and every touch
        # inside it goes to the UISwitch itself. The extra height is taken back, so no row grows.
        src = (KIT / "CheinSwitch.swift").read_text(encoding="utf-8")
        self.assertIn("final class CheinSwitchHost: UIView {", src)
        self.assertIn("static let targetHeight: CGFloat = max(CheinHit.minimum, switchHeight + 16)", src)
        hit = re.search(r"override func hitTest\(.*?\n    \}", src, re.S).group(0)
        self.assertIn("let area = control.bounds.insetBy(dx: 1, dy: 1)", hit)
        self.assertIn("return control.hitTest(clamped, with: event) ?? control", hit)
        self.assertIn(".padding(.vertical, -CheinSwitchMetrics.overhang)", src)
        update = re.search(r"func updateUIView\(.*?\n    \}", src, re.S).group(0)
        self.assertIn("guard !control.isTracking else { return }", update)
        changed = re.search(r"@objc func changed\(_ control: UISwitch\) \{(.*?)\n        \}\n", src, re.S).group(1)
        self.assertIn("control.isEnabled = self.enabled", changed[changed.index("Task { @MainActor"):])

    def test_the_row_toggles_but_not_a_consent(self):
        defaults = (KIT / "CheinDefaultsKit.swift").read_text(encoding="utf-8")
        body = re.search(r"private struct CheinToggleBody: View \{(.*?)\n\}", defaults, re.S).group(1)
        self.assertIn("guard isEnabled else { return }\n                    configuration.isOn.toggle()", body)
        self.assertIn("public static var cheinSwitchOnly: CheinToggleStyle { CheinToggleStyle(rowToggles: false) }", defaults)
        root = KIT.parents[2]
        for rel in ("CheinUI/Sources/L15Account/PrivacyYourData.swift", "App/CheinDataL11CheckoutLive.swift"):
            with self.subTest(file=rel):
                self.assertIn(".toggleStyle(.cheinSwitchOnly)", (root / rel).read_text(encoding="utf-8"))
        tests = (root / "CheinUI/Tests/CheinAppTests/CheinSwitchTargetTests.swift").read_text(encoding="utf-8")
        for name in ("aTouchEightPointsAboveOrBelowReachesTheSwitch", "theSwitchStaysOnWhenThePageDisablesItInTheSetter",
                     "theSwitchGoesBackWhenTheSetterRefuses", "theRowKeepsTheSwitchHeight"):
            self.assertIn("@Test func " + name, tests)


if __name__ == "__main__":
    unittest.main()
