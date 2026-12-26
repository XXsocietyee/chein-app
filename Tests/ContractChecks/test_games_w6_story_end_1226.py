"""games wave 6, job 6: chapters, choices and the end of a play. Source checks only; no Swift is compiled or run.

The Swift side is CheinUI/Tests/L19GamesTests/L19ChapterStoryTests.swift.
"""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
GAMES = 'CheinUI/Sources/L19Games/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def func(source, name):
    start = source.index('func ' + name + '(')
    return source[start:source.index('\n    }\n', start)]


class StoryAndEnd(unittest.TestCase):
    def setUp(self):
        self.app = read('App/PlayLiveFinish.swift')
        self.chapter = read(GAMES + 'L19Chapter.swift')
        self.page = read(GAMES + 'L19ChapterPage.swift')
        self.finish = read(GAMES + 'L19FinishRecord.swift')

    def test_the_story_uses_the_projection_that_stops_at_the_open_stop(self):
        pieces = func(self.app, 'pieces')
        self.assertIn('ChapterStoryProjection.segments(', pieces)
        self.assertNotIn('story.blocks', pieces)
        # A locked chapter keeps no story, on both sides.
        self.assertIn('if opens, let runtime, let story', func(self.app, 'read'))
        self.assertIn('self.story = open ? story : []', self.chapter)

    def test_a_chapter_opens_by_the_one_rule(self):
        rule = func(self.app, 'openChapters')
        self.assertIn('ChapterArrivalLock.opens(arrivedAtStop: reached, chapterLocked: chapter.chapterLocked)', rule)
        self.assertIn('if city, index == 0 { reached = true }', rule)
        # Only a chapter the server sent, with no stop in it, opens without an arrival.
        self.assertIn('if city, nodes.isEmpty, let story = stories[chapter.id]', rule)
        self.assertIn('runtime?.leadHolds(chapterID: chapter.id) != true', func(self.app, 'read'))

    def test_the_story_starts_no_sound_and_sends_no_choice(self):
        chapters = self.app.split('enum PlayLiveChapters', 1)[1].split('\n}\n', 1)[0]
        for word in ('audioURL)', 'run/branch', 'submit(', 'play()'):
            self.assertNotIn(word, chapters.replace('rawURL: chapter.audioURL)', ''), word)
        self.assertIn('case .game, .choice, .unsupported:\n            return []', chapters)

    def test_the_chapter_page_draws_the_story(self):
        self.assertIn('ForEach(Array(chapter.pieces.enumerated())', self.page)
        self.assertNotIn('chapter.paragraphs', self.page)

    def test_an_ending_without_content_has_no_row(self):
        self.assertIn('await model.load()', func(self.app, 'hasRecord'))
        self.assertIn('if completed { record = await hasRecord(', self.app)

    def test_the_finish_page_reads_the_chapters_and_the_journal_again(self):
        self.assertIn('L19ChapterSection(chapters: Self.readable(model.livePlay?.chapters ?? []), showsDone: false)', self.finish)
        self.assertIn('id: "play.finish.journal") { openedTool = journal }', self.finish)
        gate = read(GAMES + 'L19LivePlayGate.swift').split('case "success", "ended":', 1)[1].split('default:', 1)[0]
        self.assertIn('.modifier(L19ChapterCover())', gate)

    def test_a_stop_is_called_solved_only_by_the_server(self):
        app = read('App/CheinDataL19FinishLive.swift')
        self.assertIn('row["completionMode"] as? String == "SOLVED"', app)
        self.assertNotIn('assisted: node.mode', app)

    def test_the_shared_pictures_hold_no_position(self):
        parts = read(GAMES + 'L19LivePlayParts.swift')
        card = parts.split('struct L19FinishResultCard', 1)[1].split('\n}\n', 1)[0]
        saved = self.page.split('struct L19ChapterPictureCard', 1)[1].split('\n}\n', 1)[0]
        for where in (card, saved, read(GAMES + 'L19SharePicture.swift')):
            code = re.sub(r'//.*', '', where)
            self.assertNotRegex(code, r'(?i)latitude|longitude|coordinate|address|\.place\b|MKMap|stamps')


if __name__ == '__main__':
    unittest.main()
