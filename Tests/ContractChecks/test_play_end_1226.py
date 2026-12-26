"""games-1226 T: the end of a play and of a chapter on the live finish page.

Source checks: the views cannot run here. The Swift side is CheinUI/Tests/L19GamesTests/L19FinishEndTests.swift.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


APP = 'App/PlayLiveFinish.swift'
PAGE = 'CheinUI/Sources/L19Games/L19FinishRecord.swift'
PARTS = ('l19CanPost', 'l19FinishEnding', 'l19FinishPage', 'l19FinishRoute', 'l19ReplayOffer', 'l19Replay')


class PlayEnd1226(unittest.TestCase):
    def test_every_new_part_has_a_default_and_passes_the_usage_wrapper(self):
        protocol, defaults = read('CheinUI/Sources/L19Games/L19GamesData.swift').split('extension L19GamesData {', 1)
        app = read(APP)
        live = app.split('extension L19GamesLive {', 1)[1].split('\n}\n', 1)[0]
        usage = app.split('extension L19GamesUsage {', 1)[1].split('\n}\n', 1)[0]
        for name in PARTS:
            pattern = re.compile(r'(?:func|var) %s\b' % name)
            for where, text in (('protocol', protocol), ('defaults', defaults), ('live', live), ('usage', usage)):
                self.assertRegex(text, pattern, '%s: %s' % (where, name))
            self.assertIn('live?.%s' % name, usage)
        self.assertIn('PlayLiveFinish.live = live', read('App/CheinDataL19GamesLive.swift'))

    def test_routes_keep_their_switches_and_open_native_pages(self):
        route = read(APP).split('func route(', 1)[1].split('// MARK: Play again', 1)[0]
        self.assertLess(route.index('await session.finishNextRouteEnabled()'), route.index('await nextRoute(scope)'))
        self.assertLess(route.index('await session.finishNearbyRouteEnabled()'), route.index('await nearbyRoute(scope, snapshot: snapshot)'))
        page = read(PAGE)
        self.assertIn('return ("topic-detail", ["id": String(id)])', page)
        self.assertIn('return ("activity-detail", ["id": String(id)])', page)
        self.assertNotIn('ActivityDetailView', read(APP) + page)

    def test_the_app_file_makes_no_request_of_its_own(self):
        app = re.sub(r'//.*', '', read(APP))
        for word in ('URLRequest', 'URLSession', '"api/', 'http'):
            self.assertNotIn(word, app.replace('"https"', '').replace('https(', ''), word)

    def test_nothing_is_posted_from_the_finish_page(self):
        page = read(PAGE)
        post = page.split('private func post(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('if saved == .saved { model.go("post-compose", params: ["photo": "1"]) } else { askingPlainPost = true }', post)
        self.assertNotIn('confirmPost', page)
        self.assertIn('route.params["photo"] == "1"', read('CheinUI/Sources/L06Messages/PostComposeSheet.swift'))
        self.assertIn('squareWorkspace()?.grants.live == true', read(APP))

    def test_play_again_asks_first_and_only_the_model_sends(self):
        page = read(PAGE)
        self.assertIn('{ askingReplay = true }', page)
        self.assertNotIn('l19Replay(scope', page)
        app = read(APP)
        replay = app.split('func replay(_ scope', 1)[1].split('\n    }\n', 1)[0]
        self.assertLess(replay.index('binding.focus(sessionID: run)'), replay.index('binding.replay()'))
        self.assertIn('forgetForks(scope: scope)', app)

    def test_the_chapter_page_leaves_before_the_recap(self):
        chapter = read('CheinUI/Sources/L19Games/L19ChapterPage.swift')
        self.assertIn('onDismiss: { model.chapterCoverClosed() }', chapter)
        self.assertIn('if model.livePlay?.finished(chapter) == true {', chapter)
        self.assertIn('model.savePicture(made)', chapter)

    def test_the_new_file_is_in_the_app_target(self):
        project = read('Questify.xcodeproj/project.pbxproj')
        self.assertEqual(project.count('"path" = "App/PlayLiveFinish.swift";'), 1)
        ref = re.search(r'"(\w{24})" = \{\s+"isa" = "PBXFileReference";\s+"lastKnownFileType" = "sourcecode.swift";\s+"path" = "App/PlayLiveFinish.swift";', project).group(1)
        build = re.search(r'"(\w{24})" = \{\s+"isa" = "PBXBuildFile";\s+"fileRef" = "%s";' % ref, project).group(1)
        self.assertEqual(project.count(ref), 3)
        self.assertEqual(project.count(build), 2)


if __name__ == '__main__':
    unittest.main()
