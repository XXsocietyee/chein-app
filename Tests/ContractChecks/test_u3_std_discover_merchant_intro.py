"""U3 discover standard (12-23), owner decision: the player app shows the approved merchant-intro page (G1CMerchantIntro)
instead of the old mini-program box. Sign-up still happens in the 城瘾 mini-program, so its primary button copies the name
and opens WeChat; nothing that would not work in the app is shown. Source guards (no Swift compiler here)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
MERCHANT = 'CheinUI/Sources/L02Discover/Merchant.swift'
INTRO = 'CheinUI/Sources/L02Discover/G1CMerchantIntro.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


def intro():
    return between(read(INTRO), 'struct G1CMerchantIntro: View {', '\n// MARK: - 在小程序中申请 sheet')


class ReleaseChoosesTheApprovedPageTests(unittest.TestCase):
    def test_hosted_shows_g1c_in_release_mode(self):
        page = between(read(MERCHANT), 'struct L02MerchantIntro: View {', '\n/// Fixed geometry')
        self.assertIn('if let previewState = access.previewState(state) {', page)
        self.assertIn('G1CMerchantIntro(state: previewState)', page)
        self.assertIn('G1CMerchantIntro(state: "normal", release: true)', page)
        self.assertNotIn('L02MerchantMiniProgramIntro', read(MERCHANT))

    def test_old_box_texts_are_gone(self):
        for text in ('商家入驻与经营在城瘾小程序完成', '进入 我的 › 设置 › 成为商家', '复制小程序名称并打开微信'):
            self.assertNotIn(text, read(MERCHANT))
            self.assertNotIn(text, read(INTRO))


class ReleaseButtonsTests(unittest.TestCase):
    def test_release_is_always_the_intro(self):
        body = between(intro(), 'private var current: String {', '\n    }\n')
        self.assertIn('if release { return "normal" }', body)

    def test_primary_copies_the_name_and_opens_wechat(self):
        src = intro()
        fn = between(src, 'private func openMiniProgram() {', '\n    }\n')
        self.assertIn('G1CMIPasteboard.copy(Self.miniProgramName)', fn)
        self.assertIn('URL(string: "weixin://")', fn)
        self.assertIn('openURL(url) { accepted in weChatMissing = !accepted }', fn)
        self.assertIn('private static let miniProgramName = "城瘾"', src)
        self.assertIn('已复制「城瘾」。没有打开微信，请手动打开微信搜索。', src)
        self.assertIn('已复制「城瘾」，在微信搜索框粘贴即可', src)

    def test_release_dock_has_no_sheet_and_no_claim(self):
        dock = between(intro(), 'if release {\n                        G1CMIPrimary(title: G1CMICopy.apply.text(lang)) { openMiniProgram() }', '} else {')
        self.assertNotIn('mpSheet', dock)
        self.assertNotIn('认领已有门店', dock)
        self.assertNotIn('正在打开微信小程序', dock)

    def test_share_and_poi_link_are_preview_only(self):
        src = intro()
        self.assertIn('if !release, let link = CheinShareLink.link("pages/merchant/apply/index")', src)
        poi = src.split('session.open(CheinLink.to("poi-detail"), item: "m1")', 1)[0].rsplit('if ', 1)[1]
        self.assertTrue(poi.startswith('!release && L02Live.data == nil {'), poi[:60])

    def test_release_back_leaves_like_the_old_box(self):
        src = intro()
        self.assertIn('CheinBackButton { if release { leave() } else { session.pop() } }', src)
        self.assertIn('CheinRoute.exitRoute()', between(src, 'private func leave() {', '\n    }\n'))


if __name__ == '__main__':
    unittest.main()
