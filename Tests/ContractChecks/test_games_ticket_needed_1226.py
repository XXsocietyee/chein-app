"""A play the server refuses says why: a missing ticket, or the server's reason; never an expired link. Source checks only."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class TicketNeeded(unittest.TestCase):
    def test_a_refused_read_does_not_fall_through_to_the_expired_link(self):
        load = read('App/CheinDataL19GamesLive.swift').split('func l19Play(', 1)[1].split('session.playReader(', 1)[0]
        self.assertIn('runtime.issue { return Self.refused(', load)
        self.assertIn('code == 402 ? .ticketRequired : .unavailable', read('App/CheinDataL19GamesLive.swift'))
        self.assertIn('case .ticketRequired:', read('CheinUI/Sources/L19Games/L19Model.swift'))

    def test_the_words_say_ticket_not_pass(self):
        gate = read('CheinUI/Sources/L19Games/L19LivePlayGate.swift').split('case "need-pass":', 1)[1].split('case "missing-param":', 1)[0]
        self.assertIn('model.go("topic-detail"', gate)
        for path in ['CheinUI/Sources/L19Games/L19Copy.swift', 'App/MPGap/PlayRoam/PlayEmptyStateCard.swift']:
            self.assertNotIn('通行证', read(path))


if __name__ == '__main__':
    unittest.main()
