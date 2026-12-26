import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


DETAIL = "CheinUI/Sources/L11Checkout/L11LiveDetail.swift"


class SignUpReturnReadsTheEvent(unittest.TestCase):
    """activity-detail › 报名 › back: the event is read again, so a finished sign-up never offers 报名 a second time."""

    def test_the_sign_up_button_marks_the_form_as_opened(self):
        page = read(DETAIL)
        button = page.split("case .signUp?:")[1].split("case .waitlist(let place)?:")[0]
        self.assertIn("waitlistOpened = true", button)
        self.assertLess(button.index("waitlistOpened = true"), button.index("L11LiveDetailRoot.registrationPage"))

    def test_coming_back_reads_the_event_with_the_pull_read(self):
        page = read(DETAIL)
        appear = page.split(".onAppear {")[1].split("}\n    }")[0]
        self.assertIn("else if waitlistOpened { Task { await pullRefresh() } }", appear)
        self.assertIn("waitlistOpened = false", appear)


if __name__ == "__main__":
    unittest.main()
