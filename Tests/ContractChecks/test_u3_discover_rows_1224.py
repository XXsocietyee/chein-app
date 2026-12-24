"""UI-3 (12-24, batch 28): discover rows (handoff/review-1222/native-briefs-1224/discover-rows.md).
Source guards: there is no Swift compiler here; the paging rule itself has Swift tests (L02SavedPagingTests)."""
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


def block(source, start, end='\n    }\n'):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


def my_likes():
    page = strip_comments(read(L02 / 'SavedNotify.swift'))
    return block(page, 'struct L02MyLikes: View {', '\nstruct ')


class SavedPageWithNoVisibleRow(unittest.TestCase):
    """Part 1: an answer that adds no visible row while the server has more reads on, at most five times."""

    def test_the_rule_is_one_static_function(self):
        paging = strip_comments(read(L02 / 'L02SavedPaging.swift'))
        self.assertIn('static let ownReads = 5', paging)
        self.assertIn('static func follow(_ answer: Answer, visible: Int, ended: Bool, readsInARow: Int) -> Follow {', paging)
        self.assertIn('guard reading == nil, !ended, !failed, !waitsForTap else { return nil }', paging)
        tests = read(ROOT / 'CheinUI/Tests/L02DiscoverTests/L02SavedPagingTests.swift')
        for name in ('aPageWithAVisibleRowWaits', 'oneEmptyPageReadsOn', 'fiveEmptyPagesOfferLoadMore',
                     'theEndOfTheListWaits', 'aStaleTicketChangesNothing'):
            self.assertIn(f'@Test func {name}()', tests, name)

    def test_the_page_reads_on_after_a_page_with_no_visible_row(self):
        likes = my_likes()
        load = block(likes, 'private func loadMore(_ kind: String) {')
        self.assertIn('current.note(answer, visible: visibleCount(fresh, kind: kind))', load)
        self.assertIn('if next == .readOn { loadMore(kind) }', load)
        # The count is kept before the paging is stored, so the next read sees it.
        self.assertLess(load.index('current.note(answer'), load.index('store(current, kind)'))

    def test_visible_means_after_every_filter(self):
        likes = my_likes()
        self.assertIn('@ObservedObject private var blocked = CheinBlocked.shared', likes)
        self.assertIn('(livePosts ?? L02Favs.posts).filter { showsPost($0.id) }', likes)
        self.assertIn('!session.hiddenFavs.contains(Self.favKey("post", id)) && !blocked.contains(liveAuthors[id])', likes)
        self.assertIn('return fresh.filter { !session.hiddenFavs.contains(Self.favKey("topic", $0)) }.count', likes)

    def test_load_more_after_five_and_the_count_starts_again(self):
        likes = my_likes()
        self.assertIn('} else if let paging = currentPaging, paging.waitsForTap {\n                loadMoreRow', likes)
        row = block(likes, 'private var loadMoreRow: some View {')
        self.assertIn('Button { tapMore() } label: {', row)
        self.assertIn('Text(L02MCCopy.loadMore.text(lang))', row)
        self.assertIn('.buttonStyle(L02PressStyle())', row)
        tab = block(likes, '.onChange(of: tab) { _, _ in', '\n        }\n')
        self.assertIn('postPaging?.tapMore()', tab)
        self.assertIn('topicPaging?.tapMore()', tab)


if __name__ == '__main__':
    unittest.main()
