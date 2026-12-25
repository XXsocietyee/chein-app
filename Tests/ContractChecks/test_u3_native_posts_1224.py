"""UI-3 native behaviour, posts batch (12-24): post, editor, channel, monthly impact.
Source guards from audit A (`native-behaviour-ui3a-1224.md`); each fails when its fault comes back."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L06 = 'CheinUI/Sources/L06Messages/'
L01 = 'CheinUI/Sources/L01Frame/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class PostEditorSheetTests(unittest.TestCase):
    """3: 编辑 / 引用 / 展开编辑 present the editor as a sheet, never a push that drops the typed post."""

    def test_post_detail_presents_the_editor_as_a_sheet(self):
        post = read(L06 + 'PostViews.swift')
        opener = body(post, 'private func open(_ id: String', 'session.go(')
        self.assertIn('if CheinLink.to(id) == "post-compose" {', opener)
        self.assertIn('editor = L06EditorRequest(params: context ?? [:])', opener)
        self.assertIn('return', opener[opener.index('"post-compose"'):])
        self.assertIn('.sheet(item: $editor, onDismiss: rereadAfterEdit)', post)
        self.assertIn('L06MessagesScreen(pageID: "post-compose", params: request.params)', post)
        # The sheet starts its own navigation: it never pushes onto the stack of the page under it.
        sheet = body(post, '.sheet(item: $editor, onDismiss: rereadAfterEdit) {', '.fullScreenCover(')
        self.assertIn('.cheinOwnsNavigation()', sheet)
        self.assertNotRegex(post, r'session\.go\("post-compose"')

    def test_after_saving_the_post_is_read_again(self):
        post = read(L06 + 'PostViews.swift')
        reread = body(post, 'private func rereadAfterEdit()', '// MARK: - Live data')
        self.assertIn('await loadLive(liveID, keepShown: true)', reread)


class PostEditorStackTests(unittest.TestCase):
    """Batch 30: pushed, the editor showed the page under it. It built a stack of its own inside the lane's."""

    def test_the_editor_uses_the_stack_of_its_lane(self):
        compose = read(L06 + 'PostComposeSheet.swift')
        page = body(compose, '    var body: some View {', 'private var showsEditor: Bool')
        code = '\n'.join(line for line in page.splitlines() if not line.strip().startswith('//'))
        self.assertIn('CheinNavigationRoot {', code)
        self.assertNotIn('cheinOwnsNavigation', code)
        self.assertIn('.navigationBarBackButtonHidden(true)', code)

    def test_an_edge_swipe_keeps_what_was_typed(self):
        compose = read(L06 + 'PostComposeSheet.swift')
        stack = body(compose, 'CheinNavigationRoot {', '.toolbar {')
        self.assertIn('.cheinSystemSwipeBack(dirty || busy ? false : nil)', stack)

    def test_the_page_is_filled_once(self):
        compose = read(L06 + 'PostComposeSheet.swift')
        appear = body(compose, '.onAppear {', '.cheinResumesAfterSignIn(')
        self.assertIn('if seeded { checkAccount() } else {', appear)
        self.assertIn('seeded = true', appear)
        self.assertNotIn('onAppear(perform: seed)', compose)
        again = body(compose, 'private func checkAccount() -> Bool {', 'private func seed() {')
        self.assertNotIn('photoPickerPresented', again)
        self.assertNotIn('restoreDraft', again)

    def test_the_frame_sheet_starts_its_own_stack(self):
        sheet = body(read(L01 + 'Shell.swift'), 'private var composeSheet: some View {', '} else {')
        self.assertIn('.cheinOwnsNavigation()', sheet)


