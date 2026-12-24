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
        self.assertIn('if outcome == .done { refused.insert(id) }', body('func hide(conversationID', 'private func run('))

    def test_another_account_empties_the_memory(self):
        sync = body('private func sync() {', 'private func still(')
        for name in ('histories = [:]', 'blocks = [:]', 'refused = []'):
            self.assertIn(name, sync)


if __name__ == '__main__':
    unittest.main()
