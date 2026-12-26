"""games-1224: the running play and its station page draw no dead control, false success or dead end.

Pins the repairs whose behaviour lives in view bodies (the Swift unit tests cover the decisions they call).
"""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def struct_body(source, decl):
    start = source.index(decl)
    nxt = re.search(r'\n(?:@MainActor )?(?:private )?(?:struct|final class|enum|extension) ', source[start + len(decl):])
    return source[start:start + len(decl) + (nxt.start() if nxt else len(source))]


class GamesPlayTruth1224(unittest.TestCase):
    def test_empty_play_mask_offers_reload_and_back(self):
        gate = read('CheinUI/Sources/L19Games/L19LivePlayGate.swift')
        default = gate.split('            default:', 1)[1].split('\n        .frame(', 1)[0]
        self.assertIn('Self.reloads(registered: model.liveRegistered, params: model.routeParams)', default)
        self.assertIn('primary: L19Copy.reload.text(lang)', default)
        self.assertIn('await model.loadLivePlay()', default)
        self.assertIn('secondary: L19Copy.back.text(lang)', default)

    def test_an_answer_lands_only_by_a_done_station(self):
        live = read('App/CheinDataL19GamesLive.swift')
        self.assertIn('Self.landed(node, in: snapshot, evidence: evidence) ? .confirmed(read) : .pending(read)', live)
        submit = live.split('private func submit(scope:', 1)[1].split('static func landed(', 1)[0]
        self.assertNotIn('.rejected(.server(""), read: read)', submit)
        landed = live.split('static func landed(', 1)[1].split('\n    }\n', 1)[0]
        self.assertLess(landed.index('if snapshot.isDone(node) { return true }'), landed.index('if case .answer = evidence { return false }'))
        self.assertLess(landed.index('if case .answer = evidence { return false }'), landed.index('return node.arrived == true'))

    def test_only_a_sent_command_waits_for_confirmation(self):
        live = read('App/CheinDataL19GamesLive.swift')
        submit = live.split('private func submit(scope:', 1)[1].split('static func landed(', 1)[0]
        unsent = submit.index('if let unsent = runtime.submitUnsent { return Self.unsent(unsent) }')
        self.assertLess(submit.index('await runtime.submit(review)'), unsent)
        self.assertNotIn('.pending(', submit[submit.index('await runtime.submit(review)'):unsent])
        mapping = submit.split('static func unsent(', 1)[1]
        self.assertNotIn('.pending(', mapping)
        arrive = live.split('func l19Arrive(scope:', 1)[1].split('\n    }\n', 1)[0]
        self.assertLess(arrive.index('if let unsent = arrival.unsent { return Self.unsent(unsent) }'), arrive.index('switch arrival.phase'))
        core = read('Core/PlayExperienceCoordinator.swift')
        self.assertEqual(core.count('submitUnsent = nil'), 1)
        self.assertIn('sent = true; submitUnsent = nil', core)

    def test_no_dead_sound_line_or_dead_sound_button(self):
        source = read('App/PlatformConsumerViews.swift')
        audio = struct_body(source, '@MainActor struct PlatformAudioHost: View {')
        self.assertIn('else if makeModel != nil { Label("platform.audio.gated", systemImage: "speaker.slash") }', audio)
        chapter = struct_body(source, '@MainActor struct PlatformChapterAudioHost: View {')
        self.assertIn('if makeModel != nil, let selection,', chapter)
        player = struct_body(source, '@MainActor struct NodeNarrationAVPlayer: View {')
        self.assertIn('if Self.playable(rawURL) {\n            VStack(alignment: .leading, spacing: 4) {\n                Button(action: toggle)', player)
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if makeAudio == nil || PlatformChapterAudioSelection.resolve(snapshot: model.snapshot, nodeID: nodeID', page)

    def test_map_button_only_for_a_stop_with_a_place(self):
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if place.hasCoordinates {\n                    PlatformExternalMapHost(destination: place, scope: mediaScope, makeModel: makeExternalMaps)', page)

    def test_continue_without_photo_only_where_it_can_be_recorded(self):
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if model.extras[node.id]?.photoCheckMode == "RECORD", let advanced {\n                PlayContinueWithoutPhoto(advanced: advanced)', page)
        # Said only after the server recorded it; an open request is checked, then repeated with its own key.
        control = struct_body(page, '@MainActor struct PlayContinueWithoutPhoto: View {')
        self.assertIn('recorded: advanced.state?.playKit["photoCheck"]["passed"].bool == true)', control)
        self.assertIn('Task { await advanced.recover() }', control)
        self.assertIn('Task { await advanced.retryExact() }', control)
        self.assertNotIn('continuedWithoutPhoto', page)

    def test_an_unsent_submission_and_an_unended_run_say_so(self):
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if model.phase == .reviewing { model.cancelReview() }', page)
        self.assertIn('PlayUnsentLine.text(model.submitUnsent, locale: locale)', page)
        ending = page.split('private func endRunAndOpenFinish() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertLess(ending.index('playx.run.end.failed'), ending.index('finishScreen = true'))
        self.assertEqual(page.count('.cyToast(verbatimMessage: $runEndLine)'), 2)

    def test_appeal_section_says_only_what_is_true(self):
        tail = read('App/PlayCreatorTailViews.swift')
        section = struct_body(tail, '@MainActor struct PlayGuardAppealSection: View {')
        self.assertNotIn('guard.unavailable', section)
        self.assertIn('} else if Self.awaitsDecision(entry.result?.appealState) {', section)
        self.assertIn('Text(LocalizedStringKey(Self.readKey(entry.note)), tableName: tailTable)', section)
        strings = read('Resources/PlayCreatorTail.xcstrings')
        block = strings.split('"guard.readFailed": {', 1)[1].split('\n    },\n', 1)[0]
        self.assertIn('"value": "加载失败"', block)
        self.assertIn('"value": "Couldn\'t load"', block)

    def test_unavailable_play_is_ended_only_when_the_route_says_so(self):
        model = read('CheinUI/Sources/L19Games/L19Model.swift')
        self.assertIn('show(read.over ? "ended" : "empty")', model)
        live = read('App/CheinDataL19GamesLive.swift')
        self.assertIn('over: PlayRunRouteNotice.of(snapshot.route) == .ended,', live)
        self.assertIn('unavailableNote: PlayRunRouteNotice.timeLine(result)', live)
        gate = read('CheinUI/Sources/L19Games/L19LivePlayGate.swift')
        self.assertIn('L19Mask(message: Self.message(model.livePlay, lang: lang), primary: L19Copy.reload.text(lang)', gate)

    def test_back_without_an_exit_says_nothing(self):
        model = read('CheinUI/Sources/L19Games/L19Model.swift')
        back = model.split('    func back(quietly: Bool = false) {', 1)[1].split('\n    }\n', 1)[0]
        self.assertNotIn('leftHere', back)
        self.assertIn('CheinRoute.exitRoute()', back)

    def test_sound_failure_says_so_and_resets_the_button(self):
        player = struct_body(read('App/PlatformConsumerViews.swift'), '@MainActor struct NodeNarrationAVPlayer: View {')
        self.assertIn('Text("mp.common.loadFailed")', player)
        self.assertIn('AVPlayerItem.failedToPlayToEndTimeNotification', player)
        self.assertIn('for await status in item.publisher(for: \\.status).values where status == .failed {', player)
        fail = player.split('private func fail() {', 1)[1].split('\n    }', 1)[0]
        for line in ('player = nil', 'playing = false', 'failed = true'):
            self.assertIn(line, fail)

    def test_appeal_mismatch_and_storage_texts(self):
        section = struct_body(read('App/PlayCreatorTailViews.swift'), '@MainActor struct PlayGuardAppealSection: View {')
        self.assertIn('if entry.note == .readFailed || entry.note == .originMismatch {', section)
        strings = read('Resources/PlayCreatorTail.xcstrings')
        for key, zh, en in (('guard.originMismatch', '记录已更新', 'The record has changed'),
                            ('guard.storageFailed', '保存失败，请稍后重试', "Couldn't save. Try again later.")):
            block = strings.split('"%s": {' % key, 1)[1].split('\n    },\n', 1)[0]
            self.assertIn('"value": "%s"' % zh, block)
            self.assertIn('"value": "%s"' % en, block)

    def test_station_page_without_a_runtime_reloads(self):
        page = struct_body(read('App/PlayExperienceView.swift'), '@MainActor struct PlayLiveStationPage: View {')
        self.assertNotIn('"playx.disabled"', page)
        self.assertIn('CYEmptyState(systemImage: "gamecontroller", "mp.common.loadFailed", actionTitle: "mp.common.reload",', page)
        self.assertIn('action: { reloads += 1 })', page)
        self.assertIn('.id(reloads)', page)

    def test_audio_clip_confirmation_opens_on_its_page(self):
        page = read('App/PlayExperienceView.swift')
        clip = page.split('PlayAudioClipStreamView(', 1)[1].split('.accessibilityIdentifier("playx.audioClip.open")', 1)[0]
        self.assertIn('.modifier(reviewConfirm)', clip)
        self.assertIn('nodeWithOutcomes(context: context)\n            .modifier(reviewConfirm)', page)

    def test_issue_report_only_where_it_can_be_taken(self):
        stage = read('App/PlayGameStageViews.swift')
        self.assertIn('if PlayStageAnalyticsGate.enabled, analytics != nil {', stage)
        self.assertIn('if PlayStageAnalytics.track(analytics, .stageIssueReport, nodeID: nodeID, kit: kit, issueKind: kind) {\n                            recorded = "playkit.issue.recorded"', stage)

    def test_review_row_with_its_content_shown_is_not_an_enabled_button(self):
        panel = read('App/PlayHelpLadderPanel.swift')
        self.assertIn('.disabled(!row.tappable || model.busy || Self.showsAlready(row))', panel)
        self.assertIn("row.state == .review && row.content != nil && !row.pending", panel)

    def test_kit_continue_reason_has_no_payment(self):
        runtime = read('Core/PlayAdvancedRuntime.swift')
        reason = runtime.split('public enum DisabledCallToAction {', 1)[1].split('\n}\n', 1)[0]
        self.assertNotIn('收款', reason)
        self.assertIn('"暂时无法继续，请稍后重试"', reason)

    def test_empty_questionnaire_is_not_drawn(self):
        views = read('App/PlayPreferenceViews.swift')
        self.assertIn('model.phase == "ready" && model.steps.isEmpty && model.inheritedTags.isEmpty && model.submission == nil', views)
        self.assertIn('.onChange(of: Self.nothingToAsk(model)) { _, empty in if empty { dismiss() } }', views)
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if let preference, node.validationMethod == 6, !PlayPreferenceView.nothingToAsk(preference) {', page)

    def test_stop_that_cannot_be_completed_offers_refresh(self):
        device = struct_body(read('App/PlayDeviceTaskViews.swift'), '@MainActor struct PlayDeviceTaskSection: View {')
        self.assertNotIn('playx.merchant.consentGate', device)
        self.assertNotIn('Text("playx.unsupported")', device)
        self.assertIn('Text("playx.stop.cannotComplete")', device)
        self.assertIn('CYPillButton("playx.refresh"', device)
        self.assertIn('onRefresh: { Task { await model.load() } }) }', read('App/PlayExperienceView.swift'))
        strings = read('Resources/Localizable.xcstrings')
        block = strings.split('"playx.stop.cannotComplete": {', 1)[1].split('\n    },\n', 1)[0]
        self.assertIn('"value": "本站暂时无法完成"', block)
        self.assertIn('"value": "This stop can\'t be completed right now"', block)

if __name__ == '__main__':
    unittest.main()
