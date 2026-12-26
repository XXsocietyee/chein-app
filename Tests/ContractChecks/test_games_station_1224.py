"""games-station-1224: the station page of a running play (PlayLiveStationPage -> PlayExperienceNodeView) follows the
page standard: the HTML stop sheet's header and option rows, black/white/grey chips, short copy, and results spoken.

The Swift unit test PlayStationStandardTests covers the option-mark decision these bodies call.
"""
from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def node_view():
    source = read('App/PlayExperienceView.swift')
    start = source.index('@MainActor private struct PlayExperienceNodeView: View {')
    end = source.index('\nstruct PlayCompatibilitySection: View {', start)
    return source[start:end]


def catalogue(path='Resources/Localizable.xcstrings'):
    return json.loads(read(path))['strings']


def value(strings, key, lang):
    return strings[key]['localizations'][lang]['stringUnit']['value']


class StationPageStandard(unittest.TestCase):
    def test_header_is_stop_number_then_name_like_the_sibling(self):
        body = node_view()
        card = body.split('private func nodeBriefCard(node: PlayNode)', 1)[1].split('private func nodeBriefSection', 1)[0]
        self.assertIn('Text("playx.station.number \\(stopNumber)")', card)
        self.assertIn('PlayNodeTitle(name: node.playerName)\n                    .cyText(.sectionTitle)', card)
        self.assertNotIn('.cyText(.pageTitle)', card)
        self.assertIn('.accessibilityAddTraits(.isHeader)', card)
        self.assertIn('visibleNodes.firstIndex { $0.id == nodeID }.map { $0 + 1 }', body)
        strings = catalogue()
        self.assertEqual(value(strings, 'playx.station.number %lld', 'zh-Hans'), '第 %lld 站')
        self.assertEqual(value(strings, 'playx.station.number %lld', 'en'), 'Stop %lld')

    def test_station_chips_are_grey(self):
        body = node_view()
        tones = re.findall(r'CYStatusChip\((?:(?!CYStatusChip\().)*?tone: ([^,\n]+)', body, re.S)
        self.assertGreaterEqual(len(tones), 4)
        for tone in tones:
            self.assertEqual(tone.strip(), '.neutral')

    def test_options_draw_the_letter_circle_and_no_coloured_tick(self):
        body = node_view()
        options = body.split('ForEach(options.keys.sorted()', 1)[1].split('} else {', 1)[0]
        self.assertIn('PlayAnswerOptionMark(key: key, on: on)', options)
        self.assertNotIn('CYColor.brand', options)
        self.assertIn('.accessibilityAddTraits(on ? .isSelected : [])', options)
        self.assertIn('.cyHaptic(.selection, trigger: on', options)
        mark = read('App/PlayExperienceView.swift').split('struct PlayAnswerOptionMark: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('".circle.fill" : ".circle"', mark)
        self.assertIn('.accessibilityHidden(true)', mark)

    def test_results_are_spoken_when_they_arrive(self):
        body = node_view()
        verdict = body.split('.onChange(of: outcomeState) { old, new in', 1)[1].split('.onChange(of: model.reward)', 1)[0]
        right = verdict.split('justSubmitted = true', 1)[1]
        self.assertIn('PlayStationAnnouncement.right(node: node, mode: model.snapshot?.result.mode, locale: locale)', right)
        self.assertIn('PlayStationAnnouncement.post(text)', right)
        self.assertIn('rejectionText = reason\n                    PlayStationAnnouncement.post(reason)', verdict)
        helper = read('App/PlayExperienceView.swift').split('@MainActor enum PlayStationAnnouncement {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('AccessibilityNotification.Announcement(text).post()', helper)
        self.assertIn('guard task != .arrive, task != .scan else { return nil }', helper)

    def test_device_section_has_no_technical_lines_or_helper_notes(self):
        device = read('App/PlayDeviceTaskViews.swift').split('@MainActor struct PlayDeviceTaskSection: View {', 1)[1]
        device = device.split('@MainActor struct PlayStopwatchView', 1)[0]
        for gone in ('Section("playx.device.title")', 'Text(verbatim: coordinateSystem)', '"playx.media.size"',
                     '"playhost.photo.notice"', '"playx.media.uploadGate"'):
            self.assertNotIn(gone, device)
        # The checks that protect the player stay: a location is sent only as GCJ02, and the photo only after upload.
        self.assertIn('coordinateSystem != "GCJ02"', device)
        self.assertIn('if model.uploadedPhoto != nil {', device)

    def test_sound_has_no_helper_note(self):
        audio = read('App/PlatformConsumerViews.swift').split('@MainActor struct PlatformAudioConsumerView: View {', 1)[1]
        audio = audio.split('@MainActor struct PlatformExternalMapButton', 1)[0]
        self.assertNotIn('"platform.audio.boundary"', audio)

    def test_copy_has_no_developer_words(self):
        strings = catalogue()
        for key in ('playx.hints.revealDetail', 'playx.medal.soldOut', 'playx.preference.completedNoResult',
                    'playx.device.motionCaptured', 'playhost.photo.unsupported'):
            zh = value(strings, key, 'zh-Hans')
            for word in ('节点', '服务器', '传感器', '配置'):
                self.assertNotIn(word, zh, key)
        for key in ('playx.preference.completedNoResult', 'playx.preference.reuseNotice', 'playhost.photo.unsupported'):
            en = value(strings, key, 'en').lower()
            for word in ('node', 'checkpoint', 'configuration'):
                self.assertNotIn(word, en, key)
        tail = catalogue('Resources/PlayCreatorTail.xcstrings')
        self.assertEqual(value(tail, 'guard.accepted.reverify', 'zh-Hans'), '申诉已通过，请在本站重新确认到达')


    def test_open_sensor_stop_starts_nothing(self):
        body = node_view()
        sections = body.split('private func nodeSensorAndDeviceSections', 1)[1].split('private func nodeBriefCard', 1)[0]
        self.assertIn('let sensorMayStart = PlaySensorTaskGate.mayStart(validationMethod: node.validationMethod, done: nodeDone)', sections)
        self.assertIn('if !sensorMayStart, resolvedTask == .sensor {\n            Text("playx.stop.cannotComplete")', sections)
        # still and audio_clip links (permission, recording, upload) only when the task may start.
        self.assertIn('if sensorMayStart, let stillness, node.sensorType == "still" {', sections)
        self.assertIn('if sensorMayStart, !nodeDone, node.sensorType == "audio_clip",', sections)
        # steps (the motion device task) only when it may start; every other task kind is unchanged.
        self.assertIn('let showsDevice = (sensorMayStart || resolvedTask != .sensor) && ', sections)
        # The game link and filter_shot (a photo task) do not read the gate.
        game = sections.split('if let advanced, node.hasAdvancedPrerequisite {', 1)[1].split('let arrivalReplacesDevice', 1)[0]
        self.assertNotIn('sensorMayStart', game)
        self.assertIn('photoFilter: node.sensorType == "filter_shot"', sections)
        gate = read('App/PlayExperienceView.swift').split('enum PlaySensorTaskGate {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('static let sensorValidationMethod = 7', gate)
        self.assertIn('validationMethod != sensorValidationMethod || done', gate)
        # The views and the request path stay for a later server change.
        for kept in ('struct PlayAudioClipStreamView', 'model.uploadAudio(bytes, mimeType: mime)'):
            self.assertTrue(kept in read('App/PlayAudioClipView.swift') or kept in read('App/PlayExperienceView.swift'), kept)
        strings = catalogue()
        self.assertEqual(value(strings, 'playx.stop.cannotComplete', 'zh-Hans'), '本站暂时无法完成')
        self.assertEqual(value(strings, 'playx.stop.cannotComplete', 'en'), "This stop can't be completed right now")

    def test_page_draws_as_the_plain_sheet(self):
        body = node_view()
        rows = body.split('private func nodeListRows', 1)[1].split('private func nodeRows', 1)[0]
        for kept in ('.listStyle(.plain)', '.scrollContentBackground(.hidden)', '.background(CheinColor.ground)',
                     '.listRowBackground(Color.clear)', '.listRowSeparator(.hidden)', '.listSectionSeparator(.hidden)',
                     'leading: CheinSpace.side', 'trailing: CheinSpace.side', '.refreshable {'):
            self.assertIn(kept, rows)
        card = body.split('private func nodeBriefCard(node: PlayNode)', 1)[1].split('private func nodeBriefSection', 1)[0]
        self.assertNotIn('cyDomainCard', card)
        self.assertNotIn('leading: 0', card)

    def test_status_card_only_for_new_state_and_without_the_name(self):
        body = node_view()
        brief = body.split('private func nodeBriefSection', 1)[1].split('private func legacyHintSection', 1)[0]
        self.assertIn('if PlayStationStatusCardGate.shows(state) {', brief)
        self.assertIn('CYTaskStatusCard(title: appLocalized("playx.player.stationTask", locale: locale), state: state, showsActions: false)', brief)
        self.assertNotIn('title: node.playerName', brief)
        gate = read('App/PlayExperienceView.swift').split('enum PlayStationStatusCardGate {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('case .submitting, .retryableFailure, .offlineAwaitingSync: return true', gate)
        self.assertIn('case .locked, .available, .completed: return false', gate)

    def test_hint_entry_sits_under_the_answer(self):
        body = node_view()
        answer = body.split('private func nodeAnswerSection', 1)[1].split('private func nodeHelpAndHintSections', 1)[0]
        field = answer.index('.accessibilityIdentifier("playx.answer.field")')
        entry = answer.index('if helpEnabled || skippedHere { helpEntry }')
        self.assertLess(field, entry)
        self.assertLess(entry, answer.index('CYResultButton(submitTitle'))
        helps = body.split('private func nodeHelpAndHintSections', 1)[1].split('private func nodeSensorAndDeviceSections', 1)[0]
        self.assertIn('!= .answer {\n            Section { helpEntry }', helps)
        self.assertNotIn('Section("playHelp.title")', helps)
        entry_view = body.split('private var helpEntry: some View {', 1)[1].split('private func legacyHintSection', 1)[0]
        for kept in ('Button("playx.hints.ask")', 'showHelpPanel = true', 'HintReadyPulse(', 'accessibilityIdentifier("playHelp.open")',
                     'CYSpacing.minTouchTarget', 'noteIdleReached()'):
            self.assertIn(kept, entry_view)
        strings = catalogue()
        self.assertEqual(value(strings, 'playx.hints.ask', 'zh-Hans'), '要个提示')

    def test_device_cancel_and_task_names(self):
        device = read('App/PlayDeviceTaskViews.swift')
        self.assertIn('if PlayDeviceTaskSection.hasSomethingToCancel(busy: model.busy, hasOutput: model.output != nil) {\n'
                      '                    Button("playx.cancel", role: .cancel) { model.cancel() }', device)
        self.assertIn('nonisolated static func hasSomethingToCancel(busy: Bool, hasOutput: Bool) -> Bool { busy || hasOutput }', device)
        strings = catalogue()
        self.assertEqual((value(strings, 'playx.device.motion', 'zh-Hans'), value(strings, 'playx.device.motion', 'en')), ('动作', 'Motion'))
        self.assertEqual((value(strings, 'playx.device.scan', 'zh-Hans'), value(strings, 'playx.device.scan', 'en')), ('扫码', 'Scan'))

    def test_recording_lines_and_sound_confirmation(self):
        clip = read('App/PlayAudioClipView.swift')
        self.assertIn('Text(LocalizedStringKey(Self.retryKey(failureReason: model.failureReason)))', clip)
        self.assertIn('case "duration_below_minimum": return "playx.audioClip.retryShort"', clip)
        self.assertIn('case "interrupted": return "playx.audioClip.retryInterrupted"', clip)
        tone = clip.split('private var statusTone: CYStatusTone {', 1)[1].split('\n    }\n', 1)[0]
        self.assertNotIn('.success', tone)
        self.assertNotIn('.info', tone)
        strings = catalogue()
        self.assertEqual(value(strings, 'playx.audioClip.retryShort', 'zh-Hans'), '录音时间太短，请重录')
        self.assertEqual(value(strings, 'playx.audioClip.retryShort', 'en'), 'Too short. Record again.')
        self.assertEqual(value(strings, 'playx.audioClip.retryInterrupted', 'zh-Hans'), '录音中断，请重录')
        self.assertEqual(value(strings, 'playx.audioClip.retryInterrupted', 'en'), 'Interrupted. Record again.')
        audio = read('App/PlatformConsumerViews.swift').split('@MainActor struct PlatformAudioConsumerView: View {', 1)[1]
        audio = audio.split('@MainActor struct PlatformExternalMapButton', 1)[0]
        self.assertNotIn('url.host', audio)
        self.assertIn('message: nil,', audio)

if __name__ == '__main__':
    unittest.main()
