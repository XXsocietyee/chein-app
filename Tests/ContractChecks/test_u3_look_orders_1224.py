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
        # Review 12-24: titles that name the page stay. ticket-wallet zzz-r2-1219f.js:354; order-list and
        # order-detail ticketing-b/orders.js:91; coupon-wallet and published-coupons zz-published-coupons.js:90.
        self.assertIn('static let walletError = CheinCopy(zh: "票夹没有打开", en: "Couldn’t open ticket wallet")', kit)
        self.assertIn('static let ordersError = CheinCopy(zh: "订单加载失败", en: "Couldn’t load orders")', kit)
        self.assertIn('static let orderError = CheinCopy(zh: "订单加载失败", en: "Couldn’t load this order")', kit)
        self.assertIn('static let couponsError = CheinCopy(zh: "优惠券加载失败", en: "Couldn’t load coupons")', kit)
        self.assertIn('static let walletError = CheinCopy(zh: "门票加载失败", en: "Couldn’t load the ticket")', read('Copy.swift'))
        self.assertIn('static let errorDetail = CheinCopy(zh: "检查网络后重试"', kit)

    def test_refund_error_keeps_the_money_line(self):
        gap = read('StateGapCopy.swift')
        self.assertIn('static let refundErrorDetail = CheinCopy(zh: "款项未变动，请检查网络后重试", '
                      'en: "No money has moved. Check your connection and try again")', gap)
        self.assertEqual(read('RefundView.swift').count('detail: L13Copy.refundErrorDetail, symbol: "wifi.slash"'), 2)

    def test_wallet_menu_refresh_failure_keeps_the_page(self):
        refresh = body(read('Session.swift'), 'func refreshWalletFromMenu() {', 'static func walletRefreshSucceeded')
        self.assertIn('self.toast(L13Copy.refreshFailedRetry, haptic: .error)', refresh)
        self.assertNotIn('walletError', refresh)

    def test_every_failed_page_uses_the_kit_line_symbol_and_button(self):
        found = 0
        for name, source in sources().items():
            for title, rest in ERROR_BLOCK.findall(source):
                found += 1
                where = f'{name}: {title}'
                # refund@error keeps the money line (ui-3, 12-24): 款项未变动，请检查网络后重试.
                line = 'L13Copy.refundErrorDetail' if title == 'L13Copy.refundErrorTitle' else 'L13StateCopy.errorDetail'
                self.assertIn(f'detail: {line}', rest, where)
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


# A literal fade on a button-ish line: `.opacity(x ? 0.4 : 1)` / `.opacity(dimmed ? 0.35 : …)`.
LITERAL_FADE = re.compile(r'\.opacity\(!?(?:busy|retrying|dimmed|enabled|refreshing|submitting|saving)\s*\?\s*(?:0\.\d+|1\s*:\s*0\.\d+)')


class SwitchedOffButtonFadesOnceTests(unittest.TestCase):
    """Point 4: a switched-off button is one fade of the finished button at CheinButton.disabledOpacity."""

    def test_state_view_capsule_is_faded_by_the_kit_style_only(self):
        view = body(read('StateKit.swift'), 'struct L13Unavailable: View {', 'private var mark: some View')
        capsule = body(view, '.buttonStyle(CheinPaperTintedButtonStyle())', '.padding(.top, 14)')
        self.assertIn('.disabled(busy)', capsule)
        self.assertNotIn('.opacity(', capsule)

    def test_pill_and_danger_button_fade_once(self):
        pill = body(read('Components.swift'), 'struct L13PillStyle: ButtonStyle {', 'private var fill: Color')
        self.assertIn('.compositingGroup()\n            .opacity(dimmed ? CheinButton.disabledOpacity', pill)
        danger = body(read('OrderDetailParts.swift'), 'struct L13ODDangerButton: View {', '\n}\n')
        self.assertIn('.compositingGroup()\n        .opacity(enabled ? 1 : CheinButton.disabledOpacity)', danger)

    def test_no_literal_fade_or_second_fade_over_a_kit_style(self):
        kit = ('CheinDockButtonStyle', 'CheinPaperTintedButtonStyle', 'CheinButton(', 'CheinCapsuleButton(')
        for name, source in sources().items():
            lines = source.splitlines()
            for number, line in enumerate(lines, 1):
                # The dimmed QR picture (L13QRCode) is a picture, not a button.
                picture = number < len(lines) and 'L13Copy.qrCode' in lines[number]
                if not picture:
                    self.assertIsNone(LITERAL_FADE.search(line), f'{name}:{number}: {line.strip()}')
                if '.opacity(' in line and 'disabledOpacity' in line:
                    near = '\n'.join(lines[max(0, number - 8):number])
                    for style in kit:
                        self.assertNotIn(style, near, f'{name}:{number}: second fade over {style}')


class RedOnlyForErrorsTests(unittest.TestCase):
    """Point 5: CheinColor.destructive is not drawn on a state (the 不退 refund tier is a rule, not an error)."""

    def test_refund_tiers_have_one_ink(self):
        for name in ('RefundConfirmCard.swift', 'Screen.swift'):
            source = read(name)
            self.assertNotIn('tier == .none ? CheinColor.destructive', source, name)
            self.assertIn('Text(tier.outcome.text(lang))', source, name)


if __name__ == '__main__':
    unittest.main()
