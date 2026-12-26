"""params-1226 (ui-1): a page opened with a parameter gets it. Reads every push with a page id and parameters in CheinUI
and App, and fails when `CheinAppRoot` does not let a parameter through to the lane that owns the page.

What it does not see: a parameter that arrives and is not read there. A push whose page id is a variable is not checked."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI/Sources'
APP_ROOT = SOURCES / 'CheinApp/CheinAppRoot.swift'
ALL = None  # every parameter is let through

# Pages of the app itself, opened by `CheinRoutedPage` (`CheinSessionPage.memberProfilePath`), not by the root.
APP_PAGES = {'member-profile': {'id', 'tab'}}

# Parameters the root does not let through. The page does not read them (checked at the page), so nothing is lost today:
# page -> {parameter: why}. A page that starts to read one needs its line in CheinAppRoot, and leaves this list.
NOT_READ = {
    'channel': dict.fromkeys(('sel', 'from'), 'L01Frame: the shell takes no parameters'),
    'login': {'back': 'L01Frame: 登录 returns to the page below it'},
    'merchant-intro': {'name': 'L02Discover: the screen takes no parameters'},
    'search': {'scope': 'L02Discover: the screen takes no parameters'},
    'square': {'id': 'L02Discover: the screen takes no parameters; sample notifications only'},
    'poi-detail': {'name': 'L03RoamLive: a sample place name; a live place has its id'},
    'roam-map': {'topic': 'L03RoamLive: the map reads none (#1405, Open 1)'},
    'dc-channel-settings': {'channel': 'L07Discord: not in 1.0'},
    'dc-events': dict.fromkeys(('id', 'channel'), 'L07Discord: not in 1.0'),
    'dc-search': {'channel': 'L07Discord: not in 1.0'},
    'club-settlement': dict.fromkeys(('mine', 'rev', 'topic'), 'L09ClubOffice: settlement is closed in 1.0'),
    'team-create': {'order': 'L10Teams: reads the size and the visibility'},
    'team-detail': dict.fromkeys(('id', 'title'), 'L10Teams: a sample; a live team has `teamId`'),
    'order-list': {'topic': 'L13Orders: the list has no theme filter'},
    'badge-3d': {'n': 'L16Growth: reads the badge as `param`'},
    'badges': {'badgeCode': 'L16Growth: the sample wall; the live app opens `p3-badge-wall`, which gets the code'},
    'appeal': {'kind': 'L16Growth: reads none'},
    'report': dict.fromkeys(('kind', 'id', 'teamId', 'type', 'target'), 'L16Growth: reads `memberID` only'),
    'publish-activity': dict.fromkeys(('clubId', 'id'), 'L18Publish: a club id is no event'),
    'publish-topic': dict.fromkeys(('clubId', 'id', 'mode', 'fromTemplate'), 'L18Publish: reads the seed only'),
    'topic-merchant-apply': {'mode': 'L18Publish: reads the ids only'},
    'roam': {'from': 'L01Frame: a tab takes no parameters'},
    'pickup-teams': dict.fromkeys(('clubId', 'id'), 'L10Teams: 找队友 has no club filter'),
    'play-session': {'id': 'L19Games: the wallet id is no play', 'title': 'L19Games: the play brings its own title',
                     'inviteCode': 'never handed to play-session'},
    'journey-report': dict.fromkeys(('readonly', 'run'), 'L05Journey: sample rows of the run history'),
}

# Pushes whose parameters are computed (a variable or a function), to a page the root filters: (file, page) -> the
# parameters it can carry, read in the code. A new one fails until it is listed here.
PLAY = {'activityId', 'topicId', 'registrationId'}
COMPUTED = {
    ('L01Frame/Session.swift', 'play-hub'): set(),
    ('L02Discover/L02SearchMapLive.swift', 'place-card'): {'name', 'lat', 'lng', 'addr', 'photo', 'poi'},
    ('L02Discover/L02SearchMapLive.swift', 'poi-detail'): {'merchantId'},
    ('L02Discover/Search.swift', 'poi-detail'): {'merchantId'},
    ('L08Clubs/ClubDetail.swift', 'club-governance'): {'clubId'},
    ('L08Clubs/ClubDetail.swift', 'club-settlement'): {'clubId'},
    ('L08Clubs/ClubDetail.swift', 'club-event-ops'): {'clubId', 'activityId', 'when'},
    ('L08Clubs/ClubDetail.swift', 'club-workbench'): {'clubId'},
    ('L08Clubs/ClubDetail.swift', 'club-customers'): {'clubId'},
    ('L08Clubs/ClubDetail.swift', 'club-director'): {'clubId', 'topicId', 'activityId'},
    ('L08Clubs/ClubRest.swift', 'club-checkin'): {'clubId', 'registrationId'},
    ('L08Clubs/L08OpPages.swift', 'publish-topic'): {'name', 'desc'},
    ('L10Teams/L10TablesMine.swift', 'report'): {'teamId'},
    ('L10Teams/TeamDetailView.swift', 'play-session'): {'activityId', 'topicId'},
    ('L11Checkout/L11LiveDetail.swift', 'ticket-wallet'): {'focusId'},
    ('L11Checkout/OfficialDetailView.swift', 'roam'): {'from'},
    ('L12Passes/ParticipationDetailScreen.swift', 'play-session'): PLAY | {'id'},
    ('L13Orders/OrderDetailView.swift', 'play-session'): PLAY | {'id', 'title'},
    ('L13Orders/Session.swift', 'play-session'): PLAY | {'id', 'title'},
    ('L17Topics/L17RunHistorySheet.swift', 'journey-report'): PLAY | {'runId', 'readonly', 'run'},
    ('L17Topics/MyTemplates.swift', 'template-editor'): {'id', 'scope', 'from'},
    ('L17Topics/Projects.swift', 'topic-merchant-info'): {'topicId', 'nodeId'},
    ('L17Topics/ProjectsFidSheets.swift', 'topic-merchant-info'): {'topicId', 'nodeId'},
    ('L17Topics/Sheets.swift', 'topic-merchant-info'): {'topicId', 'nodeId'},
    ('L17Topics/Templates.swift', 'publish-topic'): {'topicId'},  # `L17ThemeUse.step`: the copy the server made
    ('L17Topics/TemplatesFidPreview.swift', 'publish-topic'): {'topicId'},
    ('L17Topics/Topics.swift', 'topic-merchant-info'): {'topicId', 'nodeId'},
    ('L17Topics/Topics.swift', 'play-session'): {'topicId'},
    ('L17Topics/Topics.swift', 'ticket-wallet'): {'focusId'},
    ('L17Topics/Topics.swift', 'pickup-teams'): {'clubId', 'id'},
    ('L19Games/L19FinishRecord.swift', 'journey-report'): PLAY,
    ('L19Games/L19Model.swift', 'journey-report'): PLAY,
    ('L20Play/Explore.swift', 'citynode-code'): {'poiId'},
    ('L20Play/Explore.swift', 'journey-report'): PLAY,
    ('L20Play/Fid5Circle.swift', 'play-session'): {'topicId', 'registrationId', 'inviteCode'},
    ('CheinApp/CheinAppRoot.swift', 'p3-badge-wall'): {'badgeCode'},  # `badges` in the live app is this page
    ('App/CheinDataL05JourneyLive.swift', 'journey-report'): PLAY | {'runId'},
    ('App/CheinDataL05JourneySettleLive.swift', 'journey-settle'): {'activityId', 'topicId', 'runId', 'teamId'},
    ('App/MPParityDeepLinkEntry.swift', 'play-session'): {'topicId'},
}


def read(path):
    return path.read_text(encoding='utf-8')


def block(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


def owners():
    owner = {}
    for path in sorted(SOURCES.glob('L*/pages.txt')):
        for page in read(path).split():
            owner.setdefault(page, path.parent.name)
    return owner


def constants():
    """`L..ClubOffice.routeKeys` and the like: the key lists the root names instead of writing them out."""
    office = re.findall(r'"(\w+)"', block(read(SOURCES / 'L09ClubOffice/L09RouteParams.swift'), 'routeKeys: Set<String> = [', ']'))
    place = re.findall(r'static let \w+ = "(\w+)"', block(read(SOURCES / 'L03RoamLive/PlaceCardModel.swift'), 'enum Key {', '\n    }\n'))
    seats = re.findall(r'"(\w+)"', block(read(SOURCES / 'L05Journey/L05JourneySeatsData.swift'), 'paramKeys = [', ']'))
    settle = re.findall(r'"(\w+)"', block(read(SOURCES / 'L05Journey/L05JourneySettleData.swift'), 'paramKeys = [', ']'))
    report = re.findall(r'"(\w+)"', block(read(SOURCES / 'L05Journey/JourneyReportData.swift'), 'paramKeys = [', ']'))
    return {'office': set(office), 'place': set(place), 'seats': set(seats), 'settle': set(settle), 'report': set(report)}


def switch_filter(root, name):
    """page -> keys, from the `case "a", "b": keys = [...]` lines of an `L..RootParams`."""
    found = {}
    for ids, keys in re.findall(r'case ((?:"[^"]+",?\s*)+):\s*keys = \[([^\]]*)\]', block(root, 'enum %s {' % name, '\n}\n')):
        for page in re.findall(r'"([^"]+)"', ids):
            found[page] = set(re.findall(r'"([^"]+)"', keys))
    return found


# How `CheinLane.screen` hands the parameters to each lane; the test below holds every line against the source.
CALLS = {
    'L01Frame': 'case .frame: AnyView(L01FrameShell(page: id, state: state, hosted: true))',
    'L02Discover': 'case .discover: AnyView(L02DiscoverScreen(pageID: id, state: state, lang: lang))',
    'L03RoamLive': 'params: L03RootParams.filter(id, params)',
    'L04Passport': 'params: L04RootParams.filter(id, params)',
    'L05Journey': 'case .journey: AnyView(L05JourneyFlow(pageID: id, state: state, cityID: params["city"] ?? "sh"))',
    'L06Messages': 'L06MessagesScreen(pageID: id, state: state, params: params)',
    'L07Discord': 'case .discord: AnyView(L07DiscordRoot(pageID: id, state: state))',
    'L08Clubs': 'L08Screen(pageID: id, state: state, params: params)',
    'L09ClubOffice': 'params: L09RootParams.filter(id, params)',
    'L10Teams': 'params: L10RootParams.filter(id, params)',
    'L11Checkout': 'L11CheckoutRoot(pageID: id, state: state, params: params)',
    'L12Passes': 'L12PassesRoot(pageID: id, state: state, params: params, lang: lang)',
    'L13Orders': 'params: L13RootParams.filter(id, params)',
    'L14Wallet': 'params: L14RootParams.filter(id, params)',
    'L15Account': 'L15AccountScreen(pageID: id, state: state, params: params, lang: lang)',
    'L16Growth': 'param: id == "collection-book" ? params["deck"] ?? params["param"] : params["param"],',
    'L17Topics': 'case .topics:\n            AnyView(L17TopicsScreen(\n                pageID: id,\n                state: state,\n                params: params\n',
    'L18Publish': 'params: L18RootParams.filter(id, params)',
    'L19Games': 'params: L19RootParams.filter(id, params)',
    'L20Play': 'params: L20RootParams.filter(id, params)',
    'L21Collect': 'params: params.filter { $0.key == "id" }',
}


def let_through():
    """(lane, page) -> the parameters the root lets through; `ALL` for a lane that gets every one."""
    root = read(APP_ROOT)
    known = constants()
    tables = {lane: switch_filter(root, lane[:3] + 'RootParams') for lane in
              ('L03RoamLive', 'L04Passport', 'L10Teams', 'L14Wallet', 'L18Publish', 'L20Play')}
    tables['L03RoamLive']['place-card'] = known['place']
    tables['L05Journey'] = {'p3-badge-wall': {'badgeCode'}, 'journey-report': known['report'], 'journey-seats': known['seats'], 'journey-settle': known['settle']}
    tables['L13Orders'] = dict({page: {'id'} for page in re.findall(r'"([a-z-]+)"', re.search(
        r'guard \[([^\]]*)\]\.contains\(id\)', block(root, 'enum L13RootParams {', '\n}\n')).group(1))}, **{'ticket-wallet': {'focusId'}})
    tables['L16Growth'] = {'collection-book': {'deck', 'param'}, 'report': {'param', 'memberID'}}
    tables['L19Games'] = {'play-session': {'activityId', 'topicId'} | known['seats'], 'play-nav': {'tn'}, 'xmas-hunt': {'city'}}
    # The resolver answers the test walk itself, before the lane.
    tables['L20Play']['studio2-test'] = {'draftID', 'chapterID'}

    def allowed(lane, page):
        if lane in ('L06Messages', 'L08Clubs', 'L11Checkout', 'L12Passes', 'L15Account', 'L17Topics'):
            return ALL
        if lane == 'L09ClubOffice':
            return known['office'] | ({'when'} if page == 'club-event-ops' else set())
        if lane == 'L05Journey':
            return tables[lane].get(page, {'city'})
        if lane == 'L16Growth':
            return tables[lane].get(page, {'param'})
        if lane == 'L21Collect':
            return {'id'}
        return tables.get(lane, {}).get(page, set())
    return allowed


def closing(text, start):
    """The index of the bracket that closes the one at `start`; strings are skipped."""
    depth, quoted, i = 0, False, start
    while i < len(text):
        c = text[i]
        if quoted:
            if c == '\\':
                i += 1
            elif c == '"':
                quoted = False
        elif c == '"':
            quoted = True
        elif c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return len(text) - 1


def top_level(literal):
    """The dictionary without what stands in brackets inside it."""
    out, i = literal[0], 1
    while i < len(literal):
        if literal[i] == '"':
            end = i + 1
            while end < len(literal) and literal[end] != '"':
                end += 2 if literal[end] == '\\' else 1
            out += literal[i:end + 1]
            i = end + 1
        elif literal[i] in '([{':
            i = closing(literal, i) + 1
        else:
            out += literal[i]
            i += 1
    return out


def opening(text, end):
    """The index of the bracket around position `end`, or -1."""
    depth, i = 0, end - 1
    while i >= 0 and i > end - 1500:
        if text[i] in ')]}':
            depth += 1
        elif text[i] in '([{':
            if depth == 0:
                return i
            depth -= 1
        i -= 1
    return -1


def pushes(name, text):
    """(line, page, keys) of every call with a written page id and `params:` / `context:`; keys None when computed."""
    found = []
    for match in re.finditer(r'\b(?:params|context): ?(?=[^\s,)])', text):
        start = opening(text, match.start())
        if start < 0 or text[start] != '(' or re.search(r'\bfunc \w+(?:<[^>]*>)?$|\binit$', text[max(0, start - 60):start]):
            continue
        head = text[start + 1:match.start()]
        page = re.match(r'\s*(?:(?:page|id|pageID): )?(?:CheinLink\.to\()?"([a-z0-9-]+)"', head)
        if not page:
            continue
        value = text[match.end():]
        keys = None
        if value.startswith('['):
            end = closing(value, 0)
            literal, rest = value[:end + 1], value[end + 1:].lstrip()
            top = re.findall(r'(?:\[|,)\s*"(\w+)"\s*:', top_level(literal))
            if rest[:1] in (',', ')') and (top or literal == '[:]'):
                keys = set(top)
        found.append((text.count('\n', 0, match.start()) + 1, page.group(1), keys))
    return found


def every_push():
    for folder in (SOURCES, ROOT / 'App'):
        for path in sorted(folder.rglob('*.swift')):
            lane = path.parent.name if folder == SOURCES else 'App'
            for line, page, keys in pushes(path.name, read(path)):
                yield lane, path, line, page, keys


class PageParamsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.owner = owners()
        cls.allowed = staticmethod(let_through())
        cls.pushes = [push for push in every_push() if cls.owner.get(push[3]) != push[0]]

    def test_the_model_is_the_source(self):
        screen = block(read(APP_ROOT), 'func screen(_ id: String', '\n    }\n}\n')
        for lane, call in CALLS.items():
            self.assertIn(call, screen, lane)
        self.assertEqual(set(CALLS), {path.parent.name for path in SOURCES.glob('L*/pages.txt')})
        root = read(APP_ROOT)
        self.assertIn('if id == "ticket-wallet" {', root)
        self.assertIn('entry.key == "tn"', root)
        self.assertIn('["activityId", "topicId"].contains(entry.key)', root)
        self.assertIn('["draftID", "chapterID"].contains($0.key)', root)
        self.assertIn('guard id == "club-event-ops", let when = params["when"]', root)
        self.assertIn('params: L05RootParams.filter(id, params)', screen)
        self.assertIn('guard id == "p3-badge-wall", let code = params["badgeCode"]', root)

    def test_the_live_badge_wall_gets_the_code_of_the_new_badge(self):
        root = read(APP_ROOT)
        wall = block(root, 'if id == "badges", CheinData.liveFlag', '\n            }\n')
        self.assertIn('wall.screen("p3-badge-wall", state: "normal", params: params, lang: lang)', wall)
        self.assertIn('session.open(CheinLink.to("badges"), params: ["badgeCode": code])', read(SOURCES / 'L20Play/Poi.swift'))

    def test_every_written_parameter_reaches_its_page(self):
        self.assertGreater(len(self.pushes), 200)
        lost = []
        for lane, path, line, page, keys in self.pushes:
            if keys is None:
                continue
            where = '%s:%d opens %s' % (path.relative_to(ROOT), line, page)
            if page in APP_PAGES:
                self.assertTrue(keys <= APP_PAGES[page], where)
                continue
            if page not in self.owner:
                continue  # an old screen's own name, not a page of the new shell
            allowed = self.allowed(self.owner[page], page)
            if allowed is ALL:
                continue
            gone = keys - allowed - set(NOT_READ.get(page, {}))
            if gone:
                lost.append('%s (%s): %s' % (where, self.owner[page], ', '.join(sorted(gone))))
        self.assertEqual(lost, [], 'CheinAppRoot does not let these through')

    def test_computed_parameters_are_known(self):
        seen, unknown = set(), []
        for lane, path, line, page, keys in self.pushes:
            if keys is not None or page not in self.owner or self.allowed(self.owner[page], page) is ALL:
                continue
            key = ('/'.join(path.relative_to(ROOT).parts[-2:]), page)
            seen.add(key)
            if key not in COMPUTED:
                unknown.append('%s:%d opens %s' % (path.relative_to(ROOT), line, page))
                continue
            gone = COMPUTED[key] - self.allowed(self.owner[page], page) - set(NOT_READ.get(page, {}))
            self.assertEqual(gone, set(), key)
        self.assertEqual(unknown, [], 'read what this push can carry and list it in COMPUTED')
        self.assertEqual(set(COMPUTED) - seen, set(), 'a push that is gone')

    def test_the_exceptions_are_still_needed(self):
        for page, keys in NOT_READ.items():
            self.assertIn(page, self.owner)
            allowed = self.allowed(self.owner[page], page)
            self.assertIsNot(allowed, ALL, page)
            self.assertEqual(set(keys) & allowed, set(), page)
            sent = set()
            for _, path, _, target, found in self.pushes:
                if target == page:
                    sent |= found if found is not None else COMPUTED.get(('/'.join(path.relative_to(ROOT).parts[-2:]), page), set())
            self.assertEqual(set(keys) - sent, set(), '%s: nobody sends these any more' % page)

    def test_a_lost_parameter_is_found(self):
        text = 'session.go(CheinLink.to("team-detail"), state: "member",\n params: ["teamId": "7", "who": f("x", ["y": 1])])'
        self.assertEqual(pushes('x', text), [(2, 'team-detail', {'teamId', 'who'})])
        self.assertEqual(self.allowed('L10Teams', 'team-detail'), {'teamId'})
        self.assertEqual(pushes('x', 'go("roam-map", params: scope)'), [(1, 'roam-map', None)])
        self.assertEqual(pushes('x', 'func go(_ page: String, params: [String: String] = [:]) {'), [])


if __name__ == '__main__':
    unittest.main()
