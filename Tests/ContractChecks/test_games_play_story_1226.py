"""games-1226: the story chapter pages of a play. Source checks only; no Swift is compiled or run."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


class PlayStory1226(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.story = (ROOT / 'App/ChapterStoryView.swift').read_text()
        cls.parts = (ROOT / 'App/NativeR2/Story/NR2StoryReaderParts.swift').read_text()
        cls.strings = json.loads((ROOT / 'Resources/Localizable.xcstrings').read_text())['strings']

    def between(self, source, start, end):
        return source.split(start, 1)[1].split(end, 1)[0]

    def test_a_running_read_or_send_is_not_called_unavailable(self):
        rule = self.between(self.story, 'enum ChapterMissingState', 'private struct ChapterSegmentOffsetKey')
        self.assertIn('case .loading, .reviewing, .submitting: return .loading', rule)
        self.assertIn('case .failed: return offline ? .offline : .failed', rule)

    def test_every_settled_missing_state_can_read_again(self):
        page = self.between(self.story, 'private var chapterMissing: some View', 'private func reload()')
        for state in ('.offline', '.failed', '.unavailable'):
            part = page.split('case ' + state + ':', 1)[1].split('case .', 1)[0]
            self.assertIn('action: reload', part)
        self.assertIn('private func reload() { Task { await model.load() } }', self.story)
        self.assertIn('if readsChinese, case .rejected(_, let message)? = model.issue, let reason = PlayerSafeMessage.display(message)',
                      self.story)

    def test_a_tapped_clip_starts_and_pause_shows_only_while_it_plays(self):
        select = self.between(self.story, 'private func selectAudio(_ url: String)', 'private func leave()')
        self.assertLess(select.index('currentAudioURLs.contains(url) else { return }'), select.index('audioPlayRequest += 1'))
        self.assertIn('let active = audioURL == url && audioState == .playing', self.story)
        handler = self.between(self.parts, '.onChange(of: ClipRequest(', '.onChange(of: scope)')
        self.assertLess(handler.index('model?.select(next.source)'), handler.index('startOrReview()'))
        self.assertNotIn('playAfterSelect', self.parts)
        # The one question before the first clip stays.
        start = self.between(self.parts, 'private func startOrReview()', 'private func skip()')
        self.assertIn('if NR2StoryAudioConsent.given(member: PlaySoundSettings.shared.member) {', start)
        self.assertIn('review = true', start)

    def test_the_end_button_names_the_page_it_opens(self):
        footer = self.between(self.parts, 'struct NR2ChapterFooter', 'struct NR2MiniAudioPlayer')
        self.assertIn('nextTitle == nil ? "play.nr2.reader.finish" : "chapterStory.return"', footer)

    def test_no_line_about_the_thought_sync_the_release_does_not_have(self):
        self.assertNotIn('chapterStory.thought.disabled', self.story)

    def test_server_lock_reason_only_in_chinese(self):
        lock = self.between(self.story, 'private func chapterLockedStop', 'private var chapterGoToStart')
        self.assertIn('if readsChinese || !fromServer, let reason = snapshot.lockReason(stop)', lock)
        self.assertIn('Text("chapterStory.lockedStop", tableName: "PlayFullStory")', lock)

    def test_no_server_text_is_cut_and_pages_scroll(self):
        tasks = self.between(self.story, 'private var chapterStoryTasks', 'private var chapterLeadHold')
        self.assertNotIn('.prefix(', tasks)
        self.assertNotIn('.lineLimit(', tasks)
        start = self.between(self.story, 'private var chapterStartState', 'private var readerTitle')
        self.assertLess(start.index('ScrollView {'), start.index('.safeAreaInset(edge: .bottom)'))
        self.assertIn('ViewThatFits(in: .horizontal)', self.between(self.parts, 'struct NR2ChapterOpener', 'struct NR2NarrationText'))
        self.assertIn('.lineLimit(stacked ? nil : 2)', self.parts)

    def test_haptics_go_through_the_service(self):
        self.assertNotIn('.sensoryFeedback(', self.story + self.parts)

    def test_copy_is_short_and_in_both_languages(self):
        for key in ('chapterStory.discardBody', 'chapterStory.unavailable.detail', 'chapterStory.album.caption %@ %lld'):
            rows = self.strings[key]['localizations']
            zh, en = rows['zh-Hans']['stringUnit']['value'], rows['en']['stringUnit']['value']
            self.assertLessEqual(len(zh), 24)
            self.assertNotIn('recovery', en)
            self.assertNotIn('点开', zh)


if __name__ == '__main__':
    unittest.main()
