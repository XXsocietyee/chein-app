"""u3 all-in 2, area signupsheet (12-26): the waitlist refusal, a busy host cancel, the official status note."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


class WaitlistRefusalIsShown(unittest.TestCase):
    def setUp(self):
        self.sheet = read("App/RegistrationSheetView.swift")

    def test_the_waitlist_section_draws_the_kept_refusal(self):
        section = self.sheet.split("@ViewBuilder private var waitlistSection: some View {", 1)[1].split("if let status = flow.waitlistStatus {", 1)[0]
        self.assertIn("Self.waitlistRefusalLine(flow.shownWaitlistRefusal, CoreLoopCopy(locale: locale))", section)
        self.assertIn('symbol: "exclamationmark.triangle"', section)
        self.assertIn('"registration.waitlist.refusal"', section)

    def test_english_page_never_shows_the_server_sentence(self):
        helper = self.sheet.split("static func waitlistRefusalLine(", 1)[1].split("static func serverLine(", 1)[0]
        self.assertIn("L11ServerSentence.usable(refusal)", helper)
        self.assertIn("copy.isChinese ? sentence :", helper)


class BusyHostCancel(unittest.TestCase):
    def test_live_data_maps_busy_and_does_not_reread(self):
        live = read("App/CheinDataL11CheckoutLive.swift")
        self.assertIn("} catch ActivityHostCancelFailure.busy {\n            return .busy", live)
        form = read("CheinUI/Sources/L11Checkout/L11LiveHostCancel.swift")
        self.assertIn("case busy", form)
        busy = form.split("case .busy:", 1)[1].split("}", 1)[0]
        self.assertIn("上一次取消还在处理，请稍候", busy)
        self.assertNotIn("reread", busy)

    def test_old_sheet_says_busy_and_filters_server_text(self):
        view = read("App/ActivityHostCancelView.swift")
        self.assertIn("catch ActivityHostCancelFailure.busy {", view)
        self.assertIn("上一次取消还在处理，请稍候", view)
        self.assertIn("L11ServerSentence.usable(msg)", view)
        self.assertIn("c.isChinese ? L11ServerSentence.usable(server) : nil", view)
        self.assertNotIn("c.tr($0) }\n                            ?? s(\"activity.hostCancel.blockedFallback\")", view)


class OfficialStatusNote(unittest.TestCase):
    def setUp(self):
        live = read("App/CheinDataL11CheckoutLive.swift")
        self.note = live.split("static func officialNotice(", 1)[1].split("static func nonempty(", 1)[0]

    def test_paused_has_our_own_english_line_and_the_mp_fallback(self):
        self.assertIn('guard chinese else { return "This event is paused for now." }', self.note)
        self.assertIn("L11ServerSentence.usable(event.pausedReason) ?? \"活动暂时暂停，等待运营处理后恢复\"", self.note)

    def test_blocked_reason_is_chinese_page_only(self):
        self.assertIn("guard event.recruitmentBlocked == true, chinese else { return nil }", self.note)
        self.assertIn("L11ServerSentence.usable(event.recruitmentBlockedReason)", self.note)


if __name__ == "__main__":
    unittest.main()
