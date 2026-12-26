"""games-1226 N: three play and home parts hung their first read on a view that draws nothing (F25, F28, F34).
Source checks, Linux, no Swift runtime."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def part(path, start, end=None):
    text = (ROOT / path).read_text(encoding='utf-8').split(start, 1)[1]
    return text.split(end, 1)[0] if end else text


class DeadTriggerRepairs(unittest.TestCase):
    def test_xmas_check_hangs_on_the_placeholder_row_and_no_means_no_card(self):
        view = part('App/MPGap/XmasHunt/XmasHuntEntry.swift', 'struct XmasHuntEntrySection', 'private func entryRow')
        self.assertNotIn(' Group {', view)
        self.assertIn('if live == true {', view)
        waiting = view.split('} else if live == nil {', 1)[1]
        self.assertLess(waiting.index('xmasHunt.entry.loading'), waiting.index('.task {'))
        self.assertIn('await isLive()', waiting)

    def test_history_read_hangs_on_the_placeholder_row(self):
        view = part('App/PlayCompletedHistorySection.swift', 'struct PlayCompletedHistorySection')
        self.assertNotIn(' Group {', view)
        self.assertLess(view.index('playHistory.loading'), view.index('.task(id: scope) { await load(scope) }'))
        self.assertIn('answer.scope == scope', view)
        self.assertEqual(view.count('PlayHistoryProjection.read('), 1)

    def test_egg_timer_lives_with_the_bubble_and_tracking_needs_eggs(self):
        view = part('App/PlayJourneyContentViews.swift', 'struct PlayAmbientView', 'struct PlayAmbientTracking')
        self.assertLess(view.index('if let egg = model.eggBubble'), view.index('.task(id: egg.id)'))
        self.assertIn('while !Task.isCancelled, model.eggBubble != nil', view)
        tracking = part('App/PlayJourneyContentViews.swift', 'struct PlayAmbientTracking')
        self.assertIn('guard hasEggs, scenePhase == .active, let model, let source else { return }', tracking)
        for word in ('CLLocationManager', 'requestWhenInUseAuthorization'):
            self.assertNotIn(word, view + tracking)


if __name__ == '__main__':
    unittest.main()
