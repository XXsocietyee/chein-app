"""games-w5 job 3: chapter and fork text. Source checks only; no Swift is compiled or run."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
GAMES = 'CheinUI/Sources/L19Games/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class GamesChapterTextW5(unittest.TestCase):
    def test_the_note_mark_is_taken_off(self):
        rule = read(GAMES + 'L19Chapter.swift').split('static func paragraphs(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('trimmed.hasPrefix(handMark)', rule)
        self.assertLess(rule.index('dropFirst(handMark.count)'), rule.index('.filter { !$0.isEmpty }'))

    def test_a_missing_name_leaves_no_empty_title(self):
        fork = read(GAMES + 'L19StoryFork.swift')
        self.assertIn('if case .loaded(let read) = load, !read.title.isEmpty { return read.title }', fork)
        self.assertIn('return name.isEmpty ? fork :', fork)

    def test_narration_never_starts_by_itself(self):
        """Owner decisions 6 and 57: the player starts every recording, also a paragraph's own voice."""
        page = read(GAMES + 'L19ChapterPage.swift')
        self.assertNotIn('.play()', page)
        bar = read(GAMES + 'L19Narration.swift').split('struct L19NarrationBar', 1)[1]
        self.assertNotIn('player.play()', bar)
        self.assertIn('PlayStoryNarrator(on: false', read('App/ChapterStoryView.swift'))


if __name__ == '__main__':
    unittest.main()
