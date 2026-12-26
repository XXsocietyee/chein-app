"""QA-1226 (session lifecycle): every store the app keeps on the phone is either cleared when the member changes, keyed
by member, or named here as a device setting kept on purpose.

What is found, in App/, Core/, CheinUI/Sources/ and LiveActivityWidget/ (tests, fixtures, previews and samples left out):
- every fixed UserDefaults key: `@AppStorage("…")`, `forKey: "…"`, and `static let …Key / …Prefix = "…"` in a file that
  uses UserDefaults;
- every fixed folder under Application Support, Caches or Documents (`appendingPathComponent("…")` in a file that
  names one of those folders).

A store counts as handled without a list entry when
- cleared: its key, the constant that holds it, or the type it is declared in is named in the member clean-up
  (`AppSession.forgetMember`, `AppSession.expireIfMatching`, `DeletedAccountLocalData`, the widget owner change); or
- keyed: a line of its file joins the key (or its constant) with an account, member, owner or scope value.

Anything else must be in DEVICE (kept for the phone on purpose, with the reason) or in KNOWN_OPEN (a real finding of
docs/qa/qa-1226-session-lifecycle.md that waits for its repair). A new per-member store that is neither cleared nor
keyed therefore fails here. A list entry that no longer matches a store, or a known-open store that is now handled,
fails too, so the lists stay short and true.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ('App', 'Core', 'CheinUI/Sources', 'LiveActivityWidget')
SKIPPED_PARTS = ('/Tests/', 'Fixture', 'DesignFixtures', 'Preview', 'Sample')
FOLDER_BASES = ('applicationSupportDirectory', 'cachesDirectory', 'documentDirectory')
MEMBER_WORDS = r'(?:account|member|owner|scope|namespace|accountID|memberID)'

# Kept for the phone on purpose: a setting of the device, a "shown once" mark that carries no member data, a gate that
# the product decided per device, or a store that is not about a member at all. Regex on the key or folder name.
DEVICE = {
    r'^preferences\.language$': 'app language, a phone setting',
    r'^chein\.(nativeUI|haptics\.enabled)$': 'build switch and haptics, phone settings',
    r'^CheinFrameMeter$': 'debug frame meter',
    r'^(scene_sound_haptics|play\.(bgmOn|musicOn|narrationOn|voiceOn)|play_reduced_motion|roam_reduced_motion|roam_fog_off|cy_map_kind)$':
        'sound, motion and map display switches of this phone',
    r'^(l01\.roam\.(fog|mapStyle|reduceMotion|shareNearby)|l03\.mapDisplay\.(fog|earlier))$':
        'map display switches of this phone (shareNearby only seeds the switch; the share itself is per session)',
    r'^(homeIndex\.(manualCity|recentCities)|l01\.home\.(city|recent))$': 'chosen and recent city of the home page, no member data',
    r'^(questify\.ageGate\.(adult|declined)\.v1)$': 'age gate asked once per device (product decision, L01Login.swift)',
    r'^(onboarding\.(completed|flow\.seen)\.v1|u3\.inviteResume\.shown|cy\.album\.seen|pass_reveal_seen_v1|cy_playTitleCardSeen|'
    r'cy_ai_npc_intro_seen|play\.freeVisit\.purposeShown|play\.headsUp\.walkingReminderShown\.v1|motion2\.checklist\.done|'
    r'cy_temp_editor_advanced_open|home_city_location_declined|l08\.calendar\.subscribed)$':
        '"shown once" marks and a removed legacy flag; no member data',
    r'^(privacy_analytics_device(_unsent)?_v1|spotlight\.topics\.enabled|imCoopInviteReminderEnabled|merchant\.settleRemind\.coopSettle)$':
        'phone-level switches (the member analytics choice is keyed: privacy_analytics_member_v1)',
    r'^(questWidget\.owner|incoming-share-capture-v1)$': 'owner mark of the widget board; a guest share link captured before sign-in',
    r'^(nativeR2\.cityOrientation|city\.island|cityIsland\.demo|cityLiveOnMapV1|city\.mono\.local\.v1|story\.audio)$':
        'feature switches and finished games out of scope (Monopoly)',
    r'^(activityId|conversationId|ticketId|page|mode|modelSizeCm|saleEndAt|selfPlayQuota|im-|reg-|cy\.play\.)$':
        'not a stored key: a push payload field, a form field name or a key fragment the discovery picks up',
    r'^(MetricKitPending|TopicSpotlight|ar-models|scan-models|scan-model-inbox|model|PlayContentPrefetch|ExternalGames-v1|mist|'
    r'Questify/c9-replacement-intent|CityMonoDeeds)$':
        'crash reports, public theme index, downloaded public models and packages, finished games (Mist, Monopoly)',
    r'^OnbStamp$': 'the first stamp photo of onboarding, taken before any sign-in (see the suspicion list of the report)',
}

# Keyed by member where the discovery cannot see it: every record or file name carries the owner, read by reading the
# store (`ownerKey`, `owner.scope`, `identity.storageKey`, a member id inside the key builder).
KEYED_INSIDE = {
    'ClubBadgeOriginalRequests': 'ClubBadgeManagementJournal: one pending record per owner scope',
    'ClubGovernanceIntents': 'club governance intent journal: records per owner scope',
    'MerchantOfferWithdrawal/original-v1': 'withdrawal original journal: records per owner scope',
    'club-welcome-note-original': 'club welcome note original journal: records per owner scope',
    'Questify/CouponManagementLocks': 'CouponManagementFileLocks: every call names ownerKey',
    'Questify/roam-private-pending-v1': 'RoamPrivatePendingJournal: request identity with its owner scope',
    'SquareCloudDrafts-v1': 'draft key is SquareComposeRules.topicID(memberID:clubID:), which carries the member id',
    'SquarePostMedia': 'opaque media ids handed out per pending post of the signed-in composer; no list is shown',
    'cy.chapterRead.v1:': 'ChapterReadingPosition: per account + namespace + run scope + chapter',
    'play-help-pending:v1': 'PlayHelpLadder keys each request id by client.identity.storageKey',
    'passLibrary.network': 'not a store: a localization key used as a failure marker',
    'packages': 'ExternalGameImport: imported public game packages (see suspicion S-05 for progress)',
}

# Real findings of docs/qa/qa-1226-session-lifecycle.md, not yet repaired. Remove the line with the repair.
KNOWN_OPEN = {
    'cy.member.participants.v1': 'QA1226-D-01: saved participants (name, phone, ID last 4, emergency contact) shared by every member',
    'roamLivePurposeAcceptedV1': 'QA1226-D-02: location purpose consent of one member counts for the next',
    'hiddenStampIDsV1': 'QA1226-D-07: received stamps one member hid stay hidden for the next',
    'cy_scan_media_upload_consent': 'QA1226-D-07: upload consent of one member counts for the next',
    'play.nr2.storyAudio.consented': 'QA1226-D-07: story audio consent of one member counts for the next',
    'preferences.userMarket.accountRegion': 'QA1226-D-06: the region of the last member stays after sign-out',
    'preferences.userMarket.signInDialCode': 'QA1226-D-06: the sign-in dial code of the last member stays after sign-out',
    'l01.userBg': 'QA1226-D-07: the profile background chosen by one member is the next one\'s',
    'cy_xmas_cards_v1': 'QA1226 suspicion S-03: a run without a session id shares the card number and claim code',
    'island.announcedCoopInvites': 'QA1226-D-07: invite ids announced for one member are not announced for the next',
    'progress': 'QA1226 suspicion S-05: progress of an imported external game is kept per game, not per member',
}


def swift_files():
    for top in SOURCES:
        base = ROOT / top
        if not base.exists():
            continue
        for path in sorted(base.rglob('*.swift')):
            rel = path.relative_to(ROOT).as_posix()
            if any(part in '/' + rel for part in SKIPPED_PARTS):
                continue
            yield rel, path.read_text(encoding='utf-8', errors='ignore')


TYPE_DECLARATION = r'^[ \t]*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|private|fileprivate|internal|final|nonisolated)\s+)*(?:enum|struct|class|extension|actor)\s+([A-Z]\w*)'


def enclosing_type(text, index):
    """(name, block) of the last type declared before `index`; the block runs to the next line that is only `}`."""
    found = None
    for match in re.finditer(TYPE_DECLARATION, text[:index], re.MULTILINE):
        found = match
    if not found:
        return '', text
    end = re.compile(r'^\}', re.MULTILINE).search(text, index)
    return found.group(1), text[found.start():end.end() if end else len(text)]


def discover():
    """{name: [(file, constant, type, type block)]} for every fixed key and folder."""
    stores = {}
    key_patterns = (
        (r'@AppStorage\("([^"\\]+)"', False),
        (r'forKey:\s*"([^"\\]+)"', False),
        (r'static let (\w*(?:[Kk]ey|[Pp]refix)\w*)\s*(?::\s*String\s*)?=\s*"([^"\\]+)"', True),
    )
    for rel, text in swift_files():
        if 'UserDefaults' in text or '@AppStorage' in text:
            for pattern, named in key_patterns:
                for match in re.finditer(pattern, text):
                    constant, name = (match.group(1), match.group(2)) if named else ('', match.group(1))
                    stores.setdefault(name, []).append((rel, constant, *enclosing_type(text, match.start())))
        if any(base in text for base in FOLDER_BASES):
            for match in re.finditer(r'appendingPathComponent\("([^"\\.]+)"', text):
                name = match.group(1)
                stores.setdefault(name, []).append((rel, '', *enclosing_type(text, match.start())))
    return stores


def body(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


def clearing_text():
    session = (ROOT / 'App/AppSession.swift').read_text(encoding='utf-8')
    parts = [
        body(session, 'private func forgetMember()', 'func activities('),
        body(session, 'func expireIfMatching(', 'private static func messageKey'),
        (ROOT / 'App/DeletedAccountLocalData.swift').read_text(encoding='utf-8'),
        body((ROOT / 'App/QuestWidgetBoardPublisher.swift').read_text(encoding='utf-8'), 'static func ownerChanged', '// MARK:'),
        body((ROOT / 'Core/QuestWidgetBoard.swift').read_text(encoding='utf-8'), 'static var accountSections',
             '/// Returns and clears the parked page path'),
    ]
    return '\n'.join(parts)


def is_cleared(name, sites, cleared):
    for _rel, constant, owner, _block in sites:
        if ('"' + name + '"') in cleared:
            return True
        # The type that declares the store is called by the clean-up (`LeadGroupOutboxStore.clearAll`, `QuestCertLabels(…)`).
        if owner and re.search(r'(?<![\w.])' + re.escape(owner) + r'\s*[.(]', cleared):
            return True
    return False


def is_keyed(name, sites):
    for _rel, constant, _owner, text in sites:
        handles = [re.escape('"' + name + '"')] + ([r'\b' + re.escape(constant) + r'\b'] if constant else [])
        for line in text.split('\n'):
            if not any(re.search(handle, line) for handle in handles):
                continue
            joined = re.search(r'(\+|\\\(|appendingPathComponent\(|key\()', line)
            if joined and re.search(MEMBER_WORDS, line, re.IGNORECASE):
                return True
        # The type that owns the store names each entry (file or key) after the member: `owner.storageKey + ".cover"`.
        for line in text.split('\n'):
            code = re.sub(r'"(?:[^"\\]|\\.)*"', '""', line)  # words inside a string literal do not count
            if re.search(r'(appendingPathComponent\(|forKey:|\.storageKey\b|func (?:key|name|file)\()', code) and \
                    re.search(r'\b(?:owner|account|accountID|member|memberID|scope|safeScope|identity)\b', code):
                return True
        # A folder whose next path component is the member: `.appendingPathComponent("X").appendingPathComponent(account…)`.
        if re.search(re.escape('appendingPathComponent("' + name + '"') + r'[^\n]{0,80}appendingPathComponent\([^)]*' + MEMBER_WORDS,
                     text, re.IGNORECASE):
            return True
    return False


def classify():
    stores = discover()
    cleared = clearing_text()
    handled, device, known, unhandled = {}, {}, {}, {}
    for name, sites in sorted(stores.items()):
        auto = is_cleared(name, sites, cleared) or is_keyed(name, sites)
        if name in KNOWN_OPEN:
            known[name] = auto
        elif auto or name in KEYED_INSIDE:
            handled[name] = sites
        elif any(re.search(pattern, name) for pattern in DEVICE):
            device[name] = sites
        else:
            unhandled[name] = sorted({rel for rel, *_ in sites})
    return stores, handled, device, known, unhandled


class MemberStoreClearingTests(unittest.TestCase):
    def setUp(self):
        self.stores, self.handled, self.device, self.known, self.unhandled = classify()

    def test_discovery_still_sees_the_app(self):
        # A broken discovery would pass everything; these stores are known to exist.
        for name in ('lead-group.outbox.', 'quest-cert.labels.', 'Studio2Drafts', 'cy.member.participants.v1'):
            self.assertIn(name, self.stores)
        self.assertGreater(len(self.stores), 80)
        self.assertGreater(len(self.handled), 15)

    def test_every_store_is_cleared_keyed_or_listed(self):
        self.assertEqual(self.unhandled, {}, 'A store kept on the phone is neither cleared when the member changes '
                         '(AppSession.forgetMember / DeletedAccountLocalData) nor keyed by member. Clear it or key it; '
                         'only a true device setting goes into DEVICE with its reason.')

    def test_known_open_entries_are_still_open(self):
        fixed = sorted(name for name, auto in self.known.items() if auto)
        self.assertEqual(fixed, [], 'These stores are now cleared or keyed: remove them from KNOWN_OPEN.')
        gone = sorted(set(KNOWN_OPEN) - set(self.stores))
        self.assertEqual(gone, [], 'These KNOWN_OPEN stores are gone: remove them from the list.')

    def test_every_keyed_inside_entry_matches_a_store(self):
        gone = sorted(set(KEYED_INSIDE) - set(self.stores))
        self.assertEqual(gone, [], 'These KEYED_INSIDE stores are gone: remove them from the list.')

    def test_every_device_entry_matches_a_store(self):
        unused = [pattern for pattern in DEVICE
                  if not any(re.search(pattern, name) for name in self.device)]
        self.assertEqual(unused, [], 'These DEVICE entries match no unhandled store any more: remove them.')

    def test_known_open_sign_out_gap_after_an_expiry(self):
        """QA1226-D-03 (known open): after a 401 the account is nil, so a different member signing in never runs
        forgetMember. When the repair lands this check fails: then delete it (and the line in the report)."""
        session = (ROOT / 'App/AppSession.swift').read_text(encoding='utf-8')
        commit = body(session, 'func commitNewSession(', 'Source-backed production factory')
        self.assertIn('if let old = account?.id, old != result.account.id { forgetMember() }', commit)
        expiry = body(session, 'func expireIfMatching(', 'private static func messageKey')
        self.assertNotIn('DeletedAccountLocalData.clearCaches()', expiry)
        note = body((ROOT / 'App/AppSession+DiscoveryReading.swift').read_text(encoding='utf-8'),
                    'func noteAccountPersistence', 'func noteWidgetOwner')
        self.assertNotIn('forgetMember', note)
        self.assertNotIn('clearCaches', note)


if __name__ == '__main__':
    unittest.main()
