"""QA-499: the post editor closes the keyboard before it pushes 草稿箱, or 发布 lies behind it on the way back."""
import unittest
from pathlib import Path

EDITOR = (Path(__file__).resolve().parents[2] / "CheinUI/Sources/L06Messages/PostComposeSheet.swift").read_text(encoding="utf-8")


class QA499(unittest.TestCase):
    def test_keyboard_closes_before_the_push(self):
        body = EDITOR.split("private func openDrafts() {")[1].split("\n    }\n")[0]
        push = body.index("draftsShown = true")
        self.assertLess(body.index("typing = false"), push)
        self.assertLess(body.index("#selector(UIResponder.resignFirstResponder)"), push)


if __name__ == "__main__":
    unittest.main()
