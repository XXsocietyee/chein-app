import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def body_between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


class TemplateCopyDraftSender(unittest.TestCase):
    """GATE E2: 复制为新模板 sent `POST api/template/draft` over the general transport, which refuses it in Release."""

    def setUp(self):
        self.src = read("App/CheinDataL17TopicsLive.swift")
        self.copy = body_between(self.src, "func l17CopyTemplate(id: Int)", "func l17Theme(id: Int)")

    def test_the_draft_goes_through_the_template_write_sender(self):
        self.assertIn("templateAuthoringOriginalSubmitApproval(context)", self.copy)
        self.assertIn("makeL18TemplateWriteSend(context: context, approval: approval,", self.copy)
        self.assertIn("path: TemplateAdoptionService.templateDraftPath", self.copy)
        self.assertNotIn("session.playerCapabilityClient()", self.copy)

    def test_without_the_sender_nothing_is_sent(self):
        guard = body_between(self.copy, "guard let session", "let transport")
        self.assertIn("else { return .sourceUnavailable }", guard)

    def test_only_the_draft_path_reaches_the_sender(self):
        transport = body_between(self.src, "struct L17TemplateCopyTransport: HTTPTransport {", "enum L17TemplateCopy {")
        self.assertIn('if path.hasSuffix("/" + draftPath) {', transport)
        self.assertIn("return try await draftSend(request)", transport)
        self.assertIn("return try await reads.send(request)", transport)


class OwnTemplateOneWriteAtATime(unittest.TestCase):
    """LATE L17-3: while 下架 / 删除 / a copy of my own template runs, ⋯ and 重新上架 opened again and their confirm did nothing."""

    def setUp(self):
        self.src = read("CheinUI/Sources/L17Topics/Templates.swift")

    def test_busy_covers_writes_and_copies(self):
        self.assertIn("private var ownBusy: Bool { ownWriting || copying }", self.src)
        copy = body_between(self.src, "private func copyOwn() {", "nonisolated static func copyFailure")
        self.assertIn("guard !ownBusy,", copy)
        write = body_between(self.src, "private func ownWrite(", "private var effectiveSize")
        self.assertIn("guard !ownBusy,", write)
        self.assertIn("defer { ownWriting = false }", write)

    def test_the_menu_and_the_relist_link_wait(self):
        nav = body_between(self.src, "private var navRight: some View {", "} else {")
        self.assertIn(".cheinMenuSource()", nav)
        self.assertIn(".disabled(ownBusy)", nav)
        status = body_between(self.src, "private var statusLine: some View {", 'session.pageState == "rejected"')
        self.assertIn(".disabled(ownBusy)", status)


if __name__ == "__main__":
    unittest.main()
