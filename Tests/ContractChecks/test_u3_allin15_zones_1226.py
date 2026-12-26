"""allin15 zones (12-26): optional place zone and UTC moments on the answers named in the brief.

The rows read them through the one lenient reader (`PlaceTimeFields(lenient:)`); the time on screen is the one
pure rule in `CheinPlaceTime` (CheinRoute). No second reader or formatter, no page change, no new Core file.
"""
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLACE = 'Core/PlaceTimeFields.swift'
TOPIC = 'Core/TopicContracts.swift'
CREATOR = 'Core/CreatorContentContracts.swift'
OFFICIAL = 'Core/OfficialEventContracts.swift'
RULE = 'CheinUI/Sources/CheinRoute/CheinPlaceTime.swift'


def read(path):
    return (ROOT / path).read_text()


def code_only(text):
    return re.sub(r'//[^\n]*', '', text)


def struct_body(text, name):
    begin = text.index('public struct ' + name + ':')
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        if text[index] == '{':
            depth += 1
        elif text[index] == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced ' + name)


class RowsReadThePlaceFields(unittest.TestCase):
    CASES = [(TOPIC, 'TopicSummary'), (TOPIC, 'TopicActivitySummary'), (CREATOR, 'CreatorContentProject'),
             (OFFICIAL, 'OfficialEvent')]

    def test_each_row_has_the_field_and_reads_it_leniently(self):
        for path, name in self.CASES:
            body = code_only(struct_body(read(path), name))
            with self.subTest(row=name):
                self.assertIn('public private(set) var placeTime: PlaceTimeFields = .empty', body)
                self.assertEqual(body.count('placeTime = PlaceTimeFields(lenient: decoder)'), 1)
                self.assertNotIn('try PlaceTimeFields', body)

    def test_old_date_fields_stay(self):
        self.assertIn('startDate = c.text("startDate") ?? c.text("start_date")', read(TOPIC))
        self.assertIn('startTime = try c.decodeIfPresent(String.self, forKey: .startTime)', read(CREATOR))
        self.assertIn('activityStart = try? c.decode(OfficialEventTime.self', read(OFFICIAL))


class OneReaderOneRule(unittest.TestCase):
    def test_signup_start_is_read_by_the_shared_reader(self):
        text = code_only(read(PLACE))
        self.assertIn('public var signupStartUtc: String?', text)
        self.assertIn('signupStartUtc: text(.signupStartUtc)', text)
        self.assertRegex(text, r'case timezone,[^\n]*signupStartUtc')

    def test_no_second_reader_or_formatter_in_core(self):
        hits = subprocess.run(['grep', '-rlE', r'struct EventZoneTimes|enum EventLocalTimeLabel|"signupStartUtc"',
                               str(ROOT / 'Core')], capture_output=True, text=True).stdout.split()
        self.assertEqual(hits, [])

    def test_page_rule_refuses_unknown_names_and_marks_only_a_different_offset(self):
        rule = read(RULE)
        self.assertIn('TimeZone.knownTimeZoneIdentifiers.contains(text)', rule)
        self.assertIn('place.secondsFromGMT(for: moment) != phone.secondsFromGMT(for: moment)', rule)


if __name__ == '__main__':
    unittest.main()
