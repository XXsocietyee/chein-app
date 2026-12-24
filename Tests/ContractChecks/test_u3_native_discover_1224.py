"""UI-3 (12-24, batch 28): native behaviour of discover, search and saved (audit A,
handoff/review-1222/native-behaviour-ui3a-1224.md). Source guards: there is no Swift compiler here."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def block(source, start, end='\nstruct '):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


class FilterChoicesArePushed(unittest.TestCase):
    """5: 选择日期 and 全部品类 are pages in the 筛选 sheet's own stack, not a sheet on the sheet."""

    def test_filter_sheet_pushes_its_choices(self):
        sheet = block(strip_comments(read(L02 / 'Search.swift')), 'struct L02FilterSheet: View {')
        self.assertIn('CheinSheetRoot {', sheet)
        self.assertIn('.navigationDestination(item: $page)', sheet)
        self.assertNotIn('L02SRSheet(', sheet)
        self.assertNotIn('L02Cover(', sheet)
        self.assertNotIn('.overlay {', sheet)
        # Only 确定 in the bar writes the date; back leaves the field. A category pick pops back.
        date = block(sheet, 'private func datePage(', '\n    }\n')
        self.assertNotIn('onDisappear', date)
        confirm = date.split('ToolbarItem(placement: .confirmationAction)', 1)[1]
        self.assertIn('commitDate(key)', confirm)
        self.assertIn('page = nil', confirm)
        self.assertEqual(sheet.count('commitDate(key)'), 1)


class GuardOnlyWhenChanged(unittest.TestCase):
    """4: a swipe down asks before it loses a changed filter or a typed code, and only then."""

    def test_filter_sheet_passes_its_draft(self):
        sheet = block(strip_comments(read(L02 / 'Search.swift')), 'struct L02FilterSheet: View {')
        self.assertIn('CheinSheetHost(kind: .tall, isDirty: changed, onClose: onClose)', sheet)
        self.assertIn('get: { draft != session.filter }', sheet)

    def test_code_sheet_passes_the_typed_code(self):
        scan = strip_comments(read(L02 / 'Scan.swift'))
        self.assertIn('L02SCSheet(isDirty: codeTyped, onClose: { askCode = false })', scan)
        self.assertIn("get: { !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }", scan)
        host = block(scan, 'fileprivate struct L02SCSheet<Content: View>: View {')
        self.assertIn('CheinSheetHost(isDirty: isDirty, onClose: onClose)', host)


class MapShowsOneSheet(unittest.TestCase):
    """6: one sheet over the map; a pin or an address replaces the list; the map stays usable behind a place."""

    def test_one_route_one_sheet(self):
        page = block(strip_comments(read(L02 / 'L02SearchMapLive.swift')), 'struct L02SearchMapLive: View {')
        self.assertEqual(page.count('.sheet(item:'), 1)
        self.assertIn('@State private var route: L02SMSheet?', page)
        for gone in ('showList', 'showFilter', 'pinLayer', 'filterLayer', 'addressLayer', 'L02MCSheet('):
            self.assertNotIn(gone, page)
        # Nested hosts stack; the route sheet builds bodies only.
        self.assertIn('L02FilterSheet(map: true, hosted: false,', page)
        self.assertIn('hosted: false,', page.split('L02MCAddressSheet(', 1)[1])
        self.assertIn('route = .pin(place.id)', page)
        self.assertIn('onAddress = { route = .address(place) }', page)
        # A place card waits until the route sheet has gone, then opens from onDismiss.
        self.assertIn('.sheet(item: shownSheet, onDismiss: openWaitingCard)', page)
        opening = page.split('case .placeCard(let params):', 1)[1].split('\n        }\n', 1)[0]
        self.assertIn('waitingCard = card', opening)
        self.assertIn('route = nil', opening)
        pin = page.split('case .pin(let id):', 1)[1].split('case .filter:', 1)[0]
        self.assertIn('.presentationBackgroundInteraction(.enabled(upThrough: .medium))', pin)


class NothingCutAtLargestText(unittest.TestCase):
    """15: names and labels wrap at accessibility sizes instead of ending in "…"."""

    AX = 'typeSize.isAccessibilitySize ? nil : '

    def assert_wraps(self, path, struct, texts, within=None):
        body = block(strip_comments(read(L02 / path)), struct)
        self.assertIn('@Environment(\\.dynamicTypeSize) private var typeSize', body)
        if within:
            body = block(body, within, '\n    }\n')
        for text in texts:
            chain = body.split(text, 1)[1][:260]
            limit = re.search(r'\.lineLimit\(([^)]*)\)', chain)
            self.assertIsNotNone(limit, text)
            self.assertTrue(limit.group(1).startswith(self.AX), f'{path}: {text} → {limit.group(1)}')

    def test_topic_list(self):
        self.assert_wraps('TopicActivity.swift', 'struct L02TopicList: View {',
                          ['Text(topic.title.text(lang))', 'Text(topic.sub.text(lang))'])

    def test_search_results(self):
        self.assert_wraps('Search.swift', 'struct L02SearchResults: View {',
                          ['Text(item.title.l02(lang))', 'Text(item.detail.l02(lang))'], within='private func rowBody(')

    def test_city_picker(self):
        self.assert_wraps('MapCity.swift', 'struct L02CityPicker: View {',
                          ['Text(L02City.shanghai.name.l02(lang))', 'Text(city.short(lang))', 'Text(city.name.l02(lang))'])
        picker = block(strip_comments(read(L02 / 'MapCity.swift')), 'struct L02CityPicker: View {')
        self.assertIn('count: typeSize.isAccessibilitySize ? 1 : 3)', picker)

    def test_merchant_intro(self):
        self.assert_wraps('G1CMerchantIntro.swift', 'private struct G1CMIList: View {',
                          ['Text(row.title)', 'Text(subtitle)'])

    def test_scan_entry(self):
        self.assert_wraps('Scan.swift', 'struct L02ScanEntry: View {', ['Text(title.l02(lang))'])


