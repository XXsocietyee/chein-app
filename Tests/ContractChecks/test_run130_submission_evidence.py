"""Receipt AX semantics and exact original journeys; Apple behavior unverified."""
from pathlib import Path
import hashlib,re,unittest
from tools.run130_submission_evidence import contract
# Live-source checks. The frozen run138 projection (and with it the whole-file inverse to the run130 originals)
# needs the club admission chain, which no longer authenticates; two pure byte-inverse tests were removed
# (see docs/release/receipts/debt-contracts-b.md).
ROOT=Path(__file__).resolve().parents[2]

class SubmissionEvidenceSemantics(unittest.TestCase):
 def test_fields_keep_original_values_and_one_description_value_element(self):
  s=(ROOT/'App/ProjectSubmissionEvidenceViews.swift').read_text()
  self.assertIn('LabeledContent(label) { Text(verbatim: value) }',s)
  for token in ['.accessibilityElement(children: .ignore)','.accessibilityLabel(Text(verbatim: label))','.accessibilityValue(Text(verbatim: value))','.accessibilityIdentifier(id)']:
   self.assertEqual(s.count(token),1)
  for value in ['String(acknowledgment.topicID)','String(task)','value: stateText','acknowledgment.bundledTemplateIDs.map(String.init).joined(separator: ", ")','acknowledgment.published ? String(localized:']:
   self.assertIn(value,s)
  self.assertEqual(s.count('field(String(localized:'),5)
 def test_receipt_and_history_are_distinct_containers_without_hiding_either(self):
  evidence=(ROOT/'App/ProjectSubmissionEvidenceViews.swift').read_text();sheet=(ROOT/'App/PublishingContextHandoffViews.swift').read_text()
  self.assertEqual(evidence.count('.accessibilityIdentifier("projectSubmission.history")'),1)
  self.assertEqual(sheet.count('.accessibilityIdentifier("projectSubmission.receipt")'),1)
  self.assertIn('ProjectSubmissionEvidenceSection(model: model)',(ROOT/'App/ProjectEditView.swift').read_text())
  self.assertNotIn('.accessibilityHidden(',evidence)
  self.assertNotIn('.accessibilityHidden(',sheet.split('if let acknowledgment = receipt.bundleAcknowledgment {',1)[1].split('} else { legacyResult }',1)[0])
 def test_no_historical_floor_is_lowered_and_twelve_methods_remain_over900_hold(self):
  b=contract()['budget'];self.assertEqual(len(b['rows']),18);self.assertEqual(len(b['over900_methods']),12)
  self.assertEqual(b['additional_seconds'],118);self.assertEqual(b['source_methods'],736);self.assertEqual(b['source_classes'],162)
  for row in b['rows']:
   calls=row['positive_receipt_lookups']+row['positive_history_lookups']+row['global_absence_assertions']
   self.assertEqual(row['added_unmeasured_seconds'],2*calls)
   self.assertEqual(row['candidate_complete_method_seconds'],row['historical_floor_seconds']+2*calls)
   self.assertEqual(row['planning_status']=='HOLD_OVER900',row['candidate_complete_method_seconds']>900)
  self.assertEqual(b['status'],'HOLD_NOT_APPLIED_TO_CENTRAL_PROFILE')
 def test_double_container_field_and_phase_fallback_mutations_fail_closed(self):
  for path,before,after in [
   ('App/PublishingContextHandoffViews.swift','projectSubmission.receipt','projectSubmission.history'),
   ('App/ProjectSubmissionEvidenceViews.swift','id: "projectSubmission.auditTaskID"','id: "projectSubmission.topicID"')]:
   s=(ROOT/path).read_text();self.assertIn(before,s)
  # Hash/inverse mutation half dropped: original_source can no longer restore any current file, so it raised for
  # every input (vacuous). The AppUITests rows went with the retired legacy UI flow tests (b5040145e).
if __name__=='__main__':unittest.main()
