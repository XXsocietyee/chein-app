"""UI-3 discover standard (12-23): scan-entry routes genuine codes and reads 相册 for real.
Source guards (no Swift compiler here)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCAN = 'CheinUI/Sources/L02Discover/Scan.swift'
LIVE = 'App/CheinDataL02DiscoverSocialLive.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class ScanRoutingTests(unittest.TestCase):
    def setUp(self):
        self.live = read(LIVE)
        self.scan = between(self.live, 'func scan(_ payload: String) -> L02LiveScan {', 'func scanner(')

    def test_genuine_codes_go_to_the_landing(self):
        self.assertIn('case .badge, .door, .merchantInvitation, .routeError:\n            return landing(intent)', self.scan)
        # links-next-1224: a team code asks the one link table first (我的队伍 with its invitation when signed in);
        # a guest keeps the landing.
        team = between(self.scan, 'case .teamInvitation:', 'case .publicMerchant')
        self.assertIn('if let request = NativeSessionLinkPage.request(intent) {\n                return .open(page: request.page, params: request.params)', team)
        self.assertIn('return landing(intent)', team)
        # QA-554: a shop code asks the table (the member page); one with only the shop's number is read in the landing.
        shop = between(self.scan, 'case .publicMerchant:', 'case .badge')
        self.assertIn('if let request = NativeSessionLinkPage.request(intent) {', shop)
        self.assertIn('return landing(intent)', shop)
        # links-native-1224: a mini-program page code asks the one link table first (its native page); only a page
        # without one opens the landing.
        page = between(self.scan, 'case .miniProgramPage:', 'case .teamInvitation')
        self.assertIn('if let request = NativeSessionLinkPage.request(intent) {\n                return .open(page: request.page, params: request.params)', page)
        self.assertIn('return landing(intent)', page)
        self.assertNotIn('default:', self.scan)
        # Only an unrecognised payload is "not a 城瘾 code".
        self.assertEqual(self.scan.count('return .invalid'), 1)
        self.assertIn('guard case .entry(let intent) = router.route(payload) else { return .invalid }', self.scan)

    def test_scanned_poi_never_opens_the_dead_native_poi_detail(self):
        pages = between(self.live, 'private static func page(_ kind: NativeContentTarget.Kind) -> String? {', '\n    }\n')
        self.assertIn('case .poi: return nil', pages)
        self.assertNotIn('"poi-detail"', pages)


class ScanPhotoTests(unittest.TestCase):
    def setUp(self):
        self.src = read(SCAN)

    def test_photo_tool_reads_the_code_with_vision(self):
        self.assertIn('import PhotosUI', self.src)
        self.assertIn('import Vision', self.src)
        self.assertIn('.photosPicker(isPresented: $photoPick, selection: $photoItem, matching: .images)', self.src)
        self.assertIn('let request = VNDetectBarcodesRequest()', self.src)
        self.assertIn('request.symbologies = [.qr]', self.src)
        read_photo = between(self.src, 'private func readPhoto(_ item: PhotosPickerItem) async {', '\n    }\n')
        self.assertIn('Task.detached { L02SCPhotoCode.read(data) }', read_photo)
        self.assertIn('resolveLive(code)', read_photo)
        self.assertNotIn('暂时不能从相册识别', self.src)

    def test_photo_tool_only_where_it_works(self):
        tools = between(self.src, 'private var toolRow: some View {', 'private func tool(')
        self.assertIn('if L02SocialLive.data != nil || CheinData.samplesAllowed {', tools)
        photo = between(tools, 'if L02SocialLive.data != nil || CheinData.samplesAllowed {', 'system: "pencil"')
        self.assertIn('system: "photo"', photo)
        self.assertIn('photoPick = true', photo)

    def test_simulated_found_code_is_samples_only(self):
        tools = between(self.src, 'private var toolRow: some View {', 'private func tool(')
        self.assertIn('} else if CheinData.samplesAllowed {\n                    // Samples only: the simulated shop code', tools)
        accept = between(self.src, 'private func acceptCode(_ close: @escaping L02SCClose) {', '\n    }\n')
        self.assertIn('close { if CheinData.samplesAllowed { mode = "found" } }', accept)
        self.assertIn('let sampleState = CheinData.samplesAllowed || (state != "link" && state != "found")', self.src)
        sets = [line.strip() for line in self.src.splitlines() if 'mode = "found"' in line]
        self.assertEqual(len(sets), 2, sets)


if __name__ == '__main__':
    unittest.main()
