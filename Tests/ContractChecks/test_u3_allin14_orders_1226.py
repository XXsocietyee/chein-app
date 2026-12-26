"""allin14 orders (12-26): mini-program gaps on order-detail and ticket-wallet.

One class per point. Each test reads the Swift source the way the other contract checks do.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIVE = 'App/CheinDataL13OrdersLive.swift'
DETAIL = 'CheinUI/Sources/L13Orders/OrderDetailView.swift'
FIXTURES = 'CheinUI/Sources/L13Orders/Fixtures.swift'
SCREEN = 'CheinUI/Sources/L13Orders/Screen.swift'
TICKETS = 'CheinUI/Sources/L13Orders/TicketViews.swift'


def read(path):
    return (ROOT / path).read_text()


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


class InvoiceFromTheRegistrationRead(unittest.TestCase):
    """(1) the 发票 block of a live order shows the server's invoice request, never 去申请 for an issued one."""

    def test_live_map_sets_the_invoice_from_the_read(self):
        live = code_only(read(LIVE))
        order = body_of(live, 'static func order(_ row: ProfileOrder')
        self.assertIn('built.invoice = invoice.status', order)
        self.assertIn('built.invoiceApplicationID = invoice.applicationID', order)
        mapping = body_of(live, 'static func invoice(_ row: ProfileOrder)')
        self.assertIn('row.invoiceState', mapping)
        self.assertIn('row.invoiceApplicationID', mapping)
        self.assertIn('case .notApplied: return nil', mapping)

    def test_live_rows_open_the_own_request(self):
        detail = code_only(read(DETAIL))
        block = body_of(detail, 'private var invoiceBlock')
        self.assertIn('order.invoiceNo', block)
        self.assertEqual(block.count('liveRequestRow'), 2)
        row = body_of(detail, 'private var liveRequestRow')
        self.assertIn('order.invoiceApplicationID', row)
        self.assertIn('"invoice-detail", params: ["id": application]', row)
        # No sample invoice id on the live path.
        self.assertNotIn('"i2"', row)

    def test_order_carries_the_request(self):
        fixtures = code_only(read(FIXTURES))
        self.assertIn('public var invoiceApplicationID: String? = nil', fixtures)
        self.assertIn('public var invoiceNo: String? = nil', fixtures)


class TeamUpFromTheOrder(unittest.TestCase):
    """(2) 叫上队友 on a live order follows `ProfileOrder.teamOpen`, and the sheet hands 仅邀请可加入 to team-create."""

    def test_live_order_team_follows_team_open(self):
        order = body_of(code_only(read(LIVE)), 'static func order(_ row: ProfileOrder')
        self.assertIn('team: row.teamOpen,', order)
        self.assertNotIn('team: false', order)

    def test_sheet_passes_invite_only(self):
        screen = code_only(read(SCREEN))
        sheet = body_of(screen, 'private var teamSheet')
        self.assertIn('"inviteOnly": session.inviteOnly ? "1" : "0"', sheet)
        self.assertIn('"size": String(count)', sheet)


class MyTeamOnTheTicket(unittest.TestCase):
    """(4) 票夹 我的队伍: one `/api/team/my` read per wallet load, the ticket's own team opens team-detail by id."""

    def test_one_team_read_for_the_wallet(self):
        live = code_only(read(LIVE))
        own = body_of(live, 'func walletOwn()')
        self.assertNotIn('eams(', own)  # the tickets are shown and kept before the team read starts
        self.assertIn('guard Self.isOwner(owner, session) else', own)
        teams = body_of(live, 'func walletTeams()')
        self.assertEqual(teams.count('loadTeams()'), 1)
        after = teams[teams.index('loadTeams()'):]
        self.assertIn('Self.isOwner(owner, session), coordinator.hasCurrentTeamsRead else { return [:] }', after)
        rule = body_of(live, 'static func team(for row: TicketWalletTicket')
        self.assertIn('TicketWalletTeamContext(ticket: row, requestedID: row.id)', rule)
        self.assertIn('context.includes($0)', rule)

    def test_row_opens_the_team_by_id(self):
        slot = body_of(code_only(read(TICKETS)), 'private var teamSlot')
        self.assertIn('session.liveTeams[$0.id]', slot)
        self.assertIn('params: ["teamId": teamID]', slot)
        self.assertIn('.accessibilityLabel(', slot)


if __name__ == '__main__':
    unittest.main()
