"""G4 known-gaps lane: one check per closed row of launch-readiness.md section 6.

Row ids (KG-xx) are defined in docs/parity-g4/known-gaps.md. Each test reads live sources only.
"""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def src(path):
    return (ROOT / path).read_text(encoding='utf-8')


def catalog(name, key):
    row = json.loads(src('Resources/' + name))['strings'][key]['localizations']
    return {lang: row[lang]['stringUnit']['value'] for lang in ('en', 'zh-Hans')}


class G4KnownGapsTests(unittest.TestCase):
    def test_kg02_blacklist_original_identities_and_historical_copy_render(self):
        view = src('App/NativeBlacklistView.swift')
        self.assertIn('text("blacklist.historical")', view)
        self.assertIn('original.expectedBlockID', view)
        self.assertIn('original.requestID.uuidString', view)
        self.assertIn('review.requestID.uuidString', view)

    def test_kg03_channel_appeal_receipt_is_not_reversal(self):
        view = src('App/NativeChannelAppealEntry.swift')
        self.assertIn('Text("result.acceptedNotReversed", tableName: "NativeChannelAppealDetails")', view)
        self.assertIn('flow.locatorUnavailable', view)

    def test_kg04_template_metadata_hints_render(self):
        editor = src('App/MerchantOperationsEditor.swift')
        self.assertIn('Text("merchant.templateMetadata.scopeHint")', editor)
        self.assertIn('Text("merchant.templateMetadata.omissionHint")', editor)

    def test_kg06_shop_npc_retry_never_claims_cancellation(self):
        copy = catalog('Localizable.xcstrings', 'shopNPC.retryNotice')
        self.assertNotIn("won't send it twice", copy['en'])
        self.assertIn("doesn't cancel the earlier one", copy['en'])
        self.assertIn('并不代表先前请求已撤销', copy['zh-Hans'])
        self.assertIn('Text("shopNPC.retryNotice")', src('App/ShopNPCView.swift'))

    def test_kg07_ticket_wallet_read_only_footnote_stays_off_like_mp(self):
        # MP signup wallet has no such footnote, and cancel-refund exists in the app (OWN-OPT-012).
        self.assertNotIn('ticketWallet.readOnly', src('App/TicketWalletView.swift'))

    def test_kg08_wallet_analysis_withdrawal_label_matches_mp(self):
        # MP subpackageA/pages/assetcenter/analysis/index.wxml:17 labels the tab 提现.
        copy = catalog('WalletIncomeAnalysis.xcstrings', 'wallet.analysis.withdrawal')
        self.assertEqual(copy['zh-Hans'], '提现')
        self.assertEqual(copy['en'], 'Withdrawal request debits')

    def test_kg09_ticket_rows_explain_cancelled_expired_unknown(self):
        notice = src('Core/TicketWalletSourceNotice.swift')
        for state in ('cancelled', 'expired', 'unknown'):
            self.assertIn('"ticketWallet.p2.notice.%s"' % state, notice)
        self.assertIn('Text(LocalizedStringKey(ticket.sourceNoticeKey))', src('App/TicketWalletView.swift'))
        capability = src('Core/ChinaReviewedRouteCapability.swift')
        # The anonymous board has no controller and is marked .missing on purpose (a1fc77109); the leaderboard the
        # player sees is the form-bound POST api/growth/leaderboard, which must stay admitted in production.
        self.assertIn('"/api/growth/leaderboard": .liveInProduction,', capability)
        self.assertIn('read("api/growth/leaderboard", form: ["metric": query.metric.rawValue', src('Core/GrowthCenterService.swift'))

    def test_kg10_official_event_times_use_the_event_zone_rule(self):
        # CheinZone rule 2: an event without a zone of its own is shown as on every other page.
        view = src('App/OfficialEventComponents.swift')
        self.assertIn('Text(date, format: Self.eventStyle)', view)
        self.assertIn('style.timeZone = CheinZone.fixed(CheinZone.place(nil))', view)
        self.assertNotIn('BeijingServerTime.beijing', view)
        self.assertNotIn('Text(date, format: .dateTime.year().month().day().hour().minute())', view)

    def test_kg10_walking_saved_notice_says_no_route_is_kept(self):
        copy = catalog('Localizable.xcstrings', 'walking.saved.notice')
        self.assertIn('No route or trip history is saved', copy['en'])
        self.assertIn('不会保存路线或行程记录', copy['zh-Hans'])

    def test_kg11_city_game_points_and_city_node_unavailable_notes_render(self):
        panel = src('App/CityGamePanel.swift')
        self.assertIn('Text("cityGame.points.existing", tableName: "CityGame")', panel)
        create = src('App/MerchantCityNodeCreateView.swift')
        self.assertIn('MerchantCityNodeCopy.text("merchantCityNode.create.templateUnavailable")', create)
        self.assertIn('MerchantCityNodeCopy.text("merchantCityNode.create.mapUnavailable")', create)
        self.assertRegex(create, re.compile(r'if handoffFactory == nil \|\| !templateBinding\.canOpen\(\) \{'))
        self.assertIn('if !canChoose {', create)


if __name__ == '__main__':
    unittest.main()
