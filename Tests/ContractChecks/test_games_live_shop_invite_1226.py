"""games-1226: a shop stop of the live run opens the store page, and a play link's invitation is tried once.
Source checks, not Swift execution."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class LiveShopStop(unittest.TestCase):
    def test_station_page_opens_the_store_page_with_the_older_pages_evidence(self):
        page = read('App/PlayExperienceView.swift').split('@MainActor struct PlayLiveStationPage: View {')[1]
        self.assertIn('PlayLiveShopStop(session: session, scope: scope, nodeID: nodeID, run: model)', page)
        shop = read('App/PlayLiveShopStop.swift')
        self.assertIn('session.playStoreDay(scope: scope, nodeID: nodeID, registrationID: registration ?? 0,', shop)
        self.assertIn('PlayStoreDayDeviceEvidence(makeDevice: {', shop)
        self.assertIn('lifetime: run.makeInteractionLifetime()', shop)
        # The two pages never open each other in a circle.
        self.assertEqual(shop.count('PlayLiveStationPage('), shop.count('opensShop: false)'))
        self.assertIn('if PlayLiveShopStop.isShop(mode: mode) { return true }', read('App/CheinDataL19GamesLive.swift'))

    def test_code_only_after_registration_and_consent(self):
        view = read('App/PlayStoreDayMerchantView.swift')
        self.assertIn('guard verificationCode != nil, model.notice == .verifyOpenFailed, model.consent == .agree, !model.consentPromptVisible else { return }', view)
        self.assertEqual(view.count('showingCode = true'), 1)
        self.assertEqual(view.count('model.openVerifyCode()'), 1)
        self.assertIn('guard let registration else { return nil }', read('App/PlayLiveShopStop.swift'))
        core = read('Core/PlayStoreDayCoordinator.swift')
        opened = core.split('public func openVerifyCode() {')[1].split('\n    }\n')[0]
        self.assertLess(opened.index('registrationID > 0'), opened.index('consent != .agree'))
        self.assertLess(opened.index('consent != .agree'), opened.index('showVerifyCode()'))

    def test_a_no_says_what_still_works(self):
        view = read('App/PlayStoreDayMerchantView.swift')
        self.assertIn('if declinedConsent, model.consent != .agree {', view)
        self.assertIn('"playStoreDay.consent.declinedNext"', view)


class PlayInvite(unittest.TestCase):
    def test_one_try_through_the_existing_coordinator(self):
        entry = read('CheinUI/Sources/L19Games/L19PlayEntry.swift')
        join = entry.split('func joinInviteOnce() {')[1]
        self.assertLess(join.index('l19SignedIn == true'), join.index('inviteCode = nil'))
        self.assertLess(join.index('inviteCode = nil'), join.index('l19JoinInvite('))
        live = read('App/CheinDataL19PlayInviteLive.swift')
        self.assertEqual(live.count('circle.open(inviteCode: code)'), 1)
        self.assertLess(live.index('circle.loadOffers()'), live.index('circle.open(inviteCode: code)'))
        self.assertIn('session.productionPlayCircle(topicID: topicID) ?? session.playCircle(topicID: topicID)', live)
        for source in [entry, live]:
            for word in ['Logger', 'os_log', 'print(', 'NSLog', 'UserDefaults']:
                self.assertNotIn(word, source)

    def test_code_leaves_the_route_params(self):
        self.assertIn('self.routeParams = params.filter { $0.key != "inviteCode" }', read('CheinUI/Sources/L19Games/L19Model.swift'))


if __name__ == '__main__':
    unittest.main()
