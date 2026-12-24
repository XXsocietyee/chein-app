"""ui-3 dead ends A (batch 28): live template and pass pages show only what the server sent.

One test per repaired row; each fails when that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


L17 = "CheinUI/Sources/L17Topics/"
L12 = "CheinUI/Sources/L12Passes/"


class TemplateDetailLiveSections(unittest.TestCase):
    """L17-2: a live template draws no sections generated from its title, and no 节点预览."""

    def setUp(self):
        full = read(L17 + "Templates.swift")
        self.page = between(full, "struct L17TemplateDetail: View {", "struct L17PreviewSheet: View {")

    def test_live_detail_is_the_server_read(self):
        self.assertIn("guard L17Live.isLive else { return L17Data.detail(of: game) }", self.page)
        self.assertIn("L17LiveCache.gameDetails[gameID] = L17Live.detail(value)", self.page)
        live = between(read(L17 + "L17TopicsData.swift"), "nonisolated static func detail(_ live: L17LiveGame)", "nonisolated static func game(")
        self.assertNotIn("L17Data.", live)
        self.assertIn("clean(live.rules)", live)

    def test_empty_sections_are_not_drawn(self):
        self.assertIn("if !verifyRows.isEmpty {", self.page)
        self.assertIn("if !supplies.isEmpty {", self.page)
        self.assertIn("if !detail.rules.isEmpty {", self.page)
        self.assertIn("if !detail.scenes.isEmpty {", self.page)
        self.assertIn("if !detail.methodName.zh.isEmpty { rows.append((L17Copy(\"核验方式\"", self.page)

    def test_preview_row_is_sample_only(self):
        caps = between(self.page, "private var capabilities: some View {", "private func shareLine")
        gate = caps.index("if !L17Live.isLive {")
        self.assertLess(gate, caps.index("L17Copy(\"节点预览\""))
        self.assertIn("if showsCapabilities {", self.page)

    def test_adapter_maps_the_server_fields(self):
        adapter = read("App/CheinDataL17TopicsLive.swift")
        for field in ("row.ruleInstructions", "row.verification", "row.questionName", "row.usageLocation", "row.requiredMaterials"):
            self.assertIn(field, adapter)
        self.assertIn('marks.formUnion(["\\r\\n", "\\r"])', adapter)

    def test_known_place_types_have_their_english_name(self):
        adapter = read("App/CheinDataL17TopicsLive.swift")
        english = between(adapter, "static func sceneEnglish(_ raw: String) -> String {", "\n    }\n")
        self.assertIn("guard let choice = MerchantTemplateVenueChoice(rawValue: raw) else { return raw }", english)
        self.assertIn("choice.titleKey", english)
        self.assertIn('locale: Locale(identifier: "en_US")', english)
        self.assertIn("scenesEN: scenes.map(sceneEnglish)", adapter)
        live = between(read(L17 + "L17TopicsData.swift"), "nonisolated static func detail(_ live: L17LiveGame)", "nonisolated static func game(")
        self.assertIn("return L17Copy(zh, en.isEmpty ? zh : en)", live)


class TopicTemplateStopRows(unittest.TestCase):
    """L17-1: a stop without a game id is a plain row; it never opens template-detail with an empty id."""

    def test_stop_without_game_id_opens_nothing(self):
        full = read(L17 + "Templates.swift")
        page = between(full, "struct L17TopicTemplateDetail: View {", "struct L17ChapterDeck: View {")
        row = between(page, "L17TplSection(L17Copy(\"站点\", \"Stops\"))", "CheinPaperSeal(")
        self.assertIn("chevron: !stop.gameID.isEmpty", row)
        self.assertIn("action: stop.gameID.isEmpty ? nil : {", row)


class TopicPreviewLive(unittest.TestCase):
    """L17-3: a live preview has no sample badge, and without a handed-over theme it shows the missing-link state."""

    def setUp(self):
        self.page = read(L17 + "TemplatesFidPreview.swift")

    def test_badge_is_sample_only(self):
        checks = between(self.page, "private var checks: [CheinCopy] {", "if stops.count <= 1 {")
        badge = checks.index("年轮收藏家")
        self.assertIn("if !liveMode { rows.append(", checks[max(0, badge - 120):badge])

    def test_live_without_theme_id_is_missing_param(self):
        self.assertIn("@State private var handedID = L17TplHandoff.themeID", self.page)
        self.assertIn("L17Live.isLive && handedID != nil && L17Live.themeServerID(theme.id) != nil", self.page)
        self.assertIn('if L17Live.isLive && !liveMode && session.pageState == "normal" { return "missing-param" }', self.page)


class ShelfRefreshNeedsAnAnswer(unittest.TestCase):
    """template-shelf: a refresh that worked says nothing; a failed one keeps the page and says 刷新失败，请重试.

    Moved by #1087 (ui-3 rule for every pull to refresh): 已刷新 is gone and a failed refresh keeps any shown state.
    """

    def setUp(self):
        self.page = read(L17 + "TemplatesFidShelf.swift")

    def test_only_a_failed_refresh_says_something(self):
        block = between(self.page, ".refreshable {", ".sheet(isPresented:")
        self.assertIn("answered = await reloadTab(refresh: true)", block)
        self.assertNotIn("已刷新", block)
        gate = block.index("if answered {")
        self.assertIn('session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn\'t refresh. Try again"))', block[gate:])
        self.assertNotIn("加载失败", block)

    def test_failed_refresh_keeps_the_list(self):
        for phase in ("themesPhase", "gamesPhase"):
            self.assertIn(f'if !refresh {{ {phase} = "loading" }}', self.page)
            self.assertIn(f'if !refresh {{ {phase} = "error" }}', self.page)


class PassOrderAssistantOpensSupport(unittest.TestCase):
    """L12-2: 联系城瘾小助手 and 审核 · 城瘾小助手 on a live order open complaint, never the missing chat."""

    def test_live_order_opens_complaint(self):
        page = read(L12 + "OrderScreen.swift")
        self.assertEqual(page.count('CheinLink.to("im-chat")'), 1)
        helper = between(page, "private func openAssistant() {", "/// `.r2-cta`")
        self.assertIn('if feed != nil {\n            session.open(CheinLink.to("complaint"))', helper)
        self.assertGreaterEqual(page.count("openAssistant()"), 3)


class MarketRedeemButton(unittest.TestCase):
    """L12-3: no 兑换码 bar button while the server has redeeming off."""

    def test_bar_button_follows_redeem_enabled(self):
        page = read(L12 + "MarketScreen.swift")
        nav = between(page, "L12Nav(", ") {")
        self.assertIn("trailingAction: feed?.redeemEnabled == false ? nil : { openCode() }", nav)


class MarketPassDaysLeft(unittest.TestCase):
    """L12-4: a live pass row never falls back to the sample 剩余 18 天."""

    def test_member_line_has_no_sample_fallback_live(self):
        page = read(L12 + "MarketScreen.swift")
        self.assertNotIn("?? L12Copy.memberLeft", page)
        self.assertIn("sub: feed == nil ? L12Copy.memberLeft.text(lang) : feed?.memberLine.map", page)


class MarketRowsWithoutAPage(unittest.TestCase):
    """market: live order rows without a page and sent-gift rows are plain; no tap that repeats the status."""

    def setUp(self):
        self.page = read(L12 + "MarketScreen.swift")

    def test_no_status_echo_toast(self):
        self.assertNotIn("session.report(L12Live.copy(order.status)", self.page)
        self.assertNotIn("session.report(L12Live.copy(gift.status)", self.page)

    def test_rows_without_action_have_no_chevron(self):
        for fn in ("private func orderRow(", "private func giftRow("):
            body = between(self.page, fn, "\n    }\n")
            self.assertIn("action: (() -> Void)?", body)
            self.assertIn("chevron: action != nil,", body)
        self.assertIn("action: order.opensPassOrder ? {", self.page)
        self.assertIn("giftRow(gift.name, status: gift.status, date: gift.date, divider: index > 0, action: nil)", self.page)


class MembershipPeriodAndContactNote(unittest.TestCase):
    """Row 9: 有效期 is the server's period or no row; the live 联系客服 sheet has no fixed rule text."""

    def test_period_is_the_servers_or_nothing(self):
        page = read(L12 + "MembershipScreen.swift")
        period = between(page, "private var period: CheinCopy? {", "\n    }\n")
        self.assertIn("guard let feed else { return session.plan == \"YEAR\" ? L12Copy.days365 : L12Copy.days30 }", period)
        self.assertIn("feed.active ? feed.daysTotal : livePlan(session.plan)?.validDays", period)
        self.assertIn("guard let days, days > 0 else { return nil }", period)
        self.assertIn("if let period {", page)

    def test_contact_note_rule_is_sample_only(self):
        page = read(L12 + "ParticipationDetailScreen.swift")
        note = between(page, "private func contactNote(", "private var codeSheet")
        self.assertLess(note.index("if feed == nil {"), note.index("L12Copy.contactFixture"))
        self.assertIn("supportRows", note)
        self.assertIn("list.append(.complaint)", read("CheinUI/Sources/CheinDesign/CheinSupportLine.swift"))


if __name__ == "__main__":
    unittest.main()
