"""ci_scripts/ for Xcode Cloud, run with /bin/sh on a temporary copy, fake CI_ variables and stub tools.

Covers the three workflows ('Batch compile', 'Release tests', 'TestFlight internal'), a missing name and an unknown
name. Checks that only 'TestFlight internal' keeps certificate signing, that 'Batch compile' runs no Core tests,
ratchet or shard check, that 'Release tests' runs them once, that no secret-looking variable is read, that the
scripts never call git, are safe to run twice, and that the real checkout does not change. Standard library only.
"""
import hashlib
import json
import os
import pathlib
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCRIPTS = ('ci_post_clone.sh', 'ci_pre_xcodebuild.sh', 'ci_post_xcodebuild.sh')
COPIED = (
    'ci_scripts/ci_post_clone.sh',
    'ci_scripts/ci_pre_xcodebuild.sh',
    'ci_scripts/ci_post_xcodebuild.sh',
    'tools/xcode_cloud_prepare.py',
    'tools/xcode_cloud_errors.py',
    'Questify.xcodeproj/project.pbxproj',
    'Vendor/GLTFKit2/GLTFKit2.xcodeproj/project.pbxproj',
    'Config/Base.xcconfig',
    'Config/AppUnitTests.xcconfig',
    'Config/Release.xcconfig',
    'Config/China.Production.xcconfig',
    'Config/China.xcconfig',
    'Config/OwnerValues.xcconfig',
)
STUB_PYTHON_TOOLS = ('generate_project.py', 'contract_ratchet.py', 'check_test_shards.py', 'check_release_config.py')
STUB_COMMANDS = ('git', 'swift', 'xcodebuild', 'codesign', 'security', 'curl')
SECRET_NAME = re.compile(r'KEY|TOKEN|SECRET|PASSW|CERT|P12|P8|AUTH|ISSUER|CREDENTIAL|PRIVATE|PROFILE', re.I)
FAKE_SECRET = 'FAKE-SECRET-VALUE-7f3a'
SHARDS = tuple(f'QuestifyAppUnitTests-Shard0{n}' for n in range(1, 5))
WORKFLOWS = ('Batch compile', 'Release tests', 'TestFlight internal', 'Release trial', None, 'Something else')
# 'Release trial' archives like 'TestFlight internal' but its workflow uploads nothing.
ARCHIVES = ('TestFlight internal', 'Release trial')

PY_STUB = '''import os, sys
with open(os.environ["STUB_LOG"], "a") as log:
    log.write("python:{name} " + " ".join(sys.argv[1:]) + "\\n")
if "{name}" == "generate_project.py" and os.environ.get("STUB_GENERATOR_CHANGES") == "1":
    with open("Questify.xcodeproj/project.pbxproj", "a") as project:
        project.write("// regenerated\\n")
'''
SH_STUB = '''#!/bin/sh
echo "cmd:{name} $*" >> "$STUB_LOG"
'''
XCRUN_STUB = '''#!/bin/sh
echo "cmd:xcrun $*" >> "$STUB_LOG"
case "$*" in
  *build-results*) [ -n "${STUB_XCRESULT_JSON:-}" ] && cat "$STUB_XCRESULT_JSON" && exit 0; exit 1 ;;
esac
exit 1
'''


def digest(folder):
    out = {}
    for path in sorted(folder.rglob('*')):
        if path.is_file():
            out[path.relative_to(folder).as_posix()] = hashlib.sha256(path.read_bytes()).hexdigest()
    return out


