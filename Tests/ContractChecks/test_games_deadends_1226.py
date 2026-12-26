"""games-1226 Q: the small dead ends of a play stay repaired.

Source checks only; nothing is compiled or run here.
"""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


HINT = read('App/NativeR2/CityOrientation/CityOrientationHintSheet.swift')
PUNCH = read('App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift')
LOBBY = read('App/NativeR2/CityOrientation/CityOrientationTeamLobbyView.swift')
RECORDS = read('App/PlayThemeRecordsView.swift')
SENSOR = read('App/PlayKitSensorChallengeView.swift')


class PlayDeadEnds(unittest.TestCase):
    def test_hint_and_stop_sheets_have_a_native_close_button(self):
        for source, name in ((HINT, 'hint'), (PUNCH, 'punch')):
            body = between(source, 'var body: some View {', '.presentationDetents(')
            self.assertIn('NavigationStack {', body)
            bar = body.split('ToolbarItem(placement: .cancellationAction) {', 1)[1]
            self.assertIn('Button("nativeR2.city.close") { dismiss() }', bar)
            self.assertIn(f'"nativeR2.city.{name}.close"', bar)
        # The hint sheet inside a game already had its button.
        self.assertIn('Button("nativeGames.done", action: close)', read('App/NativeR2/Games/NativeGameHintSheet.swift'))

    def test_the_stop_sheet_offers_a_scan_only_where_the_stop_takes_one(self):
        rule = between(PUNCH, 'static func takesStationCode(', '\n    }\n')
        self.assertIn('case .arrive: return hasStationCodes', rule)
        self.assertIn('node.needGPS == true && hasStationCodes', rule)
        self.assertEqual(PUNCH.count('!gameComesFirst'), 2)
        # The route-wide fact is read by that rule alone; every scan button and line follows the rule.
        note = between(PUNCH, 'private func locationNote(', 'private var enableLocationButton')
        self.assertNotIn('hasStationCodes', note)
        self.assertIn('scanArrives, PlayArrivalAccuracy.isLow(', note)
        self.assertNotIn('hasStationCodes', between(PUNCH, 'private func lockKey(', '\n    }\n'))

    def test_removing_a_teammate_has_a_visible_menu_with_the_same_question(self):
        rows = between(LOBBY, 'ForEach(detail.members) { member in', 'if detail.leader == true')
        self.assertIn('if canRemove { memberMenu(member, remove: remove) }', rows)
        self.assertIn('Button("team.remove", role: .destructive) { model.prepare(remove) }', rows)
        menu = between(LOBBY, 'private func memberMenu(', '\n    }\n')
        self.assertIn('Button(role: .destructive) { model.prepare(remove) }', menu)
        self.assertIn('minHeight: CYSpacing.minTouchTarget', menu)
        self.assertIn('.disabled(model.actionLocked)', menu)
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        for key in ('nativeR2.city.lobby.memberActions %@', 'nativeR2.city.lobby.memberActions.unnamed'):
            for language in ('en', 'zh-Hans'):
                self.assertTrue(strings[key]['localizations'][language]['stringUnit']['value'])

    def test_signed_out_play_records_offer_sign_in(self):
        rule = between(RECORDS, 'private var signIn: (() -> Void)? {', '\n    }\n')
        self.assertIn('session.account == nil', rule)
        self.assertIn('rootSignIn.signedOutAction(fallback: rootTabSwitch)', rule)
        self.assertEqual(RECORDS.count('signedOutState('), 3)
        # Two sheets never stack: the result sheet goes first.
        self.assertIn('signedOutState { signsInAfterCard = true; model.closeCard() }', RECORDS)
        self.assertIn('onDismiss: { openSignInAfterCard() }', RECORDS)
        self.assertIn('.task(id: ObjectIdentifier(model))', RECORDS)

    def test_a_sensor_sample_writes_the_phase_only_when_it_changes(self):
        ingest = between(SENSOR, 'private func ingest(', 'private func follow(')
        self.assertNotIn('phase = ', ingest)
        self.assertEqual(ingest.count('follow('), 4)
        self.assertIn('if phase != next { phase = next }', SENSOR)


if __name__ == '__main__':
    unittest.main()
