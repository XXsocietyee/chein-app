"""qa-1226 L: a page is never opened with a parameter that its target does not read (the menu said 发起投票, the page was a
plain post, because nobody read `poll`).

`test_page_params_reach_the_page.py` checks one half: that `CheinAppRoot` lets a parameter of another lane through. This
file adds the other half and goes push by push, not page by page:
- the lane that owns the page reads the key somewhere (`params["key"]`, or a key list of that lane);
- pushes inside one lane and the deep-link table are checked too;
- a push that hands over something nobody reads is listed by file, with a reason. Sample-only pushes name the condition that
  keeps them out of the live app, and the condition has to stand in the lines before the push.

What it does not see: which page of a lane reads the key, a page id or a parameter list that is computed, a `state:`."""
import pathlib
import re
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import test_page_params_reach_the_page as reach  # noqa: E402

ROOT = reach.ROOT
LINKS = ROOT / 'App/MPParityDeepLinkEntry.swift'
UI = 'CheinUI/Sources/'
APP_FILE = 'CheinUI/Sources/CheinApp/CheinAppRoot.swift'
NEAR = 45  # lines before the push (and the push itself) in which a sample condition has to stand

# Keys a lane reads through a key list or that the root reads for it, not through `params["key"]` in the lane.
ROOT_READS = {'L16Growth': {'param', 'deck', 'memberID'}, 'L19Games': {'city'}}

