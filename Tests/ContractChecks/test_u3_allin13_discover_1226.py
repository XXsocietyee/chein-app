"""UI-3 (12-26): thirteenth group, area discover (handoff/review-1222/u3-allin-1226/brief.md).
Source guards only: there is no Swift compiler here. The logic has Swift tests in
CheinUI/Tests/L02DiscoverTests/AllIn1226Tests.swift (section "u3-allin13 discover")."""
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


class ScannedAppLinkTicketAndRoam(unittest.TestCase):
    """A tapped https://<domain>/app/ticket/<id> or /app/roam/go opens ticket-detail or roam
    (AppUniversalLinkRouter -> CheinDeepLink -> NativeSessionLinkPage). The scan router drops both
    (ScanRouter.intent returns nil for them), so the scan page must take them itself."""

    def test_router_still_leaves_ticket_and_roam_out(self):
        core = strip_comments(read(CORE / 'ScanPayload.swift'))
        intent = between(core, 'static func intent(_ destination: AppLinkDestination)', '\n    }\n')
        self.assertNotIn('.ticket', intent)
        self.assertNotIn('.roamGo', intent)

    def test_tap_opens_ticket_and_roam(self):
        router = read(CORE / 'AppUniversalLinkRouter.swift')
        self.assertIn('CheinDeepLink(url: url)', router)
        intake = read(APP / 'NativeSessionLinkIntake.swift')
        self.assertIn('case .ticket(let id): return CheinOpenRequest(page: "ticket-detail"', intake)
        self.assertIn('case .roamGo: return CheinOpenRequest(page: "roam")', intake)

    def test_scan_page_takes_the_https_form_on_the_verified_domain(self):
        scan = strip_comments(read(L02 / 'Scan.swift'))
        link = between(scan, 'struct L02SCPlayerLink', '\nenum L02SCPhotoCode')
        self.assertIn('appLinkDomain: String? = L02SCPlayerLink.bundleAppLinkDomain', link)
        self.assertIn('if scheme == "https"', link)
        self.assertIn('rawHost == domain', link)
        self.assertIn('path.hasPrefix("/app/")', link)
        self.assertIn('"QuestifyAppLinkDomain"', link)
        # The same key the app reads for its verified origins.
        self.assertIn('"QuestifyAppLinkDomain"', read(APP / 'AppSession+AppLinks.swift'))
        # Still no query, fragment, user or port, and only chein/chengyin besides https.
        self.assertIn('parts.query == nil, parts.fragment == nil', link)
        self.assertIn('else if !(scheme == "chein" || scheme == "chengyin")', link)

    def test_unrecognized_scan_tries_the_player_link_before_invalid(self):
        scan = strip_comments(read(L02 / 'Scan.swift'))
        resolve = between(scan, 'private func resolveLive(_ raw: String)', 'private func openLiveScanned')
        invalid = resolve.split('case .invalid:', 1)[1]
        self.assertLess(invalid.index('L02SCPlayerLink(raw)'), invalid.index('mode = "invalid"'))


class EnglishCounts(unittest.TestCase):
    """Live discover pages: "1 result", never "1 results" (search-map, topic-list, my-likes)."""

    def test_helper(self):
        session = strip_comments(read(L02 / 'Session.swift'))
        self.assertIn('static func en(_ value: Int, _ one: String, _ many: String? = nil) -> String', session)
        self.assertIn('value == 1 ? one : (many ?? one + "s")', session)

    def test_live_lines_use_singular(self):
        live_map = strip_comments(read(L02 / 'L02SearchMapLive.swift'))
        for old in ('"View all \\(places.count) results"', '"All \\(places.count) results"',
                    '"This area has \\(count) results"'):
            self.assertNotIn(old, live_map)
        self.assertEqual(live_map.count('L02Format.en(places.count, "result")'), 2)
        self.assertIn('L02Format.en(count, "result")', live_map)
        saved = strip_comments(read(L02 / 'SavedNotify.swift'))
        self.assertNotIn('likes, \\(post.comments) comments', saved)
        self.assertIn('L02Format.en(post.comments, "comment")', saved)
        topics = strip_comments(read(L02 / 'TopicActivity.swift'))
        self.assertIn('rows.count == 1 ? "1 theme"', topics)


if __name__ == '__main__':
    unittest.main()
