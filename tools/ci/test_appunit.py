import io
import json
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

from appunit import compare, results, split


class AppUnitTests(unittest.TestCase):
    def test_split_preserves_every_class_and_other_schemes(self):
        groups = [{"A"}, {"B"}, {"C"}, {"D", "E", "F"}]
        classes = set.union(*groups)
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            halves = []
            for shard in ("04a", "04b"):
                for n, group in enumerate(groups, 1):
                    path = folder / f"QuestifyAppUnitTests-Shard{n:02}.xctestplan"
                    path.write_text(json.dumps({"testTargets": [{
                        "target": {"name": "QuestifyAppUnitTests"},
                        "skippedTests": sorted(classes - group),
                    }]}))
                split(shard, folder)
                halves.append(classes - set(json.loads(path.read_text())["testTargets"][0]["skippedTests"]))
                for n in range(1, 4):
                    other = folder / f"QuestifyAppUnitTests-Shard{n:02}.xctestplan"
                    self.assertEqual(classes - set(json.loads(other.read_text())["testTargets"][0]["skippedTests"]), groups[n - 1])
            self.assertEqual(set.union(*halves), groups[3])
            self.assertFalse(set.intersection(*halves))

    def test_status_is_per_method_and_missing_is_not_a_pass(self):
        log = """Test Case '-[QuestifyAppUnitTests.A testA]' failed (0.1 seconds).
Test Case '-[QuestifyAppUnitTests.A testB]' passed (0.1 seconds)."""
        old = results(log)
        self.assertEqual(old, {"A.testA": "failed", "A.testB": "passed"})
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            (folder / "base-02.json").write_text(json.dumps(old))
            (folder / "head-02.json").write_text(json.dumps({"A.testA": "failed"}))
            output = io.StringIO()
            with redirect_stdout(output), self.assertRaises(SystemExit):
                compare(folder, ["02"])
            self.assertIn("failed | failed", output.getvalue())
            self.assertIn("passed | 未记录", output.getvalue())


if __name__ == "__main__":
    unittest.main()
