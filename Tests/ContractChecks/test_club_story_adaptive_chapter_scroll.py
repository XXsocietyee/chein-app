from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class ClubStoryAdaptiveChapterScrollChecks(unittest.TestCase):
 def test_observed_middle_chapter_converges_in_bounded_selector_geometry(self):
  # Tests the copied scalar formula, not UIKit behavior.
  for start in [-173.7,280.3]:
   x=start;left,right,width=40,380,257.7
   for _ in range(8):
    if left<=x and x+width<=right:break
    d=left-x+8 if x<left else right-x-width-8
    x+=min((right-left)*.35,max(-(right-left)*.35,d))
   self.assertGreaterEqual(x,left);self.assertLessEqual(x+width,right)
if __name__=='__main__':unittest.main()
