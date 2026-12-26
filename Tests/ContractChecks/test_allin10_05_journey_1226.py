"""allin10-05 (12-26): report, settle and boards of L05Journey against the mini-program. Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LANE = 'CheinUI/Sources/L05Journey/'
REPORT = LANE + 'JourneyReport.swift'
REPORT_LIVE = 'App/CheinDataL05JourneyLive.swift'


def code(path):
    text = re.sub(r'/\*.*?\*/', '', (ROOT / path).read_text(encoding='utf-8'), flags=re.S)
    return '\n'.join(line if '://' in line else line.split('//', 1)[0] for line in text.splitlines())


def body(text, head):
    """From `head` to the end of that member (four spaces and a brace)."""
    return text.split(head, 1)[1].split('\n    }\n', 1)[0]


class RefusedRunTests(unittest.TestCase):
    def test_the_servers_reason_reaches_the_page(self):
        self.assertIn('case .denied(let reason):\n            return .failed(message: JourneyReportFailure.refused(reason))',
                      code(REPORT_LIVE))
        page = code(REPORT)
        self.assertIn('live.refusal = JourneyReportFailure.refusal(message)', body(page, 'private func loadLive() async {'))
        self.assertIn('title: Self.refusalCopy(live.refusal)', page)

    def test_a_code_never_travels(self):
        refused = body(code(LANE + 'JourneyReportData.swift'), 'public static func refused(_ sentence: String?) -> String {')
        self.assertIn('L05ServerLine.chinese(sentence)', refused)


class StopPhotoTests(unittest.TestCase):
    def test_the_viewer_swipes_through_every_photo_of_the_run(self):
        page = code(REPORT)
        viewer = body(page, 'private var photoViewer: some View {')
        self.assertIn('JourneyReportPhotoPager(photos: JourneyReportLiveMapping.photos(report), start: live.photo ?? 0)', viewer)
        pager = page.split('private struct JourneyReportPhotoPager: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('TabView(selection: $shown)', pager)
        self.assertIn('.tag(photo.id)', pager)
        self.assertIn('tabViewStyle(.page(indexDisplayMode: .never))', page)


if __name__ == '__main__':
    unittest.main()
