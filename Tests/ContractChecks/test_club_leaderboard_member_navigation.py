"""P045 public-profile routing SOURCE checks, not Swift/Apple runtime evidence."""
from pathlib import Path
import hashlib
import json
import os
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]


def route_contract(source):
    helper = source.split('struct ClubLeaderboardMemberRoute:', 1)[1].split('struct ClubGovernanceReadView:', 1)[0]
    for token in [
        'context.operation == .leaderboard', 'context.accepts(snapshot)', 'viewer.isSignedIn',
        'clubID > 0', 'snapshot.permissions?.allows(ClubGovernanceRead.leaderboard.permission, scope: context.scope) == true',
        'profile.reader.isConfigured', 'profile.reader.identity.accountID == viewer.accountID',
        'profile.reader.identity.epoch == viewer.epoch', '(1...9_007_199_254_740_991).contains(memberID)',
        'row["clubId"] == .null || row["clubId"].int == clubID', 'rows.contains(row)',
        'rows.filter({ $0["memberId"].int == memberID }).count == 1',
        'self.context == context', 'self.snapshotGeneration == snapshotGeneration', 'snapshot == source',
        'profile.reader.identity == profileIdentity', 'profile.reader.presentationRevision == profileRevision',
        'ObjectIdentifier(profile.reader) == profileReaderIdentity',
        'ObjectIdentifier(profile.squareReader) == squareReaderIdentity', 'profile.squareReader.scope == squareScope',
    ]:
        if token not in helper:
            raise ValueError('Missing public-route fence: ' + token)
    if helper.count('profile.reader.isConfigured') != 2:
        raise ValueError('Both creation and current-selection paths must check configuration')
    return helper


