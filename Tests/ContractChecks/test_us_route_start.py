"""Starting a self-play route without contact details (US, owner 2026-12-22): source guards."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


class UsRouteStart(unittest.TestCase):
    def test_the_request_has_no_contact_field(self):
        core = read('Core/TopicSelfPlayStart.swift')
        self.assertIn('keys: Set<String> = ["ownerType", "ownerId", "isUsePoint", "payChannel", "requestId", "contactless"]', core)
        for word in ('realName', 'recordConsent', 'phoneNumber'):
            self.assertNotIn(word, core)

    def test_the_id_is_written_before_the_request(self):
        send = read('Core/TopicSelfPlayStart.swift').split('private func send(', 1)[1]
        self.assertLess(send.index('try journal.write(record)'), send.index('await client.create(intent)'))

    def test_the_markets_are_one_constant_and_the_pass_stays_in_the_us(self):
        core = read('Core/TopicSelfPlayStart.swift')
        self.assertEqual(core.count('startMarkets: Set<RegionalMarket> = [.unitedStates, .china]'), 1)
        self.assertEqual(core.count('market == .unitedStates'), 2)  # the pass offer and its line
        app = read('App/AppSession+SelfPlayStart.swift')
        for name in ('func offer(', 'func read(', 'func start(topicID'):
            self.assertIn('TopicSelfPlayStartRule.starts(in: Self.market)', app.split(name, 1)[1][:260], name)
        for name in ('var passHeld', 'private var passForSale'):
            self.assertIn('Self.market == .unitedStates', app.split(name, 1)[1][:260], name)

    def test_the_form_sign_up_is_untouched(self):
        self.assertNotIn('contactless', read('Core/TopicSelfPlayFlow.swift').lower())
        self.assertNotIn('contactless', read('Core/TopicSelfPlayContracts.swift').lower())
        transport = read('Core/TopicSelfPlayRuntimeTransport.swift')
        self.assertIn('let required: Set<String> = ["ownerType", "ownerId", "realName", "phone", "isUsePoint", "requestId"]', transport)
        self.assertIn('let optional: Set<String> = ["payChannel", "sourceClubId", "sourceChannelCode"]', transport)

    def test_a_free_form_order_names_no_pay_channel(self):
        # Purchases are off in the live build: its request check refuses an order that names a channel.
        self.assertIn('if !free { try c.encode("APP", forKey: .payChannel) }', read('Core/TopicSelfPlayContracts.swift'))
        self.assertIn('free: price == 0)', read('Core/TopicSelfPlayFlow.swift'))
        self.assertIn('guard let channel = object["payChannel"] else { return true }', read('App/ReviewedPlayerWriteLeases.swift'))

    def test_payments_stay_closed(self):
        leases = read('App/ReviewedPlayerWriteLeases.swift')
        self.assertIn('if TopicSelfPlayStartIntent.accepts(body) { return true }', leases)
        self.assertIn('return paymentsOpen && (channel as? String) == "APP"', leases)
        self.assertIn('public static let v1NoPurchase = true', read('Core/ReleaseCommerce.swift'))

    def test_both_pages_say_the_same_words(self):
        page = dict(re.findall(r'static let (\w+) = L17Copy\("([^"]+", "[^"]+)"\)', read('CheinUI/Sources/L17Topics/TopicStart.swift')))
        app = dict(re.findall(r'static func (\w+)\(_ locale: Locale\) -> String \{ PlayCloseCopy.text\("([^"]+", "[^"]+)", locale\)', read('App/TopicStartHost.swift')))
        self.assertEqual(len(page), 6)
        self.assertEqual(page, app)

    def test_both_route_pages_hide_prices_by_the_same_rule(self):
        self.assertIn('departNotes(for: topic, hidesPrices: passIncluded)', read('CheinUI/Sources/L17Topics/Topics.swift'))
        self.assertIn('items(for: value, hidesPrices: startHost?.passIncluded(value) ?? false)', read('App/TopicDetailView.swift'))

    def test_a_failed_start_reads_the_route_again(self):
        page = read('CheinUI/Sources/L17Topics/Topics.swift')
        self.assertIn('await loadLive()', page.split('case .refresh, .failed:', 1)[1][:260])
        app = read('App/TopicStartHost.swift')
        self.assertIn('await reload()', app.split('case .notFree, .disabled, .failed:', 1)[1][:260])

    def test_new_files_are_in_the_project_once(self):
        project = read('Questify.xcodeproj/project.pbxproj')
        for path in ('Core/TopicSelfPlayStart.swift', 'App/AppSession+SelfPlayStart.swift', 'App/TopicStartHost.swift',
                     'Tests/AppUnitTests/SelfPlayStartAppTests.swift'):
            self.assertEqual(project.count(f'"path" = "{path}";'), 1, path)


if __name__ == '__main__':
    unittest.main()