class Checkout:
    def __init__(self, base):
        self.base = pathlib.Path(base)
        self.repo = self.base / 'repository'
        self.bin = self.base / 'bin'
        self.log = self.base / 'calls.log'
        for relative in COPIED:
            target = self.repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / relative, target)
        for name in STUB_PYTHON_TOOLS:
            (self.repo / 'tools' / name).write_text(PY_STUB.replace('{name}', name))
        self.bin.mkdir()
        for name in STUB_COMMANDS:
            (self.bin / name).write_text(SH_STUB.replace('{name}', name))
        (self.bin / 'xcrun').write_text(XCRUN_STUB)
        for path in self.bin.iterdir():
            path.chmod(0o755)
        self.log.write_text('')

    def run(self, script, workflow, **extra):
        env = {
            'PATH': f'{self.bin}:{pathlib.Path(sys.executable).parent}:/usr/bin:/bin',
            'HOME': str(self.base),
            'STUB_LOG': str(self.log),
            'CI': 'TRUE',
            'CI_XCODE_CLOUD': 'TRUE',
            'CI_PRIMARY_REPOSITORY_PATH': str(self.repo),
            'CI_BUILD_NUMBER': '1000',
            'CI_XCODE_SCHEME': 'Questify',
            # Present but never to be read or printed.
            'APP_STORE_CONNECT_KEY_ID': FAKE_SECRET,
            'ASC_KEY_PATH': FAKE_SECRET,
            'GITHUB_TOKEN': FAKE_SECRET,
        }
        if workflow is not None:
            env['CI_WORKFLOW'] = workflow
        env.update({key: str(value) for key, value in extra.items()})
        done = subprocess.run(['/bin/sh', str(self.repo / 'ci_scripts' / script)], cwd=self.base, env=env,
                              capture_output=True, text=True, timeout=60)
        return done

    def calls(self, prefix):
        return [line for line in self.log.read_text().splitlines() if line.startswith(prefix)]

    def text(self, relative):
        path = self.repo / relative
        return path.read_text() if path.exists() else None


def certificate_signing_on(checkout):
    texts = [checkout.text(relative) or '' for relative in (
        'Questify.xcodeproj/project.pbxproj', 'Vendor/GLTFKit2/GLTFKit2.xcodeproj/project.pbxproj',
        'Config/Base.xcconfig', 'Config/AppUnitTests.xcconfig', 'Config/Release.xcconfig', 'Config/Local.xcconfig')]
    joined = '\n'.join(texts)
    off = re.search(r'CODE_SIGNING_ALLOWED"? = "?NO', joined)
    adhoc = re.search(r'CODE_SIGN_IDENTITY"? = "?-"?;?$', joined, re.M)
    return not off and not adhoc


class XcodeCloudCiScriptsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = {relative: (ROOT / relative).read_bytes() for relative in COPIED}
        cls.root_listing = sorted(p.name for p in (ROOT / 'ci_scripts').iterdir())
        cls.local_existed = (ROOT / 'Config/Local.xcconfig').exists()

    @classmethod
    def tearDownClass(cls):
        pass

    def tearDown(self):
        for relative, raw in self.before.items():
            self.assertEqual((ROOT / relative).read_bytes(), raw, f'{relative} changed in the real checkout')
        self.assertEqual(sorted(p.name for p in (ROOT / 'ci_scripts').iterdir()), self.root_listing)
        self.assertEqual((ROOT / 'Config/Local.xcconfig').exists(), self.local_existed)

    def checkout(self):
        directory = tempfile.TemporaryDirectory(prefix='xcode-cloud-scripts-')
        self.addCleanup(directory.cleanup)
        return Checkout(directory.name)

    def assertClean(self, checkout, done):
        self.assertNotIn(FAKE_SECRET, done.stdout + done.stderr)
        self.assertEqual(checkout.calls('cmd:git'), [], 'a script called git')

    def full_run(self, checkout, workflow, failing=False):
        """post-clone, then the xcodebuild phases Xcode Cloud runs for that workflow."""
        done = checkout.run('ci_post_clone.sh', workflow)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertClean(checkout, done)
        if workflow == 'Release tests':
            phases = [(shard, action) for shard in SHARDS for action in ('build-for-testing', 'test-without-building')]
        elif workflow in ARCHIVES:
            phases = [('Questify', 'archive')]
        else:
            phases = [('Questify', 'build')]
        results = []
        for scheme, action in phases:
            for script in ('ci_pre_xcodebuild.sh', 'ci_post_xcodebuild.sh'):
                extra = {'CI_XCODE_SCHEME': scheme, 'CI_XCODEBUILD_ACTION': action, 'CI_XCODEBUILD_EXIT_CODE': 65 if failing else 0}
                if action == 'archive':
                    extra['CI_ARCHIVE_PATH'] = self.archive(checkout, 'YES')
                done = checkout.run(script, workflow, **extra)
                self.assertClean(checkout, done)
                results.append((script, done))
        return results

    def archive(self, checkout, value, games=True):
        app = checkout.base / 'Questify.xcarchive/Products/Applications/Questify.app'
        shutil.rmtree(app, ignore_errors=True)
        app.mkdir(parents=True)
        if games:
            (app / 'games').mkdir()
        (app / 'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier': 'x', 'QuestifyCityGamesPreview': value}, fmt=plistlib.FMT_BINARY))
        return checkout.base / 'Questify.xcarchive'

    # --- signing per workflow -------------------------------------------------------------------------------------

    def test_certificate_signing_stays_on_only_for_testflight_internal(self):
        for workflow in WORKFLOWS:
            with self.subTest(workflow=workflow):
                checkout = self.checkout()
                self.full_run(checkout, workflow)
                self.assertEqual(certificate_signing_on(checkout), workflow in ARCHIVES)

    def test_batch_compile_and_unknown_names_sign_the_simulator_app_ad_hoc(self):
        team = re.search(r'(?m)^DEVELOPMENT_TEAM = (\w+)', (ROOT / 'Config/Release.xcconfig').read_text()).group(1)
        for workflow in ('Batch compile', None, 'Something else'):
            with self.subTest(workflow=workflow):
                checkout = self.checkout()
                self.full_run(checkout, workflow)
                local = checkout.text('Config/Local.xcconfig')
                self.assertIsNotNone(local)
                for line in ('CODE_SIGNING_ALLOWED = YES', 'CODE_SIGN_IDENTITY = -', 'CODE_SIGN_STYLE = Manual', f'DEVELOPMENT_TEAM = {team}'):
                    self.assertIn(f'\n{line}\n', local)
                gltf = checkout.text('Vendor/GLTFKit2/GLTFKit2.xcodeproj/project.pbxproj')
                self.assertIn('CODE_SIGN_IDENTITY = "-";', gltf)
                self.assertNotIn('CODE_SIGN_STYLE = Automatic;', gltf)
                self.assertNotRegex(gltf, r'CODE_SIGNING_ALLOWED = NO')
                self.assertEqual(gltf.count('IPHONEOS_DEPLOYMENT_TARGET = 17.0;'), 2)
                self.assertTrue((checkout.repo / 'ci_scripts/ci-simulator-arch.xcconfig').is_file())

    def test_batch_compile_can_fall_back_to_no_signature(self):
        checkout = self.checkout()
        done = checkout.run('ci_post_clone.sh', 'Batch compile', CHEIN_SIM_SIGNING='none')
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIsNone(checkout.text('Config/Local.xcconfig'))
        self.assertIn('CODE_SIGNING_ALLOWED = NO', checkout.text('Config/Base.xcconfig'))

    def test_release_tests_are_unsigned_as_before(self):
        checkout = self.checkout()
        self.full_run(checkout, 'Release tests')
        self.assertIsNone(checkout.text('Config/Local.xcconfig'))
        self.assertGreaterEqual(checkout.text('Questify.xcodeproj/project.pbxproj').count('"CODE_SIGNING_ALLOWED" = "NO";'), 8)
        self.assertIn('\nCODE_SIGNING_ALLOWED = NO\n', checkout.text('Config/AppUnitTests.xcconfig'))

    def test_release_trial_gets_the_same_checks_as_testflight_internal(self):
        checkout = self.checkout()
        self.full_run(checkout, 'Release trial')
        self.assertTrue(checkout.text('Config/Release.xcconfig').endswith('QUESTIFY_CITY_GAMES_PREVIEW = YES\n'))
        self.assertIsNone(checkout.text('Config/Local.xcconfig'))
        self.assertEqual(len(checkout.calls('python:check_release_config.py')), 1)
        done = checkout.run('ci_post_xcodebuild.sh', 'Release trial', CI_XCODEBUILD_ACTION='archive',
                            CI_XCODEBUILD_EXIT_CODE=0, CI_ARCHIVE_PATH=self.archive(checkout, 'NO', True))
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)

    def test_testflight_internal_sets_the_testflight_channel_in_files(self):
        checkout = self.checkout()
        self.full_run(checkout, 'TestFlight internal')
        release = checkout.text('Config/Release.xcconfig')
        self.assertTrue(release.endswith('QUESTIFY_CITY_GAMES_PREVIEW = YES\n'))
        self.assertIsNone(checkout.text('Config/Local.xcconfig'))
        self.assertFalse((checkout.repo / 'ci_scripts/ci-simulator-arch.xcconfig').exists())
        self.assertEqual(len(checkout.calls('python:check_release_config.py')), 1)
        for workflow in ('Batch compile', 'Release tests', None):
            with self.subTest(workflow=workflow):
                other = self.checkout()
                other.run('ci_post_clone.sh', workflow)
                self.assertNotIn('QUESTIFY_CITY_GAMES_PREVIEW = YES', other.text('Config/Release.xcconfig'))

    def test_testflight_internal_stops_on_a_low_build_number_or_a_simulator_xcconfig(self):
        committed = int(re.search(r'(?m)^CURRENT_PROJECT_VERSION = (\d+)', (ROOT / 'Config/Base.xcconfig').read_text()).group(1))
        for number, extra, expect in (
            (committed, {}, 'Build Number'),
            (committed + 1, {'CHEIN_MIN_BUILD_NUMBER': committed + 5}, 'CHEIN_MIN_BUILD_NUMBER'),
            ('', {}, 'CI_BUILD_NUMBER'),
            (committed + 1, {'XCODE_XCCONFIG_FILE': '/x.xcconfig'}, 'XCODE_XCCONFIG_FILE'),
        ):
            with self.subTest(number=number, extra=extra):
                checkout = self.checkout()
                done = checkout.run('ci_post_clone.sh', 'TestFlight internal', CI_BUILD_NUMBER=number, **extra)
                self.assertNotEqual(done.returncode, 0)
                self.assertIn('error: ci_post_clone.sh:', done.stderr)
                self.assertIn(expect, done.stderr)
                self.assertNotIn('QUESTIFY_CITY_GAMES_PREVIEW = YES', checkout.text('Config/Release.xcconfig'))
        checkout = self.checkout()
        self.assertEqual(checkout.run('ci_post_clone.sh', 'TestFlight internal', CI_BUILD_NUMBER=committed + 1).returncode, 0)

    def test_testflight_internal_stops_when_the_archive_misses_the_channel(self):
        checkout = self.checkout()
        checkout.run('ci_post_clone.sh', 'TestFlight internal')
        for value, games, code, message in (('NO', True, 1, 'QuestifyCityGamesPreview'), ('YES', False, 1, 'no games folder'),
                                            ('YES', True, 0, '')):
            with self.subTest(value=value, games=games):
                done = checkout.run('ci_post_xcodebuild.sh', 'TestFlight internal', CI_XCODEBUILD_ACTION='archive',
                                    CI_XCODEBUILD_EXIT_CODE=0, CI_ARCHIVE_PATH=self.archive(checkout, value, games))
                self.assertEqual(done.returncode, code, done.stdout + done.stderr)
                self.assertIn(message, done.stderr)

    # --- what runs where ------------------------------------------------------------------------------------------

    def test_batch_compile_only_builds(self):
        for workflow in ('Batch compile', None, 'Something else'):
            with self.subTest(workflow=workflow):
                checkout = self.checkout()
                self.full_run(checkout, workflow)
                self.assertEqual(checkout.calls('cmd:swift'), [])
                self.assertEqual(checkout.calls('python:contract_ratchet.py'), [])
                self.assertEqual(checkout.calls('python:check_test_shards.py'), [])
                self.assertEqual(checkout.calls('python:check_release_config.py'), [])
                self.assertEqual(checkout.calls('cmd:xcodebuild'), [])
                self.assertEqual(len(checkout.calls('python:generate_project.py')), 1)

    def test_release_tests_run_core_tests_ratchet_and_shard_check_once(self):
        checkout = self.checkout()
        self.full_run(checkout, 'Release tests')
        self.assertEqual(checkout.calls('cmd:swift'), ['cmd:swift test'])
        self.assertEqual(checkout.calls('python:contract_ratchet.py'), ['python:contract_ratchet.py --check'])
        self.assertEqual(len(checkout.calls('python:check_test_shards.py')), 1)

    def test_testflight_internal_runs_no_tests(self):
        checkout = self.checkout()
        self.full_run(checkout, 'TestFlight internal')
        self.assertEqual(checkout.calls('cmd:swift'), [])
        self.assertEqual(checkout.calls('python:contract_ratchet.py'), [])

    def test_failed_build_prints_unique_compiler_errors_last_and_keeps_the_result(self):
        payload = {'errors': [
            {'message': "cannot find 'foo' in scope", 'sourceURL': 'file://{repo}/App/A.swift#EndingLineNumber=9&StartingLineNumber=9'},
            {'message': "cannot find 'foo' in scope", 'sourceURL': 'file://{repo}/App/A.swift#EndingLineNumber=9&StartingLineNumber=9'},
            {'message': 'Linker command failed'},
        ]}
        for workflow in WORKFLOWS:
            with self.subTest(workflow=workflow):
                checkout = self.checkout()
                bundle = checkout.base / 'result.xcresult'
                bundle.mkdir()
                stub = checkout.base / 'build-results.json'
                stub.write_text(json.dumps(payload).replace('{repo}', str(checkout.repo)))
                checkout.run('ci_post_clone.sh', workflow)
                done = checkout.run('ci_post_xcodebuild.sh', workflow, CI_XCODEBUILD_EXIT_CODE=65,
                                    CI_XCODEBUILD_ACTION='build', CI_RESULT_BUNDLE_PATH=bundle, STUB_XCRESULT_JSON=stub)
                self.assertEqual(done.returncode, 0)
                tail = done.stdout.strip().splitlines()[-2:]
                self.assertEqual(tail, ["App/A.swift:10: error: cannot find 'foo' in scope", 'error: Linker command failed'])
                self.assertEqual(checkout.calls('cmd:swift'), [])
                # Unreadable bundle: one note, still exit 0.
                done = checkout.run('ci_post_xcodebuild.sh', workflow, CI_XCODEBUILD_EXIT_CODE=65,
                                    CI_XCODEBUILD_ACTION='build', CI_RESULT_BUNDLE_PATH=bundle)
                self.assertEqual(done.returncode, 0)
                self.assertIn('note:', done.stdout)
                done = checkout.run('ci_post_xcodebuild.sh', workflow, CI_XCODEBUILD_EXIT_CODE=65, CI_XCODEBUILD_ACTION='build')
                self.assertEqual(done.returncode, 0)

    # --- generator, idempotence, failures, secrets ----------------------------------------------------------------

    def test_post_clone_generates_the_project_and_warns_when_it_differed(self):
        checkout = self.checkout()
        done = checkout.run('ci_post_clone.sh', 'Batch compile')
        self.assertIn('matches tools/generate_project.py', done.stdout)
        checkout = self.checkout()
        done = checkout.run('ci_post_clone.sh', 'Batch compile', STUB_GENERATOR_CHANGES=1)
        self.assertEqual(done.returncode, 0)
        self.assertIn('warning: the committed Questify.xcodeproj did not match tools/generate_project.py', done.stdout)

    def test_every_script_is_safe_to_run_twice(self):
        for workflow in WORKFLOWS:
            with self.subTest(workflow=workflow):
                checkout = self.checkout()
                self.full_run(checkout, workflow)
                once = digest(checkout.repo)
                self.full_run(checkout, workflow)
                self.assertEqual(digest(checkout.repo), once)

    def test_post_clone_stops_with_a_clear_message_outside_xcode_cloud(self):
        checkout = self.checkout()
        done = checkout.run('ci_post_clone.sh', 'Batch compile', CI_PRIMARY_REPOSITORY_PATH='')
        self.assertNotEqual(done.returncode, 0)
        self.assertIn('CI_PRIMARY_REPOSITORY_PATH is not set', done.stderr)

    def test_scripts_read_no_secret_looking_variable_and_store_no_secret(self):
        for name in SCRIPTS:
            text = (ROOT / 'ci_scripts' / name).read_text()
            self.assertTrue(text.startswith('#!/bin/sh\n'), name)
            subprocess.run(['/bin/sh', '-n', str(ROOT / 'ci_scripts' / name)], check=True)
            code = '\n'.join(line for line in text.splitlines() if not line.lstrip().startswith('#'))
            for variable in set(re.findall(r'\$\{?([A-Za-z_][A-Za-z0-9_]*)', code)):
                self.assertNotRegex(variable, SECRET_NAME, f'{name} reads ${variable}')
            self.assertNotRegex(code, r'(?m)^\s*git\b|\|\s*git\b|&&\s*git\b')
            self.assertNotRegex(code, r'\bbash\b')
        for relative in ('tools/xcode_cloud_prepare.py', 'tools/xcode_cloud_errors.py'):
            text = (ROOT / relative).read_text()
            self.assertNotIn('os.environ', text)
            self.assertNotIn('getenv', text)
        for relative in COPIED[:5]:
            text = (ROOT / relative).read_text()
            for needle in ('BEGIN PRIVATE', '.p12', '.p8', '.mobileprovision', 'https://'):
                self.assertNotIn(needle, text, relative)


if __name__ == '__main__':
    unittest.main()
