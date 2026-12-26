"""allin11 orderwords (12-26): one word per order, registration and withdrawal state.

order-list, order-detail, participation-list, participation-detail, ticket-wallet and the withdrawal detail.
One class per point. Each test reads the Swift source the way the other contract checks do.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L13_LIVE = 'App/CheinDataL13OrdersLive.swift'
L13_COPY = 'CheinUI/Sources/L13Orders/Copy.swift'
L13_FIXTURES = 'CheinUI/Sources/L13Orders/Fixtures.swift'
L12_LIVE = 'App/CheinDataL12PassesLive.swift'
L12_DATA = 'CheinUI/Sources/L12Passes/L12PassesData.swift'
L14_LIVE = 'App/CheinDataL14WalletLive.swift'
L14_SHEETS = 'CheinUI/Sources/L14Wallet/L14Sheets.swift'
L14_FUNDS = 'CheinUI/Sources/L14Wallet/L14Funds.swift'
CORE_HISTORY = 'Core/ProfileOrderHistoryFilter.swift'
CORE_WITHDRAWAL = 'Core/WithdrawalHistory.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code_only(text):
    """Swift source without line comments, so a comment never satisfies a wiring check."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, start):
    """The braced block that opens at the first `{` after `start`."""
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced block after ' + start)


COPY = re.compile(r'CheinCopy\(zh: "([^"]*)", en: "([^"]*)"\)')


def l13_constant(name):
    match = re.search(r'static let ' + name + r' = CheinCopy\(zh: "([^"]*)", en: "([^"]*)"\)', read(L13_COPY))
    assert match, name
    return match.group(1), match.group(2)


def l13_tags():
    body = code_only(body_of(read(L13_LIVE), 'static func statusTag(_ key: String)'))
    return {key: (zh, en) for key, zh, en in
            re.findall(r'case "([^"]+)": return CheinCopy\(zh: "([^"]*)", en: "([^"]*)"\)', body)}


def l12_words():
    body = code_only(body_of(read(L12_DATA), 'static func recordState(_ code: String)'))
    words = {}
    for line in body.splitlines():
        line = line.strip()
        case = re.match(r'case ((?:"[^"]+"(?:, )?)+): return (.+)$', line)
        default = re.match(r'default: return (.+)$', line)
        target = case.group(2) if case else (default.group(1) if default else None)
        if target is None:
            continue
        copy = COPY.search(target)
        if copy:
            value = (copy.group(1), copy.group(2))
        else:
            constant = re.match(r'L12Copy\.(\w+)', target)
            assert constant, line
            found = re.search(r'static let ' + constant.group(1) + r' = CheinCopy\(zh: "([^"]*)", en: "([^"]*)"\)',
                              read('CheinUI/Sources/L12Passes/Copy.swift'))
            assert found, constant.group(1)
            value = (found.group(1), found.group(2))
        for code in (re.findall(r'"([^"]+)"', case.group(1)) if case else ['default']):
            words[code] = value
    return words


class ExpiredIsExpired(unittest.TestCase):
    """(1) registrationStatus 4 is 已过期 on every page, never 已取消."""

    def test_core_reads_four_as_expired(self):
        state = code_only(body_of(read(CORE_HISTORY), 'func historyState(now: Date = Date())'))
        self.assertIn('case 4: return .expired', state)
        self.assertIn('case 3: return .cancelled', state)
        self.assertIn('return "orderLifecycle.state." + state.rawValue', read(CORE_HISTORY))

    def test_order_pages_say_expired(self):
        self.assertEqual(l13_tags().get('orderLifecycle.state.expired'), ('已过期', 'Expired'))
        live = code_only(read(L13_LIVE))
        # Closed and without any write, as a cancelled order; only the word differs.
        self.assertIn('case .cancelled, .expired: return .cancelled', live)
        self.assertIn('statusTag: statusTag(row.historyTagKey(now: now))', live)
        self.assertIn('var statusText: CheinCopy { statusTag ?? status.text }', read(L13_FIXTURES))

    def test_participation_says_expired(self):
        self.assertEqual(l12_words()['expired'], ('已过期', 'Expired'))
        self.assertEqual(l12_words()['expired'], l13_tags()['orderLifecycle.state.expired'])


