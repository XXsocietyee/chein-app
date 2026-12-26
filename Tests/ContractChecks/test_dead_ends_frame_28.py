"""Batch 28, frame dead ends (rule E): one source guard per row of DEAD-ENDS-28 agent B."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(text, start, end):
    head = text.index(start)
    return text[head:text.index(end, head + len(start))]


class DeadEndsFrame28(unittest.TestCase):
    def test_s1_one_sign_in_host_at_the_shell_root(self):
        bindings = read('App/PlayerJourneyReadBindings.swift')
        root = between(read('App/QuestifyApp.swift'), '@MainActor struct NativeSessionRoot: View {', '\nextension MPParityRoute {')
        self.assertIn('.modifier(PlayerJourneySignInRootHost(bridge: .shared, session: session))', root)
        # The inner environment of the old pages hosts no second sheet.
        env = between(read('App/MPParityPassSession.swift'), 'struct MPParityPassEnvironment: ViewModifier {', '\n}\n')
        self.assertNotIn('PlayerJourneySignInSheet', env)
        hosts = [p for p in (ROOT / 'App').rglob('*.swift')
                 if '.modifier(PlayerJourneySignInSheet(' in p.read_text(encoding='utf-8')]
        self.assertEqual([p.name for p in hosts], ['PlayerJourneyReadBindings.swift'])
        self.assertEqual(bindings.count('.modifier(PlayerJourneySignInSheet('), 1)
        # A request waits for its host; the host closes the page's own sheet first, then opens.
        self.assertIn('func request(reason: String? = nil) { self.reason = reason; pending = true }', bindings)
        self.assertIn('PlayerJourneySignInPresenter.closeSheets { cover in', bindings)
        self.assertIn('bridge.presented = true', bindings)
        # A full-screen cover is never closed: the sign-in opens over it and its page stays.
        self.assertIn('style == .fullScreen || style == .overFullScreen', bindings)
        self.assertIn('if let cover { base = cover }', bindings)
        self.assertIn('cover.present(controller, animated: true)', bindings)
        self.assertIn('pending && !presented && !overCover && entryHost == nil', bindings)
        # The cover state is asked of UIKit (weak controller), never a flag that can stay set.
        self.assertIn('@ObservationIgnored weak var coverSignIn: UIViewController?', bindings)
        self.assertIn('var overCover: Bool { coverSignIn?.presentingViewController != nil }', bindings)
        self.assertNotIn('bridge.overCover = ', bindings)
        # A link entry sheet above the shell takes the request while it is up, with the player sign-in.
        entry = read('App/NativeEntryLandingView.swift')
        self.assertIn('PlayerJourneySignInBridge.shared.entryHost = entry.id', entry)
        self.assertIn('PlayerJourneySignInPresenter.closeSheets(keeping: 1) { cover in', entry)
        self.assertIn('bridgeLogin = true\n                    showsLogin = true', entry)
        self.assertIn('if bridgeLogin { LoginView(intent: .player) }', entry)

    def test_l01_1_no_status_menu_in_the_live_app(self):
        session = read('CheinUI/Sources/L01Frame/Session.swift')
        shell = read('CheinUI/Sources/L01Frame/Shell.swift')
        self.assertIn('static var offered: Bool { CheinData.samplesAllowed }', session)
        self.assertIn('} else if L01Presence.offered {\n            statusOpen.toggle()', session)
        avatar = between(shell, 'private var avatar: some View {', 'private var presenceColor: Color {')
        self.assertIn('if L01Presence.offered {\n                L01Hold(hold: L01Time.statusHold', avatar)
        self.assertIn('if session.statusOpen && L01Presence.offered {', avatar)
        self.assertIn('if account != .signedOut && L01Presence.offered {', avatar)

    def test_l04_1_flip_only_where_samples_are(self):
        page = read('CheinUI/Sources/L04Passport/CityStampPage.swift')
        controls = between(page, 'private var cameraControls: some View {', 'private func pad(')
        self.assertIn('if live == nil {\n                    L04Hit(haptic: .light) { session.say(L04Copy.flipped) }', controls)

    def test_city_stamp_live_shows_no_stock_photo_and_no_dead_full_screen(self):
        page = read('CheinUI/Sources/L04Passport/CityStampPage.swift')
        finder = between(page, 'private var finder: some View {', 'private var cameraPermission: some View {')
        self.assertIn('if live == nil {\n                CheinPicture("flavor-tour.jpg")', finder)
        shot = between(page, '@ViewBuilder private var shotPhoto: some View {', '// MARK: Live text')
        self.assertIn('} else if live == nil {\n            CheinPicture("flavor-tour.jpg")', shot)
        controls = between(page, 'private var cameraControls: some View {', 'private func pad(')
        self.assertIn('if live == nil {\n                    pad(mode == "cam-full"', controls)

    def test_stamp_camera_entries_follow_the_city_stamp_gate(self):
        album = read('CheinUI/Sources/L05Journey/AlbumStamps.swift')
        self.assertIn('import CheinRoute', album)
        self.assertIn('actionTitle: CheinCityStampGate.isOpen ? CheinCopy(zh: "打开集邮相机", en: "Open stamp camera") : nil', album)
        self.assertIn('if showsCollage && CheinCityStampGate.isOpen { fab }', album)
        sheets = read('CheinUI/Sources/L01Frame/L01RoamMapSheets.swift')
        checkin = between(sheets, 'private var checkin: some View {', '// MARK: runner')
        gate = checkin.index('if CheinCityStampGate.isOpen {')
        self.assertGreater(checkin.index('push("p3-stamp-camera")'), gate)

    def test_anniversary_read_more_only_with_a_next_page(self):
        tools = read('CheinUI/Sources/L04Passport/ToolsPages.swift')
        self.assertIn('if liveCursor != nil {\n                        L04Hit(haptic: .selection) { if let data = liveData { loadMoreLive(data) } }', tools)

    def test_poi_challenge_too_far_on_the_quiz_step_shows_the_distance(self):
        poi = read('CheinUI/Sources/L20Play/Poi.swift')
        quiz = between(poi, 'if let node = live.node, live.step == "quiz", node.hasQuiz {', '} else {')
        self.assertIn('if session.state == "too-far" {\n                            tooFar', quiz)
        self.assertIn('live.step = current == "wrong" ? "quiz" : current', poi)

    def test_journey_promo_live_paid_row_has_no_tap(self):
        promo = read('CheinUI/Sources/L05Journey/JourneyPromo.swift')
        live = between(promo, 'private func liveBody(', 'private var blockedBody: some View {')
        self.assertNotIn('CheinLink.to("withdraw-history")', live)
        # The sample page keeps the approved 已到账 arrow.
        self.assertIn('l05.open(CheinLink.to("withdraw-history"))', between(promo, 'private var live: some View {', '\n}\n'))

    def test_journey_promo_invite_link_shares_its_own_link(self):
        promo = read('CheinUI/Sources/L05Journey/JourneyPromo.swift')
        live = between(promo, 'private func liveBody(', 'private var blockedBody: some View {')
        self.assertIn('if link.active, let shareLink = link.shareLink {', live)
        self.assertIn('sharing = (title, shareLink)', live)
        self.assertIn('L05ShareSheet(name: sharing.title, link: sharing.link) { said($0) }', promo)
        # Without a link of its own the 有效 row has no arrow and no tap.
        state_only = between(live, '} else if link.active {', '} else {')
        self.assertNotIn('chevron', state_only)
        binding = read('App/PlayerJourneyPromoBinding.swift')
        self.assertIn('PublicContentShareLink.journeyLanding(intake).map(JourneyPromoShareURL.init(url:))', binding)
        # The token never reaches a log or a dump.
        wrapper = between(binding, 'struct JourneyPromoShareURL', '\n}\n')
        self.assertIn('var customMirror: Mirror { Mirror(self, children: [:]) }', wrapper)
        self.assertIn('var debugDescription: String { "invite link" }', wrapper)
        self.assertIn('shareLink: link.shareURL?.url.absoluteString', read('App/CheinDataL05JourneyLive.swift'))

    def test_passport_share_not_drawn_without_a_passport_link(self):
        page = read('CheinUI/Sources/L04Passport/PassportPage.swift')
        self.assertIn('showsShare: !isLive && (mode == "normal" || mode == "mist")', page)

    def test_xmas_codex_uses_the_live_count_or_no_number(self):
        xmas = read('CheinUI/Sources/L05Journey/JourneyXmas.swift')
        self.assertIn('liveLit = value.cities.first(where: { $0.id == city.id }).flatMap { $0.lit > 0 ? $0.lit : nil }', xmas)
        self.assertIn('L05JourneyLive.data == nil ? l05XmasSampleLit : liveLit', xmas)
        self.assertIn('L05XmsBookSheet(city: city, lit: litCount, perTree: L05JourneyLive.data == nil, say: say)', xmas)
        book = xmas[xmas.index('fileprivate struct L05XmsBookSheet'):]
        self.assertNotIn('l05XmasSampleLit', book)
        live_cell = between(book, '// Live: the tree in colour', 'private func card(')
        self.assertNotIn('还没去过', live_cell)
        self.assertNotIn('L05XmsTap', live_cell)

    def test_live_root_pages_start_on_their_loading_state(self):
        data = read('CheinUI/Sources/L01Frame/L01FrameData.swift')
        self.assertIn('provider != nil && state == "normal" ? .loading : nil', data)
        for path, page in [('CheinUI/Sources/L01Frame/L01Clubs.swift', 'struct ClubsPage: View {'),
                           ('CheinUI/Sources/L01Frame/L01Roam.swift', 'struct RoamPage: View {'),
                           ('CheinUI/Sources/L01Frame/L01Template.swift', 'struct TemplateRoot: View {'),
                           ('CheinUI/Sources/L01Frame/ImpactSafety.swift', 'struct ImpactMonthPage: View {')]:
            source = read(path)
            head = between(source, page, 'var body: some View {')
            self.assertIn('_live = State(initialValue: L01Live.firstFrame(state))', head, path)

    def test_shop_number_code_offers_the_search(self):
        landing = between(read('App/NativeEntryLandingView.swift'), 'case .publicMerchant(.legacyMerchantRowID):', 'case .content(let target):')
        page = between(read('App/MPReviewedPageScreen.swift'), 'case "pages/merchant/profile/index":', 'case "pages/merchant/ledger/index":')
        for source in (landing, page):
            self.assertIn('ShopNumberCodeView(session: session)', source)
        self.assertIn('searchShop: { open("search") }', read('App/NativeNavigationCompletionViews.swift'))
        view = between(read('App/NativeNavigationCompletionViews.swift'), 'struct NativeRouteErrorView', '.navigationTitle(')
        self.assertIn('if let searchShop {', view)
        self.assertIn('Button("homeFeed.title", action: goHome)', view)


if __name__ == '__main__':
    unittest.main()
