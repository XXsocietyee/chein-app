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
        self.assertIn('Self.landed(node, in: snapshot, evidence: evidence) ? .confirmed(read)', live)
        landed = live.split('static func landed(', 1)[1].split('\n    }\n', 1)[0]
        self.assertLess(landed.index('if snapshot.isDone(node) { return true }'), landed.index('if case .answer = evidence { return false }'))
        self.assertLess(landed.index('if case .answer = evidence { return false }'), landed.index('return node.arrived == true'))

    def test_no_dead_sound_line_or_dead_sound_button(self):
        source = read('App/PlatformConsumerViews.swift')
        audio = struct_body(source, '@MainActor struct PlatformAudioHost: View {')
        self.assertIn('else if makeModel != nil { Label("platform.audio.gated", systemImage: "speaker.slash") }', audio)
        chapter = struct_body(source, '@MainActor struct PlatformChapterAudioHost: View {')
        self.assertIn('if makeModel != nil, let selection,', chapter)
        player = struct_body(source, '@MainActor struct NodeNarrationAVPlayer: View {')
        self.assertIn('if Self.playable(rawURL) {\n            Button(action: toggle)', player)
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if makeAudio == nil || PlatformChapterAudioSelection.resolve(snapshot: model.snapshot, nodeID: nodeID', page)

    def test_map_button_only_for_a_stop_with_a_place(self):
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if place.hasCoordinates {\n                    PlatformExternalMapHost(destination: place, scope: mediaScope, makeModel: makeExternalMaps)', page)

    def test_continue_without_photo_only_where_it_can_be_recorded(self):
        page = read('App/PlayExperienceView.swift')
        self.assertIn('if model.extras[node.id]?.photoCheckMode == "RECORD", advanced != nil {\n                Button("playkit.photo.continueWithout")', page)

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


if __name__ == '__main__':
    unittest.main()
