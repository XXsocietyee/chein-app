"""mp-nav r3 (29): the event countdown Live Activity (tap and 加入) opens that ticket's pass, like the countdown widget."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class EventLiveActivityTicketLinkTests(unittest.TestCase):
    def test_attributes_carry_an_optional_ticket_id(self):
        source = read('Core/QuestLiveActivityContent.swift')
        self.assertIn('public let ticketID: Int?', source)
        self.assertIn('case .event: return eventTicket(ticketID)', source)
        self.assertIn('return QuestWidgetBoard.ticket(ticketID)', source)

    def test_mapping_keys_one_activity_per_ticket(self):
        source = read('Core/QuestLiveActivityMapping.swift')
        self.assertIn('key: eventActivityKey(ticketID: next.ticket.id)', source)
        self.assertIn('ticketID: next.ticket.id), content)', source)
        self.assertIn('return .end(.event, key: nil, last: nil)', source)

    def test_center_and_widget_use_the_ticket(self):
        center = read('App/QuestLiveActivityCenter.swift')
        self.assertIn('ticketID: descriptor.ticketID)', center)
        self.assertIn('eventActivityKey(ticketID: activity.attributes.ticketID)', center)
        widget = read('LiveActivityWidget/QuestLiveActivityWidget.swift')
        self.assertEqual(widget.count('QuestWidgetLinks.liveActivity(context.attributes.kind, ticketID: context.attributes.ticketID)'), 2)
        self.assertIn('Link(destination: QuestWidgetLinks.eventTicket(ticketID))', widget)
        self.assertNotIn('Link(destination: QuestWidgetLinks.wallet)', widget)


if __name__ == '__main__':
    unittest.main()
