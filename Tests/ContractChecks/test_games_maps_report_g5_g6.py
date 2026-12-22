"""G5 (open the next stop in Apple Maps) and G6 (report a game problem), docs/games/GAME-HOST-1222.md.

Source contracts only: they read the Swift files, they do not compile or run them. The page script is checked on the
real world game by Tests/GamePageScripts/g5_maps_shim.mjs; the pure Swift functions by CheinUI/Tests/L19GamesTests
(GameMapsTests.swift, GameReportTests.swift)."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
MAPS = 'CheinUI/Sources/L19Games/L19GameMaps.swift'
REPORT = 'CheinUI/Sources/L19Games/L19GameReport.swift'
LIVE = 'App/CheinDataL19ReportLive.swift'
OWN_FILES = [MAPS, REPORT, LIVE, 'CheinUI/Sources/CheinRoute/CheinGameReportEntry.swift']


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(path):
    return re.sub(r'//[^\n]*', '', read(path))


def block(text, start, end):
    i = text.index(start)
    return text[i:text.index(end, i + len(start))]


class G5Maps(unittest.TestCase):
    def test_shell_attaches_before_the_guard_and_detaches_on_both_platforms(self):
        shell = code('CheinUI/Sources/L19Games/L19GameShell.swift')
        for make in ('func makeUIView', 'func makeNSView'):
            body = block(shell, make, 'return web')
            self.assertIn('L19GameMapsRelay.attach(to: web.configuration.userContentController, pageID: pageID)', body)
            self.assertLess(body.index('L19GameMapsRelay.attach'), body.index('L19GameGuard.install'))
        for dismantle in ('static func dismantleUIView', 'static func dismantleNSView'):
            self.assertIn('L19GameMapsRelay.detach(from: controller)', block(shell, dismantle, '\n    }'))
        self.assertIn('pageID: model.pageID)', shell)

    def test_only_the_orienteering_pages_get_wx(self):
        maps = code(MAPS)
        self.assertIn('pageID == "orienteering" || pageID == "orient-world"', maps)
        self.assertIn('guard L19GameMaps.applies(pageID: pageID) else { return }', maps)

    def test_the_page_gets_open_location_and_nothing_else(self):
        shim = block(read(MAPS), 'static let shim = """', '\n    """')
        self.assertIn("if(!h)return;", shim)
        self.assertIn("if(typeof window.wx!=='undefined')return;", shim)
        self.assertEqual(re.findall(r"defineProperty\(api,'(\w+)'", shim), ['openLocation'])
        self.assertIn('Object.freeze(api)', shim)
        self.assertNotIn('address', shim)
        self.assertTrue(shim.split('"""', 1)[1].strip().startswith('(function(){try{'))

    def test_apple_maps_walking_and_no_conversion(self):
        maps = code(MAPS)
        self.assertIn('MKMapItem(placemark: MKPlacemark(coordinate: coordinate))', maps)
        self.assertIn('MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking', maps)
        self.assertIn('(-90.0...90.0).contains(latitude), (-180.0...180.0).contains(longitude)', maps)
        self.assertIn('nameLimit = 80', maps)
        for other in ('gcj', 'wgs', 'amap', 'baidu', 'google', 'maps.apple.com', 'openURL'):
            self.assertNotIn(other, maps.lower() if other.islower() else maps, other)
        self.assertIn('message.frameInfo.isMainFrame', maps)


class G6Report(unittest.TestCase):
    def test_server_contract(self):
        report = code(REPORT)
        self.assertIn('public static let type = "consult"', report)
        self.assertIn('contactLimit = 120', report)
        self.assertIn('contentLimit = 2000', report)
        self.assertIn('[("type", type), ("contact", contact), ("orderId", orderId), ("content", content)]', report)
        live = code(LIVE)
        self.assertIn('static let path = "api/support/ticket"', live)
        self.assertIn('application/x-www-form-urlencoded; charset=utf-8', live)
        self.assertIn('Set(fields.keys) == ["type", "contact", "orderId", "content"]', live)

    def test_reasons_and_note_rule(self):
        report = read(REPORT)
        for zh, en in (('打不开', "Won't open"), ('卡住了', 'Got stuck'), ('画面不对', 'Looks wrong'),
                       ('声音不对', 'Sound is wrong'), ('其他', 'Something else')):
            self.assertIn(f'CheinCopy(zh: "{zh}", en: "{en}")', report)
        self.assertIn('public static func noteRequired(_ reason: L19ReportReason?) -> Bool { reason == .other }', report)

    def test_one_send_per_tap_and_honest_states(self):
        report = code(REPORT)
        send = block(report, 'private func send()', '\n    }\n')
        self.assertTrue(send.strip().split('\n')[1].strip().startswith('guard flow.begin(draft) else { return }'))
        self.assertEqual(send.count('l19SendReport'), 1)
        self.assertIn('case .sending, .sent: return false', report)
        live = code(LIVE)
        self.assertIn('let number = L19GameReport.ticketNo(from: data) else { return .failed }', live)
        self.assertNotIn('ticketNo: "', live)

    def test_two_ways_in(self):
        about = code('CheinUI/Sources/L15Account/AboutScreen.swift')
        games = block(about, '@ViewBuilder private var cityGames', 'private static func gameTitle')
        self.assertIn('if let report = CheinGameReportEntry.sheet {', games)
        self.assertIn('C("报告游戏问题", "Report a game problem")', games)
        self.assertIn('report(nil, hub.lang)', games)
        self.assertIn('if CheinCityGames.previewBuild { cityGames }', about)
        resilience = code('CheinUI/Sources/L19Games/L19PlayResilience.swift')
        web = block(resilience, 'case .web:\n            CheinButton', 'case .closed:')
        self.assertIn('L19GameReportButton(pageID: model.pageID)', web)
        root = code('CheinUI/Sources/CheinApp/CheinAppRoot.swift')
        self.assertIn('CheinGameReportEntry.sheet = { pageID, lang in L19GameReport.sheet(pageID: pageID, lang: lang) }', root)

    def test_route_admission(self):
        cap = code('Core/ChinaReviewedRouteCapability.swift')
        grant = block(cap, 'public static let supportTicketOwnerGrant: Set<String> = [', ']')
        self.assertEqual(re.findall(r'"([^"]+)"', grant), ['/api/support/ticket'])
        self.assertIn('if supportTicketOwnerGrant.contains(key) { return true }', cap)
        absent = block(cap, 'public static let backendAbsentGrantPaths: Set<String> = [', '\n    ]')
        self.assertNotIn('"/api/support/",', absent)
        self.assertIn('"/api/support/tickets/",', absent)
        self.assertIn('"/api/support/tickets": .missing', cap)
        composition = code('App/AppCompositionRoot.swift')
        self.assertIn('} else if ReviewedSupportTicketRoute.accepts(request, baseURL: api.baseURL) {', composition)
        registry = code('App/CheinDataLiveRegistry.swift')
        self.assertIn('L19GameReportLiveRegistration.register(session)', registry)

    def test_fixtures_never_reach_a_server(self):
        live = code(LIVE)
        self.assertIn('if L19FixtureWorld.launchRequested {', live)
        sample = block(code(REPORT), 'public final class L19GameReportSample', '#Preview')
        self.assertNotIn('URLRequest', sample)
        self.assertNotIn('URLSession', sample)


class Both(unittest.TestCase):
    def test_no_logging_no_sound(self):
        for path in OWN_FILES:
            text = code(path)
            for word in ('print(', 'NSLog', 'os_log', 'Logger(', 'AVAudio', 'AudioServices', 'SystemSoundID'):
                self.assertNotIn(word, text, f'{path}: {word}')

    def test_every_copy_has_both_languages(self):
        for path in OWN_FILES:
            for line in read(path).splitlines():
                if 'CheinCopy(zh:' in line:
                    self.assertIn(', en: "', line, f'{path}: {line.strip()}')


if __name__ == '__main__':
    unittest.main()
