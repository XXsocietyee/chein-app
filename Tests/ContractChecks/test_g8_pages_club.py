"""G8-pages · club group: source contracts only (no Swift compile, no UI run).

Each assertion pins one FIX row in docs/parity-g8/pages/club.md against the WeChat mini-program
(chengyinhub-xcx `pages/club/detail`, `pages/talent/list`, `components/cy/club-card`,
`utils/discover-store-card.js`) copy or rule it mirrors.
"""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class G8PagesClubParity(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        cls.welcome = json.loads(read('Resources/ClubMemberWelcome.xcstrings'))['strings']

    def zh(self, key, catalog=None):
        return (catalog or self.catalog)[key]['localizations']['zh-Hans']['stringUnit']['value']

    def en(self, key, catalog=None):
        return (catalog or self.catalog)[key]['localizations']['en']['stringUnit']['value']

    def test_mp_copy_is_verbatim(self):
        expected = {
            'club.detail.factPending': '—',
            'club.detail.loading': '正在加载俱乐部详情',
            'club.detail.inviteMembers': '邀请成员',
            'club.detail.safety.report': '举报俱乐部',
            'club.detail.join.capsule': '加入',
            'club.application.messageTooLong': '申请留言最多 60 字',
            'club.quit.alt': '只关掉群聊提醒',
            'club.quit.altHint': '在群聊右上角可以关掉消息提醒',
            'club.welcome.merchantNoSignup': '商家身份不能报名',
            'club.welcome.perk.priority': '成员优先报名',
            'club.welcome.perkSeparator': '、',
            'club.detail.leaderboard.sortTitle': '排序方式',
            'club.detail.leaderboard.sort.duration': '完成用时',
            'club.activityList.status.recruiting': '未开始',
            'club.activityList.status.live': '已开始',
            'club.activityList.stations': '节点',
            'club.card.memberCount %lld': '%lld 位成员',
            'club.tab.topicCount %@': '%@ 个近期团',
            'club.tab.prioritySignup': '成员优先报名',
            'club.detail.typeFallback': '城市探索',
            'club.detail.applySubmitted': '申请已提交。等待审核。通过后才能查看成员名单和使用成员功能。',
        }
        for key, value in expected.items():
            with self.subTest(key=key):
                self.assertEqual(self.zh(key), value)
                self.assertTrue(self.en(key).strip())
        # MP buildWelcomeItems: memberPostAllowed missing is not 0, so the first item is 发帖文和大家聊.
        self.assertEqual(self.zh('welcome.posts.unknown', self.welcome), '发帖文和大家聊')

    def test_detail_header_and_overview_follow_mp(self):
        view = read('App/ClubDetailView.swift')
        # Header: no face pile, no role tags, no invite button; 邀请成员 › lives in the 成员 head.
        self.assertIn('people: [],', view)
        self.assertIn('private var showsRoleTags: Bool { false }', view)
        self.assertNotIn('ClubHeaderInviteButton(', view)
        self.assertIn('ClubInviteShareLink(clubID: club.id, clubName: club.name)', view)
        self.assertIn('Text("club.detail.inviteMembers")', view)
        # 概览 has no next-activity card.
        self.assertNotIn('if tab == .overview { overviewNextActivity(tabs: tabs, tab: tab) }', view)
        # 俱乐部勋章 only for owner / joined; 举报俱乐部 only in 治理与安全, not at the page end.
        self.assertIn('if club.isOwner || club.isJoined, let host = badgeHost(id)', view)
        self.assertIn('Label("club.detail.safety.report", systemImage: "flag")', view)
        self.assertIn('onReportClub: nil,', view)
        self.assertIn('LabeledContent("club.detail.leaderboard.sortTitle")', view)

    def test_join_and_quit_flow_copy(self):
        panel = read('App/ClubActionPanel.swift')
        self.assertIn('action == .join ? "club.detail.join.capsule" : actionKey(action)', panel)
        self.assertIn('重新进来时，\\(rejoin)。', panel)
        self.assertIn('.prefix(3).map { "· " + $0.text }', panel)
        self.assertIn('Button("club.quit.alt")', panel)
        self.assertIn('showsQuitAltHint ? "club.quit.altHint"', panel)

    def test_welcome_events_item(self):
        sheet = read('App/ClubMemberWelcomeSheet.swift')
        self.assertIn('Text("club.welcome.merchantNoSignup")', sheet)
        self.assertIn('Text("club.welcome.perk.priority")', sheet)
        self.assertIn('Text("club.welcome.perkSeparator")', sheet)

    def test_leaderboard_duration_label(self):
        mounts = read('App/ClubDetailR8Mounts.swift')
        self.assertIn('self == .duration ? "club.detail.leaderboard.sort.duration"', mounts)

    def test_club_list_card_matches_cy_club_card(self):
        home = read('App/ClubHomeView.swift')
        self.assertIn('private var showsInlineJoin: Bool { false }', home)
        self.assertIn('Text("club.card.memberCount \\(count)")', home)
        self.assertIn('Text("club.tab.topicCount \\(String(topics))")', home)
        self.assertIn('let place = club.city?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""', home)
        tags = read('App/ClubTabParityViews.swift')
        self.assertIn('let level: (key: String?, fallback: String?) = (nil, nil)', tags)
        self.assertIn('"club.tab.prioritySignup"', tags)
        self.assertNotIn('tags.labels.prefix(3)', tags)

    def test_pass_card_covers_cheapest_pass_only(self):
        session = read('App/MPParityPassSession.swift')
        self.assertIn('let covers = Array(cheapest.topics.filter { !$0.isEmpty }.prefix(3))', session)
        self.assertIn('cities.count == selling.count', session)


if __name__ == '__main__':
    unittest.main()
