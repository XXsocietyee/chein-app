"""L15Account: no loader on a view that can be empty.

隐私与定位 › 你的数据 never appeared: its `.task` hung on `Group { if … { … } }`. While nothing was loaded the group
had no view, so the task never ran and nothing was ever loaded. A `Group` hands its modifiers to its children;
an `if` without `else` (or a `ForEach` over nothing) gives it none. This check fails on `.task`, `.onAppear`,
`.onChange`, `.onReceive` or `.refreshable` attached to a `Group` or `ForEach` whose content can be empty.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = ROOT / "CheinUI" / "Sources" / "L15Account"
LIFECYCLE = (".task", ".onAppear", ".onChange", ".onReceive", ".refreshable")
OPENER = re.compile(r"^(Group|ForEach\b.*?)\s*\{\s*$")


def _indent(line: str) -> int:
    return len(line) - len(line.lstrip())


def blocks(text: str):
    """(line number, opener, body lines, modifier lines) for each `Group {` / `ForEach … {` block."""
    lines = text.split("\n")
    for start, line in enumerate(lines):
        stripped = line.strip()
        if not OPENER.match(stripped):
            continue
        depth = _indent(line)
        for end in range(start + 1, len(lines)):
            if lines[end].strip().startswith("}") and _indent(lines[end]) == depth:
                body = lines[start + 1:end]
                mods = []
                k = end + 1
                while k < len(lines) and lines[k].strip().startswith(".") and _indent(lines[k]) >= depth:
                    mods.append(lines[k].strip())
                    k += 1
                yield start + 1, stripped, body, mods
                break


def can_be_empty(opener: str, body: list[str]) -> bool:
    """A ForEach can always be empty. A Group can be empty unless its top level is one unconditional view or an
    if/else chain that ends in `else`."""
    if opener.startswith("ForEach"):
        return True
    inner = [line for line in body if line.strip() and not line.strip().startswith("//")]
    if not inner:
        return True
    top = min(_indent(line) for line in inner)
    top_lines = [line.strip() for line in inner if _indent(line) == top]
    if not top_lines[0].startswith(("if ", "if let ", "switch ")):
        return False  # an unconditional first view
    if top_lines[0].startswith("switch "):
        return False  # a switch must be exhaustive; Swift checks that
    return not any(line.startswith("} else {") for line in top_lines)


class NoLoaderOnAnEmptyView(unittest.TestCase):
    def test_no_lifecycle_modifier_on_a_group_that_can_be_empty(self):
        found = []
        for path in sorted(LANE.glob("*.swift")):
            for number, opener, body, mods in blocks(path.read_text(encoding="utf-8")):
                if any(mod.startswith(LIFECYCLE) for mod in mods) and can_be_empty(opener, body):
                    found.append(f"{path.relative_to(ROOT)}:{number} {opener}")
        self.assertEqual(found, [], "a loader on a view that can be empty never runs: " + ", ".join(found))

    def test_your_data_loads_from_the_page(self):
        page = (LANE / "PrivacyScreen.swift").read_text(encoding="utf-8")
        group = (LANE / "PrivacyYourData.swift").read_text(encoding="utf-8")
        self.assertIn("@StateObject private var yourData = PrivacyYourDataModel()", page)
        self.assertIn(".task(id: phase) { await yourData.load(state: phase) }", page)
        body = group[group.index("struct PrivacyYourDataGroup: View"):]
        self.assertNotIn(".task", body[:body.index("private var usageRow")])

    def test_the_check_sees_the_old_construction(self):
        old = (
            "        Group {\n"
            "            if shows {\n"
            "                Text(\"a\")\n"
            "            }\n"
            "        }\n"
            "        .task(id: state) { await load() }\n"
        )
        hits = [b for b in blocks(old) if any(m.startswith(LIFECYCLE) for m in b[3]) and can_be_empty(b[1], b[2])]
        self.assertEqual(len(hits), 1)
        closed = old.replace("            }\n        }\n", "            } else {\n                Text(\"b\")\n            }\n        }\n")
        hits = [b for b in blocks(closed) if any(m.startswith(LIFECYCLE) for m in b[3]) and can_be_empty(b[1], b[2])]
        self.assertEqual(hits, [])


if __name__ == "__main__":
    unittest.main()
