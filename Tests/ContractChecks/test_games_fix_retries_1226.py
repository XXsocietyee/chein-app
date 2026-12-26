"""games-1226 L: a second try of a report or a recording neither arrives twice nor loses the player's work.

Source checks for the views; the behaviour in Core is tested in CityRetentionTests and NewGameTypesAndAudioClipTests.
"""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class RetryTests(unittest.TestCase):
    def test_report_takes_its_request_id_from_the_open_draft(self):
        submit = between(read('Core/CityRetentionService.swift'), 'func submitPlayFeedback(', '\n    }\n')
        self.assertIn('feedbackRequest.id(for: draft, token: token)', submit)
        self.assertNotIn('makeRequestID', submit)

    def test_report_sheet_keeps_the_stop_it_was_opened_on(self):
        sheet = read('App/PlayRetentionLayer.swift').split('struct PlayReportIssueSheet', 1)[1]
        self.assertIn('@State private var context: PlayReportIssueContext', sheet)

    def test_failed_upload_offers_send_again_and_delete(self):
        view = read('App/PlayAudioClipView.swift')
        controls = between(view, 'private var resendControls', '\n    }\n')
        self.assertIn('model.resend(using: uploadAudio)', controls)
        self.assertIn('confirmationDialog("playx.audioClip.deleteAsk"', controls)
        self.assertIn('role: .destructive) { model.reset() }', controls)
        self.assertLess(view.index('case .failed where model.canResend:'), view.index('case .idle, .failed:'))
        self.assertIn('.onDisappear { model.reset() }', view)

    def test_the_recording_file_is_still_deleted_as_soon_as_it_is_read(self):
        stop = between(read('App/PlayAudioClipView.swift'), 'func stopRecording()', '\n    }\n')
        self.assertLess(stop.index('Data(contentsOf: url)'), stop.index('cleanupFilesAndSession()'))
        core = read('Core/PlayAudioClipSensor.swift')
        for storage in ('FileManager', 'UserDefaults', '.write(to:', 'print(', 'NSLog', 'Logger'):
            self.assertNotIn(storage, core)

    def test_result_page_does_not_show_the_time_it_was_opened(self):
        page = read('App/NativeR2/CityOrientation/CityOrientationFinishSummaryView.swift')
        self.assertNotIn('Date()', page)
        self.assertNotIn('nativeR2.city.finish.datePlace', page)

    def test_new_words_exist_in_both_languages(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        for key in ('sendAgain', 'delete', 'deleteAsk', 'kept', 'phase.notSent'):
            for lang in ('zh-Hans', 'en'):
                self.assertTrue(strings['playx.audioClip.' + key]['localizations'][lang]['stringUnit']['value'], key)


if __name__ == '__main__':
    unittest.main()
