"""ui-3 1224 (batch 27): loaders that never start, and no merchant-message opt-in rows in 1.0.

`Group { if x { ... } }.task { load x }`: the modifier sits on each child, an empty group has none, so the
loader never runs and the content never appears. The 主办控制台 entry and 我的队伍 rows now take their answer
from the page, whose always-drawn stack carries the `.task`.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding='utf-8')


def struct_body(src, name):
    start = src.index(f'struct {name}')
    open_at = src.index('{', start)
    return src[open_at:close_of(src, open_at) + 1]


def close_of(src, open_at):
    depth = 0
    for i in range(open_at, len(src)):
        if src[i] == '{':
            depth += 1
        elif src[i] == '}':
            depth -= 1
            if depth == 0:
                return i
    raise AssertionError('unbalanced braces')


def group_task_shapes(src):
    """Each `Group {` whose closing brace is followed (through other modifiers) by a lifecycle modifier."""
    found = []
    for m in re.finditer(r'\bGroup\s*\{', src):
        end = close_of(src, m.end() - 1)
        tail = src[end + 1:]
        # Modifiers chained on the group, up to the next statement at the same depth.
        chain = re.match(r'(?:\s*(?://[^\n]*)?\s*\.[A-Za-z]+(?:\([^\n]*\))?(?:\s*\{[^\n]*)?)*', tail).group(0)
        if re.search(r'\.(task|onAppear)\b', chain):
            found.append(src[:m.start()].count('\n') + 1)
    return found


class EmptyLoaderTests(unittest.TestCase):
    def test_entry_and_team_rows_do_not_load_themselves(self):
        entry = struct_body(read('App/OfficialOrganizerConsoleView.swift'), 'OfficialOrganizerEntryRow')
        team = struct_body(read('App/TicketWalletDetailView.swift'), 'TicketWalletSignupTeamRow: View')
        for body in (entry, team):
            self.assertNotIn('.task', body)
            self.assertNotIn('@State', body)
            self.assertEqual(group_task_shapes(body), [])
        self.assertIn('let allowed: Bool', entry)
        self.assertIn('let team: OwnedTeam', team)
        # The old workarounds for the never-drawn row are gone.
        self.assertNotIn('.frame(height: team == nil ? 0 : nil)', team)
        self.assertNotIn('listRowInsets(team == nil', team)

    def test_pages_ask_on_their_always_drawn_stack(self):
        detail = read('App/OfficialEventDetailView.swift')
        self.assertIn('@State private var organizerGate = OfficialOrganizerEntryGate()', detail)
        self.assertIn('.task(id: organizerKey) {', detail)
        self.assertIn('allowed: organizerGate.isOpen(for: organizerKey)', detail)
        self.assertLess(detail.index('.accessibilityIdentifier("official.detail.content")'), detail.index('.task(id: organizerKey) {'))
        for rel in ('App/TicketWalletDetailView.swift', 'App/TicketWalletView.swift'):
            src = read(rel)
            self.assertIn('@State private var teamSlot = TicketWalletTeamSlot()', src, rel)
            # The wallet screens keep no `.task(id:` of their own (test_ticket_wallet_read_lifetime): the team read
            # is a modifier that reads teams only.
            self.assertIn('.modifier(TicketWalletTeamLoad(requestID: teamRequestID,', src, rel)
            self.assertIn('slot: $teamSlot', src, rel)
            self.assertIn('let team = teamSlot.team(for: teamRequestID)', src, rel)
            self.assertNotIn('TicketWalletSignupTeamRow(ticket:', src, rel)

    def test_gate_and_slot_never_show_another_answer(self):
        gate = struct_body(read('App/OfficialOrganizerConsoleView.swift'), 'OfficialOrganizerEntryGate')
        self.assertIn('func isOpen(for key: Key) -> Bool { allowed && answered == key }', gate)
        self.assertIn('func needsCheck(for key: Key) -> Bool { key.access != nil }', gate)
        # Only a server answer is stored; a failed check keeps the last answer for the same key.
        self.assertIn('guard let result else {', gate)
        slot = struct_body(read('App/TicketWalletTeamView.swift'), 'TicketWalletTeamSlot')
        load = struct_body(read('App/TicketWalletTeamView.swift'), 'TicketWalletTeamLoad')
        # Asks again each time the page appears: no "already answered" guard.
        self.assertIn('content.task(id: Key(requestID: requestID, refresh: refresh)) {', load)
        self.assertNotIn('needsLoad', load)
        self.assertIn('guard !Task.isCancelled else { return }', load)
        self.assertNotIn('reader', load)
        self.assertIn('func team(for id: Int?) -> OwnedTeam? { id != nil && ticketID == id ? team : nil }', slot)
        self.assertIn('guard coordinator.hasCurrentTeamsRead else { return nil }', slot)
        self.assertIn('guard let answer else {', slot)
        self.assertNotIn('needsLoad', slot)

    def test_wallet_team_reads_again_on_pull_to_refresh(self):
        wallet = read('App/TicketWalletView.swift')
        refresh = wallet.split('private func refreshWallet() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('teamRefresh &+= 1', refresh)
        self.assertIn('slot: $teamSlot, refresh: teamRefresh))', wallet)

    def test_shape_detector_finds_the_fault(self):
        self.assertEqual(group_task_shapes('Group {\n if a { Text("x") }\n}\n.frame(height: 0)\n.task { await load() }\n'), [1])
        self.assertEqual(group_task_shapes('VStack {\n if a { Text("x") }\n}\n.task { await load() }\n'), [])


class NoMerchantMessageOptInTests(unittest.TestCase):
    def test_no_opt_in_rows_in_app(self):
        for path in sorted((ROOT / 'App').rglob('*.swift')):
            src = path.read_text(encoding='utf-8')
            rel = path.relative_to(ROOT)
            for forbidden in ('MarketingConsentOfferRow(', 'ProfileOrderConsentSection(', 'marketingConsentService',
                              'struct MarketingConsentOfferRow', 'struct ProfileOrderConsentSection'):
                self.assertNotIn(forbidden, src, f'{rel}: {forbidden}')

    def test_round4_service_is_kept_for_self_supply(self):
        self.assertIn('func makePlayerContentRound4Service() -> PlayerContentRound4Service?', read('App/MarketingConsentOfferRow.swift'))
        self.assertIn('session.makePlayerContentRound4Service()', read('App/ProjectOwnedContentViews.swift'))

    def test_reveal_section_is_never_empty(self):
        sheet = read('App/TopicSelfPlaySheet.swift')
        self.assertNotIn('consentService', sheet)
        self.assertIn('if model.flow.phase == .complete, model.flow.registrationID != nil, MPCommerceGate.purchasesEnabled {', sheet)

    def test_order_detail_has_no_payment_info_slot(self):
        self.assertNotIn('beforePaymentInfo', read('App/ProfileOrderSourceDetailSections.swift'))
        self.assertNotIn('beforePaymentInfo', read('App/ProfileOrdersView.swift'))


if __name__ == '__main__':
    unittest.main()
