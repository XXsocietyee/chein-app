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
        self.assertIn('content()\n                    .environment(\\.cheinLang, lang)', system)
        self.assertIn('Button(role: item.destructive ? .destructive : nil) { act(item.id) }', system)
        self.assertNotIn('onHold', system)
        self.assertIn('if let menu {\n            systemMenu(menu)', parts)

    def test_a_live_poll_card_has_no_drawn_lift(self):
        live = read(L06 + 'ChatLive.swift')
        poll = body(live, 'func dcPoll(', 'func voteLive(')
        self.assertNotIn('openLift', poll)
        self.assertIn('.contextMenu {', poll)
        self.assertIn('L06ChatPollEmbed(poll: poll, interactive: false, vote: { _ in }, actions: [])\n'
                      '                            .environment(\\.cheinLang, lang)', poll)

    def test_the_poll_card_has_no_long_press_of_its_own(self):
        card = body(read(L06 + 'ChatPoll.swift'), 'struct L06ChatPollEmbed: View {', 'private struct L06ChatPollActions')
        for gone in ('var hold:', 'menuOpen', 'held', 'LongPressGesture', 'onGeometryChange', '@State private var frame'):
            self.assertNotIn(gone, card)


class LiveChatPictureCoverTests(unittest.TestCase):
    """10: a real chat's pictures open in a full-screen cover, not a viewer drawn inside the page."""

    def test_live_pictures_open_in_a_full_screen_cover(self):
        chat = read(L06 + 'ChatView.swift')
        self.assertIn('.fullScreenCover(isPresented: liveViewerShown) { liveViewer }', chat)
        self.assertIn('.overlay { if !live.isOn { viewerOverlay } }', chat)
        cover = body(chat, 'var liveViewer: some View {', 'func viewerMore()')
        self.assertIn('cover: true', cover)

    def test_the_cover_keeps_the_kit_close_and_the_paging(self):
        viewer = body(read(L06 + 'ChatParts.swift'), 'struct L06ChatViewer: View {', 'struct L06ChatTextBounds')
        self.assertIn('CheinGlassClose { close(then: nil) }', viewer)
        self.assertIn('.scrollTargetBehavior(.paging)', viewer)
        self.assertIn('_shown = State(initialValue: cover)', viewer)
        self.assertIn('if cover {\n            onClose()', viewer)


class OneBackSwipeTests(unittest.TestCase):
    """2: im-new and blocked-users carry no second hand-made edge drag; post-detail (another agent) keeps the helper."""

    def test_new_message_and_blocked_have_no_edge_drag(self):
        new = body(read(L06 + 'People.swift'), 'struct L06NewMessages: View {', 'private func loadLive(')
        self.assertNotIn('.l06EdgeBack()', new)
        blocked = body(read(L06 + 'PeopleViews.swift'), 'struct BlockedUsersView: View {', 'private func loadLive(')
        self.assertNotIn('.l06EdgeBack()', blocked)

    def test_the_helper_stays_for_post_detail(self):
        self.assertIn('func l06EdgeBack() -> some View', read(L06 + 'ChannelViews.swift'))


class BlockedRowStacksTests(unittest.TestCase):
    """14: at the largest text sizes a blocked row stacks disc, name and 移出 instead of squeezing the name."""

    def test_the_blocked_row_stacks_at_accessibility_sizes(self):
        views = read(L06 + 'PeopleViews.swift')
        row = body(views, 'private func row(_ person: L06PeopleBlocked, index: Int) -> some View {', 'private func remove(')
        self.assertIn('let layout = typeSize.isAccessibilitySize\n                ? AnyLayout(VStackLayout(', row)
        self.assertIn(': AnyLayout(HStackLayout(spacing: CheinRadius.m))', row)
        self.assertIn('if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }', row)
        self.assertNotIn('HStack(spacing: CheinRadius.m) {', row)
        blocked = body(views, 'struct BlockedUsersView: View {', 'var body: some View')
        self.assertIn('@Environment(\\.dynamicTypeSize) private var typeSize', blocked)


class LiveRoomNameWrapsTests(unittest.TestCase):
    """15: at the largest text sizes the group name in a room chat wraps; it is not cut with an ellipsis."""

    def test_the_live_room_title_has_no_line_limit_at_accessibility_sizes(self):
        title = body(read(L06 + 'ChatLive.swift'), 'var liveRoomTitle: some View {', 'var liveRoomTrailing')
        self.assertIn('.lineLimit(typeSize.isAccessibilitySize ? nil : 1)', title)
        self.assertIn('.minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)', title)
        self.assertNotIn('.lineLimit(1)', title)


class LivePullToRefreshTests(unittest.TestCase):
    """21: im-new and blocked-users re-read on a pull; what is shown stays, a failed pull says 刷新失败，请重试 once."""

    def test_the_kit_refresh_awaits_the_page_read_only_when_live(self):
        modifier = body(read(L06 + 'Components.swift'), 'struct L06LiveRefresh: ViewModifier {', 'private struct L06PanelHeight')
        self.assertIn('content.refreshable { await action() }', modifier)
        self.assertIn('if on {', modifier)

    def test_new_message_pulls_its_live_read(self):
        people = read(L06 + 'People.swift')
        self.assertIn('.modifier(L06LiveRefresh(on: live) { await loadLive(pulled: true) })', people)
        load = body(people, 'private func loadLive(pulled: Bool = false) async {', 'private var peopleTopGroup')
        self.assertIn('if !pulled { liveFailed = false }', load)
        self.assertIn('if pulled, liveContacts != nil, !liveFailed {\n                session.toast(CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again"), haptic: .warning)', load)

    def test_blocked_pulls_its_live_read(self):
        views = read(L06 + 'PeopleViews.swift')
        self.assertIn('.modifier(L06LiveRefresh(on: CheinSafety.data != nil) { await loadLive(pulled: true) })', views)
        load = body(views, 'private func loadLive(pulled: Bool = false) async {', 'private static func row(')
        self.assertIn('if !pulled { liveFailed = nil }', load)
        self.assertIn('let answer = await safety.blockedMembers()\n', load)
        self.assertIn('guard !Task.isCancelled else { return }\n        switch answer {', load)
        # A refusal is not a failed connection: signed out shows 登录 as on the first read.
        self.assertIn('if pulled, message != "signed-out", liveRows != nil, liveFailed == nil {\n                session.toast(CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again"), haptic: .warning)', load)


class DirectComposerGlyphClampTests(unittest.TestCase):
    """Needs a real phone 6: the direct chat's ＋ / ☺ / send glyphs stop at xLarge at AX sizes, as the room chat's do."""

    def test_the_composer_clamp_is_the_same_for_both_chats(self):
        chat = read(L06 + 'ChatView.swift')
        clamp = body(chat, 'private var composerIconSize: DynamicTypeSize {', 'var activeComposer: some View')
        self.assertIn('typeSize.isAccessibilitySize ? .xLarge : typeSize', clamp)
        self.assertNotIn('kind == .room', clamp)
        composer = body(chat, 'var activeComposer: some View', 'func send()')
        self.assertEqual(composer.count('.dynamicTypeSize(composerIconSize)'), 4)


if __name__ == '__main__':
    unittest.main()
