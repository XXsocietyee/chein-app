"""allin4-report-1226: a refused square report can be sent again, and its sentence reaches the page.
Offline source checks only; the behaviour is covered by SquareReportRefusalReleaseTests (Swift)."""
from pathlib import Path
import unittest
R = Path(__file__).resolve().parents[2]
def read(p): return (R / p).read_text()

class U3AllIn4Report1226(unittest.TestCase):
    def test_service_keeps_the_refusal_fields_of_the_write_only(self):
        source = read('Core/SquareReportService.swift')
        self.assertIn('catch SquareReportFailure.rejected(let code) { throw SquareReportSubmitRefusal(code: code, data: data) }', source)
        for token in ['body?["errorCode"].string', 'body?["retryable"].bool == true', 'body?["msg"].string',
                      'errorCode != "INTERNAL_ERROR" && errorCode != "UPSTREAM_UNAVAILABLE"']:
            self.assertIn(token, source)
        # A missing answer and a non-2xx answer stay unknown, as before.
        self.assertIn('catch { throw SquareReportFailure.unknown }', source)
        self.assertIn('throw mutation ? SquareReportFailure.unknown : .malformed', source)

    def test_release_needs_the_exact_request_read_and_frees_only_that_request(self):
        source = read('Core/SquareReportCoordinator.swift')
        settle = source[source.index('func submitSettlingRefusal'):source.index('public func recover(')]
        order = ['guard refusal.settlable else { throw SquareReportFailure.unknown }', 'service.original(intent',
                 'try check(identity, access: access)', '} catch { throw SquareReportFailure.unknown }',
                 'if let stored { return stored }', 'caseStore.releaseOriginal(intent', 'journal.remove(target.lockKey',
                 'SocialActionRefusal(serverMessage: refusal.message)?.sentence', 'throw SquareReportFailure.rejected(refusal.code)']
        positions = [settle.index(token) for token in order]
        self.assertEqual(positions, sorted(positions))
        self.assertLess(source.index('caseStore.reserveOriginal(review)'), source.index('submitSettlingRefusal(review'))
        store = read('Core/SquareReportCaseStore.swift')
        self.assertIn('guard try original(target: target, identity: identity) == intent else { throw SquareReportFailure.unknown }', store)

    def test_report_sheet_shows_the_sentence_only_on_a_chinese_page_and_offers_the_reasons_again(self):
        view = read('App/SquareReportView.swift')
        self.assertIn('context.coordinator.refusal(target: target, identity: review.snapshot.identity)', view)
        self.assertIn('ChannelCopy.isChinese(locale)', view)
        self.assertIn('!context.coordinator.isLocked(target: target, identity: review.snapshot.identity)', view)
        self.assertNotIn('"网络异常，请重试", "Network error. Please try again.")\n        case .rejected', view)
        self.assertIn('"举报结果未确认"', view)

if __name__ == '__main__':
    unittest.main()
