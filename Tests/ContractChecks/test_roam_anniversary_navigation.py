"""C3 anniversary -> current route -> return source contracts.

Static only: these checks do not compile Swift or run the app. They pin the
entry-to-result chain across the passport and history hosts; the
production SessionRoam host injection is deliberately NOT applied here.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


class RoamAnniversaryNavigationContracts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.core = read('Core/RoamAnniversaryNavigation.swift')
        cls.views = read('App/RoamPassportToolsViews.swift')
        cls.home = read('App/RoamHomeTabsView.swift')
        cls.hub = read('App/RoamExperienceHubView.swift')
        cls.history = read('App/RoamHistoryViews.swift')
        cls.history_row = read('App/RoamSubpageParityViews.swift').split(
            '@MainActor struct RoamHistoryToolsRow: View {', 1)[1].split('\n}\n', 1)[0]

    def test_both_production_entries_forward_a_destination(self):
        self.assertIn('RoamPassportToolsSection(reader: toolsReader, routeDestination: anniversaryRouteDestination, privateTools: privateToolsReader)', self.home)
        self.assertIn('var anniversaryRouteDestination: ((String) -> AnyView)? = nil', self.home)
        self.assertIn('NavigationLink { RoamHistoryView(reader: reader, liveDestination: liveDestination, toolsReader: toolsReader, privateToolsReader: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination) }', self.hub)
        self.assertIn('var anniversaryRouteDestination: ((String) -> AnyView)? = nil', self.hub)
        self.assertIn('anniversaryRouteDestination: anniversaryRouteDestination).id(reader.identity)', self.hub)
        # Both the empty and populated history states route through the same screen-level owner.
        row = 'RoamHistoryToolsRow(reader: toolsReader, privateTools: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination, openTool: showHistoryTool)'
        self.assertEqual(self.history.count(row), 2)
        self.assertIn('toolButton(.anniversary,', self.history_row)
        self.assertIn('Button { openTool(destination) }', self.history_row)
        self.assertIn('case .anniversary:\n                RoamAnniversaryView(reader: toolsReader, routeDestination: anniversaryRouteDestination)', self.history)

    def test_cards_resolve_real_topic_id_and_report_unavailable(self):
        self.assertIn('RoamAnniversaryRouteAvailability.resolve(memory: item, hasDestination: routeDestination != nil)', self.views)
        self.assertIn('RoamAnniversaryRouteHost(presentation: lease, owner: reader?.identity', self.views)
        self.assertIn('navigation.open(target, memory: item, currentRows: state.rows, owner: reader?.identity)', self.views)
        self.assertIn('destination(presentation.target.topicID)', self.views)
        self.assertIn('"topic.unavailable"', self.views)
        self.assertIn('roam.tools.anniversary.routeUnavailable', self.views)
        # Invalid ids are value-checked in Core, never derived from the memory id.
        self.assertIn('String(value) == text', self.core)
        self.assertIn('case invalidTopicID', self.core)
        self.assertIn('case noDestination', self.core)

    def test_return_keeps_date_and_refreshes_once_and_identity_clears(self):
        # The true pop is the anniversary screen reappearing, carrying the lease.
        self.assertIn('navigation.completeReturn(presentation: lease, owner: owner)', self.views)
        self.assertIn('navigation.mayRemainOpen(lease, owner: owner) ? lease : nil', self.views)
        self.assertIn('navigation.bind(to: newOwner)', self.views)
        self.assertIn('rows = []; loadedPageCount = 0; consumedCursors = []; error = nil; retryIntent = .refresh', self.core)
        self.assertIn('navigation.invalidate()', self.views)
        # Existing late-result fencing stays: generation ticket + owner equality.
        self.assertIn('readerID == reader.map { ObjectIdentifier($0) } && owner == reader?.identity &&', self.views)
        self.assertIn('listGeneration == state.generation && routeGeneration == navigation.generation', self.views)

    def test_return_callbacks_carry_the_lease_and_disappear_is_not_return(self):
        # Every completion path is lease-checked in Core; owner-only callbacks are gone.
        self.assertIn('public struct RoamAnniversaryRoutePresentation', self.core)
        self.assertIn('openedPresentation == presentation', self.core)
        self.assertIn('func completeReturn(presentation: RoamAnniversaryRoutePresentation?,', self.core)
        self.assertIn('func noteCovered(_ presentation: RoamAnniversaryRoutePresentation?,', self.core)
        for gone in ('markReturned', 'consumeReturnRefresh', 'returnRefreshPending'):
            self.assertNotIn(gone, self.core)
            self.assertNotIn(gone, self.views)
        # RouteHost disappearance only notes a cover (child drill-down), never returns.
        host = self.views.split('struct RoamAnniversaryRouteHost', 1)[1].split('struct RoamMonthlyRecapView', 1)[0]
        self.assertIn('.onDisappear { navigation.noteCovered(presentation, owner: owner) }', host)
        self.assertNotIn('completeReturn', host)
        self.assertNotIn('onReturn', host)

    def test_tool_destinations_are_hoisted_off_the_list_rows(self):
        # navigationDestination(item:) on the section is inside the List and collapses the tools into one row.
        section = self.views.split('@MainActor struct RoamPassportToolsSection', 1)[1].split(
            '/// Shared by the tools rows', 1)[0]
        self.assertNotIn('navigationDestination', section)
        self.assertIn('.navigationDestination(item: openedTool)', self.views)
        hoist = '.roamPassportToolsDestinations(reader: toolsReader, routeDestination: anniversaryRouteDestination, privateTools: privateToolsReader)'
        self.assertIn(hoist, self.home)
        self.assertNotIn('navigationDestination', self.history_row)
        self.assertIn('historyTool = tool', self.history)
        destination = '.navigationDestination(item: $historyTool) { tool in historyToolPage(tool) }'
        self.assertEqual(self.history.count(destination), 1)
        self.assertLess(self.history.rindex('RoamHistoryToolsRow('), self.history.index(destination))
        self.assertLess(self.history.index('.cyLargePageTitle("roam.experience.history")'), self.history.index(destination))

    def test_no_play_start_or_new_api_or_permission(self):
        # Settings displays the existing OS status on appearance and activation. Neither
        # expression requests permission; no manager use is allowed on either anniversary path.
        menu, rest = self.hub.split('@MainActor private struct RoamHubSettingsView: View {', 1)
        settings, other = rest.split('@MainActor struct RoamLivePreparationView: View {', 1)
        status = 'locationStatus = CLLocationManager().authorizationStatus'
        self.assertEqual(settings.count(status), 2)
        self.assertIn('if phase == .active { ' + status + ' }', settings)
        for source in (self.core, self.views, self.home, menu, settings.replace(status, ''), other,
                       self.history, self.history_row):
            for banned in ('startRoam', 'continueRoam', 'makeRoamLiveSessionController',
                           'requestWhenInUseAuthorization', 'requestAlwaysAuthorization',
                           'requestLocation(', 'startUpdatingLocation(', 'CLLocationManager'):
                self.assertNotIn(banned, source)
        self.assertNotIn('api/', self.core)


if __name__ == '__main__':
    unittest.main()
