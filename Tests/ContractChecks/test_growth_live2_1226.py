"""Growth, invitation, role card and report appeal: the functions that were missing with live data (ui-1, 12-26)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L16 = ROOT / "CheinUI/Sources/L16Growth"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def block(text: str, header: str) -> str:
    """From `header` to the brace that closes its body."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class InviteShare(unittest.TestCase):
    """The invite link of the adapter reaches the player: the system share sheet from the bar of 邀请记录."""

    def setUp(self) -> None:
        self.page = read(L16 / "InvitePage.swift")

    def test_the_bar_shares_the_players_own_link(self) -> None:
        link = block(self.page, "private var shareLink: String?")
        self.assertIn("let link = L16Live.data?.inviteLink, !link.isEmpty", link)
        self.assertIn("liveInvitees != nil, Self.sharesLink(phase)", link)
        bar = block(self.page, "private var page: some View")
        self.assertIn("CheinShareNow(", bar)
        self.assertIn("link: shareLink", bar)

    def test_without_a_link_there_is_no_button(self) -> None:
        bar = block(self.page, "private var page: some View")
        self.assertIn("if let shareLink {", bar)
        self.assertIn("} else {\n            L16Page(title: Self.title) { states }", bar)

    def test_the_link_is_the_signed_in_players(self) -> None:
        live = block(read(ROOT / "App/CheinDataL16GrowthLive.swift"), "var inviteLink: String?")
        self.assertIn("guard let id = session?.account?.id, id > 0 else { return nil }", live)


class RoleCard(unittest.TestCase):
    """我的角色卡 opens with a theme id and shows the card the server sends."""

    def setUp(self) -> None:
        self.page = read(L16 / "CharacterPage.swift")
        self.chrome = read(L16 / "L16Chrome.swift")
        self.live = read(ROOT / "App/CheinDataL16GrowthLive.swift")

    def test_a_theme_id_opens_the_page_itself(self) -> None:
        self.assertIn('case "character": characterTopic == nil ? "participation-list" : pageID', self.chrome)
        self.assertIn("CharacterPage(state: dest.state, topicID: dest.characterTopic)", self.chrome)

    def test_the_read_is_the_apps_topic_scoped_card(self) -> None:
        body = block(self.live, "func character(topicID: String)")
        self.assertIn("characterCardReadback(topicID: topic, activityID: nil, scope: .topic(topic))", body)
        self.assertIn("defer { model.dismiss() }", body)
        self.assertIn('return .failed(message: "not-open")', body)
        self.assertIn("return Self.interrupted()", body)

    def test_a_player_never_sees_the_sample_card(self) -> None:
        self.assertIn('_phase = State(initialValue: Self.readsLive ? "loading" : state)', self.page)
        self.assertIn("return Self.readsLive ? [] : l16CharAttrs", self.page)
        self.assertIn("if let live { liveMomentum(live) } else { sampleMomentum }", self.page)
        for use in ("外滩夜行计划", "午夜钟声", "老城区的眼睛"):
            self.assertEqual(self.page.count(use), 1)

    def test_every_failure_of_the_adapter_is_a_state_of_the_page(self) -> None:
        failure = block(self.live, "static func characterFailure(")
        blocked = block(self.page, "private var blockedStatus: L16CharStatus?")
        refusals = self.page[self.page.index("static let refusals"):].splitlines()[0]
        for state in ("signed-out", "session-changed", "no-permission", "unavailable", "missing-param", "upgrade"):
            self.assertIn(f'"{state}"', failure)
            self.assertIn(f'"{state}"', refusals)
            self.assertIn(f'case "{state}":', blocked)

    def test_reload_reads_again(self) -> None:
        blocked = block(self.page, "private var blockedStatus: L16CharStatus?")
        self.assertEqual(blocked.count("busy: true, action: reload)"), 3)
        self.assertNotIn('phase = "normal"', blocked)
        self.assertIn("if Self.readsLive { liveTick += 1 }", block(self.page, "private func reload()"))

    def test_refreshed_is_said_after_the_answer(self) -> None:
        load = block(self.page, "private func loadLive(")
        self.assertRegex(load, r"case \.loaded\(let card\):[^}]*if says \{ bus\.say\(")

    def test_the_play_button_carries_the_theme(self) -> None:
        self.assertIn('params: ["topicId": topicID]', block(self.page, "private var play: (() -> Void)?"))


