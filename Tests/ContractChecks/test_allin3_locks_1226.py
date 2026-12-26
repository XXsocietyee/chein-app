"""allin3-02 (12-26): locks and keys of stamps, nearby teams, capsules, goals and exports, read from the source."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def source(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def between(text: str, start: str, end: str) -> str:
    return text.split(start, 1)[1].split(end, 1)[0]


class StampKey(unittest.TestCase):
    CORE = "Core/RoamStampCaptureCoordinator.swift"

    def test_a_refused_resend_clears_the_key_only_on_proof(self) -> None:
        text = source(self.CORE)
        create = between(text, "public func create() async {", "public func cancel()")
        self.assertIn("!sentBefore || Self.provesNotCreated.contains(code)", create)
        self.assertNotIn("if case .rejected = error {", create)
        self.assertLess(create.index("let sentBefore = maybeSent"), create.index("maybeSent = true"))
        self.assertLess(create.index("maybeSent = true"), create.index("executor.execute("))
        self.assertIn("provesNotCreated: Set<Int> = [400]", text)

    def test_a_create_read_from_storage_counts_as_sent(self) -> None:
        start = between(source(self.CORE), "do { pending = try storage.load(scope: scope)", "catch")
        self.assertIn("maybeSent = true", start)


class StampRefusal(unittest.TestCase):
    def test_the_sentence_is_passed_on(self) -> None:
        service = source("Core/RoamMediaMutationService.swift")
        self.assertNotIn("rejected(envelope.code, nil)", service)
        self.assertIn("rejected(envelope.code, sentence)", service)
        for name in ("CheinDataL04PassportLive", "CheinDataL05JourneyLive"):
            with self.subTest(name):
                text = source(f"App/{name}.swift")
                self.assertIn("refusal.keep(session.makeRoamStampCaptureCoordinator())", text)
                self.assertIn("message ?? refusal.sentence", text)

    def test_the_english_page_has_its_own_line(self) -> None:
        line = between(source("CheinUI/Sources/L05Journey/AlbumStamps.swift"), "static func refusalLine(", "\n    }\n")
        self.assertIn('en: "Not accepted. Your photo is kept.")', line)
        self.assertNotIn("en: sentence", line)
        self.assertIn("cheinLiveIsChinese ? (message ?? refusal.sentence) : nil", source("App/CheinDataL04PassportLive.swift"))


class TeamWrites(unittest.TestCase):
    ADAPTER = "Core/NearbyTeamHTTPWriteAdapter.swift"

    def test_a_finished_write_ends_only_after_the_fresh_read(self) -> None:
        submit = between(source(self.ADAPTER), "public func submit(_ review: NearbyTeamReview) async", "private func check(")
        order = ("earlier = try finished(", "await freshEvidence(review)", "evidence.validates(review", "try journal.remove(earlier)",
                 "record.phase = .dispatched", "transport.send(request)")
        places = [submit.index(part) for part in order]
        self.assertEqual(places, sorted(places))

    def test_the_same_review_is_never_sent_twice(self) -> None:
        finished = between(source(self.ADAPTER), "private func finished(", "private func endOpposite(")
        self.assertIn("record.operationID != review.id else { return nil }", finished)
        self.assertIn("(0..<Self.requestWindow).contains(seconds - at) ? nil : record", finished)

    def test_the_opposite_answer_opens_the_action_again(self) -> None:
        receipt = between(source("Core/NearbyTeamCoordinator.swift"), "private func recordApplicationReceipt(", "private func failure(")
        self.assertIn("settledActions.remove(.init(.apply(id)))", receipt)
        self.assertIn("settledActions.remove(.init(.withdraw(id)))", receipt)


class TimeCapsule(unittest.TestCase):
    def test_no_request_leaves_the_page_loading(self) -> None:
        capsule = between(source("Core/RoamPassportPrivateCoordinators.swift"), "class RoamCapsuleCoordinator", "class RoamGoalsCoordinator")
        self.assertNotIn("guard ticket == generation, live()", capsule)
        self.assertNotIn("!(error is CancellationError)", capsule)
        self.assertEqual(capsule.count("!roamReadWasCancelled(error)"), 3)
        self.assertGreaterEqual(capsule.count("rest(); return"), 10)


class RoamToolsAccount(unittest.TestCase):
    def setUp(self) -> None:
        self.pages = source("CheinUI/Sources/L04Passport/ToolsPages.swift")

    def test_the_counter_follows_the_account(self) -> None:
        live = source("App/CheinDataL04PassportLive.swift")
        self.assertIn("@MainActor @Observable final class L04PassportLive", live)
        self.assertIn("as? L04PassportLive)?.l04AccountEpoch += 1", live)
        self.assertIn("L04PassportLive.accountChanged()", source("App/CheinDataL05JourneyLive.swift"))
        stored = between(live, "final class L04PassportLive", "init(session: AppSession)")
        for line in stored.splitlines():
            if re.match(r"    (private )?(weak )?var ", line):
                self.fail(f"observed without need: {line.strip()}")

    def test_the_four_tools_read_again(self) -> None:
        self.assertEqual(self.pages.count("private var accountEpoch: Int { liveData?.l04AccountEpoch ?? 0 }"), 4)
        self.assertEqual(self.pages.count(".onChange(of: accountEpoch)"), 3)
        self.assertIn('.task(id: "\\(month)-\\(kind)-\\(liveTick)-\\(accountEpoch)")', self.pages)

    def test_an_answer_for_the_account_before_is_dropped(self) -> None:
        self.assertEqual(self.pages.count("if Task.isCancelled || epoch != accountEpoch { return }"), 3)
        self.assertEqual(self.pages.count("guard epoch == accountEpoch else { return }"), 6)


class ObjectCardPages(unittest.TestCase):
    def test_the_page_number_is_sent(self) -> None:
        text = source("Core/ObjectCardReading.swift")
        self.assertIn('"pageNum=\\(page)&pageSize=\\(Self.pageSize)&category=\\(encodedCategory)"', text)
        self.assertEqual(text.count("func list(category: ObjectCardCategory, page: Int) async throws -> ObjectCardCollection"), 4)

    def test_the_collection_page_reads_every_page(self) -> None:
        live = source("App/CheinDataL05JourneyLive.swift")
        self.assertIn("reader.everyCard(category: Self.coreCategory(category))", live)
        self.assertNotIn("reader.list(category:", live)

    def test_the_goals_are_read_to_their_end(self) -> None:
        # Fixed in the base (allin2-01): this holds it.
        self.assertIn("while coordinator.phase == .ready, coordinator.hasMore, pages < Self.goalPages", source("App/CheinDataL04PassportLive.swift"))


class ExportPreparation(unittest.TestCase):
    def test_the_server_export_is_prepared_only_without_a_passport_file(self) -> None:
        live = source("App/CheinDataL04PassportLive.swift")
        prepare = between(live, "func l04PrepareExport(", "private enum PassportWalks {")
        self.assertEqual(prepare.count("coordinator.prepare("), 1)
        self.assertLess(prepare.index("passportExport = file"), prepare.index("RoamExportCoordinator(tools: tools)"))
        self.assertLess(prepare.index("await passportWalks("), prepare.index("await coordinator.prepare("))

    def test_a_long_history_is_read_back_to_the_start_of_the_range(self) -> None:
        walks = between(source("App/CheinDataL04PassportLive.swift"), "private func passportWalks(", "private static func exportDay(")
        self.assertIn("runs.allSatisfy({ Self.exportDay($0) >= start })", walks)
        self.assertIn("return .cut(message: message)", walks)


class EnglishPages(unittest.TestCase):
    def test_no_server_sentence_is_shown_as_it_is(self) -> None:
        for name in ("L04Passport/ToolsPages", "L04Passport/CityStampPage", "L05Journey/AlbumObjects", "L05Journey/AlbumStamps"):
            with self.subTest(name):
                self.assertNotRegex(source(f"CheinUI/Sources/{name}.swift"), r"CheinCopy\(zh: (message|sentence), en: \1\)")


if __name__ == "__main__":
    unittest.main()
