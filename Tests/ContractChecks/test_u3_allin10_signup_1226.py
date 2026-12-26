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


SHEET = "App/RegistrationSheetView.swift"


class ParticipantPickKeepsTheForm(unittest.TestCase):
    """checkout › 参与人 (a pushed page): the form under it is not left, so the picked person applies on 确认."""

    def lifecycle(self):
        return read(SHEET).split("private struct RegistrationOrderAndLifecycleModifier: ViewModifier {")[1].split("private struct RegistrationSelectionHaptics")[0]

    def test_the_sheet_names_its_own_pushed_pages(self):
        sheet = read(SHEET)
        self.assertIn("private var coveredByOwnPage: Bool { showingParticipantSheet || uncertainOrderID != nil }", sheet)
        self.assertIn("coveredByOwnPage: coveredByOwnPage", sheet)
        self.assertIn(".navigationDestination(isPresented: $showingParticipantSheet) { participantPickPage }", sheet)

    def test_disappearing_under_its_own_page_is_no_leave(self):
        body = self.lifecycle()
        self.assertIn("if coveredByOwnPage { keptOpen = true } else { flow.leave() }", body)
        self.assertNotIn(".onDisappear { flow.leave() }", body)

    def test_coming_back_keeps_the_flow_for_the_same_account(self):
        body = self.lifecycle()
        task = body.split(".task(id: flow.identity) {")[1].split(".task(id: flow.waitlistReadKey)")[0]
        kept = task.split("if keptOpen {")[1].split("flow.open()")[0]
        self.assertIn("keptOpen = false", kept)
        self.assertIn("if flow.hasCurrentSession {", kept)
        self.assertIn("guard flow.canEdit, !flow.activity.tickets.isEmpty else { return }", kept)
        self.assertIn("await flow.loadParticipants()", kept)
        self.assertIn("if flow.quoteState.quoteValue == nil { await flow.requestQuote() }", kept)
        # Another account (or no session) still opens the flow anew.
        self.assertLess(task.index("if keptOpen {"), task.index("flow.open()"))


if __name__ == "__main__":
    unittest.main()
