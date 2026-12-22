"""Pins every file under proto/games to the committed manifest of path and sha256.

Owner rule: City Monopoly (proto/games/monopoly.html), City Mist (proto/games/mist.html) and City Orienteering
(proto/games/world/**) are the owner's finished builds. They are referenced directly and must not change by a single
byte, and nothing of them may be rebuilt in SwiftUI.

The manifest (fixtures/owner_games_manifest.json) was generated from `git ls-tree -r origin/proto/integrated-1218
proto/games` with each blob's sha256. Only the owner may change these files; when they ship a new build, regenerate
the manifest from their branch in the same change.

OWNER_GAMES_ROOT may point at another checkout (used to prove the check catches a one-byte change in a copy).
"""
import hashlib
import json
import os
import pathlib
import unittest

ROOT = pathlib.Path(os.environ.get("OWNER_GAMES_ROOT") or pathlib.Path(__file__).resolve().parents[2])
MANIFEST = pathlib.Path(__file__).resolve().parent / "fixtures" / "owner_games_manifest.json"


def current_files() -> dict:
    games = ROOT / "proto" / "games"
    found = {}
    for path in sorted(games.rglob("*")):
        if path.is_file() or path.is_symlink():
            rel = path.relative_to(ROOT).as_posix()
            found[rel] = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else "symlink"
    return found


class OwnerGamesUntouchedTests(unittest.TestCase):
    def test_every_owner_game_file_matches_the_manifest(self):
        manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
        rule = manifest["rule"]
        expected = manifest["files"]
        self.assertTrue(expected, "the owner games manifest is empty")
        actual = current_files()

        changed = sorted(p for p in expected if p in actual and actual[p] != expected[p])
        missing = sorted(p for p in expected if p not in actual)
        added = sorted(p for p in actual if p not in expected)
        problems = (
            [f"changed: {p}" for p in changed]
            + [f"missing: {p}" for p in missing]
            + [f"added: {p}" for p in added]
        )
        self.assertEqual(
            problems,
            [],
            "\n".join([rule, "proto/games no longer matches Tests/ContractChecks/fixtures/owner_games_manifest.json:"] + problems),
        )

    def test_bundled_three_js_is_the_cdnjs_r128_file(self):
        # world/index.html loads three.js r128 from cdnjs; the app injects this copy because the web view is offline.
        folder = pathlib.Path(__file__).resolve().parents[2] / "CheinUI/Sources/CheinAssets/assets/vendor/three"
        data = (folder / "three.min.js").read_bytes()
        self.assertEqual(len(data), 603445)
        self.assertEqual(hashlib.sha256(data).hexdigest(), "9274bbcec8d96168626c732b5d31c775aa8cfb7eaa0599bec0c175908a2c1ce2")
        self.assertIn("MIT License", (folder / "LICENSE").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
