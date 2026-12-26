"""games wave 5, job 1: the chapters of a play whose ticket ran out, and an ending that could not be read.

Source checks: the views cannot run here. The Swift side is CheinUI/Tests/L19GamesTests/L19TicketEndedTests.swift.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
GATE = 'CheinUI/Sources/L19Games/L19LivePlayGate.swift'
APP = 'App/PlayLiveFinish.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class TicketEnded(unittest.TestCase):
    def test_the_ticket_card_opens_the_kept_chapters(self):
        gate = read(GATE)
        card = gate.split('case "need-pass":', 1)[1].split('case "missing-param":', 1)[0]
        self.assertEqual(card.count('secondary: readChapters, secondaryAction: { openChapters() }'), 2)
        self.assertIn('part: .archive', gate)
        self.assertIn('L19FinishSheet(ref: ref) { opened = nil }', gate)
        self.assertIn('if state == "signed-out" { opened = nil }', gate)

    def test_an_empty_archive_has_no_page(self):
        archive = read(APP).split('case .archive:', 1)[1].split('case .record:', 1)[0]
        self.assertIn('guard runtime.storyArchive?.isEmpty == false else { return nil }', archive)
        self.assertIn('guard runtime.snapshot != nil || runtime.storyArchiveSource == .expired else { return nil }', archive)

    def test_the_page_draws_the_chapters_too(self):
        page = read(APP).split('struct PlayLiveFinishArchivePage', 1)[1].split('extension L19GamesLive', 1)[0]
        self.assertLess(page.index('FreeExplorationArchiveCards(model: model)'), page.index('ForEach(model.storyArchive?.chapters ?? [])'))
        self.assertIn('chapter.paragraphs', page)

    def test_the_archive_is_read_before_the_ticket_card_shows(self):
        load = read('Core/PlayExperienceCoordinator.swift').split('public func load() async {', 1)[1]
        self.assertIn('await loadExpiredStory(', load.split('if expired {', 1)[1].split('} else if offline {', 1)[0])

    def test_only_a_failed_ending_read_says_so(self):
        ending = read(APP).split('func ending(', 1)[1].split('func page(', 1)[0]
        self.assertIn('readFailed = runtime.endingUnavailable', ending)
        load = read('Core/PlayExperienceCoordinator.swift').split('public func loadEndingAndLeaderboard()', 1)[1].split('do {\n            let board', 1)[0]
        self.assertIn('leaderboardUnavailable = false; endingUnavailable = false', load)
        self.assertIn('else { return }\n            endingUnavailable = true', load)
        page = read('CheinUI/Sources/L19Games/L19FinishRecord.swift').split('private var readState', 1)[1]
        banner = page.split('if endingFailed {', 1)[1].split('if case .failed = route', 1)[0]
        self.assertIn('L19Copy.retry.text(lang)) { Task { await loadEnding() } }', banner)


if __name__ == '__main__':
    unittest.main()
