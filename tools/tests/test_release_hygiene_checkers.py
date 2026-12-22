"""Self-tests for the release-hygiene gates (check_release_excludes, check_release_sample_data,
check_info_plist_usage). Run: python3 -B -m unittest tools/tests/test_release_hygiene_checkers.py"""
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))

import check_info_plist_usage as usage  # noqa: E402
import check_release_excludes as excludes  # noqa: E402
import check_release_sample_data as sample  # noqa: E402


def hits(text, rel="CheinUI/Sources/L99/View.swift"):
    return [(family, line) for family, line, _ in sample.scan_text(rel, text)]


class ReleaseExcludesTests(unittest.TestCase):
    def test_debug_guarded_fixture_switch_is_not_reachable(self):
        text = '#if DEBUG\nlet on = args.contains("--fixture-world")\n#else\nlet on = false\n#endif\n'
        active, errors = excludes.release_active(text)
        self.assertEqual(errors, [])
        self.assertFalse(any(p.search(code) for _, code, _ in active for _, p in excludes.TOKEN_PATTERNS))

    def test_unguarded_fixture_switch_is_reachable(self):
        active, _ = excludes.release_active('let on = args.contains("--e2e-test-host") // comment\n')
        self.assertTrue(any(p.search(code) for _, code, _ in active for _, p in excludes.TOKEN_PATTERNS))

    def test_comment_mentions_do_not_count(self):
        active, _ = excludes.release_active('/// Debug: `--fixture-world` loads gameplay-fixture-1220.json\nlet x = 1\n')
        self.assertFalse(any(p.search(code) for _, code, _ in active for _, p in excludes.TOKEN_PATTERNS))

    def test_product_scan_finds_bundled_fixture_and_binary_token(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp) / "Questify.app"
            app.mkdir()
            (app / "Questify").write_bytes(b"\xcf\xfa\xed\xfe....--fixture-world....")
            (app / "gameplay-fixture-1220.json").write_text("{}")
            (app / "Info.plist").write_text("<plist/>")
            failures = excludes.check_product(app)
            self.assertTrue(any("gameplay-fixture-1220.json: debug-only file" in f for f in failures), failures)
            self.assertTrue(any("Questify: contains '--fixture-world'" in f for f in failures), failures)

    def test_clean_product_passes(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp) / "Questify.app"
            app.mkdir()
            (app / "Questify").write_bytes(b"\xcf\xfa\xed\xfe clean binary")
            self.assertEqual(excludes.check_product(app), [])

    def test_repository_source_projection_is_clean(self):
        self.assertEqual(excludes.check_sources(), [])


class SampleDataTests(unittest.TestCase):
    def test_flags_demo_phone_email_avatar_and_names(self):
        text = ('let a = "13912345678"\nlet b = "tanxz@example.com"\n'
                'let c = URL(string: "https://i.pravatar.cc/100")\nlet d = "张三"\n')
        self.assertEqual(sorted(f for f, _ in hits(text)), ["avatar", "email", "name", "phone"])

    def test_official_support_line_and_hex_constants_are_not_phones(self):
        text = 'let s = "152 2902 0419"\nlet h: UInt64 = 1469598103934665603\nlet c = "0.917647058824"\n'
        self.assertEqual(hits(text), [])

    def test_preview_debug_and_opt_out_are_skipped(self):
        text = ('#Preview {\n    Row(name: "张三", phone: "13800000000")\n}\n'
                '#if DEBUG\nlet p = "13800000000"\n#endif\n'
                'let k = "lorem ipsum" // release-sample-ok: detector token\n'
                'let live = "13800000000"\n')
        self.assertEqual(hits(text), [("phone", 8)])

    def test_preview_provider_type_is_skipped(self):
        text = ('struct Row_Previews: PreviewProvider {\n    static var previews: some View {\n'
                '        Row(phone: "13800000000")\n    }\n}\nlet after = "13700000000"\n')
        self.assertEqual(hits(text), [("phone", 6)])

    def test_sample_containers_count_only_when_non_empty(self):
        text = ('enum L99Fixtures {\n    static let people: [P] = [\n        P(name: "x")\n    ]\n'
                '    static let none: [P] = []\n}\nstatic let elsewhere: [P] = [P()]\n')
        self.assertEqual(hits(text, "CheinUI/Sources/L99/View.swift"), [("container", 2)])

    def test_hard_fail_families_cannot_be_baselined(self):
        failures, _ = sample.compare({"a.swift": {"avatar": 1}}, {"a.swift": {"avatar": 5}}, {("a.swift", "avatar"): []})
        self.assertTrue(failures)

    def test_repository_matches_baseline(self):
        counts, examples = sample.scan()
        failures, _ = sample.compare(counts, sample.load_baseline(sample.BASELINE), examples)
        self.assertEqual(failures, [])


class InfoPlistUsageTests(unittest.TestCase):
    def test_generic_strings_are_rejected(self):
        self.assertTrue(usage.GENERIC.search("This app needs camera."))
        self.assertTrue(usage.GENERIC.search("Camera access"))
        self.assertFalse(usage.GENERIC.search("Used to scan a club QR code when you choose to join a club."))

    def test_repository_usage_strings_pass(self):
        self.assertEqual(usage.check(), [])


if __name__ == "__main__":
    unittest.main()
