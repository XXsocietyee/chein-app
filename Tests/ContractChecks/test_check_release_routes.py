"""Release route review 12-22: tests for Tests/ContractChecks/check_release_routes.py and
tools/export_server_routes.py. Standard library only; git is needed for the exporter fixtures."""
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'Tests' / 'ContractChecks'))
sys.path.insert(0, str(ROOT / 'tools'))

import check_release_routes as check  # noqa: E402
import export_server_routes as export  # noqa: E402

# Looked up by hand in chengyin origin/master ebff74be (controller, class-level + method-level mapping, HTTP method).
HAND_CHECKED = [
    'POST /api/v1/community/reports',              # ApiCommunityPostController @RequestMapping("/api/v1/community") @PostMapping("/reports")
    'POST /api/v1/community/appeals',              # same controller @PostMapping("/appeals")
    'GET /api/v1/community/capabilities',          # same controller @GetMapping("/capabilities") @Anonymous
    'GET /api/v1/community/feeds/{}',              # @GetMapping("/feeds/{mode}")
    'GET /api/v1/community/posts/{}',              # @GetMapping("/posts/{id}")
    'GET /api/v1/community/posts/{}/comments',     # @GetMapping("/posts/{id}/comments")
    'GET /api/v1/community/me/enforcements',       # @GetMapping("/me/enforcements")
    'GET /api/v1/community/reference-options/{}',  # @GetMapping("/reference-options/{type}")
    'PATCH /api/v1/community/posts/{}',            # @PatchMapping("/posts/{id}")
    'DELETE /api/v1/community/posts/{}/actions/{}',  # @DeleteMapping("/posts/{id}/actions/{type}")
    'POST /api/user/update',                       # ApiUmsMemberController @RequestMapping("/api/user") @PostMapping("/update")
    'POST /api/merchant/access/me',                # ApiMerchantOperatorController @RequestMapping("/api/merchant") @PostMapping("/access/me")
    'POST /api/merchant/dashboard',                # ApiMerchantController @RequestMapping("/api/merchant") @PostMapping("/dashboard")
    'POST /api/merchant/finance/overview',         # ApiMerchantController @PostMapping("/finance/overview")
    'POST /api/merchant/desk/arrivals/today',      # ApiMerchantDeskController @RequestMapping("/api/merchant/desk") @PostMapping("/arrivals/today")
    'POST /api/merchant/aftercare/detail',         # ApiMerchantAftercareController @RequestMapping("/api/merchant/aftercare") @PostMapping("/detail")
    'POST /api/merchant/crm/customers/{}/detail',  # ApiMerchantCrmController @PostMapping("/customers/{customerMemberId}/detail")
    'POST /api/merchant/reviews/manage',           # ApiMerchantReviewController @RequestMapping("/api/merchant/reviews") @PostMapping("/manage")
    'POST /api/merchant/city-node/list',           # ApiMerchantNodeController @RequestMapping("/api/merchant/city-node") @PostMapping("/list")
    'POST /api/merchant/predict/inbox',            # ApiPredictSettleController @RequestMapping("/api/merchant/predict") @PostMapping("/inbox")
    'POST /api/external-game/submissions',         # ApiExternalGameController @RequestMapping("/api/external-game") @PostMapping("/submissions")
    'GET /api/external-game/submissions/mine',     # @GetMapping("/submissions/mine")
    'GET /api/external-game/submissions/{}',       # @GetMapping("/submissions/{id}")
    'POST /api/external-game/submissions/{}/cancel',  # @PostMapping("/submissions/{id}/cancel")
    'GET /api/external-game/catalog',              # @GetMapping("/catalog")
    'GET /api/external-game/signing-key',          # @GetMapping("/signing-key")
    'POST /api/external-game/reports',             # @PostMapping("/reports")
    'POST /api/im/send',                           # ApiImController @RequestMapping("/api/im") @PostMapping("/send")
    'POST /api/im/send-receipt',                   # @PostMapping("/send-receipt")
    'POST /api/club/chat',                         # ApiClubController @RequestMapping("/api/club") @PostMapping("/chat")
    'POST /api/club/admission/receipt',            # ApiClubController @PostMapping("/admission/receipt")
    'POST /api/club/roles/assign-receipt',         # ApiClubRoleController @RequestMapping("/api/club") @PostMapping("/roles/assign-receipt")
    'POST /api/roam/session/records',              # ApiRoamController @RequestMapping("/api/roam") @PostMapping("/session/records")
    'POST /api/community-trust/reports/submit',    # ApiCommunityTrustController @PostMapping("/reports/submit")
    'POST /api/coop/complaint/topics',             # ApiCoopController @RequestMapping("/api/coop") @PostMapping("/complaint/topics")
    'GET /api/topic/publish-status',               # ApiTopicStateKeyController @RequestMapping("/api/topic") @GetMapping("/publish-status")
    'POST /api/workshop/purchased/list',           # ApiWorkshopController @PostMapping({"/purchased/list", ...}) array
]
# Looked up by hand: no mapping on master.
HAND_ABSENT = ['/api/topic/edit-requests/read', '/api/topic/edit-requests/submit',
               '/api/topic/edit-requests/resume-post-processing', '/api/external-game/sessions/start',
               '/api/external-game/orders']


