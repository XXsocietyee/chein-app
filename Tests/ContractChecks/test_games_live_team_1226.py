"""games-1226: the team tools of the live play page stand on the old play page's views, reads and commands."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = 'CheinUI/Sources/L19Games/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def func(source, name):
    start = source.index('func ' + name + '(')
    return source[start:source.index('\n    }\n', start)]


def struct(source, name):
    match = re.search(r'(?:struct|class) ' + name + r'\b[^\n]*\{\n', source)
    return source[match.end():source.index('\n}\n', match.end())]


class GamesLiveTeam1226(unittest.TestCase):
    def setUp(self):
        self.tools = read('App/PlayLiveTools.swift')
        self.team = read('App/PlayLiveTeamTools.swift')

    def test_the_team_row_needs_a_team_from_the_server(self):
        self.assertIn('lead.exists, !lead.members.isEmpty else { return nil }', func(self.tools, 'teamTool'))

    def test_the_team_page_is_made_of_the_old_pages_parts(self):
        page = struct(self.team, 'PlayLiveTeamPage')
        for view, home in {'PlayLeadGatherBlock': 'App/PlayExperienceView.swift', 'LeadMemberActionsSection': 'App/PlayerGapViews.swift',
                           'PlayLeadBar': 'App/MPGap/PlayRoam/PlayLeadBar.swift'}.items():
            self.assertIn(view + '(', page)
            self.assertIn('struct ' + view, read(home))
        self.assertNotIn('performLead', page)

    def test_lead_is_the_old_lead_section_for_the_player_the_server_names(self):
        self.assertIn('run.runtime?.lead?.isLeader == true else { return nil }', func(self.tools, 'leadTool'))
        page = struct(self.team, 'PlayLiveLeadPage')
        self.assertIn('PlayLeadSection(model: model)', page)
        for word in ['performLead(', 'unlockChapter(', 'releaseStation(', 'PlaySystemConfirm(']:
            self.assertNotIn(word, self.team, word)
        section = struct(read('App/PlayExperienceView.swift'), 'PlayLeadSection')
        for word in ['actionButton(context: context, .start)', 'actionButton(context: context, .arrive)', 'actionButton(context: context, .settle)',
                     'PlayLeadChapterTools(', 'LeadMemberTicketScanButton(', 'PlayLeadGroupCodePage(', 'model.leaderOutcomeUnknown',
                     '.modifier(PlaySystemConfirm(']:
            self.assertIn(word, section, word)

    def test_a_refused_command_shows_no_code(self):
        refused = func(self.team, 'refused')
        self.assertIn('case .rejected(_, let message) = issue, let line = PlayServerReason.sentence(message, locale: locale)', refused)
        self.assertNotIn('RequestReferenceRow', self.team)

    def test_no_row_and_no_sheet_owns_the_trail(self):
        gap = read('App/PlayerGapViews.swift')
        rows, page = struct(gap, 'TeamTrailRows'), struct(self.team, 'PlayLiveTrailPage')
        for source in (rows, page):
            for word in ['.onDisappear', '.task', 'TeamTrailHost()', 'TeamTrailForegroundRecorder()', '.finish(', '.end()', 'TeamTrailHosting(']:
                self.assertNotIn(word, source, word)
        self.assertIn('TeamTrailRows(host: trail)', page)
        self.assertIn('.environment(\\.teamTrailHeldByPage, true)', struct(self.team, 'PlayLiveLeadPage'))
        self.assertIn('if !heldByPage {', struct(gap, 'TeamTrailSection'))
        host = struct(gap, 'TeamTrailHost')
        for word in ['TeamTrailModel(service:', 'recorder.start()', 'recorder.stop()', 'await model.finish()']:
            self.assertIn(word, host, word)

    def test_the_run_map_page_holds_one_trail_and_the_section_shows_it(self):
        hold = struct(self.team, 'TeamTrailRunMap')
        for word in ['.environment(\\.teamTrailOnPage, trail)', 'closed: { [trail] in trail.end() }', '.modifier(TeamTrailHosting(host: trail))',
                     '.onChange(of: trail.shownTeams, initial: true) { _, shown in teams = shown }',
                     'model.gameplayMode == .cityOrientation, case .activity(let id) = model.scope']:
            self.assertIn(word, hold, word)
        for word in ['.sync', '.tick(', 'consent(', '.onDisappear']:
            self.assertNotIn(word, hold, word)
        gap = read('App/PlayerGapViews.swift')
        held = struct(gap, 'TeamTrailSection').split('if let pageTrail {', 1)[1].split('} else {', 1)[0]
        self.assertEqual(held.strip(), 'TeamTrailRows(host: pageTrail)')
        self.assertIn('guard !left, let model, model.canRun else { return [] }', struct(gap, 'TeamTrailHost'))

    def test_leaving_the_run_ends_the_trail(self):
        visit, mark = struct(self.team, 'PlayLiveTeamVisit'), struct(self.team, 'PlayLiveVisitMark')
        self.assertIn('@State private var trail = TeamTrailHost()', visit)
        self.assertIn('.modifier(TeamTrailHosting(host: trail))', visit)
        self.assertIn('trail.end()', visit.split('closed: {', 1)[1])
        self.assertIn('coordinator.closed()', mark.split('static func dismantleUIView', 1)[1])
        self.assertNotIn('.onDisappear', self.team)
        end = func(read('App/PlayerGapViews.swift'), 'end')
        self.assertIn('visit?.cancel()', end)
        self.assertIn('finish()', end)

    def test_the_trail_row_needs_the_servers_yes_and_the_question_is_unchanged(self):
        self.assertIn('trail.state.available else { return nil }', func(self.tools, 'trailTool'))
        question = read('App/PlayerGapViews.swift').split('private func consentSheet', 1)[1].split('\n// MARK: club lead', 1)[0]
        for word in ['Toggle("playerGap.trail.share", isOn: $share)', 'if choice, await !UsageConsentLocationGate.ensure() { return }',
                     'await model.consent(choice)', 'Text("playerGap.trail.confirm")']:
            self.assertIn(word, question, word)

    def test_the_run_reads_the_team_as_the_play_page_does(self):
        reads, old = struct(self.team, 'PlayLiveTeamVisit'), read('App/PlayExperienceView.swift')
        for word in ['.task(id: model.interactionContext) { await model.probeLead(context: model.interactionContext) }',
                     '.modifier(PlayLeadProgressPollingModifier(model: model, context: model.interactionContext))']:
            self.assertIn(word, reads)
            self.assertIn(word, old)

    def test_the_run_host_stands_behind_the_page_not_in_the_list_or_the_sheet(self):
        root = read(PACKAGE + 'L19Root.swift')
        self.assertIn('.background { L19LiveRunHost() }', root.split('.modifier(L19ScenePhaseResume())', 1)[1].split('case "monopoly"', 1)[0])
        self.assertNotIn('L19LiveRunHost', read(PACKAGE + 'L19LivePlay.swift'))
        sheet = struct(read(PACKAGE + 'L19LiveTools.swift'), 'L19LiveToolsSheet')
        self.assertNotIn('RunHost', sheet)
        self.assertIn('base.l19RunHost(scope: scope)', read('App/CheinUsageLive.swift'))
        held = read(PACKAGE + 'L19LiveTools.swift').split('var heldRun: L19PlayScope? {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('read.availability == .active', held)


if __name__ == '__main__':
    unittest.main()
