"""UI-3 (12-22): a notification tap opens a page of the new screens through the shortcuts inbox (#780).
Source guards (no Swift compiler here); the mapping itself is tested in Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ROUTER = 'App/MPParityDeepLinkEntry.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def registered_pages():
    pages = set()
    for path in (ROOT / 'CheinUI/Sources').glob('*/pages.txt'):
        pages.update(path.read_text(encoding='utf-8').split())
    return pages


def table(source):
    return source.split('enum NotificationTapPage {', 1)[1].split('\nprivate extension NativeContentTarget.Kind', 1)[0]


class NotificationTapTests(unittest.TestCase):
    def test_every_page_the_table_opens_is_registered(self):
        body = table(read(ROUTER))
        ids = set(re.findall(r'CheinOpenRequest\(page: "([a-z0-9-]+)"', body))
        ids |= set(re.findall(r'Row\(page: "([a-z0-9-]+)"', body))
        ids |= set(re.findall(r'fallback: "([a-z0-9-]+)"', body))
        ids |= set(re.findall(r'return "([a-z0-9-]+)"', body))
        ids |= set(re.findall(r'static let \w+ = "([a-z0-9-]+)"', body))
        self.assertTrue({'im-chat', 'im-list', 'activity-detail', 'ticket-detail', 'ticket-wallet', 'order-list',
                         'settings', 'notify-settings', 'home', 'roam', 'template', 'clubs', 'me', 'my-projects',
                         'club-workbench', 'official-detail', 'play-session'} <= ids, ids)
        pages = registered_pages()
        for page in ids:
            self.assertIn(page, pages, page)

    def test_params_are_the_names_the_pages_read(self):
        body = table(read(ROUTER))
        # L06 im-chat reads `conversation` (U3ChatLive.swift), L11 activity-detail and L13 ticket-detail read `id`.
        self.assertIn('Row(page: "im-chat", params: ["conversation": "conversationId"]', body)
        self.assertIn('return CheinOpenRequest(page: "im-chat", params: ["conversation": id])', body)
        self.assertIn('static func conversationID(_ route: L06Route) -> Int { route.params["conversation"]', read('CheinUI/Sources/L06Messages/U3ChatLive.swift'))
        self.assertIn('U3ChatLive.entry(conversationID: conversationID, route: route)', read('CheinUI/Sources/L06Messages/Catalog.swift'))
        self.assertIn('L11LiveDetailRoot(pageID: pageID, rawID: params["id"], data: data, asksCancel: params["cancel"] == "1")', read('CheinUI/Sources/L11Checkout/Catalog.swift'))
        self.assertIn('private var ref: String? { params["id"] }', read('CheinUI/Sources/L13Orders/Screen.swift'))
        self.assertIn('guard ["ticket-detail", "order-detail", "refund"].contains(id)', read('CheinUI/Sources/CheinApp/CheinAppRoot.swift'))

    def test_push_taps_use_the_push_model_with_the_pressed_button(self):
        source = read(ROUTER)
        self.assertIn('U3PushTap.destination(for: payload, action: action)', source)
        self.assertIn('NotificationTapPage.request(userInfo: userInfo, action: response.actionIdentifier)', source)
        self.assertNotIn('U3PushCapability', source)
        model = read('CheinUI/Sources/L02Discover/U3PushModel.swift')
        self.assertIn('public static func destination(for payload: U3PushPayload, action: String? = nil) -> U3PushDestination', model)

    def test_one_way_in_and_no_dead_session_path(self):
        source = read(ROUTER)
        self.assertIn('QuestAppIntentInbox.shared.post(request)', source)
        for dead in ['func install(_ session: AppSession)', 'private var pending', 'private weak var session',
                     'session.receiveNativeIntent(intent)']:
            self.assertNotIn(dead, source)
        self.assertIn('func post(_ request: CheinOpenRequest) { pending = request }', read('App/QuestAppIntents.swift'))

    def test_never_a_web_address(self):
        body = table(read(ROUTER))
        self.assertIn('guard U3PushTap.isMiniProgramPath(trimmed)', body)
        self.assertIn('c.scheme == nil, c.host == nil, c.user == nil', body)
        self.assertNotIn('openURL', body)
        self.assertNotIn('http', body)

    def test_server_paths_have_rows(self):
        body = table(read(ROUTER))
        for mp in ['subpackageA/pages/myproject/index', 'pages/club/workbench/index', 'pages/activity/official-detail/index',
                   'subpackageB/pages/im/list/index', 'pages/shezhi/shezhi', 'subpackageB/pages/im/chat/index']:
            self.assertIn('"%s"' % mp, body, mp)
        self.assertIn('IslandRoutes.coopInvitePage: Row(page: "im-list")', body)
        self.assertIn('static let playPage = "pages/play/index"', body)
        self.assertIn('static let coopInvitePage = "pages/coop/invite-detail/index"', read('App/NativeR2/Island/IslandSources.swift'))
        # The play page reads only the vetted scope.
        self.assertIn('["activityId", "topicId"].contains(entry.key)', read('CheinUI/Sources/CheinApp/CheinAppRoot.swift'))
        tests = read('Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift')
        for mp in ['pages/index/index', 'subpackageMember/order/order', 'pages/coop/list/index', 'pages/coop/list/index?tab=sent',
                   'subpackageA/pages/myproject/index', 'pages/play/index', 'pages/merchant/ledger/index',
                   'pages/merchant/index/index', 'pages/club/workbench/index', 'pages/roam/index',
                   'pages/activity/official-detail/index?id=', 'subpackageB/pages/im/list/index',
                   'pages/coop/invite-detail/index?inviteId=', 'pages/shezhi/shezhi']:
            self.assertIn(mp, tests, mp)
        self.assertIn('func testAWaitingTapIsDroppedAtSignOut()', tests)

    def test_later_and_dismiss_open_nothing(self):
        source = read(ROUTER)
        self.assertIn('nonOpeningActions: Set<String> = [CityNotifications.laterAction, UNNotificationDismissActionIdentifier]', source)
        self.assertIn('guard !Self.nonOpeningActions.contains(response.actionIdentifier) else { completionHandler(); return }', source)


if __name__ == '__main__':
    unittest.main()
