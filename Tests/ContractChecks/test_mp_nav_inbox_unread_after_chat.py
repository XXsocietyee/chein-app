"""mp-nav r3 row (32): back from a chat, the 消息 list shows the new unread count.

MP `subpackageB/pages/im/list/index.js` `onShow` re-reads the conversations on return from the chat, after
`chat/index.js` `markRead` posted `api/im/read`. Native kept the completed list snapshot on Back, and the chat's
read-on-open (both the plain MP read and the reviewed read) never told the list, so the old unread badge stayed."""
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
HISTORY = (W / 'App/MessagingHistoryView.swift').read_text()
HOME = (W / 'App/MessagingHomeView.swift').read_text()


class InboxUnreadAfterChatTests(unittest.TestCase):
    def test_plain_read_invalidates_the_list_row(self):
        start = HISTORY.index('private func markReadAfterFirstPage(')
        body = HISTORY[start:HISTORY.index('private func isCurrent(', start)]
        self.assertIn('do { try await writer.markInboxConversationRead(conversationID: id) } catch { return }', body)
        self.assertIn('accepted(scope)', body)
        self.assertNotIn('try? await writer.markInboxConversationRead', body)

    def test_reviewed_read_invalidates_on_acknowledged_read_only(self):
        start = HISTORY.index('private func markReadAfterFirstPage(')
        body = HISTORY[start:HISTORY.index('private func isCurrent(', start)]
        self.assertIn('guard owner.isCurrent, case .acknowledged(.read) = owner.visibleState else { return }', body)
        self.assertIn('accepted(owner.scope)', body)

    def test_list_passes_its_invalidation_to_the_chat(self):
        self.assertIn('onConversationMutationAccepted: conversationInvalidation(for: conversation.id))', HOME)


if __name__ == '__main__':
    unittest.main()
