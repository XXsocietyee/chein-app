"""tools/check_empty_group_lifecycle.py: flags a possibly empty Group that carries a lifecycle modifier, and nothing else."""
import importlib.util
import pathlib
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('check_empty_group_lifecycle', ROOT / 'tools/check_empty_group_lifecycle.py')
CHECK = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECK)


def lines(source):
    with tempfile.TemporaryDirectory() as tmp:
        path = pathlib.Path(tmp) / 'V.swift'
        path.write_text(source, encoding='utf-8')
        return list(CHECK.scan(path))


class EmptyGroupLifecycleTests(unittest.TestCase):
    def test_flags_the_r17_team_card_trap(self):
        self.assertEqual(lines('var body: some View {\n    Group {\n        if let team { card(team) }\n    }\n    .task(id: topicID) { team = await load() }\n}\n'), [2])
        self.assertEqual(lines('Group {\n    if !teams.isEmpty {\n        Section { rows }\n    }\n}\n.padding()\n.onAppear { load() }\n'), [1])

    def test_an_emptyview_branch_counts_as_empty(self):
        self.assertEqual(lines('Group {\n    if service == nil {\n        EmptyView()\n    } else if !loaded {\n        Skeleton()\n    } else {\n        Body()\n    }\n}\n.task { await load() }\n'), [1])
        self.assertEqual(lines('Group {\n    if let a { A(a) } else { EmptyView() }\n}\n.task { await load() }\n'), [1])

    def test_quiet_with_an_else_an_anchor_or_no_lifecycle(self):
        self.assertEqual(lines('Group {\n    if a { A() } else { B() }\n}\n.task { await load() }\n'), [])
        self.assertEqual(lines('ZStack {\n    Color.clear.frame(height: 0)\n    if let team { card(team) }\n}\n.task { await load() }\n'), [])
        self.assertEqual(lines('Group {\n    if a { A() }\n}\n.padding()\n'), [])
        self.assertEqual(lines('Group {\n    Header()\n    if a { A() }\n}\n.task { await load() }\n'), [])

    def test_the_repo_is_within_the_ratchet(self):
        self.assertEqual(CHECK.main(), 0)


if __name__ == '__main__':
    unittest.main()
