"""poi-detail parts in the kit look (std-poi-parts-1224, batch 28).

The report / block footer, the photo capture and the code scanner of the native place page are drawn by CheinUI
(`L03PlaceSafety.swift`, `L03PlaceCapture.swift`); the app hands in only the engines: the same report call
(`api/comment/report`), the same scoped uploader and stamp camera, the same `NativeQRScanner` session and camera.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L03 = ROOT / 'CheinUI/Sources/L03RoamLive'
APP = ROOT / 'App'


def code(path):
    return path.read_text(encoding='utf-8')


class PlacePartsKitLookTests(unittest.TestCase):
    def test_review_report_keeps_the_old_target(self):
        self.assertIn('case review(id: Int)', code(ROOT / 'CheinUI/Sources/CheinRoute/CheinSafety.swift'))
        self.assertIn('case .review(let id): return .comment(id: id)', code(APP / 'CheinDataSafetyLive.swift'))
        self.assertIn('return .review(id: id)', code(L03 / 'L03PlaceSafety.swift'))

    def test_place_parts_no_longer_draw_the_old_views(self):
        parts = code(APP / 'CheinDataL03PlaceDetailPartsLive.swift')
        for old in ('UGCReviewSafetyFooter(', 'ChallengePOIPhotoCapture(', 'NativeQRScanner {', 'NativeQRScanner('):
            self.assertNotIn(old, parts)
        # The blocked-author filter stays around the native row.
        self.assertIn('UGCBlockedFilterContainer(memberID: review.memberID, authorName: review.name)', parts)
        self.assertIn('L03PhotoEngineLive(uploader: uploader)', parts)
        self.assertIn('L03ScanEngineLive(session: QRScannerSession())', parts)

    def test_engines_use_the_same_calls(self):
        live = code(APP / 'CheinDataL03CaptureLive.swift')
        self.assertIn('RoamNativeStampCamera {', live)
        self.assertIn('CYPermissionSystemPrompt.precede(.camera)', live)
        self.assertIn('uploader.upload(RetainedImageUploadReview(scope: scope, selection: picture))', live)
        self.assertIn('QRScannerCamera(', live)
        self.assertIn('self.session.accept(payload, attempt: attempt)', live)
        scanner = code(APP / 'NativeQRScanner.swift')
        self.assertIn('func resume() {', scanner)
        # The old scanner view itself is unchanged for its other callers.
        self.assertIn('struct NativeQRScanner: View {', scanner)

    def test_the_page_draws_the_covers(self):
        parts = code(L03 / 'POIDetailLiveParts.swift')
        self.assertIn('L03PhotoCapturePage(engine: photoEngine', parts)
        self.assertIn('L03ScannerPage(engine: scanEngine', parts)
        self.assertIn('L03ReviewMore(review: review', parts)
        self.assertIn('L03ReviewReportSheet(target: target)', parts)

    def test_picture_states_are_debug_only_and_listed(self):
        sample = code(L03 / 'L03LiveCaptureSample.swift').strip()
        self.assertTrue(sample.startswith('#if DEBUG'))
        self.assertTrue(sample.endswith('#endif'))
        self.assertEqual(sample.count('#if DEBUG'), 1)
        hosts = code(L03 / 'host-states.txt').split()
        for state in ('live-review', 'live-report', 'live-photo', 'live-photo-failed', 'live-photo-denied',
                      'live-scan', 'live-scan-denied'):
            self.assertIn('poi-detail@' + state, hosts)
        catalog = code(L03 / 'Catalog.swift')
        debug = catalog.index('#if DEBUG')
        self.assertLess(debug, catalog.index('L03LiveCaptureSample.handles(id, state)'))
        self.assertLess(catalog.index('L03LiveCaptureSample.handles(id, state)'), catalog.index('#else', debug))

    def test_thanks_only_after_the_server_accepted(self):
        safety = code(L03 / 'L03PlaceSafety.swift')
        self.assertIn('case .done: return L03SafetyCopy.reportSent', safety)
        self.assertIn('guard result != .done else { return L03SafetyCopy.blocked }', safety)

    def test_shop_id_reaches_the_page_on_released_routes(self):
        root = code(ROOT / 'CheinUI/Sources/CheinApp/CheinAppRoot.swift')
        self.assertIn('case "poi-detail": keys = ["id", "poiId", "merchantId"]', root)
        self.assertIn('merchantParam: L03PlaceDetailWire.merchantParam(params)', code(L03 / 'L03Chrome.swift'))
        grants = code(ROOT / 'Core/ChinaReviewedRouteCapability.swift')
        self.assertIn('"/api/city/nodes/merchant/{}",', grants)
        self.assertIn('"/api/merchant/public-detail": .liveInProduction,', grants)
        live = code(APP / 'CheinDataL03RoamLiveLive.swift')
        self.assertIn('gap.merchantCityNodeRead(merchantID: merchantID)', live)
        self.assertIn('L03PlaceDetailPartsLive(session: session).merchant(id: merchantID)', live)
        core = code(ROOT / 'Core/PlayerGapRoutes.swift')
        # No answer is not "no place".
        self.assertIn('case .unknown, .retryable: self = .failed', core)


if __name__ == '__main__':
    unittest.main()
