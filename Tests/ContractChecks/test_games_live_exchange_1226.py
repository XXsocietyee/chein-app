"""games-1226: exchange, shared plans, character and contact on the live play page host the app's existing views.

A row stands only when the server's answer names what its page shows, and no new write is offered.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def func(source, name):
    start = source.index('func ' + name + '(')
    return source[start:source.index('\n    }\n', start)]


def struct(source, name):
    start = source.index('struct ' + name)
    return source[start:source.index('\n}\n', start)]


class GamesLiveExchange1226(unittest.TestCase):
    def setUp(self):
        self.tools = read('App/PlayLiveTools.swift')
        self.exchange = read('App/PlayLiveExchangeTools.swift')

    def test_the_answers_are_read_again_with_each_read_of_the_play(self):
        look = func(self.tools, 'look')
        self.assertLess(look.index('looked = context'), look.index('exchange.look(session: session, scope: scope, snapshot: snapshot)'))

    def test_no_command_of_its_own(self):
        for word in ['postJSON', 'game/session/command', 'URLRequest', '"api/']:
            self.assertNotIn(word, self.exchange, word)

    def test_exchange_is_the_team_view_with_its_host(self):
        page = struct(self.exchange, 'PlayLiveTradePage')
        self.assertIn('PlayTeamBackpackSections(page: page, imageReader: imageReader)', page)
        self.assertIn('.modifier(PlayTeamBackpackHost(page: page))', page)
        self.assertIn('struct PlayTeamBackpackSections', read('App/PlayTeamBackpackView.swift'))
        self.assertIn('guard run.exchange.hasTrade else { return nil }', func(self.exchange, 'tradeTool'))
        self.assertIn('!trade.tradeTargets.isEmpty || !trade.tradeRows.isEmpty', self.exchange)

    def test_plans_are_the_lifecycle_view_on_the_session_coordinator(self):
        page = struct(self.exchange, 'PlayLiveSharedPlansPage')
        self.assertIn('PlaySharedPlanLifecycleView(model: flow).id(visit)', page)
        self.assertIn('struct PlaySharedPlanLifecycleView', read('App/PlaySharedPlanLifecycleView.swift'))
        self.assertIn('session?.playSharedPlanLifecycle(activityID: activityID, presentationCurrent:', func(self.exchange, 'plansPage'))
        self.assertIn('guard run.exchange.hasPlans else { return nil }', func(self.exchange, 'plansTool'))
        self.assertIn('"WORLD_SHARED"', self.exchange)
        # Leaving the page or the app ends the visit before the coordinator can answer to a hidden page.
        self.assertIn('.onDisappear { end() }', page)
        self.assertIn('flow?.suspend()', page)

    def test_character_is_the_card_view_and_keeps_its_card(self):
        self.assertIn('CharacterCardReadbackView(session: session, model: card)', struct(self.exchange, 'PlayLiveCharacterPage'))
        self.assertIn('@State private var card: CharacterCardReadback', self.exchange)
        self.assertIn('struct CharacterCardReadbackView', read('App/CharacterCardReadbackView.swift'))
        tool = func(self.exchange, 'characterTool')
        self.assertIn('!PlayJournal.attributes(in: snapshot).isEmpty', tool)
        self.assertIn('Self.characterCard(session, run) != nil else { return nil }', tool)

    def test_contact_is_the_row_of_the_old_tools_sheet(self):
        old = read('App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift')
        self.assertIn('if let contact { PlayToolsContactSection(contact: contact) }', old)
        self.assertEqual(old.count('URL(string: "tel:" + digits)'), 1)
        self.assertIn('PlayResolvedConfirmSheet(', struct(old, 'PlayToolsContactSection'))
        self.assertIn('PlayToolsContactSection(contact: contact)', struct(self.exchange, 'PlayLiveContactPage'))
        self.assertIn('guard let contact = run.exchange.contact else { return nil }', func(self.exchange, 'contactTool'))
        self.assertIn('PlayContact.read(client: client, scope: gap.scope, currentNodeID: stop)', self.exchange)

    def test_the_number_is_not_shown_or_logged(self):
        self.assertEqual(self.exchange.count('.phone'), 1)
        self.assertIn('$0.phone.contains(where: \\.isNumber)', self.exchange)
        for word in ['print(', 'Logger', 'os_log', 'NSLog', 'recordUsage', '"tel:']:
            self.assertNotIn(word, self.exchange, word)


if __name__ == '__main__':
    unittest.main()
