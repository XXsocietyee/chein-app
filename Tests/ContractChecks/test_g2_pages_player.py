"""G2 pages-player parity: source contracts only (no Swift compile, no UI run).

Each assertion pins one fix recorded in docs/parity-g2/pages-player.md against the
WeChat mini-program (chengyinhub-xcx) copy or route it mirrors.
"""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class G2PagesPlayerParity(unittest.TestCase):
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

    # square/detail: legacy api/creativesquare/info answers 410, MP reads api/v1/community/posts/{id}.
    def test_square_detail_deep_link_reads_community_v1(self):
        screen = read('App/MPReviewedPageScreen.swift')
        block = screen.split('case "pages/square/detail/index":', 1)[1].split('case "', 1)[0]
        self.assertIn('SquareDetailView(id: id, contentGeneration: .communityV1,', block)

    # search2 / search2/result / searchmap verbatim copy.
    def test_search_and_map_copy(self):
        self.assertCopy({
            'searchMap.placeholder.player': '搜索主题、活动、俱乐部、商家',
            'searchMap.placeholder.results': '搜索主题、活动、帖文、俱乐部、商家',
            'searchMap.allFailed': '搜索服务暂不可用，请重试',
            'searchMap.partialFailure': '部分搜索没有完成，结果可能不全',
            'searchMap.w208.capsule.failed': '加载失败，点这里重试',
            'searchMap.w208.sheet.failed': '活动加载失败',
            'searchMap.w208.sheet.refreshingNodes': '正在更新商家节点…',
            'mapPagination.failed': '更多活动加载失败',
        })

    # talent/list 帖文 tab: cy-empty title="还没有帖文" regardless of joined clubs.
    def test_discover_feed_empty_title(self):
        view = read('App/ClubCommunityViews.swift')
        block = view.split('if clubID == nil, snapshot.posts.isEmpty {', 1)[1].split('} else if', 1)[0]
        self.assertIn('ContentUnavailableView("club.tab.feed.empty"', block)
        self.assertCopy({'club.tab.feed.empty': '还没有帖文'})

    # subpackageMember order / invoice / points-history.
    def test_member_order_invoice_points_routes(self):
        screen = read('App/MPReviewedPageScreen.swift')
        order = screen.split('case "subpackageMember/order/order":', 1)[1].split('case "', 1)[0]
        self.assertIn('reviewedID(query, key: "detailId") { SessionOwnedOrderDetailView(session: session, id: id) }', order)
        edit = screen.split('case "subpackageMember/invoice-title-edit/index":', 1)[1].split('default:', 1)[0]
        self.assertIn('InvoiceLaunchTitleEditLink(model: $0, titleID: Int64(id)', edit)
        history = read('App/InvoiceLaunchHistoryView.swift')
        self.assertIn('row.status.playerState == .issuing ? "detailTag.issuing" : row.status.labelKey', history)
        wallet = read('App/WalletCommerceViews.swift')
        # A zero point change is never listed (rows.js visibleRows); the signed delta comes from changePoints.
        filtered = wallet.split('private var filtered: [WalletLedgerRow] {', 1)[1].split('var body: some View', 1)[0]
        points_branch = filtered.split('if points {', 1)[1].split('return direction == "all"', 1)[0]
        self.assertIn('guard let delta = pointsDelta(row), delta != 0 else { return false }', points_branch)
        delta = wallet.split('private func pointsDelta(_ row: WalletLedgerRow) -> Int? {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('guard let amount = row.changePoints else { return nil }', delta)
        self.assertCopy({'orderLifecycle.state.refunding': '正在退款',
                         'profile.orderParity.refundApplication.review': '退款审核中',
                         'playerJourney.parity.state.activityCancelled': '活动已取消'})

    # pages/activity/* and baoming.
    def test_activity_and_official_copy(self):
        form = read('Core/RegistrationUIForm.swift')
        self.assertIn('!(51...57).contains(bytes[1])', form)  # ^1[3-9]\d{9}$ (utils/form-state.js)
        detail = read('App/ActivityDetailView.swift')
        self.assertIn('Text("activity.cancelled.subtitle").font(.footnote)', detail)
        state = read('App/MPGap/PlayerContent/PlayerContentRound2Views.swift')
        self.assertIn('Label("activity.cta.cancelled", systemImage: "calendar.badge.exclamationmark")', state)
        self.assertIn('Text("activity.cancelled.stateSubtitle")', state)
        inbox = read('App/OfficialActionViews.swift')
        self.assertIn('appLocalized("official.privateParity.inbox.organizerTransferHint", locale: locale)', inbox)
        self.assertCopy({
            'activity.cta.cancelled': '活动已取消',
            'activity.cancelled.stateSubtitle': '退款进度见订单',
            'activity.cancelled.subtitle': '退款进度见对应订单详情',
            'activity.requiredClub.open': '去加入俱乐部',
            'official.inbox.scope.node': '指定节点职责',
            'official.privateParity.inbox.organizerTransferHint': '主办需先完成转交才能退出',
            'official.detailParity.network.detail': '活动详情加载失败，连接恢复后可以重试。',
            'activityR3.official.organizer.resume.label': '风险处理说明',
            'activityR3.official.organizer.resume.placeholder': '说明暂停原因已如何处理',
        })

    # pages/shezhi/about, gerenziliao, address.
    def test_settings_profile_participant_copy(self):
        nick = json.loads(read('Resources/ProfileNicknameRead.xcstrings'))['strings']
        expected = {'nickname.read.available': '这个昵称可以用',
                    'nickname.read.unavailable': '暂时没查到昵称是否可用，可以重试或直接保存',
                    'nickname.read.exhausted': '这个名字的候选都被占用了，换个写法试试',
                    'nickname.read.suggestionInvalid': '先把昵称改成符合规则的写法，再换一个',
                    'nickname.read.retry': '重新检查', 'nickname.read.more': '换一批',
                    'nickname.read.suggesting': '正在找可用的昵称…'}
        for key, value in expected.items():
            self.assertEqual(nick[key]['localizations']['zh-Hans']['stringUnit']['value'], value)
        self.assertIn('Text("mpr3.baoming.addParticipant")', read('App/ProfileParticipantsView.swift'))
        self.assertIn('LocalizedStringKey("settingsNative.about.privacyGuide")', read('App/SettingsAboutView.swift'))
        # burn3: the reload is the page's shared state primary (one white primary per exclusive state).
        self.assertIn('statePrimary(identifier: "profile.edit.loadRetry", action: reloadTapped) { Text("mp.common.reload") }', read('App/ProfileEditView.swift'))
        self.assertIn('.init(id: "lucide", title: "Lucide 图标 · ISC License"', read('Core/SettingsAboutContracts.swift'))
        self.assertCopy({'participant.list.deleteTitle': '删除这条参与人信息？',
                         'mpr3.baoming.addParticipant': '新增参与人信息',
                         'settingsNative.about.privacyGuide': '隐私保护指引',
                         'mp.common.reload': '重新加载'})

    # subpackageB im/*, complaint, report-detail.
    def test_im_complaint_report(self):
        history = read('App/MessagingHistoryView.swift')
        self.assertIn('if item == .report, offersPeerReport { result.append(peerReport); placedPeerReport = true }', history)
        components = read('App/MessagingComponents.swift')
        self.assertIn('else { queue(model.preparePullRefresh(appearance: model.appearance, input: input)) }', components)
        self.assertIn('if new == .active, old == .background', components)
        complaint = read('App/ProfileComplaintPreparationView.swift')
        self.assertIn('.id(resumeEpoch)', complaint)
        progress = read('App/ProfileComplaintProgressSection.swift')
        self.assertIn('} else if model.loadFailed {', progress)
        screen = read('App/MPReviewedPageScreen.swift')
        report = screen.split('case "subpackageMember/report-detail/index":', 1)[1].split('case "', 1)[0]
        self.assertIn('MemberMissingLinkState(identifier: "reportDetail.missing")', report)
        self.assertCopy({'im.chat.more.report': '举报这条消息', 'im.chat.more.reportPeer': '举报对方',
                         'message.send.placeholder': '发消息…',
                         'profile.complaintProgress.failed.title': '处理进展没有加载出来',
                         'profile.complaintProgress.failed.detail': '请稍后点「刷新进展」再试',
                         'mp.common.linkExpired': '链接已失效'})

    # Small copy and route items: report appeal sheet, IM row swipe actions, tixianjilu theme.
    def test_small_copy_and_theme(self):
        appeal = read('App/MPGap/Member/ReportAppealAndCouponSummaryViews.swift')
        self.assertEqual(appeal.count('Button("reportAppeal.gotIt", action: onClose)'), 2)
        screen = read('App/MPReviewedPageScreen.swift')
        self.assertIn('|| query["theme"] == "merchant" ? .merchant : .player', screen)
        self.assertCopy({'reportAppeal.gotIt': '知道了', 'im.full.read': '标已读',
                         'im.full.mute': '免打扰', 'im.full.unmute': '恢复提醒'})

    # im/chat polling (index.js:1245-1320) and composer placeholder variants (index.wxml:198).
    def test_chat_poll_and_placeholder(self):
        history = read('App/MessagingHistoryView.swift')
        self.assertIn('.task(id: scenePhase == .active && currentHistoryReady) { await pollWhileVisible() }', history)
        self.assertIn('static let pollInterval: Duration = .seconds(8)', history)
        self.assertIn('guard try next.mergeLatest(page) else { return true }', history)
        self.assertIn('public mutating func mergeLatest(_ page: MessagingPage) throws -> Bool', read('Core/MessagingHistory.swift'))
        composer = read('App/MessageActionComposer.swift')
        self.assertIn('TextField(placeholderKey,text:$model.draft,axis:.vertical)', composer)
        self.assertCopy({'message.send.placeholder.noReply': '不可回复',
                         'message.send.placeholder.unavailable': '会话不可用'})

    # gerenziliao signed-out deep link and order-status.js 已结束 for an expired pass.
    def test_profile_link_and_pass_ended(self):
        screen = read('App/MPReviewedPageScreen.swift')
        block = screen.split('case "pages/gerenziliao/gerenziliao":', 1)[1].split('case "', 1)[0]
        self.assertNotIn('unavailable', block)
        self.assertIn('return "orderLifecycle.state.passEnded"', read('Core/ProfileOrderHistoryFilter.swift'))
        self.assertCopy({'orderLifecycle.state.passEnded': '已结束'})

    # invoice-title-edit no typing hint, baoming title 结算, complaint without subtitle.
    def test_title_hint_checkout_title_complaint_subtitle(self):
        self.assertIn('if tax.contains("*"), !InvoiceLaunchTitleRules.isValidTax(tax) {', read('App/InvoiceLaunchTitleEditor.swift'))
        self.assertCopy({'registration.form.title': '结算'})
        self.assertNotIn('Text("profile.complaint.pageSubtitle")', read('App/ProfileComplaintPreparationView.swift'))

    # report-mine quiet re-read on return; im/list 收件箱 unread badge.
    def test_report_mine_quiet_and_inbox_badge(self):
        mine = read('App/SquareReportProgressView.swift')
        self.assertIn('if flow?.isCurrent == true, let read = readIntent() { load(read) } else { start() }', mine)
        self.assertIn('.onDisappear { visible = false; if selection == nil { retire() } }', mine)
        home = read('App/MessagingHomeView.swift')
        self.assertIn('.onPreferenceChange(MessagingInboxUnreadKey.self) { inboxUnread = $0 }', home)
        self.assertIn('row.muted == true ? sum : sum + max(0, row.unread ?? 0)', home)
        self.assertCopy({'im.list.box.inboxBadge %lld': '收件箱 %lld'})

    # Merchant registration block, invite nickname fallback, square/detail signed-out bar.
    def test_merchant_block_invite_nickname_square_signed_out(self):
        detail = read('App/ActivityDetailView.swift')
        self.assertIn('private var isMerchantViewer: Bool { (reader as? AppSession)?.account?.userType == 2 }', detail)
        self.assertGreaterEqual(detail.count('signUpToast = "activity.signUp.merchantBlocked"'), 3)
        self.assertIn('!signUpBlocked, !isMerchantViewer {', detail)
        square = read('App/SquareDetailView.swift')
        self.assertIn('signedOutPostActions(post, signIn: signIn)', square)
        self.assertIn('.accessibilityIdentifier("square.commentBar.signIn")', square)
        self.assertCopy({'activity.signUp.merchantBlocked': '商家用户不可报名活动',
                         'profile.inviteHistory.nicknameUnknown': '—'})


if __name__ == '__main__':
    unittest.main()
