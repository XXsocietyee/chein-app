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

    def test_an_uploaded_photo_that_was_not_used_frees_the_next(self):
        close = body(self.flow, 'public func close()')
        self.assertIn('if state != .staged, let receipt {', close)
        self.assertLess(close.index('phase: .rejected'), close.index('receipt = nil'))
        self.assertIn('case (.acknowledged, .rejected), (.stageReserved, .rejected): permitted = true', self.journal)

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


class ParticipantLock(unittest.TestCase):
    live = read('App/CheinDataL15AccountProfileLive.swift')
    form = read('App/ParticipantFormView.swift')

    def test_a_lost_answer_is_read_before_the_next_write(self):
        settle = body(self.live, 'private func settleLostWrite(')
        self.assertIn('await coordinator.readBackUncertainOutcome()', settle)
        for name, write in (('sendParticipant', 'participantWrite(.save(draft)'), ('sendDelete', 'participantWrite(.delete(id: id)')):
            with self.subTest(name):
                send = body(self.live, f'private func {name}(')
                self.assertLess(send.index('await settleLostWrite(coordinator)'), send.index(write))
                # Another account may have signed in during the read.
                self.assertIn('guard coordinator.identity == owner else { return .signedOut }', send)
        self.assertIn('self.sendDelete(id: value)', body(self.live, 'func deleteParticipant('))

    def test_a_write_that_arrived_is_not_sent_again(self):
        write = body(self.live, 'private func participantWrite(')
        self.assertLess(write.index('if settled, coordinator.readShows(mutation) { return .done }'), write.index('coordinator.prepare('))

    def test_a_failed_detail_read_never_says_not_sent_under_the_lock(self):
        send = body(self.live, 'private func sendParticipant(')
        self.assertIn('if case .outcomeUnknown = coordinator.state { return .unknown }\n                return .notSent', send)

    def test_a_form_opened_under_the_lock_loads_after_the_read(self):
        self.assertIn('if !loaded, !showsOwnedUnknown, reader.isConfigured, coordinator.isConfigured { await load(); return }', body(self.form, '    func readBack() async {'))
        view = body(self.form, 'private func readBack() async {')
        self.assertIn('await loadBoundPhone()', view)
        self.assertEqual(self.form.count('Task { await readBack() }'), 2)


class SameNameAndPhone(unittest.TestCase):
    core = read('Core/ParticipantCoordinator.swift')

    def test_a_list_row_never_proves_a_new_participant(self):
        landed = body(self.core, 'private static func landed(')
        self.assertIn('case (.save(let draft), .list(let rows)): return rows.contains { shows(draft, $0) } ? .unproven : .no', landed)
        settle = body(self.core, 'private func settle(')
        self.assertIn('case .unproven: next = .idle; records[account]?.mayExist = true', settle)

    def test_the_first_request_id_is_kept_for_the_same_content(self):
        self.assertIn('case .idle, .succeeded, .notSent, .rejected: return record', body(self.core, 'private func repeatedWrite('))
        self.assertIn('if nextState == .succeeded || !completed.mayExist { records[account]?.mutation = nil }', self.core)
        self.assertIn('records[confirmation.identity.accountID]?.state = before', body(self.core, 'public func cancelConfirmation('))


if __name__ == '__main__':
    unittest.main()
