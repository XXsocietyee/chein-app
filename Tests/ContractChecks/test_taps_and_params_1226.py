"""allin3-03 (12-26, ui-1): taps wait for the account like links do, and every page gets the parameters it reads.
Readable without a compiler; the values themselves are tested in MPParityDeepLinkRouteTests.swift."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def block(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


INTAKE = 'App/NativeSessionLinkIntake.swift'


class WaitingTapTests(unittest.TestCase):
    def test_the_page_opens_in_one_place_that_knows_the_account(self):
        intents = read('App/QuestAppIntents.swift')
        collector = block(intents, 'struct QuestAppIntentIntake: ViewModifier {', '\n}\n')
        self.assertNotIn('take()', collector)
        self.assertNotIn('open =', collector)
        router = block(read('App/MPParityDeepLinkEntry.swift'), 'private func deliver(', '\n    }\n')
        self.assertNotIn('gated', router)
        self.assertIn('.modifier(NativeSessionTapResume(session: session, take: takeTap))', read(INTAKE))

    def test_a_tap_waits_like_a_link_and_opens_once(self):
        tap = block(read(INTAKE), 'private func takeTap() {', '\n    }\n')
        step = tap.index('NativeSessionLinkWait.step(page, restored: session.restorationFinished, signedIn: session.account != nil)')
        taken = tap.index('QuestAppIntentInbox.shared.take()')
        self.assertLess(step, taken, 'the page leaves the inbox before the account is known')
        self.assertLess(taken, tap.index('open = NotificationTapPage.gated(page.request, gates: .current)'))
        resume = block(read(INTAKE), 'struct NativeSessionTapResume: ViewModifier {', '\n}\n')
        for way in ('inbox.pending?.request.id, initial: true', 'session.restorationFinished', 'session.account?.id',
                    'PlayerJourneySignInBridge.shared.presented'):
            self.assertIn('.onChange(of: %s)' % way, resume)
        self.assertIn('if session.account != nil { take() } else { inbox.take() }', resume)
        # A sign-out empties the inbox, so a waiting tap never opens for the next person.
        self.assertIn('if signedOut { _ = QuestAppIntentInbox.shared.take() }', read('App/QuestifyApp.swift'))

    def test_the_newer_of_a_link_and_a_tap_wins(self):
        intake = read(INTAKE)
        tap = block(intake, 'private func takeTap() {', '\n    }\n')
        self.assertLess(tap.index('dropWaiting()'), tap.index('NativeSessionLinkWait.step('))
        link = block(intake, 'private func takeEntry() {', 'switch NativeSessionLinkWait')
        self.assertIn('QuestAppIntentInbox.shared.take()', link)
        opened = block(intake, '.onChange(of: open?.id) { _, request in', '\n            }\n')
        self.assertIn('QuestAppIntentInbox.shared.take()', opened)


class OrderNumberTapTests(unittest.TestCase):
    def test_a_trade_number_is_looked_up_before_the_page_opens(self):
        intake = read(INTAKE)
        tap = block(intake, 'private func takeTap() {', '\n    }\n')
        self.assertLess(tap.index('if let number = page.tradeNumber {'), tap.index('QuestAppIntentInbox.shared.take()'))
        rule = block(intake, '@MainActor var tradeNumber: String? {', '\n    }\n')
        self.assertIn('return OrderTradeNumberLink.number(.miniProgramPage(link))', rule)
        look = block(intake, 'private func openOrder(_ number: String, tap page: QuestOutsidePage) {', '\n    }\n')
        self.assertIn('OrderTradeNumberLink.resolve(number, session: session)', look)
        opened = look.index('open = request')
        for guard in ('guard QuestAppIntentInbox.shared.pending == page else { return }', 'guard session.account?.id == owner else { return }'):
            self.assertLess(look.index(guard), opened)


class PhoneLinkFormTests(unittest.TestCase):
    def test_a_code_without_an_answer_opens_the_code_step_of_the_link_form(self):
        form = block(read('App/AccountPhoneLinkView.swift'), 'L01PhoneLinkForm(', 'answer: {')
        self.assertIn('sent: model.state.codeSent,\n                unconfirmed: model.state.codeUnconfirmed,\n                locked:', form)
        self.assertIn('sent: Bool, unconfirmed: Bool = false, locked: Bool,', read('CheinUI/Sources/L01Frame/L01PhoneLink.swift'))


ROOT_FILE = 'CheinUI/Sources/CheinApp/CheinAppRoot.swift'


class RootParamTests(unittest.TestCase):
    """What another lane or a link sends reaches the page that reads it."""
    root = read(ROOT_FILE)

    def filter(self, name):
        return block(self.root, 'enum %s {' % name, '\n}\n')

    def test_a_team_row_names_its_team(self):
        self.assertIn('case "team-detail": keys = ["teamId"]', self.filter('L10RootParams'))
        self.assertIn('params: ["teamId": team.id]', read('CheinUI/Sources/L03RoamLive/RoamNearbyView.swift'))
        self.assertIn('teamID: params["teamId"].flatMap(Int.init)', read('CheinUI/Sources/L10Teams/Catalog.swift'))

    def test_pricing_names_its_theme(self):
        self.assertIn('case "topic-pricing": keys = ["id", "topicId"]', self.filter('L18RootParams'))
        self.assertIn('session.go("topic-pricing", params: ["id": project.id])', read('CheinUI/Sources/L17Topics/Projects.swift'))

    def test_a_stamp_after_a_place_challenge_carries_the_place(self):
        self.assertIn('case "city-stamp": keys = ["kind", "place"]', self.filter('L04RootParams'))
        self.assertIn('session.open(CheinLink.to("city-stamp"), params: ["kind": "sign", "place": liveNode.name])', read('CheinUI/Sources/L20Play/Poi.swift'))
        self.assertIn('params["place"]', read('CheinUI/Sources/L04Passport/CityStampPage.swift'))
        # A link names no place: its text never stands on a stamp.
        row = block(read('App/MPParityDeepLinkEntry.swift'), '"subpackageRoam/citystamp/index": Row(', '\n')
        self.assertNotIn('param', row.replace('parent', ''))

    def test_an_order_reaches_the_invoice_form_and_an_invoice_its_page(self):
        body = self.filter('L14RootParams')
        self.assertIn('case "invoice-apply": keys = ["order"]', body)
        self.assertIn('case "invoice-detail": keys = ["id"]', body)
        self.assertIn('session.go("invoice-apply", params: ["order": order.id])', read('CheinUI/Sources/L13Orders/OrderDetailView.swift'))
        self.assertIn('let order = route.params["order"]', read('CheinUI/Sources/L14Wallet/L14Live.swift'))
        self.assertIn('pageID == "invoice-detail" ? (params["id"] ?? fallbackID)', read('CheinUI/Sources/L14Wallet/L14Model.swift'))

    def test_the_roster_keeps_the_date_of_its_session(self):
        self.assertIn('guard id == "club-event-ops", let when = params["when"]', self.filter('L09RootParams'))
        self.assertIn('params: L09RootParams.filter(id, params)', self.root)
        self.assertIn('params["when"] = time', read('CheinUI/Sources/L08Clubs/L08DirectorEntry.swift'))
        self.assertIn('let text = params["when"]', read('CheinUI/Sources/L09ClubOffice/EventOpsScreen.swift'))

    def test_the_sample_navigation_draws_the_way_it_was_opened_for(self):
        self.assertIn('if id == "play-nav" { return params.filter {', self.filter('L19RootParams'))
        self.assertIn('tn: model.routeParams["tn"]', read('CheinUI/Sources/L19Games/L19TurnNav.swift'))

    def test_a_character_link_opens_the_native_role_card(self):
        row = block(read('App/MPParityDeepLinkEntry.swift'), '"subpackageMember/character/index": Row(', '\n')
        self.assertIn('Detail(key: "topicId", page: "character", param: "param")', row)
        self.assertTrue(row.startswith('page: "participation-list"'))
        self.assertIn('case "character": characterTopic == nil ? "participation-list" : pageID', read('CheinUI/Sources/L16Growth/L16Chrome.swift'))
        self.assertIn(': params["param"]', self.root)


class RoamAndMeTests(unittest.TestCase):
    live = read('App/CheinDataL01FrameLive.swift')

    def test_nearby_activities_are_read_around_a_known_area(self):
        body = block(self.live, 'private func roamNearby(', '\n    }\n')
        area = body.index('session.roamArea != nil, entry.isConfigured, let rows = try? await entry.entryNearby()')
        self.assertLess(area, body.index('session.homeFeedReader'))
        self.assertIn('row.kind == "activity"', block(self.live, 'static func nearAreaActivities(', '\n    }\n'))

    def test_the_me_tab_never_shows_the_account_level_as_the_exploration_level(self):
        profile = block(self.live, 'func l01Profile() async', '\n    }\n')
        self.assertIn('level: GrowthCenterFormatting.nonnegative(center?.level ?? progress?.level),', profile)
        self.assertNotIn('profile?.level', self.live)

    def test_team_and_session_role_links_open_their_page(self):
        entry = read('App/MPParityDeepLinkEntry.swift')
        for path in ('pages/team/detail/index', 'pages/team/detail'):
            row = block(entry, '"%s": Row(' % path, '\n')
            self.assertIn('Detail(key: "teamId", page: "team-detail", param: "teamId")', row)
            self.assertNotIn('reviewedOnly', row)
        roles = block(entry, '"pages/club/roles/index": Row(', 'param: "clubId")]),\n')
        self.assertNotIn('reviewedOnly', roles)
        self.assertEqual(roles.count('also: ["activityId": "activityId"]'), 2)
        self.assertIn('L08Screen(pageID: id, state: state, params: params)', read(ROOT_FILE))

    def test_the_last_play_paths_open_native_pages(self):
        entry = read('App/MPParityDeepLinkEntry.swift')
        self.assertIn('case "pages/play/merchant/index": return CheinOpenRequest(page: "home")', read(INTAKE))
        free = block(entry, '"subpackageMember/free-explore/index": Row(', ']),\n')
        self.assertLess(free.index('page: "participation-detail", param: "id"'), free.index('page: "topic-detail"'))
        score = block(entry, 'static func score(', '\n    }\n')
        self.assertLess(score.index('query["activityId"]'), score.index('query["topicId"]'))
        # `digits` takes only what is above zero, so activityId=0 falls through to the theme.
        self.assertIn('value > 0, String(value) == raw else { return nil }', block(entry, 'static func digits(', '\n    }\n'))
        for key in ('activityId', 'topicId'):
            self.assertIn('params["%s"], let id = Int(raw), id > 0' % key, read('CheinUI/Sources/L19Games/L19GamesData.swift'))
        self.assertIn('params["id"] ??', read('CheinUI/Sources/L17Topics/Topics.swift'))
        self.assertIn('params["id"]', read('CheinUI/Sources/L12Passes/Catalog.swift'))


if __name__ == '__main__':
    unittest.main()
