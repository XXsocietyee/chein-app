"""12-26, wave 5: the journey pages (report, settle, seats, landing, promo) against the approved HTML and the language
chosen in the app. Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LANE = 'CheinUI/Sources/L05Journey/'
INVITE = 'App/CheinDataL05JourneyInviteLive.swift'
SEATS = 'App/CheinDataL05JourneySeatsLive.swift'
SETTLE = 'App/CheinDataL05JourneySettleLive.swift'
MODEL = 'App/PlayerJourneyReadBindings.swift'


def code(path):
    text = re.sub(r'/\*.*?\*/', '', (ROOT / path).read_text(encoding='utf-8'), flags=re.S)
    return '\n'.join(line if '://' in line else line.split('//', 1)[0] for line in text.splitlines())


def body(text, head):
    """From `head` to the end of that member (four spaces and a brace)."""
    return text.split(head, 1)[1].split('\n    }\n', 1)[0]


class AppLanguageTests(unittest.TestCase):
    def test_no_adapter_speaks_the_language_of_the_phone(self):
        for path in (INVITE, SEATS, SETTLE):
            text = code(path)
            self.assertNotIn('locale: .current', text, path)
            self.assertNotIn('Locale.current', text, path)
            # G1TJ / G8JJ default to the phone's language, so each call names its own.
            for call in re.findall(r'G(?:1T|8J)J\.string\([^\n]*(?:\n[^\n]*locale)?', text):
                self.assertIn('locale', call, path)
        self.assertIn('CheinNativeUI.currentLang == .en ? "en" : "zh-Hans"', code(SETTLE))

    def test_every_sentence_of_the_model_is_known(self):
        model = code(MODEL)
        invite = code(INVITE)
        states = body(model, 'static func landingStateText(kind: JourneyLandingLink.Kind, state: String?) -> String {')
        # Expired and claimed links have states of their own in the approved page.
        own = {'mp.landing.state.giftLinkExpired', 'mp.landing.state.inviteExpired', 'mp.landing.state.giftClaimed'}
        for key in set(re.findall(r'"(mp\.landing\.state\.\w+)"', states)) - own:
            self.assertIn('"' + key + '"', invite)
        reasons = body(model, 'private static func unavailableText(_ reason: String?) -> String {')
        for key in re.findall(r'"(mp\.journey\.unavailable\.\w+)"', reasons):
            self.assertIn('"' + key + '"', invite)
        for key in ('mp.seats.invite.failed', 'mp.seats.cancel.failed'):
            self.assertIn('"' + key + '"', model)
            self.assertIn('"' + key + '"', code(SEATS))

    def test_a_refused_claim_has_an_english_line(self):
        page = code(LANE + 'JourneyLandingLive.swift')
        self.assertIn('L05ServerLine.copy(message, or: CheinCopy(zh: "领取失败", en: "Couldn\'t claim it"))', page)
        self.assertNotIn('CheinCopy(zh: error, en: error)', page)


if __name__ == '__main__':
    unittest.main()
