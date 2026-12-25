"""The four city game pages (monopoly, city-fog, orienteering, orient-world) in a build where the games are closed
(`CheinCityGames.previewBuild` false, the App Store build), and their review nav states in any build that is not a
preview (TestFlight, App Store). Games lead on #1117: no way in may lead to 暂未开放; the notice is only the last net.
Source contracts only; they do not compile Swift."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
GAMES = r'(?:monopoly|city-fog|orienteering|orient-world)'
# A literal opening of a game page: open / go / push / CheinLink.to / page: with the page id.
OPENS = re.compile(r'(?:open|go|push|to|view)\(\s*"' + GAMES + r'"|page:\s*"' + GAMES + r'"')
NAV_OPENS = re.compile(r'(?:open|go|push|to|view)\(\s*"play-nav"')


def code(path):
    return re.sub(r'//[^\n]*', '', (ROOT / path).read_text())


def sources():
    for top in ['App', 'Core', 'CheinUI/Sources']:
        for path in (ROOT / top).rglob('*.swift'):
            yield path.relative_to(ROOT).as_posix(), re.sub(r'//[^\n]*', '', path.read_text())


class WaysIn(unittest.TestCase):
    def test_every_literal_way_in_is_known(self):
        found = sorted({path for path, text in sources() if OPENS.search(text)})
        self.assertEqual(found, [
            'CheinUI/Sources/L01Frame/L01RoamTickets.swift',
            'CheinUI/Sources/L19Games/L19ThemePicker.swift',
            'CheinUI/Sources/L20Play/Hub.swift',
            # the play hub's game cards (HubGame), opened from Hub.swift
            'CheinUI/Sources/L20Play/Models.swift',
        ], 'a new way into a city game: gate it on CheinCityGames.previewBuild and add it here')

    def test_each_way_in_is_gated(self):
        # roam tab: the two game tickets only in a preview build (Debug previews and CheinHost aside)
        tickets = code('CheinUI/Sources/L01Frame/L01RoamTickets.swift')
        self.assertIn('if preview { kinds += [.orienteering, .monopoly] }', tickets)
        self.assertIn('preview: CheinCityGames.previewBuild || Self.debugPreview', tickets)
        self.assertRegex(tickets, r'private static var debugPreview: Bool \{\s*#if DEBUG[\s\S]*#else\s*return false')
        # themes: the three tiles only where the games may run
        picker = code('CheinUI/Sources/L19Games/L19ThemePicker.swift')
        gated = picker[picker.index('if model.cityGameAllowed {'):]
        for page in ['monopoly', 'city-fog', 'orienteering']:
            self.assertIn('model.go(CheinLink.to("%s"))' % page, gated)
            self.assertLess(picker.index('if model.cityGameAllowed {'), picker.index('CheinLink.to("%s")' % page))
        self.assertIn('var cityGameAllowed: Bool { localGameAllowed || CheinCityGames.previewBuild }',
                      code('CheinUI/Sources/L19Games/L19Model.swift'))
        # the play hub (its cards open monopoly / orienteering) is the ticket wallet outside Debug samples
        self.assertIn('case "play-hub": return CheinData.samplesAllowed ? nil : "ticket-wallet"',
                      code('CheinUI/Sources/L20Play/Catalog.swift'))
        # 关于: the TestFlight list only in a preview build
        self.assertIn('if CheinCityGames.previewBuild { cityGames }', code('CheinUI/Sources/L15Account/AboutScreen.swift'))
        # links (chein://mp/games/…, Siri and notifications go through the same intake): refused outside a preview build
        link = code('CheinUI/Sources/CheinRoute/CheinGameLink.swift')
        self.assertIn('guard previewBuild, let page = page(for: url) else { return nil }', link)
        self.assertNotIn('"games/', code('Core/MiniProgramPageLink.swift'))
        # a paused game exists only after a game was open, so it never leads in where the games are closed
        self.assertIn('static let pages: Set<String> = ["monopoly", "city-fog", "orienteering", "orient-world"]',
                      code('CheinUI/Sources/L19Games/L19GameKeeper.swift'))
        # the release build pins the switch off
        self.assertRegex((ROOT / 'Config/Release.xcconfig').read_text(), r'QUESTIFY_CITY_GAMES_PREVIEW\s*=\s*NO')

    def test_the_notice_stays_as_the_last_net(self):
        root = code('CheinUI/Sources/L19Games/L19Root.swift')
        self.assertIn('} else if model.cityGameAllowed {', root)
        self.assertIn('L19GamesClosed { model.back() }', root)


class NavStates(unittest.TestCase):
    def test_nav_states_fall_back_outside_previews(self):
        model = code('CheinUI/Sources/L19Games/L19Model.swift')
        self.assertIn('static func known(_ id: String, _ state: String, samples: Bool = CheinData.samplesAllowed) -> String {', model)
        self.assertIn('if !samples, L19Games.cityGamePages.contains(id), L19NavPhase.of(pageID: id, state: state) != nil {', model)
        # every state a game page gets passes through known(): the first one, show() and a push
        self.assertIn('self.state = L19Session.known(id, state)', model)
        self.assertIn('state = L19Session.known(pageID, next)', model)
        self.assertIn('L19Frame(pageID: target, state: L19Session.known(target, state), params: params)', model)
        self.assertNotRegex(re.sub(r'self\.state = L19Session\.known|state = L19Session\.known|state = "loading"', '', model),
                            r'(?m)\bself\.state = |^\s*state = ')
        catalog = code('CheinUI/Sources/L19Games/Catalog.swift')
        self.assertIn('static let cityGamePages: Set<String> = ["monopoly", "city-fog", "orienteering", "orient-world"]', catalog)
        samples = code('CheinUI/Sources/CheinRoute/CheinData.swift')
        self.assertRegex(samples, r'public static var samplesAllowed: Bool \{\s*#if DEBUG\s*return !liveFlag\s*#else\s*return false')

    def test_the_sample_nav_page_is_previews_only(self):
        root = code('CheinUI/Sources/L19Games/L19Root.swift')
        self.assertRegex(root, r'case "play-nav":\s*if CheinData\.samplesAllowed \{\s*L19PlayNavPage\(\)\s*\} else \{\s*L19GamesClosed')
        # L19NavPreset is drawn only by the shell (from a nav state) and by play-nav
        users = sorted({path for path, text in sources() if 'L19NavPreset.make(' in text})
        self.assertEqual(users, ['CheinUI/Sources/L19Games/L19GameShell.swift', 'CheinUI/Sources/L19Games/L19TurnNav.swift'])
        shell = code('CheinUI/Sources/L19Games/L19GameShell.swift')
        self.assertIn('L19NavPhase.of(pageID: model.pageID, state: model.state)', shell)

    def test_every_way_to_play_nav_is_off_in_a_hosted_app(self):
        found = sorted({path for path, text in sources() if NAV_OPENS.search(text)})
        self.assertEqual(found, [
            'CheinUI/Sources/L19Games/L19ThemePicker.swift',
            'CheinUI/Sources/L20Play/Arrive.swift',
            'CheinUI/Sources/L20Play/Explore.swift',
            'CheinUI/Sources/L20Play/Poi.swift',
            'CheinUI/Sources/L20Play/Team.swift',
        ])
        # play-arrive, fe-play and play-lead are the host's pages in the app; poi-challenge opens it only without data
        entry = code('CheinUI/Sources/L20Play/Catalog.swift')
        self.assertIn('case "play-arrive", "play-scan", "play-proof", "play-merchant": return "participation-list"', entry)
        self.assertIn('case "play-lead": return "my-teams"', entry)
        self.assertIn('case "fe-play", "free-explore": return "order-list"', entry)
        self.assertIn('if data == nil, CheinRoute.canOpen("play-nav") {', code('CheinUI/Sources/L20Play/Poi.swift'))


if __name__ == '__main__':
    unittest.main()
