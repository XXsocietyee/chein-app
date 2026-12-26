"""Games wave 6, job 2: what the plain stop asks for reaches the live stop sheet (source checks, no Swift run)."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PARTS = ('l19StopFacts', 'l19StopQuestion', 'l19AnswerNote', 'l19AnotherStart')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class StopTask(unittest.TestCase):
    def setUp(self):
        self.sheet = read('CheinUI/Sources/L19Games/L19LivePlay.swift').split('struct L19LiveStopSheet: View {', 1)[1].split('\nstruct L19LiveKitSheet', 1)[0]
        self.app = read('App/PlayLiveStopHelp.swift')

    def test_each_part_is_declared_answered_and_drawn(self):
        protocol = read('CheinUI/Sources/L19Games/L19LivePlayParts.swift').split('public protocol L19StopTaskData', 1)[1].split('\n}\n', 1)[0]
        live = self.app.split('extension PlayLiveStopHelp: L19StopTaskData {', 1)[1].split('\n}\n', 1)[0]
        for part in PARTS:
            self.assertEqual(protocol.count('func ' + part + '('), 1, part)
            self.assertEqual(live.count('func ' + part + '('), 1, part)
            self.assertEqual(self.sheet.count('stopTask?.' + part + '('), 1, part)
        self.assertIn('CheinData.register(L19StopTaskData.self, self)', self.app)

    def test_picture_and_sound_stand_between_question_and_answer(self):
        answer = self.sheet.split('private func answerStep(', 1)[1].split('\n    }\n', 1)[0]
        order = [answer.index(text) for text in ('L19Text(text: station.question', 'l19StopQuestion(', 'CheinTextField(', 'l19AnswerNote(')]
        self.assertEqual(order, sorted(order))
        for field in ('questionImage', 'questionAudio', 'remoteFallbackImage'):
            self.assertIn(field, self.app)

    def test_nothing_plays_by_itself(self):
        self.assertNotIn('.play()', self.app)
        self.assertNotIn('AVPlayer(', self.app.replace('NodeNarrationAVPlayer(', ''))

    def test_another_start_uses_the_runs_service_and_asks_before_desk(self):
        view = self.app.split('private struct PlayLiveAnotherStart: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('await service.arrive(nodeID: stop, context: context, start: request)', view)
        self.assertIn('Button("playStart.modes.desk") {', view)
        self.assertIn('await CheinSystemPopupGate.closed(); asksDesk = true', view)
        self.assertEqual(view.count('mode: .desk'), 1)
        self.assertIn('mode: .desk', view.split('.alert(', 1)[1])

    def test_a_hint_that_costs_is_never_requested_from_the_sheet(self):
        self.assertNotIn('requestHint(', self.app)
        self.assertNotIn('requestReveal(', self.app)

    def test_words_exist_in_both_languages(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        new = self.app.split('// MARK: What the stop asks for', 1)[1]
        keys = set(re.findall(r'"((?:playStart|playArrival|playx|playkit|play|chapterHold)\.[A-Za-z.]+)"', new))
        self.assertGreater(len(keys), 10)
        for key in keys:
            if key.startswith('play.live.'):
                continue
            for language in ('en', 'zh-Hans'):
                self.assertTrue(strings[key]['localizations'][language]['stringUnit']['value'], key)


if __name__ == '__main__':
    unittest.main()
