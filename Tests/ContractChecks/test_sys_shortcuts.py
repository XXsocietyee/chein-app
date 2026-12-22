"""sys-shortcuts (12-22): Siri / Shortcuts intents and the Control Center controls open existing native pages.

- every intent and control maps to a page id that a CheinUI lane registers (`CheinUI/Sources/*/pages.txt`);
- the phrase catalog has zh-Hans and en for every phrase, each with the app name, and nothing about buying;
- 我的队伍 never says, shows or returns a position, a distance or a teammate's name;
- the 我的票 control keeps its kind identifier and stored raw value, so placed controls keep working.
"""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
INTENTS = 'App/QuestAppIntents.swift'
CONTROL_INTENT = 'Core/QuestWidgetControlIntent.swift'
CONTROLS = 'LiveActivityWidget/QuestControlWidgets.swift'
CATALOG = 'Resources/AppShortcuts.xcstrings'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def registered_pages():
    pages = set()
    for path in (ROOT / 'CheinUI/Sources').glob('*/pages.txt'):
        pages.update(line.strip() for line in path.read_text(encoding='utf-8').splitlines() if line.strip())
    return pages


def block(source, start):
    """The text from `start` to its matching closing brace."""
    i = source.index(start)
    depth, j = 0, source.index('{', i)
    for k in range(j, len(source)):
        if source[k] == '{':
            depth += 1
        elif source[k] == '}':
            depth -= 1
            if depth == 0:
                return source[i:k + 1]
    raise AssertionError('unbalanced block: ' + start)


def page_ids(source, start):
    return re.findall(r'case [^:]+: return "([a-z0-9-]+)"', block(source, start))


def shortcut_phrases(source):
    provider = block(source, 'struct QuestAppShortcuts')
    phrases = []
    for group in re.findall(r'phrases: \[(.*?)\]', provider, re.S):
        phrases += [p.replace('\\(.applicationName)', '${applicationName}') for p in re.findall(r'"((?:[^"\\]|\\.)*)"', group)]
    return phrases


class SysShortcutsTests(unittest.TestCase):
    def test_every_intent_opens_a_registered_page(self):
        ids = page_ids(read(INTENTS), 'var pageID: String')
        self.assertEqual(ids, ['roam', 'participation-list', 'roam-passport', 'ticket-wallet', 'my-teams', 'play-session'])
        pages = registered_pages()
        for page in ids:
            self.assertIn(page, pages, page)

    def test_every_control_opens_a_registered_page(self):
        ids = page_ids(read(CONTROL_INTENT), 'public var pageID: String')
        self.assertEqual(ids, ['roam', 'ticket-wallet'])
        for page in ids:
            self.assertIn(page, registered_pages(), page)

    def test_intents_no_longer_park_old_paths_on_the_tap_router(self):
        source = read(INTENTS)
        self.assertNotIn('MPNotificationTapRouter.shared.open', source)
        self.assertNotIn('handler(route.pagePath)', read(CONTROL_INTENT))

    def test_five_shortcuts_each_with_a_short_title_and_symbol(self):
        provider = block(read(INTENTS), 'struct QuestAppShortcuts')
        intents = re.findall(r'AppShortcut\(intent: (\w+)\(\)', provider)
        self.assertEqual(intents, ['StartRoamIntent', 'ContinueStoryIntent', 'OpenPassportIntent',
                                   'OpenMyTicketsIntent', 'WhereIsMyTeamIntent'])
        self.assertEqual(len(re.findall(r'shortTitle: "appIntent\.\w+\.short", systemImageName: "[a-z0-9.]+"', provider)), 5)

    def test_phrase_catalog_has_both_languages_for_every_phrase(self):
        catalog = json.loads(read(CATALOG))['strings']
        phrases = shortcut_phrases(read(INTENTS))
        self.assertEqual(len(phrases), len(set(phrases)))
        self.assertEqual(set(phrases), set(catalog), 'catalog and Swift phrases differ')
        for phrase in phrases:
            self.assertIn('${applicationName}', phrase)
            for lang in ('en', 'zh-Hans'):
                unit = catalog[phrase]['localizations'][lang]['stringUnit']
                self.assertEqual(unit['state'], 'translated', (phrase, lang))
                self.assertIn('${applicationName}', unit['value'], (phrase, lang))

    def test_nothing_about_buying(self):
        catalog = json.loads(read(CATALOG))['strings']
        text = ' '.join(catalog) + ' ' + ' '.join(
            entry['localizations'][lang]['stringUnit']['value'] for entry in catalog.values() for lang in ('en', 'zh-Hans'))
        for word in ('buy', 'purchase', 'pay', 'order', '购买', '买', '支付', '下单'):
            self.assertNotIn(word, text.lower(), word)

    def test_where_is_my_team_never_returns_a_position_or_a_name(self):
        source = read(INTENTS)
        intent = block(source, 'struct WhereIsMyTeamIntent')
        self.assertIn('some IntentResult', intent)
        self.assertIn('return .result()', intent)
        for banned in ('dialog', 'ProvidesDialog', 'ReturnsValue', 'ShowsSnippetView', 'value:', 'distance',
                       'latitude', 'longitude', 'coordinate', 'location', 'nickname', 'name'):
            self.assertNotIn(banned, intent.replace('applicationName', ''), banned)
        route = block(source, 'enum QuestAppIntentPage')
        self.assertIn('return scope.fields', route)
        self.assertNotIn('teamId', route)

    def test_team_page_falls_back_to_my_teams(self):
        route = block(read(INTENTS), 'static func teamPage(running: PlaySessionScope?)')
        self.assertIn('guard let running, running.isValid else { return .teams }', route)
        self.assertIn('return .runningTeam(running)', route)

    def test_tickets_control_keeps_its_kind_and_stored_value(self):
        controls = read(CONTROLS)
        self.assertIn('struct QuestCheckInControl: ControlWidget', controls)
        self.assertIn('static let kind = "QuestCheckInControl"', controls)
        self.assertIn('QuestControlRouteIntent(route: .checkIn)', controls)
        self.assertIn('Label("widget.control.tickets", systemImage: "ticket")', controls)
        self.assertNotIn('widget.control.checkIn', controls)
        intent = read(CONTROL_INTENT)
        self.assertIn('    case checkIn\n', intent)
        self.assertNotIn('case checkIn =', intent)


if __name__ == '__main__':
    unittest.main()
