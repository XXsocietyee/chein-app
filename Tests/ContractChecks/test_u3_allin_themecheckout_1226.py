"""ui-3 all-in (12-26), theme checkout: the promo code row says what the server answered, an accepted code
outlasts the way back to the tickets, a refusal reaches the player only as a short Chinese sentence, and the
rows stack at the largest text. The behaviour itself is covered by Core tests in TopicPurchaseCheckoutTests."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


class ThemeCheckoutAllIn1226Tests(unittest.TestCase):
    def setUp(self):
        self.view = (ROOT / 'App/TopicPurchaseCheckoutView.swift').read_text(encoding='utf-8')
        self.core = (ROOT / 'Core/TopicPurchaseCheckout.swift').read_text(encoding='utf-8')
        self.tests = (ROOT / 'Tests/CoreTests/TopicPurchaseCheckoutTests.swift').read_text(encoding='utf-8')

    def test_no_answer_on_a_promo_code_is_never_called_invalid(self):
        apply = between(self.view, 'private func applyPromo() async {', 'private func promoRefusal(')
        refused = between(apply, 'catch TopicPurchaseQuoteFailure.refused(let message)', '} catch {')
        self.assertIn('promoRefusal(message)', refused)
        no_answer = apply.split('} catch {', 1)[1]
        self.assertNotIn('promoInvalid', no_answer)
        self.assertIn('网络异常，请重试', no_answer)
        # The code stays, so the player can try again.
        self.assertNotIn('promoDraft = ""', no_answer)

    def test_a_refused_code_keeps_the_server_sentence_only_on_a_chinese_page(self):
        helper = between(self.view, 'private func promoRefusal(_ message: String?) -> String {', '\n    }\n')
        self.assertIn('TopicPurchaseCheckout.playerRefusal(message)', helper)
        self.assertIn('PlayCloseCopy.text(reason, own, locale)', helper)

    def test_an_accepted_code_is_quoted_again_after_the_way_back(self):
        order = between(self.view, 'private var orderScreen: some View {', 'private var orderHead')
        self.assertIn('await refreshQuote(promo: promoApplied ? promoDraft : nil)', order)
        self.assertNotIn('phoneLink?.offered == true ? promoDraft', order)
        refresh = between(self.view, 'private func refreshQuote(promo: String?) async {', 'private func applyPromo')
        self.assertIn('promoNote = promo == nil ? nil : promoRefusal(quote.promoErrorMessage)', refresh)

    def test_player_refusal_needs_chinese_and_at_most_80_characters(self):
        refusal = between(self.core, 'public static func playerRefusal(', '\n    }\n')
        self.assertIn('public static let playerRefusalLimit = 80', self.core)
        self.assertIn('text.count <= playerRefusalLimit', refusal)
        self.assertIn('\\\\p{Han}', refusal)
        self.assertIn('"exception"', refusal)
        self.assertIn('"error"', refusal)
        for name in ('testPlayerRefusalKeepsOnlyAShortChineseSentence', 'testQuoteRefusedByTheServerKeepsItsSentence',
                     'testQuoteRefusalWithAFieldNameHasNoSentence', 'testQuoteWithoutAnAnswerIsNotARefusal'):
            self.assertIn('func ' + name + '()', self.tests)

    def test_ticket_row_and_name_field_stack_at_the_largest_text(self):
        self.assertIn('@Environment(\\.dynamicTypeSize) private var typeSize', self.view)
        for start, end in (('private func ticketRow(', 'private var sheetTotal'), ('private var nameField: some View {', '@ViewBuilder private var phoneRow')):
            part = between(self.view, start, end)
            self.assertIn('typeSize.isAccessibilitySize', part)
            self.assertIn('AnyLayout(VStackLayout(alignment: .leading', part)
        row = between(self.view, 'private func ticketRow(', 'private var sheetTotal')
        # One element that announces its selection; the radio stays decoration.
        self.assertIn('CheinPaperRadio(isOn: on).accessibilityHidden(true)', row)
        self.assertIn('.accessibilityAddTraits(on ? .isSelected : [])', row)


if __name__ == '__main__':
    unittest.main()
