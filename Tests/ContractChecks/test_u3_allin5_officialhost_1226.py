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


if __name__ == "__main__":
    unittest.main()
