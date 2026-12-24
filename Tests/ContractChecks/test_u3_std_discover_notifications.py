"""UI-3 discover standard (12-23): notifications in live offer only real actions. Source guards."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PAGE = 'CheinUI/Sources/L02Discover/SavedNotify.swift'
KIT = 'CheinUI/Sources/L02Discover/L02SNKit.swift'
ADAPTER = 'App/CheinDataL02DiscoverSocialLive.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def notifications():
    return read(PAGE).split('struct L02Notifications: View {', 1)[1].split('struct L02SNNoticeRow: View {', 1)[0]


class NotificationsLiveTests(unittest.TestCase):
    def test_no_pin_in_live(self):
        self.assertIn('onPin: isLive ? nil : { pin(item.id) },', notifications())
        kit = read(KIT)
        self.assertIn('.modifier(L02SNOptionalAction(name: L02SNCopy.pin.text(lang), action: onPin))', kit)
        self.assertNotIn('{ onPin?() }', kit)

    def test_no_activity_segment_in_live(self):
        body = notifications()
        self.assertIn('private var tabKinds: [Int] { isLive ? [0, 1, 3] : [0, 1, 2, 3] }', body)
        self.assertIn('(kind == 0 || $0.kind == kind)', body)

    def test_unknown_kind_rows_are_not_listed(self):
        self.assertIn('try await reader.messagingConversations().filter { $0.kind != .unknown }', read(ADAPTER))

    def test_kind_titles_like_im_list(self):
        adapter = read(ADAPTER)
        im = read('CheinUI/Sources/L06Messages/U3ImListView.swift')
        for zh, en in [('城瘾小助手', 'Chein Helper'), ('商家', 'Merchant'), ('队伍', 'Team')]:
            self.assertIn('CheinCopy(zh: "%s", en: "%s")' % (zh, en), im)
            self.assertIn('("%s", "%s")' % (zh, en), adapter)
        self.assertIn('title: nickname.isEmpty ? fallback.zh : nickname', adapter)
        self.assertIn('titleEN: nickname.isEmpty ? fallback.en : nickname', adapter)
        self.assertIn('en: row.titleEN ?? row.title', notifications())

    def test_live_rows_open_their_conversation(self):
        self.assertIn('page: "im-chat", param: String(row.id)', read(ADAPTER))
        self.assertIn('session.open(CheinLink.to(item.page), params: ["conversation": item.param])', notifications())


if __name__ == '__main__':
    unittest.main()
