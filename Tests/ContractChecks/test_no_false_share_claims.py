"""No message in the live app claims a share, save, copy, poster or download that did not happen.

The approved prototype's share board (微信好友, 朋友圈, 复制链接, 生成海报, 保存图片) only shows a toast: 已发送给微信好友,
已分享到朋友圈, 已复制链接, 海报已生成，长按可保存, 已保存到相册. Release and every live session get the kit's real
`CheinShareSheet` / `CheinShareTargets` instead; previews and the review host keep the approved board.

Every line under CheinUI/Sources that shows one of the claiming texts below (a literal, or a lane constant that holds
one) must be one of:
  1. behind a guard (GUARDS: `CheinData.samplesAllowed`, or a pasteboard / Photos write): a line that says the message
     (say / toast / report / show ...) needs the guard on it or in the GUARD_WINDOW lines above it; a table row that
     only holds the text (a board's target list) may have it in the GUARD_WINDOW lines either side, where the table
     is read;
  2. in REVIEWED, with the reason and the number of such lines in that file (a new unlisted use fails).

Python standard library only; reads files, compiles nothing. Run: python3 -B -m unittest Tests/ContractChecks/test_no_false_share_claims.py
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI' / 'Sources'

# What a message may not claim unless it happened. Server confirmations (资料已保存, 已发送邀请 after a request) are not
# in this list: they follow the server's answer and are checked by each lane's own tests.
CLAIM = re.compile(
    r'已发送给|已分享到|已复制|复制成功|海报已生成|图已生成|已生成分享|已保存到相册|海报已保存|已保存 PDF|已下载'
)

# Proof that the claim is guarded: previews only, a live provider decides, or the copy / save was really done first.
GUARDS = (
    'CheinData.samplesAllowed',
    'UIPasteboard.general',
    'NSPasteboard.general',
    'CheinShareTargets.copy(',
    'CheinPhotoSave.save(',
    'L20ShareExport.save(',
    'copyOutcome(',        # L13Orders: writes the pasteboard, then the toast (Session.swift)
    'copyText(',           # L14Wallet, L15Account About: write the pasteboard, then the toast
    'L10Pasteboard.copy(',
    'OfficePasteboard.copy(',
    'L06Paste.copy(',
    'G1CMIPasteboard.copy(',
    'L16GrowClipboard.copy(',
    'session.copy(',       # L12Passes: L12Session.copy writes the pasteboard
    'L08PhotoSave.save(',  # L08Clubs: the poster is written to Photos, then saved / not saved
    '== .done',            # a live write answered done (L04 city stamp photo)
)
GUARD_WINDOW = 40

# Files whose claim lines are reviewed by hand: path under CheinUI/Sources -> (lines, reason).
L19 = 'L19Games is being fixed on its own branch (ui-1222 games lane); listed as it stands so this test can land first.'
REVIEWED = {
    # The kit: these are the messages the real sheet / save show after the action succeeded.
    'CheinDesign/CheinShareTargets.swift': (1, 'Kit constant CheinPhotoSave.saved; said by callers only after `save` returned true.'),
    'CheinRoute/CheinPhoneLinkEntry.swift': (1, 'Kit constant CheinPhoneLinkText.copied; every use site is checked where it is said.'),
    # Copy tables: a constant is not a message; its use sites (Type.name) are checked like literals.
    'L02Discover/Session.swift': (5, 'L02Copy table; uses checked by name.'),
    'L02Discover/L02SearchMapLive.swift': (1, 'L02SMCopy table; L02SMCopy.copied is said only after UIPasteboard.general holds the address.'),
    'L03RoamLive/L03Model.swift': (6, 'L03Text table; uses checked by name.'),
    'L03RoamLive/L03NearbyStates.swift': (1, 'L03NearbyStateCopy table; uses checked by name.'),
    'L03RoamLive/L03Replay.swift': (1, 'L03ReplayText table; uses checked by name.'),
    'L04Passport/L04Copy.swift': (5, 'L04Copy table; uses checked by name.'),
    'L08Clubs/Fixtures.swift': (2, 'L08Strings table; uses checked by name.'),
    'L10Teams/Support.swift': (7, 'L10Word table; uses checked by name.'),
    'L12Passes/Copy.swift': (7, 'L12Copy table; uses checked by name.'),
    'L13Orders/Copy.swift': (12, 'L13Copy table; uses checked by name.'),
    'L14Wallet/L14Copy.swift': (4, 'L14Copy table; uses checked by name (copyText writes first).'),
    'L14Wallet/L14Counterpart.swift': (1, 'Constant; used only through copyText, which writes the pasteboard first.'),
    'L18Publish/Chrome.swift': (1, 'L18Copy table; uses checked by name.'),
    'L20Play/I18N.swift': (4, 'Translation table (zh key -> en); not a message by itself.'),
    'L20Play/English.swift': (6, 'Translation table (zh key -> en); not a message by itself.'),
    # Tables read further away than the window, by code that does the action or is guarded.
    'L02Discover/L02MCKit.swift': (1, 'Row table of the map sheet; cell() writes the address with CheinShareTargets.copy before the message.'),
    'L03RoamLive/L03NearbySheets.swift': (2, "The file's own copy(_:) writes UIPasteboard on the line above each message."),
    'L08Clubs/ClubDetail.swift': (1, 'postHoldItems sample menu; its 复制链接 row is filtered out unless CheinData.samplesAllowed (the .filter below).'),
    'L12Passes/Model.swift': (5, 'shareActions table; read only by the preview board of L12ShareSheet (Chrome.swift, `if !CheinData.samplesAllowed`).'),
    # A server confirmation, not a share: said only for L09DirWrite.applied (the APPLIED receipt and the read after it).
    'L09ClubOffice/DirectorLivePlan.swift': (1, 'applied(): 已发送给 n 人 after the broadcast receipt said APPLIED (DirectorLivePlanTests.noSuccessLineBeforeApplied).'),
    # Not a claim.
    'L15Account/SettingsScreen.swift': (1, 'The 清除缓存 question names 已下载的图片 (what will be removed), not a download.'),
    # Dead code: nothing opens it.
    'L17Topics/Chrome.swift': (5, 'L17ShareSheet has no caller; `.share` opens L17StageShare, the kit CheinShareSheet (Sheets.swift).'),
    'L14Wallet/L14Model.swift': (1, 'savePDF() has no caller.'),
    # The whole lane is unavailable in the app.
    'L07Discord/Channels.swift': (1, 'L07DiscordRoot draws only 频道功能暂不可用 when hosted (Catalog.swift unavailableTitle); L07 has no live provider.'),
    # Not this pass: other agents own these files (listed in the PR).
    'L06Messages/ChatView.swift': (2, 'Owned by another agent in this batch; the save rows are reported in the PR, not changed here.'),
    # L19Games: see L19.
    'L19Games/L19GamePicture.swift': (4, L19),
    'L19Games/L19CityLobbyCopy.swift': (1, L19),
}


def code_lines(path):
    """The file's lines with // comments blanked (string contents are kept; the claims live in strings)."""
    out = []
    for line in path.read_text(encoding='utf-8').split('\n'):
        stripped = line.lstrip()
        out.append('' if stripped.startswith('//') else line)
    return out


