"""locks-1226: source checks for the lock repairs; Swift execution is ui-3's gate."""
import pathlib, unittest
ROOT = pathlib.Path(__file__).resolve().parents[2]


class LocksAllIn1226(unittest.TestCase):
    def read(self, p): return (ROOT / p).read_text()

    def test_refused_member_action_frees_lock_only_with_proof(self):
        value = self.read('Core/SocialMemberActionFactory.swift')
        refused = value.index('if SocialActionRefusal.isRefusal(error) {')
        unknown = value.index('// Even a server error can follow a committed side effect.')
        self.assertLess(refused, unknown)
        block = value[refused:unknown]
        self.assertIn('guard unchanged, (try? journal.clear(record)) != nil else { throw SocialActionWriteFailure.outcomeUnknown }', block)
        self.assertIn('throw error', block)
        proof = value[value.index('private func refusalChangedNothing'):]
        self.assertIn('return fresh.isFollowed == before', proof)
        self.assertIn('guard let before else { return false }', proof)
        # The success path keeps its read-back and its durable unknown.
        self.assertIn('guard fresh.isFollowed == !before else { throw SocialActionBlock.changed }', value)

    def test_refusal_keeps_the_server_sentence(self):
        contracts = self.read('Core/SocialActionContracts.swift')
        self.assertIn('public struct SocialActionRefusal: Error, Equatable', contracts)
        self.assertIn('text.count <= 80', contracts)
        self.assertIn('!lower.contains("exception"), !lower.contains("error")', contracts)
        self.assertIn('throw SocialActionRefusal.failure(envelope["msg"].text)', self.read('Core/SocialActionService.swift'))
        community = self.read('Core/SquareCommunityActionAccess.swift')
        self.assertIn('throw SocialActionRefusal.failure(root["msg"] as? String)', community)
        self.assertIn('if status == 401 { throw SocialActionWriteFailure.rejected }', community)
        coordinator = self.read('Core/SocialActionCoordinator.swift')
        self.assertIn('catch let refusal as SocialActionRefusal { outcome = .rejected; sentence = refusal.sentence }', coordinator)
        self.assertIn('public func refusal(target: SocialActionTarget, generation: SquareContentGeneration? = nil) -> String?', coordinator)

    def test_refused_message_report_is_rejected_not_unknown(self):
        value = self.read('Core/IMConversationSafety.swift')
        self.assertIn('[400, 401, 403, 404].contains(code) || Self.refusalStoresNothing(action)', value)
        helper = value[value.index('static func refusalStoresNothing'):]
        self.assertIn('case .report, .reportWithReason: return true', helper)
        self.assertIn('case .hide, .block, .unblock: return false', helper)
        # No answer (an HTTP status) still stays unknown.
        self.assertIn('failure.httpStatus == nil', value)

    def test_swift_tests_name_each_repaired_case(self):
        tests = self.read('Tests/CoreTests/SocialMemberActionFactoryTests.swift')
        for name in ['testRefusedFollowWithUnchangedReadbackFreesLockForANewReview',
                     'testRefusedFollowWithChangedReadbackStaysUnknown',
                     'testRefusedStartChatFreesLockWithoutConversationRead']:
            self.assertIn('func %s()' % name, tests)
        self.assertIn('func testRefusedReportWithCode500IsRejectedAndFreesTheConversation()',
                      self.read('Tests/CoreTests/IMConversationSafetyTests.swift'))
        self.assertIn('func testRefusalKeepsTheServerSentenceUntilTheNextAnswer()',
                      self.read('Tests/CoreTests/SquareCommunityActionAccessTests.swift'))


if __name__ == '__main__':
    unittest.main()
