"""G8 pages messages-square parity: source contracts only (no Swift compile, no UI run).

Each assertion pins one fix recorded in docs/parity-g8/pages/messages-square.md against the
WeChat mini-program (chengyinhub-xcx) copy or rule it mirrors: im/list, im/chat, the 发现 · 帖文 feed card
(components/cy/post-card) and pages/square/detail.
"""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class G8PagesMessagesSquareParity(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']

    def zh(self, key):
        return self.catalog[key]['localizations']['zh-Hans']['stringUnit']['value']

    def en(self, key):
        return self.catalog[key]['localizations']['en']['stringUnit']['value']

    def assertCopy(self, expected):
        for key, value in expected.items():
            with self.subTest(key=key):
                self.assertEqual(self.zh(key), value)
                self.assertTrue(self.en(key).strip())

    # im/list: flat list (no day headers), red unread pill, info 官方 chip, info bell avatar.
    def test_inbox_row_and_list_follow_mp(self):
        home = read('App/MessagingHomeView.swift')
        self.assertNotIn('daySections(', home)
        self.assertNotIn('messaging.day.today', home)
        row = read('App/IMInboxViews.swift')
        row = row[row.index('struct IMInboxRow'):row.index('struct IMUnreadEntryBadge')]
        self.assertIn('CYUnreadBadge(count: conversation.unread, style: conversation.muted == true ? .muted : .danger)', row)
        self.assertNotIn('unknownAsDash: true', row)
        self.assertNotIn('Circle().fill(CYColor.brand)', row)
        self.assertIn('.foregroundStyle(CYColor.infoText)', row)
        self.assertIn('.background(CYColor.infoSoft', row)

    # im/chat: burst time above the bubble, formatted notice time, info notice icon, no hint under 还没有消息,
    # 链接已失效 for a missing link, sendBlockedMap reasons.
    def test_chat_times_states_and_send_blocked_copy(self):
        chat = read('App/MessagingHistoryView.swift')
        # The bubble became CYTelegramMessageBubble (7125ef7fc); it still draws no own wire time (clock: nil),
        # the burst time stays the inline divider label.
        self.assertIn('CYTelegramMessageBubble(\n                isOwn: isOwn,\n                clock: nil,\n                position: position,', chat)
        self.assertIn('inlineTime: isCardRow ? nil : dividers[message.id]', chat)
        self.assertIn('IMChatDividerLabel(divider: IMInboxTime.dividerText(date, now: Date()))', chat)
        self.assertNotIn('let stamp = ChatDisplay.stamp(message.createdAt)', chat)
        self.assertIn('.background(CYColor.infoSoft, in: Circle())', chat)
        self.assertIn('ChatHistoryEmpty()', chat)
        self.assertNotIn('im.chat.emptySystemHint', chat)
        self.assertIn('if issue.titleKey == "messaging.missing" { return "mp.common.linkExpired" }', chat)
        # The conversation-name band now also waits for the history (currentHistoryReady); same gate otherwise.
        self.assertIn('if conversation != nil, !replyPolicy.isSystemNotice, currentHistoryReady {', chat)
        self.assertIn('blockedReasonKey: sendBlockedReasonKey,', chat)
        composer = read('App/MessageActionComposer.swift')
        self.assertIn('Text(blockedReasonKey ?? "message.send.historyRequired")', composer)
        self.assertCopy({
            'g8.im.chat.sendBlocked.loading': '消息加载中…',
            'g8.im.chat.sendBlocked.closed': '组局已结束，不能继续聊天',
            'g8.im.chat.sendBlocked.denied': '不能在这个会话发消息',
            'g8.im.chat.sendBlocked.error': '消息加载失败，点上方「重试」再试',
            'mp.common.linkExpired': '链接已失效',
        })

    # 发现 · 帖文 card: 「某某 转发了」 above the author, 俱乐部名 · 相对时间 meta under the author.
    def test_feed_card_meta_and_repost_line(self):
        feed = read('App/ClubCommunityViews.swift')
        self.assertIn('source: source)', feed)
        self.assertIn('SquareXcxRelativeTime(createTime: post.createTime, now: Date())', feed)
        self.assertNotIn('LocaleDisplay.civil(item.repostTime', feed)
        body = read('App/ClubPostDiscussion.swift')
        self.assertNotIn('LocaleDisplay.civil(post.createTime', body)
        self.assertCopy({'club.community.repostedBy %@': '%@ 转发了'})

    # square/detail: formatTimeDifference (N天前 / N时N分前) for the post and comments; no list-card fact rows.
    def test_square_detail_time_and_head(self):
        detail = read('App/SquareDetailView.swift')
        # The detail head is drawn by detailHeaderLine since the timeline rebuild (1a9c03817), no longer by the list
        # card with listFacts: false: detail time format, follow inline, and none of the list facts (club, level).
        head = detail.split('private func detailHeaderLine(_ post: SquarePost) -> some View {', 1)[1].split('\n    private func ', 1)[0]
        self.assertIn('SquareXcxRelativeTime(createTime: post.createTime, now: Date(), detailFormat: true)', head)
        self.assertIn('if let onFollow = inlineFollow(post), !dynamicTypeSize.isAccessibilitySize {', head)
        for fact in ('post.clubName', 'post.memberLevel', 'post.authorBadge', 'post.noticeBadge'):
            self.assertNotIn(fact, head)
        self.assertIn('SquareXcxRelativeTime(createTime: comment.createTime, now: Date(), detailFormat: true)', detail)
        content = read('App/SquareComponents.swift')
        self.assertIn('detailFormat: !listFacts', content)
        # The club name moved into extraFacts (timeline rebuild 1a9c03817), which is drawn only with listFacts.
        self.assertIn('if listFacts {\n                    extraFacts\n                }', content)
        self.assertEqual(content.count('\n                    extraFacts\n'), 1)
        extra = content.split('@ViewBuilder private var extraFacts: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('if let club = post.clubName {', extra)
        self.assertCopy({
            'g8.square.detail.ageHoursMinutes %lld %lld': '%1$lld时%2$lld分前',
            'g8.square.detail.ageHours %lld': '%lld时前',
            'g8.square.detail.ageMinutes %lld': '%lld分前',
        })


if __name__ == '__main__':
    unittest.main()
