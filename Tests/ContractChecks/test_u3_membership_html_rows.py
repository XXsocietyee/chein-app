"""ui-3 standard (12-23, column A): market-membership as the HTML draws it.

proto/pages/ticketing-a/zzz-r2-1219f.js :640-645: hero line 主题库里的城市定向随时开玩, section 选择方案 with one
`pickRow` per plan (radio, name and duration, price trailing), 包含 · 退款 · 整单退款.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L12 = ROOT / 'CheinUI/Sources/L12Passes'


class MembershipHtmlRowsTests(unittest.TestCase):
    def test_plan_rows(self):
        shop = (L12 / 'PassShop.swift').read_text(encoding='utf-8')
        picker = shop.split('struct L12PassPlanPicker: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('L12PaperList {', picker)
        self.assertIn('CheinPaperRadio(isOn: on)', picker)
        self.assertIn('minHeight: CheinHit.minimum', picker)
        self.assertNotIn('HStackLayout', picker)
        self.assertIn('static let plans = CheinCopy(zh: "选择方案", en: "Choose a plan")', shop)

    def test_texts(self):
        parity = (L12 / 'ParityCopy.swift').read_text(encoding='utf-8')
        self.assertIn('CheinCopy(zh: "主题库里的城市定向随时开玩", en: "Play any orienteering theme in the library")', parity)
        screen = (L12 / 'MembershipScreen.swift').read_text(encoding='utf-8')
        self.assertIn('L12KVRow(label: L12PassShopCopy.refunds.text(lang), value: L12Copy.wholeOrderRefund.text(lang)', screen)
        self.assertIn('static let wholeOrderRefund = CheinCopy(zh: "整单退款", en: "Whole order")',
                      (L12 / 'Copy.swift').read_text(encoding='utf-8'))

    def test_pass_validity_is_a_period_or_no_row(self):
        model = (L12 / 'Model.swift').read_text(encoding='utf-8')
        first = model.split('id: "m1"', 1)[1].split('L12Product(', 1)[0]
        self.assertIn('validity: L12Copy.monthValidity', first)
        screen = (L12 / 'PassScreen.swift').read_text(encoding='utf-8')
        self.assertIn('if !product.validity.text(lang).isEmpty {\n                    L12KVRow(label: L12Copy.validity.text(lang)', screen)

    def test_market_pass_tile_only_when_it_leads_somewhere(self):
        market = (L12 / 'MarketScreen.swift').read_text(encoding='utf-8')
        self.assertIn('if showsPassTile {', market)
        self.assertIn('L12PassTile.shows(live: L12Live.data != nil, owned: memberActive, shop: L12Live.data?.passShop)', market)
        tile = market.split('enum L12PassTile {', 1)[1]
        self.assertIn('guard live else { return true }', tile)
        self.assertIn('if owned { return true }', tile)
        self.assertIn('return shop.phase != .closed && !shop.plans.isEmpty', tile)
        self.assertIn('&& !statItems.isEmpty {', market)

if __name__ == '__main__':
    unittest.main()
