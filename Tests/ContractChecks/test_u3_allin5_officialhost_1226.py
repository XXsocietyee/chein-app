"""All-in 5 12-26, area officialhost: 官方活动邀约, 我发布的 and 主办控制台 said "unavailable" when live.

1. official-inbox reads `GET api/official/v2/party-inbox` and answers accept / decline / withdraw through the
   official action coordinator (one tap, one request; refused, not confirmed, nothing sent, signed out).
"""

import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L11 = ROOT / "CheinUI/Sources/L11Checkout"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


def section(source: str, start: str, end: str) -> str:
    a = source.index(start)
    return source[a:source.index(end, a)]


class InboxIsLive(unittest.TestCase):
    def setUp(self) -> None:
        self.catalog = read(L11 / "Catalog.swift")
        self.ops = read(L11 / "L11OfficialOps.swift")
        self.data = read(L11 / "OfficialOpsLive.swift")
        self.registry = read(ROOT / "App/CheinDataLiveRegistry.swift")
        self.routes = read(ROOT / "App/AppCompositionRoot+ReviewedRoutes.swift")

    def test_catalog_opens_the_live_inbox_and_keeps_the_console_honest(self) -> None:
        main = section(self.catalog, "private var main: some View {", "static let fallbackPage")
        live = main.index("L11OfficialLive.serves(pageID), let ops = CheinData.resolve(L11OfficialOpsData.self)")
        unavailable = main.index("L11OfficialUnavailable(pageID: pageID)")
        self.assertLess(live, unavailable)
        self.assertIn(".environment(\\.l11OfficialOps, ops)", main)
        self.assertIn('"official-inbox"', section(self.data, "public enum L11OfficialLive", "}\n"))
        self.assertNotIn('"official-organizer"', section(self.data, "public enum L11OfficialLive", "}\n"))

    def test_the_app_registers_the_provider(self) -> None:
        register = section(self.registry, "static func register(_ session: AppSession) {", "#if DEBUG")
        self.assertIn("L11OfficialOpsLiveRegistration.register(session)", register)
        self.assertIn("CheinData.register(L11OfficialOpsData.self, L11OfficialOpsLive(session: session))", self.registry)

    def test_release_admits_exactly_the_inbox_read(self) -> None:
        read_rule = section(self.routes, "private static func acceptsRead(url: URL, parts: URLComponents, baseURL: URL) -> Bool {",
                            "private static func acceptsHostCancel")
        self.assertIn('if exact("api/official/v2/party-inbox") { return parts.query == nil }', read_rule)
        # A GET only: the rule sits in the read half of `ReviewedOrientOfficialRoute.kind`, behind a signed-in token.
        self.assertNotIn("party-inbox", section(self.routes, "private static func acceptsWrite", "\n    }\n}"))

    def test_live_rows_never_mix_with_samples(self) -> None:
        inbox = section(self.ops, "struct OfficialInboxView: View {", "// MARK: - official-mine")
        duties = section(inbox, "private var duties: [L11Duty] {", "\n    }\n")
        self.assertIn("if live != nil { return liveRows.map { L11Duty(live: $0) } }", duties)
        send = section(inbox, "private func send(_ action: L11OpsResponse, _ duty: L11Duty) {", "\n    }\n}")
        self.assertNotIn("Task.sleep", send)
        self.assertIn("busy == nil, !reading, replies[row.id] != .unconfirmed", send)
        self.assertIn("await live.respond(row, action)", send)

    def test_one_reply_goes_through_the_coordinator(self) -> None:
        respond = section(self.registry, "func respond(_ invite: L11OpsInvite, _ action: L11OpsResponse)", "\n    }\n")
        self.assertIn("coordinator.prepare(.sourceInboxResponse(to: row, action: response))", respond)
        self.assertIn("coordinator.confirm(review)", respond)
        self.assertEqual(respond.count("confirm("), 1)
        failure = section(self.registry, "nonisolated static func replyFailure", "\n    }\n")
        self.assertIn("case .rejected(_, let message): return .refused(message)", failure)
        self.assertIn("case .locked: return .unconfirmed", failure)
        self.assertIn("if state == .unknown { return .unconfirmed }", failure)

    def test_refusals_keep_the_rule_for_server_sentences(self) -> None:
        inbox = section(self.ops, "struct OfficialInboxView: View {", "// MARK: - official-mine")
        self.assertIn('L11ServerSentence.shown(sentence, lang, zh: "操作未完成"', inbox)
        self.assertIn('L11ServerSentence.shown(liveError, lang, zh: "网络异常，请重试"', inbox)
        self.assertIn('CheinCopy(zh: "结果待确认", en: "Not confirmed yet")', inbox)