class PullToRefresh(unittest.TestCase):
    """21: pulling down re-reads search and search-results, keeps what is shown, and says only 刷新失败，请重试."""

    def setUp(self):
        self.src = strip_comments(read(L02 / 'Search.swift'))

    def test_search_entry(self):
        page = block(self.src, 'struct L02Search: View {')
        self.assertIn('.refreshable { await pullRefresh() }', page)
        pull = block(page, 'private func pullRefresh() async {', '\n    }\n')
        self.assertIn('await data.l02SearchEntry()', pull)
        self.assertIn('session.say(L02SearchPull.failed, lang)', pull)
        self.assertNotIn('liveCatState = "loading"', pull)

    def test_search_results(self):
        page = block(self.src, 'struct L02SearchResults: View {')
        self.assertIn('.refreshable { await pullSearch() }', page)
        pull = block(page, 'private func pullSearch() async {', '\n    }\n')
        self.assertIn('await data.l02Search(request)', pull)
        self.assertIn('session.say(L02SearchPull.failed, lang)', pull)
        self.assertNotIn('phase = "loading"', pull)
        self.assertNotIn('Task {', pull)
        self.assertIn('static let failed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again")', self.src)


class SavedShareIsTheFeedShare(unittest.TestCase):
    """7: 分享 in 我的收藏 opens the feed's one share sheet; nothing to share, no button. The rule itself is tested
    in CheinUI/Tests/L02DiscoverTests/L02SavedShareTests.swift."""

    def test_live_share_is_one_sheet(self):
        likes = block(strip_comments(read(L02 / 'SavedNotify.swift')), 'struct L02MyLikes: View {')
        self.assertIn('.cheinShareSheet(item: $sharing)', likes)
        self.assertIn('CheinShareSheet(name: item.name, text: item.text, link: item.link', likes)
        # The prototype panel (a sheet whose tile opens the system sheet on top) is left for samples only.
        self.assertEqual(likes.count('share = true'), 1)
        start = block(likes, 'private func startShare(', '\n    }\n')
        self.assertIn('if isLive {\n            sharing = item\n        } else {\n            share = true', start)
        self.assertGreaterEqual(likes.count('if canShare('), 4)
        self.assertIn('private func canShare(_ item: L02SavedShare?) -> Bool { !isLive || item != nil }', likes)


class SavedCardIsOneButton(unittest.TestCase):
    """16: VoiceOver reads a saved card as one button, with 分享 and 取消收藏 as its actions."""

    def setUp(self):
        likes = block(strip_comments(read(L02 / 'SavedNotify.swift')), 'struct L02MyLikes: View {')
        self.post = block(likes, 'private func postCard(', '\n    }\n')
        self.fav = block(likes, 'private func favCard(', '\n    }\n')

    def test_cards(self):
        for name, card, opens in (('post', self.post, 'openPost(post)'), ('theme', self.fav, 'openFav(item)')):
            tail = card.split('.accessibilityElement(children: .ignore)', 1)
            self.assertEqual(len(tail), 2, name)
            self.assertIn('.accessibilityAddTraits(.isButton)', tail[1], name)
            self.assertIn('.accessibilityAction { %s }' % opens, tail[1], name)
            actions = tail[1].split('.accessibilityActions {', 1)[1]
            self.assertIn('if canShare(', actions, name)
            self.assertIn('Button(L02SNCopy.unsave.text(lang))', actions, name)
            self.assertNotIn('.accessibilityElement(children: .contain)', card, name)


class NoFixedHeightAroundText(unittest.TestCase):
    """13: at accessibility sizes the club result card and the saved-theme card grow with their text; only the
    picture layer is clipped."""

    def check(self, card, height):
        self.assertIn('minHeight: %s' % height, card)
        self.assertIn('maxHeight: typeSize.isAccessibilitySize ? nil : %s' % height, card)
        self.assertNotIn('maxHeight: %s)' % height, card)
        self.assertIn('.background {', card)
        self.assertIn('L02LivePicture(', card.split('.background {', 1)[1])

    def test_club_card(self):
        page = block(strip_comments(read(L02 / 'Search.swift')), 'struct L02SearchResults: View {')
        self.check(block(page, 'private func clubCard(', '\n    }\n'), 'CheinSpace.rowHeight * 2.75')

    def test_saved_theme_card(self):
        likes = block(strip_comments(read(L02 / 'SavedNotify.swift')), 'struct L02MyLikes: View {')
        self.assertIn('@Environment(\\.dynamicTypeSize) private var typeSize', likes)
        self.check(block(likes, 'private func favCard(', '\n    }\n'), 'favHeight')


if __name__ == '__main__':
    unittest.main()
