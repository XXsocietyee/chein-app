"""games-1226 O: backpack actions that stopped half way. Source checks, not a Swift build."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


BAG = read('App/PlayThemeBackpackView.swift')
TEAM = read('App/PlayTeamBackpackView.swift')
STRINGS = json.loads(read('Resources/Localizable.xcstrings'))['strings']


class BackpackActionsTests(unittest.TestCase):
    def test_a_stop_opens_on_the_play_page_and_is_never_sent(self):
        self.assertIn('var openStop: ((Int) -> Void)? = nil', BAG)
        self.assertIn('opensStop(row) ? opensStops && row.nodeId != nil : true', BAG)
        tap = BAG.split('private func tapTask(', 1)[1].split('private func confirmChoice(', 1)[0]
        self.assertLess(tap.index('openStop?(nodeID)'), tap.index('gameplay.tapGameplayAction('))
        self.assertIn('return', tap.split('openStop?(nodeID)', 1)[1].split('gameplayFlow', 1)[0])

    def test_a_choice_goes_out_through_the_one_flow(self):
        self.assertEqual(BAG.count('gameplayFlow.start('), 1)
        self.assertIn('guard gameplayFlow.pendingCommand == nil else {', BAG)
        self.assertIn('gameplayFlow.retry(', BAG)
        self.assertNotIn('newActionID() :', BAG)
        sheet = BAG.split('struct PlayThemeTaskChoiceSheet: View {', 1)[1].split('struct PlayClueBlocks', 1)[0]
        for part in ('placement: .cancellationAction', '.disabled(!canConfirm)', 'CYSpacing.minTouchTarget', '.isSelected'):
            self.assertIn(part, sheet)

    def test_the_exchange_is_a_preview_and_says_so(self):
        # The write check admits item commands only on the command route; an exchange command must not appear here.
        self.assertIn('actions = ["ITEM_USE", "ITEM_DISCARD", "ITEM_RECEIVE"]', read('Core/PlayTeamItemCommand.swift'))
        for command in ('TRADE_OPEN', 'TRADE_CONFIRM', 'TRADE_CANCEL'):
            self.assertNotIn('"' + command + '"', TEAM)
        self.assertIn('Text("playTeam.trade.previewOnly")', TEAM)
        for key in ('playTeam.trade.select', 'playTeam.trade.title', 'playTeam.trade.previewOnly'):
            texts = STRINGS[key]['localizations']
            self.assertIn('review', texts['en']['stringUnit']['value'])
            self.assertIn('预览', texts['zh-Hans']['stringUnit']['value'])

    def test_clue_pictures_use_only_the_reader_that_was_passed_in(self):
        self.assertIn('if let reader, reader.enabled { PlayCluePictures(', BAG)
        self.assertIn('PlayClueBlocks(blocks: clue.blocks, reader: imageReader)', BAG)
        self.assertIn('PlayClueBlocks(blocks: clue.blocks, reader: imageReader)', TEAM)
        for gone in ('RetainedPublicImageReader(', 'AsyncImage', 'https://'):
            self.assertNotIn(gone, BAG + TEAM)
        self.assertIn('Button { attempt += 1 }', BAG)
        self.assertIn('NativeMediaGallery(snapshot:', BAG)


if __name__ == '__main__':
    unittest.main()
