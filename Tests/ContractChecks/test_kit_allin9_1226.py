"""Shared kit (CheinDesign, CheinAssets, CheinRoute): faults repaired in the 12-26 pass over the shared components."""
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[2] / "CheinUI/Sources"


def part(name, start, end="\n}\n"):
    text = (SOURCES / name).read_text(encoding="utf-8")
    text = text[text.index(start):]
    return text[:text.index(end)]


class PictureRetry(unittest.TestCase):
    """The rule itself is tested in CheinUI/Tests/L01FrameTests/PictureRetryTests.swift."""

    def test_the_view_loads_through_the_retry_rule_only(self):
        view = part("CheinAssets/CheinImagePipeline.swift", "public struct CheinAsyncImage<")
        task = view[view.index(".task(id:"):]
        self.assertEqual(task.count("CheinImagePipeline.shared.image("), 1)
        self.assertLess(task.index("CheinImageRetry.load("), task.index("CheinImagePipeline.shared.image("))
        self.assertIn("mayRetry: isNew && retried != url", task)
        # The retry is used up before the wait, so a load restarted by a new size does not add another.
        self.assertIn("retried = url", task)

    def test_the_rule_asks_at_most_twice(self):
        rule = part("CheinAssets/CheinImagePipeline.swift", "enum CheinImageRetry")
        self.assertEqual(rule.count("await load()"), 2)
        self.assertNotIn("while", rule)
        self.assertIn("Duration.seconds(2)", rule)
        self.assertIn('== "https"', rule)


class CapsuleTitles(unittest.TestCase):
    def test_a_grown_title_stays_inside_the_capsule(self):
        self.assertIn("typeSize.isAccessibilitySize ? max(base, CheinFormMetrics.fieldInset) : base",
                      part("CheinDesign/CheinLargeText.swift", "struct CheinCapsuleInset"))
        for name, start in (("CheinComponents.swift", "public struct CheinButton: View"),
                            ("CheinComponents.swift", "public static func share("),
                            ("CheinFormKit.swift", "public struct CheinCapsuleButton"),
                            ("CheinSealKit.swift", "public struct CheinSealPrimaryButton")):
            button = part("CheinDesign/" + name, start)
            self.assertLess(button.index(".modifier(CheinCapsuleInset("), button.index("maxWidth: "), start)


class TextFieldLabel(unittest.TestCase):
    def test_the_label_is_not_cut_and_the_value_starts_below_it(self):
        field = part("CheinDesign/CheinFormKit.swift", "public struct CheinTextField<")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", field)
        self.assertIn("floated, labelHeight > labelLine { return CheinFormMetrics.labelTop + labelHeight }", field)

    def test_grown_fields_have_no_round_ends(self):
        self.assertIn("multiline || size.isAccessibilitySize", part("CheinDesign/CheinLargeText.swift", "static func fieldShape", "\n    }\n"))
        self.assertIn("CheinLargeText.fieldShape(typeSize, multiline: multiline)",
                      part("CheinDesign/CheinFormKit.swift", "struct CheinFieldFill"))


class FieldTargets(unittest.TestCase):
    def test_clear_and_the_small_action_are_44_points(self):
        field = part("CheinDesign/CheinFormKit.swift", "public struct CheinTextField<")
        clear = field[field.index("CheinClearGlyph()"):]
        self.assertIn("minWidth: CheinHit.minimum, minHeight: CheinHit.minimum", clear[:clear.index(".buttonStyle(")])
        action = part("CheinDesign/CheinFormKit.swift", "public struct CheinFieldAction")
        self.assertLess(action.index("minHeight: CheinHit.minimum"), action.index(".buttonStyle("))


class FieldAction(unittest.TestCase):
    def test_the_action_leaves_the_line_of_the_value(self):
        field = part("CheinDesign/CheinFormKit.swift", "public struct CheinTextField<")
        self.assertIn("typeSize.isAccessibilitySize && Trailing.self == Optional<CheinFieldAction>.self", field)
        self.assertIn("if !actionBelow { trailing }", field)
        self.assertIn("if actionBelow { trailing", field)


class FieldFooter(unittest.TestCase):
    def test_helper_and_counter_stack(self):
        footer = part("CheinDesign/CheinFormKit.swift", "public struct CheinFieldFooter")
        self.assertIn("CheinLargeText.line(typeSize, alignment: .firstTextBaseline, spacing: 12)", footer)
        self.assertNotIn("HStack(", footer)


