"""ui-3 all-in 5, area officialplayer (12-26).

1. GATE A1: `GET api/official/my-events` and `GET api/official/can-publish` had no `guardedSend` branch, so 我的 on
   activity-list always failed in Release. `ReviewedOfficialPlayerReadRoute` admits exactly these two signed-in reads.
2. official-detail: a task tap opens the roam with the event and task, or its bound theme (MP onMissionTap); the dock
   offers the signed-up player's next step (MP _cta).
3. Attendance: meeting point with the shared map sheet, call the host after asking, show / retry / change my code.
4. 去探索 · 完成任务 of an old event sends `POST api/official/events/{id}/complete` once and shows the server's answer.
6. QA-508: after the cancel of a free event the host reads how many sign-ups were cancelled, not a refund line.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def block(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class OfficialPlayerReadAdmission(unittest.TestCase):
    def test_route_matches_only_the_two_bodiless_signed_in_reads(self):
        route = block(read("App/ReviewedProductionRoutes.swift"), "enum ReviewedOfficialPlayerReadRoute", "\n}\n")
        self.assertIn('static let paths: [String] = ["api/official/my-events", "api/official/can-publish"]', route)
        self.assertIn('request.httpMethod == "GET", request.httpBody == nil, request.httpBodyStream == nil', route)
        self.assertIn('request.value(forHTTPHeaderField: "Content-Type") == nil', route)
        self.assertIn('parts.query == nil', route)
        self.assertIn('request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true', route)
        self.assertNotIn("hasPrefix", route)

    def test_composition_admits_it_signed_in_in_china(self):
        root = read("App/AppCompositionRoot.swift")
        branch = block(root, "} else if ReviewedOfficialPlayerReadRoute.accepts(request, baseURL: api.baseURL, token: captured.token) {",
                       "} else if ReviewedSeatClaimPhoneRoute.accepts")
        for gate in ("deployment.regional.market == .china", "deployment.reads.contains(.officialPublicEventCatalogAndDetail)",
                     "captured.isSignedInContentViewer"):
            self.assertIn(gate, branch)
        self.assertEqual(root.count("ReviewedOfficialPlayerReadRoute"), 1)

    def test_reader_still_drafts_the_mini_program_shapes(self):
        contract = read("Core/PlayerContentMPContract.swift")
        self.assertIn('officialMyEventsPath = "api/official/my-events"', contract)
        self.assertIn('officialCanPublishPath = "api/official/can-publish"', contract)
        reader = block(read("App/GlobalSearchLinksAndTemplates.swift"), "final class PlayerContentOfficialReader", "\n}\n")
        self.assertIn("stripContentType: true", reader)


class OfficialDetailTasks(unittest.TestCase):
    def test_tasks_carry_their_tap_and_the_page_answers_it(self):
        data = read("CheinUI/Sources/L11Checkout/L11CheckoutData.swift")
        kind = block(data, "public enum Kind: Sendable, Equatable {", "\n    }\n")
        for case in ("case plain", "case arrival(code: String)", "case theme(topicID: String)", "case automatic", "case unsupported"):
            self.assertIn(case, kind)
        page = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift")
        tap = block(page, "private func openTask(_ mission: L11LiveMission, in event: L11LiveOfficialEvent) {", "\n    }\n")
        self.assertIn("case .arrival(let code): openRoam(event, missionCode: code)", tap)
        self.assertIn('case .theme(let topicID): go(L11Dest("topic-detail", params: ["id": topicID]))', tap)
        self.assertIn("guard event.signedUp else", tap)
        roam = block(page, "private func openRoam(", "\n    }\n")
        self.assertIn("data.handOfficialEventToRoam(eventID: event.id, missionCode: missionCode)", roam)
        self.assertIn("action: taskAction(mission)", page)

    def test_adapter_maps_tasks_from_the_server_fields(self):
        live = read("App/CheinDataL11CheckoutLive.swift")
        kind = block(live, "static func missionKind(_ mission: OfficialMission, v2: Bool)", "\n    }\n")
        self.assertIn("guard v2, mission.complete != true else { return .plain }", kind)
        self.assertIn("mission.canVerifyArrival == true", kind)
        self.assertIn('mission.binding?.bindingType == "THEME"', kind)
        self.assertIn("RoamOfficialEventHandoff.shared.hand(eventID: number, missionCode: missionCode)", live)


class OfficialAttendance(unittest.TestCase):
    def test_section_reads_signed_in_and_never_claims_a_code_it_did_not_read(self):
        page = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift")
        section = block(page, "struct L11LiveAttendanceSection: View {", "\n}\n")
        self.assertIn("Color.clear.frame(height: 0)", section)
        self.assertIn('.task(id: "\\(eventID)|\\(signedUp)") { await reload() }', section)
        self.assertIn("L11LiveAddressSheet(", section)
        self.assertIn("guard !busy else { return }", section)
        claim = block(section, "private func claim() {", "\n    }\n")
        self.assertIn("await reload()", claim)
        self.assertIn("L11ServerSentence.shown(sentence, lang", claim)
        self.assertIn("value.hasAttendance && data.isSignedIn", page)

    def test_adapter_uses_the_attendance_service_on_the_composition(self):
        live = read("App/CheinDataL11CheckoutLive.swift")
        self.assertIn("OfficialAttendanceService(configuration: api, transport: session.compositionTransport)", live)
        self.assertIn("service.fetchAttendance(eventID: number, organizer: false, token: token)", live)
        self.assertIn("service.fetchContact(activityID: number, token: token)", live)
        result = block(live, "static func attendanceResult(", "\n    }\n")
        self.assertIn("guard let receipt else { return .unconfirmed }", result)


class OldEventComplete(unittest.TestCase):
    def test_one_request_and_four_results(self):
        page = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift")
        complete = block(page, "private func complete(_ event: L11LiveOfficialEvent) {", "\n    }\n")
        self.assertIn("guard !completing else { return }", complete)
        for case in ("case .done:", "case .refused(let sentence):", "case .unconfirmed:", "case .signedOut:"):
            self.assertIn(case, complete)
        live = read("App/CheinDataL11CheckoutLive.swift")
        result = block(live, "static func completeResult(", "\n    }\n")
        self.assertIn("if status == 401 { return .signedOut }", result)
        self.assertIn("guard (200..<500).contains(status)", result)

    def test_route_admits_exactly_the_bodiless_complete(self):
        route = block(read("App/ReviewedProductionRoutes.swift"), "enum ReviewedOfficialLegacyCompleteRoute", "\n}\n")
        self.assertIn('request.httpMethod == "POST", request.httpBody == nil', route)
        self.assertIn("parts.query == nil", route)
        self.assertIn('"api/official/events/\\(eventID)/complete"', route)
        root = read("App/AppCompositionRoot.swift")
        branch = block(root, "} else if ReviewedOfficialLegacyCompleteRoute.accepts(", "} else if ReviewedSeatClaimPhoneRoute.accepts")
        for gate in ("deployment.productionGatesEnabled", "deployment.playerWritesEnabled", "captured.isSignedInContentViewer"):
            self.assertIn(gate, branch)


class HostCancelFreeEvent(unittest.TestCase):
    def test_free_event_names_the_cancelled_sign_ups(self):
        cancel = read("CheinUI/Sources/L11Checkout/L11LiveHostCancel.swift")
        done = block(cancel, "static func done(", "\n    }\n")
        self.assertIn('活动已取消，\\(count) 人的报名已取消', done)
        self.assertIn("notice = L11LiveHostCancelWords.done(server, free: free, count: count, lang)", cancel)
        detail = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift")
        self.assertIn('value.isFree { return t("取消活动", "Cancel event") }', detail)


if __name__ == "__main__":
    unittest.main()
