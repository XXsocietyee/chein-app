"""Self-test for tools/forbidden_hosts.py and tools/forbidden_hosts_gate.py.

The planted address is built at runtime from octets in the TEST-NET-3 documentation range and its
digest is injected through the same deny-list path the production host uses. No production
address appears in this repository.
"""
import importlib.util
import io
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import forbidden_hosts  # noqa: E402

spec = importlib.util.spec_from_file_location("forbidden_hosts_gate", TOOLS / "forbidden_hosts_gate.py")
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

PLANTED = ".".join(str(octet) for octet in (203, 0, 113, 77))
PLANTED_ENV = {forbidden_hosts.EXTRA_HOSTS_ENV: PLANTED}


class ForbiddenHostsTest(unittest.TestCase):
    def test_built_in_digest_is_the_production_db_host(self):
        self.assertEqual(
            "d8c695fe7dd5f6ffc048b72c96621f7e7d13d3ec23b76aab523514183e7474d9",
            forbidden_hosts.PRODUCTION_DB_HOST_SHA256)
        self.assertEqual(forbidden_hosts.BUILT_IN_SHA256, forbidden_hosts.digests({}))

    def test_exact_and_substring_matches_follow_the_planted_digest(self):
        self.assertFalse(forbidden_hosts.is_forbidden_host(PLANTED, {}))
        self.assertTrue(forbidden_hosts.is_forbidden_host(PLANTED, PLANTED_ENV))
        for text in ("https://%s/api" % PLANTED, "http://%s:8080" % PLANTED, "x1%s9" % PLANTED,
                     "-- host %s\n" % PLANTED):
            self.assertTrue(forbidden_hosts.contains_forbidden_host(text, PLANTED_ENV), text)
            self.assertFalse(forbidden_hosts.contains_forbidden_host(text, {}), text)
        for text in ("https://203.0.113.7/api", "203.0.11.77", "203-0-113-77", "", "localhost"):
            self.assertFalse(forbidden_hosts.contains_forbidden_host(text, PLANTED_ENV), text)

    def test_substring_enumeration_covers_every_octet_width(self):
        found = set(forbidden_hosts.ipv4_shaped_substrings("1.22.333.4444"))
        self.assertTrue({"1.22.333.4", "1.22.333.44", "1.22.333.444"} <= found)
        self.assertNotIn("1.22.333.4444", found)


class ForbiddenHostsGateTest(unittest.TestCase):
    def repo(self, files):
        tmp = tempfile.TemporaryDirectory(prefix="forbidden-hosts-")
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        subprocess.run(["git", "init", "-q"], cwd=root, check=True)
        for rel, content in files.items():
            path = root / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content if isinstance(content, bytes) else content.encode("utf-8"))
        subprocess.run(["git", "add", "-A"], cwd=root, check=True)
        return root

    def planted(self):
        return forbidden_hosts.digests(PLANTED_ENV)

    def test_planted_address_turns_the_gate_red(self):
        padded = ".".join("%03d" % int(o) for o in PLANTED.split("."))
        root = self.repo({
            "docs/note.md": "deploy to %s\n" % PLANTED,
            "Core/Conf.swift": 'let url = "https://%s:3306/db"\n' % padded,
            "ok.txt": "127.0.0.1 and 1.2.3.4.5 are fine\n",
        })
        self.assertEqual([("Core/Conf.swift", 1), ("docs/note.md", 1)],
                         sorted((rel, line) for rel, line, _ in gate.scan(root, self.planted())))

    def test_clean_tree_untracked_and_binary_files_pass(self):
        root = self.repo({"a.md": "127.0.0.1 10.0.0.9 198.51.100.4\n", "bin.dat": b"\0" + PLANTED.encode()})
        (root / "untracked.md").write_text(PLANTED)
        self.assertEqual([], gate.scan(root, self.planted()))

    def test_cli_exits_non_zero_without_echoing_the_address(self):
        root = self.repo({"x.md": "host=%s\n" % PLANTED})
        out = io.StringIO()
        with mock.patch.dict("os.environ", PLANTED_ENV), redirect_stdout(out):
            self.assertEqual(1, gate.main([str(root)]))
        self.assertIn("x.md:1", out.getvalue())
        self.assertNotIn(PLANTED, out.getvalue())

    def test_this_repository_is_clean(self):
        root = TOOLS.parent
        hits = gate.scan(root, forbidden_hosts.BUILT_IN_SHA256)
        self.assertEqual([], [(rel, line) for rel, line, _ in hits])


if __name__ == "__main__":
    unittest.main()
