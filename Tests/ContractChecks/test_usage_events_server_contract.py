"""Every usage event the app can send must be on the server's list.

The server refuses a whole batch for one unknown name or one forbidden property, so a mistake here would lose good
events too. `fixtures/analytics_server_contract.json` is a copy of the two sets in the backend's
ApiAnalyticsController.java; refresh it when the backend list changes. With a backend checkout beside this repo (or
CHENGYIN_ROOT set) the copy is also compared with the real file.
"""
import json
import os
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SERVER = json.loads((ROOT / 'Tests/ContractChecks/fixtures/analytics_server_contract.json').read_text())
CONTROLLER = 'chengyinhub-admin/src/main/java/com/chengyinhub/web/controller/api/ApiAnalyticsController.java'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def names(text):
    return set(re.findall(r'"([a-z_]+)"', text))


def client_allowed():
    return names(read('Core/AnalyticsEventClient.swift').split('allowedEvents: Set<String> = [', 1)[1].split(']', 1)[0])


def moments():
    text = read('Core/UsageMoments.swift')
    waiting = names(text.split('awaitingServer: Set<String> = [', 1)[1].split(']', 1)[0])
    body = text.split('public var events: [UsageEvent] {', 1)[1].split('private func topic(', 1)[0]
    sent = set(re.findall(r'(?:UsageEvent|topic|roam|route|cityGame)\("([a-z_]+)"', body))
    sent |= {n for pair in re.findall(r'done \? "([a-z_]+)" : "([a-z_]+)"', body) for n in pair}
    sent |= {n for group in re.findall(r'\[([^\]]*)\]\.map \{', body) for n in names(group)}
    keys = set(re.findall(r'\["(\w+)":|, "(\w+)": \.|properties\["(\w+)"\]', body))
    # G7: the city-game helper adds the game key to every one of its events.
    helper = text.split('private func cityGame(', 1)[1].split('\n    }\n', 1)[0]
    keys |= set(re.findall(r'all\["(\w+)"\]', helper))
    return sent, waiting, {k for group in keys for k in (group if isinstance(group, tuple) else (group,)) if k}


class UsageEventsServerContract(unittest.TestCase):
    def test_every_name_the_client_lets_through_is_accepted_by_the_server(self):
        self.assertEqual(client_allowed() - set(SERVER['allowedEvents']), set())

    def test_every_moment_is_sendable_or_marked_as_waiting_for_the_server(self):
        sent, waiting, _ = moments()
        self.assertGreaterEqual(len(sent), 16, 'the parser found the moments')
        self.assertEqual(sent - client_allowed(), waiting)
        self.assertEqual(waiting & client_allowed(), set())
        self.assertEqual(waiting & set(SERVER['allowedEvents']), set(),
                         'the server accepts this name now: move it to AnalyticsEventClient.allowedEvents')

    def test_every_literal_track_call_uses_an_allowed_name(self):
        calls = set()
        for folder in ('App', 'Core'):
            for path in (ROOT / folder).rglob('*.swift'):
                calls |= set(re.findall(r'MiniProgramAnalytics\.track\([^,\n]+,\s*"([a-z_]+)"', path.read_text(encoding='utf-8')))
        self.assertGreater(len(calls), 10)
        self.assertEqual(calls - client_allowed(), set())

    def test_no_moment_carries_a_property_the_server_forbids(self):
        _, _, keys = moments()
        self.assertEqual(keys, {'resultCount', 'categoryId', 'channel', 'reason', 'shops', 'pois', 'nodeId', 'game', 'resumed'})
        for key in keys:
            bare = re.sub('[^a-z0-9]', '', key.lower())
            self.assertFalse([word for word in SERVER['sensitivePropertyKeys'] if word in bare], key)

    def test_city_game_moments_wait_for_the_server(self):
        # G7: the server does not list these names yet; nothing may be sent until it does.
        sent, waiting, _ = moments()
        city = {'city_game_start', 'city_game_finish', 'city_game_fail'}
        self.assertLessEqual(city, sent)
        self.assertLessEqual(city, waiting)
        self.assertEqual(city & client_allowed(), set())
        text = read('Core/UsageMoments.swift')
        helper = text.split('private func cityGame(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('biz: "city_game"', helper)
        self.assertNotIn('id:', helper, 'no bizId')

    def test_new_screens_reach_analytics_only_through_the_seam(self):
        for path in (ROOT / 'CheinUI/Sources').rglob('*.swift'):
            self.assertNotIn('AnalyticsEventClient', path.read_text(encoding='utf-8'), path.name)

    def test_the_client_checks_consent_before_queueing_and_posting(self):
        source = read('App/PlayerParityBViews.swift').split('var analyticsEventClient: AnalyticsEventClient? {', 2)[-1]
        self.assertIn('guard UsageConsentEnvironment.policy.granted, let now', source)

    def test_the_copy_matches_a_backend_checkout_when_there_is_one(self):
        backend = pathlib.Path(os.environ.get('CHENGYIN_ROOT', ROOT.parent / 'chengyin')) / CONTROLLER
        if not backend.is_file():
            self.skipTest('no backend checkout')
        java = re.sub(r'//[^\n]*', '', backend.read_text(encoding='utf-8'))
        for key, constant in (('allowedEvents', 'ALLOWED_EVENTS'), ('sensitivePropertyKeys', 'SENSITIVE_PROPERTY_KEYS')):
            block = java.split(constant + ' = new HashSet<>(Arrays.asList(', 1)[1].split('));', 1)[0]
            # A name newer on the server than in the copy is harmless; one the server lacks is not.
            self.assertEqual(set(SERVER[key]) - names(block), set(), constant)
            if key == 'sensitivePropertyKeys':
                self.assertEqual(names(block) - set(SERVER[key]), set(), constant)


if __name__ == '__main__':
    unittest.main()