class PickerField(unittest.TestCase):
    def test_nothing_is_cut_and_the_code_is_read(self):
        field = part("CheinDesign/CheinFormKit.swift", "public struct CheinPickerField")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", field)
        self.assertIn("if typeSize.isAccessibilitySize { codeText }", field)
        self.assertIn("if !typeSize.isAccessibilitySize { codeText }", field)
        self.assertIn("filled ? code : nil", field[field.index(".accessibilityValue("):])


class SearchSheetRow(unittest.TestCase):
    def test_name_and_code_stack(self):
        row = part("CheinDesign/CheinFormKit.swift", "private func row(_ option: CheinPickerOption", ".buttonStyle(")
        self.assertLess(row.index("CheinLargeText.line(typeSize, spacing: 12)"), row.index("Text(option.title)"))


class ResendRow(unittest.TestCase):
    def test_hint_and_button_stack(self):
        row = part("CheinDesign/CheinFormKit.swift", "public struct CheinResendRow")
        self.assertIn("CheinLargeText.line(typeSize, stacked: 0)", row)
        self.assertIn("if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }", row)


class ToggleField(unittest.TestCase):
    def test_a_grown_row_has_no_round_ends(self):
        field = part("CheinDesign/CheinFormKit.swift", "public struct CheinToggleField")
        self.assertIn("in: CheinLargeText.fieldShape(typeSize)", field)
        self.assertNotIn("Capsule(", field)


class RowValue(unittest.TestCase):
    """The value of a row leaves the title's line at the accessibility sizes, as in CheinPaperA1Row."""

    def assertStacks(self, row, shown, beside):
        self.assertIn("if typeSize.isAccessibilitySize { " + shown + " }", row)
        self.assertIn("if !typeSize.isAccessibilitySize {" + beside, row)

    def test_row(self):
        row = part("CheinDesign/CheinComponents.swift", "public struct CheinRow: View")
        self.assertStacks(row, "valueText", "\n")
        chevron = row[row.index('"chevron.right"'):]
        self.assertIn(".accessibilityHidden(true)", chevron[:chevron.index(".frame(minHeight")])


class PaperRowValue(RowValue):
    def test_row(self):
        self.assertStacks(part("CheinDesign/CheinPaper.swift", "public struct CheinPaperRow<"), "trailing", " trailing }")


class PlayRowValue(RowValue):
    def test_row(self):
        self.assertStacks(part("CheinDesign/CheinPlaySkin.swift", "public struct CheinPaperRowLabel"), "valueText", " valueText.fixedSize() }")


