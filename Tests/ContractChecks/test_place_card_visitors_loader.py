"""place-card 谁来过 (review of batch 25, #946): source-structure checks only. No Swift compiler or simulator is run.

The visitors row starts empty and only fills once its read answers. A SwiftUI `.task` / `.onAppear` on a `Group`
(or an `if` / `ForEach`) that is still empty never runs, so the read must hang on a view that is always there.
"""
import pathlib, re, unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'CheinUI/Sources/L03RoamLive/PlaceCardVisitors.swift'


def row_body(text):
    start = text.index('struct PlaceCardVisitorsRow')
    body = text.index('var body: some View {', start)
    depth, i = 0, text.index('{', body)
    for j in range(i, len(text)):
        if text[j] == '{':
            depth += 1
        elif text[j] == '}':
            depth -= 1
            if depth == 0:
                return text[i:j + 1]
    raise AssertionError('PlaceCardVisitorsRow.body has no end')


class PlaceCardVisitorsLoaderTests(unittest.TestCase):
    def test_the_load_runs_while_the_row_is_still_empty(self):
        body = row_body(SOURCE.read_text())
        loader = body.find('.task(id: roamID)')
        content = body.find('if let shown')
        self.assertGreaterEqual(loader, 0, 'the visitors row must start its read with .task(id: roamID)')
        self.assertGreaterEqual(content, 0, 'the visitors row shows its content only once it is loaded')
        # The loader sits on the always-present placeholder, before (outside) the conditional content.
        self.assertLess(loader, content, 'the read must not hang on the conditional content')
        self.assertRegex(body[:loader], r'Color\.clear[\s\S]*$', 'the read must hang on a view that is always there')
        self.assertNotRegex(body, r'\bGroup\s*\{', 'an empty Group never runs its task')

    def test_the_load_is_not_attached_after_the_conditional_block(self):
        body = row_body(SOURCE.read_text())
        self.assertIsNone(re.search(r'\}\s*\n\s*\.task\(id: roamID\)', body[body.find('if let shown'):]),
                          'a .task after the `if let shown` block runs only when the row is already filled')


if __name__ == '__main__':
    unittest.main()
