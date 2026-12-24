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
        # ui-3 review 12-24: the starting point is taken right after load(); the bound-phone read only adds its number.
        task = src.split('.task(id: model.reader.identity) {', 1)[1].split('\n        }\n', 1)[0]
        self.assertLess(task.index('baseline = model.loaded ? model.draft : nil'), task.index('await loadBoundPhone()'))
        self.assertIn('baseline = Self.baselineAfterBoundPhone(baseline, boundPhone: filled); reportDirty()', task)
        rule = src.split('static func baselineAfterBoundPhone(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('guard var value = baseline, let boundPhone else { return baseline }', rule)
        self.assertIn('value.mobilePhone = boundPhone', rule)
        self.assertNotIn('fullName', rule)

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
        # ui-3 review 12-24: `item:` so the page keeps its own request while it slides away.
        self.assertIn('.navigationDestination(item: $countryRequest) { request in', body)
        self.assertIn('PhoneCountryPickPage(request: request)', body)
        self.assertNotIn('navigationDestination(isPresented: countryPushShown)', form)
        field = read(APP / 'PhoneCountryField.swift')
        self.assertIn('struct PhoneCountryPushRequest: Identifiable, Hashable {', field)
        self.assertIn('let id = UUID()', field)
        self.assertIn('lhs.id == rhs.id', field)
        self.assertIn('hasher.combine(id)', field)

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
    """#8: 本单不可退, 确认报名, 退出候补, 支付结果待确认 are the kit's hosted system alert, not floating cards.
    ui-3 review 12-24: the stepping-back button is the alert's Cancel (left), its action in onClose."""

    def setUp(self):
        src = read(APP / 'RegistrationSheetView.swift')
        self.src = src
        self.dialogs = src.split('    private var systemDialogs: some View {', 1)[1].split('    private var resultOrderOpener', 1)[0]

    def host(self, marker):
        return self.dialogs.split(marker, 1)[1].split('CheinAlertHost(', 1)[0]

    def test_no_floating_card_in_signup(self):
        self.assertNotIn('cyRevolutConfirmModal', self.src)
        self.assertNotIn('cyFloatingDialog', self.src)
        self.assertEqual(self.dialogs.count('CheinAlertHost('), 5)
        self.assertNotIn('showsCancel: false', self.dialogs)

    def test_stepping_back_is_the_cancel(self):
        nr = self.host('copy.tr(NonRefundable24hNotice.modalTitle)')
        self.assertIn('cancel: copy.tr(NonRefundable24hNotice.cancelButtonTitle),', nr)
        self.assertIn('onClose: {\n                        showingNonRefundable = false\n                        flow.cancelConfirmation()', nr)
        self.assertIn('nonRefundableConfirmed = true', nr)
        cf = self.host('confirmationTitle,')
        self.assertIn('cancel: appLocalized("action.cancel", locale: locale),', cf)
        self.assertIn('onClose: {\n                        showingConfirmation = false\n                        flow.cancelConfirmation()', cf)
        self.assertIn('confirmRegistration()', cf)
        wl = self.host('"退出候补队列?"')
        self.assertIn('CheinPopupAction(PlayAreaPopupCopy.text("退出候补", "Leave waitlist", locale: locale), role: .destructive) {', wl)
        self.assertIn('Task { await flow.cancelWaitlist() }', wl)
        self.assertIn('cancel: PlayAreaPopupCopy.text("取消", "Cancel", locale: locale),', wl)
        self.assertIn('flow.dismissWaitlistCancellation()', wl.split('onClose:', 1)[1])
        pp = self.dialogs.split('if showingPaymentPending && paymentsOpen {', 1)[1]
        self.assertIn('cancel: appLocalized("pp1.baoming.payPending.later", locale: locale),', pp)

    def test_pay_pending_opens_the_order_or_says_got_it(self):
        pp = self.dialogs.split('if showingPaymentPending && paymentsOpen {', 1)[1]
        self.assertIn('if let opener = resultOrderOpener {', pp)
        self.assertIn('opener()', pp)
        self.assertNotIn('payPending.checkOrders', pp)
        self.assertIn('actions: [],\n                        cancel: appLocalized("liquid.action.gotIt", locale: locale),', pp)
        opener = self.src.split('private var resultOrderOpener: (() -> Void)? {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('resultOrderDestination = .init(destination: destination, readIdentity: readIdentity)', opener)
        self.assertIn('flow.resultOrderDestination == destination', opener)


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


class PullToRefreshTests(unittest.TestCase):
    """#21: activity-detail, official-detail and sign-up refresh on a pull and keep what is shown on failure."""

    FAILED = 'CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again")'

    def test_detail_pull_keeps_content_on_failure(self):
        src = read(L11 / 'L11LiveDetail.swift')
        body = src.split('struct L11LiveDetailPage: View {', 1)[1].split('    var body: some View {', 1)[1].split('    /// The loaded event as the share sheet', 1)[0]
        self.assertIn('.refreshable { await pullRefresh() }', body)
        self.assertIn('L11ToastBanner(text: refreshNote)', body)
        rule = src.split('static func pulled<', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('if case .failed = result { return nil }', rule)
        pull = src.split('private func pullRefresh() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('data.officialEvent(id: id)', pull)
        self.assertIn('data.activity(id: id)', pull)
        self.assertNotIn('= .loading', pull)
        self.assertIn(self.FAILED, src)

    def test_signup_pull_reads_activity_participants_and_price(self):
        src = read(APP / 'RegistrationSheetView.swift')
        self.assertIn('.refreshable { await pullRefresh() }', src)
        # The refresh action sits on the page, before the sheets and pushes, so they do not inherit it.
        self.assertLess(src.index('.refreshable { await pullRefresh() }'), src.index('.cheinSheet(isPresented: $showingTicketSheet'))
        pull = src.split('    private func pullRefresh() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertTrue(pull.lstrip().startswith('guard pullAllowedNow else { return }'))
        self.assertIn('await pullWaiter.wait(token: token) { activityPull = token }', pull)
        self.assertIn('async let participants: Void = flow.loadParticipants()', pull)
        self.assertIn('async let quote: Void = flow.requestQuote()', pull)
        for forbidden in ('selectTicket', 'selectParticipant', 'setUsePoints', 'applyPromoCode', 'clearPromo',
                          'confirm(', 'cancelWaitlist', 'loadWaitlist', 'activityInfoAttempt'):
            self.assertNotIn(forbidden, pull, forbidden)
        # Only a server refusal sets the page state (ui-3 review 12-24); nothing else replaces the page.
        self.assertEqual(len(re.findall(r'activityInfoFailure\s*=[^=]', pull)), 1)
        self.assertIn('case .refused(let subtitle): activityInfoFailure = subtitle; return', pull)
        self.assertIn(self.FAILED, src)

    def test_signup_pull_gate(self):
        src = read(APP / 'RegistrationSheetView.swift')
        rule = src.split('static func pullAllowed(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('canEdit && !isQuoting && !isApplyingPromoCode && !isReadingStatus && !confirmationOpen', rule)
        self.assertIn('confirmationOpen: flow.confirmation != nil || showingConfirmation || showingNonRefundable)', src)
        flow = read(ROOT / 'Core/RegistrationUIFlow.swift')
        self.assertIn('public var canEdit: Bool { hasCurrentSession && !hasRetainedIntent && !isSubmitting && !isMutatingWaitlist && !isRecordingConsent && durableCreation == .none }', flow)

    def test_signup_pull_answers(self):
        # ui-3 review 12-24: a refusal shows the first read's page state, a fault toasts, a cancel says nothing.
        src = read(APP / 'RegistrationSheetView.swift')
        pull = src.split('    private func pullRefresh() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertEqual(pull.count('guard !Task.isCancelled else { return }'), 2)
        self.assertIn('case .refused(let subtitle): activityInfoFailure = subtitle; return', pull)
        self.assertIn('case .failed: toastMessage = Self.refreshFailed.text(copyLang); return', pull)
        self.assertIn('case .cancelled: return', pull)
        self.assertIn('Self.quoteSaysRefreshFailed(flow.coordinator.quoteState)', pull)
        answer = src.split('static func from(_ subtitle: RegistrationActivityInfoSubtitle?) -> RegistrationPullAnswer {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('case nil: return .usable', answer)
        self.assertIn('case .server(let message)?: return .refused(.server(message))', answer)
        self.assertIn('case .retryLater?, .didNotReturn?: return .failed', answer)
        quote = src.split('static func quoteSaysRefreshFailed(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('case .transport, .http, .api, .other: return true', quote)
        self.assertIn('case .business, .cancelled: return false', quote)
        view = src.split('private struct RegistrationActivityInfoRefresh: View {', 1)[1]
        self.assertIn('var answer = RegistrationPullAnswer.cancelled', view)

    def test_signup_pull_never_replaces_the_page(self):
        src = read(APP / 'RegistrationSheetView.swift')
        view = src.split('private struct RegistrationActivityInfoRefresh: View {', 1)[1].split('    static func failureSubtitle', 1)[0]
        pull = view.split('private func pullRead() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertNotIn('onChange(', pull)
        self.assertIn('defer { onPulled(token, answer) }', pull)
        self.assertIn('.task(id: pull) { await pullRead() }', view)

    def test_participant_row_stays_while_rereading(self):
        src = read(APP / 'RegistrationSheetView.swift')
        self.assertIn('flow.participantsState == .loading && !(flow.participantProjectionIsCurrent && !flow.participants.isEmpty)', src)


class NamePhoneRowsStackAtAXTests(unittest.TestCase):
    """#14: at accessibility sizes the 姓名 / 手机号 label stacks above its field; normal sizes keep the HStack."""

    def test_rows_use_the_ax_layout(self):
        src = read(APP / 'RegistrationSheetView.swift')
        layout = src.split('private var inlineFieldLayout: AnyLayout {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('dynamicTypeSize.isAccessibilitySize', layout)
        self.assertIn('AnyLayout(VStackLayout(alignment: .leading, spacing: 6))', layout)
        self.assertIn('AnyLayout(HStackLayout(spacing: 12))', layout)
        name = src.split('private var inlineNameRow: some View {', 1)[1].split('\n    }\n', 1)[0]
        phone = src.split('private var inlinePhoneRow: some View {', 1)[1].split('\n    }\n', 1)[0]
        for row in (name, phone):
            self.assertIn('inlineFieldLayout {', row)
            self.assertNotIn('HStack(spacing: 12)', row)
            self.assertNotIn('lineLimit', row)


class HeroKickerNotCutAtAXTests(unittest.TestCase):
    """#15: the live hero line 状态 · 分类 is not cut with … at accessibility sizes."""

    def test_kicker_stacks_at_ax_only_when_asked(self):
        chrome = read(L11 / 'Chrome.swift')
        kicker = chrome.split('struct L11Kicker: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('if stacksAtAccessibilitySize && typeSize.isAccessibilitySize {', kicker)
        self.assertIn('ViewThatFits(in: .horizontal) {', kicker)
        self.assertIn('CheinPaperDot(status, tint: tone, font: .chein(.footnote, weight: .medium))', kicker)
        ax = kicker.split('private func unlimitedWords(', 1)[1]
        self.assertNotIn('lineLimit', ax)
        self.assertIn('stacksAtAccessibilitySize: Bool = false', kicker)

    def test_live_detail_pages_ask_for_it(self):
        live = read(L11 / 'L11LiveDetail.swift')
        self.assertEqual(live.count('stacksAtAccessibilitySize: true)'), 2)


class CountryListKeepsTheFormTests(unittest.TestCase):
    """ui-3 review 12-24 on #5: opening the pushed +86 list and coming back keeps the typed form."""

    def setUp(self):
        self.src = read(APP / 'ParticipantFormView.swift')
        self.body = self.src.split('    var body: some View {', 1)[1]

    def test_root_disappearing_under_the_list_is_not_a_close(self):
        self.assertIn('static func cleansUpOnDisappear(listOpen: Bool) -> Bool { !listOpen }', self.src)
        self.assertIn('if Self.cleansUpOnDisappear(listOpen: countryRequest != nil) { model.disappear() }', self.body)
        self.assertNotIn('.onDisappear { model.disappear() }', self.body)

    def test_list_leaving_is_decided_by_the_root_coming_back(self):
        # Pure rule, evaluated here: back with the flag still set or cleared keeps the form (the root appeared first);
        # a sheet closed over the open list cleans up; an already cleaned form is not cleaned twice.
        rule = self.src.split('static func listLeavingClosesForm(rootShown: Bool, cleanedUp: Bool) -> Bool {', 1)[1].split('}', 1)[0].strip()
        self.assertEqual(rule, '!rootShown && !cleanedUp')
        closes = lambda rootShown, cleanedUp: (not rootShown) and (not cleanedUp)
        self.assertFalse(closes(rootShown=True, cleanedUp=False))   # back / edge swipe, flag still set
        self.assertFalse(closes(rootShown=True, cleanedUp=False))   # back / picked row, flag cleared
        self.assertTrue(closes(rootShown=False, cleanedUp=False))   # sheet closed over the open list
        self.assertFalse(closes(rootShown=False, cleanedUp=True))   # already cleaned up
        dest = self.body.split('.navigationDestination(item: $countryRequest) { request in', 1)[1].split('// Native audit 1224 #20', 1)[0]
        self.assertIn('guard Self.listLeavingClosesForm(rootShown: model.rootShown, cleanedUp: model.hasLeft) else { return }', dest)
        self.assertNotIn('self.countryRequest != nil', dest)

    def test_root_marks_itself_shown(self):
        self.assertIn('.onAppear { model.rootShown = true }', self.body)
        root = self.body.split('.onDisappear {\n            model.rootShown = false', 1)
        self.assertEqual(len(root), 2)
        self.assertIn('if Self.cleansUpOnDisappear(listOpen: countryRequest != nil) { model.disappear() }', root[1][:200])
        model = self.src.split('final class ParticipantFormModel', 1)[1].split('\n    init(', 1)[0]
        self.assertIn('    var rootShown = false', model)
        self.assertNotIn('@Published var rootShown', model)
        self.assertIn('private(set) var hasLeft = false', model)

    def test_coming_back_does_not_reload_unless_the_account_changed(self):
        rule = self.src.split('static func keepsLoadedForm(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('pushesCountryList && loaded && current', rule)
        task = self.body.split('.task(id: model.reader.identity) {', 1)[1].split('await model.load()', 1)[0]
        self.assertIn('if Self.keepsLoadedForm(pushesCountryList: pushesCountryList, loaded: model.loaded,', task)
        self.assertIn('current: model.hasCurrentProjection) { return }', task)
        model = self.src.split('final class ParticipantFormModel', 1)[1]
        self.assertIn('var hasCurrentProjection: Bool { loadedIdentity != nil && reader.identity == loadedIdentity && coordinator.identity == loadedIdentity }', model)


if __name__ == '__main__':
    unittest.main()
