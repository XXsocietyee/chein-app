"""ui-3, thirteenth group, area themes (ui/u3-allin13-themes-1226).

1. template-detail 举报 (mini-program templatedetail.js reportTemplate, `POST api/template/report`): a live library
   template offers 举报 only with the app's report sheet behind it (`L17TemplateReportData`); it never confirms a
   report the page did not send, and my own template has none.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / 'CheinUI/Sources'


def code(rel):
    """The file without its comment lines."""
    lines = (SRC / rel).read_text(encoding='utf-8').splitlines()
    return '\n'.join(line for line in lines if not line.lstrip().startswith('//'))


def block(source, start):
    """From `start` to the end of its block, by indentation."""
    at = source.index(start)
    indent = re.match(r' *', source[source.rfind('\n', 0, at) + 1:]).group(0)
    return source[at:source.index(f'\n{indent}}}', at)]


class TemplateReport(unittest.TestCase):
    def setUp(self):
        self.data = code('L17Topics/L17TopicsData.swift')
        self.game = block(code('L17Topics/Templates.swift'), 'struct L17TemplateDetail: View {')

    def test_the_report_hook_is_a_separate_protocol_the_live_lane_may_adopt(self):
        proto = block(self.data, '@MainActor public protocol L17TemplateReportData: AnyObject {')
        self.assertIn('func l17TemplateReportPage(id: Int, title: String) -> AnyView?', proto)
        self.assertIn('static var provider: L17TemplateReportData? { L17Live.provider as? L17TemplateReportData }', self.data)

    def test_live_report_row_only_for_a_library_template_with_the_sheet(self):
        offered = block(self.data, 'static func offered(live: Bool, libraryID: String?, mine: Bool, hasProvider: Bool) -> Bool {')
        self.assertIn('guard live, !mine, hasProvider, let libraryID, let id = Int(libraryID), id > 0 else { return false }', offered)
        self.assertIn('mine: mine || ownTemplateID != nil', self.game)
        rows = block(self.game, 'private var liveMoreRows: [L17MenuItem] {')
        self.assertIn('if reportOffered {', rows)
        self.assertIn('id: signedOut ? "tpl-login" : "tpl-report"', rows)

    def test_live_report_opens_the_app_sheet_and_never_says_sent_itself(self):
        report = block(self.game, 'private func report() {')
        live = report[report.index('if L17Live.isLive {'):]
        self.assertIn('guard reportPage == nil, reportOffered', live)
        self.assertIn('reportPage = L17TemplateReportPage(id: id, page: page)', live)
        self.assertNotIn('已提交举报', live)
        self.assertIn('.sheet(item: $reportPage) { $0.page }', self.game)

    def test_more_button_drawn_for_share_or_report_only(self):
        self.assertIn('} else if reportOffered {\n                L17IconButton(name: "ellipsis"', self.game)
        self.assertIn('private var hasNavRight: Bool { mine || !L17Live.isLive || showsShare || reportOffered }', self.game)


if __name__ == '__main__':
    unittest.main()
