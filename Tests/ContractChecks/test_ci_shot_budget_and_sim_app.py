"""host-parity-shots.yml and cheinui-compile.yml: pictures survive a slow Mac, and a missing simulator app fails the run.

- 'Shoot pages' stops opening pages at its time budget (the clean pass and the second opening of blank pages), writes the
  pages left to gate/not-taken.txt, warns once, and the steps after it (compose, publish, blank gate) still run.
  The run block itself is executed here with xcrun, sleep, PlistBuddy and the clock replaced by small stubs.
- Intel job limits: 330 min (shots) and 300 min (app); 'Pack the simulator app' may use 150 min on Intel.
- cheinui-compile: on the branches that pack the app, a run with no uploaded app ends red.
- Every run block of both files passes `bash -n`.
"""
from pathlib import Path
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

try:
    import yaml
except ImportError:  # pragma: no cover
    yaml = None
try:
    import PIL  # noqa: F401
except ImportError:  # pragma: no cover
    PIL = None

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / ".github/workflows/host-parity-shots.yml"
COMPILE = ROOT / ".github/workflows/cheinui-compile.yml"
EXPR = re.compile(r"\$\{\{\s*(.*?)\s*\}\}")
PACK_IF = "startsWith(github.ref, 'refs/heads/ui/batch-') || github.ref == 'refs/heads/ui/preview-1220'"


def load(path):
    return yaml.safe_load(path.read_text())


def step(job, name):
    hits = [s for s in job["steps"] if s.get("name", "").startswith(name)]
    assert len(hits) == 1, name
    return hits[0]


def fill(script, values):
    """Replace ${{ expr }} with values[expr], or with a harmless word for bash -n."""
    return EXPR.sub(lambda m: values.get(m.group(1), "X"), script)


@unittest.skipIf(yaml is None, "PyYAML not installed")
class WorkflowShapeTests(unittest.TestCase):
    def test_every_run_block_parses_in_bash(self):
        for path in (SHOTS, COMPILE):
            for name, job in load(path)["jobs"].items():
                for s in job.get("steps", []):
                    if "run" in s:
                        r = subprocess.run(["bash", "-n"], input=fill(s["run"], {}), text=True, capture_output=True)
                        self.assertEqual(r.returncode, 0, f"{path.name} {name} {s.get('name')}: {r.stderr}")

    def test_intel_limits(self):
        shots = load(SHOTS)["jobs"]["shots"]
        self.assertEqual(shots["timeout-minutes"], "${{ inputs.runner == 'macos-26-intel' && 330 || 100 }}")
        env = step(shots, "Shoot pages")["env"]
        self.assertEqual(env["SHOT_BUDGET_MIN"], "${{ inputs.runner == 'macos-26-intel' && '200' || '70' }}")
        app = load(COMPILE)["jobs"]["app"]
        self.assertEqual(app["timeout-minutes"], "${{ inputs.runner == 'macos-26-intel' && 300 || 90 }}")
        self.assertEqual(step(app, "Pack the simulator app")["timeout-minutes"],
                         "${{ inputs.runner == 'macos-26-intel' && 150 || 25 }}")

    def test_the_clock_starts_first_and_the_gate_knows_what_was_not_taken(self):
        shots = load(SHOTS)["jobs"]["shots"]
        self.assertIn("JOB_T0=", shots["steps"][0]["run"])
        self.assertIn("--not-taken gate/not-taken.txt", step(shots, "Blank gate (")["run"])
        names = [s.get("name", s.get("uses", "")) for s in shots["steps"]]
        shoot = names.index("Shoot pages")
        for later in ("Compose pairs", "Publish pairs", "Blank gate ("):
            self.assertGreater(next(i for i, n in enumerate(names) if n.startswith(later)), shoot, later)

    def test_the_missing_app_check_follows_the_pack_condition(self):
        app = load(COMPILE)["jobs"]["app"]
        pack, check = step(app, "Pack the simulator app"), step(app, "The simulator app was uploaded")
        self.assertEqual(pack["if"], PACK_IF)
        self.assertEqual(check["if"], PACK_IF)
        self.assertNotIn("continue-on-error", check)
        self.assertEqual(check["env"], {"PACK": "${{ steps.simapp.outcome }}",
                                        "UPLOAD": "${{ steps.simapp_upload.outcome }}"})
        upload = step(app, "Upload the simulator app")
        self.assertEqual(upload["id"], "simapp_upload")
        self.assertEqual(upload["with"]["name"], "Questify-sim-arm64-${{ steps.simapp.outputs.kind }}-${{ github.sha }}")
        order = [s.get("name") for s in app["steps"]]
        self.assertGreater(order.index(check["name"]), order.index("Upload the small copy"))

    def test_the_missing_app_check_fails_unless_packed_and_uploaded(self):
        script = step(load(COMPILE)["jobs"]["app"], "The simulator app was uploaded")["run"]
        with tempfile.TemporaryDirectory() as d:
            for pack, upload, rc in (("success", "success", 0), ("failure", "", 1), ("success", "failure", 1),
                                     ("", "", 1)):
                env = dict(os.environ, PACK=pack, UPLOAD=upload, GITHUB_STEP_SUMMARY=f"{d}/summary.md")
                r = subprocess.run(["bash", "--noprofile", "--norc", "-eo", "pipefail", "-c", script], env=env,
                                   text=True, capture_output=True)
                self.assertEqual(r.returncode, rc, (pack, upload, r.stdout, r.stderr))
                if rc:
                    self.assertIn("::error title=No simulator app::", r.stdout)


