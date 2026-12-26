"""UI-3 (12-26): tenth group, area discover (handoff/review-1222/u3-allin-1226/brief.md).
Source guards only: there is no Swift compiler here. The scan link logic has Swift tests in
CheinUI/Tests/L02DiscoverTests/AllIn1226Tests.swift (section "u3-allin10 discover")."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'
CORE = ROOT / 'Core'
APP = ROOT / 'App'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def between(source, start, end):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


class ScannedPlayerLinks(unittest.TestCase):
    """chein://ticket/<id> and chein://roam/go: the scan router leaves them out, the tap opens a page."""

    def setUp(self):
        self.scan = strip_comments(read(L02 / 'Scan.swift'))

    def test_router_still_leaves_them_out(self):
        # The reason for the page-side repair: ScanRouter.intent has no destination for these two links.
        router = strip_comments(read(CORE / 'ScanPayload.swift'))
        intent = between(router, 'static func intent(_ destination: AppLinkDestination)', 'private static func homeQuery')
        self.assertNotIn('.ticket', intent)
        self.assertNotIn('.roamGo', intent)

    def test_tap_opens_ticket_detail_and_roam(self):
        intake = strip_comments(read(APP / 'NativeSessionLinkIntake.swift'))
        self.assertIn('case .roamGo: return CheinOpenRequest(page: "roam")', intake)
        self.assertIn('case .ticket(let id): return CheinOpenRequest(page: "ticket-detail", params: ["id": String(id)])', intake)

    def test_invalid_scan_tries_the_player_link_before_saying_invalid(self):
        resolve = between(self.scan, 'private func resolveLive(_ raw: String)', 'private func openLiveScanned')
        invalid = resolve.split('case .invalid:', 1)[1]
        link_at = invalid.index('L02SCPlayerLink(raw)')
        self.assertLess(link_at, invalid.index('mode = "invalid"'))
        self.assertIn('session.open(CheinLink.to(link.page), params: link.params)', invalid[link_at:])
        self.assertLess(invalid.index('return'), invalid.index('mode = "invalid"'))

    def test_player_link_grammar(self):
        link = between(self.scan, 'struct L02SCPlayerLink', 'enum L02SCPhotoCode')
        for need in ('scheme == "chein" || scheme == "chengyin"', 'parts.query == nil', 'parts.fragment == nil',
                     'parts.user == nil', 'parts.port == nil', 'utf8.count <= 512',
                     'host == "roam" && path == "/go"', 'page = "roam"', 'host == "ticket"',
                     'number > 0, String(number) == id', 'page = "ticket-detail"', 'params = ["id": id]'):
            self.assertIn(need, link)


class MerchantIntroUnitedStates(unittest.TestCase):
    """QA-544: no way into the WeChat mini-program in the US, so the released intro offers none there."""

    def setUp(self):
        self.page = strip_comments(read(L02 / 'G1CMerchantIntro.swift'))

    def test_us_release_is_closed_before_anything_else(self):
        current = between(self.page, 'private var current: String {', 'var body: some View')
        closed_at = current.index('if release && CheinRoutePrice.market() == "US" { return "closed" }')
        self.assertLess(closed_at, current.index('if release { return "normal" }'))

    def test_closed_state_has_title_and_back_and_no_dock(self):
        content = between(self.page, 'private var content: some View', 'private var intro: some View')
        closed = between(content, 'case "closed":', 'case "applied"')
        self.assertIn('G1CUnavailable(', closed)
        self.assertIn('L02Copy.back.text(lang)', closed)
        self.assertIn('leave()', closed)
        self.assertNotIn('weixin', closed)
        dock = between(self.page, 'private var dock: some View', 'private func openMiniProgram')
        self.assertIn('case "loading", "error", "applied", "has-clubs", "closed":\n            EmptyView()', dock)


if __name__ == '__main__':
    unittest.main()
