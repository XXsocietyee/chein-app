"""UI-3 native behaviour (12-24): chats, new message, block list. Source guards: each fails when its fault comes back.

Numbers are those of handoff/review-1222/native-behaviour-ui3a-1224.md (branch ui/u3-native-audit-a-1224).
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L06 = 'CheinUI/Sources/L06Messages/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class ChatPanelsAreSystemSheetsTests(unittest.TestCase):
    """9: 查找聊天记录, 路线 and 表情 open in a system sheet, not the hand-drawn bottom panel."""

    def test_the_chat_presents_its_panels_as_a_system_sheet(self):
        chat = read(L06 + 'ChatView.swift')
        self.assertIn('.sheet(item: $sheet) { item in chatSheet(item) }', chat)
        sheet = body(chat, 'func chatSheet(_ item: L06ChatSheet) -> some View {', '// MARK: - Composer')
        self.assertIn('CheinSheetRoot {', sheet)
        self.assertIn('sheetContent(item)', sheet)
        self.assertIn('.cheinSheetBar(sheetTitle(item).text(lang), close: { sheet = nil })', sheet)
        self.assertIn('.cheinPresentation(.medium)', sheet)
        self.assertNotIn('L06SheetSurface', chat)
        self.assertNotIn('sheetOverlay', chat)

    def test_an_emoji_tap_keeps_the_sheet_open(self):
        grid = body(read(L06 + 'ChatView.swift'), 'var emojiGrid: some View {', 'var forwardList: some View')
        self.assertIn('model.draft.append(emoji)', grid)
        self.assertNotIn('sheet = nil', grid)


if __name__ == '__main__':
    unittest.main()
