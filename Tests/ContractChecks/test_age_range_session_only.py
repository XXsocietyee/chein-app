"""The system's age range: one place that asks, one entry at launch, and nothing that stores, logs or sends the answer."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
BRIDGE = "CheinUI/Sources/CheinRoute/CheinAgeRangeBridge.swift"
# Every file that may touch the answer. A new one has to be added here on purpose.
HOLDERS = {
    BRIDGE, "CheinUI/Sources/CheinRoute/CheinAgeGate.swift", "CheinUI/Sources/L15Account/AgeRangeBridge.swift",
    "App/CheinAgeGateLive.swift", "Core/AgePolicy.swift",
}
ANSWER = re.compile(r"CheinAgeRangeReply|SystemAgeReply|CheinAgeRangeBridge|CheinAgeSession\.shared\.reply")
KEEPS_OR_SENDS = re.compile(
    r"UserDefaults|AppStorage|SceneStorage|Keychain|SecItem|FileManager|\.write\(|Encoder|URLSession|URLRequest|transport|"
    r"Logger|os_log|NSLog|\bprint\(|\bdump\(|CheinUsage|recordUsage|questify\.ageGate", re.I)


def code(text):
    return re.sub(r"//[^\n]*", "", text)


def sources():
    for folder in ("App", "Core", "CheinUI/Sources", "LiveActivityWidget"):
        for path in (ROOT / folder).rglob("*.swift"):
            yield path.relative_to(ROOT).as_posix(), code(path.read_text(encoding="utf-8"))


class AgeRangeSessionOnly(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.files = dict(sources())

    def test_only_the_known_files_hold_the_answer(self):
        self.assertEqual({p for p, t in self.files.items() if ANSWER.search(t)}, HOLDERS)

    def test_the_system_is_called_in_one_place(self):
        self.assertEqual([p for p, t in self.files.items() if re.search(r"AgeRangeService|import DeclaredAgeRange", t)], [BRIDGE])

    def test_the_answer_is_never_stored_logged_or_sent(self):
        for path in sorted(HOLDERS):
            self.assertEqual(KEEPS_OR_SENDS.findall(self.files[path]), [], path)
        for path, name in (("Core/AgePolicy.swift", "SystemAgeReply"), (BRIDGE, "CheinAgeRangeReply")):
            self.assertRegex(self.files[path], r"enum " + name + r": (Hashable|Equatable), Sendable \{", "not Codable")

    def test_the_launch_asks_after_the_privacy_page_and_only_in_the_us(self):
        starts = [p for p, t in self.files.items() if "CheinAgeRangeLive.start()" in t]
        self.assertEqual(starts, ["App/NativeSessionServices.swift"])
        self.assertIn("onSettled: { CheinAgeRangeLive.start() }", self.files[starts[0]])
        live = self.files["App/CheinAgeGateLive.swift"]
        self.assertIn("guard privacySettled, !started, SystemAgeCheck.runs(in: RegionalLaunchConfiguration.storefrontMarket)", live)
        self.assertEqual(live.count("privacySettled = true"), 1)
        self.assertRegex(self.files["Core/AgePolicy.swift"], r"func runs\(in market: RegionalMarket\?\) -> Bool \{ market == \.unitedStates \}")

    def test_the_two_stored_answers_stay_with_the_apps_own_question(self):
        self.assertEqual([p for p, t in self.files.items() if "questify.ageGate." in t], ["CheinUI/Sources/L01Frame/L01Login.swift"])

    # The live flows that write a pending request down before they send: the guard has to come first.
    ENTRIES = {
        ("Core/RegistrationProduction.swift", "func create(", "journal.write("): "eventRegistration",
        ("Core/RegistrationProduction.swift", "func join(", "mutate("): "eventRegistration",
        ("Core/PlayerGapRoutes.swift", "func start(", "store.save("): "eventRegistration",
        ("Core/PlayerGapRoutes.swift", "func retry(", "resume("): "eventRegistration",
        ("Core/TopicSelfPlayStart.swift", "func start(", "send(newRecord("): "eventRegistration",
        ("Core/TopicSelfPlayFlow.swift", "func confirm(", "journal.write("): "paidOrders",
        ("Core/TopicSelfPlayFlow.swift", "func confirmExistingPayment(", "phase = .creating"): "paidOrders",
        ("Core/ApplePassDesk.swift", "func buy(", "store.purchase("): "paidOrders",
        ("Core/ClubActionCoordinator.swift", "func confirm(", "reserve("): "clubJoin",
        ("Core/TeamHTTPService.swift", "func submit(_ action: TeamAction, operationID: UUID, session: TeamSession) async -> TeamWriteOutcome {\n        switch", "journal.write("): "clubJoin",
        ("Core/NearbyTeamHTTPWriteAdapter.swift", "public func submit(", "journal.write("): "clubJoin",
        ("Core/MessageActionCoordinator.swift", "func sendNew(", "dispatch("): "directMessagesWithNonConnections",
        ("Core/PersonalLocationShareCoordinator.swift", "func confirmStart(", "startConfirmed("): "publicLocationVisibility",
        ("Core/PublishModesService.swift", "func submit(", "journal.write("): "studioPublishing",
        ("Core/PublishModesService.swift", "func publishActivity(", "store.openActivityPublish("): "studioPublishing",
        ("Core/TemplateAuthoringCoordinator.swift", "func confirm(", "store.save("): "studioPublishing",
        ("Core/ProjectEditCoordinator.swift", "func confirm(", "service.preflight("): "studioPublishing",
        ("Core/ApprovedTopicReleasePublicationClient.swift", "func claim(", "journal.begin("): "studioPublishing",
        ("Core/SquareWorkspaceCoordinator.swift", "public func confirm(", "try pending("): "studioPublishing",
        ("Core/SocialActionCoordinator.swift", "public func confirm(", "access.snapshot("): "studioPublishing",
        ("Core/ClubLoopClient.swift", "func createPickupTeam(", "write("): "clubJoin",
        ("Core/ClubLoopClient.swift", "func joinPickupTeam(", "pendingJoinIDs["): "clubJoin",
        ("Core/ClubOperationsService.swift", "public func perform(", "journal.write("): "clubJoin",
        ("Core/ClubGovernanceCoordinator.swift", "public func confirm(", "reserve("): "studioPublishing",
        ("Core/GroupPollCoordinator.swift", "private func dispatch(", "journal.write("): "directMessagesWithNonConnections",
        ("Core/MyProjectMutations.swift", "private func send(", "writer.perform("): "studioPublishing",
        ("App/CheinDataL17TopicsLive.swift", "func l17ProjectAction(", "mutator.perform("): "studioPublishing",
        ("Core/ClubCommunityService.swift", "public func confirm(", "refreshEvidence("): "studioPublishing",
    }

    def test_every_live_flow_is_guarded_before_it_writes_or_sends(self):
        for (path, start, before), feature in self.ENTRIES.items():
            text = self.files[path]
            self.assertIn(start, text, path)
            body = text[text.index(start):]
            self.assertIn(before, body, path)
            self.assertIn("AgeSessionGate.shared.enter(." + feature + ")", body[:body.index(before)], path + " " + start)

    def test_a_chat_list_is_guarded_before_its_journal(self):
        text = self.files["Core/NativeChannelChain.swift"]
        self.assertEqual(text.count("journal.acquire() else"), text.count("opens(command), journal.acquire() else"))
        self.assertIn("return AgeSessionGate.shared.enter(.directMessagesWithNonConnections)", text)

    def test_every_request_passes_the_gate_first(self):
        text = self.files["Core/ChinaReviewedRouteCapability.swift"]
        # Only the check for the AI features that are off in 1.0 may stand before it; both count for every host.
        self.assertRegex(text, r"func refuseUnwiredChinaProduction\(_ request: URLRequest\) throws \{\s*"
                               r"(?:try AIFeatureRoutes\.refuse\(request\)[^\n]*\n\s*)?try AgeSessionGate\.shared\.refuse\(request\)")

    def test_a_closed_tap_opens_the_page(self):
        """No page may ask `featureAllowed` and return silently: a tap uses `enter`."""
        silent = [p for p, t in self.files.items() if "CheinAgeGate.featureAllowed(" in t]
        self.assertEqual(silent, [])
        self.assertEqual(sum(t.count("CheinAgeGate.enter(") for t in self.files.values()), 7)
        live = self.files["App/CheinAgeGateLive.swift"]
        for line in ("CheinAgeSession.shared.showClosed = { AgeClosedWindow.show() }",
                     "AgeSessionGate.shared.set(closed: now == .closed)", "if now != .closed { AgeClosedWindow.hide() }"):
            self.assertIn(line, live)


if __name__ == "__main__":
    unittest.main()
