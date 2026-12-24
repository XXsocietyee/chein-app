"""Native behaviour of sign-up and the event pages (ui-3, batch 28, native audit A 1224).

One class per audit number. Each check fails when that fault comes back.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / 'App'
L11 = ROOT / 'CheinUI/Sources/L11Checkout'


def read(path):
    return path.read_text(encoding='utf-8')


class AddParticipantSheetTests(unittest.TestCase):
    """#4: 新增参与人 opens tall and asks through the kit guard before typed text is lost."""

    def test_sheet_is_large_and_guarded(self):
        src = read(APP / 'RegistrationSheetView.swift')
        sheet = src.split('.cyLayeredSheet(isPresented: $showingAddParticipant', 1)[1].split('.onChange(of: flow.identity)', 1)[0]
        self.assertIn('detents: [.large]', sheet)
        self.assertIn('isDirty: $participantFormDirty', sheet)
        self.assertIn('.cheinDirtyGuard($participantFormDirty)', sheet)

    def test_form_reports_dirty_only_for_changed_unsaved_input(self):
        src = read(APP / 'ParticipantFormView.swift')
        rule = src.split('static func hasUnsavedInput(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('guard let baseline, !saved else { return false }', rule)
        self.assertIn('return draft != baseline', rule)
        self.assertIn('baseline = model.loaded ? model.draft : nil; reportDirty()', src)
        self.assertIn('.onChange(of: model.draft) { _, _ in reportDirty() }', src)

    def test_close_button_goes_through_the_guard(self):
        src = read(APP / 'ParticipantFormView.swift')
        self.assertIn('@Environment(\\.cheinRequestDismiss) private var requestDismiss', src)
        self.assertIn('if let requestDismiss { requestDismiss() } else { model.disappear(); dismiss() }', src)


class CountryListInsideFormTests(unittest.TestCase):
    """#5: the +86 list inside the sign-up's participant form is pushed, not a sheet on the form's sheet."""

    def test_signup_form_pushes_the_list(self):
        reg = read(APP / 'RegistrationSheetView.swift')
        self.assertIn('isDirty: $participantFormDirty, pushesCountryList: true)', reg)
        form = read(APP / 'ParticipantFormView.swift')
        self.assertIn('pushCountry: countryPusher', form)
        self.assertIn('guard pushesCountryList else { return nil }', form)
        body = form.split('    var body: some View {', 1)[1]
        self.assertIn('.navigationDestination(isPresented: countryPushShown) {', body)
        self.assertIn('PhoneCountryPickPage(request: countryRequest)', body)

    def test_field_keeps_its_own_sheet_elsewhere(self):
        src = read(APP / 'PhoneCountryField.swift')
        self.assertIn('pushCountry: ((PhoneCountryPushRequest) -> Void)? = nil', src)
        self.assertIn('if let pushCountry {', src)
        self.assertIn('showingCountryPicker = true', src)
        page = src.split('struct PhoneCountryPickPage: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertNotIn('.sheet(', page)
        self.assertNotIn('NavigationStack', page)
        self.assertIn('dismiss()', page)


class SignupConfirmsAreSystemAlertsTests(unittest.TestCase):
    """#8: 本单不可退, 确认报名, 退出候补, 支付结果待确认 are the kit's hosted system alert, not floating cards."""

    def setUp(self):
        src = read(APP / 'RegistrationSheetView.swift')
        self.src = src
        self.dialogs = src.split('    private var systemDialogs: some View {', 1)[1].split('    private var paymentPendingMessage', 1)[0]

    def test_no_floating_card_in_signup(self):
        self.assertNotIn('cyRevolutConfirmModal', self.src)
        self.assertNotIn('cyFloatingDialog', self.src)
        self.assertEqual(self.dialogs.count('CheinAlertHost('), 4)
        self.assertEqual(self.dialogs.count('showsCancel: false'), 4)

    def test_texts_and_order_kept(self):
        d = self.dialogs
        order = [
            ('NonRefundable24hNotice.confirmButtonTitle', 'NonRefundable24hNotice.cancelButtonTitle'),
            ('"registration.waitlist.confirmCreate"', '"action.cancel"'),
            ('"退出候补", "Leave waitlist"', '"取消", "Cancel"'),
            ('"pp1.baoming.payPending.viewOrders"', '"pp1.baoming.payPending.later"'),
        ]
        for first, second in order:
            self.assertLess(d.index(first), d.index(second), first)
        self.assertIn('Task { await flow.cancelWaitlist() }', d)
        self.assertIn('confirmRegistration()', d)
        self.assertIn('nonRefundableConfirmed = true', d)


class PhoneClearLabelTests(unittest.TestCase):
    """#19: the ⊗ in the phone field clears the number and reads 清除 / Clear."""

    def test_clear_button_label(self):
        src = read(APP / 'PhoneCountryField.swift')
        button = src.split('if isFocused && !text.isEmpty {', 1)[1].split('.padding(.horizontal, CYDS.Space.x4)', 1)[0]
        self.assertIn('text = ""', button)
        self.assertIn('.accessibilityLabel(Text("liquid.field.clear"))', button)
        self.assertNotIn('"action.close"', button)
        strings = read(ROOT / 'Resources/Localizable.xcstrings')
        entry = strings.split('"liquid.field.clear"', 1)[1][:600]
        self.assertIn('"清除"', entry)
        self.assertIn('"Clear"', entry)


class SignupHapticsThroughKitTests(unittest.TestCase):
    """#20: sign-up haptics go through cyHaptic (App) and cheinHaptic (CheinUI), so 触感反馈 off is obeyed."""

    FILES = [
        APP / 'RegistrationAppPayRows.swift',
        APP / 'RegistrationAlipayPayRows.swift',
        APP / 'RegistrationStripePaySection.swift',
        APP / 'ParticipantFormView.swift',
        APP / 'PhoneCountryField.swift',
        L11 / 'LiveParticipantPick.swift',
    ] + sorted(APP.glob('Registration*.swift'))

    def test_no_raw_haptics(self):
        raw = re.compile(r'\.sensoryFeedback\(|UI(Impact|Notification|Selection)FeedbackGenerator')
        for path in self.FILES:
            self.assertIsNone(raw.search(read(path)), path.name)

    def test_kit_haptics_in_place(self):
        self.assertIn('.cyHaptic(.success, trigger: stage, where: Self.becamePaid)', read(APP / 'RegistrationAppPayRows.swift'))
        self.assertIn('.cyHaptic(.warning, trigger: stage, where: Self.becameCancelled)', read(APP / 'RegistrationAlipayPayRows.swift'))
        self.assertIn('.cyHaptic(.success, trigger: stage, where: Self.becamePaid)', read(APP / 'RegistrationStripePaySection.swift'))
        self.assertIn('.cyHaptic(.success, trigger: savedTick)', read(APP / 'ParticipantFormView.swift'))
        pick = read(L11 / 'LiveParticipantPick.swift')
        self.assertIn('.onChange(of: picked) { _, now in if now != nil { pickTick += 1 } }', pick)
        self.assertIn('.cheinHaptic(.selection, trigger: pickTick)', pick)


if __name__ == '__main__':
    unittest.main()
