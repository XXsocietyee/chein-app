"""games-1226 S: hints, report and a refused arrival on the live stop sheet of a plain stop (source checks)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REQUIREMENTS = ('l19OffersHelp', 'l19StopHelp', 'l19RefusedArrival', 'l19ReportIssue')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def sheet():
    return read('CheinUI/Sources/L19Games/L19LivePlay.swift').split('struct L19LiveStopSheet: View {', 1)[1].split('\nstruct L19LiveKitSheet', 1)[0]


class LiveStopHelpTests(unittest.TestCase):
    def test_every_requirement_has_a_default_and_reaches_the_live_data(self):
        protocol, rest = read('CheinUI/Sources/L19Games/L19GamesData.swift').split('public protocol L19GamesData', 1)[1].split('\n}\n', 1)
        defaults = rest.split('extension L19GamesData {', 1)[1]
        live = read('App/CheinDataL19GamesLive.swift').split('final class L19GamesLive', 1)[1].split('final class L19TeamPanelLive', 1)[0]
        # L19GamesUsage wraps the live data: a requirement it does not answer falls back to the default in the app.
        usage = read('App/PlayLiveStopHelp.swift').split('extension L19GamesUsage {', 1)[1].split('\n}\n', 1)[0]
        for name in REQUIREMENTS:
            for where in (protocol, defaults, live, usage):
                self.assertEqual(where.count('func ' + name + '('), 1, name)

    def test_only_existing_views_are_hosted_and_nothing_is_requested_here(self):
        source = read('App/PlayLiveStopHelp.swift')
        for view in ('PlayHelpLadderPanel(model:', 'PlayReportIssueSheet(client:', 'PlayArrivalFailureSection(failure:',
                     'PlayGuardAppealSection(scope:', '.playGuardAppealHost(', 'teamPoolHint(topicID:'):
            self.assertIn(view, source)
        self.assertNotIn('api/', source)
        self.assertNotIn('URLRequest', source)

    def test_loaders_sit_on_views_that_are_always_drawn(self):
        source = read('App/PlayLiveStopHelp.swift')
        self.assertNotIn('Group {', source)
        self.assertRegex(source, r'\n        \}\n        \.task\(id: stop\.runtime\.interactionContext\)')
        self.assertIn('host.flow = saved', source)
        self.assertIn('.task(id: model.livePlay) { await readHelpOffer() }', sheet())

    def test_hints_only_when_the_server_offers_them(self):
        self.assertIn('return help?.enabled == true', read('App/PlayLiveStopHelp.swift'))
        body = sheet()
        self.assertIn('let offersHints = helpOffered && !station.done && !station.locked && !station.closed', body)
        self.assertIn('if offersHints || offersReport {', body)

    def test_the_play_is_read_again_after_a_change(self):
        body = sheet()
        self.assertIn('onDismiss: extraClosed', body)
        self.assertIn('changed: { runChanged = true }', body)
        closed = body.split('private func extraClosed() {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('readAgain()', closed)
        self.assertIn('if skipped { changed(); close() }', read('App/PlayLiveStopHelp.swift'))

    def test_new_words_are_in_both_languages(self):
        words = dict(re.findall(r'CheinCopy\(zh: "([^"]+)", en: "([^"]+)"\)', sheet()))
        self.assertEqual(words['提示'], 'Hints')
        self.assertEqual(words['报告问题'], 'Report a problem')
        self.assertTrue(words['到达本站后再试，或使用现场的码'])

    def test_the_new_file_is_in_the_project_once(self):
        project = read('Questify.xcodeproj/project.pbxproj')
        ref = re.search(r'"([0-9A-F]{24})" = \{\n\t\t\t"isa" = "PBXFileReference";\n[^}]*"App/PlayLiveStopHelp\.swift"', project).group(1)
        build = re.search(r'"([0-9A-F]{24})" = \{\n\t\t\t"isa" = "PBXBuildFile";\n\t\t\t"fileRef" = "%s"' % ref, project).group(1)
        self.assertEqual(project.count('"%s",\n' % ref), 1)
        self.assertEqual(project.count('"%s",\n' % build), 1)


if __name__ == '__main__':
    unittest.main()
