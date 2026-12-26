"""ui-3 standard (12-23): the live activity-detail / official-detail empty states follow the HTML.

proto/pages/ticketing-a/zzz-r2-1219f.js :85-86 (activity) and :185-186 (official): one title, at most one line and
one action, 看看其他活动 → activity-list. The official page has its own words (活动内容不可用 · 活动可能已下线,
链接已失效) and its nav title 官方活动 (:285).
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = ROOT / 'CheinUI/Sources/L11Checkout/L11LiveDetail.swift'


class L11LiveEmptyStatesTests(unittest.TestCase):
    def setUp(self):
        self.src = LIVE.read_text(encoding='utf-8')

    def case(self, head):
        return re.search(re.escape(head) + r'\n(.*?)\n            \)', self.src, re.S).group(1)

    def test_every_empty_state_offers_browse(self):
        for head in ('case "empty" where isOfficial:', 'case "missing-param" where isOfficial:',
                     'case "empty":', 'case "missing-param":'):
            body = self.case(head)
            self.assertIn('actionTitle: browseTitle', body, head)
            self.assertIn('action: browse', body, head)
        self.assertIn('t("看看其他活动", "Browse events")', self.src)
        self.assertIn('private func browse() { go(L11Dest("activity-list")) }', self.src)

    def test_official_words(self):
        self.assertIn('t("活动内容不可用", "Event unavailable")', self.case('case "empty" where isOfficial:'))
        self.assertIn('t("活动可能已下线", "It may have been taken down")', self.case('case "empty" where isOfficial:'))
        missing = self.case('case "missing-param" where isOfficial:')
        self.assertIn('t("链接已失效", "This link has expired")', missing)
        self.assertNotIn('detail:', missing)
        self.assertIn('isOfficial ? t("官方活动", "Official event")', self.src)


class L11LiveCtaWordsTests(unittest.TestCase):
    def test_cta_words(self):
        src = LIVE.read_text(encoding='utf-8')
        self.assertNotIn('立即报名', src)
        self.assertIn('L11DockButton(title: signUpTitle)', src)
        self.assertIn('CheinCopy(zh: "免费报名", en: "Sign up free")', src)
        app = (ROOT / 'App/CheinDataL11CheckoutLive.swift').read_text(encoding='utf-8')
        self.assertIn('case .ready: return words("报名", "Sign up")', app)


class L11DisabledButtonTests(unittest.TestCase):
    def test_disabled_is_kit_38_percent_and_disabled(self):
        chrome = (ROOT / 'CheinUI/Sources/L11Checkout/Chrome.swift').read_text(encoding='utf-8')
        dock = chrome.split('struct L11DockButton: View {', 1)[1].split('\n}\n', 1)[0]
        # Moved for look-events 1224 #2 (ui-3 on #1104): `.disabled` stays and only the kit style fades the button
        # (CheinButton.disabledOpacity, once); the button's own second fade is gone.
        self.assertIn('.disabled(!enabled)', dock)
        self.assertNotIn('.opacity(', dock)
        app = (ROOT / 'App/CheinDataL11CheckoutLive.swift').read_text(encoding='utf-8')
        self.assertIn('.opacity(step == .signedUp ? CheinButton.disabledOpacity : 1)', app)
        self.assertNotIn('? 0.4 : 1)', app)


class L11OfficialKickerTests(unittest.TestCase):
    def test_kicker_is_official_and_category_city_in_meta(self):
        src = LIVE.read_text(encoding='utf-8')
        # Moved for native audit 1224 #15: the kicker call now also passes stacksAtAccessibilitySize; the words are the same.
        self.assertIn('words: [t("城瘾官方", "Chein official")] + [L11LiveCategory.text(event.category, lang)].compactMap { $0 },\n                          stacksAtAccessibilitySize: true)', src)
        self.assertNotIn('[event.city].compactMap', src)
        # Moved for ui/u3-menus-pins-1224 (batch 29, point 3): the city keeps its pin, now the kit's drop pin.
        self.assertIn('CheinPin(style: .subhead).foregroundStyle(CheinPaper.ink2)', src)
        app = (ROOT / 'App/CheinDataL11CheckoutLive.swift').read_text(encoding='utf-8')
        self.assertIn('category: nonempty(event.category))', app)


class L11WhenWhereTests(unittest.TestCase):
    """HTML :99-102: the meeting point opens a sheet of what is real; 主题路线 where the event has a topic."""

    def test_place_sheet_and_topic_row(self):
        src = LIVE.read_text(encoding='utf-8')
        # ui-3 (PR #1024, #1030): the same sheet now carries the shared map rows (L11LiveAddressSheet / CheinMapApp),
        # still only what is real: no usable address, no map row and no copy row.
        self.assertIn('.cheinSheet(isPresented: $placeOpen, kind: .medium) {', src)
        self.assertIn('L11LiveAddressSheet(name: place, address: event.address ?? place, point: event.point, onClose: { placeOpen = false })', src)
        sheet = (ROOT / 'CheinUI/Sources/L11Checkout/LiveAddressSheet.swift').read_text(encoding='utf-8')
        self.assertIn('CheinCopy(zh: "复制地址", en: "Copy address")', sheet)
        self.assertIn('if let text = usableAddress {', sheet)
        self.assertNotIn('用 Apple 地图导航', src)
        self.assertNotIn('maps.apple.com', src)
        self.assertIn('chevron: openPlace != nil', src)
        self.assertIn('L11LiveActivityBody(activity: value, openPlace: { placeOpen = true }, topic: topicOpener)', src)
        self.assertIn('CheinPaperRow(t("主题路线", "Theme route")', src)


if __name__ == '__main__':
    unittest.main()
