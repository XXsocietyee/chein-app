"""pickup-teams 扫码: the button shows on a device that can scan, and the tap asks for the camera.

`DataScannerViewController.isAvailable` is false until camera access is given, so it must not decide whether 扫码 shows.
"""
import unittest
from pathlib import Path

SOURCE = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L10Teams/L10PickupTeams.swift"


class PickupScanPermission(unittest.TestCase):
    def setUp(self):
        self.text = SOURCE.read_text(encoding="utf-8")

    def test_button_does_not_wait_for_access(self):
        self.assertNotIn("DataScannerViewController.isAvailable", self.text)
        self.assertIn("if L10PickupScanner.isSupported {", self.text)

    def test_tap_asks_then_opens_or_leads_to_settings(self):
        self.assertIn("case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)", self.text)
        self.assertIn("if allowed { scanning = true } else { cameraOff = true }", self.text)
        self.assertIn("UIApplication.openSettingsURLString", self.text)


if __name__ == "__main__":
    unittest.main()
