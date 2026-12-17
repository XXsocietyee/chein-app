from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class PlayExperienceReturnMountChecks(unittest.TestCase):
 def test_same_owner_return_does_not_drop_free_host_and_current_mode_still_fences(self):
  s=(ROOT/'App/PlayExperienceView.swift').read_text()
  self.assertIn('.task(id: PlayExperiencePresentationKey(model: model))',s)
  self.assertIn('if presentationMount.enter(model) { selectedNode = nil; presentedMode = nil }',s)
  self.assertIn('model !== next || session != next.identity',s)
  self.assertIn('private var model: PlayExperienceCoordinator?',s)
  self.assertIn('(model.snapshot == nil && presentedMode == .freeExploration)',s)
  self.assertIn('if let mode, mode != .cityOrientation { selectedNode = nil; confirmEnd = false }',s)
 def test_disabled_identifier_stays_on_leaf_instead_of_parent_override(self):
  s=(ROOT/'App/PlayExperienceView.swift').read_text()
  self.assertIn('Text("playx.disabled").accessibilityIdentifier("playx.disabled")',s)
  self.assertIn('Text("playx.disabled").font(CYTypography.bodyCompact).foregroundStyle(CYColor.textSecondary)\n                                .accessibilityIdentifier("playx.disabled")',s)
  # Loading is a skeleton leaf carrying its own id and the page's words (one indicator, P42; mp-journey 11-29).
  self.assertIn('CYSkeleton(label: "topic.loading")\n                        .padding(CYSpacing.lg)\n                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)\n                        .accessibilityIdentifier("playMode.loading")',s)
  self.assertNotIn('Label("designR2Play.run.loading", systemImage: "hourglass")',s)
  self.assertNotIn('.padding().accessibilityIdentifier("playMode.loading")',s)
if __name__=='__main__':unittest.main()
