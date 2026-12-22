"""Unit checks for check_plain_async_image.py, and the check itself over CheinUI."""
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import check_plain_async_image as check  # noqa: E402


class PlainAsyncImageTests(unittest.TestCase):
    def hits(self, text):
        return list(check.findings(text))

    def test_rejects_the_two_plain_forms(self):
        self.assertEqual(self.hits("AsyncImage(url: u) { $0.resizable() } placeholder: { Color.red }"), [1])
        self.assertEqual(self.hits("x\nAsyncImage(url: u) { phase in\n if let image = phase.image { image } else { Color.clear } }"), [2])

    def test_rejects_the_pipeline_view_too(self):
        self.assertEqual(self.hits("CheinAsyncImage(url: u) { $0.resizable() } placeholder: { Color.red }"), [1])

    def test_accepts_a_handled_failure_and_an_exemption(self):
        self.assertEqual(self.hits("AsyncImage(url: u) { phase in if case .failure = phase { Icon() } }"), [])
        self.assertEqual(self.hits("// async-image-ok: preview only\nAsyncImage(url: u)"), [])

    def test_a_failure_elsewhere_does_not_count(self):
        self.assertEqual(self.hits("AsyncImage(url: u) { $0 } placeholder: { Color.red }\nlet x = Result.failure(e)"), [1])

    def test_ignores_comments_and_other_types(self):
        self.assertEqual(self.hits("// AsyncImage(url: u)\nCYCachedAsyncImage(url)"), [])

    def test_cheinui_is_clean(self):
        self.assertEqual(check.main([os.path.join(HERE, "..", "..", "CheinUI", "Sources")]), 0)


if __name__ == "__main__":
    unittest.main()
