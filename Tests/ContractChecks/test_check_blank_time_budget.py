"""tools/parity/check_blank.py: a page the shoot skipped because its time budget ran out is 'not taken: time'.

It is no MISSING fault, it is not opened again, and the report counts it apart. No Pillow and no pictures, as in
test_check_blank_again.py: a "shot" is a small JSON file here.
"""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import sys
import tempfile
import types
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_blank_budget", ROOT / "tools/parity/check_blank.py")
check_blank = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check_blank)

STATES = {"city": ["normal", "picked"], "late": ["normal"], "gone": ["normal"], "later": ["normal"]}
pages = types.ModuleType("page_states")
pages.catalog = lambda: STATES
pages.baseline = lambda states: "normal" if "normal" in states else states[0]


class TimeBudgetTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.dir = Path(folder.name)
        for patch in (mock.patch.dict(sys.modules, {"page_states": pages}),
                      mock.patch.dict(os.environ, {"GITHUB_STEP_SUMMARY": ""}),
                      mock.patch.object(check_blank, "load", lambda path: json.loads(Path(path).read_text())),
                      mock.patch.object(check_blank, "stats", lambda shot: (shot["std"], 0.0)),
                      mock.patch.object(check_blank, "diff", lambda a, b: (0.0, 0.0) if a == b else (50.0, 1.0))):
            patch.start()
            self.addCleanup(patch.stop)

    def shots(self, not_taken=(), **stds):
        names = [name.replace("__", "@") for name in stds]
        for name, std in zip(names, stds.values()):
            if std is not None:
                (self.dir / f"{name}.png").write_text(json.dumps({"std": std}))
        (self.dir / "specs.txt").write_text("\n".join(names))
        (self.dir / "not-taken.txt").write_text("\n".join(not_taken))

    def args(self, **extra):
        base = dict(specs=self.dir / "specs.txt", shots=self.dir, springboard=None, thumbs=None, min_std=4.0,
                    max_red=0.3, same_mean=0.6, same_moved=0.001, again=None,
                    not_taken=str(self.dir / "not-taken.txt"))
        base.update(extra)
        return argparse.Namespace(**base)

    def test_pages_not_taken_for_time_are_no_fault(self):
        self.shots(city=60.0, gone=None, late=None, later=None, not_taken=["late", "later"])
        rows = {r["spec"]: r for r in check_blank.check(self.args())}
        self.assertEqual(rows["gone"]["fails"], ["MISSING"])
        for spec in ("late", "later"):
            self.assertEqual(rows[spec]["fails"], [], spec)
            self.assertEqual(rows[spec]["not_taken"], "time")
            self.assertEqual(rows[spec]["detail"], "not taken: time")

    def test_pages_not_taken_are_not_opened_again(self):
        self.shots(city=60.0, gone=None, late=None, not_taken=["late"])
        self.assertEqual(check_blank.blanks(self.args()), ["gone"])

    def test_a_state_whose_baseline_was_not_taken_is_not_compared(self):
        self.shots(city=None, city__picked=60.0, not_taken=["city"])
        rows = {r["spec"]: r for r in check_blank.check(self.args())}
        self.assertEqual(rows["city@picked"]["fails"], [])

    def test_report_counts_them_apart_and_does_not_fail(self):
        self.shots(city=60.0, late=None, not_taken=["late"])
        rows = check_blank.check(self.args())
        md, js = self.dir / "gate.md", self.dir / "gate.json"
        out = argparse.Namespace(md=str(md), json=str(js), no_fail=False, no_summary=True)
        with mock.patch("builtins.print"):
            self.assertEqual(check_blank.write(rows, out), 0)
        text = md.read_text()
        self.assertIn("1 ok, 0 failing", text)
        self.assertIn("1 not taken: time", text)
        self.assertIn("⏱ not taken: time", text)
        self.assertNotIn("MISSING", text)
        # merge reads the JSON of each shard: the mark survives it.
        merged = json.loads(js.read_text())["rows"]
        self.assertEqual([r.get("not_taken") for r in merged if r["spec"] == "late"], ["time"])

    def test_without_the_option_a_missing_shot_is_still_missing(self):
        self.shots(city=60.0, late=None)
        rows = {r["spec"]: r for r in check_blank.check(self.args(not_taken=None))}
        self.assertEqual(rows["late"]["fails"], ["MISSING"])


if __name__ == "__main__":
    unittest.main()
