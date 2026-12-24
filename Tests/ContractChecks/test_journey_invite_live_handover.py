"""batch 28: an invitation, gift or seat link opens the native journey-landing. The link's values (`k`, `t`, `aid`,
`tid`) reach the page only through the invite adapter's one-time slot (`L05HandOver`), never through a page path,
a page's params or a log. Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ADAPTER = 'App/CheinDataL05JourneyInviteLive.swift'
INTAKE = 'App/NativeSessionLinkIntake.swift'
DATA = 'CheinUI/Sources/L05Journey/L05JourneyInviteData.swift'
PAGE = 'CheinUI/Sources/L05Journey/JourneyLandingLive.swift'
FLOW = 'CheinUI/Sources/L05Journey/Flow.swift'
LOG = re.compile(r'\b(print|debugPrint|NSLog|os_log|dump)\s*\(|\bLogger\b|\.(log|debug|info|notice|error|fault|trace)\s*\(')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(path):
    """Source without comments, so a note may name what the code must not do."""
    text = re.sub(r'/\*.*?\*/', '', read(path), flags=re.S)
    return '\n'.join(line.split('//', 1)[0] for line in text.splitlines())


class JourneyInviteHandOverTests(unittest.TestCase):
    def test_the_native_page_is_opened_without_params(self):
        adapter = code(ADAPTER)
        opens = re.findall(r'CheinOpenRequest\([^)]*\)', adapter)
        self.assertEqual(opens, ['CheinOpenRequest(page: "journey-landing")'])

    def test_the_intake_branch_hands_nothing_over_in_params(self):
        intake = code(INTAKE)
        branch = intake.split('let request = L05JourneyInviteLive.request(for: link)', 1)[1].split('} else if', 1)[0]
        self.assertIn('open = request', branch)
        self.assertNotIn('params', branch)
        self.assertNotIn('token', branch)
        self.assertIn('L05JourneyInviteLive.accountChanged(from: old, to: new)', intake)

    def test_no_link_value_is_logged(self):
        for path in (ADAPTER, DATA, PAGE):
            self.assertIsNone(LOG.search(code(path)), path)
        self.assertNotIn('journey', ' '.join(re.findall(r'(?:print|NSLog)\([^)]*\)', code(INTAKE))).lower())

    def test_the_lane_never_sees_the_link_code(self):
        # The lane's values carry no token: the code stays in the App's slot.
        for path in (DATA, PAGE):
            body = code(path)
            self.assertNotRegex(body, r'\btoken\b', path)
            self.assertNotRegex(body, r'"(k|t|aid|tid)"', path)
        # The page builds its links only from plain ids.
        page = code(PAGE)
        for link in re.findall(r'"([a-z-]+\?[A-Za-z]+=)"', page):
            self.assertIn(link, {'activity-detail?id=', 'topic-detail?id='}, link)
        self.assertIn('"activityId=" + id', page)
        self.assertIn('"topicId=" + id', page)
        self.assertIn('L05LandingIDs.plain', page)
        # journey-landing takes no link params at all.
        self.assertIn('JourneyLandingLivePage(provider: invite)', code(FLOW))

    def test_the_slot_is_bound_to_the_account_and_taken_once(self):
        data = code(DATA)
        take = data.split('public mutating func take(owner: String) -> Value? {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('defer { held = nil }', take)
        self.assertIn('held.owner == owner', take)
        adapter = code(ADAPTER)
        self.assertIn('landing.take(owner: Self.owner(session))', adapter)
        self.assertIn('landing.put(link, owner: Self.owner(session))', adapter)
        self.assertIn('landing.clear()', adapter)

    def test_the_adapter_wraps_the_old_model_and_adds_no_call(self):
        adapter = code(ADAPTER)
        self.assertIn('PlayerJourneyLandingModel(link: link, source: source, token:', adapter)
        for call in ('.referral(', '.gift(token', '.seatClaim(', '.giftClaimLive(', '.choices(', 'URLRequest', 'transport'):
            self.assertNotIn(call, adapter, call)
        # A claim only from the tap, never from sign-in: l05SignIn queues nothing.
        sign_in = adapter.split('func l05SignIn() {', 1)[1].split('\n    }', 1)[0]
        self.assertNotIn('model.primary()', sign_in)


if __name__ == '__main__':
    unittest.main()