class PostDraftsPushTests(unittest.TestCase):
    """5: 草稿箱 is pushed inside the editor's own stack, never a sheet on the editor sheet."""

    def test_drafts_are_a_push_in_the_editor_stack(self):
        compose = read(L06 + 'PostComposeSheet.swift')
        root = body(compose, 'CheinNavigationRoot {', '.toolbar {')
        self.assertIn('.navigationDestination(isPresented: $draftsShown) {', root)
        self.assertIn('L06PostDraftsPage(entries: draftEntries, pick: pickDraft, remove: removeDraft)', root)
        self.assertIn('draftsShown = true', body(compose, 'private func openDrafts()', 'private func reloadDrafts()'))
        self.assertNotIn('sheet = .drafts', compose)
        # The drafts rows exist once, in L06PostDraftsPage: the old sheet and its case are gone.
        editor = read(L06 + 'U3PostEditor.swift')
        self.assertNotIn('U3PostDraftsSheet', editor + compose)
        self.assertNotRegex(body(editor, 'enum U3PostEditorSheet', '}'), r'\bdrafts\b')

    def test_the_drafts_page_has_no_close_of_its_own(self):
        page = body(read(L06 + 'PostComposeSheet.swift'), 'struct L06PostDraftsPage: View {', 'struct L06ComposeRemoveButton')
        self.assertNotIn('cheinSheetBar', page)
        self.assertNotIn('CheinSheetRoot', page)
        self.assertNotIn('cancellationAction', page)
        self.assertIn('.navigationTitle(CheinCopy(zh: "草稿箱", en: "Drafts").text(lang))', page)


class PostDetailEdgeBackTests(unittest.TestCase):
    """2: post-detail draws no second hand-made edge drag over the system back swipe."""

    def test_post_detail_has_no_l06_edge_back(self):
        self.assertNotIn('.l06EdgeBack()', read(L06 + 'PostViews.swift'))


class PostViewerCoverTests(unittest.TestCase):
    """10: the picture viewer is a full-screen cover with the kit close, not a layer drawn inside the page."""

    def test_post_detail_presents_the_viewer_as_a_cover(self):
        post = read(L06 + 'PostViews.swift')
        self.assertIn('.fullScreenCover(isPresented: $showViewer, onDismiss: runAfterViewer) {', post)
        overlay = body(post, '.overlay {\n            L06DragSheet(isPresented: replyPresented)', 'L06MotionChrome(')
        self.assertNotIn('L06PostViewer', overlay)
        self.assertEqual(post.count('L06PostViewer('), 1)
        # 举报 and 转发 run after the cover is gone, never as a presentation on top of it.
        more = body(post, 'private func viewerMore()', 'private func closeViewer()')
        self.assertIn('afterViewer = { report(postTarget) }', more)
        self.assertNotIn('stageMenu', more)

    def test_the_viewer_keeps_the_kit_close_paging_and_drag(self):
        kit = body(read(L06 + 'PostKit.swift'), 'struct L06PostViewer: View {', 'private func pill(')
        self.assertIn('CheinGlassClose { dismiss() }', kit)
        self.assertIn('DragGesture(minimumDistance: CheinRadius.xs)', kit)
        self.assertIn('L06Popups(menu: $menu, dialog: .constant(nil))', kit)


class PostDetailVoiceOverTests(unittest.TestCase):
    """17, 18: the like button reads its count and state; a reply's menu has a VoiceOver action."""

    def test_like_reads_count_and_state(self):
        like = body(read(L06 + 'PostViews.swift'), 'private var likeAct: some View', 'private var replyAct')
        self.assertIn('.accessibilityValue(Text(countText(likeCount)))', like)
        self.assertIn('.accessibilityAddTraits(liked ? .isSelected : [])', like)

    def test_reply_menu_is_a_voiceover_action(self):
        post = read(L06 + 'PostViews.swift')
        row = post[post.rfind('Text(L06PostRich.text(reply.text.text(lang)))'):post.index('.l06Hold { replyMenu(reply) }')]
        self.assertIn('.accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) { replyMenu(reply) }', row)


class ChannelSystemMenuTests(unittest.TestCase):
    """8: on the live channel page the club ⋯ and the 消息 ⋯ are system menus; the room hold is a context menu."""

    def test_live_menus_are_system_menus(self):
        page = read(L01 + 'U3ChannelLivePage.swift')
        self.assertIn('menu: nil, items: clubMenu(club)', page)
        self.assertIn('L01ChanMessagesHead(write: { place.open("im-new", [:]) }, items: messagesMenu(all))', page)
        self.assertNotIn('items: clubMenu(club)))', page)
        self.assertNotIn('items: messagesMenu(all)))', page)
        row = body(page, 'private func roomRow(', 'private func open(')
        self.assertIn('.contextMenu { L01ChanMenuItems(items: menu) }', row)
        self.assertNotIn('L01ChanRoomButton', row)
        self.assertNotIn('present(', row)

    def test_the_glass_menu_is_a_system_menu(self):
        kit = body(read(L01 + 'L01Channel.swift'), 'struct L01ChanGlassMenu: View {', 'struct L01ChanTile: View {')
        self.assertIn('Menu {', kit)
        self.assertIn('Button(role: item.destructive ? .destructive : nil) { item.run() }', kit)
        parts = read(L01 + 'L01ChannelParts.swift')
        self.assertEqual(parts.count('L01ChanGlassMenu(symbol: "ellipsis"'), 2)

    def test_live_messages_head_draws_no_dead_more_button(self):
        head = body(read(L01 + 'L01ChannelParts.swift'), 'struct L01ChanMessagesHead: View {', 'struct L01ChanMessageRow')
        live = head[head.index('if let items {'):head.index('} else {', head.index('if let items {'))]
        self.assertIn('if !items.isEmpty {', live)
        self.assertNotIn('L01ChanGlassButton', live)


