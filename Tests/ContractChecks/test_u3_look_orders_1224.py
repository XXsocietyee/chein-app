"""UI-3 look orders (batch 29, 12-24): orders, tickets and coupons like the approved HTML.

Source guards for CheinUI/Sources/L13Orders, one class per brief point: each fails when its fault comes back.
Approved pages: proto/studio-1221 proto/pages/ticketing-b/zzz-r2-1219f.js (the newest layer of these pages).
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L13 = ROOT / 'CheinUI/Sources/L13Orders'


def read(name):
    return (L13 / name).read_text(encoding='utf-8')


def sources():
    return {p.name: p.read_text(encoding='utf-8') for p in sorted(L13.glob('*.swift'))}


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


# A failed read drawn as a page state: the state view with an error title.
ERROR_BLOCK = re.compile(r'L13(?:StatusBlock|BusyStatus)\(title: (L13\w+\.\w*[Ee]rror\w*),([^\n]*)')


class FailedPagesSayWhatFailedTests(unittest.TestCase):
    """Point 1: each failed page uses its approved page's title, 检查网络后重试, wifi.slash and one 重试."""

    def test_titles_are_the_approved_pages_own(self):
        kit = read('StateKit.swift')
        # zzz-r2-1219f.js:354 ticket-wallet; order-list :104, order-detail :172, coupon-wallet :500 keep 加载失败.
        self.assertIn('static let walletError = CheinCopy(zh: "票夹没有打开", en: "Couldn’t open tickets")', kit)
        for name in ('ordersError', 'orderError', 'couponsError'):
            self.assertIn(f'static let {name} = CheinCopy(zh: "加载失败"', kit, name)
        self.assertIn('static let errorDetail = CheinCopy(zh: "检查网络后重试"', kit)

    def test_every_failed_page_uses_the_kit_line_symbol_and_button(self):
        found = 0
        for name, source in sources().items():
            for title, rest in ERROR_BLOCK.findall(source):
                found += 1
                where = f'{name}: {title}'
                self.assertIn('detail: L13StateCopy.errorDetail', rest, where)
                self.assertIn('symbol: "wifi.slash"', rest, where)
                self.assertIn('actionTitle: L13StateCopy.tryAgain', rest, where)
        self.assertGreaterEqual(found, 8)


class CouponCodeRetryUsesStateViewTests(unittest.TestCase):
    """Point 2: coupon-detail's failed code is the module's state view, not its own block with an orange triangle."""

    def test_retry_prompt_is_the_state_view(self):
        prompt = body(read('CouponViews.swift'), 'private var retryPrompt: some View {', '\n    }\n')
        self.assertIn('L13Unavailable(', prompt)
        self.assertIn('L13StateCopy.couponCodeError', prompt)
        self.assertIn('L13StateCopy.errorDetail', prompt)
        self.assertIn('"wifi.slash"', prompt)
        self.assertIn('compact: true', prompt)
        for fault in ('exclamationmark.triangle', 'CheinColor.warning', 'VStack(', 'Button(', '.opacity('):
            self.assertNotIn(fault, prompt, fault)


class MissingCoverIsTheDarkCardTests(unittest.TestCase):
    """Point 3: a missing, loading or failed cover is CheinPaper.card with the symbol in CheinPaper.ink2."""

    def test_live_cover_placeholder(self):
        cover = body(read('Pictures.swift'), 'struct L13CoverPicture: View {', '\n}\n')
        self.assertIn('fill: CheinPaper.card, ink: CheinPaper.ink2', cover)
        thumb = body(read('Pictures.swift'), 'struct L13Thumb: View {', '\n}\n')
        self.assertIn('.background(CheinPaper.card)', thumb)

    def test_ticket_card_cover(self):
        cover = body(read('TicketViews.swift'), 'private var cover: some View {', 'private var specular: some View')
        self.assertNotIn('CheinPaper.raised', cover)
        self.assertNotIn('CheinPaper.ink3', cover)
        self.assertEqual(cover.count('CheinPaper.card'), 2)
        self.assertIn('.foregroundStyle(CheinPaper.ink2)', cover)

    def test_no_other_cover_placeholder_colour(self):
        for name, source in sources().items():
            for call in re.findall(r'CheinRemotePicture\([^\n]*', source):
                self.assertIn('fill: CheinPaper.card, ink: CheinPaper.ink2', call, name)


if __name__ == '__main__':
    unittest.main()
