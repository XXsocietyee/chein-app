"""ui-3, thirteenth group, area themes (ui/u3-allin13-themes-1226).

1. template-detail 举报 (mini-program templatedetail.js reportTemplate, `POST api/template/report`): a live library
   template offers 举报 only with the app's report sheet behind it (`L17TemplateReportData`); it never confirms a
   report the page did not send, and my own template has none.
2. my-templates 删除 of my own live template (mini-program myproject onConfirmDeleteTemplate, `api/template/delete`):
   one write per tap through the project writer; a server "done" or a re-read decides done / refused / not confirmed.
3. template-detail 下架 / 重新上架 / 删除 of my own template: no raw server text on the English page, no "not
   available yet" line; the rows are drawn only with the writer, and a re-read decides the result.
4. English: a live template's player count ("1-4人") reads "1-4 players" on the English page.
5. Purchase sheet at the largest text: refund rule and party size stack instead of three squeezed columns.
6. template-detail 适用场景 / 所需物料 chips (`L17Flow`): never wider than the row; at the largest text they wrap.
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


class MyTemplatesLiveDelete(unittest.TestCase):
    def setUp(self):
        self.page = block(code('L17Topics/MyTemplates.swift'), 'struct L17MyTemplates: View {')

    def test_live_rows_offer_delete_only_with_the_writer(self):
        self.assertIn('if !row.live || (row.serverID != nil && L17Live.projectWrites && liveDeleting == nil) {', self.page)

    def test_one_write_and_the_reread_decides(self):
        live = block(self.page, 'private func deleteLive(_ row: L17MyTplRow) {')
        self.assertIn('guard liveDeleting == nil, let id = row.serverID, let provider else { return }', live)
        self.assertIn('guard provider.l17SignedIn else {', live)
        self.assertEqual(live.count('l17ProjectAction('), 1)
        self.assertIn('.deleteTemplate(id: id)', live)
        self.assertIn('reread = L17ProjWrite.check(rows, prefix: prefix, laneID: row.id)', live)
        self.assertIn('session.report(L17ProjWrite.verdict(result, reread: reread, done: L17ProjWrite.doneCopy(prefix)))', live)
        self.assertNotIn('已删除', live)

    def test_sample_delete_unchanged_and_live_goes_to_the_server(self):
        delete = block(self.page, 'private func delete(_ target: L17MyTplTarget) {')
        self.assertIn('if target.row.live {\n            deleteLive(target.row)\n            return\n        }', delete)


class OwnTemplateWrites(unittest.TestCase):
    def setUp(self):
        self.game = block(code('L17Topics/Templates.swift'), 'struct L17TemplateDetail: View {')

    def test_no_raw_server_text_and_no_not_available_line(self):
        write = block(self.game, 'private func ownWrite(_ action: L17LiveProjectAction, done: CheinCopy, then: @escaping () -> Void) {')
        self.assertNotIn('暂不支持', write)
        self.assertNotIn("isn't available yet", write)
        self.assertNotIn('message.isEmpty ? "Couldn\'t finish. Please try again" : message', write)
        self.assertIn('session.report(L17ProjWrite.verdict(result, reread: reread, done: done))', write)
        self.assertIn('if reread == .arrived { then() }', write)

    def test_write_rows_only_with_the_writer(self):
        self.assertIn('private var ownWritesOffered: Bool { !L17Live.isLive || L17Live.projectWrites }', self.game)
        self.assertIn('ownWritesOffered ? L17MenuItem(id: "tpl-delete"', self.game)
        self.assertIn('!ownWritesOffered ? nil : L17MenuItem(id: session.pageState == "off-shelf" ? "tpl-relist"', self.game)


class EnglishAndLargestText(unittest.TestCase):
    def test_player_count_mapped_by_code(self):
        data = code('L17Topics/L17TopicsData.swift')
        self.assertIn(': people(live.players),', data)
        self.assertNotIn(': copy(live.players),', data)
        people = block(data, 'nonisolated static func people(_ raw: String) -> CheinCopy {')
        self.assertIn('return L17Copy(text, range == "1" ? "1 player" : "\\(range) players")', people)

    def test_purchase_footer_stacks_at_accessibility_sizes(self):
        sheet = (ROOT / 'App/TopicPurchaseCheckoutView.swift').read_text(encoding='utf-8')
        footer = sheet[sheet.index('if checkout.totalKnown {'):sheet.index('.accessibilityIdentifier("topicPurchase.trust")')]
        self.assertIn('let stacked: Bool = typeSize.isAccessibilitySize', footer)
        self.assertIn('AnyLayout(VStackLayout(alignment: .leading, spacing: 4))', footer)
        self.assertIn('if checkout.refund != nil && !stacked { Text(verbatim: "·").accessibilityHidden(true) }', footer)
        self.assertNotIn('HStack(spacing: 6) {', footer)


class FlowChipsFitTheRow(unittest.TestCase):
    def test_flow_caps_each_chip_at_the_row_width(self):
        flow = block(code('L17Topics/Templates.swift'), 'struct L17Flow: Layout {')
        self.assertNotIn('subview.sizeThatFits(.unspecified)\n', flow.replace('let ideal: CGSize = subview.sizeThatFits(.unspecified)\n', ''))
        self.assertIn('return subview.sizeThatFits(ProposedViewSize(width: width, height: nil))', flow)
        self.assertEqual(flow.count('measure(subview, width:'), 2)

    def test_scene_and_material_chips_wrap_at_accessibility_sizes(self):
        game = block(code('L17Topics/Templates.swift'), 'struct L17TemplateDetail: View {')
        self.assertIn('Text(scene.text(lang))\n                                    .font(.chein(.subhead, weight: .medium))\n                                    .foregroundStyle(CheinPaper.ink)\n                                    .l17OneLine()', game)
        self.assertIn('Text(item.text(lang))\n                            .font(.chein(.footnote, weight: .medium))\n                            .foregroundStyle(CheinPaper.ink)\n                            .l17OneLine()', game)


if __name__ == '__main__':
    unittest.main()
