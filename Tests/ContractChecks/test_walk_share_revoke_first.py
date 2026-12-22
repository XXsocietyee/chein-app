"""ui-1 walk-share (review on #700): source-structure checks only. No Swift compiler, simulator or live service is run.

1. Every App call that makes a share link (`publisher.publish(`) goes through the shared revoke-first step
   (`RoamShareRevokeFirst.publish` or `SocialRoamCapabilities.walkShareFlow`, both Core `RoamWalkShareFlow`), so a
   failed 停止分享 is retried first and no new link is made while it still fails.
2. The share sheet offers two audiences only (获得链接的人 / 仅自己): the route has no audience and the app cannot limit a
   link to Moments, so there is no 朋友 choice.
"""
import pathlib, re, unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
GUARDS = ('RoamShareRevokeFirst.publish(', 'walkShareFlow')


class WalkShareRevokeFirstTests(unittest.TestCase):
    def test_every_app_link_publish_retries_a_pending_revoke_first(self):
        calls = 0
        for path in sorted((ROOT / 'App').rglob('*.swift')):
            text = path.read_text()
            for m in re.finditer(r'\bpublisher\.publish\(', text):
                calls += 1
                window = text[max(0, m.start() - 400):m.start()]
                self.assertTrue(any(g in window for g in GUARDS),
                                f'{path.relative_to(ROOT)}: share link published without the revoke-first step')
        self.assertGreaterEqual(calls, 3)  # RoamShareLinkRow, RoamSessionShareSheet, RecordShareLive

    def test_core_step_revokes_before_publishing(self):
        core = (ROOT / 'Core/RoamShareSnapshotPublisher.swift').read_text()
        body = core[core.index('public func publishAfterPendingRevoke'):]
        body = body[:body.index('\n    }\n')]
        self.assertLess(body.index('await revoke()'), body.index('await makeLink()'))
        self.assertIn('return .revokeStillPending', body)

    def test_share_sheet_has_no_friends_audience(self):
        sheet = (ROOT / 'CheinUI/Sources/L04Passport/RecordShareSheet.swift').read_text()
        self.assertIn('case withLink, onlyMe', sheet)
        for word in ('朋友圈', '"朋友"', 'friends'):
            self.assertNotIn(word, sheet)
        core = (ROOT / 'Core/RoamShareSnapshotPublisher.swift').read_text()
        self.assertIn('case withLink, onlyMe', core)

    def test_slider_steps_never_read_the_stored_history_again(self):
        # Review on #700: RecordShareLive reads the history once when the sheet opens; trims and the link reuse it.
        live = (ROOT / 'App/CheinDataL04PassportLive.swift').read_text()
        cls = live[live.index('final class RecordShareLive'):]
        cls = cls[:cls.index('\nextension View')]
        self.assertEqual(cls.count('roamExperienceReader.history()'), 1)
        self.assertEqual(cls.count('readRecord('), 2)  # its definition and the one call
        walk = cls[cls.index('func recordShareWalk'):cls.index('func recordShareKept')]
        self.assertIn('readRecord(runID)', walk)
        sheet = (ROOT / 'CheinUI/Sources/L04Passport/RecordShareSheet.swift').read_text()
        body = sheet[sheet.index('@MainActor public struct RecordShareSheet'):]
        self.assertNotIn('recordShareKept(', body.split('// MARK: - Samples')[0])
        self.assertIn('model.kept(step)', body)


if __name__ == '__main__':
    unittest.main()