# (file, page) -> (keys, reason, proof). proof: a text that has to stand in the NEAR lines before every such push, or
# (file, text) for a condition that stands somewhere else; None: the lost value changes nothing the entry promises.
SAMPLE = 'samples only'
ALLOWED = {
    ('App/NativeSessionLinkIntake.swift', 'topic-detail'):
        ({'openOver'}, 'the frame takes it: the page to open underneath', (UI + 'L01Frame/L01OpenIntake.swift', 'params.removeValue(forKey: "openOver")')),
    (UI + 'L01Frame/Shell.swift', 'dc-events'):
        ({'id'}, 'Discord is not in 1.0: the lane is closed in the app', (UI + 'L07Discord/Catalog.swift', 'L07Discord.unavailableTitle(sessionPage: sessionPage)')),
    (UI + 'L06Messages/ChatDiscord.swift', 'dc-channel-settings'):
        ({'channel'}, 'Discord is not in 1.0: the lane is closed in the app', (UI + 'L07Discord/Catalog.swift', 'L07Discord.unavailableTitle(sessionPage: sessionPage)')),
    (UI + 'L06Messages/ChatDiscord.swift', 'dc-events'):
        ({'channel'}, 'Discord is not in 1.0: the lane is closed in the app', (UI + 'L07Discord/Catalog.swift', 'L07Discord.unavailableTitle(sessionPage: sessionPage)')),
    (UI + 'L06Messages/ChatDiscord.swift', 'dc-search'):
        ({'channel'}, 'Discord is not in 1.0: the lane is closed in the app', (UI + 'L07Discord/Catalog.swift', 'L07Discord.unavailableTitle(sessionPage: sessionPage)')),
    (UI + 'L07Discord/Servers.swift', 'dc-server-create'):
        ({'tpl'}, 'Discord is not in 1.0; the template is kept in the session', 'session.pickTemplate(template.id)'),
    (UI + 'L01Frame/U3InviteResumePage.swift', 'team-detail'): ({'id'}, SAMPLE, '#if DEBUG'),
    (UI + 'L02Discover/SavedNotify.swift', 'user-profile'): ({'name'}, SAMPLE, 'L02TeamInvite.sample'),
    (UI + 'L03RoamLive/RoamMapView.swift', 'user-profile'): ({'name'}, SAMPLE, 'invite: .sample'),
    (UI + 'L06Messages/IMListData.swift', 'square'): ({'id'}, 'sample notifications; the page is the list', None),
    (UI + 'L06Messages/U3ImListData.swift', 'square'):
        ({'id'}, 'sample notifications; the page is the list', (UI + 'L06Messages/U3ImListData.swift', 'gated by CheinData.samplesAllowed at the call site')),
    (UI + 'L06Messages/PeopleViews.swift', 'badge-3d'): ({'n'}, 'the sample person page (a live person is member-profile)', None),
    (UI + 'L06Messages/PeopleViews.swift', 'follow-list'): ({'person'}, 'the sample person page (a live person is member-profile)', None),
    (UI + 'L08Clubs/ClubDetail.swift', 'activity-detail'): ({'clubId'}, SAMPLE, 'if live == nil'),
    (UI + 'L08Clubs/ClubDetail.swift', 'appeal'): ({'kind'}, SAMPLE, 'if live == nil { go("appeal"'),
    (UI + 'L08Clubs/ClubDetail.swift', 'channel'): ({'sel', 'from'}, SAMPLE, 'guard let live else {'),
    (UI + 'L08Clubs/ClubDetail.swift', 'merchant-intro'): ({'name'}, SAMPLE, 'L08ManageLive.ownerFolds(owner: role.owner, live: live != nil)'),
    (UI + 'L08Clubs/ClubDetail.swift', 'report'): ({'kind', 'id'}, 'samples only; a live report goes through `askReport`', re.compile(r'live == nil|if let live\b')),
    (UI + 'L08Clubs/ClubDetail.swift', 'post-compose'): ({'poster', 'quote'}, SAMPLE, re.compile(r'if live == nil|L08PostActRules\.quoteShown\(live: live != nil\)')),
    (UI + 'L08Clubs/ClubRest.swift', 'search'): ({'scope'}, 'the entry says 搜索; the page searches everything', None),
    (UI + 'L08Clubs/L08DtKit.swift', 'activity-detail'): ({'clubId'}, 'samples only: a live row opens the theme', 'QA-372'),
    (UI + 'L08Clubs/L08DtKit.swift', 'topic-detail'): ({'via'}, 'a note about the way in; the theme opens by its id', None),
    (UI + 'L08Clubs/L08MeetupPages.swift', 'login'): ({'back'}, 'the sign-in returns to the page below it', None),
    (UI + 'L08Clubs/MeetupAlbumPage.swift', 'login'): ({'back'}, 'the sign-in returns to the page below it', None),
    (UI + 'L10Teams/Catalog.swift', 'topic-detail'): ({'via'}, 'a note about the way in; the theme opens by its id', None),
    (UI + 'L10Teams/ClubThemeConsole.swift', 'topic-detail'): ({'via'}, 'a note about the way in; the theme opens by its id', None),
    (UI + 'L10Teams/L10PickupTeams.swift', 'topic-detail'): ({'via'}, SAMPLE, 'sample'),
    (UI + 'L10Teams/L10TablesFloor.swift', 'channel-chat'): ({'teamId'}, SAMPLE, 'guard sample else {'),
    (UI + 'L10Teams/L10TablesFloor.swift', 'report'): ({'teamId'}, SAMPLE, 'guard sample else {'),
    (UI + 'L10Teams/TeamDetailView.swift', 'user-profile'): ({'name'}, SAMPLE, 'data: .sample'),
    (UI + 'L11Checkout/Chrome.swift', 'report'):
        ({'type'}, 'the sample event; a live one opens its own page', (UI + 'L11Checkout/Catalog.swift', 'L11LiveDetailRoute.isLive(pageID), let data = CheinData.resolve(L11CheckoutData.self)')),
    (UI + 'L12Passes/ParticipationDetailScreen.swift', 'topic-merchant-apply'): ({'mode'}, 'the page takes its mode from the application', re.compile(r'live == "modify"')),
    (UI + 'L13Orders/OrderDetailView.swift', 'poi-detail'): ({'name'}, SAMPLE, (UI + 'L13Orders/OrderDetailView.swift', 'if session.data == nil {\n                    benefitBlock')),
    (UI + 'L13Orders/Screen.swift', 'team-create'): ({'order'}, 'the size is what the entry names', None),
    (UI + 'L13Orders/TicketViews.swift', 'team-detail'): ({'title'}, 'samples only: a live ticket has no team', ('App/CheinDataL13OrdersLive.swift', 'team: nil,')),
    (UI + 'L15Account/UserProfileScreen.swift', 'report'): ({'target'}, 'a live report goes by `memberID`', 'CheinSafety.data else'),
    (UI + 'L17Topics/Earnings.swift', 'club-settlement'): ({'mine', 'rev', 'topic'}, 'club settlement is closed in 1.0; the rows are samples', None),
    (UI + 'L17Topics/Projects.swift', 'order-list'): ({'topic'}, SAMPLE, 'run: liveMode ? nil'),
    (UI + 'L17Topics/Projects.swift', 'topic-detail'): ({'host'}, 'a note about the way in; the theme opens by its id', None),
    (UI + 'L17Topics/Templates.swift', 'publish-topic'): ({'fromTemplate'}, SAMPLE, 'guard liveMode'),
    (UI + 'L17Topics/TemplatesFidPreview.swift', 'publish-topic'): ({'fromTemplate'}, SAMPLE, 'guard liveMode'),
    (UI + 'L17Topics/U3MyProjectsTemplates.swift', 'template-detail'): ({'mine'}, 'samples only: a live row has a server id', 'if let serverID = row.serverID'),
    (UI + 'L17Topics/Topics.swift', 'checkout'):
        ({'day', 'sku', 'ticket'}, SAMPLE, re.compile(r'if !L17Live\.isLive|"topic\.js sess-next|topic\.js sess-next')),
    (UI + 'L17Topics/Topics.swift', 'poi-detail'): ({'name'}, 'the stop opens by its `id`', None),
    (UI + 'L17Topics/Topics.swift', 'roam-map'): ({'topic'}, SAMPLE, 'if !liveMode'),
    (UI + 'L20Play/Poi.swift', 'badges'): ({'badgeCode'}, 'the entry says 查看徽章墙 and opens the wall', None),
    (UI + 'L21Collect/L21ShopViews.swift', 'report'):
        ({'id'}, SAMPLE, (UI + 'L21Collect/L21Data.swift', 'a live session has no collectible reader')),
    (UI + 'L18Publish/ARModelImportScreen.swift', 'template-editor'):
        ({'model'}, SAMPLE, (UI + 'L17Topics/MyTemplates.swift', 'CheinData.showsSample("ar-import")')),
    (UI + 'L18Publish/Studio2VersionsScreen.swift', 'studio2-results'): ({'versionID'}, 'the page counts versions by `version`', None),
    (UI + 'L18Publish/TopicEditorScreen.swift', 'publish-map'): ({'mode'}, 'the map draws the draft of the editor (`l18MapDraft`)', None),
    (UI + 'L18Publish/TopicMerchantApplyScreen.swift', 'poi-detail'): ({'name'}, SAMPLE, 'var prototypeShopCard'),
    (UI + 'L18Publish/TopicMerchantScreen.swift', 'im-chat'): ({'with'}, SAMPLE, 'if liveInfo != nil'),
}

