"""Owner 2026-12-22 (#823): 导入游戏 is hidden in the App Store build and stays in TestFlight.

`CheinSessionPage.gameImportLive` needs `CheinCityGames.previewBuild` outside DEBUG (the city games' switch, pinned off
in Config/Release.xcconfig), Debug keeps the live entry as before, and every way in asks the same switch."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


class GameImportTestFlightOnly(unittest.TestCase):
    def test_the_switch_needs_the_preview_build_outside_debug(self):
        route = read('CheinUI/Sources/CheinRoute/CheinRoute.swift')
        body = route.split('public static var gameImportLive: Bool {', 1)[1].split('\n    }', 1)[0]
        debug, release = body.split('#else', 1)
        self.assertIn('#if DEBUG', debug)
        self.assertIn('return CheinData.liveFlag', debug)
        self.assertIn('return CheinData.liveFlag && CheinCityGames.previewBuild', release)
        self.assertIn('public static var gameImportShown: Bool { CheinData.showsSample("game-import") || gameImportLive }', route)
        self.assertIn('static var previewBuild: Bool', read('CheinUI/Sources/CheinRoute/CheinCityGames.swift'))

    def test_the_preview_setting_is_pinned_off_in_release(self):
        config = ROOT / 'Config/Release.xcconfig'
        if config.exists():
            self.assertRegex(config.read_text(), r'QUESTIFY_CITY_GAMES_PREVIEW\s*=\s*NO')

    def test_every_way_in_asks_the_switch(self):
        session = read('CheinUI/Sources/L01Frame/Session.swift')
        # Spelled out (test_release_sample_pages pins the sample half); the same expression as `gameImportShown`.
        self.assertIn('if CheinData.showsSample("game-import") || CheinSessionPage.gameImportLive {\n            items.append(L01MenuItem(title: CheinCopy(zh: "导入游戏"', session)
        templates = read('CheinUI/Sources/L17Topics/MyTemplates.swift')
        self.assertIn('private static var gameImportShown: Bool {\n        CheinSessionPage.gameImportShown', templates)
        self.assertIn('if Self.gameImportShown { return (L17Copy("导入游戏", "Import a game"), "game-import") }', templates)
        self.assertIn('action: Self.gameImportShown ? { session.go("game-import") } : nil', templates)
        self.assertNotIn(') { session.go("game-import") }', templates)
        publish = read('CheinUI/Sources/L18Publish/PublishTemplateScreen.swift')
        self.assertIn('if CheinSessionPage.gameImportShown { importButton }', publish)
        self.assertEqual(publish.count('L18Route("game-import")'), 1)
        catalog = read('CheinUI/Sources/L18Publish/Catalog.swift')
        self.assertIn('if let sessionPage, CheinSessionPage.gameImportLive {', catalog)
        # Without the live page the route falls back to the prototype screen, which Release shows as unavailable.
        screen = read('CheinUI/Sources/L18Publish/GameImportScreen.swift')
        self.assertIn('if !CheinData.showsSample("game-import") {\n                    // Reading, checking and importing are prototype timers', screen)
        app = read('App/QuestifyApp.swift')
        case = app.split('case CheinSessionPage.externalGameImport:\n', 1)[1].split('\n        case ', 1)[0]
        self.assertIn('if !CheinSessionPage.gameImportLive {\n                CheinUnavailable()', case)
        self.assertLess(case.index('gameImportLive'), case.index('PlayerGameImport(session: session)'))

    def test_no_other_entry_skips_the_switch(self):
        allowed = {'CheinUI/Sources/L01Frame/Session.swift', 'CheinUI/Sources/L17Topics/MyTemplates.swift',
                   'CheinUI/Sources/L18Publish/PublishTemplateScreen.swift', 'CheinUI/Sources/L18Publish/Catalog.swift',
                   'CheinUI/Sources/L18Publish/GameImportScreen.swift', 'CheinUI/Sources/L18Publish/U3GameImportScreen.swift',
                   'CheinUI/Sources/L17Topics/U3MyProjectsTemplates.swift'}
        for folder in ('App', 'CheinUI/Sources'):
            for path in (ROOT / folder).rglob('*.swift'):
                rel = path.relative_to(ROOT).as_posix()
                text = path.read_text(errors='replace')
                if re.search(r'go\("game-import"|open\("game-import"\)|L18Route\("game-import"\)', text):
                    self.assertIn(rel, allowed, rel)


if __name__ == '__main__':
    unittest.main()
