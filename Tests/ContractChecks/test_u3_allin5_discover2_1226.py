"""UI-3 (12-26): fifth group, area discover2 (handoff/review-1222/u3-allin-1226/brief.md).
Source guards only: there is no Swift compiler here. The logic has Swift tests in
CheinUI/Tests/L02DiscoverTests/AllIn1226Tests.swift (section "u3-allin5 discover2")."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'
APP = ROOT / 'App'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def between(source, start, end):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


class NoticeDelete(unittest.TestCase):
    """LATE L02-1: a pull before the undo time ends must not bring the row back nor stop the hide."""

    def setUp(self):
        self.page = strip_comments(read(L02 / 'SavedNotify.swift'))
        self.delete = between(self.page, 'private func delete(_ id: String) {', 'private func loadLive(first: Bool) async {')

    def test_hide_waits_on_the_pending_set_not_on_absence(self):
        self.assertIn('session.pendingNoticeHides.insert(id)', self.delete)
        self.assertIn('guard session.pendingNoticeHides.contains(id) else { return }', self.delete)
        self.assertNotIn('guard !session.notices.contains(where: { $0.id == id }) else { return }', self.delete)
        self.assertEqual(self.delete.count('data.noticeHide('), 1)

    def test_undo_and_refusal_restore_once(self):
        self.assertNotIn('session.notices.insert(', self.delete)
        self.assertEqual(self.delete.count('session.restoreNotice(item, at: index)'), 2)

    def test_reload_filters_pending_rows(self):
        tail = self.page.split('private func delete(_ id: String) {', 1)[1]
        load = between(tail, 'private func loadLive(first: Bool) async {', 'private func retry()')
        self.assertIn('session.notices = session.liveNotices(fresh)', load)

    def test_restore_never_inserts_twice(self):
        session = strip_comments(read(L02 / 'Session.swift'))
        restore = between(session, 'func restoreNotice(_ item: L02Notice, at index: Int) {', 'func removeNotice')
        self.assertIn('guard !notices.contains(where: { $0.id == item.id }) else { return }', restore)



class TopicListNextPage(unittest.TestCase):
    """LATE L02-2: a failed next page keeps a retry footer and no final count."""

    def setUp(self):
        self.page = strip_comments(read(L02 / 'TopicActivity.swift'))

    def test_failed_next_page_keeps_retry(self):
        failed = between(self.page, 'case .failed(let message):', 'case .loading:')
        self.assertIn('liveMoreFailed = (liveMore || liveMoreFailed) && !(liveTopics ?? []).isEmpty', failed)
        footer = between(self.page, 'if liveMoreFailed {', '} else {')
        self.assertIn('await loadLive(reset: false)', footer)

    def test_subtitle_has_no_count_after_a_failed_next_page(self):
        subtitle = between(self.page, 'private var subtitle: String {', 'let city = session.city')
        self.assertIn('!liveMore, !liveMoreFailed', subtitle)


if __name__ == '__main__':
    unittest.main()
