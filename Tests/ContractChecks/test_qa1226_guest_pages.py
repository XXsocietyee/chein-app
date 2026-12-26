#!/usr/bin/env python3
"""QA-1226 I (every page as a guest): two rules a guest-reachable page must keep. Reads files only.

    python3 -m unittest Tests/ContractChecks/test_qa1226_guest_pages.py

Background (docs/qa/qa-1226-guest-pages.md): a guest gets the native pages, because the app builds an `AppSession` with
no account and `CheinDataLiveRegistry.register` registers every live provider for it (so `CheinData.liveFlag` is on and
`CheinSessionPage.nativeWhenLive` pages skip the old screens for guests too). The server serves a guest only the routes
of `SecurityConfig` permitAll and `@Anonymous`; every other read answers 401. So:

Rule 1 (guest state at the source): every live provider in `App/CheinData*Live*.swift` is registered for a guest too,
  and must carry a signed-out signal (the account, the token, `isSignedIn` / `isAuthenticated`, a `signedOut` answer),
  so its pages can show a sign-in offer instead of an error. A provider without one is ALLOWED only with a reason
  (its lane gates the guest before calling it, or it reads only guest-open routes / nothing at all).

Rule 2 (the narrower, page-level rule): a page that turns a guest into its `signed-out` state from inside a `.task`
  that runs only once (`guard !started else { return }; started = true`) never reads again after the guest signs in
  from that state (the login page is pushed over it and popped), unless the page reacts to the sign-in (an `onChange`
  of `cheinMe` / the account / signed-in, a `.task(id:)` keyed on it, `cheinResumesAfterSignIn`, `readAsSignedIn`,
  a sign-in gate's `resume`). Such pages are KNOWN_OPEN (finding in the report) or ALLOWED (reason).
Both lists may only get shorter: an entry that no longer matches fails too.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]

# ---------------------------------------------------------------- rule 1

GUEST_SIGNAL = re.compile(
    r'session\??\.account\b|isSignedIn|[a-z0-9]SignedIn\b|signedOut|isAuthenticated|session\??\.token\b|'
    r'isValidToken|signed-out|\.authenticated\b'
)

PROVIDERS_ALLOWED = {
    'App/CheinDataL03CaptureLive.swift':
        'camera and scanner engines only; the photo uploader comes from makeChallengePOIPhotoUploader, which needs '
        'roamMediaScope (an account id) and retained-image credentials, so a guest has no uploader and no request',
    'App/CheinDataL08DirectorEntryLive.swift':
        'called only from club-detail loadGameTopics / the director pick, gated by role.perms.director and '
        'CheinDirector.canRead (a guest has no role)',
    'App/CheinDataL09ClubOfficeCheckinLive.swift':
        'club office: CheckinScreen guards officeData.l09SignedIn before the read',
    'App/CheinDataL09ClubOfficeCustomersLive.swift':
        'club office: CustomersScreen / CustomerDetailScreen guard base.l09SignedIn before the read',
    'App/CheinDataL09ClubOfficeGovernanceLive.swift':
        'club office: GovernanceScreen guards officeData.l09SignedIn before the read',
    'App/CheinDataL09ClubOfficePayoutLive.swift':
        'club office: PayoutScreen guards office09.l09SignedIn before the read',
}

PROVIDERS_KNOWN_OPEN = {}

# ---------------------------------------------------------------- rule 2

SIGN_IN_GATE = re.compile(r'guard\s+[^{\n]*\b(?:isSignedIn|[a-z0-9]+SignedIn)\b[^{\n]*else\s*\{')
SIGNED_OUT_STATE = re.compile(r'=\s*"signed-out"')
REACTS_TO_SIGN_IN = re.compile(
    r'onChange\(of:\s*(?:me\b|[^)]*[sS]ignedIn|[^)]*account|[^)]*cheinMe)'
    r'|\.task\(id:[^)]*(?:\bme\b|[sS]ignedIn|account)'
    r'|readAs[sS]ignedIn|cheinResumesAfterSignIn|gate\.resume'
)
ONCE_TASK = re.compile(
    r'\.task\s*\{\s*(?://[^\n]*\n\s*)*guard\s+[^\n]*!\s*(?P<flag>\w+)\s*else\s*\{\s*return\s*\}\s*\n'
    r'\s*(?P=flag)\s*=\s*true\s*\n\s*await\s+(?P<call>\w+)\('
)

ONCE_KNOWN_OPEN = {
    ('CheinUI/Sources/L03RoamLive/RoamStartView.swift', 'loadLive'):
        'P2 roam-start: 开始漫游 as a guest shows the sign-in box; after signing in it stays on that box',
    ('CheinUI/Sources/L08Clubs/ClubRest.swift', 'loadLive'):
        'P2 club-mine (a club link without id, pages/club/edit/index) and club-members: stay on 登录后查看 after sign-in '
        '(the file holds several pages with a once-only loadLive; one entry covers the file)',
}

ONCE_ALLOWED = {}


def swift_sources(base):
    for path in sorted((ROOT / base).rglob('*.swift')):
        name = path.name
        if 'Sample' in name or 'Fixture' in name:
            continue
        yield path


def function_body(text, name):
    """The text of `func name(` up to the next declaration at the same or a lower indent; '' when absent."""
    match = re.search(r'^(?P<indent>[ \t]*)(?:@\w+\s+)*(?:(?:private|fileprivate|public|internal|static|nonisolated)\s+)*'
                      r'func\s+' + re.escape(name) + r'\s*\(', text, re.M)
    if not match:
        return ''
    indent = len(match.group('indent'))
    rest = text[match.end():]
    end = re.search(r'^[ \t]{0,%d}(?:@\w+\s+)*(?:(?:private|fileprivate|public|internal|static|nonisolated|override)\s+)*'
                    r'(?:func|var|let|struct|enum|class|extension)\b|^[ \t]{0,%d}\}\s*$' % (indent, max(indent - 4, 0)),
                    rest, re.M)
    return rest[:end.start()] if end else rest


def once_gated_pages():
    """(file, called function) for each once-only `.task` whose function shows `signed-out` from a sign-in guard,
    in a file that never reacts to a sign-in."""
    found = set()
    for path in swift_sources('CheinUI/Sources'):
        text = path.read_text(encoding='utf-8')
        if not SIGN_IN_GATE.search(text) or REACTS_TO_SIGN_IN.search(text):
            continue
        for match in ONCE_TASK.finditer(text):
            body = function_body(text, match.group('call'))
            gate = SIGN_IN_GATE.search(body)
            if gate and SIGNED_OUT_STATE.search(body[gate.end():gate.end() + 400]):
                found.add((str(path.relative_to(ROOT)), match.group('call')))
    return found


class GuestProviderSignal(unittest.TestCase):
    def test_every_live_provider_knows_the_guest(self):
        files = sorted(ROOT.glob('App/CheinData*Live*.swift'))
        self.assertGreater(len(files), 40, 'live providers moved; update this check')
        missing = set()
        for path in files:
            if not GUEST_SIGNAL.search(path.read_text(encoding='utf-8')):
                missing.add(str(path.relative_to(ROOT)))
        listed = set(PROVIDERS_ALLOWED) | set(PROVIDERS_KNOWN_OPEN)
        self.assertEqual(sorted(missing - listed), [],
                         'a live provider registered for guests has no signed-out signal: give its pages a guest state '
                         '(or list it in PROVIDERS_ALLOWED with the reason a guest never reaches the read)')
        self.assertEqual(sorted(listed - missing), [], 'listed providers that now have a signal: remove them')

    def test_lists_carry_reasons(self):
        for table in (PROVIDERS_ALLOWED, PROVIDERS_KNOWN_OPEN, ONCE_KNOWN_OPEN, ONCE_ALLOWED):
            for key, reason in table.items():
                self.assertTrue(reason.strip(), f'{key} has no reason')

    def test_registry_registers_for_every_session(self):
        # The premise of rule 1: the registry does not skip guests. If it starts to, rule 1 needs another look.
        text = (ROOT / 'App/CheinDataLiveRegistry.swift').read_text(encoding='utf-8')
        body = function_body(text, 'register')
        self.assertIn('L01FrameLiveRegistration.register(session)', body)
        self.assertNotRegex(body, r'guard[^\n]*account', 'the registry now skips guests: revisit test_qa1226_guest_pages')


class GuestStateAfterSignIn(unittest.TestCase):
    def test_once_only_signed_out_pages_are_known(self):
        found = once_gated_pages()
        listed = set(ONCE_KNOWN_OPEN) | set(ONCE_ALLOWED)
        self.assertEqual(sorted(found - listed), [],
                         'a page shows its signed-out state from a once-only .task and never reads again after sign-in: '
                         're-read on sign-in (onChange of cheinMe / .task(id:) keyed on the account / '
                         'cheinResumesAfterSignIn)')
        self.assertEqual(sorted(listed - found), [], 'fixed or moved: remove the entry')


if __name__ == '__main__':
    unittest.main()