SHOT = """import random, sys
from PIL import Image
path = sys.argv[1]
name = path.rsplit('/', 1)[-1][:-4]
im = Image.new('RGB', (201, 437), (20, 20, 20))
if name not in ('b', 'springboard'):
    rnd = random.Random(name)
    im.putdata([(rnd.randrange(256), rnd.randrange(256), rnd.randrange(256)) for _ in range(201 * 437)])
im.save(path)
"""


@unittest.skipIf(yaml is None or PIL is None, "PyYAML or Pillow not installed")
class ShootBudgetTests(unittest.TestCase):
    """Runs the real 'Shoot pages' block. The clock moves 60 s at every `date +%s`; page b always shoots blank."""

    def run_shoot(self, budget_min, specs=("a", "b", "c", "d", "e")):
        d = Path(self._tmp.name)
        work, bin_ = d / "work", d / "bin"
        for p in (work / "DerivedData-Host/Build/Products/Debug-iphonesimulator/CheinHost.app", bin_):
            p.mkdir(parents=True, exist_ok=True)
        (work / "tools").symlink_to(ROOT / "tools")
        (work / "specs.txt").write_text("\n".join(specs) + "\n")
        (d / "clock").write_text("0")
        (d / "shot.py").write_text(SHOT)
        real_py, real_date = sys.executable, shutil.which("date")
        stubs = {
            "xcrun": f'#!/bin/bash\nif [ "$4" = screenshot ]; then "{real_py}" "{d}/shot.py" "${{@: -1}}"; fi\nexit 0\n',
            "PlistBuddy": "#!/bin/bash\necho com.example.host\n",
            "sleep": "#!/bin/bash\nexit 0\n",
            "uname": "#!/bin/bash\necho arm64\n",
            "date": f'#!/bin/bash\nif [ "$1" = "+%s" ]; then n=$(cat "{d}/clock"); echo $((n + 60)) > "{d}/clock"; '
                    f'echo $n; else exec "{real_date}" "$@"; fi\n',
            "python3": f'#!/bin/bash\n[ "$1" = -m ] && [ "$2" = pip ] && exit 0\nexec "{real_py}" "$@"\n',
        }
        for name, text in stubs.items():
            (bin_ / name).write_text(text)
            (bin_ / name).chmod(0o755)
        script = step(load(SHOTS)["jobs"]["shots"], "Shoot pages")["run"].replace("/usr/libexec/PlistBuddy", "PlistBuddy")
        script = fill(script, {"steps.sim.outputs.udid": "SIM", "github.event.inputs.lang": "zh",
                               "steps.pick.outputs.ids": " ".join(specs)})
        env = dict(os.environ, PATH=f"{bin_}:{os.environ['PATH']}", JOB_T0="0", SHOT_BUDGET_MIN=str(budget_min),
                   INPUT_WAIT="0", GITHUB_STEP_SUMMARY=str(d / "summary.md"))
        r = subprocess.run(["bash", "--noprofile", "--norc", "-eo", "pipefail", "-c", script], cwd=work, env=env,
                           text=True, capture_output=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        lines = lambda f: (work / "gate" / f).read_text().split()
        return r.stdout, lines, work, d

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)

    def test_stops_at_the_budget_and_warns_once(self):
        out, lines, work, d = self.run_shoot(budget_min=3)
        self.assertEqual(sorted(p.stem for p in (work / "native").glob("*.png")), ["a", "b", "c"])
        self.assertEqual(lines("not-taken.txt"), ["d", "e"])
        # b was blank, but the budget was spent: it is not opened again (and keeps its BLANK verdict).
        self.assertEqual(lines("again.txt"), [])
        self.assertEqual(lines("not-again.txt"), ["b"])
        self.assertEqual(out.count("::warning"), 1, out)
        self.assertIn("not taken: time (2): d e", out)
        self.assertIn("Not taken: time (2): d e", (d / "summary.md").read_text())
        # The blank gate on what exists: d and e are 'not taken: time', b is BLANK, nothing is MISSING.
        sys.path.insert(0, str(ROOT / "tools/parity"))
        try:
            import importlib
            cb = importlib.import_module("check_blank")
            from unittest import mock
            import types
            ps = types.ModuleType("page_states")
            ps.catalog = lambda: {}
            ps.baseline = lambda states: "normal"
            with mock.patch.dict(sys.modules, {"page_states": ps}):
                import argparse
                rows = cb.check(argparse.Namespace(
                    specs=str(work / "specs.txt"), shots=str(work / "native"), springboard=None, thumbs=None,
                    min_std=4.0, max_red=0.3, same_mean=0.6, same_moved=0.001, again=str(work / "gate/again.txt"),
                    not_taken=str(work / "gate/not-taken.txt")))
        finally:
            sys.path.remove(str(ROOT / "tools/parity"))
        verdicts = {r["spec"]: (r["fails"], r.get("not_taken")) for r in rows}
        self.assertEqual(verdicts, {"a": ([], None), "b": (["BLANK"], None), "c": ([], None),
                                    "d": ([], "time"), "e": ([], "time")})

    def test_with_time_left_every_page_is_taken_and_blanks_are_opened_again(self):
        out, lines, work, _ = self.run_shoot(budget_min=200)
        self.assertEqual(sorted(p.stem for p in (work / "native").glob("*.png")), ["a", "b", "c", "d", "e"])
        self.assertEqual(lines("not-taken.txt"), [])
        self.assertEqual(lines("again.txt"), ["b"])
        self.assertIn("again after 12 s: b", out)
        self.assertNotIn("::warning", out)


if __name__ == "__main__":
    unittest.main()
