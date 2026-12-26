"""QA-442: an order shows the word its ticket shows. QA on 28: nobody is offered 举报 on an own post."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class OrderWords(unittest.TestCase):
    def test_every_word_of_the_core_rule_reaches_the_page(self):
        rule = read('Core/ProfileOrderHistoryFilter.swift').split('func historyTagKey', 1)[1].split('\n    }\n}', 1)[0]
        keys = set(re.findall(r'return "([\w.]+)"$', rule, re.M)) | set(re.findall(r'\{ return "([\w.]+)" \}', rule))
        # u3-allin11 QA-584: + orderLifecycle.state.inProgress (a pass started with one tap); each key still needs its case.
        self.assertEqual(len(keys), 5)
        live = read('App/CheinDataL13OrdersLive.swift')
        for key in keys:
            self.assertIn(f'case "{key}":', live)
        self.assertIn('statusTag: statusTag(row.historyTagKey(now: now))', live)

    def test_list_and_detail_show_it(self):
        self.assertNotIn('order.status.text', read('CheinUI/Sources/L13Orders/OrderListView.swift'))
        self.assertIn('session.data != nil ? order.statusText', read('CheinUI/Sources/L13Orders/OrderDetailView.swift'))

    def test_an_order_without_dates_never_shows_a_dash(self):
        live = read('App/CheinDataL13OrdersLive.swift')
        self.assertIn('let when = start.isEmpty ? "" :', live)
        for name in ('OrderListView', 'OrderDetailView', 'RefundView', 'TicketViews'):
            page = read(f'CheinUI/Sources/L13Orders/{name}.swift')
            self.assertNotIn('order.when.text(lang)', page, name)
            self.assertIn('order.timeLine', page, name)

    def test_an_own_post_is_not_reported(self):
        page = read('CheinUI/Sources/L06Messages/PostViews.swift')
        hold = page.split('private func holdMenu', 1)[1].split('private func replyMenu', 1)[0]
        viewer = page.split('private func viewerMore', 1)[1].split('private func closeViewer', 1)[0]
        self.assertIn('item.mine ? nil : L06MenuItem("举报"', hold)
        self.assertIn('post.mine ? nil : L06MenuItem("举报"', viewer)
        # Without a share address an own picture post has no entry left: no empty menu.
        self.assertIn('guard !items.isEmpty else { return }', page.split('func stageMenu(', 1)[1][:200])


if __name__ == '__main__':
    unittest.main()