class SealRowValue(RowValue):
    def test_row(self):
        row = part("CheinDesign/CheinSealKit.swift", "public struct CheinSealList")
        self.assertStacks(row, "valueText(row)", " valueText(row).lineLimit(1).layoutPriority(1) }")
        self.assertEqual(row.count(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)"), 2)
        self.assertLess(row.index(".cheinBarText()"), row.index(".frame(width: 30, height: 30)"))


class SectionTitles(unittest.TestCase):
    def test_title_and_link_stack(self):
        for name, start in (("CheinPaper.swift", "public struct CheinPaperSection<"),
                            ("CheinPlaySkin.swift", "public struct CheinPlaySection"),
                            ("CheinSealKit.swift", "public struct CheinSealSectionHeader")):
            head = part("CheinDesign/" + name, start)
            self.assertIn("CheinLargeText.line(typeSize, alignment: .firstTextBaseline", head, start)
            self.assertIn("if !typeSize.isAccessibilitySize { Spacer(", head, start)


class FixedSizes(unittest.TestCase):
    def test_text_in_a_fixed_frame_stops_growing(self):
        seal = part("CheinDesign/CheinSealKit.swift", "public struct CheinSeal: View")
        self.assertLess(seal.index(".dynamicTypeSize(.large)"), seal.index(".frame(width: size, height: size)"))
        circle = part("CheinDesign/CheinPaper.swift", "public struct CheinPaperCircleStyle")
        self.assertLess(circle.index(".cheinBarText()"), circle.index(".frame(width: CheinHit.minimum"))
        choice = part("CheinDesign/CheinPaperParts.swift", "public struct CheinPaperChoiceRow")
        self.assertLess(choice.index(".cheinBarText()"), choice.index(".frame(width: 36, height: 36)"))
        consent = part("CheinDesign/CheinFormKit.swift", "public struct CheinConsentPage")
        self.assertLess(consent.index(".cheinBarText()"), consent.index(".frame(width: 30, height: 30)"))
        sheet = part("CheinDesign/CheinPresentation.swift", "public struct CheinTallSheet<")
        self.assertLess(sheet.index(".cheinBarText()"), sheet.index(".frame(height: CheinPresentationStyle.headerHeight)"))


class StatusWords(unittest.TestCase):
    def test_no_single_line_at_the_accessibility_sizes(self):
        self.assertIn(".lineLimit(singleLine && !typeSize.isAccessibilitySize ? 1 : nil)",
                      part("CheinDesign/CheinPaper.swift", "public struct CheinPaperDot"))
        for name, start in (("CheinPaper.swift", "public struct CheinPaperChip"), ("CheinSealKit.swift", "public struct CheinSealDot")):
            self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", part("CheinDesign/" + name, start), start)


class ChipSelection(unittest.TestCase):
    def test_the_chosen_chip_is_spoken(self):
        self.assertIn(".accessibilityAddTraits(isOn ? .isSelected : [])", part("CheinDesign/CheinComponents.swift", "public struct CheinChip"))


class UnavailableButton(unittest.TestCase):
    def test_the_capsule_is_inside_the_button(self):
        view = part("CheinDesign/CheinPaperKit.swift", "public struct CheinPaperUnavailable")
        button = view[view.index("Button(action: action) {"):view.index(".buttonStyle(.plain)")]
        self.assertIn(".frame(minHeight: 44)", button)
        self.assertIn(".contentShape(Capsule())", button)


class SegmentTargets(unittest.TestCase):
    def test_the_target_is_44_points_and_the_track_keeps_its_height(self):
        kit = part("CheinDesign/CheinPaper.swift", "public struct CheinPaperSegmented: View")
        self.assertLess(kit.index(".padding(.vertical, CheinPaperSegmentedMetric.overhang)"), kit.index(".contentShape(Rectangle())"))
        self.assertIn(".padding(.vertical, -CheinPaperSegmentedMetric.overhang)", kit)
        self.assertIn("(CheinHit.minimum - segment) / 2", part("CheinDesign/CheinPaper.swift", "public enum CheinPaperSegmentedMetric"))
        self.assertIn("withAnimation(reduceMotion ? nil : CheinMotion.glass)", kit)


class InfoSheet(unittest.TestCase):
    def test_the_sheet_scrolls_at_the_accessibility_sizes(self):
        sheet = part("CheinDesign/CheinFormKit.swift", "private struct CheinInfoSheetBody")
        self.assertIn("ScrollView { content }", sheet[sheet.index("if typeSize.isAccessibilitySize {"):sheet.index("} else {")])


class ConfirmCard(unittest.TestCase):
    def test_the_value_is_not_cut_and_the_card_scrolls(self):
        card = part("CheinDesign/CheinFormKit.swift", "private struct CheinConfirmCardModifier")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", card)
        self.assertIn("ScrollView { card }", card)
        self.assertIn("CheinLargeText.line(typeSize, spacing: 10)", card)


class Toasts(unittest.TestCase):
    def test_voiceover_reads_and_closes_a_toast(self):
        stack = part("CheinDesign/CheinToastStack.swift", "public struct CheinToastStack")
        self.assertIn("AccessibilityNotification.Announcement(", stack)
        self.assertIn(".accessibilityAction(named: ", stack)
        card = part("CheinDesign/CheinToastStack.swift", "private struct CheinToastCard")
        self.assertLess(card.index(".accessibilityHidden(true)"), card.index("Text(toast.title)"))


class ReduceMotion(unittest.TestCase):
    def test_every_press_scale_reads_the_setting(self):
        for path in sorted((SOURCES / "CheinDesign").glob("*.swift")):
            for line in path.read_text(encoding="utf-8").splitlines():
                if ".scaleEffect(" in line and "ressed" in line:
                    self.assertIn("!reduceMotion", line, path.name)
        self.assertIn("isPressed && reduceMotion && dims", part("CheinDesign/CheinPressStyle.swift", "struct CheinPressScale"))

    def test_the_field_label_does_not_travel(self):
        self.assertIn("reduceMotion ? nil : CheinMotion.sheet, value: floated",
                      part("CheinDesign/CheinFormKit.swift", "public struct CheinTextField<"))


class SharedEnglish(unittest.TestCase):
    def test_one_word_per_term(self):
        kit = "".join(path.read_text(encoding="utf-8") for folder in ("CheinDesign", "CheinAssets", "CheinRoute")
                      for path in sorted((SOURCES / folder).glob("*.swift")))
        self.assertNotIn("mobile number", kit)
        self.assertIn('zh: "手机号", en: "Phone number"', kit)


if __name__ == "__main__":
    unittest.main()
