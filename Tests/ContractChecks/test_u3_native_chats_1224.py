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


class LiveMessageSystemMenuTests(unittest.TestCase):
    """8: a real message's long press is the system context menu with the live actions; the message is the preview."""

    def test_a_live_bubble_hands_its_actions_to_the_system_menu(self):
        chat = read(L06 + 'ChatView.swift')
        press = body(chat, 'func pressable<Content: View>(', 'func bubbleBody(')
        self.assertIn('menu: live.isOn ? liveLiftItems(bubble) : nil', press)
        self.assertIn('act: { runAction($0, bubble: bubble) }', press)
        parts = read(L06 + 'ChatParts.swift')
        system = body(parts, 'private func systemMenu(_ items: [L06ChatMenuItem]) -> some View {', 'private var liftPress: some View')
        self.assertIn('.contextMenu {', system)
        self.assertIn('} preview: {\n                content()', system)
        self.assertIn('Button(role: item.destructive ? .destructive : nil) { act(item.id) }', system)
        self.assertNotIn('onHold', system)
        self.assertIn('if let menu {\n            systemMenu(menu)', parts)

    def test_a_live_poll_card_has_no_drawn_lift(self):
        live = read(L06 + 'ChatLive.swift')
        poll = body(live, 'func dcPoll(', 'func voteLive(')
        self.assertNotIn('openLift', poll)
        self.assertIn('.contextMenu {', poll)
        self.assertIn('L06ChatPollEmbed(poll: poll, interactive: false, vote: { _ in })', poll)


if __name__ == '__main__':
    unittest.main()
