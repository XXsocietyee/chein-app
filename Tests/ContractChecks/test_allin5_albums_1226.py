"""Albums and the Christmas hunt against the approved HTML, last comparison (allin5-08, 12-26)."""
import unittest
from pathlib import Path

LANE = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L05Journey"


def source(name: str) -> str:
    return (LANE / f"{name}.swift").read_text(encoding="utf-8")


def part(text: str, start: str, end: str) -> str:
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class XmasCity(unittest.TestCase):
    def test_the_route_card_has_the_approved_words(self) -> None:
        detail = part(source("JourneyXmas"), "private var detail: some View", "/// `.§fact` / `.§fact.paid`.")
        self.assertEqual(detail.count('CheinCopy(zh: "取消", en: "Cancel")'), 2)
        self.assertNotIn('zh: "返回"', detail)
        self.assertIn(" · 可中途暂停", detail)
        self.assertIn(" 处可歇脚", detail)


if __name__ == "__main__":
    unittest.main()
