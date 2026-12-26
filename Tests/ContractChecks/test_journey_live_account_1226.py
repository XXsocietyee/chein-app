"""12-26: the journey pages with live data when the account changes, and what they may say before the server answered.
A link can open the app before the saved sign-in is back. Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LANE = 'CheinUI/Sources/L05Journey/'
INVITE = 'App/CheinDataL05JourneyInviteLive.swift'
LIVE = 'App/CheinDataL05JourneyLive.swift'
MODEL = 'App/PlayerJourneyReadBindings.swift'


def code(path):
    text = re.sub(r'/\*.*?\*/', '', (ROOT / path).read_text(encoding='utf-8'), flags=re.S)
    return '\n'.join(line.split('//', 1)[0] if 'https://' not in line else line for line in text.splitlines())


def body(text, head):
    """From `head` to the end of that member (four spaces and a brace)."""
    return text.split(head, 1)[1].split('\n    }\n', 1)[0]


class JourneyLiveAccountTests(unittest.TestCase):
    def test_an_account_change_reaches_every_open_journey_page(self):
        changed = body(code(INVITE), 'static func accountChanged(from old: Int?, to new: Int?) {')
        for call in ('L05JourneyReportLive.accountChanged()', 'L05JourneyLive.accountChanged()',
                     'invite.opened?.accountArrived()', 'invite.keepClaims(for: new)'):
            self.assertIn(call, changed)
        # The other pages hear of it also when there is no invite provider.
        self.assertLess(changed.index('L05JourneyLive.accountChanged()'), changed.index('guard let invite'))
        self.assertIn('.onChange(of: accountEpoch) { _, _ in dropForeignAccount() }', code(LANE + 'JourneyReport.swift'))
        self.assertRegex(code(LANE + 'JourneyPromo.swift'), r'\.onChange\(of: accountEpoch\) \{ _, _ in\s+Task \{ await load\(\) \}')

    def test_the_report_never_stays_on_loading(self):
        load = body(code(LANE + 'JourneyReport.swift'), 'private func loadLive() async {')
        self.assertRegex(load, r'guard provider\.journeyReportAccount == account else \{\s+accountLeft\(provider\)')

    def test_a_401_expires_the_sign_in(self):
        self.assertEqual(code(LIVE).count('session.expireIfMatching(error: APIError.unauthorized'), 2)
        self.assertIn('session.expireIfMatching(error: APIError.unauthorized', code(INVITE))
        self.assertEqual(code(MODEL).count('if endedSignIn(envelope, credential: session) { return }'), 2)

    def test_the_settle_opens_without_a_share_link(self):
        self.assertIn('report?.shareURL != nil || settleLink != nil) { cta }', code(LANE + 'JourneyReport.swift'))

    def test_browse_first_opens_the_home_tab(self):
        page = code(LANE + 'JourneyLandingLive.swift')
        self.assertEqual(page.count('CheinLink.to("home")'), 1)
        self.assertIn('if let rootTab { rootTab("home", nil, nil) }', page)

    def test_a_stopped_read_is_no_failure(self):
        xmas = body(code(LANE + 'JourneyXmas.swift'), 'private func load() async {')
        self.assertLess(xmas.index('guard !Task.isCancelled'), xmas.index('case .failed'))
        promo = code(LANE + 'JourneyPromo.swift')
        self.assertEqual(promo.count('guard read == reads, !Task.isCancelled else { return }'), 2)

    def test_christmas_shows_no_city_before_the_answer(self):
        xmas = code(LANE + 'JourneyXmas.swift')
        self.assertIn('private var reading: Bool { L05JourneyLive.data != nil && liveCities == nil }', xmas)
        self.assertRegex(xmas, r'\} else if reading \{\s+L05InvSkeleton\(kind: \.list\)\s+\} else \{\s+content')

    def test_a_christmas_route_opens_its_own_published_topic(self):
        page = code(LANE + 'JourneyXmas.swift')
        # Live, no sample route is drawn, picked or opened before the catalogue's city is there.
        self.assertIn('private var reading: Bool { hunt != nil && liveCity == nil }', page)
        self.assertIn('guard !reading else { return }', page.split('private func pick(', 1)[1].split('\n    }', 1)[0])
        self.assertIn('hunt == nil ? CheinData.samplesAllowed : L05XmasWays.topic(route) != nil', page)
        # When the pages show is decided as before, and first.
        task = page.split('.task(id: accountEpoch) {', 1)[1].split('\n        }', 1)[0]
        self.assertLess(task.index('checkSeason()'), task.index('loadCity()'))
        # The topic ids are the catalogue's, and only the published ones.
        adapter = code(INVITE)
        self.assertIn('published.contains($0) ? String($0) : nil', adapter)
        self.assertIn('$0.kind == .topic ? Int($0.id) : nil', adapter)
        # 继续 opens the play of the paused run, read with the grant the play already has.
        ways = code(LANE + 'L05JourneyXmasHuntData.swift')
        self.assertIn('"play-session?topicId="', ways)
        self.assertIn('service.readPaused(scope: .topic(topic), token: token)', code(MODEL))
        self.assertIn('"api/play/run-session",', (ROOT / 'App/ReviewedPlayerWriteLeases.swift').read_text(encoding='utf-8'))

    def test_promo_rows_have_their_own_ids(self):
        live = code(LIVE)
        self.assertIn('id: "\\(index).\\(campaign.id)"', live)
        self.assertIn('id: "\\(index).\\(link.id)"', live)

    def test_no_success_feel_and_no_message_that_stays(self):
        chrome = code(LANE + 'Chrome.swift')
        self.assertIn('if CheinData.samplesAllowed { done += 1 }', chrome)
        self.assertRegex(chrome, r'\.task\(id: message\?\.zh\)')

    def test_no_invite_code_goes_to_the_play(self):
        for path in (LANE + 'JourneyLandingLive.swift', LANE + 'JourneyReport.swift', INVITE):
            self.assertNotIn('inviteCode', code(path), path)


if __name__ == '__main__':
    unittest.main()
