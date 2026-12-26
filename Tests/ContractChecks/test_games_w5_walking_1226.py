"""What the live play page says while the player walks. Source checks only."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class LiveWalk(unittest.TestCase):
    def setUp(self):
        self.app = read('App/PlayLiveWalk.swift')
        self.code = re.sub(r'//.*', '', self.app)
        self.page = read('CheinUI/Sources/L19Games/L19WalkNotice.swift')

    def test_the_position_is_never_asked_for_and_never_held_in_the_background(self):
        for word in ('CLLocationManager', 'requestWhenInUse', 'ensure()', 'precede(', 'startUpdatingLocation'):
            self.assertNotIn(word, self.code)
        start = self.code.split('func start(', 1)[1]
        self.assertLess(start.index('locationAlreadyAuthorized else { return nil }'), start.index('ledger.acquire('))
        self.assertIn('foregroundOnly: true', start)
        self.assertNotIn('foregroundOnly: false', self.code)
        self.assertIn('"play:walk:"', self.code)
        self.assertIn('scenePhase == .active &&', self.code)

    def test_the_hold_ends_with_the_visit_a_revocation_or_another_member(self):
        self.assertIn('defer { position.stop() }', self.code)
        self.assertIn('tracker.ledger.release(key)', self.code)
        self.assertIn('observeRevocation(holdKey)', self.code)
        self.assertIn('guard !revoked,', self.code)
        self.assertIn('runtime?.identity == owner', self.code)

    def test_nothing_is_sent_stored_or_played(self):
        for word in ('api/', 'URLSession', 'token', 'AVAudio', 'AudioServices', 'navigationProgress', 'print(', 'Logger'):
            self.assertNotIn(word, self.code)
        self.assertEqual(self.code.count('UserDefaults.standard.set('), 1)
        for word in ('AVAudio', 'AudioServices'):
            self.assertNotIn(word, self.page)

    def test_the_task_hangs_on_a_view_that_is_always_there(self):
        host = self.code.split('struct PlayLiveWalkHost', 1)[1]
        self.assertLess(host.index('Color.clear'), host.index('.task(id:'))
        self.assertIn('.onDisappear { L19WalkBoard.shared.clear() }', host)

    def test_the_page_uses_its_own_line_and_waits_until_it_is_free(self):
        self.assertIn('model.report(line.text, haptic: .light)', self.page)
        for word in ('!covered', 'model.liveStop == nil', 'model.liveChapter == nil', 'model.outcome == nil'):
            self.assertIn(word, self.page)

    def test_the_file_is_in_the_app_target(self):
        project = read('Questify.xcodeproj/project.pbxproj')
        self.assertEqual(project.count('"path" = "App/PlayLiveWalk.swift";'), 1)
        for key, uses in (('C3E9A7F42B6D4EA0BF531226', 3), ('D4FAB8053C7E4FB1C0641226', 2)):
            self.assertEqual(project.count(key), uses)


if __name__ == '__main__':
    unittest.main()
