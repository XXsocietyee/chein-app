"""UI-3 (12-23): 老城记忆 (impact-memory) without sample data.
Source guards (no Swift compiler here); behaviour tests are in CheinUI/Tests/L01FrameTests/ImpactMemoryLiveTests.swift."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = 'CheinUI/Sources/L01Frame/L01ImpactMemoryLive.swift'
ROUTE = 'CheinUI/Sources/CheinRoute/CheinRoute.swift'
CATALOG = 'CheinUI/Sources/L01Frame/Catalog.swift'
IMPACT = 'CheinUI/Sources/L01Frame/ImpactSafety.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(source):
    """The source without `//` comments (doc comments may name what the page leaves out)."""
    return '\n'.join(line.split('//', 1)[0] for line in source.splitlines())


class ImpactMemoryLiveTests(unittest.TestCase):
    def test_live_page_uses_no_fixtures(self):
        body = code(read(LIVE))
        self.assertNotIn('L01Fixtures', body)
        self.assertNotIn('ImpactMemoryPage(', body)

    def test_live_page_has_no_made_up_counts(self):
        body = code(read(LIVE))
        self.assertIsNone(re.search(r'\d{1,3},\d{3}', body))
        for sample in ('3,482', '1,206', '3482', '1206'):
            self.assertNotIn(sample, body)

    def test_live_page_leaves_out_the_service_parts(self):
        body = code(read(LIVE))
        for part in ('G1BStats', 'G1BMemoryHowSheet', 'L01ImpactSegmented', 'L01ImpactMapArt', 'creditAnonymous',
                     'withdrawn', 'L01ClubsSkeleton', 'L01ClubsStateBox', 'info.circle', 'topic-detail'):
            self.assertNotIn(part, body, part)

    def test_live_page_goes_to_discover(self):
        body = read(LIVE)
        self.assertIn('CheinCopy(zh: "去发现", en: "Explore")', body)
        self.assertIn('static let destination = "topic-list"', body)
        self.assertIn('CheinCopy(zh: "还没有贡献年份", en: "No years found yet")', body)
        self.assertIn('CheinCopy(zh: "老城记忆", en: "Old City Memory")', body)
        # The wording is the app's existing one for going to Discover.
        self.assertIn('static let explore = CheinCopy(zh: "去发现", en: "Explore")',
                      read('CheinUI/Sources/L13Orders/StateKit.swift'))

    def test_impact_memory_is_native_when_live(self):
        source = read(ROUTE)
        native = source.split('public static let nativeWhenLive: Set<String> = [', 1)[1].split(']', 1)[0]
        self.assertIn('"impact-memory"', native)
        self.assertIn('"topic-list"', native)

    def test_catalog_picks_the_sample_page_only_where_samples_are_allowed(self):
        source = code(read(CATALOG))
        self.assertIn('L01ImpactMemoryLivePage.usesSamplePage(samplesAllowed: CheinData.samplesAllowed)', source)
        self.assertIn('else { L01ImpactMemoryLivePage() }', source)
        self.assertNotIn('case "impact-memory": ImpactMemoryPage(state: state)', source)

    def test_impact_month_row_only_where_samples_are_allowed(self):
        source = read(IMPACT)
        empty = source.split('private var emptyBody: some View {', 1)[1].split('// MARK: filled', 1)[0]
        guard = empty.index('if Self.showsMemoryRow(samplesAllowed: CheinData.samplesAllowed) {')
        self.assertLess(guard, empty.index('"老城记忆地图"'))
        self.assertIn('static func showsMemoryRow(samplesAllowed: Bool) -> Bool {\n        samplesAllowed\n    }', source)


if __name__ == '__main__':
    unittest.main()
