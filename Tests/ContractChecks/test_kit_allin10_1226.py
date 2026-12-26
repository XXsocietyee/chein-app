"""Shared kit (CheinDesign): faults repaired in the second 12-26 pass over the shared components."""
import unittest
from pathlib import Path

KIT = Path(__file__).resolve().parents[2] / "CheinUI/Sources/CheinDesign"


def part(name, start, end="\n}\n"):
    text = (KIT / name).read_text(encoding="utf-8")
    text = text[text.index(start):]
    return text[:text.index(end)]


class RowWithoutAction(unittest.TestCase):
    def test_voiceover_reads_plain_text_and_the_shade_stays(self):
        body = part("CheinComponents.swift", "public struct CheinRow: View")
        body = body[body.index("public var body"):body.index("private var row: some View")]
        pressed, plain = body.split("} else {")
        self.assertNotIn(".disabled(", pressed)
        self.assertIn("Button(action: action) { row }", pressed)
        # The same disabled plain button is drawn; what VoiceOver gets stands outside of it.
        self.assertIn(".buttonStyle(.plain)", plain)
        self.assertLess(plain.index(".disabled(true)"), plain.index(".accessibilityRepresentation { row"))


class TallSheetDock(unittest.TestCase):
    def test_the_dock_is_capped_at_the_accessibility_sizes_only(self):
        sheet = part("CheinPresentation.swift", "public struct CheinTallSheet<")
        fitted = sheet[sheet.index("private var fittedDock"):sheet.index("private var dockBlock")]
        large, usual = fitted.split("} else {")
        self.assertIn("if typeSize.isAccessibilitySize {", large)
        self.assertIn("ScrollView { dockStack }", large)
        self.assertIn("CheinFormDockCapModifier(maxHeight: dockMaxHeight)", large)
        self.assertEqual(usual.split("}")[0].strip(), "dockStack")
        # One rule for every dock: the share of cheinFormDock.
        self.assertIn("CheinFormDockRule.placement(", sheet)
        self.assertIn("visibleHeight = height", sheet)


class ButtonStyleTarget(unittest.TestCase):
    def test_the_target_is_44_points_without_taking_room(self):
        area = part("CheinTapButton.swift", "struct CheinHitArea: Shape")
        self.assertIn("max(0, (CheinHit.minimum - rect.width) / 2)", area)
        self.assertIn("max(0, (CheinHit.minimum - rect.height) / 2)", area)
        self.assertIn("rect.insetBy(dx: -dx, dy: -dy)", area)
        body = part("CheinDefaultsKit.swift", "private struct CheinButtonBody: View")
        self.assertIn(".contentShape(CheinHitArea())", body)
        # The drawn size is what it was.
        self.assertIn("minHeight: fullWidth ? fullHeight : nil", body)


class CapsuleStyleTitles(unittest.TestCase):
    """As CheinCapsuleInset for the kit's capsule buttons: a black title outside the white capsule is not seen."""

    def test_a_grown_title_stays_inside_the_round_ends(self):
        body = part("CheinDefaultsKit.swift", "private struct CheinButtonBody: View")
        self.assertIn("guard kind != .text, typeSize.isAccessibilitySize else { return 0 }", body)
        self.assertIn("max(0, CheinFormMetrics.fieldInset - padding.leading)", body)
        self.assertLess(body.index(".padding(.horizontal, roundEnds)"), body.index(".background(fill"))
        style = part("CheinPlaySkin.swift", "public struct CheinPaperButtonStyle")
        self.assertLess(style.index(".modifier(CheinCapsuleInset(base: 16))"), style.index(".background("))


class DockButtonLines(unittest.TestCase):
    """"Roam to verify arrival" and "Contact the Chein assistant" need three lines at the largest size."""

    def test_no_line_limit_at_the_accessibility_sizes(self):
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", part("CheinPaper.swift", "private struct CheinDockLines"))


class SegmentThumb(unittest.TestCase):
    def test_the_thumb_does_not_travel_with_reduce_motion(self):
        kit = part("CheinPaper.swift", "public struct CheinPaperSegmented: View")
        self.assertIn(".matchedGeometryEffect(id: thumbID(index), in: thumb)", kit)
        self.assertIn("reduceMotion ? id + String(index) : id", kit)


class ToastTimers(unittest.TestCase):
    def test_a_cancelled_touch_does_not_stop_the_timers_for_good(self):
        stack = part("CheinToastStack.swift", "public struct CheinToastStack")
        self.assertIn(".updating($tracking)", stack)
        cancelled = stack[stack.index(".onChange(of: tracking)"):stack.index(".task(id: toasts.isEmpty)")]
        self.assertIn("guard !active, touched else { return }", cancelled)
        self.assertIn("touched = false", cancelled)
        self.assertIn("drag = .zero", cancelled)


if __name__ == "__main__":
    unittest.main()
