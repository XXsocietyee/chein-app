"""City Orienteering in the app (docs/games/GAME-HOST-1222.md, "The channel button"): the owner's page fills the screen,
unchanged, with one button of the app over it. Source contracts only; they do not compile Swift."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SHELL = 'CheinUI/Sources/L19Games/L19GameShell.swift'
BUTTON = 'CheinUI/Sources/L19Games/L19CityChannelButton.swift'
KEEPER = 'CheinUI/Sources/L19Games/L19GameKeeper.swift'
ROUTE = 'CheinUI/Sources/CheinRoute/CheinCityShell.swift'


def code(path):
    return re.sub(r'//[^\n]*', '', (ROOT / path).read_text())


def body(text, start):
    """The brace block that follows `start` in `text`."""
    at = text.index(start)
    open_at = text.index('{', at)
    depth = 0
    for i in range(open_at, len(text)):
        if text[i] == '{':
            depth += 1
        elif text[i] == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:i + 1]
    raise AssertionError('unclosed block after ' + start)


class CityShell(unittest.TestCase):
    def test_no_switcher_and_no_side_screens(self):
        # owner, 12-22: no 消息 / 故事 / 宠物 control, no swipe screens, no messages screen in the game
        self.assertFalse((ROOT / 'CheinUI/Sources/L19Games/L19CityPager.swift').exists())
        for path in (ROOT / 'CheinUI/Sources/L19Games').glob('L19*.swift'):
            text = re.sub(r'//[^\n]*', '', path.read_text())
            for word in ['UIPageViewController', 'L19CityPager', 'L19StoryEdge', 'visit.show(']:
                self.assertNotIn(word, text, path.name)
        for word in ['Slots', 'func fill(', 'case messages', 'storyEdgeSwipe']:
            self.assertNotIn(word, code(ROUTE))
        # the pet has its own button inside the game: the app shows no second one
        self.assertNotIn('L19CityPetScreen(', code(SHELL) + code(BUTTON))

    def test_the_button_is_there_only_while_the_channel_is(self):
        corner = body(code(BUTTON), 'struct L19CityCorner: View')
        self.assertRegex(corner, r'if play\.available \{[\s\S]*L19CityChannelButton\([\s\S]*\} else if showsTeam \{\s*L19TeamPanelOverlay\(\)')
        self.assertIn('L19CityPlayRules.badge(', code(BUTTON))
        # signed-in visits only; a real play keeps its own 队伍 button
        host = body(code(SHELL), 'private var hostsChannel: Bool')
        self.assertIn('sessionPage != nil && CheinCityShellRules.hosts(model.pageID)', host)
        self.assertNotIn('play-session', body(code(ROUTE), 'public static func hosts('))
        game = body(code(SHELL), 'private var game: some View')
        self.assertRegex(game, r'if hostsChannel, L19CityCornerRules\.draws\(hasTeam: hasTeam, available: cityPlay\.available, playSwitch: cityPlay\.playSwitch\) \{\s*L19CityCorner\(pageID: model\.pageID, showsTeam: hasTeam\)\s*\} else if hasTeam \{\s*L19TeamPanelOverlay\(\)')
        # while the switch is unknown the corner (and its visit mark, which reads the switch again) stays without a team
        rules = body(code(BUTTON), 'enum L19CityCornerRules')
        self.assertIn('hasTeam || available || playSwitch == .unknown', rules)
        # no 队伍 button without a team: a play scope with the live provider, or the review app's sample team
        team = body(code(SHELL), 'private var hasTeam: Bool')
        self.assertIn('L19PlayScope.from(params: model.routeParams) != nil', team)
        self.assertIn('L19TeamPanelInfo.current(state: model.state).team != nil', team)
        # the start page never shows the 队伍 button, with or without samples; the channel button is not affected
        self.assertLess(team.index('if model.pageID == "orient-world" { return false }'), team.index('CheinData.samplesAllowed'))

    def test_the_channel_is_a_full_page_that_pauses_the_game(self):
        button = code(BUTTON)
        self.assertIn('.fullScreenCover(isPresented: $open, onDismiss: closed, content: page)', button)
        page = body(button, 'private var page: some View')
        self.assertIn('.cheinHoldsCityGame(while: true)', page)
        # a page of another module comes in through the hook; a routed frame page would be a second app frame with a tab bar
        self.assertIn('CheinCityShell.shared.channelPage', page)
        self.assertNotIn('CheinRoute', page)
        self.assertIn('.onChange(of: city.held) { runGame() }', code(SHELL))
        run = body(code(SHELL), 'private func runGame()')
        self.assertRegex(run, r'if city\.held \{\s*L19GameKeeper\.shared\.cover\(\)\s*\} else \{\s*L19GameKeeper\.shared\.uncover\(\)')
        cover = body(code(KEEPER), 'func cover()')
        self.assertIn('hide(entry.web)', cover)
        self.assertIn('pause(entry.web)', cover)
        uncover = body(code(KEEPER), 'func uncover()')
        self.assertIn('goOn(entry.web)', uncover)
        self.assertIn('L19GamePause.resumeCall', body(code(KEEPER), 'private func goOn('))
        self.assertIn('show(entry.web)', uncover)

    def test_the_game_is_never_rebuilt_for_the_channel(self):
        # the web view's identity and its place in the view tree do not depend on the channel
        game = body(code(SHELL), 'private var game: some View')
        self.assertIn('.id(model.pageID + ":" + (monopolyNav ?? "") + ":\\(model.webReloadTick)")', game)
        before = game[:game.index('L19WebBox(')]
        for word in ['city.', 'held', 'hostsChannel', 'available']:
            self.assertNotIn(word, before)

    def test_loading_is_one_white_spinner_after_half_a_second(self):
        # GAME-HOST-1222 loading (HBO Max, Matter): the system spinner on black, after 0.5 s, gone once the page loaded
        loading = code('CheinUI/Sources/L19Games/L19GameLoading.swift')
        for word in ['static let delay: Duration = .milliseconds(500)', 'ProgressView()', '.tint(.white)',
                     '.allowsHitTesting(false)', 'try? await Task.sleep(for: Self.delay)',
                     'AccessibilityNotification.Announcement(Self.spoken.text(lang)).post()',
                     'static let spoken = CheinCopy(zh: "加载中", en: "Loading")']:
            self.assertIn(word, loading)
        self.assertNotIn('Text(Self.spoken', loading.replace('accessibilityLabel(Text(Self.spoken', ''))
        shell = code(SHELL)
        game = body(shell, 'private var game: some View')
        self.assertIn('onDrawn: { drawnBox = box }', game)
        self.assertRegex(game, r'if drawnBox != box \{\s*L19GameLoading\(\)\s*\.id\(box\)')
        finish = body(shell, 'func webView(_ webView: WKWebView, didFinish')
        self.assertIn('finished = true', finish)
        self.assertIn('drawn()', finish)
        # a continued game is already drawn: both platforms say so when they hand the paused web view back
        self.assertEqual(shell.count('context.coordinator.drawnIfFinished()'), 2)
        self.assertEqual(shell.count('relay.drawn = onDrawn'), 2)

    def test_every_holder_lets_go_for_itself(self):
        hold = body(code(ROUTE), 'struct CheinCityHold: ViewModifier')
        self.assertIn('.onDisappear { CheinCityShell.shared.hold(false, by: holder) }', hold)
        self.assertIn('.onAppear { CheinCityShell.shared.hold(on, by: holder) }', hold)

    def test_the_full_page_does_not_count_as_leaving_the_game(self):
        # the server ends a player's open invites when they leave, and the page covers the button
        ios = body(code(BUTTON), 'private struct L19CityVisitMark: UIViewRepresentable')
        self.assertIn('gameOpened(pageID: pageID)', body(ios, 'func makeUIView('))
        self.assertIn('gameClosed()', body(ios, 'static func dismantleUIView('))
        self.assertNotIn('gameClosed', body(code(BUTTON), 'struct L19CityChannelButton: View'))
        # the mark lives on the corner, also while no channel button is shown: an unknown switch is read again
        corner = body(code(BUTTON), 'struct L19CityCorner: View')
        self.assertLess(corner.index('L19CityVisitMark(pageID: pageID)'), corner.index('if play.available'))
        self.assertNotIn('L19CityVisitMark', body(code(BUTTON), 'struct L19CityChannelButton: View'))

    def test_the_frame_is_the_approved_one(self):
        # proto/pages/core/zz-games.js and dist/index.html `.gm-back`: the game fills the screen, one round back button over it
        shell = code(SHELL)
        inset = body(shell, 'private var barInset: CGFloat')
        self.assertIn('model.pageID == "city-fog" || model.pageID == "monopoly" ? CheinHit.minimum + CheinRadius.s : 0', inset)
        self.assertEqual(shell.count('.padding(.top, barInset)'), 1)
        self.assertIn('web.scrollView.topEdgeEffect.isHidden = true', shell)
        frame = body(shell, 'private var frame: some View')
        self.assertIn('floats: floatsBack, gameHasBack: orientGame && gameBack.now.ownBack && !gaveUp', frame)
        # a bar over the game takes the taps of the game's own first row
        self.assertIn('.toolbar(floatsBack ? .hidden : .automatic, for: .navigationBar)', frame)
        close = body(code('CheinUI/Sources/L19Games/L19Chrome.swift'), 'struct L19RunClose: ViewModifier')
        back = body(close, 'private var floatingBack: some View')
        for word in ['if running, floats, !gameHasBack', 'CheinPaperGlassStyle()', '.padding(.leading, 12)', '.padding(.top, 56)']:
            self.assertIn(word, back)
        # the system's back swipe would close the game when a map is dragged
        self.assertIn('.navigationBarBackButtonHidden(running)', close)

    def test_one_back_arrow_at_a_time(self):
        # the names the page script looks for exist in the owner's game; the script only reads the page
        helper = code('CheinUI/Sources/L19Games/L19GameBack.swift')
        game = (ROOT / 'proto/games/world/index.html').read_text()
        self.assertIn("querySelectorAll('.tophd>.cb')", helper)
        self.assertIn("class: 'cb ' + (cls || ''), onclick: on, 'aria-label': label", game)
        arrows = re.findall(r"circleBtn\('back'", game)
        rows = re.findall(r"h\('div', \{class: 'tophd(?: static)?'\}, circleBtn\('back'", game)
        self.assertGreater(len(rows), 5)
        self.assertEqual(len(arrows), len(rows), 'a back arrow of the game outside its first row')
        self.assertIn("getElementById('side')", helper)
        self.assertIn("side.classList.toggle('open')", game)
        # the game hides its panel inside the app, so 'open' alone would hide the channel button for nothing
        self.assertIn('html.embedded .side,', game)
        self.assertIn('s.offsetHeight>0', helper)
        # the game's sheets and its chapter covers: the app's round button goes while one is open (QA-348, QA-418)
        self.assertIn("querySelector('.shw.on,.pvpop.on,.sheetw,.gate.on')", helper)
        for word in ["h('div', {class: 'shw'})", "w.classList.add('on')", "{class: 'pvpop', role: 'dialog'", "wrap.classList.add('on')",
                     "wrap.classList.remove('on')", "w.classList.remove('on'); w.classList.add('out')", "h('div', {class: 'sheetw'})",
                     "h('section', {class: 'gate gate--' + cls})", "el.classList.add('on')", ".gate.on{opacity:1}"]:
            self.assertIn(word, game)
        self.assertRegex(game, r'\.sidebtn\{display:none;position:fixed;right:12px;bottom:calc\(96px \+ env\(safe-area-inset-bottom,0px\)\);width:46px;height:46px')
        for word in ['.click(', 'innerHTML', 'style.', '.remove(', 'classList.add', 'classList.toggle', 'appendChild']:
            self.assertNotIn(word, helper)
        shell = code(SHELL)
        self.assertEqual(shell.count('L19GameBackRelay.attach('), 2)
        self.assertEqual(shell.count('L19GameBackRelay.detach('), 2)
        self.assertEqual(shell.count('L19GameBackRelay.continued('), 2)

    def test_the_games_own_round_button_is_hidden_from_the_app_side(self):
        # owner, 12-24: ◐ is hidden in the app; the file itself is pinned by test_owner_games_untouched.py
        tidy = code('CheinUI/Sources/L19Games/L19GameTidy.swift')
        self.assertIn('static let hidden = ".sidebtn,', tidy)
        self.assertIn("s.textContent='\\(hidden){display:none!important}'", tidy)
        # one display rule, nothing else: no text, no listener
        self.assertEqual(tidy.count('display:none'), 1)
        for word in ['innerHTML', 'addEventListener', '.remove(', 'querySelector', 'classList']:
            self.assertNotIn(word, tidy)
        game = (ROOT / 'proto/games/world/index.html').read_text()
        # the only button with this class is ◐, and its panel is hidden inside the app anyway
        self.assertEqual(game.count("{class: 'sidebtn'"), 1)
        self.assertRegex(game, r"class: 'sidebtn', 'aria-label': '外观与章节', text: '◐', onclick: e => \{ e\.stopPropagation\(\); side\.classList\.toggle\('open'\)")
        self.assertRegex(game, r'html\.embedded \.side,[^{]*\{display:none!important\}')
        # added next to the back script, so on orienteering, orient-world and the world game of a play, never on the other games
        attach = body(code('CheinUI/Sources/L19Games/L19GameBack.swift'), 'static func attach(')
        self.assertLess(attach.index('guard L19GameBack.applies(pageID: pageID)'), attach.index('source: L19GameTidy.shim, injectionTime: .atDocumentStart, forMainFrameOnly: true'))
        applies = body(code('CheinUI/Sources/L19Games/L19GameBack.swift'), 'static func applies(')
        for page in ['"play-session"', '"orienteering"', '"orient-world"']:
            self.assertIn(page, applies)
        self.assertNotIn('monopoly', applies)
        self.assertNotIn('city-fog', applies)

    def test_the_player_number_and_the_makers_gallery_are_hidden_from_the_app_side(self):
        # owner, 12-25 (QA-500): the number is worked out from the theme's id, 组件库 is for makers
        tidy = code('CheinUI/Sources/L19Games/L19GameTidy.swift')
        self.assertIn('static let hidden = ".sidebtn,.tkh__lib,.tkh__live"', tidy)
        game = (ROOT / 'proto/games/world/index.html').read_text()
        # the classes stand for these two things only, on the ticket page that replaces the first theme page
        self.assertEqual(game.count("class: 'tkh__lib'"), 1)
        self.assertIn("h('button', {class: 'tkh__lib', onclick: showGallery, text: '组件库'})", game)
        self.assertEqual(game.count("class: 'tkh__live'"), 1)
        self.assertIn("live = g.live || (P.app ? n + ' 人正在玩这条线'", game)
        self.assertEqual(game.count('showHome = function () {'), 1)
        # the one ticket with a true text in that line is not in the app's version of the page
        self.assertEqual(game.count("live: '"), 1)
        self.assertRegex(game, r"function homeExtras\(\) \{\s+if \(!XM \|\| P\.app\) return \[\];")

    def test_the_sample_phones_bars_stay_hidden_when_the_phone_is_turned(self):
        bars = code('CheinUI/Sources/L19Games/L19GameBars.swift')
        game = (ROOT / 'proto/games/world/index.html').read_text()
        names = re.search(r'static let hidden = "([^"]+)"', bars).group(1)
        # the game's own rule, which stops at 520 px
        self.assertRegex(game, r'@media \(pointer:coarse\) and \(max-width:520px\)\{\s*' + re.escape(names) + r'\{visibility:hidden\}')
        self.assertIn('visibility:hidden!important', bars)
        self.assertIn('L19GameBars.shim', body(code('CheinUI/Sources/L19Games/L19GameBack.swift'), 'static func attach('))

    def test_voiceover_reads_the_back_button_before_the_game(self):
        frame = body(code(SHELL), 'private var frame: some View')
        self.assertRegex(frame, r'\.accessibilityElement\(children: \.contain\)\s*\.accessibilitySortPriority\(-1\)')
        self.assertLess(frame.index('.accessibilitySortPriority(-1)'), frame.index('L19RunClose('))

    def test_the_channel_button_takes_the_place_of_the_games_own(self):
        column = body(code('CheinUI/Sources/L19Games/L19GameBack.swift'), 'enum L19GameColumn')
        for word in ['size: CGFloat = 46', 'trailing: CGFloat = 12', 'bottom: CGFloat = 96\n']:
            self.assertIn(word, column)
        # the 队伍 button stands in the same place in the same style: only one of the two is on screen
        team = body(code('CheinUI/Sources/L19Games/L19TeamPanel.swift'), 'struct L19TeamPanelOverlay: View')
        for place in [body(code(BUTTON), 'struct L19CityCorner: View'), team]:
            for word in ['L19GameColumn.trailing', '.padding(.bottom, L19GameColumn.bottom)', 'alignment: .bottomTrailing', '.opacity(gameBack.now.panel ? 0 : 1)']:
                self.assertIn(word, place)
        for button in [body(code(BUTTON), 'struct L19CityChannelButton: View'), team]:
            self.assertIn('.buttonStyle(CheinPaperGlassStyle())', button)
            self.assertIn('.frame(width: L19GameColumn.size, height: L19GameColumn.size)', button)

    def test_the_close_rules_survive(self):
        shell = code(SHELL)
        frame = body(shell, 'private var frame: some View')
        for word in ['.cheinGround(.settings)', '.modifier(L19RunClose(', '.task(id: model.state) { model.openPlayMenuState() }',
                     '.onChange(of: model.pageID) { gaveUp = false }']:
            self.assertEqual(shell.count(word), 1, word)
            self.assertIn(word, frame)
        self.assertNotIn('L19GamePlayHUD', shell)

    def test_a_page_that_loads_behind_the_channel_is_paused(self):
        finish = body(code(SHELL), 'func webView(_ webView: WKWebView, didFinish')
        self.assertIn('L19GameKeeper.shared.loaded(webView)', finish)
        self.assertIn('!runs(entry)', body(code(KEEPER), 'func loaded('))
        self.assertIn('covered: entry.covered', body(code(KEEPER), 'private func runs('))

    def test_the_button_puts_nothing_into_the_page(self):
        for word in ['evaluateJavaScript', 'WKUserScript', 'loadFileURL', 'proto/games']:
            self.assertNotIn(word, code(BUTTON) + code(ROUTE))

    def test_no_claim_of_presence_without_a_source(self):
        for word in ['在线', '已读', '已定位', 'Online']:
            self.assertNotIn(word, code(BUTTON) + code(ROUTE))


if __name__ == '__main__':
    unittest.main()
