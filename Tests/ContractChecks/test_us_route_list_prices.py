"""Rows and cards that list routes: the US shows no price above 0. Every place asks the one rule, CheinRoutePrice."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def after(text, start, length=700):
    assert text.count(start) == 1, (text.count(start), start)
    return text.split(start, 1)[1][:length]


class UsRouteListPrices(unittest.TestCase):
    def test_the_rule_is_in_one_place(self):
        rule = read('CheinUI/Sources/CheinRoute/CheinRoutePrice.swift')
        self.assertEqual(rule.count('isEvent || market != "US" || price <= 0'), 1)
        self.assertIn('var market: @Sendable () -> String? = { nil }', rule)

    def test_the_market_is_the_one_of_the_route_page(self):
        installs = [path.relative_to(ROOT).as_posix() for folder in ('App', 'CheinUI/Sources', 'CheinHost')
                    for path in (ROOT / folder).rglob('*.swift') if re.search(r'CheinRoutePrice\.market\s*=', path.read_text())]
        self.assertEqual(installs, ['App/QuestifyApp.swift'])
        self.assertIn('CheinRoutePrice.market = { RegionalLaunchConfiguration.storefrontMarket?.rawValue }', read('App/QuestifyApp.swift'))
        self.assertIn('static var market: RegionalMarket? { RegionalLaunchConfiguration.storefrontMarket }', read('App/AppSession+SelfPlayStart.swift'))
        self.assertIn('case unitedStates = "US"', read('Core/RegionalConfiguration.swift'))

    def test_home_feed(self):
        home = read('CheinUI/Sources/L01Frame/L01HomeA1.swift')
        self.assertIn('CheinRoutePrice.shows(price, isEvent: card.isActivity) else { return nil }', after(home, 'static func price(', 250))
        # Without a price the line has no separator in front.
        self.assertIn('guard let price else { return Text("") }', after(home, 'private var priceText: Text {', 80))

    def test_discover_card_and_its_voiceover(self):
        card = read('CheinUI/Sources/L02Discover/Fixtures.swift').split('struct L02FeedCard', 1)[1]
        self.assertIn('CheinRoutePrice.shows(price, isEvent: page == "activity-detail") else { return nil }', card)
        self.assertIn('page: card.kind == .activity ? "activity-detail" : "topic-detail"', after(
            read('CheinUI/Sources/L02Discover/L02DiscoverData.swift'), 'static func feedCard('))
        view = read('CheinUI/Sources/L02Discover/HomeFeed.swift')
        self.assertIn('.accessibilityLabel(Text(card.spokenText(lang)))', view)
        self.assertEqual(view.count('card.priceText(lang)'), 1)
        shown = after(view, 'if let price = card.priceText(lang) {', 330)
        self.assertIn('Text(verbatim: "·")', shown.split('\n                }\n', 1)[0])

    def test_topic_list_and_its_voiceover(self):
        page = read('CheinUI/Sources/L02Discover/TopicActivity.swift')
        self.assertIn('!CheinRoutePrice.shows(topic.price) { return nil }', after(page, 'static func listPrice(', 160))
        self.assertEqual(page.count('Self.listPrice(topic, lang)'), 2)  # the text and the label

    def test_session_sheet_and_notes_of_the_route_page(self):
        page = read('CheinUI/Sources/L17Topics/Topics.swift')
        self.assertIn('if CheinRoutePrice.shows(item.price) {', after(page, 'private func liveTicketRow('))
        self.assertIn('hidesPrices || !CheinRoutePrice.shows(topic.price) ? []', after(page, 'static func departNotes(', 260))

    def test_notes_of_the_older_route_page(self):
        page = read('App/TopicDetailView.swift')
        self.assertIn('.filter(Self.showsDepartItem))', after(page, 'TopicDepartSection(items: ', 160))
        rule = after(page, 'private static func showsDepartItem(', 200)
        self.assertIn('guard case .price(_, let amount, _, _) = item else { return true }', rule)
        self.assertIn('return CheinRoutePrice.shows(amount)', rule)

    def test_older_topic_list(self):
        page = read('App/TopicBrowserView.swift')
        self.assertIn('if CheinRoutePrice.shows(item.minimumAmount ?? 0) {', after(page, '@ViewBuilder private func priceRow(', 120))
        self.assertEqual(page.count('"homeFeed.status.price"'), 1)

    def test_older_home_feed(self):
        page = read('App/HomeFeedView.swift')
        rule = after(page, 'var showsPrice: Bool {', 230)
        self.assertIn('case .activity: return CheinRoutePrice.shows(amount ?? 0, isEvent: true)', rule)
        self.assertIn('case .topic: return CheinRoutePrice.shows(amount ?? 0)', rule)
        self.assertIn('if item.showsPrice { label = label + Text("homeFeed.status.price")', page)
        self.assertIn('HomeFeedMoney.display(item.showsPrice ? item.amount : nil', page)
        self.assertIn('if item.showsPrice {', after(page, '@ViewBuilder private var priceRow: some View {', 60))
        self.assertEqual(page.count('"homeFeed.status.price"'), 2)  # the label and the row


if __name__ == '__main__':
    unittest.main()
