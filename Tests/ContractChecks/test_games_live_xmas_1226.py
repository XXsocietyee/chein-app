"""games-1226: the Christmas hunt on the live play page. The tree book stands only in a run whose server read is the hunt
and its trees open the page's own stop sheet. Source contract only; it does not compile Swift."""
from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = 'CheinUI/Sources/L19Games/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def func(source, name):
    start = source.index('func ' + name + '(')
    return source[start:source.index('\n    }\n', start)]


class GamesLiveXmas1226(unittest.TestCase):
    def setUp(self):
        self.tools = read('App/PlayLiveTools.swift')
        self.xmas = read('App/PlayLiveXmasTools.swift')

    def test_the_hunt_is_what_the_server_read_says(self):
        self.assertIn('snapshot.result.themeFacts.look?.isXmas == true', func(self.xmas, 'isOn'))
        self.assertIn('guard PlayLiveXmasHunt.isOn(snapshot) else { return nil }', func(self.tools, 'treeBookTool'))

    def test_the_book_asks_nothing_and_shows_only_what_the_player_may_see(self):
        for word in ['await ', 'URLSession', 'XmasHuntCatalogSource', '.load()']:
            self.assertNotIn(word, self.xmas, word)
        trees = func(self.xmas, 'trees')
        self.assertIn('snapshot.visibleNodes', trees)
        self.assertIn('node.addressHidden == true ? nil', trees)
        self.assertIn('node.imgHidden == true ? nil', trees)

    def test_the_next_tree_opens_its_stop_on_the_page(self):
        self.assertIn('trees.first { !$0.lit && !$0.locked }', func(self.xmas, 'next'))
        self.assertIn('@Environment(\\.l19OpenStop) private var openStop', self.xmas)
        self.assertIn('{ openStop(next.id) }', self.xmas)

    def test_the_book_says_all_lit_only_when_it_shows_the_whole_route(self):
        whole = func(self.xmas, 'showsWholeRoute')
        self.assertIn('snapshot.availability == .completed', whole)
        self.assertIn('snapshot.route?.isBranch != true && snapshot.visibleNodes.count == snapshot.result.nodes.count', whole)
        self.assertIn('guard trees.whole else {', func(self.xmas, 'count'))
        self.assertIn('return trees.whole ? allLit : foundLit', func(self.xmas, 'none'))
        self.assertEqual(self.xmas.count('allLit'), 2)

    def test_a_play_that_is_gone_is_not_a_lit_route(self):
        self.assertIn('if let trees, !trees.isEmpty {', self.xmas)
        self.assertIn('PlayLiveXmasWords.unavailable', self.xmas)
        self.assertNotIn('map(PlayLiveXmasHunt.trees) ?? []', self.xmas)

    def test_the_finished_hunt_shows_the_existing_card(self):
        self.assertIn('guard isOn(snapshot), snapshot.availability == .completed,', func(self.xmas, 'finale'))
        self.assertIn('NR2XmasFinaleView(finale: run.finale,', self.xmas)
        self.assertIn('struct NR2XmasFinaleView: View', read('App/NativeR2/Story/NR2XmasFinaleView.swift'))
        opened = self.xmas.split('private func open() {', 1)[1]
        self.assertLess(opened.index('NR2XmasCardMemory.shared.save('), opened.index('shown = run'))
        finish = read(PACKAGE + 'L19FinishRecord.swift')
        self.assertEqual(finish.count('let card = L19LiveTools.page(scope, .xmasCard) { card }'), 1)
        # The card keeps the number of the older page: the same member's box and the same run for both.
        for source in [self.xmas, read('App/PlayExperienceView.swift')]:
            self.assertRegex(source, r'NR2XmasCardRun\(member: (?:model\.soundM|m)ember, topicID: (?:snapshot\.)?result\.topicID,\s+sessionID: snapshot\.route\?\.sessionID\)')
            self.assertIn('NR2XmasCardMemory.shared.card(run)', source)

    def test_english_addresses_of_the_hunt_are_english(self):
        source = read(PACKAGE + 'L19Xmas.swift')
        self.assertIn('english = "K11 Art Mall, 18 Hanoi Road, Tsim Sha Tsui"', source)
        english = re.findall(r'(?:\ben: |english = )"((?:[^"\\]|\\.)*)"', source + read(PACKAGE + 'L19Content.swift'))
        self.assertGreater(len(english), 100)
        self.assertEqual([text for text in english if re.search(r'[\u4e00-\u9fff]', text)], [])

    def test_the_practice_kits_and_the_hub_stay_previews(self):
        # Their sheets keep prototype copy (\"1 stops left\"). If a live player ever reaches these pages, repair it first.
        lane = 'CheinUI/Sources/L20Play/'
        catalog = read(lane + 'Catalog.swift')
        self.assertIn('static let previewOnly: Set<String> = ["play-kit",', catalog)
        self.assertIn('return previewOnly.contains(pageID)', catalog)
        self.assertIn('case "play-hub": return CheinData.samplesAllowed ? nil : "ticket-wallet"', catalog)
        sources = {path.name: path.read_text(encoding='utf-8') for path in (ROOT / lane).glob('*.swift')}
        everything = '\n'.join(sources.values())
        self.assertEqual(len(re.findall(r'(?<!struct )\bKitHost\(id:', everything)), 1)
        self.assertEqual(everything.count('trailing: .filter'), 1)
        self.assertEqual(everything.count('session.sheet = .hubRules('), 1)
        self.assertIn('session.sheet = .hubRules(', sources['Hub.swift'])

    def test_the_sheet_titles_have_english(self):
        lane = 'CheinUI/Sources/L20Play/'
        models = read(lane + 'Models.swift')
        order = models.split('static let order = [', 1)[1].split(']', 1)[0]
        kinds = len(re.findall(r'"[^"]+"', order))
        self.assertIn('"玩法 · %d 种": "' % kinds, read(lane + 'FidAEnglish.swift'))
        games = re.findall(r'HubGame\(mode: "[^"]+", title: "([^"]+)"', models)
        self.assertEqual(len(games), 3)
        for game in games:
            self.assertIn('"%s · 规则": "' % game, read(lane + 'FidDEnglish.swift'))

    def test_a_route_never_opens_the_ticket_of_another_city(self):
        entry = read('App/MPGap/XmasHunt/XmasHuntEntry.swift')
        self.assertEqual(entry.count('XmasMapDatum.forDisplay(XmasHuntTopics.current('), 2)
        table = dict(re.findall(r'"([a-z]+-[a-z])": (9_92\d_\d01)', entry))
        topics = {route: int(topic.replace('_', '')) for route, topic in table.items()}
        # City by topic since 2026-12-13 (mini-program data/xmas-tree-hunt.js).
        order = ['sh'] + ['hk'] * 4 + ['mo'] * 3 + ['bj'] + ['sz'] * 2 + ['gz', 'cd', 'qd', 'tj', 'xa', 'sh']
        city = {9920001 + index * 100: name for index, name in enumerate(order)}
        self.assertGreater(len(topics), 10)
        self.assertEqual(len(set(topics.values())), len(topics))
        for route, topic in topics.items():
            self.assertEqual(route.split('-')[0], city[topic], route)
        catalog = json.loads(read('Resources/XmasHuntCatalog.json'))
        if any(r.get('topicId') == 9920101 for c in catalog['cities'] if c['id'] == 'sh' for r in c['routes']):
            self.assertLessEqual(set(topics), {r['id'] for c in catalog['cities'] for r in c['routes']})
        else:
            for c in catalog['cities']:
                for r in c['routes']:
                    self.assertEqual(c['id'], city[r['topicId']], r['id'])

    def test_the_list_before_the_ticket_is_the_one_the_ticket_holds(self):
        catalog = json.loads(read('Resources/XmasHuntCatalog.json'))
        routes = {r['topicId']: (c, r) for c in catalog['cities'] for r in c['routes']}
        self.assertEqual(set(routes), {9920001 + index * 100 for index in range(17)})
        city, route = routes[9920101]
        self.assertEqual((city['id'], len(route['stops'])), ('hk', 3))
        for c in catalog['cities']:
            trees = {t['id'] for t in c['trees']}
            self.assertEqual(trees, {stop for r in c['routes'] for stop in r['stops']}, c['id'])
            texts = [c['en']] + [t['en'] for t in c['trees']] + [r['en'] for r in c['routes']] + [r['start']['en'] for r in c['routes']]
            for text in texts:
                self.assertTrue(text.get('name'))
                self.assertIsNone(re.search(r'[\u4e00-\u9fff]', ' '.join(text.values())), text)
        load = func(read('App/MPGap/XmasHunt/XmasHuntEntry.swift'), 'load')
        self.assertIn('if XmasHuntTopics.isOld(remote), let own = bundled() { return own }', load)

    def test_the_desk_question_waits_for_the_closing_menu(self):
        self.assertIn('Task { await CheinSystemPopupGate.closed(); asksDesk = true }', read('App/PlayLiveStopHelp.swift'))

    def test_no_forbidden_word(self):
        self.assertNotIn('阿姨', self.xmas)

    def test_the_file_is_in_the_project(self):
        project = read('Questify.xcodeproj/project.pbxproj')
        self.assertEqual(project.count('"path" = "App/PlayLiveXmasTools.swift";'), 1)
        for ident in ['5F1A7E26C0DE1226B0000001', '5F1A7E26C0DE1226B0000002']:
            self.assertIn('\t\t\t\t"%s",\n' % ident, project)


if __name__ == '__main__':
    unittest.main()
