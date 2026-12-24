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


if __name__ == '__main__':
    unittest.main()
