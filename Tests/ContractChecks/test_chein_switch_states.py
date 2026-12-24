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


if __name__ == "__main__":
    unittest.main()
