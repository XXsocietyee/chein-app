"""allin10 chatplace2 (12-26, for 35): 位置 in the live chat.

The place goes out as the card the server accepts from players (ImServiceImpl.sanitizeUserCard: msg_type 3,
cardType location, optional coordSystem GCJ02 or WGS84, none = GCJ02), found with the system's place search, with no
location permission, one place per tap and one request per place. Each test reads the Swift source.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTRACTS = 'Core/IMExpandedContracts.swift'
ADAPT1 = 'Core/Adapt1IMReportLocation.swift'
CHAT_LIVE = 'CheinUI/Sources/L06Messages/ChatLive.swift'
STORE = 'CheinUI/Sources/L06Messages/U3ChatLive.swift'
CHAT_VIEW = 'CheinUI/Sources/L06Messages/ChatView.swift'
ADAPTER = 'App/CheinDataL06MessagesLive.swift'


def read(path):
    return (ROOT / path).read_text()


def code_only(text):
    """Swift source without line comments, so a comment never satisfies a wiring check."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, start):
    """The braced block that opens at the first `{` after `start`."""
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced block after ' + start)


class WireFormIsTheServersCard(unittest.TestCase):
    def test_static_location_sends_type_three_with_its_system(self):
        place = body_of(code_only(read(CONTRACTS)), 'public struct IMStaticLocation')
        wire = body_of(place, 'public func wireFields()')
        self.assertIn('"msg_type":"3"', wire)
        self.assertIn('"content":"[位置]"', wire)
        self.assertIn('"coordSystem": place.datum', wire)
        self.assertNotIn('"13"', place)

    def test_only_gcj02_or_wgs84_and_none_reads_as_gcj02(self):
        place = body_of(code_only(read(CONTRACTS)), 'public struct IMStaticLocation')
        self.assertIn('datum == Self.gcj02 || datum == Self.wgs84', place)
        self.assertIn('public static let storedDefaultDatum = gcj02', place)
        reader = body_of(place, 'public static func read(_ message: MessagingMessage)')
        self.assertIn('message.type == 3', reader)
        self.assertIn('message.content == contentPrefix + name', reader)
        self.assertIn('declared.isEmpty ? storedDefaultDatum : declared', reader)

    def test_adapt1_uses_the_same_card(self):
        card = body_of(code_only(read(ADAPT1)), 'public enum Adapt1StaticLocationCard')
        self.assertIn('try place.wireFields()', card)
        self.assertIn('IMStaticLocation.read(message)', card)
        self.assertIn('public static let assumedDatum = IMStaticLocation.storedDefaultDatum', card)


class OfferedOnlyBehindTheEngineGate(unittest.TestCase):
    def test_attach_needs_send_and_receipt_and_no_team_chat(self):
        attach = body_of(code_only(read(ADAPTER)), 'func attach(conversationID id: Int, kind: U3ChatLiveKind)')
        self.assertIn('let place = kind != .team && owner.writer.canSendStaticLocation && owner.writer.canRecoverStaticLocation', attach)
        self.assertIn('U3ChatLiveAttach(picture: picture, route: route, place: place)', attach)
        store = code_only(read(STORE))
        self.assertIn('if kind == .team { offers.route = false; offers.place = false }', store)
        self.assertIn('case .place: guard attach.place, kind != .team else { return nil }', store)

    def test_the_place_is_sent_in_gcj02_through_the_engine_review(self):
        send = body_of(code_only(read(ADAPTER)), 'func send(_ attachment: U3ChatLiveAttachment, conversationID id: Int)')
        branch = send[send.index('case .place(let place):'):send.index('case .route(let route):')]
        self.assertIn('datum: IMStaticLocation.gcj02', branch)
        self.assertIn('payload: .staticLocation(value)', branch)
        self.assertIn('owner.review(.send(intent))', branch)

    def test_an_unanswered_place_is_only_checked(self):
        retry = body_of(code_only(read(ADAPTER)), 'func retryAttachment(clientID: String')
        branch = retry[retry.index('case .staticLocation:'):retry.index('case .route:', retry.index('case .staticLocation:'))]
        self.assertIn('guard owner.canRecoverStaticLocation else { return U3ChatLiveSend(clientID: clientID, result: .notConfirmed) }', branch)
        self.assertIn('await owner.recoverStaticLocation()', branch)


class TheSheetAndTheRow(unittest.TestCase):
    def test_row_waits_for_its_menu_and_opens_the_place_sheet(self):
        plus = body_of(code_only(read(CHAT_LIVE)), 'var livePlusItems: [L06MenuItem]')
        row = plus[plus.index('L06MenuItem("位置", "Location")'):plus.index('L06MenuItem("路线", "Route")')]
        self.assertLess(row.index('await CheinSystemPopupGate.closed()'), row.index('sheet = .location'))
        self.assertIn('if live.attach.place', plus)
        view = body_of(code_only(read(CHAT_VIEW)), 'func sheetContent(_ item: L06ChatSheet)')
        self.assertLess(view.index('case .location where live.isOn:'), view.index('case .location:\n'))
        self.assertIn('L06ChatLivePlaces { place in', view)

    def test_system_search_only_and_one_place_per_sheet(self):
        code = code_only(read(CHAT_LIVE))
        sheet = code[code.index('struct L06ChatLivePlaces: View'):]
        self.assertIn('MKLocalSearch(request: request).start()', sheet)
        for asked in ('CLLocationManager', 'requestWhenInUseAuthorization', 'requestAlwaysAuthorization', 'showsUserLocation'):
            self.assertNotIn(asked, code)
        pick = body_of(sheet, 'private func pick(_ row: U3ChatLivePlace)')
        self.assertLess(pick.index('guard !chosen else { return }'), pick.index('choose(row)'))
        self.assertIn('.placemarkNotFound', sheet)

    def test_a_place_with_a_point_opens_maps_there(self):
        open_place = body_of(code_only(read(CHAT_LIVE)), 'func openPlace(_ bubble: L06Bubble, words: [String])')
        self.assertIn('if let point = bubble.point', open_place)
        self.assertIn('MKMapItem(placemark: MKPlacemark(coordinate: coordinate))', open_place)
        self.assertIn('openInMaps', open_place)

    def test_received_points_are_gcj02_and_wgs84_is_converted_once(self):
        point = body_of(code_only(read(ADAPTER)), 'static func placePoint(_ card: MessagingCard, message: MessagingMessage)')
        self.assertIn('coordSystem(message) ?? IMStaticLocation.storedDefaultDatum', point)
        self.assertIn('RuntimeLocationProjection.gcj02MapCenter(', point)
        self.assertIn('point: placePoint(card, message: message)', code_only(read(ADAPTER)))


if __name__ == '__main__':
    unittest.main()