class ExportedRoutesFile(unittest.TestCase):
    def setUp(self):
        self.data = json.loads((ROOT / check.SERVER).read_text())

    def test_holds_only_the_commit_and_sorted_routes(self):
        self.assertEqual(set(self.data), {'commit', 'routes'})
        self.assertRegex(self.data['commit'], r'^[0-9a-f]{40}$')
        routes = self.data['routes']
        self.assertEqual(routes, sorted(set(routes)))
        self.assertGreater(len(routes), 1000)
        for route in routes:
            self.assertRegex(route, r'^(GET|POST|PUT|DELETE|PATCH) /[^\s:]*$')
            self.assertNotIn('.java', route)
            self.assertNotIn('://', route)

    def test_hand_checked_routes(self):
        self.assertGreaterEqual(len(HAND_CHECKED), 30)
        routes = set(self.data['routes'])
        for route in HAND_CHECKED:
            self.assertIn(route, routes)
        server = check.Server(self.data['routes'])
        for path in HAND_ABSENT:
            self.assertEqual(server.methods(path), set(), path)

    def test_the_reviewed_list_and_the_checked_in_master_agree_on_the_commit(self):
        source = (ROOT / check.REVIEWED).read_text()
        self.assertIn(f'masterCommit = "{self.data["commit"]}"', source)


JAVA = {
    'svc/src/main/java/a/web/Paths.java': '''
        package a.web;
        public final class Paths {
            public static final String BASE = "/api/const";
            public static final String PART = "/part";
            public static final String CHILD = PART + "/child";
        }''',
    'svc/src/main/java/a/web/ApiOneController.java': '''
        package a.web;
        import org.springframework.web.bind.annotation.*;
        @RestController
        @RequestMapping("/api/one")
        public class ApiOneController {
            static final String LOCAL = "/local";
            @GetMapping("/list") public Object list() { return null; }
            @PostMapping(value = "/save") public Object save() { return null; }
            @PostMapping({"/a", "/b"}) public Object both() { return null; }
            @GetMapping(value = { "/", "/{userId:\\\\d+}" }) public Object root() { return null; }
            @RequestMapping(value = "/any") public Object any() { return null; }
            @RequestMapping(path = "/pick", method = {RequestMethod.GET, RequestMethod.DELETE}) public Object pick() { return null; }
            @RequestMapping(value = "/single", method = RequestMethod.PUT) public Object single() { return null; }
            @GetMapping(LOCAL) public Object local() { return null; }
            @PostMapping public Object bare() { return null; }
            @DeleteMapping("/items/{itemId}/tags/{tag}") public Object tag() { return null; }
            // @GetMapping("/commented-out")
            /* @PostMapping("/block-comment") */
            @PatchMapping(path = "/patch") public Object patch() { return "@GetMapping(\\"/in-string\\")"; }
        }''',
    'svc/src/main/java/a/web/ApiConstController.java': '''
        package a.web;
        import org.springframework.web.bind.annotation.*;
        @org.springframework.web.bind.annotation.RestController
        @RequestMapping(Paths.BASE)
        public class ApiConstController {
            @PostMapping(Paths.CHILD + "/x") public Object x() { return null; }
            @GetMapping() public Object root() { return null; }
        }''',
    'svc/src/main/java/a/web/PlainController.java': '''
        package a.web;
        import org.springframework.stereotype.Controller;
        @Controller
        public class PlainController {
            @RequestMapping(value = "/page", method = RequestMethod.POST) public String page() { return "x"; }
        }''',
    'svc/src/main/java/a/web/NotAController.java': '''
        package a.web;
        public class NotAController {
            @GetMapping("/not-a-route") public Object x() { return null; }
        }''',
    'svc/src/test/java/a/web/ApiTestOnlyController.java': '''
        package a.web;
        @RestController
        @RequestMapping("/api/test-only")
        public class ApiTestOnlyController { @GetMapping("/x") public Object x() { return null; } }''',
}


