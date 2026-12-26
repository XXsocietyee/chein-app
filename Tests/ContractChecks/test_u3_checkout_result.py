"""ui-3 review of #1024 (batch 28): the result of the live sign-up follows `checkout-success`, and the remaining
look rules of the review. Source guards only (not compiled)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


SHEET = "App/RegistrationSheetView.swift"


class ResultPageTests(unittest.TestCase):
    def test_confirmed_result_has_no_title_no_event_row_no_back_and_done(self):
        sheet = read(SHEET)
        self.assertIn("private var resultConfirmed: Bool { resultDisplay?.confirmed == true }", sheet)
        title = sheet.split("private var pageTitle: String {")[1].split("@ViewBuilder private var alreadyRegisteredSection")[0]
        self.assertIn('if resultConfirmed { return "" }', title)
        self.assertIn('appLocalized("registration.result.submitted", locale: locale)', title)
        self.assertIn("if !resultConfirmed { activitySection }", sheet)
        self.assertIn(".navigationBarBackButtonHidden(resultConfirmed)", sheet)
        self.assertIn('Button(PlayCloseCopy.text("完成", "Done", locale)) { dismiss() }', sheet)

    def test_ticket_card_only_with_a_ticket_and_one_way_to_the_order(self):
        sheet = read(SHEET)
        result = sheet.split("case .responseReceived(_, let result):")[1].split("switch flow.readbackState")[0]
        self.assertLess(result.index("if display.confirmed {"), result.index("L11LiveTicketCard("))
        # allin11 signuplinks: the row only sets the page's state; the reader is used where the order is pushed.
        self.assertIn("if orderReader != nil, flow.resultOrderDestination == nil {", result)

    def test_payment_pending_row_only_while_the_payment_is_unknown(self):
        sheet = read(SHEET)
        self.assertIn("if paymentsOpen && paymentUnknown && !resultConfirmed {", sheet)
        self.assertIn(".onPreferenceChange(RegistrationPayUnknownKey.self) { paymentUnknown = $0 }", sheet)
        rows = read("App/RegistrationAppPayRows.swift")
        self.assertIn(".preference(key: RegistrationPayUnknownKey.self, value: stage == .unconfirmed)", rows)
        pay = read("App/RegistrationPaySection.swift")
        unknown = pay.split("case .outcomeUnknown:")[1].split("private func blockedCopy")[0]
        self.assertIn(".preference(key: RegistrationPayUnknownKey.self, value: true)", unknown)


class IOS17RowTests(unittest.TestCase):
    def test_self_padding_rows_are_not_inset_twice_in_the_form(self):
        sheet = read(SHEET)
        bare = sheet.split("@ViewBuilder func registrationBareRow() -> some View {")[1].split("@ViewBuilder func registrationKitRow()")[0]
        for token in ("listRowInsets(EdgeInsets())", ".listRowBackground(Color.clear)", ".listRowSeparator(.hidden)"):
            self.assertIn(token, bare.split("} else {")[1])
        kit = sheet.split("@ViewBuilder func registrationKitRow() -> some View {")[1].split("\n}\n")[0]
        self.assertIn("listRowInsets(EdgeInsets())", kit.split("} else {")[1])


class ColourRuleTests(unittest.TestCase):
    def test_pay_rows_use_paper_text_not_warning_or_success_colours(self):
        for path in ("App/RegistrationAlipayPayRows.swift", "App/RegistrationPaySection.swift",
                     "App/RegistrationPaymentReadinessSection.swift", "App/RegistrationStripePaySection.swift",
                     "App/RegistrationPayMoment.swift", "App/RegistrationAppPayRows.swift", SHEET):
            source = read(path)
            for token in ("CYColor.warningText", "CYColor.successText", "CYColor.brandStrong", "CYStatusChip("):
                self.assertNotIn(token, source, (path, token))


class SignedOutTests(unittest.TestCase):
    def test_signed_out_offers_the_normal_sign_in(self):
        sheet = read(SHEET)
        state = sheet.split("if !flow.hasCurrentSession {")[1].split("} else {")[0]
        self.assertIn('PlayCloseCopy.text("登录后继续报名", "Sign in to continue", locale)', state)
        self.assertIn("action: { PlayerJourneySignInBridge.shared.request() }", state)
        self.assertNotIn("registration.form.sessionChanged", state)
        self.assertIn(".task(id: flow.identity) {", sheet)


class WaitlistGroupTests(unittest.TestCase):
    def test_waitlist_is_one_state_row_then_actions_in_app_and_sample(self):
        sheet = read(SHEET)
        section = sheet.split("@ViewBuilder private var waitlistSection: some View {")[1].split("private func reloadCoupons")[0]
        self.assertIn('header: { Text(verbatim: PlayCloseCopy.text("候补", "Waitlist", locale)) }', section)
        self.assertIn("L11LiveStateRow(symbol: Self.waitlistSymbol(status.state),", section)
        self.assertLess(section.index("waitlistStateRow(status)"), section.index('RegistrationPaperAction("registration.waitlist.reviewOffer")'))
        sample = read("CheinUI/Sources/L11Checkout/LiveCheckoutSamples.swift").split("private var waitlist: some View {")[1].split("private var fees")[0]
        self.assertIn('Text(t("候补", "Waitlist"))', sample)
        self.assertIn("L11LiveStateRow(", sample)
        self.assertLess(sample.index("L11LiveStateRow("), sample.index('t("加入候补", "Join waitlist")'))


class FreeButtonTests(unittest.TestCase):
    def test_free_sign_up_says_the_approved_text(self):
        sheet = read(SHEET)
        self.assertIn('case .confirmSignup: return PlayCloseCopy.text("免费报名", "Sign up free", locale)', sheet)
        self.assertIn("case .pay:", sheet)
        sample = read("CheinUI/Sources/L11Checkout/LiveCheckoutSamples.swift")
        self.assertIn('if free { return t("免费报名", "Sign up free") }', sample)


class SaidOnceTests(unittest.TestCase):
    """Pictures of 28: one failed price had two retry buttons, 报名已截止 stood on the page twice."""

    def test_one_retry_and_one_closed_line(self):
        sheet = read(SHEET)
        self.assertIn("} else if !showsSignupClosedBlock, !(quoteRetryOffered && feeCardOffersRetry), let reason = footnoteReason(copy)", sheet)
        refused = sheet.split("private var quoteRefused: Bool {")[1].split("private func quoteRetryRow")[0]
        # `quotePhase` is .refused for a lost connection too, so it cannot decide whether the card offers 重试.
        self.assertIn("issue.serverMessage != nil", refused)
        self.assertNotIn("flow.quotePhase", refused)
        self.assertIn('if status.state == .none { return Text(verbatim: PlayCloseCopy.text("未加入候补", "Not on the waitlist", locale)) }', sheet)


class PictureStateTests(unittest.TestCase):
    def test_new_host_states_are_listed_and_drawn_through_the_shared_views(self):
        states = read("CheinUI/Sources/L11Checkout/host-states.txt").split()
        for state in ("checkout@live-refused", "checkout@live-closed", "checkout@live-quote-failed", "checkout-success@live-free",
                      "checkout-success@live-pending"):
            self.assertIn(state, states)
        sample = read("CheinUI/Sources/L11Checkout/LiveCheckoutSamples.swift")
        self.assertTrue(sample.startswith("#if DEBUG"))
        for word in ('"live-refused"', '"live-closed"', '"live-quote-failed"', '"live-pending"'):
            self.assertIn(word, sample.split("static let states")[1].split("\n\n")[0])
        success = sample.split("@ViewBuilder private var success: some View {")[1]
        self.assertEqual(success.count("L11LiveCheckoutPage("), 2)
        self.assertIn('.l11Nav(title: "", showsBack: false, showsTitle: false, back: {}) {', success)
        self.assertIn("CheinData.samplesAllowed", sample)


class RefusalTests(unittest.TestCase):
    """ui-3 review 12-24 point 1: a failed load gets the fixed line and 重试; a refusal says why in one line."""

    def test_dock_refusal_line_carries_the_server_sentence_and_its_action(self):
        sheet = read(SHEET)
        banner = sheet.split("@ViewBuilder private var submitFailureBanner: some View {")[1].split("/// MP `handlePayment`")[0]
        self.assertIn("detail: failure.subtitle.map { CoreLoopCopy(locale: locale).tr($0) }", banner)
        self.assertIn("return quoteRetryOffered ? appLocalized(\"registration.sheet.refetchPrice\", locale: locale) : nil", banner)
        self.assertIn("if failure.quoteRefusal { return quoteRetryAction() }", banner)

    def test_fee_card_adds_no_second_message_for_a_refusal(self):
        sheet = read(SHEET)
        unavailable = sheet.split("case .unavailable:\n                    // A failed load")[1].split("case .idle, .loading:")[0]
        self.assertIn("if !quoteRefused {", unavailable)

    def test_promo_and_payment_refusals_say_why(self):
        sheet = read(SHEET)
        self.assertIn("return TopicPurchaseCheckout.playerRefusal(message) ?? PlayCloseCopy.text(\"优惠码无效或已过期\"", sheet)
        pay = read("App/RegistrationPaySection.swift")
        self.assertIn("Text(verbatim: Self.sentence(message) ?? blockedCopy(reason))", pay)
        self.assertIn("Text(verbatim: Self.sentence(message) ?? s(\"registration.pay.r3.unavailable\"))", pay)
        alipay = read("App/RegistrationAlipayPayRows.swift")
        self.assertIn("if let text = RegistrationPaySection.sentence(message) {", alipay)


class ParticipantPickFollowsTests(unittest.TestCase):
    def test_pick_follows_the_flow_and_drops_removed_people(self):
        pick = read("CheinUI/Sources/L11Checkout/LiveParticipantPick.swift")
        self.assertIn(".onChange(of: selectedID) { _, next in picked = Self.kept(next, in: people) }", pick)
        self.assertIn(".onChange(of: people) { _, next in picked = Self.afterListChange(picked: picked, selected: selectedID, people: next) }", pick)
        self.assertIn("kept(picked, in: people) ?? kept(selected, in: people)", pick)
        self.assertIn("func participantPickMarksANewPersonArrivingAfterTheChoice()", read("CheinUI/Tests/L11CheckoutTests/LiveSignUpTitle.swift"))
        self.assertIn("_picked = State(initialValue: Self.kept(selectedID, in: people))", pick)
        self.assertIn("enabled: picked != nil", pick)
        tests = read("CheinUI/Tests/L11CheckoutTests/LiveSignUpTitle.swift")
        self.assertIn("func participantPickKeepsOnlyListedPeople()", tests)


class SmallReviewTests(unittest.TestCase):
    def test_choose_participant_in_english(self):
        sheet = read(SHEET)
        self.assertIn('PlayCloseCopy.text("选择参与人", "Choose participant", locale)', sheet)
        self.assertNotIn('PlayCloseCopy.text("选择参与人", "Add participant", locale)', sheet)

    def test_each_matching_order_opens_read_only(self):
        sheet = read(SHEET)
        check = sheet.split("private struct RegistrationUncertainOrdersCheck")[1].split("private struct RegistrationOrderAndLifecycleModifier")[0]
        matches = check.split("case .matchingOrders(let ids)?:")[1].split("case .notApplicable?")[0]
        self.assertIn("openOrder = id", matches)
        self.assertNotIn("NavigationLink", matches)
        self.assertNotIn("Text(verbatim: String(id))", matches)
        # The page pushes the order from its own state, so the result survives the push and 返回.
        self.assertIn(".onDisappear { if openOrder == nil { cache.clear() } }", check)
        self.assertIn(".onChange(of: currentScope) { _, _ in cache.clear() }", check)
        self.assertIn(".navigationDestination(item: $uncertainOrderID) { id in", sheet)
        self.assertIn("ProfileOrderDetailView(id: id, reader: orderReader)", sheet)
        self.assertIn(".onChange(of: flow.identity) { _, _ in uncertainOrderID = nil }", sheet)


if __name__ == "__main__":
    unittest.main()
