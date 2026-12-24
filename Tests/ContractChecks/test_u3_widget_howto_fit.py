"""UI-3 (12-24): 添加小组件 opens as tall as its content. At the old medium detent, 完成 covered 搜索「城瘾」 (batch 25).
Source guards (no Swift compiler on Linux)."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
HOWTO = ROOT / 'CheinUI/Sources/CheinRoute/U3WidgetHowto.swift'


def code(text):
    return re.sub(r'//[^\n]*', '', text)


class WidgetHowtoFitTests(unittest.TestCase):
    def setUp(self):
        self.src = HOWTO.read_text(encoding='utf-8')
        self.body = code(self.src.split('public struct U3WidgetHowtoSheet: View {', 1)[1].split('\nenum U3WidgetHowtoCopy', 1)[0])

    def test_first_detent_is_the_measured_content_then_large(self):
        self.assertIn('return [.height(fitted), .large]', self.body)
        self.assertIn('return bar + steps + dock', self.body)
        self.assertIn('.presentationDetents(detents, selection: $detent)', self.body)
        # No fixed fraction of the screen and no plain medium once measured.
        self.assertNotIn('.fraction(', self.body)
        self.assertNotIn('.presentationDetents([.medium, .large])', self.body)

    def test_each_part_is_measured(self):
        self.assertIn('.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { steps = $0; fit() }', self.body)
        self.assertIn('.onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { bar = $0; fit() }', self.body)
        self.assertIn('.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dock = $0; fit() }', self.body)
        # A sheet pulled to large stays large; the steps still scroll at large text sizes.
        self.assertIn('guard let fitted, detent != .large else { return }', self.body)
        self.assertIn('ScrollView {', self.body)

    def test_comment_names_the_button_it_has(self):
        self.assertNotIn('知道了', self.src)
        self.assertIn('static let done = CheinCopy(zh: "完成", en: "Done")', self.src)


if __name__ == '__main__':
    unittest.main()
