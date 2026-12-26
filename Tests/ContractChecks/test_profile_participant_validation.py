"""Focused source contracts only. These do not execute Swift or the iOS interface."""
import json
import re
from pathlib import Path
import unittest
ROOT = Path(__file__).resolve().parents[2]

def read(path): return (ROOT / path).read_text()

class ProfileParticipantValidationTests(unittest.TestCase):
    def setUp(self):
        self.core = read('Core/ProfileParticipantValidationReview.swift')
        self.app = read('App/ParticipantFormView.swift')
    def test_single_validation_authority(self):
        self.assertIn('draft.validation.map', self.core)
        self.assertIn('guard let validation = draft.validation', self.core)
        self.assertNotIn('regularExpression', self.core)
        self.assertNotIn('utf8', self.core)
    def test_review_stores_only_boolean(self):
        self.assertIn('public private(set) var hasRequestedReview = false', self.core)
        self.assertEqual(self.core.count('var '), 2)  # Boolean + computed messageKey
        for token in ['UserDefaults', 'FileManager', 'URLSession', 'sendRequest', 'print(']: self.assertNotIn(token, self.core)
    def test_request_reveals_first_issue(self):
        self.assertIn('hasRequestedReview = true', self.core)
        self.assertIn('return draft.validation.map { ProfileParticipantValidationField($0) }', self.core)
    def test_empty_form_is_quiet_until_check(self):
        self.assertIn('guard hasRequestedReview ||', self.core)
    def test_legacy_live_phone_hint(self):
        self.assertIn('validation == .invalidPhone && !draft.mobilePhone.isEmpty', self.core)
    def test_valid_changes_clear_feedback(self):
        self.assertIn('guard let validation = draft.validation else { return nil }', self.core)
    def test_error_to_field_is_explicit(self):
        self.assertIn('case .nameRequired: self = .name', self.core)
        self.assertIn('case .invalidPhone: self = .phone', self.core)
    def test_review_has_current_reader_and_mutation_guards(self):
        self.assertIn('canMutate && !busy && reader.isConfigured && coordinator.isConfigured', self.app)
        self.assertIn('loadedIdentity != nil && reader.identity == loadedIdentity', self.app)
        self.assertIn('guard canReviewForSave else { return nil }', self.app)
    def test_feedback_hidden_outside_editable_state(self):
        block = self.app.split('var validationIssue:')[1].split('/// Invalid')[0]
        self.assertIn('guard canReviewForSave else { return nil }', block)
    def test_valid_review_prepares_existing_confirmation_only(self):
        block = self.app.split('func reviewForSave()')[1].split('func sync()')[0]
        self.assertIn('let field = validationReview.request(in: draft)', block)
        self.assertIn('if field == nil { prepareSave() }', block)
        for forbidden in ['confirmMutation', 'coordinator.confirm', 'perform(', 'Task {']: self.assertNotIn(forbidden, block)
    def test_local_review_resets_on_load_and_disappear(self):
        self.assertEqual(self.app.count('validationReview = ProfileParticipantValidationReview()'), 3)
    def test_same_button_labels_check_and_save(self):
        self.assertIn('model.draft.validation == nil ? "participant.form.save" : "profile.participantValidation.check"', self.app)
        self.assertIn('.disabled(!model.canReviewForSave)', self.app)
        self.assertIn('.accessibilityIdentifier("participant.form.save")', self.app)
    def test_keyboard_and_button_focus_first_error(self):
        self.assertIn('@FocusState private var focusedField: ProfileParticipantValidationField?', self.app)
        # keyboard submit, toolbar 保存 and the MP 重试保存 (addressinfo.wxml:45) all focus the first error
        self.assertEqual(self.app.count('focusedField = model.reviewForSave()'), 3)
    def test_feedback_accessible_and_localized(self):
        # addressinfo.js validateForm paints 请输入姓名 / 请输入手机号 / 请输入正确的手机号 on this form only.
        self.assertIn('Text(LocalizedStringKey(addressInfoFieldErrorKey(field)))', self.app)
        self.assertIn('"participant.form.field.name"', self.app)
        self.assertIn('"participant.form.field.phoneEmpty"', self.app)
        self.assertIn('"participant.form.field.phoneInvalid"', self.app)
        self.assertNotIn('field.messageKey', self.app)
        self.assertIn('"profile.participantValidation.issue." + field.rawValue', self.app)
    def test_existing_save_guard_is_retained(self):
        self.assertIn('canMutate && draft.validation == nil', self.app)
        self.assertIn('guard canSave, let identity = loadedIdentity else { return }', self.app)
        self.assertIn('confirmation = try coordinator.prepare(.save(draft), expectedIdentity: identity)', self.app)
    def test_does_not_add_visible_data_fields(self):
        # US launch r1: the phone entry is the shared +86/+1 PhoneCountryField.
        # rev-forms (4b33e93a9): the name is a CYRevolutField; the phone is either the editable PhoneCountryField or,
        # for a bound phone, the same field read-only. Still only two data fields: name and phone.
        self.assertEqual(self.app.count('TextField(') + self.app.count('PhoneCountryField(') + self.app.count('CYRevolutField('), 3)
        self.assertEqual(self.app.count('PhoneCountryField('), 1)
        self.assertEqual(self.app.count('TextField('), 0)
        self.assertIn('CYRevolutField(\n                        label: appLocalized("profile.participants.name", locale: locale),\n                        text: $model.draft.fullName,', self.app)
        self.assertIn('if let boundPhone, !ownPhone {', self.app)
        bound = self.app.split('if let boundPhone, !ownPhone {', 1)[1].split('} else {', 1)
        self.assertIn('text: .constant(boundPhone.text)\n                        )\n                        .disabled(true)', bound[0])
        self.assertEqual(bound[0].count('CYRevolutField('), 1)
        self.assertTrue(bound[1].lstrip().startswith('// US launch r1: +86 / +1 picker') and 'PhoneCountryField(' in bound[1][:300])
        self.assertEqual(set(re.findall(r'\$model\.draft\.([A-Za-z]+)', self.app)), {'fullName', 'mobilePhone'})
        self.assertNotIn('text: $model.draft.province', self.app)
        self.assertNotIn('UIPasteboard', self.app)
    def test_fragment_three_bilingual_keys(self):
        strings = json.loads(read('Resources/ProfileParticipantValidationLocalizations.fragment.json'))['strings']
        self.assertEqual(set(strings), {'profile.participantValidation.check', 'profile.participantValidation.name', 'profile.participantValidation.phone'})
        for row in strings.values():
            self.assertEqual(set(row['localizations']), {'en', 'zh-Hans'})
            for loc in row['localizations'].values(): self.assertTrue(loc['stringUnit']['value'])
    def test_fixture_reuses_existing_offline_module(self):
        doc = json.loads(read('docs/profile-participant-validation-registration.fragment.json'))
        self.assertEqual(doc['fixture_launch']['existing_module'], 'participants')
        self.assertEqual(doc['new_endpoints'], [])
        self.assertEqual(doc['central_files_modified'], [])
    def test_native_cases_cover_transition_and_no_write(self):
        core = read('Tests/CoreTests/ProfileParticipantValidationReviewTests.swift')
        app = read('Tests/AppUnitTests/ProfileParticipantValidationAppTests.swift')
        self.assertIn('testPhoneIsNextAfterFixingName', core)
        self.assertIn('testValidCorrectionClearsIssueWithoutAnotherAction', core)
        for name in ['testInvalidReviewHasNoConfirmationOrDispatch', 'testReadIdentityChangeBlocksLocalAction', 'testUnknownWriteKeepsExistingLock', 'testRepeatedValidTapCannotReplacePendingConfirmation']: self.assertIn(name, app)

if __name__ == '__main__': unittest.main()