class ReportAppeal(unittest.TestCase):
    """提交申诉 of a decided report reaches the server once, with a kept key, and claims nothing before the answer."""

    def setUp(self) -> None:
        self.page = read(L16 / "ReportPages.swift")
        self.detail = self.page[self.page.index("struct ReportDetailPage: View"):]
        self.live = read(ROOT / "App/CheinDataL16GrowthLive.swift")

    def test_the_servers_stage_decides(self) -> None:
        self.assertIn("CommunityTrustPlayerService.appealableStages.contains(record.stageKey)", self.live)
        self.assertIn("appealable: live.appealable,", read(L16 / "L16LiveMap.swift"))

    def test_the_key_is_kept_until_a_certain_answer(self) -> None:
        body = block(self.live, "func appealReport(")
        self.assertLess(body.index("sentAppeals[kept] = SentReportAppeal("), body.index(".appeal("))
        self.assertIn("existingRequestID: earlier?.requestID ??", body)
        self.assertIn("lockedReason: earlier?.reason ??", body)
        unknown = body[body.rindex("} catch {"):]
        self.assertIn("sending = false", unknown)
        self.assertNotIn("= nil", unknown)
        self.assertIn("return .pending", unknown)
        self.assertIn('if earlier?.sending == true { return .pending(message: "") }', body)

    def test_live_never_takes_the_simulated_way(self) -> None:
        for name in ("private func submitAppeal()", "private func retryAppeal()"):
            body = block(self.detail, name)
            way = block(body, "if Self.readsLive")
            self.assertIn("sendLive(data, id: reportID)", way)
            self.assertIn("return\n        }", way)
            self.assertLess(body.index("if Self.readsLive"), body.index("Task.sleep"))
        self.assertNotIn("Task.sleep", block(self.detail, "private func sendLive("))

    def test_closing_the_busy_sheet_claims_nothing(self) -> None:
        body = block(self.detail, "private func closedCover()")
        way = block(body, "if Self.readsLive, covers.last == .busy")
        self.assertIn("covers = []", way)
        self.assertNotIn("phase =", way)
        self.assertLess(body.index("if Self.readsLive"), body.index('phase = "appealing"'))

    def test_an_open_appeal_never_offers_the_form(self) -> None:
        self.assertIn("covers = [sending ? .busy : (unconfirmed ? .unknown : .form)]", self.detail)

    def test_an_accepted_appeal_stays_accepted(self) -> None:
        body = block(self.detail, "private func sendLive(")
        reread = body.index("await loadLive(refreshing: true, quiet: true)")
        self.assertGreater(body.index('if case .done = result, phase == "normal" { phase = "appealing" }'), reread)

    def test_no_made_up_case_number(self) -> None:
        self.assertEqual(self.page.count("AP-0931"), 2)
        self.assertRegex(block(self.page, "static func accepted(live: Bool)"), r"live \? CheinCopy\(zh: \"平台会重新调查")


class PagesThatCannotOpen(unittest.TestCase):
    """A page the app cannot open is never said to be opened, and no button of the lane leads to one."""

    def test_growth_says_it_cannot_open(self) -> None:
        chrome = read(L16 / "L16Chrome.swift")
        self.assertIn('static let cannotOpen = CheinCopy(zh: "暂时无法打开", en: "Can\'t open this yet")', chrome)
        self.assertIn("say(L16Outside.cannotOpen, lang: lang)", chrome)
        self.assertNotIn("已打开", chrome)

    def test_play_says_it_cannot_open(self) -> None:
        chrome = read(ROOT / "CheinUI/Sources/L20Play/Chrome.swift")
        self.assertIn('static let cannotOpen = CheinCopy(zh: "暂时无法打开", en: "Can\'t open this yet")', chrome)
        body = block(chrome, "func open(_ id: String, state next: String? = nil")
        self.assertEqual(body.count("report(L20Open.cannotOpen, haptic: .warning)"), 2)
        self.assertNotIn("zh ??", body)

    def test_every_page_a_growth_button_names_has_an_owner(self) -> None:
        owned = {"member-profile"}  # CheinRoute.canOpen: the app's own page
        for path in (ROOT / "CheinUI/Sources").glob("*/*.swift"):
            owned |= set(re.findall(r'CheinPageSpec\(\s*id:\s*"([^"]+)"', read(path)))
        # The two pushes without a literal: the cards of the collection, and the report page's 我的举报.
        variables = {"BadgesPage.swift": "page", "ReportPages.swift": "CheinSafety.reportUnconfirmedPage"}
        targets = set(re.findall(r'\bto: "([^"]+)"', read(L16 / "BadgesPage.swift"))) | {"report-list"}
        self.assertEqual(targets, {"city-stamp", "roam-passport", "report-list"})
        for path in sorted(L16.glob("*.swift")):
            for name in re.findall(r"bus\.push\((?:CheinLink\.to\()?([^,)]+)", read(path)):
                if name.startswith('"'):
                    targets.add(name.strip('"'))
                else:
                    self.assertEqual(variables.get(path.name), name)
        self.assertGreater(len(targets), 15)
        self.assertEqual(sorted(targets - owned), [])


if __name__ == "__main__":
    unittest.main()
