"""Offline source-contract and mount checks. No Swift compiler or live API claims."""
from pathlib import Path
import json, unittest
R = Path(__file__).resolve().parents[2]
def read(p): return (R / p).read_text()
class SquareReportContractChecks(unittest.TestCase):
    def test_exact_policy_submit_and_case_routes_are_separate_from_legacy(self):
        source = read('Core/SquareReportService.swift')
        for route in ['api/v1/community/capabilities', 'api/v1/community/reports', 'api/community-trust/reports/']:
            self.assertIn(route, source)
        for key in ['targetType', 'targetId', 'reasonCode', 'policyVersion', 'description', 'evidenceAssetIds', 'requestId']:
            self.assertIn('"' + key + '"', source)
        for forbidden in ['api/creativesquare/report', 'api/comment/report', 'api/club/', 'evidenceAssetIds": .array([.integer']:
            self.assertNotIn(forbidden, source)
    def test_versioned_subjects_need_read_generation_parent_and_version(self):
        source = read('Core/SquareReportContracts.swift')
        for token in ['post.generation == .communityV1', 'comment.communityPostID == post.id', 'postVersion', 'subject.post?.version == target.postVersion', 'description.utf16.count <= 2000']:
            self.assertIn(token, source)
        self.assertNotIn('init(_ source: SocialActionTarget)', source)
    def test_confirmation_revalidates_policy_context_and_persists_before_dispatch(self):
        source = read('Core/SquareReportCoordinator.swift')
        self.assertIn('fresh.sameContext(as: review.snapshot)', source)
        self.assertLess(source.index('journal.claim('), source.index('service.submit('))
        self.assertIn('!consumed.contains(review.id)', source)
        self.assertIn('value.id == receipt.id', source)
        # allin4-report-1226 (decided by ui-3): the one release is a business refusal whose exact
        # request read (`reports/mine?requestId=`) found nothing; no other path may unlock.
        self.assertEqual(source.count('journal.remove'), 1)
        settle = source[source.index('func submitSettlingRefusal'):]
        self.assertLess(settle.index('guard refusal.settlable'), settle.index('service.original('))
        self.assertLess(settle.index('if let stored { return stored }'), settle.index('journal.remove'))
    def test_normal_entry_keeps_default_off_and_never_uses_bare_v1_id_for_legacy_reads(self):
        host = read('App/AppSession.swift')
        self.assertIn('func squareReportContext()', host)
        self.assertIn('snapshot(target: target, generation: .communityV1)', host)
        self.assertNotIn('SquareReportService(offlineConfiguration:', host)
        self.assertNotIn('grant: .reviewedInjection', host)
        self.assertIn(r'.environment(\.squareReportContext, session.squareReportContext())', read('App/SessionSquareBrowserView.swift'))
        self.assertIn('contentGeneration: .communityV1', read('App/SquareBrowserView.swift'))
        detail = read('App/SquareDetailView.swift')
        self.assertIn('SquareReportTarget(post: post, comment: comment)', detail)
        self.assertIn('squareDetail(route: .init(id: id, generation: contentGeneration))', detail)
    def test_related_actions_and_workspace_keep_namespace(self):
        action = read('Core/SocialActionContracts.swift')
        for token in ['requiredGeneration', 'snapshot.post?.generation == requiredGeneration', 'communityComment', 'communityCommentLike', 'clientRequestId', 'parentId']:
            self.assertIn(token, action)
        workspace = read('Core/SquareWorkspaceContracts.swift')
        self.assertIn('guard sourceLane == lane', workspace)
        self.assertIn('lane: value.lane', read('Core/SquareWorkspaceCoordinator.swift'))
        self.assertIn('comment.generation == .communityV1', read('Core/SquareGovernanceService.swift'))
    def test_reason_keyboard_cancel_localizations_and_synthetic_capture_hooks(self):
        view = read('App/SquareReportView.swift')
        # e8673c4a4 rebuilt the flow as the live MP one: confirm first, then the server's reasons, one submit, one
        # result line. There is no typed description any more, so no keyboard and no separate review step.
        # An identity change still drops the loaded reasons and the pick before anything else can be sent.
        identity = view.split('.onChange(of: context?.access.identity) { _, _ in', 1)[1].split('\n        }\n', 1)[0]
        for token in ['generation += 1', 'actionTask?.cancel()', 'snapshot = nil', 'picked = nil', 'step = .waiting']:
            self.assertIn(token, identity)
        self.assertLess(identity.index('actionTask?.cancel()'), identity.index('snapshot = nil'))
        for token in ['squareReport.reasonCancel', 'squareReport.close', '.disabled(busy || picked == nil)', '.interactiveDismissDisabled(submitting)']:
            self.assertIn(token, view)
        for gone in ['TextField', 'TextEditor', 'description: description']:
            self.assertNotIn(gone, view)
        # Cancel on the first confirm closes the page; the reasons are read only after 举报 was accepted.
        confirm = view.split('.onChange(of: showsConfirm) { _, open in', 1)[1].split('\n        .cyToast', 1)[0]
        self.assertIn('if accepted {', confirm)
        self.assertIn('actionTask = Task { await load() }', confirm)
        self.assertIn('} else if step == .confirm {\n                dismiss()', confirm)
        fragment = json.loads(read('Resources/SquareReportLocalizations.fragment.json'))
        catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        for key, value in fragment.items():
            self.assertEqual(catalog[key], value)
            for locale in ['en', 'zh-Hans']: self.assertTrue(value['localizations'][locale]['stringUnit']['value'])
        self.assertTrue(read('App/SquareReportFixtureHost.swift').startswith('#if DEBUG'))
        self.assertIn('attachFixtureScreenshot', read('Tests/AppUITests/SquareReportFlowTests.swift'))
