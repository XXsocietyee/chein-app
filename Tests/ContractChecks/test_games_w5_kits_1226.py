"""games-w5 job 6: a special game never holds the player.

Source checks only; nothing is compiled or run here.
"""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


PACK = read('App/PlayAdvancedView.swift')
HOST = read('App/NativeR2/Games/NativeGameScreenHost.swift')
SENSOR = read('App/NativeR2/Games/NativeGameSensorKit.swift')
SUPPORT = read('App/PlayKitG5KitSupport.swift')
STRINGS = json.loads(read('Resources/Localizable.xcstrings'))['strings']


def words(key):
    entry = STRINGS[key]['localizations']
    return tuple(entry[lang]['stringUnit']['value'] for lang in ('zh-Hans', 'en'))


class WayOn(unittest.TestCase):
    def test_the_shell_shows_the_button_in_every_presentation(self):
        status = between(HOST, 'var nativeStatusSections: some View {', '// MARK: Kit dispatch')
        self.assertIn('PlayKitWayOnButton(model: model, kit: kind.rawValue)', status)
        self.assertNotIn('Button("playkit.reconcile")', status)
        self.assertIn('"playkit.unavailable", actionTitle: "mp.common.reload"', status)
        self.assertIn('PlayKitWayOn.of(model) != .reload', status)  # inline: not two buttons for one thing

    def test_the_button_covers_refusal_failed_read_and_unknown_result(self):
        rule = between(SUPPORT, 'enum PlayKitWayOn: Equatable {', '@MainActor static func of(')
        self.assertIn('case "retryable": return .sendAgain', rule)
        self.assertIn('case "unknown": return waiting || !hasState ? .check : .reload', rule)
        self.assertIn('case "rejected", "idle", "disabled": return waiting || !hasState ? nil : .reload', rule)

    def test_sheets_outside_the_shell_carry_it_too(self):
        self.assertEqual(PACK.count('PlayKitSheetStatus(model: model, kit: sheet.key)'), 3)
        pack = between(PACK, 'private var currentContent: some View {', 'extension PlayAdvancedView {')
        self.assertIn('if PlayKitWayOn.of(model) == .check {', pack)

    def test_the_album_question_stands_on_the_album(self):
        page, sheets = PACK.split('extension PlayAdvancedView {', 1)
        self.assertNotIn('PlayKitAlbumRetryModal(', page)
        album = between(sheets, 'case .album:', 'PlayAdvancedKitSheetChrome(')
        self.assertIn('.cyModalOverlay(isPresented: showingAlbumRetry)', album)
        self.assertIn('Task { await albumUploadAndSubmit() }', album)
        self.assertNotIn('playkit.album.retryReview', PACK)

    def test_one_word_leaves_every_kit_sheet(self):
        chrome = between(PACK, 'private struct PlayAdvancedKitSheetChrome', 'enum PlayAdvancedStatusWord')
        self.assertIn('Button("nativeGames.exit", action: close)', chrome)
        self.assertIn('Button("nativeGames.exit", action: close)', read('App/NativeR2/Games/NativeGameShell.swift'))


class SensorStart(unittest.TestCase):
    def test_every_failed_direct_send_is_counted(self):
        send = between(HOST, 'func nativeWriteDirect(', '/// MP `readfail`')
        self.assertEqual(send.count('nativeSendFailures += 1'), 3)
        self.assertIn('sendFailures: nativeSendFailures', HOST)

    def test_a_failed_start_gives_the_button_back(self):
        failure = between(SENSOR, 'struct NativeSensorSendFailure: ViewModifier {', '\n}\n')
        self.assertIn('if stage.phase == .ready { stage.interrupt(.interrupted) }', failure)
        self.assertIn('else if stage.phase == .measured { autoSent = nil }', failure)
        self.assertIn('.modifier(NativeSensorSendFailure(failures: sendFailures, stage: stage, autoSent: $autoSent))', SENSOR)
        self.assertIn('\\(autoSent == stage.attempt)"', between(SENSOR, 'private var submitKey: String {', '\n    }\n'))


class Words(unittest.TestCase):
    def test_copy(self):
        self.assertEqual(words('playx.advanced'), ('特殊玩法', 'Special game'))
        self.assertEqual(words('playx.advanced.start'), ('开始', 'Start'))
        self.assertEqual(words('playkit.estimate.submit'), ('就这个数', 'Use this number'))
        for key in ('playkitCamera.screenSpaceOnly', 'playkitCamera.overlayPurpose', 'playkitCamera.configGate'):
            zh, en = words(key)
            self.assertNotIn('AR', zh + en, key)
            self.assertNotIn('叠加', zh, key)

    def test_the_camera_picture_has_no_line_of_explanation(self):
        self.assertNotIn('Text("playkitCamera.screenSpaceOnly").cyText', read('App/PlayKitCameraPresentation.swift'))

    def test_large_text_stacks(self):
        deck = read('App/NativeR2/Games/ChanceKits.swift')
        self.assertIn('let row = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(', deck)
        silent = read('App/NativeR2/Games/NativeGameSortKits.swift')
        self.assertNotIn('.frame(width: 150, height: 150)', silent)
        self.assertIn('AnyLayout(VStackLayout(', silent.split('struct NativeGameSilentOrderClock', 1)[1])


if __name__ == '__main__':
    unittest.main()
