"""ui-3 all-in 7, area organizer: 主办控制台 reads and answers the server.

(1) the native console runs on the old console's model (publish-check first, a request id saved before each command,
the receipt as the only proof, query / submit again / cancel for an open request) and on the attendance calls;
(2) official-detail, 我发布的 and the link open it; (3) activity-list offers 邀约 and 我发布的 (can-publish);
(4) an attendance refusal keeps the server's sentence; (5) a party reply without an answer settles by the inbox.
"""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L11 = ROOT / "CheinUI/Sources/L11Checkout"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def section(text: str, start: str, end: str) -> str:
    head = text.index(start)
    return text[head:text.index(end, head + len(start))]


class ConsoleIsLive(unittest.TestCase):
    def setUp(self) -> None:
        self.catalog = read(L11 / "Catalog.swift")
        self.ops = read(L11 / "L11OfficialOps.swift")
        self.registry = read(ROOT / "App/CheinDataLiveRegistry.swift")
        self.live = section(self.ops, "struct OfficialOrganizerLiveView: View {", "\n}\n")

    def test_catalog_routes_the_console_to_the_live_data(self) -> None:
        main = section(self.catalog, "private var main: some View {", "static let fallbackPage")
        live = main.index('pageID == "official-organizer", let organizer = CheinData.resolve(L11OrganizerData.self)')
        self.assertLess(live, main.index("L11OfficialUnavailable(pageID: pageID)"))
        self.assertIn('.environment(\\.l11OrganizerEventID, params["id"])', main)
        page = section(self.catalog, "private var page: some View {", "default:")
        self.assertIn('OfficialOrganizerLiveView(store: store, data: organizerLive, rawID: params["id"] ?? organizerRootID)', page)

    def test_the_live_console_draws_no_sample(self) -> None:
        for sample in ("外滩夜行档案", "fe-night.jpg", "扫描候选码", "Task.sleep", 'shown = "'):
            self.assertNotIn(sample, self.live)

    def test_one_tap_one_request(self) -> None:
        self.assertIn("private var locked: Bool { busy != nil || recovering || pending != nil || reading }", self.live)
        run = section(self.live, "private func run(_ action: L11OrganizerAction) {", "\n    }\n")
        self.assertIn("guard let eventID, !locked else { return }", run)
        command = section(self.registry, "func command(eventID: Int, _ action: L11OrganizerAction,", "\n    }\n")
        self.assertIn("guard model.canStart(wanted), model.validate(wanted) else { return .notSent }", command)
        self.assertIn("await model.start(wanted)", command)

    def test_only_a_receipt_proves_a_command(self) -> None:
        result = section(self.registry, "static func result(_ model: OfficialOrganizerConsoleModel) -> L11OrganizerResult {", "\n    }\n")
        self.assertIn("if model.unconfirmedMessage != nil { return .unconfirmed }", result)
        self.assertIn("case .notConfirmed?: return .applied(nil, seen: false)", result)

    def test_attendance_resends_only_its_own_request(self) -> None:
        body = section(self.registry, "private func attendanceCommand(_ eventID: Int, key: String,", "\n    }\n")
        self.assertIn("guard !attendanceBusy.contains(slot) else { return .notSent }", body)
        self.assertIn("?? (requestID: OfficialOrganizerCommand.newRequestID(), fields: body)", body)
        self.assertIn("guard let receipt else { return .unconfirmed }", body)

    def test_refusals_show_only_a_usable_sentence(self) -> None:
        self.assertIn('L11ServerSentence.shown(sentence, lang, zh: "操作未完成"', self.live)
        self.assertIn('L11ServerSentence.shown(denied, lang, zh: "请联系管理员开通"', self.live)


