"""ui-3, batch 29 (ui/u3-menus-pins-1224): menus open at their control, one menu per control, one drop pin, share in
one step. Needs the kit of #1100: `cheinMenuSource()`, `CheinActionsHost`, `CheinPin(style:)`, `CheinShareNow`.

1. A menu opens at the control that was tapped: the control carries `.cheinMenuSource()` (a hold-only control does not).
2. 我的模板 › ⋯ › 删除: the row menu and 删除这个模板？ are kit hosts that wait for each other; 赠送 › 撤回 the same.
3. The approved drop pin (`I('pin')`) replaces SF `mappin` in the L02, L06 and L11 places of the brief.
4. 分享 whose sheet held only 分享到… and 复制链接 opens the system share sheet at once, with the same name, text and link.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / 'CheinUI/Sources'


def code(rel):
    """The file without its comment lines."""
    lines = (SRC / rel).read_text(encoding='utf-8').splitlines()
    return '\n'.join(line for line in lines if not line.lstrip().startswith('//'))


def block(source, start):
    """From `start` to the end of its block, by indentation."""
    at = source.index(start)
    indent = re.match(r' *', source[source.rfind('\n', 0, at) + 1:]).group(0)
    return source[at:source.index(f'\n{indent}}}', at)]


def marked(source, opener, window=6):
    """The control that `opener` starts carries `.cheinMenuSource()` within `window` lines after its closing line."""
    at = source.index(opener)
    tail = source[at:].split('\n')
    return any('.cheinMenuSource()' in line for line in tail[:window + opener.count('\n') + 8])


class MenusOpenAtTheirControl(unittest.TestCase):
    MARKS = {
        'L02Discover/Square.swift': 2,
        'L02Discover/SavedNotify.swift': 4,
        'L06Messages/PeopleViews.swift': 2,
        'L06Messages/PostViews.swift': 4,
        'L06Messages/PostKit.swift': 1,
        'L06Messages/ChatView.swift': 3,
        'L06Messages/ChatLive.swift': 1,
        'L06Messages/ChatParts.swift': 1,
        'L11Checkout/ActivityDetailView.swift': 2,
        'L11Checkout/CheckoutView.swift': 1,
        'L13Orders/Screen.swift': 1,
        'L13Orders/TicketViews.swift': 2,
        'L13Orders/OrderDetailView.swift': 1,
        'L13Orders/CouponViews.swift': 1,
        'L17Topics/Topics.swift': 2,
        'L17Topics/Templates.swift': 3,
        'L17Topics/Earnings.swift': 1,
        'L17Topics/MyTemplates.swift': 2,
        'L12Passes/MarketScreen.swift': 1,
    }

    def test_each_tapped_control_carries_the_mark(self):
        for rel, count in self.MARKS.items():
            self.assertGreaterEqual(code(rel).count('.cheinMenuSource()'), count, rel)

    def test_the_controls_named_in_the_brief(self):
        self.assertTrue(marked(code('L02Discover/Square.swift'), 'openPop(.postMenu)'))
        self.assertTrue(marked(code('L06Messages/PostViews.swift'), '{ navMore() }'))
        self.assertTrue(marked(code('L06Messages/ChatView.swift'), 'glass: true) { more() }'))
        self.assertTrue(marked(code('L11Checkout/ActivityDetailView.swift'), 'store.dialog = .address(full: true)'))
        self.assertTrue(marked(code('L13Orders/OrderDetailView.swift'), 'session.openMap(address)'))
        self.assertTrue(marked(code('L17Topics/Earnings.swift'), 'id: "earn-more"'))

    def test_hold_only_and_swipe_rows_carry_no_mark(self):
        # The L06 hold menus, the chat bubble (UIKit hold surface) and the swipe row of the message list stay unmarked.
        posts = code('L06Messages/PostViews.swift')
        self.assertNotRegex(posts, r'\.l06Hold \{[^\n]*\}\n\s*\.cheinMenuSource\(\)')
        self.assertNotIn('onTap: { tap(bubble) }.cheinMenuSource()', code('L06Messages/ChatView.swift'))
        self.assertNotIn('.cheinMenuSource()', code('L06Messages/IMListView.swift'))

    def test_never_two_system_menus_on_one_view(self):
        chained = re.compile(r'\.cheinActions\((?:[^\n]*)\)\n\s*\.(?:cheinActions|confirmationDialog)\(')
        for lane in ('L02Discover', 'L06Messages', 'L11Checkout', 'L12Passes', 'L13Orders', 'L17Topics'):
            for path in sorted((SRC / lane).glob('*.swift')):
                self.assertIsNone(chained.search(code(f'{lane}/{path.name}')), path.name)


class EventShareOpensAfterTheMenu(unittest.TestCase):
    """QA-390, second half: event page ⋯ › 分享活动 closed the menu and no share sheet came."""

    def setUp(self):
        self.share = code('L11Checkout/L11LiveShare.swift')
        self.tools = block(self.share, 'struct L11LiveTools: ViewModifier {')

    def test_no_plain_menu_on_the_more_button(self):
        self.assertNotIn('.cheinActions(', self.share)
        self.assertNotIn('.cheinActions(', code('L11Checkout/ActivityDetailView.swift'))
        self.assertIn('.overlay(alignment: .topTrailing) { menuHost }', self.tools)
        close = block(self.tools, 'private func closeMenu() {')
        self.assertIn('if tool == .menu { tool = nil }', close)

    def test_the_share_step_is_not_set_in_the_turn_of_the_menu_row(self):
        self.assertIn('CheinPopupAction(t("分享活动", "Share event")) { shareAfterMenu() }', self.share)
        self.assertNotIn('{ tool = .share }\n', block(self.tools, 'private var menu: [CheinPopupAction] {'))
        self.assertIn('private func shareAfterMenu() { openAfterMenu(.share) }', self.tools)
        wait = block(self.tools, 'private func openAfterMenu(')
        self.assertIn('tool = nil\n        Task { @MainActor in', wait)
        self.assertIn('await CheinSystemPopupGate.closed()', wait)
        self.assertIn('tool = L11LiveMenu.afterMenu(step, current: tool, mounted: mounted)', wait)
        rule = block(self.share, 'static func afterMenu(')
        self.assertIn('mounted && current == nil ? step : current', rule)

    def test_compose_rows_wait_like_add_place(self):
        compose = code('L06Messages/PostComposeSheet.swift')
        more = block(compose, 'private var moreActions: [CheinPopupAction] {')
        self.assertEqual(more.count('await CheinSystemPopupGate.closed()'), 3)
        self.assertNotIn('Task.sleep', more)
        self.assertNotIn(') { sheet = .activity }', more)
        self.assertNotIn(') { sheet = .club }', more)


class SecondQuestionWaits(unittest.TestCase):
    def setUp(self):
        self.src = code('L17Topics/MyTemplates.swift')
        self.popups = block(self.src, 'private var popups: some View {')

    def test_menu_and_question_are_kit_hosts(self):
        self.assertNotIn('.cheinActions(', self.src)
        self.assertNotIn('.cheinAlert(', self.src)
        self.assertIn('.overlay { popups }', self.src)
        self.assertIn('CheinActionsHost(', self.popups)
        self.assertIn('CheinAlertHost(', self.popups)

    def test_delete_closes_the_menu_then_asks_and_deletes(self):
        self.assertIn('menu = nil\n                        item.action()', self.popups)
        self.assertRegex(self.src, r'CheinPopupAction\(L17Copy\("删除", "Delete"\)\.text\(lang\), role: \.destructive\) \{ askDelete\(target\) \}')
        ask = block(self.src, 'private func askDelete(')
        self.assertIn('confirm = target', ask)
        self.assertIn('role: .destructive) {\n                    confirm = nil\n                    delete(target)', self.popups)
        self.assertIn('L17Copy("删除「\\(target.row.title.zh)」？", "Delete “\\(target.row.title.en)”?")', self.popups)

    def test_cancel_is_the_system_cancel(self):
        # No ordinary 取消 row: both hosts add the system Cancel (role cancel), and closing clears only its own target.
        actions = block(self.src, 'private func menuActions(')
        self.assertNotIn('"取消"', actions)
        self.assertNotIn('cancel:', self.popups)
        self.assertIn('onClose: { if menu == target { menu = nil } }', self.popups)
        self.assertIn('onClose: { if confirm == target { confirm = nil } }', self.popups)

    def test_gift_menu_waits_for_its_revoke_question(self):
        market = code('L12Passes/MarketScreen.swift')
        self.assertNotIn('.cheinActions(', market)
        self.assertIn('if sheet == .giftMenu {\n                CheinActionsHost(', market)
        self.assertIn('cancel: L12Copy.cancel.text(lang),\n                    onClose: { if sheet == .giftMenu { sheet = nil } }', market)
        self.assertIn('sheet = nil\n                            dialog = .revoke', market)


class OneDropPin(unittest.TestCase):
    FILES = [
        'L02Discover/MapCity.swift', 'L02Discover/L02SearchMapLive.swift', 'L02Discover/Chrome.swift',
        'L02Discover/L02MCKit.swift', 'L02Discover/SavedNotify.swift', 'L02Discover/G1DMapArt.swift',
        'L06Messages/U3PostEditor.swift', 'L06Messages/ChatView.swift',
        'L11Checkout/OfficialDetailView.swift', 'L11Checkout/LiveAddressSheet.swift', 'L11Checkout/L11LiveDetail.swift',
        'L11Checkout/ActivityDetailView.swift',
    ]

    def test_no_needle_pin_is_drawn(self):
        for rel in self.FILES:
            src = code(rel)
            self.assertNotIn('Image(systemName: "mappin")', src, rel)
            self.assertNotIn('CheinPaperLeadIcon("mappin")', src, rel)

    def test_named_parts_draw_the_pin_for_mappin_only(self):
        glyph = block(code('L02Discover/Chrome.swift'), 'struct L02Glyph: View {')
        self.assertIn('if symbol == "mappin" {\n            CheinPin(style: style)', glyph)
        self.assertIn('Image(systemName: symbol)', glyph)
        for rel, part in (('L02Discover/Chrome.swift', 'struct L02StateBox: View {'),
                          ('L02Discover/Chrome.swift', 'struct L02HaloTile: View {'),
                          ('L02Discover/L02MCKit.swift', 'struct L02MCTeardrop: View {'),
                          ('L02Discover/G1DMapArt.swift', 'struct G1DMapDiamond: View {')):
            self.assertIn('L02Glyph(symbol', block(code(rel), part), part)
        for rel in ('L02Discover/L02MCKit.swift', 'L02Discover/L02SearchMapLive.swift'):
            self.assertIn('L02Glyph(icon, .footnote)', block(code(rel), 'private func meta('), rel)

    def test_kit_lead_icon_is_drawn_at_the_place_of_use(self):
        tile = block(code('L11Checkout/Chrome.swift'), 'struct L11PinLeadIcon: View {')
        self.assertIn('CheinPin(style: .body)', tile)
        self.assertIn('.frame(width: 40, height: 40)', tile)
        self.assertIn('CheinPaper.ink.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous)', tile)
        for rel in ('L11Checkout/OfficialDetailView.swift', 'L11Checkout/L11LiveDetail.swift', 'L11Checkout/ActivityDetailView.swift'):
            self.assertIn('L11PinLeadIcon()', code(rel), rel)

    def test_left_as_they_are(self):
        # A Label in a system menu keeps its symbol; mappin.and.ellipse is another symbol.
        coupons = code('L13Orders/CouponViews.swift')
        self.assertIn('Label(L13Copy.directions.text(lang), systemImage: "mappin")', coupons)
        self.assertIn('.icon("mappin.and.ellipse")', coupons)


class ShareInOneStep(unittest.TestCase):
    def test_saved_cards_share_at_once_in_live(self):
        saved = code('L02Discover/SavedNotify.swift')
        share = block(saved, 'private func shareButton<')
        self.assertIn('if isLive, let item {\n            CheinShareNow(title: item.name, text: item.text, link: item.link, label: face)', share)
        self.assertIn('Button(action: { startShare(item) }, label: face)', share)
        self.assertIn('size: L02SNMetric.favAction, share: isLive ? shared : nil) { startShare(shared) }', saved)
        glass = block(code('L02Discover/L02SNKit.swift'), 'struct L02SNGlassButton: View {')
        self.assertIn('CheinShareNow(title: share.name, text: share.text, link: share.link) { face }', glass)

    def test_l17_shares_without_a_friend_open_at_once(self):
        sheets = code('L17Topics/Sheets.swift')
        now = block(sheets, 'struct L17ShareNow<Face: View>: View {')
        self.assertIn('CheinShareNow(title: L17StageShare.name(share.text), text: share.text, link: share.link, label: face)', now)
        stage = block(sheets, 'struct L17StageShare: View {')
        self.assertIn('name: Self.name(text)', stage)
        self.assertIn('link: friend == nil ? (link ?? CheinShareLink.link()) : friend?.link', stage)
        self.assertIn('case share(String, friend: CheinSendToChatRequest? = nil, link: String? = nil)', code('L17Topics/Session.swift'))

    def test_l17_shares_carry_the_page_link_or_are_not_drawn_in_release(self):
        # A share carries the page's name and its own link; with only the app's link left, no button in Release.
        templates = code('L17Topics/Templates.swift')
        game = block(templates, 'struct L17TemplateDetail: View {')
        link = block(game, 'private var shareLink: String? {')
        self.assertIn('guard L17Live.isLive, let id = sourceParam else { return nil }', link)
        self.assertIn('CheinShareLink.link("pages/templatedetail/templatedetail?id=\\(id)")', link)
        self.assertIn('private var showsShare: Bool { CheinData.samplesAllowed || shareLink != nil }', game)
        self.assertIn('showsShare ? L17MenuItem(id: "tpl-share"', game)
        self.assertIn('if showsShare {\n                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More"))', game)
        self.assertIn('share: CheinData.samplesAllowed ? nil : L17Share(text: shareLine(game.title), link: shareLink)', game)
        self.assertIn('session.present(.share(shareLine(game.title), link: shareLink))', game)
        self.assertNotIn('session.present(.share(shareLine(game.title)))', game)
        theme = block(templates, 'struct L17TopicTemplateDetail: View {')
        # 14th group: the theme template now has its own link (`pages/templatedetail/topic-detail/index?id=`, the
        # form of Core's `PublicContentShareLink.topicTemplate(id:)`); without it, still no ⋯ and no dock share.
        self.assertIn('private var showsShare: Bool { CheinData.samplesAllowed || shareLink != nil }', theme)
        self.assertIn('hasTrailing: showsShare', theme)
        self.assertIn('if showsShare {\n                L17IconButton(name: "ellipsis"', theme)
        self.assertIn('if showsShare {\n                    L17TplDockShare(label: L17Copy("分享主题模板"', theme)
        self.assertIn('share: CheinData.samplesAllowed ? nil : L17Share(text: shareLine, link: shareLink)', theme)
        self.assertNotIn('session.present(.share(shareLine))', theme)
        info = code('L17Topics/Info.swift')
        self.assertIn('guard provider != nil, let path = Self.sharePath(docID: session.docID) else { return nil }', info)
        path = block(info, 'nonisolated static func sharePath(docID: String) -> String? {')
        self.assertIn('docID.hasPrefix("info-")', path)
        self.assertIn('return "subpackageA/pages/infomationdetail/infomationdetail?id=\\(id)"', path)
        # Release: only on the read article (no other article's or sample's title while loading or after an error).
        self.assertIn('if CheinData.samplesAllowed ? ["normal", "loading", "error"].contains(phase) : (phase == "normal" && shareLink != nil) {', info)
        self.assertIn('share: CheinData.samplesAllowed ? nil : L17Share(text: shareText, link: shareLink)', info)

    def test_shelf_card_menu_has_no_app_link_share_in_release(self):
        card = block(code('L17Topics/TemplatesFidKit.swift'), 'struct L17TplCardMenu: ViewModifier {')
        self.assertIn('if CheinData.samplesAllowed {\n                    Button(action: { present(.share(shareLine)) })', card)
        self.assertIn('if CheinData.samplesAllowed, let link = CheinShareLink.link() {', card)

    def test_the_routes_behind_those_links(self):
        intake = (ROOT / 'App/NativeSessionLinkIntake.swift').read_text(encoding='utf-8')
        self.assertIn('case "subpackageA/pages/infomationdetail/infomationdetail":', intake)
        self.assertIn('case .template: page = "template-detail"', intake)
        routing = (ROOT / 'Core/NativeEntryRouting.swift').read_text(encoding='utf-8')
        self.assertIn('case .template: return "/pages/templatedetail/templatedetail"', routing)

    def test_sheets_that_can_show_a_friend_stay(self):
        self.assertIn('friend: CheinSendToChatRequest(kind: .club', code('L01Frame/U3ChannelLivePage.swift'))
        self.assertIn('friend: request,', code('L11Checkout/L11LiveShare.swift'))
        self.assertIn('session.present(.share(shareText, friend: friendRequest))', code('L17Topics/Topics.swift'))


if __name__ == '__main__':
    unittest.main()
