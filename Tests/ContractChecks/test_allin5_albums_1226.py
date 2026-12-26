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


class TallSheets(unittest.TestCase):
    def test_the_button_stands_at_the_lower_edge(self) -> None:
        book = part(source("JourneyXmas"), "fileprivate struct L05XmsBookSheet", "@ViewBuilder private func cell")
        self.assertIn(".l05AlbSheetFoot {\n            CheinButton(CheinCopy(zh: \"好\"", book)
        self.assertIn("L05AlbTallSheet(title:", source("JourneyXmas"))


class BadgeSheet(unittest.TestCase):
    def test_the_button_stands_at_the_lower_edge(self) -> None:
        sheet = part(source("AlbumBadges"), "struct BadgeSheet: View", "struct Badge3DPage: View")
        self.assertIn(".l05AlbSheetFoot { foot }", sheet)
        content = sheet.split("private var content: some View", 1)[1]
        self.assertNotIn("查看 3D 徽章", content)


class ObjectSheet(unittest.TestCase):
    def test_the_title_is_the_large_one(self) -> None:
        page = source("AlbumObjects")
        stack = page.split("private struct ObjectSheetStack: View", 1)[1]
        self.assertIn("L05AlbTallSheet(title: objectID", stack)
        self.assertNotIn("L05SheetHeader(title: object.title)", page)


class StampAlbum(unittest.TestCase):
    def test_the_album_follows_the_account(self) -> None:
        page = part(source("AlbumStamps"), "struct StampAlbumPage: View", "enum L05AlbStampPages")
        self.assertIn(".onChange(of: accountEpoch) { _, _ in\n            forget()\n            Task { await loadFirst() }", page)
        first = part(page, "private func loadFirst(", "private func loadMore()")
        self.assertLess(first.index("guard epoch == accountEpoch, !Task.isCancelled"), first.index("case .loaded("))
        more = part(page, "private func loadMore()", "private func retryFirst()")
        self.assertLess(more.index("guard epoch == accountEpoch, state =="), more.index("case .loaded("))
        self.assertIn("正在加载邮票", page)


if __name__ == "__main__":
    unittest.main()
