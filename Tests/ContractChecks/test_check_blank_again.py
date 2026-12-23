"""tools/parity/check_blank.py: a late page is opened again and called slow, and a baseline is never compared with itself.

No Pillow and no pictures: a "shot" is a small JSON file here, and load, stats and diff read that.
"""
import argparse
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import types
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_blank", ROOT / "tools/parity/check_blank.py")
check_blank = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check_blank)

STATES = {"city": ["normal", "picked"], "story": ["fork", "chapter"], "late": ["normal"], "gone": ["normal"]}
pages = types.ModuleType("page_states")
pages.catalog = lambda: STATES
pages.baseline = lambda states: "normal" if "normal" in states else states[0]


class BlankPagesTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.dir = Path(folder.name)
        for patch in (mock.patch.dict(sys.modules, {"page_states": pages}),
                      mock.patch.object(check_blank, "load", lambda path: json.loads(Path(path).read_text())),
                      mock.patch.object(check_blank, "stats", lambda shot: (shot["std"], 0.0)),
                      mock.patch.object(check_blank, "diff", lambda a, b: (0.0, 0.0) if a == b else (50.0, 1.0))):
            patch.start()
            self.addCleanup(patch.stop)

    def shots(self, **stds):
        names = [name.replace("__", "@") for name in stds]
        for name, std in zip(names, stds.values()):
            if std is not None:
                (self.dir / f"{name}.png").write_text(json.dumps({"std": std}))
        (self.dir / "specs.txt").write_text("\n".join(names))

    def verdicts(self, again=()):
        (self.dir / "again.txt").write_text("\n".join(again))
        args = argparse.Namespace(specs=self.dir / "specs.txt", shots=self.dir, springboard=None, thumbs=None, min_std=4.0,
                                  max_red=0.3, same_mean=0.6, same_moved=0.001, again=str(self.dir / "again.txt"))
        return {row["spec"]: row for row in check_blank.check(args)}

    def test_blank_and_missing_pages_are_opened_again(self):
        self.shots(city=60.0, late=0.0, gone=None)
        args = argparse.Namespace(specs=self.dir / "specs.txt", shots=self.dir, min_std=4.0)
        self.assertEqual(check_blank.blanks(args), ["late", "gone"])

    def test_a_late_page_passes_as_slow_and_a_stuck_one_stays_blank(self):
        self.shots(late=50.0, city=0.0)
        rows = self.verdicts(again=["late", "city"])
        self.assertEqual((rows["late"]["fails"], rows["late"].get("slow")), ([], True))
        self.assertEqual((rows["city"]["fails"], rows["city"].get("slow")), (["BLANK"], None))

    def test_the_baseline_is_not_compared_with_itself(self):
        self.shots(city=60.0, city__normal=60.0, city__picked=60.0, story=40.0, story__fork=40.0, story__chapter=40.0)
        rows = self.verdicts()
        for spec in ("city", "city@normal", "story", "story@fork"):
            self.assertEqual(rows[spec]["fails"], [], spec)
        self.assertEqual(rows["city@picked"]["fails"], ["SAME as normal"])
        self.assertEqual(rows["story@chapter"]["fails"], ["SAME as fork"])


if __name__ == "__main__":
    unittest.main()
