"""lane-back-1224 (WAVE-B-1224 A): one back on the first page of a push in the play kit and growth lanes.

L20Play: inside a stack the native pages push (`pushing`), the drawn back steps aside on a push, an overlay holds the
swipe. L16Growth: the lane's first page has the pushed pages' swipe gate. L03RoamLive: a first page that another lane
pushed keeps the system back. L05Journey: the open stamp and the Christmas city flip card hold the swipe.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / 'CheinUI/Sources'


def read(rel):
    return (SRC / rel).read_text(encoding='utf-8')


class LaneBackTests(unittest.TestCase):
    def test_l20_pages_push_inside_a_stack(self):
        catalog = read('L20Play/Catalog.swift')
        body = catalog.split('@ViewBuilder public var body: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('L20Play.pushesInStack(inStack: stackHost != nil', body)
        self.assertIn('pushing(kit: L20Play.usesKitFrame(', body)
        pushing = catalog.split('private func pushing(kit: Bool) -> some View {', 1)[1].split('\n    }\n', 1)[0]
        for line in ('.environment(\\.cheinSystemBack, pushedPage)',
                     '.navigationDestination(item: $session.pushed)',
                     'L20PushedPage(push: push, log: log)',
                     '.cheinSystemSwipeBack(L20Play.blocksSwipe(',
                     'session.framed = true',
                     'session.leave = {'):
            self.assertIn(line, pushing)
        self.assertNotIn('private var framed: some View', catalog)

    def test_l20_push_has_one_header_row(self):
        catalog = read('L20Play/Catalog.swift')
        pushing = catalog.split('private func pushing(kit: Bool) -> some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('.environment(\\.l20SystemBar, pushedPage && !kit)', pushing)
        chrome = read('L20Play/Chrome.swift')
        nav = chrome.split('struct PlayNav: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('} else if systemBar {\n            barItems', nav)
        self.assertIn('ToolbarItem(placement: .primaryAction) { trail }', nav)
        screen = chrome.split('struct PlayScreen<Content: View, Bottom: View>: View {', 1)[1]
        self.assertIn('switch L20Header.screen(kitFrame: kitFrame, systemBar: systemBar, clear: clear) {', screen)
        self.assertIn('PlayNav(title: nil)', read('L20Play/Reveal.swift'))

    def test_l20_push_chain_shares_the_play_log(self):
        chrome = read('L20Play/Chrome.swift')
        self.assertIn('final class L20PlayLog: ObservableObject {', chrome)
        session = chrome.split('final class L20Session: ObservableObject {', 1)[1]
        for name in ('playRun', 'playHistory', 'playLast', 'doneNodes'):
            self.assertNotIn(f'@Published var {name}', session.split('init(pageID:', 1)[0])
            self.assertIn(f'var {name}: ', session)
        self.assertIn('logWatch = records.objectWillChange.sink', session)

    def test_l16_first_page_has_the_swipe_gate(self):
        chrome = read('L16Growth/L16Chrome.swift')
        self.assertIn('L16RootPage(covers: covers, bus: bus) { page(root) }', chrome)
        root = chrome.split('private struct L16RootPage<Page: View>: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('.cheinSystemSwipeBack(L16SwipeGate.holds(locked: locked, coverDepth: covers.depth, dialog: bus.dialog != nil) ? false : nil)', root)
        self.assertIn('.onPreferenceChange(L16SwipeLocked.self)', root)

    def test_l03_pushed_first_page_keeps_the_system_back(self):
        chrome = read('L03RoamLive/L03Chrome.swift')
        toolbar = chrome.split('struct L03BackToolbar: ViewModifier {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('@Environment(\\.cheinPushedPage) private var pushed', toolbar)
        self.assertIn('L03Back.hidesSystemBack(isRoot: isRoot, pushed: pushed, enabled: enabled)', toolbar)
        self.assertNotIn('.l03HideSystemBack(isRoot || !enabled)', toolbar)
        missing = chrome.split('private func missing(_ root: Bool, isRoute: Bool) -> some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('L03Back.drawsOwnBack(isRoot: root, pushed: pushedPage', missing)

    def test_l03_full_screen_pages_swipe_back_when_pushed(self):
        for rel in ('RoamMapView.swift', 'RoamNearbyView.swift', 'RoamWalkLiveView.swift'):
            src = read('L03RoamLive/' + rel)
            self.assertIn('.cheinSystemSwipeBack(L03Back.swipe(isRoot: isRoot, pushed: pushed))', src, rel)
            self.assertIn('@Environment(\\.cheinPushedPage) private var pushed', src, rel)
            self.assertNotIn('.cheinSystemSwipeBack(isRoot ? nil : true)', src, rel)
        session = read('L03RoamLive/RoamSessionView.swift')
        self.assertIn('.cheinSystemSwipeBack(L03Back.swipe(isRoot: isRoot, pushed: pushed, asks: L03Back.sessionAsks(shown)))', session)

    def test_l05_layers_hold_the_swipe(self):
        self.assertIn('.cheinSystemSwipeBack(openStamp != nil ? false : nil)', read('L05Journey/AlbumStamps.swift'))
        self.assertIn('.cheinSystemSwipeBack(state == "chosen" && huntOpen ? false : nil)', read('L05Journey/JourneyXmas.swift'))


if __name__ == '__main__':
    unittest.main()