class OneWordPerState(unittest.TestCase):
    """(3) The same order reads the same word on order-list / order-detail and participation-list / -detail."""

    def test_plain_states_match_the_order_words(self):
        pairs = {
            'pendingPayment': 'awaitingPayment', 'notStarted': 'notStarted', 'inProgress': 'inProgress',
            'completed': 'completed', 'refunding': 'refunding', 'refunded': 'refunded', 'cancelled': 'cancelled',
            'nonRefundable': 'nonRefundable', 'manualRefund': 'manual',
        }
        words = l12_words()
        for code, constant in pairs.items():
            self.assertEqual(words[code][0], l13_constant(constant)[0], code)

    def test_finer_words_match_the_order_tags(self):
        tags = l13_tags()
        words = l12_words()
        pairs = {
            'passReady': 'orderLifecycle.state.passReady', 'passEnded': 'orderLifecycle.state.passEnded',
            'activityCancelled': 'playerJourney.parity.state.activityCancelled',
            'refundReview': 'profile.orderParity.refundApplication.review', 'expired': 'orderLifecycle.state.expired',
        }
        for code, key in pairs.items():
            self.assertEqual(words[code], tags[key], code)

    def test_participation_takes_the_order_tag(self):
        body = code_only(body_of(read(L12_LIVE), 'static func recordStateCode('))
        self.assertIn('record.history?.historyTagKey(now: now)', body)
        for key, code in [('orderLifecycle.state.passEnded', 'passEnded'),
                          ('playerJourney.parity.state.activityCancelled', 'activityCancelled'),
                          ('profile.orderParity.refundApplication.review', 'refundReview')]:
            self.assertIn('case "%s"?: return "%s"' % (key, code), body)
        self.assertIn('state: recordStateCode(record, code: code, now: now)', code_only(read(L12_LIVE)))

    def test_finer_words_keep_their_tab(self):
        tab = code_only(body_of(read(L12_DATA), 'public var tab: Int'))
        self.assertIn('case "completed", "passEnded": return 3', tab)
        self.assertIn('default: return 0', tab)

    def test_unknown_is_never_a_done_word(self):
        done = {'已完成', '退款成功', '已结束', '已取消', '已过期', '已到账', '提现成功'}
        words = l12_words()
        self.assertEqual(words['default'][0], l13_constant('statusUnknown')[0])
        self.assertNotIn(words['default'][0], done)
        self.assertNotIn(l13_constant('statusUnknown')[0], done)
        self.assertIn('case .unknown: return .unknown', code_only(read(L13_LIVE)))


class WithdrawalDetailTime(unittest.TestCase):
    """(2) The withdrawal detail writes 申请时间 in the row's form, not the raw createTime."""

    def test_detail_uses_the_row_form(self):
        sheet = code_only(body_of(read(L14_SHEETS), 'private func withdrawal(_ item: L14Withdrawal)'))
        self.assertIn('L14Copy.appliedAt), value: L14FundsMoney.day(item.time, lang: session.lang)', sheet)
        self.assertNotIn('value: item.time,', sheet)
        funds = read(L14_FUNDS)
        self.assertIn('\nenum L14FundsMoney {', funds)
        self.assertIn('sub: L14FundsMoney.day(item.time, lang: session.lang)', funds)


class WithdrawalState(unittest.TestCase):
    """(3) Server status 1 is 审核通过 (not paid), 3 is 已打款: an approved request never reads 已到账."""

    def test_core_mapping_this_repair_relies_on(self):
        core = code_only(body_of(read(CORE_WITHDRAWAL), 'public static func status(_ raw: Int?)'))
        # When Core reads 3 as paid (wish in the PR), `withdrawalState` must be revisited with it.
        self.assertIn('case 1: return .succeeded', core)
        self.assertNotIn('case 3:', core)

    def test_approved_is_processing(self):
        body = code_only(body_of(read(L14_LIVE), 'static func withdrawalState('))
        self.assertIn('case .processing, .succeeded: return 0', body)
        self.assertIn('case .failed: return 2', body)
        self.assertIn('case .unknown: return 3', body)
        self.assertNotIn('return 1', body)
        self.assertIn('let status: Int = Self.withdrawalState(row.status)', code_only(read(L14_LIVE)))

    def test_figures_hide_while_a_row_is_unconfirmed(self):
        totals = code_only(body_of(read(L14_FUNDS), 'private var totals: (paid: Double, processing: Double)?'))
        self.assertIn('!rows.contains(where: { $0.status == 3 })', totals)


