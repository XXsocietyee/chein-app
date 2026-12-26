"""UI-3 (12-26): fifteenth group, area discover (handoff/review-1222/u3-allin-1226/brief.md).
Source guards only: there is no Swift compiler here. The logic has Swift tests in
CheinUI/Tests/L02DiscoverTests/U3TopicListTests.swift (section "u3-allin15 discover")."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def between(source, start, end):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


TA = strip_comments(read(L02 / 'TopicActivity.swift'))
CITY = strip_comments(read(L02 / 'MapCity.swift'))
MAP = strip_comments(read(L02 / 'L02SearchMapLive.swift'))


class ActivityListNewestReadLands(unittest.TestCase):
    """Pull to refresh and the read after a sign-in change can overlap: only the newest lands,
    and a failed re-read keeps the list of the same sign-in instead of the error box."""

    def test_ticket_guards_the_answer(self):
        body = between(TA, 'struct L02ActivityList', 'private func refreshLive')
        self.assertIn('liveTicket += 1', body)
        self.assertRegex(body, r'guard !Task\.isCancelled, ticket == liveTicket else \{ return \}')

    def test_failed_reload_keeps_rows(self):
        body = between(TA, 'struct L02ActivityList', 'private func refreshLive')
        failed = between(body, 'case .failed:', 'case .loading:')
        self.assertIn('L02ActivityListReload.keepsRows(', failed)
        self.assertIn('session.say(L02SearchPull.failed, lang)', failed)
        self.assertIn('liveState = "error"', failed)

    def test_rule_needs_rows_and_same_sign_in(self):
        rule = between(TA, 'enum L02ActivityListReload', '\n}\n')
        self.assertIn('hasRows && signedIn == readWith', rule)


class TopicListChipKeptByName(unittest.TestCase):
    def test_server_chips_keep_the_picked_name(self):
        body = between(TA, 'private func loadChips()', 'private func refreshLive')
        self.assertIn('liveChips = names', body)
        self.assertIn('chip = L02TopicChips.index(of: picked', body)


class CityPickerBackFromSettings(unittest.TestCase):
    def test_scene_active_locates_again(self):
        self.assertIn('@Environment(\\.scenePhase) private var scenePhase', CITY)
        hook = between(CITY, '.onChange(of: scenePhase)', 'private var consentCardView')
        self.assertIn('live == "no-permission"', hook)
        self.assertIn('l02LocationAllowed == true', hook)
        self.assertIn('relocate()', hook)


class EnglishAndLargestText(unittest.TestCase):
    def test_activity_card_status_stacks_at_largest_sizes(self):
        body = between(TA, 'private func eventBody', 'private func statusChip')
        self.assertIn('typeSize.isAccessibilitySize', body)
        self.assertIn('VStackLayout', body)

    def test_no_chinese_comma_in_english_voiceover(self):
        self.assertNotIn('.status.text(lang))，', TA)
        self.assertNotIn('place.tags).joined(separator: "，")', MAP)


if __name__ == '__main__':
    unittest.main()