class ClubLeaderboardMemberNavigationTests(unittest.TestCase):
    def source(self): return (ROOT / 'App/ClubGovernanceViews.swift').read_text()
    def test_positive_scoped_route_contract(self):
        route_contract(self.source())
    def test_every_new_route_fence_rejects_a_source_mutation(self):
        original = self.source()
        for token in ['context.operation == .leaderboard', 'context.accepts(snapshot)', 'viewer.isSignedIn',
                      'profile.reader.isConfigured', 'profile.reader.identity.accountID == viewer.accountID',
                      'profile.reader.identity.epoch == viewer.epoch', '(1...9_007_199_254_740_991).contains(memberID)',
                      'rows.contains(row)', 'rows.filter({ $0["memberId"].int == memberID }).count == 1',
                      'self.context == context', 'self.snapshotGeneration == snapshotGeneration',
                      'snapshot == source', 'profile.reader.identity == profileIdentity',
                      'profile.reader.presentationRevision == profileRevision',
                      'ObjectIdentifier(profile.reader) == profileReaderIdentity',
                      'ObjectIdentifier(profile.squareReader) == squareReaderIdentity', 'profile.squareReader.scope == squareScope']:
            with self.subTest(fence=token), self.assertRaises(ValueError):
                route_contract(original.replace(token, 'true', 1))
    def test_explicit_public_profile_button_preserves_existing_facts(self):
        source = self.source()
        branch = source.split('} else if let target = leaderboardMemberRoute(row) {', 1)[1].split('} else {', 1)[0]
        self.assertIn('ClubGovernanceFactRows(value: row, fields: ClubGovernanceFactRows.summaryFields, showUnknown: true)', branch)
        self.assertIn('Label("social.profile", systemImage: "person.crop.circle")', branch)
        self.assertIn('selectLeaderboardMember(target)', branch)
        self.assertIn('club.gov.leaderboard.profile.\\(target.memberID)', branch)
    def test_reuses_existing_reader_destination_and_defaults_to_no_profile(self):
        source = self.source()
        self.assertIn('@Environment(\\.clubEnrollmentProfile) private var leaderboardProfile', source)
        self.assertIn('SocialPublicProfileView(memberID: target.memberID, reader: profile.reader,', source)
        self.assertIn('squareReader: profile.squareReader, actions: profile.actions,', source)
        self.assertIn('static let defaultValue: ClubEnrollmentProfileContext? = nil', (ROOT / 'App/ClubEnrollmentView.swift').read_text())
        self.assertIn('enrollmentProfile: .init(reader: socialAccountReader, squareReader: squareReader', (ROOT / 'App/AppSession.swift').read_text())
    def test_duplicate_selection_and_covered_destination_recheck_current_scope(self):
        source = self.source()
        self.assertIn('guard leaderboardMember == nil, snapshotGeneration == generation, current(target) else { return }', source)
        self.assertIn('.onChange(of: current(target), initial: true)', source)
        self.assertIn('if !valid, leaderboardMember?.id == target.id { leaderboardMember = nil }', source)
        body = source.split('private func current(_ target: ClubLeaderboardMemberRoute)', 1)[1].split('private func current(_ target: ClubFeedClubRoute)', 1)[0]
        for token in ['identity == access.identity', 'access.isConfigured', 'snapshotContext == readContext', 'snapshotGeneration: snapshotGeneration']:
            self.assertIn(token, body)
    def test_refresh_and_identity_invalidation_clear_selection(self):
        source = self.source()
        load = source.split('private func load() async {', 1)[1].split('private func invalidateRead()', 1)[0]
        invalidate = source.split('private func invalidateRead()', 1)[1].split('private func current(', 1)[0]
        self.assertIn('leaderboardMember = nil', load)
        self.assertIn('leaderboardMember = nil', invalidate)
        # identity is part of readContext; every context change re-runs the sync that invalidates then reloads.
        self.assertIn('.task(id: readContext) { await synchronizeReadContext() }', source)
        sync = source.split('private func synchronizeReadContext() async {', 1)[1].split('private func', 1)[0]
        self.assertIn('} else { invalidateRead(); await load() }', sync)
        self.assertIn('identity: identity', source.split('private var readContext', 1)[1][:200])
    def test_no_new_transport_write_or_private_customer_destination(self):
        source = self.source()
        helper = route_contract(source)
        destination = source.split('.navigationDestination(item: $leaderboardMember)', 1)[1].split('.navigationDestination(item: $customerTopic)', 1)[0]
        for forbidden in ['URLSession', 'HTTPTransport', 'saveCustomer', 'operation: .customer', 'phoneText', 'paidAmount', 'tag-remark']:
            self.assertNotIn(forbidden, helper + destination)
        profile = (ROOT / 'App/SocialPublicProfileView.swift').read_text()
        self.assertIn('reader.publicProfile(memberID: memberID)', profile)
        self.assertIn('guard generation == run, key == captured else { return }; value = loaded', (ROOT / 'App/SocialAccountComponents.swift').read_text())
    def test_prior_customer_product_spans_are_exact_published_bytes(self):
        source = self.source()
        spans = [
            # Parity r2 (X1 / X3): this span runs into bodyNavigation, whose hero row and stacked failure sections were
            # replaced by the inline title and one failure block; the customer filter rows inside it are unchanged.
            ('            if operation == .customers {', '            if operation == .topicCustomers {', '34d83d6d6359781377693a8d0865213178c1678469d341040907f74ddc719c79'),  # G11: button styles only (system -> design-system)  # mp-states r3: only the apply guest 登录 opens the root sign-in sheet over the page (我的 tab as fallback); was 214d9c86. mp-club r3 pass 82: only the answer-sheet 正在取答案 row became CYSkeleton(.row) with the same key and club.gov.loading id; was 04227100. k60-states r3 F8: only the page-level CYLoadingState row became CYSkeleton(.row) with the same club.loading label and club.gov.loading id; was 4b617319. ds-consistency r3 run 67: only `.listRowBackground(Color.clear)` on the page-level loading row; was fb1e8829. ds-consistency r3 run 66: only the ContentUnavailableView actions wrapped in `CYStateActions`; was b46072db. ds-consistency r3 run 63: only `.listRowBackground(Color.clear)` on the page-level states; was 61edbbd8. ds-consistency r3 run 61: only `.controlSize(.large)` on the ContentUnavailableView states; was 96f926f2. ds-consistency r3 (P10): only the two silent loading spinners became CYLoadingState with the same keys/ids; was b6673c19.  # i18n r1 layout: only .pickerStyle(.segmented) -> .cyAdaptiveSegmented() (menu when English titles overflow); was af3b69eb.  # design P1 L7 (G-037): the roles reread toast is now `.clubIslandStatus` (top island, same text and tone); native-r2 club round 2 (6580945b5): ContentUnavailableView/ProgressView, segmented filter Picker, bar search; retry guards and identifiers unchanged  # fix-r8-club round 5: the roles reread-failure toast (CLB-r7-C-03) sits in this span. fix-r8-club: the customer filter is the MP chip row (CLB-customers-07). fix-r3-club-a: apply guest state (CLB-apply-08) and the answer-sheet loading/failure copy (CLB-topic-story-03, round 3) join this span; fix-r3-club-b round 4: the check-in read-failure states, the customer 编辑 button key and the 客户 bar title also sit in it (customer filter rows unchanged)
            # 4df2d6204: only the one-line `Shared read.` doc comment above load() joined this span (code unchanged).
            ('    @MainActor private func loadCustomersNow()', '    @MainActor private func load() async {', '8b3e17fc32550dbf23bde3d92acb94d92dbf7c4881d6b0fd3235f5b28b5130b7'),
            # fix-r3-club-b: this span also holds the notify retry footnote (CLB-notify-09/-10) and the check-in
            # error-phase guard (CLB-checkin-detail-03); the customer rows inside it are unchanged. Round 4: the customer
            # 编辑 button keeps 编辑标签与备注 as its VoiceOver label.
            ('        } else if operation == .customer {', '        } else {\n            if operation == .customers {', 'd8bac386687d6c109f8b27c26265038e911ee388293c68523d068756b0376a47'),  # mp-club r3 pass 2 (MP customer-detail wxml:82-99): the inline editor now owns the 标签与备注 section (editSection, rows passed in) so its heading reads 编辑标签与备注 + 取消; was 0ceaf7a1. native-r2 club round 2: only the paid-amount font token dropped; fix-r11 club-a CLB-customer-detail-04 (MP customer-detail/index.wxml:83-118): the 编辑 button became the inline editor (customerInlineEditor)
            ('/// P044 keyword-only scheduling.', '/// Mount independently of legacy', 'e8cb484913da5279582b5fca7ddca383463cdba56ba575eea22b8ecdf9238bd6'),  # swift6: only `nonisolated` on delayNanoseconds (constant read from the nonisolated init). Was f9fa4c8b. native-r2 club round 2: adds only the ClubCustomerKeywordSearch modifier (bar search, explicit submit)
        ]
        for start, end, expected in spans:
            text = source[source.index(start):source.index(end, source.index(start))]
            self.assertEqual(hashlib.sha256(text.encode()).hexdigest(), expected)
    def test_shared_localization_is_existing_bilingual_public_profile(self):
        strings = json.loads((ROOT / 'Resources/Localizable.xcstrings').read_text())['strings']
        for language in ['en', 'zh-Hans']:
            self.assertTrue(strings['social.profile']['localizations'][language]['stringUnit']['value'])
    def test_fixture_uses_matching_retained_readers_and_synchronizes_before_identity_publication(self):
        source = (ROOT / 'App/ClubGovernanceFixtureHost.swift').read_text()
        self.assertIn('profileReader.identity = .init(accountID: replacement.accountID, epoch: replacement.epoch)', source)
        switch = source.split('func switchAccount()', 1)[1]
        self.assertLess(switch.index('profileReader.identity ='), switch.index('identity = replacement'))
        self.assertIn('.environment(\\.clubEnrollmentProfile, store.leaderboardProfile)', source)
        self.assertTrue(source.startswith('#if DEBUG'))
    def test_leaderboard_fixture_omits_duplicate_floating_switch_bar(self):
        source = (ROOT / 'App/ClubGovernanceFixtureHost.swift').read_text()
        entries = source.split('ForEach([ClubGovernanceRead.customers', 1)[1].split('} label:', 1)[0]
        toolbar = entries.split('.toolbar {', 1)[1]
        self.assertIn('if !ProcessInfo.processInfo.arguments.contains("--club-leaderboard-scenario") {', toolbar)
        self.assertIn('ToolbarItem(placement: .bottomBar)', toolbar)
        self.assertEqual(source.count('.accessibilityIdentifier("club.gov.leaderboard.fixture.switch")'), 1)

    def test_public_profile_rechecks_parent_route_at_read_boundaries(self):
        destination = self.source().split('.navigationDestination(item: $leaderboardMember)', 1)[1].split('.navigationDestination(item: $customerTopic)', 1)[0]
        self.assertIn('isCurrent: { current(target) }', destination)
        source = (ROOT / 'App/SocialPublicProfileView.swift').read_text()
        self.assertIn('var isCurrent: @MainActor () -> Bool = { true }', source)
        load = source.split('SocialReadScreen(reader: reader, requestKey:', 1)[1].split('}) { profile in', 1)[0]
        guard = 'guard isCurrent() else { throw CancellationError() }'
        self.assertEqual(load.count(guard), 2)
        self.assertLess(load.index(guard), load.index('try await reader.publicProfile(memberID: memberID)'))
        self.assertLess(load.index('try await reader.publicProfile(memberID: memberID)'), load.rindex(guard))
        self.assertLess(load.rindex(guard), load.index('return loaded'))

    def test_route_models_and_real_view_tests_are_distinguished(self):
        unit = (ROOT / 'Tests/AppUnitTests/ClubLeaderboardMemberRouteTests.swift').read_text()
        ui = (ROOT / 'Tests/AppUITests/ClubLeaderboardMemberFlowTests.swift').read_text()
        self.assertEqual(unit.count('    func test'), 10)
        self.assertIn('Route/model tests only.', unit)
        self.assertIn('NOT_RUN', unit)
        self.assertEqual(ui.count('    func testLeaderboard'), 6)
        original = (ROOT / 'Tests/AppUITests/ClubGovernanceFlowTests.swift').read_bytes()
        self.assertEqual(hashlib.sha256(original).hexdigest(), 'b3e0bc85c9136198507944057d831021ce73e55ac229f01013c072c5388badc1')
        self.assertIn('final class ClubLeaderboardMemberFlowTests: XCTestCase', ui)
        self.assertIn('app.navigationBars.buttons.firstMatch.tap()', ui)
        self.assertIn('late.isInverted = true', ui)
        self.assertIn('for _ in 0..<2', ui)
    def test_mini_actual_public_member_navigation(self):
        root = os.environ.get('CHENGYIN_CLUB_LEADERBOARD_MINI_ROOT')
        if root is None:
            self.skipTest('NOT_RUN: private Mini source not supplied')
        root = Path(root)
        source = (root / 'pages/club/detail/index.js').read_text()
        wxml = (root / 'pages/club/detail/index.wxml').read_text()
        self.assertIn('catchtap="goMemberProfile" data-member-id="{{item.memberId}}"', wxml)
        start = source.index('  goMemberProfile(e) {')
        end = source.index('\n  },', start) + len('\n  }')
        method = source[start:end]
        script = r'''
const vm = require('vm');
const method = JSON.parse(process.argv[1]);
let routes = [];
const page = vm.runInNewContext('({' + method + '})', { wx: { navigateTo: v => routes.push(v.url) } });
page.data = {clubId: 81};
for (const canRead of [false, true]) {
  page.canReadCustomerProfile = () => canRead;
  page.openChoiceSheet = (_a, _b, _choices, select) => select({key: 'public'});
  routes = []; page.goMemberProfile({currentTarget: {dataset: {memberId: 704}}});
  if (JSON.stringify(routes) !== JSON.stringify(['/pages/userinfo/userinfo?userId=704'])) throw Error('wrong public route');
  routes = []; page.goMemberProfile({currentTarget: {dataset: {}}});
  if (routes.length) throw Error('missing member routed');
}
process.stdout.write('MINI_PUBLIC_MEMBER_ROUTE_4_SCENARIOS_PASS\n');
'''
        result = subprocess.run(['node', '-e', script, json.dumps(method)], capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('4_SCENARIOS_PASS', result.stdout)

if __name__ == '__main__': unittest.main()
