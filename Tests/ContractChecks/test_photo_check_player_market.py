"""QA-412 static contract: the photo check decides by the PLAYER's market, never the deployment's.

One App Store build runs on the China backend for both countries, so the deployment market (regional configuration,
operational market, compliance session market) is China for US players too. Static check only, not Swift execution."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
DEPLOYMENT = ['regionalConfiguration', 'operationalMarket', 'session.market', '.market.rawValue', 'reviewed?.regional',
              'apiConfiguration']


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class PhotoCheckPlayerMarketContracts(unittest.TestCase):
    def test_player_market_is_the_storefront_market_without_a_deployment_fallback(self):
        text = read('App/PlayPhotoModelConsent.swift')
        block = re.search(r'enum PlayPhotoCheckMarket \{(.*?)\n\}', text, re.S)
        self.assertIsNotNone(block, 'PlayPhotoCheckMarket is the one shared property')
        body = block.group(1)
        self.assertIn('RegionalLaunchConfiguration.storefrontMarket', body)
        self.assertNotIn('??', body, 'no fallback when the storefront market is unknown')
        for term in DEPLOYMENT:
            self.assertNotIn(term, body)
        self.assertIn('static var player', body, 'a computed property: read at each tap, not stored once')

    def test_the_gate_market_closure_reads_only_the_player_market(self):
        text = read('App/PlayPhotoModelConsent.swift')
        call = re.search(r'PhotoModelConsentGate\(market: \{([^}]*)\}', text)
        self.assertIsNotNone(call)
        self.assertEqual(call.group(1).strip(), 'PlayPhotoCheckMarket.player')

    def test_the_agreement_write_permission_uses_the_same_player_market(self):
        text = read('App/AppSession.swift')
        branch = re.search(r'if subject == \.photoModelProcessing \{(.*?)\}', text, re.S)
        self.assertIsNotNone(branch)
        self.assertIn('PhotoCheckPolicy.asksForModelAgreement(market: PlayPhotoCheckMarket.player)', branch.group(1))
        for term in DEPLOYMENT:
            self.assertNotIn(term, branch.group(1))

    def test_the_rule_stays_in_one_place(self):
        text = read('Core/PhotoCheckPolicy.swift')
        self.assertIn('public static func allowsModelCheck(market: RegionalMarket?) -> Bool { market == .china }', text)
        self.assertIn('agreementRequired != false', text)


if __name__ == '__main__':
    unittest.main()
