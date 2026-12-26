"""games wave 4, job 8: a check or the hints of a stop are not lost with one unanswered read (source checks)."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class LostAnswers(unittest.TestCase):
    def test_no_answer_is_not_no_check(self):
        gap = read('App/PlayRuntimeGapViews.swift')
        loader = gap.split('@MainActor enum PlayCheckRuntimeLoader {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('ask: { await binding.checkAnswer(nodeID: nodeID) }', loader)
        self.assertIn('guard let wait = waits.popFirst() else { return shown }', loader)
        self.assertIn('case .noCheck: return shown.flatMap { keeps($0) ? $0 : nil }', loader)
        # Leaving the page ends the waiting, and a cancelled question never changes the page.
        self.assertIn('do { try await Task.sleep(for: wait) } catch { return nil }', loader)
        self.assertIn('guard !Task.isCancelled else { return nil }', loader)
        # What is kept belongs to one account and one run.
        self.assertIn('Shown(binding: ObjectIdentifier(binding), owner: binding.ownerID, routeSessionID: routeSessionID, nodeID: nodeID)', loader)
        self.assertIn('runtime.unknown || runtime.loading || runtime.receipt?.settled == false', loader)

    def test_the_repeated_question_is_a_read_only(self):
        answer = read('App/PlayRuntimeGapViews.swift').split('func checkAnswer(nodeID: Int)', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('client.get("api/play/encounter", query: query)', answer)
        self.assertNotIn('post', answer)

    def test_hints_are_asked_again_only_after_a_failed_read(self):
        offers = read('App/PlayLiveStopHelp.swift').split('func offersHelp(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('for pause in PlayCheckRuntimeLoader.pauses {', offers)
        self.assertLess(offers.index('guard stop.help?.readFailed == true else { return false }'), offers.index('Task.sleep(for: pause)'))
        self.assertIn('catch { return false }', offers)


if __name__ == '__main__':
    unittest.main()
