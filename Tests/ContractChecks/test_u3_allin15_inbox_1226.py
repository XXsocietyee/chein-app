"""Fifteenth group, inbox (12-26): collaboration invitations in the live 消息 list (channel tab).

Parity report "Channel" rank 3: the mini-program im/list and the approved zz-messages.js list received and sent
collaboration invitations (POST api/coop/list) with their status, and a tap opens the invitation. These tests fail when
the live list stops reading them, draws a row the app cannot open, keeps another person's rows or answers from a row.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def read(name):
    return (FRAME / name).read_text(encoding="utf-8")


def body(text, start, length=2400):
    i = text.index(start)
    return text[i:i + length]


class InviteData(unittest.TestCase):
    def setUp(self):
        self.data = read("U3ChannelLiveData.swift")

    def test_protocol_has_the_read_and_the_page_with_quiet_defaults(self):
        proto = body(self.data, "public protocol U3ChannelLiveData", 1800)
        self.assertIn("func invites() async -> U3ChannelLiveRead<[U3ChannelLiveInvite]>", proto)
        self.assertIn("func invitePage(_ invite: U3ChannelLiveInvite) -> AnyView?", proto)
        ext = body(self.data, "public extension U3ChannelLiveData", 700)
        self.assertIn("func invites() async -> U3ChannelLiveRead<[U3ChannelLiveInvite]> { .loaded([]) }", ext)
        self.assertIn("func invitePage(_ invite: U3ChannelLiveInvite) -> AnyView? { nil }", ext)

    def test_status_is_only_the_servers_codes(self):
        status = body(self.data, "public init?(code: Int?)", 500)
        for code, case in [(0, "pending"), (1, "accepted"), (2, "declined"), (3, "canceled"), (4, "replaced"), (5, "expired")]:
            self.assertIn(f"case {code}?: self = .{case}", status)
        self.assertIn("default: return nil", status)

    def test_store_reads_invitations_with_the_lists_and_keeps_only_openable_rows(self):
        load = body(self.data, "func load(force: Bool = true)", 2600)
        self.assertIn("async let invitesRead = data.invites()", load)
        self.assertIn("guard mine == round else { return false }\n            if case .loaded(let list) = nextInvites", load)
        self.assertIn("canOpen: { data.invitePage($0) != nil }", load)
        # A failed invitation read does not decide whether the page is current.
        self.assertIn("let done = clubsTrouble == nil && chatsTrouble == nil", load)
        rules = body(self.data, "static func invites(_ list: [U3ChannelLiveInvite]", 500)
        self.assertIn("invite.inviteID > 0", rules)

    def test_another_person_starts_without_invitations(self):
        follow = body(self.data, "func follow()", 900)
        self.assertIn("if !invites.isEmpty { invites = [] }", follow)
        page = body(self.data, "func invitePage(_ invite: U3ChannelLiveInvite) -> AnyView? {\n        follow()", 300)
        self.assertIn("guard signedIn, invites.contains(invite) else { return nil }", page)

    def test_no_sample_rows_on_the_live_list(self):
        self.assertNotIn("外滩夜行", self.data)
        self.assertNotIn("CheinData.samplesAllowed", body(self.data, "@Published private(set) var invites", 400))


class InvitePage(unittest.TestCase):
    def setUp(self):
        self.page = read("U3ChannelLivePage.swift")

    def test_messages_list_chats_and_invitations_on_one_timeline(self):
        messages = body(self.page, "private var messages: some View", 2600)
        self.assertIn("Rules.entries(rows, invites.filter { Rules.matches($0, chatQuery) })", messages)
        self.assertIn("if all.isEmpty, invites.isEmpty {", messages)
        self.assertIn("list(entries)", messages)

    def test_invitation_row_opens_the_apps_page_and_answers_nothing(self):
        row = body(self.page, "case .invite(let invite):", 600)
        self.assertIn("acts: []", row)
        self.assertIn("onTap: { open(invite) }", row)
        self.assertNotRegex(row, r"answer|accept|decline")
        open_ = body(self.page, "private func open(_ invite: U3ChannelLiveInvite)", 300)
        self.assertIn("guard let page = store.invitePage(invite) else { return }", open_)
        self.assertIn(".sheet(item: $openInvite, onDismiss: { store.inviteClosed() }) { $0.page }", self.page)

    def test_row_look_is_the_approved_one(self):
        item = body(self.page, "private func item(_ invite: U3ChannelLiveInvite)", 900)
        self.assertIn('badge: received ? "person.2.fill" : "paperplane.fill"', item)
        self.assertIn("kind: received ? .invite : .outvite", item)
        self.assertIn("tag: Rules.tag(invite)", item)

    def test_closed_statuses_have_words(self):
        chan = read("L01Channel.swift")
        for zh, en in [("已取消", "Canceled"), ("已顶替", "Replaced"), ("已过期", "Expired")]:
            self.assertRegex(chan, rf'CheinCopy\(zh: "{zh}", en: "{en}"\)')


if __name__ == "__main__":
    unittest.main()