class WaysIn(unittest.TestCase):
    def test_detail_offers_the_console_after_publish_check(self) -> None:
        detail = read(L11 / "L11LiveDetail.swift")
        probe = section(detail, "@MainActor private func probeOrganizer() async {", "\n    }\n")
        self.assertIn("let allowed = await organizer.canOrganize(eventID: number)", probe)
        self.assertIn("organize: organizeAction(value.id), refreshes: pulls)", detail)
        action = section(detail, "private func organizeAction(_ eventID: String) -> (() -> Void)? {", "\n    }\n")
        self.assertIn("guard organizes == eventID else { return nil }", action)
        self.assertIn('open(L11Dest("official-organizer", params: ["id": eventID]))', action)

    def test_mine_offers_the_console_under_a_contract_2_event(self) -> None:
        ops = read(L11 / "L11OfficialOps.swift")
        rows = section(ops, "@ViewBuilder private func liveEvents", "@ViewBuilder private func liveNotices")
        self.assertIn("if event.console, organizer != nil {", rows)
        self.assertIn('store.go("official-organizer", params: ["id": String(event.id)])', rows)
        self.assertIn("console: event.isV2", read(ROOT / "App/CheinDataLiveRegistry.swift"))

    def test_link_opens_the_native_console(self) -> None:
        entry = read(ROOT / "App/MPParityDeepLinkEntry.swift")
        self.assertIn('"pages/activity/official-organizer/index": Row(page: "official-organizer", params: ["id": "id"], fallback: "official-mine"),', entry)

    def test_activity_list_menu(self) -> None:
        page = read(ROOT / "CheinUI/Sources/L02Discover/TopicActivity.swift")
        menu = section(page, "private var moreMenu: some View {", "} label: {")
        self.assertIn("if L02Live.data == nil || liveCanPublish {", menu)
        self.assertIn('session.open("official-inbox")', menu)
        live = read(ROOT / "App/CheinDataL02DiscoverLive.swift")
        self.assertIn("return (try? await reader.canPublish()) == true", live)


class CoreAnswers(unittest.TestCase):
    def test_attendance_receipt_and_refusal(self) -> None:
        core = read(ROOT / "Core/OfficialAttendanceService.swift")
        self.assertIn('let receipt = (body["receipt"] as? [String: Any]) ?? body', core)
        self.assertIn('if errorCode == "INTERNAL_ERROR" || errorCode == "UPSTREAM_UNAVAILABLE" { return nil }', core)
        self.assertIn('if (root["retryable"] as? Bool) == true { return nil }', core)
        self.assertNotIn('(root["data"] as? [String: Any])?["receipt"] as? [String: Any],', core)

    def test_party_lock_settles_by_the_inbox(self) -> None:
        core = read(ROOT / "Core/OfficialActionCoordinator.swift")
        self.assertIn("public static let partySettleDelay: TimeInterval = 120", core)
        settle = section(core, "public func settleParties(_ rows: [OfficialPartyInvite], readStartedAt: Date) -> Set<Int> {", "\n    }\n\n")
        self.assertIn("let changed = row.status != stamp.status", settle)
        self.assertIn("guard changed || quiet else { continue }", settle)
        registry = read(ROOT / "App/CheinDataLiveRegistry.swift")
        self.assertIn("session.officialActionCoordinator?.settleParties(found, readStartedAt: started)", registry)

    def test_an_open_save_comes_back_into_the_form(self) -> None:
        page = read(L11 / "L11OfficialOps.swift")
        load = section(page, "@MainActor private func loadAttendance() async {", "case .signedOut:")
        self.assertIn("if !showOpenSave(eventID) {", load)
        show = section(page, "private func showOpenSave(_ eventID: Int) -> Bool {", "\n    }\n")
        self.assertIn("form = open.fields", show)
        self.assertIn("configOpen = true", show)
        registry = read(ROOT / "App/CheinDataLiveRegistry.swift")
        save = section(registry, "func saveAttendance(eventID: Int", "func openSave(eventID: Int)")
        self.assertIn("guard Self.maySend(typed, open: openSaves[slot]) else { return .unconfirmed }", save)
        self.assertLess(save.index("maySend"), save.index("attendanceCommand("))


if __name__ == "__main__":
    unittest.main()
