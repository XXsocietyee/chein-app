"""mp-home r3 (release-readiness 14, P27): a build that cannot sell the self-play pass shows no price and no unlock entry."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


class TopicSelfPlayNotOnSaleTests(unittest.TestCase):
    def read(self, path):
        return (ROOT / path).read_text()

    def test_session_detail_passes_the_build_gate(self):
        owner = self.read('App/PlatformConsumerSessionOwner.swift')
        self.assertIn('selfPlayOffered: { _ in session.topicSelfPlayOnSale }', owner)
        self.assertIn('var topicSelfPlayOnSale: Bool { TopicSelfPlaySaleGate.onSale(', self.read('App/AppSession.swift'))
        gate = self.read('App/TopicSelfPlaySaleGate.swift')
        for marker in ['selfPlayExternalCheckoutApproved', '.topicSelfPlayCreate', '.topicSelfPlayConsentWrite',
                       'hasDocument', 'factory.permits(feature)']:
            self.assertIn(marker, gate)

    def test_every_unlock_entry_uses_the_gate(self):
        view = self.read('App/TopicDetailView.swift')
        self.assertIn('value.selfPlay == 1 && value.canOfferPurchase && !saleClosed(value) && selfPlayOnSale(value)', view)
        self.assertNotIn('if value.selfPlay == 1 && value.canOfferPurchase && !saleClosed(value) {', view)
        self.assertIn('if value.selfPlay == 1, selfPlayOnSale(value), let price = value.selfPlayPrice {', view)
        self.assertIn('if value.selfPlay == 1 && selfPlayOnSale(value) {', view)
        self.assertIn('selfPlayOnSale: selfPlayOnSale(value)', view)

    def test_browser_and_uninjected_details_do_not_sell(self):
        # release-readiness r3 run 15: the topic browser passes the gate; square/message details (no destination) hide it.
        self.assertIn('selfPlayOffered: { _ in session.topicSelfPlayOnSale }', self.read('App/SessionTopicBrowserView.swift'))
        self.assertIn('selfPlayDestination: selfPlayDestination, selfPlayOffered: selfPlayOffered)', self.read('App/TopicBrowserView.swift'))
        self.assertIn('selfPlayOffered?(value) ?? (selfPlayDestination != nil)', self.read('App/TopicDetailView.swift'))

    def test_bar_hides_price_and_buy_button(self):
        bar = self.read('App/TopicXcxSections.swift').split('struct TopicXcxActionBar', 1)[1].split('enum TopicBarSheet', 1)[0]
        self.assertIn('if selfPlayOnSale { priceText(price)', bar)
        self.assertIn('Text("topicXcx.cta.selfPlayNotOnSale")', bar)
        strings = json.loads(self.read('Resources/Localizable.xcstrings'))['strings']
        loc = strings['topicXcx.cta.selfPlayNotOnSale']['localizations']
        self.assertEqual(loc['zh-Hans']['stringUnit']['value'], '暂未开售')
        self.assertEqual(loc['en']['stringUnit']['value'], 'Not on sale yet')


if __name__ == '__main__':
    unittest.main()
