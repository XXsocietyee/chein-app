"""Source contracts only: not compiled Swift or UI execution."""
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


class W204P2OrdersParticipationChecks(unittest.TestCase):
    def setUp(self):
        self.env = read('App/RootTabSwitchEnvironment.swift')
        self.orders = read('App/ProfileOrdersView.swift')
        self.journey = read('App/PlayerJourneyViews.swift')

    def test_root_tab_switch_default_is_inert(self):
        self.assertIn('static let defaultValue = RootTabSwitch.unavailable', self.env)
        self.assertIn('private init() { isAvailable = false; select = { _ in } }', self.env)

    def test_discover_cta_prefers_closure_then_root_switch_to_home(self):
        self.assertIn('@Environment(\\.rootTabSwitch) private var rootTabSwitch', self.orders)
        # The preference moved into one helper used by the single empty-state capsule: the injected route first,
        # then the root Home tab, else no action (so the capsule is not drawn as a dead button).
        helper = self.orders.split('private var discoverAction: (() -> Void)? {', 1)[1].split('\n    }\n', 1)[0]
        closure = helper.index('if let discoverRoutes { return { discoverRoutes() } }')
        switch = helper.index('guard rootTabSwitch.isAvailable else { return nil }')
        self.assertLess(closure, switch)
        self.assertLess(switch, helper.index('let tabs = rootTabSwitch\n        return { tabs(.home) }'))
        self.assertEqual(self.orders.count('discoverAction'), 2)
        self.assertEqual(self.orders.count('"profile.orders.discover"'), 1)
        self.assertIn('actionIdentifier: "profile.orders.discover", action: discoverAction)', self.orders)

    def test_order_detail_support_is_read_only_navigation(self):
        detail = self.orders.split('struct ProfileOrderDetailView', 1)[1].split('struct ProfileOrderTicketScheduleRows', 1)[0]
        self.assertIn('NavigationLink { ParticipationSupportView() }', detail)
        self.assertIn('"profile.orderP2.supportSection.free" : "profile.orderP2.supportSection"', detail)
        self.assertIn('.accessibilityIdentifier("profile.order.detail.support")', detail)
        support = detail.split('profile.orderP2.supportSection', 1)[1].split('profile.readOnly', 1)[0]
        for forbidden in ['Task {', 'transport.send', '.submit(', 'cancel-refund']:
            self.assertNotIn(forbidden, support)

    def test_start_falls_back_to_ticket_wallet_route(self):
        self.assertIn('verification, support, ticketWallet\n', self.journey)
        # The start button lost its ticket glyph in the MP restyle; it still opens the wallet route.
        self.assertIn('Button("playerJourney.start") { open(.ticketWallet) }', self.journey)
        # One shared wallet host (PLY-21-3): play entry, pending order and sign-in on every wallet entry.
        self.assertIn('SessionTicketWalletHost(isPushed: true)', self.journey)
        self.assertLess(self.journey.index('if let target = detail.record.playEntry {'), self.journey.index('open(.ticketWallet)'))

    def test_row_cover_uses_https_only_artwork_or_placeholder(self):
        row = self.journey.split('private struct ParticipationRow', 1)[1].split('private struct ParticipationCoverPlaceholder', 1)[0]
        self.assertIn('if let url = QuestifyCardArtwork.safeURL(record.cover) {', row)
        self.assertIn('ParticipationCoverPlaceholder()', row)
        self.assertIn('parts.scheme == "https"', read('App/QuestifyMotionComponents.swift'))

    def test_fragment_keys_bilingual_and_merged(self):
        fragment = json.loads(read('Resources/W204P2OrdersLocalizations.fragment.json'))['strings']
        catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        for key, entry in fragment.items():
            self.assertEqual(set(entry['localizations']), {'en', 'zh-Hans'})
            self.assertEqual(catalog[key], entry)
        self.assertEqual(fragment['profile.orderP2.contactSupport']['localizations']['zh-Hans']['stringUnit']['value'], '联系客服')


if __name__ == '__main__':
    unittest.main()
