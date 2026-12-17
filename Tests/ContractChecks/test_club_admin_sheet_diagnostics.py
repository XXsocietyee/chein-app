"""Protect unchanged admin guards and diagnose presentation, not a permission repair."""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class ClubAdminSheetDiagnosticContracts(unittest.TestCase):
    def test_diagnostics_are_debug_synthetic_counts_without_new_routes_or_identity_data(self):
        source=(ROOT/'App/ClubOperationsFixtureSupport.swift').read_text()
        self.assertTrue(source.startswith('#if DEBUG'))
        self.assertIn('manageTapCount += 1; destination = .init(target: .club(81))',source)
        self.assertIn('.cySheet(item: $destination)',source)
        self.assertIn('.onAppear { sheetAppearCount += 1; sheetVisible = true }',source)
        self.assertIn('.onDisappear { sheetDisappearCount += 1; sheetVisible = false }',source)
        diagnostic=source.split('private var presentationDiagnostic: String {',1)[1].split('\n    }',1)[0]
        for key in ['manageTaps=','destinationSet=','sheetVisible=','appeared=','disappeared=','reads=','writes=']:
            self.assertIn(key,diagnostic)
        for forbidden in ['accountID','token','URL','session','epoch','club.name','snapshot(']:
            self.assertNotIn(forbidden,diagnostic)
if __name__=='__main__':unittest.main()
