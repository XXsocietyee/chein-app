"""Account saves (ui-1, all-in 3 / 01, 12-26). Each test pins one repaired fault; every one fails on 3d5bfea81."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(text, header):
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index('{', start), len(text)):
        depth += {'{': 1, '}': -1}.get(text[index], 0)
        if depth == 0 and text[index] == '}':
            return text[start:index + 1]
    raise AssertionError(f'no end for {header}')


class WaitingPhotos(unittest.TestCase):
    journal = read('Core/ProfileAvatarJournal.swift')
    flow = read('Core/ProfileAvatarFlow.swift')

    def test_a_waiting_photo_is_checked_against_its_own_entry(self):
        self.assertIn('try? journal.entry(for: key, attemptID: receipt.id)', body(self.flow, 'public func stage()'))

    def test_a_new_upload_keeps_the_entries_before_it(self):
        begin = body(self.journal, 'public func begin(')
        self.assertIn('last.phase == .locallyStaged', begin)
        self.assertIn('staged: staged)', begin)
        self.assertIn('!waiting.contains($0.attemptID)', begin)
        self.assertIn('staged: envelope.staged ?? [])', body(self.journal, 'public func record('))
        self.assertIn('waiting: waiting)', body(self.flow, 'public func confirm('))

    def test_the_old_stored_form_stays_readable(self):
        self.assertIn('var staged: [Staged]?', self.journal)
        self.assertIn('value.version == 1', body(self.journal, 'private func stored('))


class UnsavedPhotosGoOutAgain(unittest.TestCase):
    live = read('App/CheinDataL15AccountProfileLive.swift')

    def test_only_a_save_that_is_not_there_keeps_the_photos(self):
        send = body(self.live, 'private func sendProfile(')
        self.assertIn('load(resendsPhotos: true)', send)
        self.assertIn('messageKey != "profile.edit.saveFailed" {\n                retireMedia()', send)
        self.assertLess(send.index('load(resendsPhotos: true)'), send.index('saveWithPhotos('))

    def test_a_read_that_shows_the_save_ends_the_wait_of_its_photos(self):
        # The page showed them as waiting, and each 保存 was refused: they belong to the profile before the save.
        load = body(self.live, 'private func readProfile(')
        self.assertLess(load.index('let open: Bool = coordinator.isLocked'), load.index('await coordinator.load()'))
        self.assertIn('if open, !coordinator.isLocked, coordinator.messageKey != "profile.edit.saveFailed" {', load)
        self.assertLess(load.index('retireMedia()'), load.index('guard fresh, let snapshot'))

    def test_photos_of_another_profile_are_given_up_and_said_so(self):
        send = body(self.live, 'private func sendProfile(')
        self.assertIn('retireMedia()\n                return .notSent', send)
        fits = body(self.live, 'private static func stillFits(')
        self.assertIn('$0.receipt.target.snapshotHash == profile', fits)
        self.assertIn('casePictureSubset?.matches(source: snapshot.casePics) != false', fits)


if __name__ == '__main__':
    unittest.main()
