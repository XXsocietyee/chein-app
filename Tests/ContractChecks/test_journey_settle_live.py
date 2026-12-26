"""batch 28: journey-settle on live data. The native page is a thin view of the older settle model: no new call,
no offer for passes, the share link only from the tap into the share sheet, the link's run ids as digits only.
Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ADAPTER = 'App/CheinDataL05JourneySettleLive.swift'
INTAKE = 'App/NativeSessionLinkIntake.swift'
DATA = 'CheinUI/Sources/L05Journey/L05JourneySettleData.swift'
PAGE = 'CheinUI/Sources/L05Journey/JourneySettleLive.swift'
FLOW = 'CheinUI/Sources/L05Journey/Flow.swift'
SAMPLE = 'CheinUI/Sources/L05Journey/L05JourneyLiveSample.swift'
LOG = re.compile(r'\b(print|debugPrint|NSLog|os_log|dump)\s*\(|\bLogger\b|\.(log|debug|info|notice|error|fault|trace)\s*\(')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(path):
    """Source without comments, so a note may name what the code must not do."""
    text = re.sub(r'/\*.*?\*/', '', read(path), flags=re.S)
    return '\n'.join(line.split('//', 1)[0] for line in text.splitlines())


class JourneySettleLiveTests(unittest.TestCase):
    def test_the_adapter_wraps_the_old_model_and_adds_no_call(self):
        adapter = code(ADAPTER)
        self.assertIn('PlayerJourneySettleModel(scope: Self.scope(ask), source: source, token:', adapter)
        for call in ('source.report(', 'source.rate(', 'source.choices(', 'source.topicInfo(', 'URLRequest', 'URLSession',
                     'transport', 'PlayerJourneyShare.'):
            self.assertNotIn(call, adapter, call)
        # No pass reader: the model never reads a 完局优惠卡 (iOS 1.0 sells no passes).
        self.assertNotIn('passReader', adapter)
        self.assertNotIn('finishOffer', adapter)
        self.assertNotIn('finishOffer', code(PAGE))

    def test_a_rating_is_sent_only_from_the_tap_and_once(self):
        adapter = code(ADAPTER)
        submit = adapter.split('func l05Submit(_ review: L05SettleReview) {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('model.rate != .busy', submit)
        self.assertIn('review.missing == nil', submit)
        self.assertEqual(adapter.count('model.submitRating('), 1)
        page = code(PAGE)
        self.assertEqual(page.count('run?.l05Submit('), 1)
        tap = page.split('private func submit() {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('if rate == .thanks', tap)
        self.assertIn('if rate == .busy { return }', tap)

    def test_the_share_link_goes_only_into_the_share_sheet(self):
        page = code(PAGE)
        self.assertEqual(page.count('l05IssueShareLink()'), 1)
        uses = [m.start() for m in re.finditer(r'\bissued\b', page)]
        self.assertTrue(uses)
        # Set from the tap, handed to the sheet, emptied when the sheet goes. Never into a link, a page or a toast.
        self.assertIn('issued = link', page)
        self.assertIn('L05SettleShareTargets(name: name, link: issued, image: rendered(content))', page)
        self.assertIn('.onDisappear { issued = nil }', page)
        for bad in ('l05.open(issued', 'l05.swap(issued', 'toast = issued', 'Text(issued', 'CheinCopy(zh: issued'):
            self.assertNotIn(bad, page, bad)
        for path in (ADAPTER, DATA, PAGE):
            # `case .error(let message)` is the old model's rate state, not a log call.
            self.assertIsNone(LOG.search(code(path).replace('case .error(', 'case .fail(')), path)
            self.assertNotRegex(code(path), r'"(token|ref|t|k)"', path)

    def test_the_link_opens_the_page_with_digit_ids_only(self):
        adapter = code(ADAPTER)
        request = adapter.split('static func request(for link: MiniProgramPageLink) -> CheinOpenRequest? {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('link.query["pub"] != "1"', request)
        self.assertIn('MPParityRoute(miniProgramPath: link.page, query: link.query)', request)
        self.assertIn('params = JourneySettleAsk.params(params)', request)
        self.assertEqual(re.findall(r'CheinOpenRequest\([^)]*\)', request), ['CheinOpenRequest(page: "journey-settle", params: params)'])
        data = code(DATA)
        self.assertIn('paramKeys = ["activityId", "topicId", "runId", "teamId"]', data)
        self.assertIn('JourneyReportAsk.isID($0.value)', data)
        flow = code(FLOW)
        self.assertIn('case "journey-settle": JourneySettleAsk.params(link)', flow)
        self.assertIn('JourneySettleLivePage(provider: settle, ask: JourneySettleAsk.from(params)', flow)
        self.assertIn('L05JourneySettleLive.accountChanged(from: old, to: new, held: session.expiredPages.isHeld)', code(INTAKE))

    def test_the_ways_in_are_switched(self):
        flow = code(FLOW)
        self.assertIn('if id == "journey-settle" && CheinData.resolve(L05JourneySettleData.self) != nil { return .local }', flow)
        intake = code(INTAKE)
        branch = intake.split('let request = L05JourneySettleLive.request(for: link)', 1)[1].split('} else if', 1)[0]
        self.assertIn('open = request', branch)
        report = code('CheinUI/Sources/L05Journey/JourneyReport.swift')
        self.assertIn('l05.open(CheinLink.to(settle))', report)
        self.assertIn('report.finished, !report.inProgress', report)
        root = code('CheinUI/Sources/CheinApp/CheinAppRoot.swift')
        self.assertIn('case .journey where id == "journey-settle": AnyView(L05JourneyFlow(pageID: id, state: state, params: params))', root)

    def test_review_1224(self):
        page = code(PAGE)
        # A failed refresh keeps the rows and says so once; a gone sign-in reads the run again.
        self.assertIn('rank.phase == .loading || rank.phase == .failed', page)
        self.assertIn('刷新失败，请重试', page)
        refresh = code(ADAPTER).split('func l05RefreshRank() async -> L05SettleRefresh {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('guard signedIn() else { return .signedOut }', refresh)
        # The draft is cleared only by a new epoch, never by a read again.
        again = page.split('.onChange(of: provider.l05SettleReadAgain)', 1)[1].split('\n', 1)[0]
        self.assertIn('reload()', again)
        self.assertNotIn('clearDraft', again)
        # 提交 is off while the run cannot be rated, here and on the sample page.
        self.assertIn('.disabled(Self.submitBlocked(rate))', page)
        self.assertIn('.disabled(state == "rate-blocked")', code('CheinUI/Sources/L05Journey/JourneySettle.swift'))
        # 分享 is busy while the link is issued, and the sheet opens only for the run and step it was asked on.
        self.assertIn('busy: issuing) { share() }', page)
        self.assertIn('guard Self.shareStillWanted(', page)
        # No endless loading when the run cannot be opened.
        self.assertIn('return openedEpoch == nil ? .loading : .unavailable', page)
        # English: results, never a checkout; place endings.
        for path in (PAGE, 'CheinUI/Sources/L05Journey/JourneySettle.swift', 'CheinUI/Sources/L05Journey/JourneyReport.swift'):
            body = code(path)
            self.assertNotIn('en: "Checkout"', body, path)
            self.assertNotIn('en: "th"', body, path)
            self.assertNotIn('en: "Settle"', body, path)

    def test_review_1224_second(self):
        page = code(PAGE)
        # A cancelled pull says nothing.
        self.assertIn('guard Self.refreshSpeaks(answer, cancelled: Task.isCancelled)', page)
        self.assertIn('case cancelled', code(DATA))
        # The cover counts as read only once the picture is in.
        cover = page.split('private func loadCover() async {', 1)[1].split('\n    }', 1)[0]
        self.assertLess(cover.index('cover = Image(uiImage: image)'), cover.rindex('coverFor = key'))
        # A read again closes an open share sheet first.
        self.assertIn('closeShare()', page.split('private func reload() {', 1)[1].split('\n    }', 1)[0])
        self.assertEqual(page.count('closeShare()'), 3)  # reload, the sign-in sheet, and its definition
        # The story card always has its line.
        self.assertIn('L05Text(copy: Self.storyText(content)', page)

    def test_a_build_without_the_read_offers_no_retry(self):
        self.assertIn('var l05ReadsRuns: Bool { journeySource() != nil }', code(ADAPTER))
        box = code('CheinUI/Sources/L05Journey/Chrome.swift').split('struct L05Unavailable: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('此页面暂不可用', box)
        self.assertNotIn('action', box)
        for path in (PAGE, 'CheinUI/Sources/L05Journey/JourneySeatsLive.swift', 'CheinUI/Sources/L05Journey/JourneyPromo.swift',
                     'CheinUI/Sources/L05Journey/JourneyXmas.swift'):
            self.assertIn('L05Unavailable()', code(path), path)
        # The report and the earnings say it before they ask for a sign-in.
        report = code('CheinUI/Sources/L05Journey/JourneyReport.swift').split('private func loadLive() async {', 1)[1].split('\n    }', 1)[0]
        self.assertLess(report.index('L05JourneyLive.runsClosed'), report.index('provider.journeyReportAccount else {'))
        promo = code('CheinUI/Sources/L05Journey/JourneyPromo.swift').split('private func load() async {', 1)[1].split('\n    }', 1)[0]
        self.assertLess(promo.index('L05JourneyLive.runsClosed'), promo.index('l05IsSignedIn'))

    def test_an_unfinished_run_is_read_again(self):
        page = code(PAGE)
        self.assertIn('L05SettleRankRefresh(on: Self.waitsForResult(live)) { await refreshResult() }', page)
        back = page.split('.onChange(of: scenePhase)', 1)[1].split('\n        }', 1)[0]
        self.assertIn('if live == .notFinished { Task { await refreshResult() } }', back)
        # A read again that fails keeps the page and says so once; it never becomes the error page.
        self.assertIn('return Self.shown(run.l05Live, unfinished: unfinished)', page)
        again = page.split('private func refreshResult() async {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('刷新失败，请重试', again)
        self.assertLess(again.index('!Task.isCancelled, unfinished'), again.index('刷新失败'))
        self.assertIn('unfinished = false', page.split('private func open(epoch: Int) {', 1)[1].split('\n    }', 1)[0])
        # Never a second read beside one on its way.
        pull = page.split('private func refreshResult() async {', 1)[1].split('\n    }', 1)[0]
        # Also after a pull that failed: the page still shows 这一局还没结束 and can be pulled once more.
        self.assertIn('if run.l05Live != .loading { run.l05Load() }', pull)

    def test_pull_to_refresh_only_on_the_board_and_an_unfinished_run(self):
        page = code(PAGE)
        self.assertEqual(page.count('.refreshable'), 1)
        self.assertIn('L05SettleRankRefresh(on: step == .rank)', page)

    def test_the_pictures_are_debug_only(self):
        sample = read(SAMPLE).strip()
        self.assertTrue(sample.startswith('#if DEBUG'))
        self.assertTrue(sample.endswith('#endif'))
        self.assertIn('L05SettleLiveSampleData(state: state)', sample)
        states = set(read('CheinUI/Sources/L05Journey/host-states.txt').split())
        for state in ('live', 'live-rank', 'live-share', 'live-rate-failed', 'live-signed-out'):
            self.assertIn('journey-settle@' + state, states)

    def test_a_refused_photo_access_names_settings(self):
        page = code(PAGE)
        self.assertIn(': CheinPhotoSave.denied', page)
        self.assertNotIn('保存失败，请重试', page)

    def test_largest_text_stays_in_the_tabs_and_the_story_card(self):
        kit = code('CheinUI/Sources/L05Journey/ReportSettleKit.swift')
        tabs = kit.split('struct L05RptTabs: View {', 1)[1].split('\n}\n', 1)[0]
        # The kit's segmented control: at the largest text whole labels, scrolling sideways when they do not fit.
        self.assertIn('CheinPaperSegmented(titles.map { $0.text(lang) }, selection: $index)', tabs)
        control = code('CheinUI/Sources/CheinDesign/CheinPaper.swift').split('public struct CheinPaperSegmented: View {', 1)[1]
        self.assertIn('ViewThatFits(in: .horizontal)', control.split('\n}\n', 1)[0])
        ticket = code(PAGE).split('private var postTicket: some View {', 1)[1].split('static func storyText', 1)[0]
        self.assertIn('.dynamicTypeSize(...DynamicTypeSize.accessibility1)', ticket)
        story = code(PAGE).split('private var storyTicket: some View {', 1)[1]
        self.assertIn('.dynamicTypeSize(...DynamicTypeSize.accessibility1)', story)

    def test_the_stub_row_has_a_tile_without_a_cover(self):
        page = read(PAGE)
        self.assertIn('L05RptPaperRow(lead: .icon("ticket"), title: CheinCopy(zh: "纪念票根"', page)


if __name__ == '__main__':
    unittest.main()
