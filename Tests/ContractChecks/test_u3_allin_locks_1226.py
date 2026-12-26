"""locks-1226: source checks for the lock repairs; Swift execution is ui-3's gate."""
import pathlib, unittest
ROOT = pathlib.Path(__file__).resolve().parents[2]


class LocksAllIn1226(unittest.TestCase):
    def read(self, p): return (ROOT / p).read_text()

    def test_refused_member_action_frees_lock_only_with_proof(self):
        value = self.read('Core/SocialMemberActionFactory.swift')
        refused = value.index('} catch SocialActionWriteFailure.rejected {')
        unknown = value.index('// Even a server error can follow a committed side effect.')
        self.assertLess(refused, unknown)
        block = value[refused:unknown]
        self.assertIn('guard unchanged, (try? journal.clear(record)) != nil else { throw SocialActionWriteFailure.outcomeUnknown }', block)
        self.assertIn('throw SocialActionWriteFailure.rejected', block)
        proof = value[value.index('private func refusalChangedNothing'):]
        self.assertIn('return fresh.isFollowed == before', proof)
        self.assertIn('guard let before else { return false }', proof)
        # The success path keeps its read-back and its durable unknown.
        self.assertIn('guard fresh.isFollowed == !before else { throw SocialActionBlock.changed }', value)

    def test_swift_tests_name_each_repaired_case(self):
        tests = self.read('Tests/CoreTests/SocialMemberActionFactoryTests.swift')
        for name in ['testRefusedFollowWithUnchangedReadbackFreesLockForANewReview',
                     'testRefusedFollowWithChangedReadbackStaysUnknown',
                     'testRefusedStartChatFreesLockWithoutConversationRead']:
            self.assertIn('func %s()' % name, tests)


if __name__ == '__main__':
    unittest.main()
