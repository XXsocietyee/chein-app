"""G6 server half: the one route and the live sender behind the report sheet (docs/games/GAME-HOST-1222.md).

Source contracts only. The sheet itself is checked by test_games_maps_report_g5_g6.py."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
LIVE = 'App/CheinDataL19ReportLive.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(path):
    return re.sub(r'//[^\n]*', '', read(path))


def block(text, start, end):
    i = text.index(start)
    return text[i:text.index(end, i + len(start))]


class G6Route(unittest.TestCase):
    def test_request_shape_and_honest_answer(self):
        live = code(LIVE)
        self.assertIn('static let path = "api/support/ticket"', live)
        self.assertIn('application/x-www-form-urlencoded; charset=utf-8', live)
        self.assertIn('Set(fields.keys) == ["type", "contact", "orderId", "content"]', live)
        self.assertIn('let number = L19GameReport.ticketNo(from: data) else { return .failed }', live)
        self.assertNotIn('ticketNo: "', live)

    def test_route_admission(self):
        cap = code('Core/ChinaReviewedRouteCapability.swift')
        grant = block(cap, 'public static let supportTicketOwnerGrant: Set<String> = [', ']')
        # st-support (客服记录) adds the two read projections to the same grant.
        self.assertEqual(re.findall(r'"([^"]+)"', grant),
                         ['/api/support/ticket', '/api/support/tickets/list', '/api/support/tickets/detail'])
        self.assertIn('if supportTicketOwnerGrant.contains(key) { return true }', cap)
        absent = block(cap, 'public static let backendAbsentGrantPaths: Set<String> = [', '\n    ]')
        self.assertNotIn('"/api/support/",', absent)
        self.assertNotIn('"/api/support/tickets/",', absent)
        self.assertNotIn('"/api/support/tickets/list"', absent)
        self.assertIn('"/api/support/tickets": .missing', cap)
        composition = code('App/AppCompositionRoot.swift')
        self.assertIn('} else if ReviewedSupportTicketRoute.accepts(request, baseURL: api.baseURL) {', composition)
        registry = code('App/CheinDataLiveRegistry.swift')
        self.assertIn('L19GameReportLiveRegistration.register(session)', registry)

    def test_the_form_stays_hidden_until_the_backend_is_ready(self):
        live = code(LIVE)
        self.assertIn('static let backendReady = false', live)
        gate, register = 'guard backendReady else { return }', 'L19GameReportLive(session: session))'
        self.assertIn(gate, live)
        self.assertLess(live.index(gate), live.index(register))

    def test_fixtures_never_reach_a_server_and_nothing_is_logged(self):
        live = code(LIVE)
        self.assertIn('if L19FixtureWorld.launchRequested {', live)
        for word in ('print(', 'NSLog', 'os_log', 'Logger('):
            self.assertNotIn(word, live)


if __name__ == '__main__':
    unittest.main()