class PlayStartedIsAWord(unittest.TestCase):
    """QA-584 (ui-3 on #1530): a pass started with one tap (`playStartedAt`) reads started; money rules do not move."""

    ALLOWED = {
        'Core/ProfileOrderHistoryFilter.swift', 'Core/ParticipationParity.swift', 'Core/ProfileOrderTimeline.swift',
        'Core/OrderLifecycleContracts.swift', 'App/OrderLifecycleView.swift',
    }

    def test_only_display_files_read_it(self):
        readers = set()
        for folder in ('Core', 'App', 'CheinUI/Sources'):
            for path in (ROOT / folder).rglob('*.swift'):
                if 'playStartedAt' in code_only(path.read_text(encoding='utf-8')):
                    readers.add(str(path.relative_to(ROOT)))
        self.assertEqual(readers, self.ALLOWED)

    def test_history_state_still_reads_the_scan_alone(self):
        core = read(CORE_HISTORY)
        state = code_only(body_of(core, 'func historyState(now: Date = Date())'))
        self.assertNotIn('playStartedAt', state)
        self.assertNotIn('hasStartedPlay', state)
        self.assertNotIn('startedByPlayOnly', state)
        self.assertIn('if pass, !scanned { return .notStarted }', state)
        self.assertIn('playStartedAt = present(try? c.decode(String.self, forKey: .playStartedAt))', core)

    def test_words_read_it(self):
        core = read(CORE_HISTORY)
        self.assertIn('guard isSelfPlayPass, !hasStartedPlay else { return false }',
                      code_only(body_of(core, 'public func showsUnusedPass(now: Date = Date())')))
        tag = code_only(body_of(core, 'public func historyTagKey(now: Date = Date())'))
        self.assertIn('if startedByPlayOnly(now: now) { return "orderLifecycle.state.inProgress" }', tag)
        self.assertEqual(l13_tags().get('orderLifecycle.state.inProgress'), ('进行中', 'In progress'))
        self.assertIn('case "orderLifecycle.state.inProgress"? where code == .notStarted: return "playStarted"',
                      code_only(read(L12_LIVE)))
        self.assertEqual(l12_words()['playStarted'], l12_words()['inProgress'])
        self.assertIn('case "inProgress", "playStarted": return 2', code_only(body_of(read(L12_DATA), 'public var tab: Int')))

    def test_money_actions_keep_the_scan_only_state(self):
        self.assertIn('case .notStarted: return .notStarted', code_only(read(L13_LIVE)))
        self.assertIn('order.status == .notStarted && !order.free && order.canRefund != false',
                      read('CheinUI/Sources/L13Orders/OrderListView.swift'))
        detail = code_only(read('CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift'))
        self.assertIn('let upcoming: Bool = value.tab == 1 || value.state == "playStarted"', detail)
        self.assertIn('(upcoming && value.canCancel ? "cancel" : "normal")', detail)

    def test_timelines_show_the_start_without_a_time(self):
        timeline = code_only(read('Core/ProfileOrderTimeline.swift'))
        self.assertIn('rows.append(step("play_started", "play.prep.start", .done))', timeline)
        view = code_only(read('App/OrderLifecycleView.swift'))
        self.assertIn('rows.append(step("play_started", Text("play.prep.start"), nil, true))', view)
        live = code_only(body_of(read('CheinUI/Sources/L13Orders/OrderDetailView.swift'), 'private var liveTimeline'))
        self.assertIn('if facts?.playStarted == true {', live)
        self.assertIn('L13TimelineStep(id: "play", title: L13Copy.stepPlayingLive, time: nil, phase: .current)', live)
        # The live step never carries the sample's 已核销 1/3.
        self.assertNotIn('L13Copy.stepPlaying,', live)
        self.assertNotIn('L13Copy.stepPlaying ', live)
        self.assertIn('playStarted: row.startedByPlayOnly(now: now),\n            firstScanAt: firstScan)', code_only(read(L13_LIVE)))


if __name__ == '__main__':
    unittest.main()