class ChannelBannerTests(unittest.TestCase):
    """13: at accessibility sizes the club banner grows with its text; only the picture layers are clipped."""

    def test_banner_height_is_fixed_only_below_accessibility_sizes(self):
        banner = body(read(L01 + 'L01ChannelParts.swift'), 'struct L01ChanServerBanner<Picture: View>: View {', 'private var title: some View')
        self.assertIn('.frame(height: typeSize.isAccessibilitySize ? nil : L01ChanMetric.banner, alignment: .bottomLeading)', banner)
        self.assertIn('minHeight: L01ChanMetric.banner', banner)
        self.assertNotRegex(banner, r'\.frame\(height: L01ChanMetric\.banner\)')
        self.assertLess(banner.index('.background(alignment: .bottomLeading) {'), banner.index('picture()'))


class AccessibilityStackTests(unittest.TestCase):
    """14: at accessibility sizes the channel tiles, the impact stats and the chart date line stack."""

    def test_channel_tiles_stack(self):
        panel = body(read(L01 + 'U3ChannelLivePage.swift'), 'private func clubPanel(', 'L01ChanTile(symbol: "calendar"')
        self.assertIn('let tiles = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))', panel)
        self.assertIn('tiles {', panel)

    def test_impact_stats_and_dates_stack(self):
        kit = read(L01 + 'G1BImpactKit.swift')
        stats = body(kit, 'struct G1BStats: View {', 'struct G1BDailyChart: View {')
        self.assertIn('typeSize.isAccessibilitySize\n            ? AnyLayout(VStackLayout(alignment: .leading', stats)
        self.assertIn('.lineLimit(typeSize.isAccessibilitySize ? nil : 1)', stats)
        self.assertNotIn('HStack(alignment: .top, spacing: CheinRadius.s) {', stats)
        chart = body(kit, 'struct G1BDailyChart: View {', 'private var grid: some View')
        self.assertIn('let dates = typeSize.isAccessibilitySize', chart)
        self.assertIn('dates {', chart)


class PullToRefreshTests(unittest.TestCase):
    """21: impact-month and post-detail read again on pull; what is shown stays after a failed read."""

    def test_impact_month_pull_awaits_the_live_read(self):
        page = body(read(L01 + 'ImpactSafety.swift'), 'struct ImpactMonthPage: View {', 'private func openCard()')
        self.assertIn('.refreshable { await refresh() }', page)
        refresh = body(page, 'private func refresh() async {', 'private var dateLine')
        self.assertIn('await provider.l01Month()', refresh)
        self.assertIn('case .some(.loaded), .some(.empty):', refresh)
        self.assertIn('session.toast(CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again"))', refresh)
        self.assertNotIn('live = .loading', refresh)

    def test_post_detail_pull_keeps_the_post(self):
        post = read(L06 + 'PostViews.swift')
        threads = body(post, 'private var threads: some View', 'LinearGradient(')
        self.assertIn('.refreshable {', threads)
        self.assertIn('await loadLive(liveID, keepShown: true)', threads)
        live = body(post, 'private func loadLive(_ id: Int, keepShown: Bool = false) async {', 'private static func makeLivePost')
        failed = live[live.index('case .failed(let failure):'):live.index('let next: String')]
        self.assertIn('if keepShown, livePost != nil, failure == .network {', failed)
        self.assertIn('session.toast("刷新失败，请重试", "Couldn\'t refresh. Try again", haptic: .warning)', failed)
        # A choice is kept by id: the reply being answered goes when a read drops it.
        self.assertIn('if let replyTarget, !rows.contains(where: { $0.id == replyTarget }) { self.replyTarget = nil }', live)


if __name__ == '__main__':
    unittest.main()
