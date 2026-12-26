"""12-26, wave 6: passport and journey pages in English, at the largest text and against the mini-program.
Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L04 = 'CheinUI/Sources/L04Passport/'
L05 = 'CheinUI/Sources/L05Journey/'


def code(path):
    text = re.sub(r'/\*.*?\*/', '', (ROOT / path).read_text(encoding='utf-8'), flags=re.S)
    return '\n'.join(line if '://' in line else line.split('//', 1)[0] for line in text.splitlines())


def body(text, head):
    """From `head` to the end of that member (four spaces and a brace)."""
    return text.split(head, 1)[1].split('\n    }\n', 1)[0]


class EnglishTests(unittest.TestCase):
    def test_export_has_one_name_and_its_button_is_an_action(self):
        copy = code(L04 + 'L04Copy.swift')
        self.assertIn('c("导出探索记录", "Export exploration log")', copy)
        self.assertIn('c("准备导出", "Prepare export")', copy)
        self.assertNotIn('exploration records', copy)

    def test_goals_title_names_a_list_and_one_is_singular(self):
        copy = code(L04 + 'L04Copy.swift')
        self.assertIn('c("探索目标", "Exploration goals")', copy)
        self.assertIn('return "different route"', copy)
        self.assertEqual(copy.count('== 1 ? "item" : "items"'), 2)
        tools = code(L04 + 'ToolsPages.swift')
        self.assertIn('one: "route completed", counts[0]', tools)
        self.assertIn('kind == 1 ? L04Copy.onePlace', tools)
        passport = code(L04 + 'PassportPage.swift')
        self.assertIn('one: "roam", live?.trips', passport)
        self.assertIn('one: "shop", live?.shops', passport)

    def test_a_run_is_a_run_on_every_journey_page(self):
        for name in ('JourneyLanding', 'JourneyReport', 'JourneySettle', 'JourneySettleLive', 'JourneySeats', 'JourneySeatsLive'):
            text = code(L05 + name + '.swift')
            for wrong in ('this round', 'This round', 'Round lobby', 'This game', 'this game', '"Assisted"'):
                self.assertNotIn(wrong, text, name)


class LargestTextTests(unittest.TestCase):
    def test_streak_card_stacks_and_its_week_fits(self):
        card = body(code(L04 + 'PassportPage.swift'), 'private var streak: some View {')
        self.assertIn('L04Pair.layout(typeSize', card)
        self.assertIn('if !typeSize.isAccessibilitySize && Self.knowsWeek(live) { Spacer(minLength: 12) }', card)
        self.assertLess(card.index('weekday(index)'), card.index('.cheinBarText()'))

    def test_two_line_buttons_are_centred_inside_their_capsule(self):
        tools = code(L04 + 'ToolsPages.swift')
        self.assertIn('L04Pair.layout(typeSize)', body(tools, 'private var header: some View {'))
        for label in ('Text(L04Copy.savePhone.text(lang))', 'Text(L04Copy.share.text(lang))'):
            self.assertIn('.l04Wrap(.center)', tools.split(label, 1)[1].split('Capsule()', 1)[0])
        share = body(code(L04 + 'RecordShareSheet.swift'), 'private func primaryLabel(_ copy: CheinCopy) -> some View {')
        self.assertIn('.l04Wrap(.center)', share)
        self.assertIn('.padding(.horizontal, RecordShareMetric.side)', share)

    def test_city_code_scrolls_and_names_the_cause(self):
        page = code(L04 + 'L04CityCodeData.swift')
        self.assertIn('.scrollBounceBehavior(.basedOnSize)', page)
        self.assertIn('L04ServerLine.copy(message ?? "", or: Self.noCode)', page)
        live = code('App/CheinDataL04CityCodeLive.swift')
        self.assertLess(live.index('coordinator.failedOnNetwork'), live.index('.failed(coordinator.serverMessage)'))


class ParityTests(unittest.TestCase):
    def test_passport_shows_no_streak_the_server_does_not_count(self):
        live = code('App/CheinDataL04PassportLive.swift')
        self.assertIn('streakDays: nil,', live)
        self.assertNotIn('progress?.streakDays', live)
        card = body(code(L04 + 'PassportPage.swift'), 'private var streak: some View {')
        self.assertIn('if Self.knowsWeek(live) { VStack', card)

    def test_a_failed_later_page_keeps_the_walks_already_read(self):
        read = body(code('App/CheinDataL04PassportLive.swift'), 'private static func serverHistory(')
        tail = read.split('} catch {', 1)[1]
        self.assertIn('!facts.isEmpty, before != nil, !isCancellation(error)', tail)
        self.assertLess(tail.index('.success('), tail.index('.failure(error)'))

    def test_a_walk_of_another_phone_is_a_platform_record(self):
        self.assertIn('(platform ? L04Copy.platformOnly : L04Copy.noTrack)', code(L04 + 'L04RecordLive.swift'))

    def test_recap_reaches_every_month_and_counts_weeks_over_pages(self):
        months = body(code('App/CheinDataL04PassportLive.swift'), 'func l04RecapMonths() -> [String] {')
        self.assertIn('through: 2000 * 12, by: -1', months)
        data = code(L04 + 'L04PassportData.swift')
        self.assertIn('merged.nextBeforeID == nil, merged.weeks.isEmpty', data)

    def test_goal_retry_stays_and_cancel_says_it_is_final(self):
        tools = code(L04 + 'ToolsPages.swift')
        self.assertIn('if asksAgain {', tools)
        self.assertIn('mode = liveData?.l04GoalPending == true ? "pending" : "normal"', tools)
        self.assertIn('取消后不能恢复', code(L04 + 'L04Copy.swift'))

    def test_a_refused_swap_shows_the_reason_and_frees_the_line(self):
        page = code(L04 + 'CityStampPage.swift')
        self.assertIn('L04ServerLine.copy(emptyReason ?? "", or: L04Copy.noTicket)', page)
        self.assertIn('L04ServerLine.copy(message, or: L04Copy.swapFailed)', page)
        self.assertNotIn('.disabled(stampID != nil)', page)
        self.assertIn('error as? RoamActionFailure', code('App/CheinDataL04PassportLive.swift'))

    def test_landing_rules_say_whose_they_are(self):
        self.assertIn('value: Self.ruleValue(rule)', code(L05 + 'JourneyLandingLive.swift'))
        live = code('App/CheinDataL05JourneyInviteLive.swift')
        for old, new in (('.perMember?', '.member'), ('.perTeam?', '.team'), ('.sharedWorld?', '.world')):
            self.assertIn('case %s: scope = %s' % (old, new), live)

    def test_the_lobby_hands_on_its_ticket_and_the_servers_reason(self):
        self.assertIn('query.append("registrationId=" + registration)', code('App/CheinDataL05JourneySeatsLive.swift'))
        self.assertIn('L05ServerLine.copy(message, or: CheinCopy(zh: "席位管理仅购票人可看"', code(L05 + 'JourneySeatsLive.swift'))

    def test_a_finished_run_without_a_place_still_opens_the_board(self):
        self.assertIn('JourneyReportLiveMapping.rank(report.rank) ?? noPlace', code(L05 + 'JourneyReport.swift'))

    def test_back_in_settle_goes_one_step_back(self):
        page = code(L05 + 'JourneySettleLive.swift')
        self.assertIn('stepBack: inSteps ? { goBack() } : nil', page)
        self.assertIn('.navigationBarBackButtonHidden(inSteps)', page)
        self.assertIn('.cheinSystemSwipeBack(inSteps ? false : nil)', page)
        self.assertIn('step = trail.popLast() ?? .normal', page)
        self.assertIn('if let stepBack {', code(L05 + 'Chrome.swift'))

    def test_the_board_names_my_own_place(self):
        live = code('App/CheinDataL05JourneySettleLive.swift')
        self.assertIn('mine = board.heroRank', live)
        self.assertIn('percent = board.topPercent', live)
        self.assertIn('ownPlace(place)', code(L05 + 'JourneySettleLive.swift'))

    def test_settle_shows_the_routes_own_medal(self):
        self.assertIn('medalURL: report.medalImageURL', code('App/CheinDataL05JourneySettleLive.swift'))
        page = code(L05 + 'JourneySettleLive.swift')
        self.assertIn('finishMark(content)', page)
        self.assertIn('.task(id: Self.medalKey(live)) { await loadMedal() }', page)

    def test_objects_keep_their_pile_and_their_own_category(self):
        page = code(L05 + 'AlbumObjects.swift')
        self.assertIn('liveFilter = shownFilter', page)
        self.assertIn('state = "cat-failed"', page)
        self.assertIn('if !object.category.zh.isEmpty {', page)
        live = code('App/CheinDataL05JourneyLive.swift')
        self.assertIn('case .other?: return "other"', live)
        self.assertIn('RetainedImageOrigin.secured(', live)

    def test_modes_and_leaderboard_rows_have_the_whole_width(self):
        self.assertIn('count: size.isAccessibilitySize ? 1 : 2', code(L05 + 'JourneyLandingLive.swift'))
        self.assertIn('columns: L05LiveModePicker.columns(typeSize)', code(L05 + 'JourneySeatsLive.swift'))
        board = code(L05 + 'JourneySettleLive.swift').split('struct L05SettleRankBoard', 1)[1]
        self.assertIn('typeSize.isAccessibilitySize ? nil : Self.podium(entries)', board)
        self.assertEqual(board.count('scored {'), 2)

    def test_christmas_city_rows_stack(self):
        page = code(L05 + 'JourneyXmas.swift')
        self.assertIn('AnyLayout(L05XmsRatioRow(ratios: [1, 1.6]', page)
        self.assertIn('foot {', page)

    def test_one_category_can_be_gathered(self):
        page = code(L05 + 'AlbumObjects.swift')
        self.assertIn('objects.count > 1 && ["normal", "gathered", "filtered"].contains(shown)', page)

    def test_an_unknown_tree_count_is_not_zero(self):
        page = code(L05 + 'JourneyXmas.swift')
        self.assertIn('.flatMap { $0.lit > 0 ? $0.lit : nil }', body(page, 'private func checkSeason() async {'))
        # Without a count: the button is its name alone, the sheet has no count line.
        self.assertIn('if let litCount {', page)
        self.assertIn('?? (lang == .en ? "Collection" : "图鉴")', page)
        self.assertIn('if let lit {', page.split('struct L05XmsBookSheet', 1)[1].split('LazyVGrid', 1)[0])

    def test_no_release_code_opens_the_page_that_writes_christmas_cards(self):
        # The day this fails the count can be true: read `checkSeason` again.
        openers = [str(path.relative_to(ROOT)) for folder in ('App', 'Core', 'CheinUI/Sources')
                   for path in (ROOT / folder).rglob('*.swift')
                   if re.search(r'(?<!struct )\bXmasFinaleFlow\(', path.read_text(encoding='utf-8'))]
        self.assertEqual(openers, ['App/DesignFixtures/XmasHuntFixtures.swift'])
        fixture = (ROOT / openers[0]).read_text(encoding='utf-8')
        self.assertTrue(fixture.startswith('#if DEBUG'))


if __name__ == '__main__':
    unittest.main()
