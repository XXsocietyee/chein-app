"""Source contracts only. Native SwiftUI/XCTest execution remains a separate gate."""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class ProfileDraftReviewLayoutContracts(unittest.TestCase):
 def read(self,p):return (ROOT/p).read_text()
 def testLocalRestoreAndConfirmationContractStillBelongToExactReview(self):
  host=self.read('App/ProfileEditView.swift');popups=self.read('App/MemberAreaPopupSurfaces.swift')
  for token in ['case .reviewRestore:', 'appLocalized("profile.reviewRestore.confirm"', 'isDestructive: true', 'CYConfirmSheet']:
   self.assertIn(token,popups)
if __name__=='__main__':unittest.main()
