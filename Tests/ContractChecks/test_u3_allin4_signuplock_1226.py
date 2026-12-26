import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


class RefusalKeepsTheServerFacts(unittest.TestCase):
    """QA-533 (a): a create refusal keeps `errorCode` and `data.registrationId` (`ApiRegistrationController.checkoutError`)."""

    def test_refusal_decodes_error_code_and_existing_order(self):
        contracts = read("Core/RegistrationContracts.swift")
        decode = between(contracts, "public struct RegistrationResponse<Value: Decodable>", "public typealias RegistrationQuoteResponse")
        self.assertIn("case code, msg, data, errorCode", decode)
        self.assertIn("forKey: .registrationId", decode)
        self.assertIn("errorCode: try? c.decode(String.self, forKey: .errorCode)", decode)

    def test_only_server_proven_codes_free_without_a_read(self):
        contracts = read("Core/RegistrationContracts.swift")
        self.assertIn('noOrderErrorCodes: Set<String> = ["SELF_PLAY_CONTACTLESS_DISABLED", "SELF_PLAY_NOT_FREE"]', contracts)
        self.assertIn('existingOrderErrorCodes: Set<String> = ["PENDING_ORDER_EXISTS", "ORDER_SUPERSEDED"]', contracts)
        rule = between(contracts, "public var provesNoOrderWritten: Bool", "public var existingOrderID")
        self.assertIn("registrationID == nil", rule)

    def test_refused_consent_is_no_broken_answer(self):
        service = read("Core/RegistrationService.swift")
        consent = between(service, "public func agreeToActivitySignup", "public func readStatus")
        self.assertIn("throw RegistrationResponseFailure(code: numeric", consent)


class RefusalFreesOnlyOnProof(unittest.TestCase):
    """QA-533 (b): every other refusal reads the player's own orders; only that read decides."""

    def confirm(self):
        coordinator = read("Core/RegistrationCoordinator.swift")
        return between(coordinator, "public func confirm(_ participant: RegistrationParticipantDetails)", "public var canRecheckRefusedCreate")

    def test_one_create_per_confirm(self):
        self.assertEqual(self.confirm().count("service.create("), 1)

    def test_body_refusal_reads_before_freeing(self):
        body = self.confirm()
        refusal = body.index("guard case .business(let refusal) = issue")
        read_own = body.index("service.ownRegistrationID(")
        freed = body.rindex("records[id]?[activityID] = nil")
        self.assertLess(refusal, read_own)
        self.assertLess(read_own, freed)
        self.assertIn("if !refusal.provesNoOrderWritten", body)
        self.assertIn("refusal.existingOrderID", body)

    def test_failed_read_stays_unknown(self):
        body = self.confirm()
        failed = between(body, "found = try await service.ownRegistrationID(", "if let found")
        self.assertIn("records[id]?[activityID]?.state = unknown", failed)

    def test_no_answer_never_reaches_the_read(self):
        body = self.confirm()
        guard = between(body, "guard case .business(let refusal) = issue else {", "}")
        self.assertIn("records[id]?[activityID]?.state = unknown", guard)

    def test_receipt_read_is_the_order_list_form_matched_by_request_id(self):
        service = read("Core/RegistrationService.swift")
        own = between(service, "public func ownRegistrationID", "private struct OwnRegistrationTable")
        self.assertIn('"api/registration/list"', own)
        self.assertIn('fields: ["owner_type": "3"]', own)
        self.assertIn("table.total == rows.count", own)
        self.assertIn("$0.memberId == accountID", own)
        self.assertIn("$0.requestId?.trimmingCharacters", own)

    def test_recheck_only_for_a_refusal_never_for_no_answer(self):
        coordinator = read("Core/RegistrationCoordinator.swift")
        rule = between(coordinator, "public var canRecheckRefusedCreate: Bool", "private var recheckingRefusal")
        self.assertIn(".requestDidNotProduceUsableResponse(.business(_))", rule)
        recheck = between(coordinator, "public func recheckRefusedCreate()", "private func leadToOrder")
        self.assertNotIn("service.create(", recheck)


class UnknownLocksOnlyItsOwnEvent(unittest.TestCase):
    """QA-533 (c)."""

    def test_records_are_kept_per_event(self):
        coordinator = read("Core/RegistrationCoordinator.swift")
        self.assertIn("private var records: [Int: [Int: SubmittedRecord]]", coordinator)
        self.assertIsNone(re.search(r"records\[id\]\s*=", coordinator))

    def test_sheet_focuses_its_own_event(self):
        flow = read("Core/RegistrationUIFlow.swift")
        opening = between(flow, "public func open() {", "public func setName")
        self.assertIn("coordinator.focus(activityID: activity.summary.id)", opening)


class DurableJournalFollowsTheSameProof(unittest.TestCase):
    """QA-533, production grant: the journal survives a restart, so it is cleared only on proof."""

    def test_create_refusal_never_clears_without_the_own_order_read(self):
        production = read("Core/RegistrationProduction.swift")
        create = between(production, "public func create(_ intent: RegistrationCreateIntent", "static func isQuoteConflict")
        branch = between(create, "} catch let failure as RegistrationResponseFailure {", "throw failure")
        self.assertNotIn("journal.clear", branch)
        self.assertIn("pending.acknowledgedSteps = existing", branch)
        self.assertIn("failure.provesNoOrderWritten", branch)
        self.assertIn("await ownRegistrationID(", branch)
        own = between(production, "public func ownRegistrationID", "public func readRetainedStatus")
        self.assertLess(own.index("registration.ownRegistrationID("), own.index("try journal.clear(target.record)"))

    def test_receipt_path_is_optional_in_the_grant(self):
        production = read("Core/RegistrationProduction.swift")
        self.assertIn('receiptPaths: Set<String> = ["api/registration/list"]', production)
        self.assertNotIn("registrationPaths.union(Self.receiptPaths).isSubset", production)


class SheetShowsTheSentence(unittest.TestCase):
    """QA-533 (d), with the ui-3 sentence rule (`serverLine`)."""

    def test_refusal_line_uses_the_sentence_rule(self):
        sheet = read("App/RegistrationSheetView.swift")
        failure = between(sheet, "private var submitFailure: RegistrationSubmitFailure?", "private func submitFailureTitle")
        self.assertIn("if let refusal = flow.createRefusal", failure)
        self.assertIn("Self.serverLine(refusal.message, CoreLoopCopy(locale: locale))", failure)

    def test_recheck_replaces_a_second_submit(self):
        sheet = read("App/RegistrationSheetView.swift")
        unknown = between(sheet, 'Section("registration.form.outcomeUnknown") {', "case .responseReceived(_, let result):")
        self.assertIn("await flow.recheckRefusedCreate()", unknown)
        self.assertNotIn("flow.confirm()", unknown)


if __name__ == "__main__":
    unittest.main()
