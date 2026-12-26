"""games-w6 job 3: word guess, deduction and album end and go on like the other special games.

Source checks only; nothing is compiled or run here.
"""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


PACK = read('App/PlayAdvancedView.swift')
WORDS = read('App/PlayKitQuestoViews.swift')
SHEETS = between(PACK, '@ViewBuilder private func kitSheet(', '    private func terminalPanel(')


class EndedRound(unittest.TestCase):
    def test_every_sheet_outside_the_shell_shows_the_end_page(self):
        self.assertEqual(SHEETS.count('terminalPanel(terminal)'), 3)
        album = SHEETS.split('case .album:', 1)[1]
        self.assertIn('if terminal == nil { albumCapturePanel }', album)

    def test_the_end_page_can_start_again_and_close(self):
        panel = between(PACK, 'struct PlayAdvancedTerminalPanel: View {', '/// Which playkit sits')
        self.assertIn('Task { await model.retryTerminal() }', panel)
        self.assertIn('.disabled(!model.canRetryTerminal)', panel)
        self.assertIn('"playkit.terminal.close"', panel)

    def test_the_pack_itself_can_start_again(self):
        page = between(PACK, 'private var currentContent: some View {', 'extension PlayAdvancedView {')
        self.assertIn('if let terminal, terminal.canRetry {', page)
        self.assertIn('Task { await model.retryTerminal() }', page)
        self.assertIn('.filter { PlayAdvancedPackRules.lists($0, in: state) }', page)

    def test_no_card_is_drawn_after_the_end(self):
        card = between(PACK, 'private func randomCard(', 'private var currentContent')
        self.assertIn('.disabled(!model.canInteract || state.draws.count >= total)', card)

    def test_words_exist_in_both_languages(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        for key in ('expired', 'failed', 'rechallenge', 'rechallengeLeader', 'restart', 'restartLeader', 'close',
                    'score %lld', 'units %lld'):
            entry = strings['playkit.terminal.' + key]['localizations']
            for language in ('zh-Hans', 'en'):
                self.assertTrue(entry[language]['stringUnit']['value'])


class WordGuess(unittest.TestCase):
    def test_the_pack_hands_over_what_the_word_guess_reads(self):
        call = between(SHEETS, 'PlayKitHangmanView(', '.padding()')
        for part in ('playKit: model.state?.playKit ?? .null', 'approvedHosts: approvedArtworkHosts',
                     'version: model.state?.version', 'refused: model.wasRefused',
                     'answering: model.pending != nil || model.phase == "submitting"'):
            self.assertIn(part, call)

    def test_the_reference_picture_gets_its_hosts_and_its_fallback(self):
        header = between(WORDS, 'private var promptHeroHeader', 'private func startCooldown')
        self.assertIn('PlayKitReferenceImage.source(in: segment, playKit: playKit)', header)
        self.assertIn('approvedHosts: approvedHosts', header)

    def test_only_a_judged_answer_is_wrong(self):
        view = between(WORDS, 'struct PlayKitHangmanView: View {', 'struct PlayKitLetterPoolInput: View {')
        self.assertIn('.onChange(of: answerSignal)', view)
        self.assertIn('refused: refused) == .judged else { return }', view)
        self.assertEqual(view.count('wrong = true'), 1)
        self.assertEqual(view.count('startCooldown()'), 2)  # the call and the function


if __name__ == '__main__':
    unittest.main()
