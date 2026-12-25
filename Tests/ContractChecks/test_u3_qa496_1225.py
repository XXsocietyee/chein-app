"""QA-496: the sign-up form shows no idle waitlist block and masks a saved person's phone in the last question."""
import unittest
from pathlib import Path

SHEET = (Path(__file__).resolve().parents[2] / "App/RegistrationSheetView.swift").read_text(encoding="utf-8")


class QA496(unittest.TestCase):
    def test_waitlist_only_when_full_or_the_player_is_or_may_go_on_it(self):
        self.assertIn("if hostReservation == nil, flow.selectedTicket?.isSoldOut == true || holdsWaitlistPlace {", SHEET)
        rule = SHEET.split("private var holdsWaitlistPlace: Bool {")[1].split("\n    }\n")[0]
        self.assertIn("return status.state != .none || status.eligibility == .eligible", rule)
        self.assertIn("if flow.waitlistOutcomeUnknown { return true }", rule)

    def test_confirm_question_masks_a_saved_phone(self):
        message = SHEET.split("private var confirmationMessage: String {")[1].split("\n    }\n")[0]
        self.assertIn("selectedParticipantRow.map { Self.maskedPhone($0.mobilePhone) } ?? review.draft.trimmedPhone", message)
        self.assertEqual(message.count("trimmedPhone"), 1)

    def test_raw_create_response_stays_out_of_release(self):
        before, after = SHEET.split('Text("registration.form.createdResponse")')
        self.assertGreater(before.rindex("#if DEBUG"), before.rindex("#endif"))
        self.assertIn('accessibilityIdentifier("registration.form.readStatus")', after.split("#endif")[0])


if __name__ == "__main__":
    unittest.main()
