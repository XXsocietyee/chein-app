"""ui-1 12-24 (FRAME-STACK-29): pages opened from a tab are system pushes; the orders sheet is a kit sheet."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def block(text, start, end='\n}\n'):
    return text.split(start, 1)[1].split(end, 1)[0]


class OrdersSheetTests(unittest.TestCase):
    def test_orders_open_as_a_kit_sheet_with_one_bar(self):
        sheet = block(read('CheinUI/Sources/CheinApp/CheinAppRoot.swift'), 'private struct CheinOrdersSheet')
        self.assertIn('CheinSheetRoot {', sheet)
        self.assertIn('.cheinSheetBar(CheinCopy(zh: "我的订单", en: "My orders").text(lang)) { dismiss() }', sheet)
        # No loose chevron over the list: the sheet's Close is the only way out.
        self.assertNotIn('CheinBackButton', sheet)


class FrameStackTests(unittest.TestCase):
    def test_pages_are_system_pushes(self):
        shell = read('CheinUI/Sources/L01Frame/Shell.swift')
        self.assertIn('CheinLaneStack(path: framePath, startsOnPath: true)', shell)
        self.assertIn('set: { next in session.systemPath(next) }', shell)
        # The own slide, the under page and the own edge drag are gone (point 8).
        for gone in ('L01BackSwipe', 'backX', 'swipeFinishing', 'edgeSwipe', 'edgeDragging', 'underID',
                     'showsUnderPage', 'voiceOverBack', '.transition(session.cardOrigin', 'scaleEffect(session.cardOrigin'):
            self.assertNotIn(gone, shell, gone)

    def test_tab_bar_belongs_to_the_root_layer(self):
        shell = read('CheinUI/Sources/L01Frame/Shell.swift')
        root = shell.split('private var rootLayer: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('if isTab { rootBar }', root)
        bar = shell.split('private var rootBar: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('if !rootHidesDock { dock }', bar)
        self.assertIn('plusButton', bar)
        self.assertIn('showsInlineTitle', root)
        self.assertIn('.cheinHidesSystemBar(!session.hosted)', root)
        body = shell.split('var body: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertNotIn('{ dock }', body)
        # Over everything, outside the stack.
        for kept in ('L01PostLauncher', 'L01SheetStack', 'undoBar', 'L01ChanLiftLayer', 'session.outcome'):
            self.assertIn(kept, body, kept)

    def test_every_page_keeps_its_frame_environment(self):
        shell = read('CheinUI/Sources/L01Frame/Shell.swift')
        page = shell.split('private func framePage(_ id: String, index: Int?) -> some View {', 1)[1].split('\n    }\n', 1)[0]
        for kept in ('cheinDockHiders', 'cheinPosts', 'cheinRootTab', 'ownRootTab(origin: id)'):
            self.assertIn(kept, page, kept)
        self.assertIn('.environment(\\.l01StackIndex, index)', page)
        self.assertIn('session.entry(at: $0, id: id).state', page)
        self.assertIn('.id(id + state)', shell)
        self.assertIn('ground(route.id)', shell)

    def test_lane_stack_can_start_on_its_path(self):
        lane = read('CheinUI/Sources/CheinRoute/CheinLaneStack.swift')
        self.assertIn('startsOnPath ? NavigationPath(path.map { CheinLaneEntry(owner: owner, route: $0) }) : NavigationPath()', lane)
        self.assertIn('seededBy: startsOnPath ? owner : nil', lane)

    def test_frame_pages_draw_no_chevron_on_a_push(self):
        catalog = read('CheinUI/Sources/L01Frame/Catalog.swift')
        self.assertIn('.environment(\\.cheinSystemBack, inheritedSystemBack || Self.systemBack(id: id, pushed: pushed))', catalog)
        session = read('CheinUI/Sources/L01Frame/Session.swift')
        header = session.split('struct L01PushedHeader<Trailing: View>: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('.l01SystemTitle(title, trailing: trailing)', header)

    def test_card_openings_are_plain_system_pushes(self):
        # Point 7 and review 6: nothing draws a card origin any more, so neither the flag nor the parameter exists.
        import glob
        for path in glob.glob(str(ROOT / 'CheinUI/Sources/**/*.swift'), recursive=True):
            text = pathlib.Path(path).read_text(encoding='utf-8')
            self.assertNotIn('cardOrigin', text, path)
            self.assertNotIn('fromCard:', text, path)

    def test_a_pushed_page_never_hides_the_tab_bar(self):
        dock = read('CheinUI/Sources/CheinRoute/CheinDockVisibility.swift')
        self.assertIn('if CheinDockHiders.hides(pushed: pushed) { hiders?.insert(token) }', dock)
        self.assertIn('nonisolated public static func hides(pushed: Bool) -> Bool { !pushed }', dock)

    def test_the_bar_carries_its_own_motion_in_the_root(self):
        shell = read('CheinUI/Sources/L01Frame/Shell.swift')
        bar = shell.split('private var rootBar: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('.modifier(L01RootBarMotion(session: session))', bar)
        motion = shell.split('private struct L01RootBarMotion: ViewModifier {', 1)[1].split('\n}\n', 1)[0]
        for kept in ('accessibilityReduceMotion', 'value: session.dockCollapsed', 'value: session.menuExpanded',
                     'value: session.statusOpen', 'transaction.disablesAnimations = true'):
            self.assertIn(kept, motion, kept)

    def test_no_empty_bar_item_on_the_live_month(self):
        month = read('CheinUI/Sources/L01Frame/ImpactSafety.swift')
        self.assertNotIn('{ if shown == nil { shareCardButton } }', month)
        self.assertIn('.l01SystemTitle(CheinCopy(zh: "本月足迹", en: "This month")) { EmptyView() }', month)

    def test_linked_page_reads_one_entry_by_route(self):
        session = read('CheinUI/Sources/L01Frame/Session.swift')
        linked = session.split('struct L01LinkedPage: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('session.entry(at: $0, id: id).params', linked)
        self.assertIn('session.entry(at: $0, id: id).state', linked)
        self.assertNotIn('states["safety-share"] =', session)
        intake = read('CheinUI/Sources/L01Frame/L01OpenIntake.swift')
        self.assertIn('L01OpenPlacement.carryOut(placement', intake)
        self.assertNotIn('session.setState(request.page', intake)


if __name__ == '__main__':
    unittest.main()
