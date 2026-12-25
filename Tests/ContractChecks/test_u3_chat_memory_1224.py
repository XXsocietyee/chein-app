"""Chats shown from memory (Telegram study, gap 1): a refused, closed or deleted chat never comes back from it."""
from pathlib import Path
import unittest

LIVE = Path(__file__).resolve().parents[2] / 'App/CheinDataL06MessagesLive.swift'


def body(start, end):
    text = LIVE.read_text(encoding='utf-8')
    return text[text.index(start):text.index(end, text.index(start))]


class ChatMemory(unittest.TestCase):
    def test_refusals_are_not_remembered(self):
        latest = body('func latest(conversationID', 'func remembered(')
        self.assertIn('if [.missing, .denied, .closed].contains(failure), still(captured) { refused.insert(id) }', latest)
        self.assertIn('refused.remove(id)', latest)
        self.assertIn('!refused.contains(id)', body('func remembered(', 'func older('))

    def test_a_deleted_chat_is_not_remembered(self):
        hide = body('func hide(conversationID', 'private func run(')
        self.assertIn('if outcome == .done { forget(conversationID: id) }', hide)
        self.assertIn('refused.insert(id)', hide)

    def test_a_chat_deleted_from_a_list_is_not_remembered(self):
        call = 'CheinData.resolve((any U3ChatLiveData).self)?.forget(conversationID: id)'
        self.assertIn(call, body('func remove(chatID', 'private func row('))
        inbox = (LIVE.parent / 'CheinDataL02DiscoverSocialLive.swift').read_text(encoding='utf-8')
        done = inbox[inbox.index('func noticeHide('):].split('case .acknowledged:', 1)[1].split('return .done', 1)[0]
        self.assertIn(call, done)

    def test_another_account_empties_the_memory(self):
        sync = body('private func sync() {', 'private func still(')
        for name in ('histories = [:]', 'blocks = [:]', 'refused = []'):
            self.assertIn(name, sync)


if __name__ == '__main__':
    unittest.main()