class MineIsLive(unittest.TestCase):
    def setUp(self) -> None:
        self.catalog = read(L11 / "Catalog.swift")
        self.ops = read(L11 / "L11OfficialOps.swift")
        self.data = read(L11 / "OfficialOpsLive.swift")
        self.registry = read(ROOT / "App/CheinDataLiveRegistry.swift")
        self.routes = read(ROOT / "App/AppCompositionRoot+ReviewedRoutes.swift")
        self.mine = section(self.ops, "struct OfficialMineView: View {", "// MARK: - official-organizer")

    def test_mine_is_served_live(self) -> None:
        self.assertIn('["official-inbox", "official-mine"]', section(self.data, "public enum L11OfficialLive", "}\n"))
        self.assertIn("if let record, live != nil {", self.mine)
        self.assertIn("let read = await live.published()", self.mine)
        self.assertIn('case .noAccess:\n            livePhase = "no-permission"', self.mine)

    def test_an_event_opens_the_live_detail_not_the_sample(self) -> None:
        rows = section(self.mine, "@ViewBuilder private func liveEvents", "@ViewBuilder private func liveNotices")
        self.assertIn('store.go("official-detail", params: ["id": String(event.id)])', rows)
        page = section(self.catalog, "private var page: some View {", "default:")
        live = page.index('case "official-detail" where officialLive != nil:\n            L11ExternalPage(')
        self.assertLess(live, page.index('case "official-detail":\n            OfficialDetailView(store: store)'))

    def test_reach_is_read_once_per_tap_and_recover_is_not_drawn(self) -> None:
        card = section(self.mine, "private func liveNoticeCard", "private func reachLine")
        self.assertIn("readReach(notice.id)", card)
        self.assertIn(".disabled(busy)", card)
        self.assertNotIn("安全恢复原投递", card)
        read_reach = section(self.mine, "private func readReach(_ id: Int) {", "\n    }\n")
        self.assertIn("guard let live, !reachReading.contains(id) else { return }", read_reach)
        self.assertIn('L11ServerSentence.shown(sentence, lang, zh: "复盘没读到"', read_reach)

    def test_release_admits_exactly_the_stats_read(self) -> None:
        read_rule = section(self.routes, "private static func acceptsRead(url: URL, parts: URLComponents, baseURL: URL) -> Bool {",
                            "private static func acceptsHostCancel")
        self.assertIn('parts.path.hasSuffix("/stats"), parts.query == nil, sameOrigin(url, baseURL)', read_rule)
        self.assertIn('positive(String(parts.path.dropFirst(stats.count).dropLast("/stats".count)))', read_rule)
        self.assertNotIn("recover", read_rule)

    def test_adapter_uses_the_mini_program_fallbacks(self) -> None:
        mapping = section(self.registry, "nonisolated static func published(_ value: OfficialPublished)", "\n    }\n")
        self.assertIn('"未命名官方活动"', mapping)
        self.assertIn('"未命名官方通知"', mapping)
        self.assertIn('nonBlank(event.city) ?? "—"', mapping)


class LinksOpenTheNativePages(unittest.TestCase):
    def test_rows(self) -> None:
        entry = read(ROOT / "App/MPParityDeepLinkEntry.swift")
        rows = section(entry, "static let rows: [String: Row] = [", "\n    ]\n")
        self.assertIn('"pages/activity/official-inbox/index": Row(page: "official-inbox"),', rows)
        self.assertIn('"pages/activity/official-mine/index": Row(page: "official-mine"),', rows)
        # allin7 organizer (2): the console link now opens the native page, which reads the server.
        self.assertIn('"pages/activity/official-organizer/index": Row(page: "official-organizer", params: ["id": "id"], fallback: "official-mine"),', rows)


if __name__ == "__main__":
    unittest.main()
