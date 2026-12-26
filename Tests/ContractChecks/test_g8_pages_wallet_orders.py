"""G8 pages wallet-orders parity: source contracts only (no Swift compile, no UI run).

Each assertion pins one fix recorded in docs/parity-g8/pages/wallet-orders.md against the
WeChat mini-program (chengyinhub-xcx) copy it mirrors: 票夹 (signup/index), 优惠券 (coupon-wallet),
我的订单 (scene-member-order-history) and 订单详情 (scene-member-order-detail).
"""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class G8PagesWalletOrdersParity(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        cls.pass_sheet = read('App/TicketPassSheet.swift')
        cls.wallet = read('App/TicketWalletView.swift')
        cls.orders = read('App/ProfileOrdersView.swift')
        cls.sections = read('App/ProfileOrderSourceDetailSections.swift')

    def zh(self, key):
        return self.catalog[key]['localizations']['zh-Hans']['stringUnit']['value']

    def test_strings_are_mp_verbatim(self):
        expected = {
            'ticketPass.loading': '正在加载我的票',
            'ticketWallet.issue.login': '登录后查看票夹',
            'ticketWallet.parity.error.title': '票夹没能打开',
            'ticketWallet.empty': '还没有票',
            'ticketWallet.emptyExplore': '去探索',
            'ticketWallet.partial.route': '路线票加载失败',
            'ticketWallet.partial.activity': '活动票加载失败',
            'accountCollection.coupon.permission': '当前身份不能查看这些优惠券',
            'profile.orderParity.signIn.title': '登录后查看订单',
            'profile.orderParity.error.title': '订单加载失败',
            'profile.orderFilter.empty': '当前筛选暂无订单',
            'g8.wo.order.total': '合计',
            'g8.wo.order.wechatPending': '微信待付',
            'g8.wo.order.pointDeduction': '积分抵扣',
            'g8.wo.order.pointDeduction.count %lld': '积分抵扣（%lld 积分）',
            'g8.wo.order.refund': '退款',
            'orderDetail.partyTicket': '亲子票',
            'orderDetail.ticketExpired': '已过期，票夹不再显示',
        }
        for key, value in expected.items():
            with self.subTest(key=key):
                self.assertEqual(self.zh(key), value)

    def test_ticket_pass_states_use_mp_copy(self):
        s = self.pass_sheet
        self.assertIn('Text("ticketWallet.issue.login")', s)
        self.assertNotIn('登录后查看票券', s)
        self.assertIn('Label("ticketWallet.parity.error.title"', s)
        self.assertNotIn('"cy.kit.server.title"', s)
        self.assertIn('Text("ticketWallet.emptyExplore")', s)
        self.assertIn('@Environment(\\.rootTabSwitch) private var rootTabSwitch', s)
        self.assertIn('.accessibilityIdentifier("ticketPass.explore")', s)
        self.assertIn('"ticketWallet.partial.route" : "ticketWallet.partial.activity"', s)

    def test_ticket_pass_face_matches_wallet_card(self):
        s = self.pass_sheet
        self.assertIn('TicketWalletSubline(ticket: ticket, typeKey: ticket.walletTypeKey)', s)
        self.assertIn('TicketWalletCardTag(ticket: ticket)', s)
        self.assertNotIn('到场出示，无需截图。', s)
        self.assertIn('TicketExpiryAndOrderStatusRules.passExpiryText(validUntil: ticket.usableUntil ?? ticket.endDate)', s)
        self.assertIn('struct TicketWalletSubline: View', self.wallet)
        self.assertNotIn('private struct TicketWalletSubline', self.wallet)
        self.assertIn('label: "ticketPass.loading"', self.wallet)

    def test_coupon_wallet_forbidden_state(self):
        core = read('Core/AccountCollectionContracts.swift')
        self.assertIn('case APIError.httpStatus(403): self = .forbidden', core)
        self.assertIn('case AccountCollectionReadFailure.rejected(403, _): self = .forbidden', core)
        self.assertIn('if couponWallet && issue == .forbidden { return Text("accountCollection.coupon.permission") }',
                      read('App/AccountCollectionComponents.swift'))

    def test_order_history_states_have_title_only(self):
        core = read('Core/ProfileOrderSourcePresentation.swift')
        block = core.split('public static let orders = ProfileReadIssueCopy(', 1)[1].split(')', 1)[0]
        self.assertIn('signInDetailKey: ""', block)
        self.assertIn('failureDetailKey: ""', block)
        self.assertIn('malformedDetailKey: ""', block)
        self.assertIn('if !detail.isEmpty { Text(LocalizedStringKey(detail)) }', read('App/ProfileReadScreen.swift'))
        self.assertNotIn('filterEmptyHint', read('App/ProfileOrderFilterSection.swift'))

    def test_order_detail_sections_follow_mp(self):
        detail = self.orders.split('struct ProfileOrderDetailView', 1)[1].split('struct ProfileOrderTicketScheduleRows', 1)[0]
        # Sections became CYGroupedSectionCard helpers (orderDetailsCard, then orderPaymentCard), same keys and order.
        order = detail.split('CYGroupedSectionCard(LocalizedStringKey("profile.orderParity.section.order"))', 1)[1].split('CYGroupedSectionCard(LocalizedStringKey(order.paymentSectionTitleKey))', 1)[0]
        for gone in ['"profile.orders.name"', '"profile.orders.state"', '"profile.orders.serverHint"',
                     '"profile.orders.amount"', '"profile.orders.organizer"', 'ProfileOrderNumberCopySection']:
            with self.subTest(gone=gone):
                self.assertNotIn(gone, order)
        self.assertIn('order.sourceTicketQuantityText', order)
        self.assertIn('LabeledContent("g8.wo.order.total")', detail)
        self.assertIn('"g8.wo.order.wechatPending"', detail)
        self.assertNotIn('Section("profile.orders.records")', detail)
        support = detail.split('profile.orderP2.supportSection', 1)[1]
        self.assertIn('ProfileOrderNumberCopySection(order: order', support)
        self.assertIn('return name + " × " + String(quantity)', self.orders)
        self.assertIn('c.t("主理人", "Host")', self.orders)

    def test_order_detail_voucher_card_is_one_section(self):
        s = self.sections
        self.assertNotIn('"profile.orderParity.wechatPaid"', s)
        self.assertNotIn('"profile.orderParity.pointsPaid"', s)
        self.assertNotIn('Section("profile.order.party")', s)
        voucher = s.split('Section("profile.orderParity.section.voucher")', 1)[1].split('\n        }\n', 1)[0]
        self.assertIn('Text("orderDetail.partyTicket")', voucher)
        self.assertIn('"topicReveal.until"', voucher)
        self.assertIn('Text("orderDetail.ticketExpired")', voucher)


if __name__ == '__main__':
    unittest.main()