class Exporter(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = pathlib.Path(tempfile.mkdtemp())
        for name, body in JAVA.items():
            path = cls.tmp / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(textwrap.dedent(body))
        git = ['git', '-C', str(cls.tmp), '-c', 'user.name=t', '-c', 'user.email=t@example.invalid']
        subprocess.run(git[:3] + ['init', '-q', '-b', 'master'], check=True)
        subprocess.run(git + ['add', '.'], check=True)
        subprocess.run(git + ['commit', '-q', '-m', 'fixture'], check=True)
        cls.result, cls.warnings = export.export(cls.tmp, 'master')

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def test_mapping_forms(self):
        routes = set(self.result['routes'])
        expected = {
            'GET /api/one/list', 'POST /api/one/save', 'POST /api/one/a', 'POST /api/one/b',
            'GET /api/one', 'GET /api/one/{}', 'GET /api/one/local', 'POST /api/one', 'PATCH /api/one/patch',
            'GET /api/one/pick', 'DELETE /api/one/pick', 'PUT /api/one/single',
            'DELETE /api/one/items/{}/tags/{}',
            'POST /api/const/part/child/x', 'GET /api/const', 'POST /page',
        } | {f'{m} /api/one/any' for m in export.ALL_METHODS}
        self.assertEqual(routes, expected)
        self.assertEqual(self.warnings, [])

    def test_output_shape(self):
        self.assertEqual(set(self.result), {'commit', 'routes'})
        self.assertRegex(self.result['commit'], r'^[0-9a-f]{40}$')
        self.assertEqual(self.result['routes'], sorted(self.result['routes']))

    def test_normalize(self):
        self.assertEqual(export.normalize('/api//x/{id:\\d+}/'), '/api/x/{}')
        self.assertEqual(export.normalize('api/x/42'), '/api/x/{}')
        self.assertEqual(check.normalize('api/x/{}?limit=2'), '/api/x/{}')


SWIFT_TEST_ONLY = '''
public enum TestHostOnlyRouteAdmission {
    public static let rawPaths: [String] = [
        "/api/gap/read"
    ]
    public static let signedInRawRoutes: [String] = [%s]
}
'''
SWIFT_REVIEWED = '''
public enum ReleaseReviewedRouteAdmission {
    public static let rawPaths: [String] = [
        "/api/topic/status"
    ]
    public static let signedInRawRoutes: [String] = [
        "POST /api/im/send",
    ]
    public static let communityReadRawRoutes: [String] = [
        "GET /api/v1/community/capabilities",
    ] + Modes.allCases.map { "GET /api/v1/community/feeds/" + $0.rawValue }
}
'''


class Check(unittest.TestCase):
    def make(self, server, signed_in='', app='', allow=None, baseline=1, extra_json=None):
        tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, tmp, True)
        (tmp / 'Core').mkdir(); (tmp / 'App').mkdir(); (tmp / 'Tests/ContractChecks').mkdir(parents=True)
        (tmp / check.TEST_ONLY).write_text(SWIFT_TEST_ONLY % signed_in)
        (tmp / check.REVIEWED).write_text(SWIFT_REVIEWED)
        (tmp / 'App/Feature.swift').write_text(app)
        data = {'commit': 'a' * 40, 'routes': sorted(server)}
        data.update(extra_json or {})
        (tmp / check.SERVER).write_text(json.dumps(data))
        (tmp / check.ALLOWLIST).write_text(json.dumps(allow or {}))
        (tmp / check.BASELINE).write_text(json.dumps({'app_route_literals_not_on_master': baseline}))
        return tmp

    SERVED = ['GET /api/topic/status', 'POST /api/im/send', 'GET /api/v1/community/capabilities',
              'GET /api/v1/community/feeds/{}']

    def errors(self, root):
        return check.run(root)[0]

    def test_clean_tree_passes(self):
        app = 'let a = "api/im/send"\nlet b = "api/v1/community/feeds/\\(mode.rawValue)"\nlet c = "api/nowhere"\n'
        # Not on master: api/nowhere and the TEST-only /api/gap/read row.
        self.assertEqual(self.errors(self.make(self.SERVED, app=app, baseline=2)), [])

    def test_a_test_only_route_that_master_serves_fails(self):
        errors = self.errors(self.make(self.SERVED + ['POST /api/gap/read']))
        self.assertTrue(any('TEST-only route is served by master' in e for e in errors), errors)
        errors = self.errors(self.make(self.SERVED + ['POST /api/club/x'], signed_in='"POST /api/club/x"'))
        self.assertTrue(any('/api/club/x' in e for e in errors), errors)
        # Another method on the same path is not the TEST-only route.
        self.assertEqual(self.errors(self.make(self.SERVED + ['GET /api/club/x'], signed_in='"POST /api/club/x"')), [])

    def test_a_reviewed_route_master_does_not_serve_fails(self):
        errors = self.errors(self.make([r for r in self.SERVED if r != 'POST /api/im/send']))
        self.assertTrue(any('Release-reviewed route is not served' in e and '/api/im/send' in e for e in errors), errors)
        errors = self.errors(self.make([r for r in self.SERVED if 'feeds' not in r]))
        self.assertTrue(any('/api/v1/community/feeds/{}' in e for e in errors), errors)

    def test_release_code_naming_a_test_only_route_needs_an_allow_list_reason(self):
        app = 'let path = "api/gap/read"\n'
        errors = self.errors(self.make(self.SERVED, app=app, baseline=1))
        self.assertTrue(any('named by Release code' in e for e in errors), errors)
        allow = {'/api/gap/read': {'files': ['App/Feature.swift'], 'reason': 'hidden in production'}}
        self.assertEqual(self.errors(self.make(self.SERVED, app=app, allow=allow, baseline=1)), [])
        empty = {'/api/gap/read': {'files': ['App/Feature.swift'], 'reason': ' '}}
        self.assertTrue(self.errors(self.make(self.SERVED, app=app, allow=empty, baseline=1)))
        other = {'/api/gap/read': {'files': ['App/Other.swift'], 'reason': 'x'}}
        self.assertTrue(self.errors(self.make(self.SERVED, app=app, allow=other, baseline=1)))

    def test_debug_only_code_and_comments_do_not_count_as_release_code(self):
        app = '#if DEBUG\nlet path = "api/gap/read"\n#else\nlet other = 1\n#endif\n// "api/gap/read"\n'
        self.assertEqual(self.errors(self.make(self.SERVED, app=app, baseline=1)), [])
        app = '#if DEBUG\nlet a = 1\n#else\nlet path = "api/gap/read"\n#endif\n'
        self.assertTrue(self.errors(self.make(self.SERVED, app=app, baseline=1)))
        app = '#if os(iOS)\nlet path = "api/gap/read"\n#endif\n'
        self.assertTrue(self.errors(self.make(self.SERVED, app=app, baseline=1)))

    def test_a_stale_allow_list_entry_fails(self):
        allow = {'/api/gap/read': {'files': ['App/Feature.swift'], 'reason': 'x'}}
        errors = self.errors(self.make(self.SERVED, allow=allow))
        self.assertTrue(any('no longer named' in e for e in errors), errors)

    def test_the_not_on_master_count_may_only_go_down(self):
        app = 'let a = "api/nowhere"\nlet b = "/api/also/nowhere/\\(id)"\nlet prefix = "api/family/"\n'
        errors, count, _ = check.run(self.make(self.SERVED, app=app, baseline=2))
        self.assertEqual(count, 3)  # the two literals and the TEST-only /api/gap/read row; the `/` prefix is no route
        self.assertTrue(any('may only go down' in e for e in errors), errors)
        self.assertEqual(self.errors(self.make(self.SERVED, app=app, baseline=3)), [])
        self.assertEqual(self.errors(self.make(self.SERVED, app=app, baseline=5)), [])

    CAPABILITY = '''
public enum ChinaReviewedRouteCapability {
    public static let backendAbsentGrantPaths: Set<String> = [
        "/api/family/", "/api/one/{}/thing"
    ]
    static let marks: [String: ChinaReviewedRouteMark] = [
        "/api/gone": .missing, // no controller
        "/api/family/kept": .liveInProduction,
    ]
}
'''

    def refused_tree(self, app, known=None):
        root = self.make(self.SERVED, app=app, baseline=50)
        (root / check.CAPABILITY).write_text(self.CAPABILITY)
        if known is not None:
            (root / check.KNOWN_REFUSED).write_text(json.dumps(known))
        return root

    def test_a_shipped_call_the_release_table_refuses_must_be_known(self):
        app = 'let a = "api/gone"\nlet b = "api/family/x/y"\nlet c = "api/one/\\(id)/thing"\nlet d = "api/family/kept"\n'
        errors = self.errors(self.refused_tree(app))
        for path in ('/api/gone', '/api/family/x/y', '/api/one/{}/thing'):
            self.assertTrue(any('Release route table refuses' in e and path in e for e in errors), (path, errors))
        self.assertFalse(any('/api/family/kept' in e for e in errors), errors)
        known = {p: ['App/Feature.swift'] for p in ('/api/gone', '/api/family/x/y', '/api/one/{}/thing')}
        self.assertEqual(self.errors(self.refused_tree(app, known)), [])
        # DEBUG-only code is not a shipped call.
        debug = '#if DEBUG\nlet a = "api/gone"\n#endif\n'
        self.assertEqual(self.errors(self.refused_tree(debug, {})), [])

    def test_the_known_refused_list_may_only_get_shorter(self):
        known = {'/api/gone': ['App/Feature.swift']}
        errors = self.errors(self.refused_tree('let a = 1\n', known))
        self.assertTrue(any('no longer a refused Release call' in e for e in errors), errors)
        root = self.refused_tree('let a = "api/gone"\n', {})
        self.assertTrue(self.errors(root))
        check.run(root, update_known=True)
        self.assertEqual(json.loads((root / check.KNOWN_REFUSED).read_text()), known)

    def test_the_server_file_holds_nothing_else(self):
        errors = self.errors(self.make(self.SERVED, extra_json={'host': 'example.invalid'}))
        self.assertTrue(any('expected exactly' in e for e in errors), errors)

    def test_the_repository_passes_quickly(self):
        import time
        started = time.monotonic()
        errors, count, baseline = check.run(ROOT)
        self.assertEqual(errors, [])
        self.assertLessEqual(count, baseline)
        self.assertLess(time.monotonic() - started, 60)


if __name__ == '__main__':
    unittest.main()
