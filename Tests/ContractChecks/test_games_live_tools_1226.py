"""games-1226: the tools menu of the live play page hosts the app's existing views.

A tool never has a second version of its view, stands in the menu only when the server or the run says it exists, and
the wrapper that reports usage passes both adapter functions through.
"""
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


class GamesLiveTools1226(unittest.TestCase):
    def setUp(self):
        self.tools = read('App/PlayLiveTools.swift')

    def test_each_tool_is_hosted_from_its_existing_view(self):
        hosted = {'cluesPage': ('PlayClueDrawer', 'App/PlayInPlayTools.swift'),
                  'teamBackpackPage': ('PlayTeamBackpackView', 'App/PlayTeamBackpackView.swift'),
                  'recordPage': ('PlayThemeRecordsView', 'App/PlayThemeRecordsView.swift'),
                  'leaderboardPage': ('PlayCompanionBoardView', 'App/MPGap/PlayRoam/PlayCompanionBoardView.swift')}
        for page, (view, home) in hosted.items():
            self.assertIn(view + '(', func(self.tools, page), page)
            self.assertIn('struct ' + view, read(home), view)
            self.assertNotIn('struct ' + view, self.tools, view)
        self.assertIn('PlayLiveBackpackPage(', func(self.tools, 'backpackPage'))
        wrapper = self.tools.split('private struct PlayLiveBackpackPage: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('PlayThemeBackpackView(model: model, externalGamesEnabled: ExternalGameSessionRead.externalGamesOpen(', wrapper)

    def test_the_session_factories_and_run_values_are_those_of_the_play_page(self):
        page = read('App/SessionPlayRuntimeView.swift')
        for word in ['PlayThemeAuxiliaryStore()', 'session.playThemeAuxiliaryProvider', 'session.playTeamBackpack(activityID:',
                     'OrientScoreBoardRead.make(session: session)', 'PlayThemeReplayBridge.binding(session: session, scope:',
                     'PlayRuntimeGapBridge.binding(session: session, scope:', '.environment(\\.playThemeReplay,',
                     '.environment(\\.playRuntimeGap,', '.environment(\\.nativePlatformRuntime, session.nativePlatformRuntime)']:
            self.assertIn(word, page, word)
            self.assertIn(word, self.tools, word)

    def test_a_tool_stands_only_when_it_exists(self):
        self.assertIn('guard !clues.isEmpty || !evidence.isEmpty else { return nil }', func(self.tools, 'cluesTool'))
        self.assertIn('bag.sessionID != nil else { return nil }', func(self.tools, 'backpackTool'))
        self.assertIn('guard run.hasTeamBackpack else { return nil }', func(self.tools, 'teamBackpackTool'))
        self.assertIn('records.isAvailable, !records.rows.isEmpty else { return nil }', func(self.tools, 'recordTool'))
        self.assertIn('guard run.hasBoard else { return nil }', func(self.tools, 'leaderboardTool'))
        self.assertIn('run.clockRead', func(self.tools, 'runTool'))
        self.assertIn('(snapshot.result.teamID ?? 0) > 0', func(self.tools, 'look'))

    def test_every_tool_has_a_row_and_a_page(self):
        ids = re.findall(r'^    case (\w+)$', read(PACKAGE + 'L19LiveTools.swift').split('enum L19LiveToolID', 1)[1].split('\n}\n', 1)[0], re.M)
        self.assertTrue(ids)
        page = func(self.tools, 'page')
        tools = self.tools + read('App/PlayLiveStoryTools.swift') + read('App/PlayLiveExchangeTools.swift') + read('App/PlayLiveWalk.swift')
        for name in ids:
            self.assertIn('L19LiveTool(id: .%s,' % name, tools, name)
            self.assertIn('case .%s: page = ' % name, page, name)

    def test_pause_asks_first_and_uses_the_coordinator(self):
        page = self.tools.split('struct PlayLiveRunPage: View {', 1)[1]
        self.assertIn('Button { asking = true } label: { words(PlayLiveRunWords.action(phase)) }', page)
        self.assertEqual(page.count('{ pause() }'), 1)
        self.assertIn('.alert(', page)
        self.assertIn('await model.pauseRun(now:', page)
        self.assertIn('model.startRun(now:', page)
        self.assertIn('PlayLiveRunWords.trouble(model)', page)
        for zh in ['暂停这一局', '继续这一局', '计时停下，进度保留', '计时从暂停处接着走']:
            self.assertIn(zh, read('proto/pages/gameplay/play-session.js'))
            self.assertIn('zh: "%s"' % zh, self.tools)

    def test_the_button_needs_a_tool_and_closing_reads_again(self):
        bar = read(PACKAGE + 'L19LivePlayParts.swift').split('struct L19LiveTopBar: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('private var hasTools: Bool { !L19LiveTools.tools(scope, registration: registration).isEmpty }', bar)
        self.assertIn('showsTrailing: hasTools', bar)
        self.assertIn('if hasTools { L19LiveToolsButton(open: openTools) }', bar)
        self.assertIn('title: read.title, closed: toolsClosed))', read(PACKAGE + 'L19LivePlay.swift'))
        self.assertIn('.sheet(isPresented: $isPresented, onDismiss: gone)', read(PACKAGE + 'L19LiveTools.swift'))

    def test_a_task_opens_its_stop_after_the_sheet_has_gone(self):
        wrapper = self.tools.split('private struct PlayLiveBackpackPage: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('openStop: openStop, imageReader: imageReader, tab: tab,', wrapper)
        # The page carries the name of the row that opened it.
        self.assertIn('tab == .game ? "playx.backpack.tab.game"', wrapper)
        self.assertIn('imageReader: session.journeyNarrativeImageReader', func(self.tools, 'backpackPage'))
        sheet = read(PACKAGE + 'L19LiveTools.swift')
        self.assertIn('nextStop = stop\n                    isPresented = false', sheet)
        self.assertIn('closed(stop)', func(sheet, 'gone'))
        closed = func(read(PACKAGE + 'L19LivePlay.swift'), 'toolsClosed')
        self.assertIn('guard let stop else { return stopClosed() }', closed)
        self.assertIn('model.openLiveStop(stop)', closed)

    def test_leaving_says_saved_only_when_the_clock_was_saved(self):
        save = func(read('App/CheinDataL19GamesLive.swift'), 'l19SaveAndExit')
        running = save.index('guard runtime.clock.phase == .running else { return true }')
        managed = save.index('guard runtime.canManageRun else { return false }')
        self.assertLess(running, managed)
        self.assertLess(managed, save.index('await runtime.pauseRun('))
        self.assertIn('return runtime.clock.phase != .running && !runtime.remoteRunSaveFailed', save)

    def test_the_usage_wrapper_passes_the_tools_through(self):
        wrapper = read('App/CheinUsageLive.swift')
        self.assertIn('base.l19Tools(scope: scope)', wrapper)
        self.assertIn('base.l19ToolPage(scope: scope, tool: tool)', wrapper)


if __name__ == '__main__':
    unittest.main()
