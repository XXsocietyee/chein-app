"""mp-nav r3: venue door QR (MP pages/index/index.js:353-410 consumeDoorScene → POST /api/play/scan-entry) opens play/topic in Release.

The app built DoorReferralService with scanEnabled: false, so every 32-hex door code landed on 这张码暂时打不开. A guest gets
the MP 登录后继续 step (scan-entry is login-gated, loginReason 'play') and the code reopens once after sign-in."""
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
DOOR = (W / 'App/AppSessionDoorEntry.swift').read_text()
VIEW = (W / 'App/NativeEntryLandingView.swift').read_text()
SESSION = (W / 'App/AppSession.swift').read_text()
SERVICE = (W / 'Core/DoorReferralService.swift').read_text()
LEASES = (W / 'App/ReviewedPlayerWriteLeases.swift').read_text()
ROUTES = (W / 'Core/ChinaReviewedRouteCapability.swift').read_text()
STRINGS = (W / 'Resources/Localizable.xcstrings').read_text()


class DoorScanEntryTests(unittest.TestCase):
    def test_scan_on_in_composition(self):
        self.assertIn('scanEnabled: true, bindingEnabled: true', DOOR)
        self.assertIn('"/api/play/scan-entry": .liveInProduction', ROUTES)
        self.assertIn('"api/play/scan-entry"', LEASES)

    def test_request_shape_matches_mp(self):
        self.assertIn('path: "api/play/scan-entry", field: "code", value: code', SERVICE)

    def test_guest_sign_in_step(self):
        self.assertIn('failure = "door.signInDetail"', VIEW)
        self.assertIn('Button { showsLogin = true } label: { Text("door.signIn") }', VIEW)
        self.assertIn('else if case .door = entry.intent { LoginView(intent: .player) }', VIEW)
        for key in ('"door.signIn"', '"door.signInDetail"'):
            self.assertIn(key, STRINGS)

    def test_resend_after_sign_in(self):
        self.assertIn('if oldAccount == nil, DoorParsing.scene(door.scene) != nil { guestDoorResend = door }', DOOR)
        self.assertIn('receiveNativeIntent(.door(DoorIntent(scene: door.scene, inviter: nil)))', DOOR)
        self.assertIn('case .door(let door) = entry.intent { dismissNativeEntry(); holdGuestDoor(door, oldAccount: oldAccount) }', SESSION)
        self.assertIn('resendGuestDoor(oldAccount: oldAccount)', SESSION)
        self.assertIn('func dismissNativeEntry() { guestDoorResend = nil;', SESSION)


if __name__ == '__main__':
    unittest.main()
