import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L11 = ROOT / "CheinUI/Sources/L11Checkout"


def read(name):
    return (L11 / name).read_text(encoding="utf-8")


def app(name):
    return (ROOT / "App" / name).read_text(encoding="utf-8")


def state(page, word):
    return page.split(f'case "{word}":')[1].split("        case ")[0].split("        default:")[0]


class LiveDetailStatesLeadOn(unittest.TestCase):
    """u3-allin 1226: the members-only and cancelled states of activity-detail had no action."""

    def test_the_gate_keeps_the_club_id_of_the_server(self):
        self.assertIn("case clubOnly(message: String?, clubID: String? = nil)", read("L11CheckoutData.swift"))
        live = app("CheinDataL11CheckoutLive.swift")
        self.assertIn("case .clubRequired(let clubID, let message):", live)
        self.assertIn("clubID: clubID.flatMap { $0 > 0 ? String($0) : nil }", live)

    def test_the_gate_opens_the_club_or_the_event_list(self):
        gate = state(read("L11LiveDetail.swift"), "gate")
        self.assertIn('go(L11Dest("club-detail", params: ["id": club]))', gate)
        self.assertIn('t("查看俱乐部", "View club")', gate)
        self.assertEqual(gate.count("actionTitle:"), 2)
        self.assertIn("action: browse", gate)

    def test_the_cancelled_state_leads_to_other_events(self):
        cancelled = state(read("L11LiveDetail.swift"), "cancelled")
        self.assertIn("actionTitle: browseTitle", cancelled)
        self.assertIn("action: browse", cancelled)


class ServerSentenceRule(unittest.TestCase):
    """A refusal or gate sentence: Chinese, at most 80, no exception/error; English has its own line."""

    def test_one_rule_in_the_lane(self):
        data = read("L11CheckoutData.swift")
        rule = data.split("public enum L11ServerSentence {")[1].split("\n}\n")[0]
        self.assertIn("public static let limit = 80", rule)
        self.assertIn('guard lang != .en, let text = usable(server) else { return lang == .en ? en : zh }', rule)
        self.assertIn('!lower.contains("exception"), !lower.contains("error")', rule)
        self.assertIn("0x4E00...0x9FFF", rule)

    def test_gate_and_host_cancel_use_it(self):
        self.assertIn("L11ServerSentence.shown(server, lang, zh: zh, en: en)", read("L11LiveHostCancel.swift"))
        page = read("L11LiveDetail.swift")
        self.assertIn('L11ServerSentence.shown(server, lang, zh: "加入俱乐部后查看", en: "Join the club to see it")', page)
        self.assertNotIn("gateMessage ??", page)


    def test_official_sign_up_sentences_use_it(self):
        live = app("CheinDataL11CheckoutLive.swift")
        recovery = live.split("private struct L11OfficialSignupRecovery: View {")[1].split("private struct L11OfficialSignupSafety")[0]
        self.assertIn('lang == .en ? "" : (L11ServerSentence.usable(model.flow?.failureMessage) ?? "")', recovery)
        self.assertIn("if lang != .en, case .settled(_, let message)? = model.flow?.phase, let sentence = L11ServerSentence.usable(message) {", recovery)
        self.assertNotIn("PlayerGapReply.sentence", recovery)


    def test_sign_up_sheet_refusals_use_it(self):
        sheet = app("RegistrationSheetView.swift")
        line = sheet.split("static func serverLine(_ message: String?, _ copy: CoreLoopCopy) -> String? {")[1].split("\n    }\n")[0]
        self.assertIn("guard let sentence = L11ServerSentence.usable(message) else { return nil }", line)
        self.assertIn("return copy.isChinese || shown != sentence ? shown : nil", line)
        self.assertIn("subtitle: Self.serverLine(sentence, CoreLoopCopy(locale: locale))", sheet)
        self.assertIn('case .priceRefused(let message): return Self.serverLine(message, copy) ?? appLocalized(', sheet)
        self.assertIn("case .paymentUnavailable(let message): return Self.serverLine(message, copy) ?? appLocalized(", sheet)
        self.assertIn("RegistrationSheetView.serverLine(issue.serverMessage, CoreLoopCopy(locale: locale))", sheet)
        self.assertNotIn("CoreLoopCopy(locale: locale).tr(message)", sheet)


class LetterCircles(unittest.TestCase):
    """Fixed letter circles cap their letter at .xxxLarge; the live host row hides it from VoiceOver."""

    def test_avatar_letter_is_capped(self):
        avatar = read("Chrome.swift").split("struct L11Avatar: View {")[1].split("static func tone")[0]
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)", avatar)
        self.assertLess(avatar.index(".dynamicTypeSize("), avatar.index(".frame(width: CheinHit.minimum"))

    def test_live_host_letter_is_hidden(self):
        page = read("L11LiveDetail.swift")
        host = page.split("L11Avatar(name: host, index: 0)")[1].split("}")[0]
        self.assertIn(".accessibilityHidden(true)", host)


if __name__ == "__main__":
    unittest.main()
