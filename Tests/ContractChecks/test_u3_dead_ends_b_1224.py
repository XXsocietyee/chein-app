"""UI-3 dead ends B (12-24): posts, chats, orders, tickets. Source guards: each fails when its dead end comes back."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L06 = 'CheinUI/Sources/L06Messages/'
L13 = 'CheinUI/Sources/L13Orders/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class PostDetailShareTests(unittest.TestCase):
    def test_a_live_post_opens_the_app_share_sheet(self):
        post = read(L06 + 'PostViews.swift')
        self.assertIn('.cheinShareSheet(isPresented: $liveSharing)', post)
        self.assertIn('CheinShareSheet(name: share.name, text: share.text, link: share.link', post)
        stage = body(post, 'private func stageShare()', 'session.bump(.light)')
        self.assertIn('if livePost != nil', stage)
        self.assertIn('liveSharing = true', stage)
        # The link only while a share base is set: CheinShareLink.link answers nil without one.
        self.assertIn('link: (String) -> String? = { CheinShareLink.link($0) }', post)

    def test_the_three_share_controls_need_something_to_share(self):
        post = read(L06 + 'PostViews.swift')
        self.assertEqual(post.count('canShare ? L06MenuItem("分享", "Share"'), 2)
        self.assertNotIn('L06MenuItem("分享", "Share") { stageShare() }', post)
        self.assertIn('if canShare {', body(post, 'private var shareAct: some View', 'private func actionLabel'))


class PostDetailExpandEditorTests(unittest.TestCase):
    def test_a_live_post_draws_no_expand_editor(self):
        post = read(L06 + 'PostViews.swift')
        expand = post.index('CheinCopy(zh: "展开编辑", en: "Expand to edit")')
        gate = post.rfind('if livePost == nil {', 0, expand)
        self.assertGreater(gate, post.rfind('TextField(placeholder', 0, expand))
        self.assertEqual(post.count('"展开编辑"'), 1)


class LiveChatHeaderNameTests(unittest.TestCase):
    def test_without_a_member_id_the_name_is_plain_text(self):
        hero = body(read(L06 + 'ChatView.swift'), 'var hero: some View {', 'private var heroName')
        plain = hero.index('if live.isOn && liveMember(model.peer) == nil {')
        self.assertLess(plain, hero.index('Button { openProfile(model.peer) }'))
        self.assertNotIn('Button', hero[plain:hero.index('} else {', plain)])


class OrderJoinClubTests(unittest.TestCase):
    def test_join_club_opens_the_organisers_club_or_is_not_drawn(self):
        detail = read(L13 + 'OrderDetailView.swift')
        nxt = body(detail, 'private var nextBlock: some View', 'private var footer')
        # The block also shows for a live completion (next edition row); 加入俱乐部 itself stays bound to the club id.
        self.assertIn('if status == .completed, session.data == nil || liveClubID != nil || completion != nil {', nxt)
        sample = nxt.index('session.go("club-apply"')
        self.assertLess(nxt.rfind('if session.data == nil {', 0, sample), sample)
        self.assertIn('} else if let club = liveClubID {', nxt)
        join = nxt[nxt.rfind('if session.data == nil {', 0, sample):]
        join = join[:join.index('.padding(.vertical')]
        # Only two join buttons: the sample one and the one behind the live club id; nothing else draws it.
        self.assertEqual(join.count('L13Copy.joinClub'), 2)
        self.assertLess(join.index('} else if let club = liveClubID {'), join.rindex('L13Copy.joinClub'))
        self.assertEqual(nxt.count('L13Copy.joinClub'), 2)
        self.assertIn('session.go("club-detail", params: ["id": club])', nxt)
        # statusTag now follows clubID in the same call, so the argument ends with ',' instead of ')'.
        self.assertIn('clubID: row.club.flatMap { $0.id > 0 ? String($0.id) : nil },',
                      read('App/CheinDataL13OrdersLive.swift'))


class CouponNotStartedFetchAgainTests(unittest.TestCase):
    def test_fetch_again_reads_the_coupon_again(self):
        coupon = read(L13 + 'CouponViews.swift')
        case = body(coupon, 'case "not-started":', 'case "login-pending":')
        self.assertIn('waits: codeSession == nil && session.data == nil', case)
        live = case.index('} else if session.data != nil {')
        self.assertIn('await reloadLive()', case[live:case.index('} else {', live)])
        self.assertLess(live, case.index('session.toast(L13Copy.notYet'))


class RefundClosedManualTests(unittest.TestCase):
    def test_the_closed_refund_has_one_step_and_claims_nothing(self):
        refund = read(L13 + 'RefundView.swift')
        closed = body(refund, 'private var closed: some View', 'private var half: some View')
        self.assertEqual(closed.count('session.sheet = .customerService'), 1)
        self.assertIn('detail: closedReason, symbol: "lock", actionTitle: L13Copy.contact)', closed)
        self.assertNotIn('CheinButton(', closed)
        self.assertNotIn('session.ask(', closed)
        reason = body(refund, 'private var closedReason: CheinCopy? {', 'private var closed: some View')
        self.assertIn('order.facts?.refundDeadline', reason)
        self.assertNotIn('manualSent', read(L13 + 'Copy.swift'))

    def test_every_refund_state_keeps_the_bar_title(self):
        refund = read(L13 + 'RefundView.swift')
        self.assertNotIn('L13LargeTitle(', refund)
        self.assertIn('.modifier(L13Chrome(title: formTitle, clear: !hasScrolled, trailing: nil, inline: true))', refund)
        self.assertIn('.modifier(L13Chrome(title: L13ParityCopy.requestRefund, clear: true, trailing: nil, inline: true))', refund)


class PublishedCouponRunningIconTests(unittest.TestCase):
    def test_the_running_batch_has_the_bright_icon(self):
        coupons = read(L13 + 'L13PublishedCoupons.swift')
        self.assertIn('lead: .icon("gift.fill", tint: status.running ? CheinColor.accent : CheinColor.textTertiary)', coupons)
        self.assertIn('return (title: L13ParityCopy.batchLive, color: CheinColor.success, running: true)', coupons)


class TicketWalletStartGameTests(unittest.TestCase):
    def test_start_game_needs_a_play_entry(self):
        tickets = read(L13 + 'TicketViews.swift')
        show = body(tickets, 'private var showStart: Bool {', 'var body: some View')
        self.assertIn('return session.opensRecord(current)', show)
        self.assertNotIn('!current.completed ||', show)
        used = body(tickets, 'private var used: some View {', 'L13Copy.backTickets')
        self.assertLess(used.index('if session.opensRecord(ticket) {'), used.index('session.openPlay(ticket)'))
        self.assertIn('data == nil || !ticket.play.isEmpty', read(L13 + 'Session.swift'))
        self.assertIn('TicketWalletPlayEntry.entry(ticket: row, requestedID: row.id)?.scope.fields ?? [:]',
                      read('App/CheinDataL13OrdersLive.swift'))


class OrderRegistrantRowTests(unittest.TestCase):
    def test_the_live_registrant_is_a_plain_row(self):
        detail = read(L13 + 'OrderDetailView.swift')
        self.assertIn('kv(L13Copy.name, registrant, first: true, action: session.data == nil ? { session.go("address-list") } : nil)',
                      detail)
        self.assertEqual(detail.count('session.go("address-list")'), 1)


class ImpactMonthFirstFrameTests(unittest.TestCase):
    def test_the_first_live_frame_is_loading_without_the_share_icon(self):
        page = body(read('CheinUI/Sources/L01Frame/ImpactSafety.swift'), 'struct ImpactMonthPage: View', 'private func openCard()')
        self.assertIn('return L01Live.provider == nil ? nil : .loading', page)
        draw = page[page.index('var body: some View'):]
        self.assertEqual(draw.count('if sharesMonth {'), 2)
        self.assertIn('if let shown {\n                    liveBody(shown)', draw)
        self.assertIn('enabled: sharesMonth)', draw)
        self.assertIn('sharesMonth: Bool { shown == nil && (state == "normal" || state == "first-month") }', page)
        self.assertIsNone(re.search(r'\blive == nil\b|if let live \{', draw))


class PostViewerForwardTests(unittest.TestCase):
    def test_the_viewer_draws_forward_only_with_something_to_share(self):
        kit = read(L06 + 'PostKit.swift')
        self.assertIn('let forward: (() -> Void)?', kit)
        pill = kit.index('pill("square.and.arrow.up"')
        self.assertGreater(pill, kit.rfind('if let forward {', 0, pill))
        self.assertIn('if CheinData.samplesAllowed || forward != nil {', kit)
        views = re.findall(r'L06PostViewer\([^\n]*', read(L06 + 'PostViews.swift'))
        self.assertEqual(len(views), 1)
        # Moved for audit 10 (viewer as a full-screen cover): 转发 shares once the cover has gone.
        self.assertIn('forward: canShare ? { afterViewer = { stageShare() } } : nil,', views[0])