# Entries that say or do something the page never hears of (docs/qa/qa-1226-promises.md). Take a line out with its repair;
# a line that is no longer needed fails the test.
KNOWN_OPEN = {
    (UI + 'L01Frame/Session.swift', 'post-compose'): ({'poll'}, 'the round post button: 发起投票 opens a plain post (in repair)'),
    (UI + 'L08Clubs/ClubDetail.swift', 'publish-topic'):
        ({'clubId', 'id', 'mode'}, '发布主题 in a club: 发布后归属「club」 and 城市定向 / 自由探索 are lost'),
    (UI + 'L08Clubs/ClubDetail.swift', 'publish-activity'): ({'clubId', 'id'}, '发布活动 in a club: the event does not know the club'),
    (UI + 'L18Publish/TopicPricingScreen.swift', 'poi-detail'):
        ({'name'}, '商家档案 › 门店地址: the place page gets no id and says that it cannot find the place'),
}

# Pages of the publishing lane that `L18PublishScreen` builds without the parameters, although the root lets them through.
PUBLISH_PAGES_WITHOUT_PARAMS = {
    'publish-map': 'the map draws the draft of the editor (`l18MapDraft`)',
    'topic-pricing': 'samples only: no live row leads there (`L17Topics/Projects.swift`, `L08Clubs/ClubDetail.swift` .price)',
}


def sources():
    return {lane: '\n'.join(reach.read(path) for path in sorted((reach.SOURCES / lane).rglob('*.swift'))) for lane in reach.CALLS}


def reader():
    """(lane, key) -> the lane reads the parameter; an assignment is no read."""
    texts, known, cache = sources(), reach.constants(), {}
    lists = {'L09ClubOffice': known['office'], 'L03RoamLive': known['place'],
             'L05Journey': known['seats'] | known['settle'] | known['report'], **ROOT_READS}

    def reads(lane, key):
        if (lane, key) not in cache:
            cache[lane, key] = key in lists.get(lane, ()) or bool(
                re.search(r'[\w)\]][?!]?\["%s"\](?!\s*=[^=])' % re.escape(key), texts[lane]))
        return cache[lane, key]
    return reads


def link_rows(text):
    """(line, page, keys) of the deep-link table: `Row(page:, params:)`, `Detail(key:, page:, param:, also:)` and direct requests."""
    found = []
    for match in re.finditer(r'Detail\(key: "\w+", page: "([\w-]+)"([^\n]*?)\)(?=[,\])])', text):
        keys = set(re.findall(r'param: "(\w+)"', match[2]))
        for also in re.findall(r'also: \[([^\]]*)\]', match[2]):
            keys |= set(re.findall(r'"(\w+)":', also))
        found.append((text.count('\n', 0, match.start()) + 1, match[1], keys))
    for match in re.finditer(r'(?:Row|CheinOpenRequest)\(page: "([\w-]+)", params: \[([^\]]*)\]', text):
        found.append((text.count('\n', 0, match.start()) + 1, match[1], set(re.findall(r'"(\w+)":', match[2]))))
    return found


class UnreadRouteParamTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.owner, cls.allowed, cls.reads = reach.owners(), staticmethod(reach.let_through()), staticmethod(reader())
        cls.pushes = [push for push in reach.every_push() if push[4] is not None and push[3] in cls.owner]
        cls.unread = {}
        for lane, path, line, page, keys in cls.pushes:
            lost = {key for key in keys if not cls.heard(cls.owner[page], page, key, inside=cls.owner[page] == lane)}
            if lost:
                cls.unread.setdefault((path.relative_to(ROOT).as_posix(), page), []).append((line, lost))

    @classmethod
    def heard(cls, owner, page, key, inside=False):
        """The parameter gets to the lane (a push inside the lane does not pass the root) and the lane reads it."""
        through = reach.ALL if inside else cls.allowed(owner, page)
        return (through is reach.ALL or key in through) and cls.reads(owner, key)

    def test_no_page_is_opened_with_a_parameter_nobody_reads(self):
        self.assertGreater(len(self.pushes), 300)
        found = []
        for (file, page), rows in sorted(self.unread.items()):
            known = set((ALLOWED.get((file, page)) or KNOWN_OPEN.get((file, page)) or (set(),))[0])
            found += ['%s:%d opens %s: %s' % (file, line, page, ', '.join(sorted(lost - known))) for line, lost in rows if lost - known]
        self.assertEqual(found, [], 'the target does not read these: read them there, or do not hand them over')

    def test_a_sample_only_push_stands_behind_its_condition(self):
        missing = []
        for (file, page), (_, reason, proof) in ALLOWED.items():
            self.assertTrue(reason)
            if proof is None:
                continue
            if isinstance(proof, tuple):
                if proof[1] not in reach.read(ROOT / proof[0]):
                    missing.append('%s: %s' % proof)
                continue
            lines = reach.read(ROOT / file).splitlines()
            for line, _ in self.unread.get((file, page), []):
                near = '\n'.join(lines[max(0, line - NEAR):line])
                if not (proof.search(near) if isinstance(proof, re.Pattern) else proof in near):
                    missing.append('%s:%d opens %s without %r' % (file, line, page, proof))
        self.assertEqual(missing, [])

    def test_the_lists_are_still_needed(self):
        self.assertEqual(set(ALLOWED) & set(KNOWN_OPEN), set())
        for listed in (ALLOWED, KNOWN_OPEN):
            for key, row in listed.items():
                sent = set().union(*(lost for _, lost in self.unread.get(key, [])))
                self.assertEqual(set(row[0]) - sent, set(), '%s → %s: read now, or no longer sent; take it out' % key)

    def test_every_link_parameter_is_read(self):
        rows = link_rows(reach.read(LINKS))
        self.assertGreater(len([row for row in rows if row[2]]), 40)
        lost = []
        for line, page, keys in rows:
            if page in reach.APP_PAGES:
                self.assertTrue(keys <= reach.APP_PAGES[page], page)
                continue
            self.assertIn(page, self.owner, 'line %d opens a page that no lane owns' % line)
            gone = {key for key in keys if not self.heard(self.owner[page], page, key)}
            if gone:
                lost.append('%s:%d opens %s: %s' % (LINKS.name, line, page, ', '.join(sorted(gone))))
        self.assertEqual(lost, [])

    def test_the_publishing_pages_that_take_no_parameters_are_known(self):
        body = reach.block(reach.read(reach.SOURCES / 'L18Publish/Catalog.swift'), '@ViewBuilder private var page: some View {', '\n    }\n')
        cases = re.findall(r'\n        case ((?:"[\w-]+",?\s*)+):(.*?)(?=\n        (?:case |default:))', body, re.S)
        takes = {page: bool(re.search(r'\bparams\b', code)) for pages, code in cases for page in re.findall(r'"([\w-]+)"', pages)}
        self.assertGreater(len(takes), 10)
        sent = {page for _, _, _, page, keys in self.pushes if keys and page in takes and not takes[page]}
        self.assertEqual(sent, set(PUBLISH_PAGES_WITHOUT_PARAMS))

    def test_the_rule_finds_what_it_is_for(self):
        self.assertFalse(self.heard('L06Messages', 'post-compose', 'poll'))
        self.assertTrue(self.heard('L06Messages', 'post-compose', 'edit'))
        self.assertTrue(self.heard('L17Topics', 'topic-detail', 'id'))
        self.assertFalse(self.heard('L18Publish', 'publish-topic', 'clubId'))
        self.assertEqual(link_rows('Row(page: "a", details: [Detail(key: "k", page: "b-c", param: "id", also: ["x": "y"]), Detail(key: "z", page: "d")])'),
                         [(1, 'b-c', {'id', 'x'}), (1, 'd', set())])


if __name__ == '__main__':
    unittest.main()