def lane_of(rel):
    return rel.split('/', 1)[0]


def constants():
    """Lane constants that hold a claim: (lane, type, name) from `static let name = ...<claim>` lines, where type is
    the enum / struct / extension the constant is declared in."""
    found = set()
    declaration = re.compile(r'^\s*(?:(?:public|private|fileprivate|internal)\s+)?(?:enum|struct|extension|final class|class)\s+(\w+)')
    constant = re.compile(r'static (?:let|var) (\w+)\b')
    for path in SOURCES.rglob('*.swift'):
        rel = path.relative_to(SOURCES).as_posix()
        owner = None
        for line in code_lines(path):
            match = declaration.search(line)
            if match:
                owner = match.group(1)
            match = constant.search(line)
            if match and owner and CLAIM.search(line):
                found.add((lane_of(rel), owner, match.group(1)))
    return found


# A line that shows the message now, as opposed to a table row that only holds it.
SAYS = re.compile(r'\b(say|toast|report|show|onOutcome|outcome|onPick|finish)\s*\(')


def unguarded(rel, lines, index):
    start = max(0, index - GUARD_WINDOW)
    end = index + 1 if SAYS.search(lines[index]) else index + GUARD_WINDOW + 1
    return not any(guard in line for line in lines[start:end] for guard in GUARDS)


def scan():
    """Per file: the claim lines with no guard nearby (definitions of constants are counted, uses are checked)."""
    names = constants()
    result = {}
    for path in sorted(SOURCES.rglob('*.swift')):
        rel = path.relative_to(SOURCES).as_posix()
        lines = code_lines(path)
        lane_names = [f'{owner}\\.{name}' for lane, owner, name in names if lane == lane_of(rel)]
        uses = re.compile(r'\b(' + '|'.join(lane_names) + r')\b(?!\s*=)') if lane_names else None
        hits = []
        for index, line in enumerate(lines):
            literal = CLAIM.search(line)
            used = uses.search(line) if uses and not re.search(r'static (?:let|var) ', line) else None
            if (literal or used) and unguarded(rel, lines, index):
                hits.append(index + 1)
        if hits:
            result[rel] = hits
    return result


class NoFalseShareClaims(unittest.TestCase):
    def test_every_claim_is_guarded_or_reviewed(self):
        found = scan()
        problems = []
        for rel, hits in found.items():
            if rel not in REVIEWED:
                problems.append(f'{rel}:{hits[0]} claims a share/save/copy with no guard nearby '
                                f'(lines {hits}); guard it with CheinData.samplesAllowed or do the action first')
            elif len(hits) != REVIEWED[rel][0]:
                problems.append(f'{rel}: {len(hits)} unguarded claim lines {hits}, REVIEWED says {REVIEWED[rel][0]}')
        self.assertEqual(problems, [], '\n'.join(problems))

    def test_reviewed_list_has_no_stale_entries(self):
        found = scan()
        stale = [rel for rel in REVIEWED if rel not in found]
        self.assertEqual(stale, [], f'no longer needed in REVIEWED: {stale}')

    def test_guard_is_detected(self):
        # The window rule itself: a claim right after a samplesAllowed check passes, the same claim alone does not.
        guarded = ['if CheinData.samplesAllowed {', '    say("已保存到相册")', '}']
        bare = ['Button {', '    say("已保存到相册")', '}']
        said_before_guard = ['say("已保存到相册")', 'if CheinData.samplesAllowed {}']
        table_then_guard = ['("保存图片", "已保存到相册"),', 'if CheinData.samplesAllowed {}']
        self.assertFalse(unguarded('x', guarded, 1))
        self.assertTrue(unguarded('x', bare, 1))
        self.assertTrue(unguarded('x', said_before_guard, 0))
        self.assertFalse(unguarded('x', table_then_guard, 0))


if __name__ == '__main__':
    unittest.main()
