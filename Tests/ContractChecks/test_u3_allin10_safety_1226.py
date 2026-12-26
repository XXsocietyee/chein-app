"""u3 all-in 10, area safety (12-26): block and report results without an answer.

1. A block or unblock without an answer (HTTP 5xx, a body without a code, a timeout) is "not confirmed", never
   提交失败; a refusal keeps the server's sentence on the Chinese page only. Old menu, review footer and the block
   confirm of the old square detail all go through `UGCBlockFailure.send`.
2. The old report sheet: no answer is "not confirmed" and keeps its requestId; a refused report shows the server's
   sentence only when it is a readable Chinese one on the Chinese page.
3. square (L02): the sample 已拉黑 only where samples are allowed, as the report beside it.
"""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
COMPONENTS = "App/UGCSafetyComponents.swift"
DETAIL = "App/SquareDetailView.swift"
SQUARE = "CheinUI/Sources/L02Discover/Square.swift"


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def code_only(text: str) -> str:
    return re.sub(r"//[^\n]*", "", text)


def body(source: str, start: str, end: str) -> str:
    begin = source.index(start)
    return source[begin:source.index(end, begin + len(start))]


class BlockWithoutAnAnswer(unittest.TestCase):
    def test_send_maps_no_answer_to_unconfirmed_and_keeps_the_refusal_sentence(self) -> None:
        send = code_only(body(read(COMPONENTS), "static func send(", "private struct UGCBlockFailureAlert"))
        self.assertIn("catch UGCContentSafetyError.serverRejected(let message)", send)
        self.assertIn("SocialActionRefusal(serverMessage: message)?.sentence", send)
        self.assertIn("unconfirmed: isUnconfirmed(error)", send)

    def test_unconfirmed_covers_not_confirmed_and_a_lost_answer_only(self) -> None:
        check = code_only(body(read(COMPONENTS), "static func isUnconfirmed(", "@MainActor"))
        self.assertIn("== .notConfirmed", check)
        self.assertIn(".timedOut", check)
        self.assertIn(".networkConnectionLost", check)
        self.assertNotIn(".notConnectedToInternet", check)

    def test_alert_says_not_confirmed_and_shows_the_sentence_on_the_chinese_page_only(self) -> None:
        source = read(COMPONENTS)
        failure = code_only(body(source, "struct UGCBlockFailure: Equatable", "static func isUnconfirmed("))
        self.assertIn('"暂时无法确认结果"', failure)
        self.assertIn("ChannelCopy.isChinese(locale)", failure)
        alert = code_only(body(source, "private struct UGCBlockFailureAlert", "extension View"))
        self.assertIn("failure?.unconfirmedTitle(locale: locale)", alert)
        self.assertIn("shown.line(locale: locale)", alert)

    def test_old_square_detail_block_no_longer_calls_every_error_submit_failed(self) -> None:
        source = code_only(read(DETAIL))
        self.assertNotIn("blockFailureKey", source)
        self.assertIn("blockFailure = await UGCBlockFailure.send(unblock: false, safety: ugcSafety", source)
        title = body(source, "private var blockFailureTitle: String", "var body: some View")
        self.assertIn("failure.unconfirmedTitle(locale: locale)", title)
        self.assertIn("failure.line(locale: locale)", title)


class ReportSheetWithoutAnAnswer(unittest.TestCase):
    def submit(self) -> str:
        source = read(COMPONENTS)
        return code_only(body(source, "    private func submit() async {", "/// Reusable toolbar or inline `Menu`"))

    def test_no_answer_is_not_confirmed_and_keeps_the_request_id(self) -> None:
        submit = self.submit()
        tail = submit[submit.index("} catch {"):]
        self.assertIn("UGCBlockFailure.isUnconfirmed(error)", tail)
        self.assertIn("暂时无法确认提交结果", tail)
        self.assertNotIn("reportRequestID =", tail)

    def test_refusal_sentence_only_readable_and_on_the_chinese_page(self) -> None:
        submit = self.submit()
        refused = body(submit, "catch UGCContentSafetyError.serverRejected(let msg)", "} catch {")
        self.assertIn("SocialActionRefusal(serverMessage: msg)?.sentence", refused)
        self.assertIn("ChannelCopy.isChinese(locale)", refused)
        self.assertNotIn("serverErrorMessage = msg", refused)


class SquareSampleBlock(unittest.TestCase):
    def test_sample_block_success_needs_samples(self) -> None:
        block = code_only(body(read(SQUARE), "private func blockAuthor()", "// MARK: Reply"))
        guard = block.index("!CheinData.samplesAllowed")
        claim = block.index('"已拉黑 \\(author.zh)"')
        self.assertLess(guard, claim)


if __name__ == "__main__":
    unittest.main()
