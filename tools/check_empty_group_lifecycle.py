#!/usr/bin/env python3
"""A `Group { if … }` with no else can be empty, and an empty view never appears: a `.task`, `.onAppear` or
`.onReceive` on it never runs, so whatever that modifier was meant to load never shows (r17 team page review:
three views waited for data they could only get from their own task). Keep the read alive with a concrete root,
e.g. `ZStack { Color.clear.frame(height: 0); if … }`.

Scans App/, Core/ and CheinUI/Sources. Exit 1 when a file has more than KNOWN allows."""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
LIFE = re.compile(r'^\s*\.(task|onAppear|onReceive)\b')
# Per-file count of such Groups already on ui/batch-1222-b18 (a ratchet: a file may only go down). Lower a count when a
# view is fixed. Audit of these: docs/delivery/r17-port/EMPTY-GROUP.md.
KNOWN = {
    'App/ClubDetailQuickActions.swift': 1,
    'App/ClubMerchantDiscoveryView.swift': 1,
    'App/ClubOpsMemberActionCard.swift': 1,
    'App/ClubPayoutReceiverView.swift': 1,
    'App/ClubPostDiscussion.swift': 1,
    'App/ClubPostPlayPreview.swift': 1,
    'App/ClubTopicDirectorOpsSections.swift': 1,
    'App/CoopInviteSupplyStationSection.swift': 1,
    'App/CoopListParitySections.swift': 2,
    'App/CooperationContextualViews.swift': 1,
    'App/CreatorStudioMount.swift': 1,
    'App/DesignSystem/CYBurst.swift': 1,
    'App/DiscoveryTemplateDetailView.swift': 1,
    'App/FreeExploreBundleReadEntry.swift': 1,
    'App/IMCardPreviewViews.swift': 1,
    'App/MPGap/AccountPublish/AccountPublishR8Mounts.swift': 1,
    'App/MPGap/PlayerContent/PlayerContentRound2Views.swift': 1,
    'App/MPPassEntries.swift': 2,
    'App/MarketingConsentOfferRow.swift': 1,
    'App/MemberTemplateDetailView.swift': 1,
    'App/MerchantCustomerDetailSections.swift': 1,
    'App/MerchantDecorR8Parity.swift': 2,
    'App/MerchantOperatorInvitationReceiptView.swift': 1,
    'App/MerchantWorkbenchProjectCards.swift': 1,
    'App/NativeAttributeAuthorConditionEditor.swift': 1,
    'App/OfficialOrganizerConsoleView.swift': 1,
    'App/PlatformConsumerViews.swift': 1,
    'App/PlayAreaPopupCloseSurfaces.swift': 1,
    'App/PlayCompletedHistorySection.swift': 1,
    'App/PlayCreatorTailViews.swift': 1,
    'App/PlayRuntimeGapViews.swift': 2,
    'App/PlayThemePresentation.swift': 1,
    'App/PlayerGapViews.swift': 5,
    'App/PlayerJourneyViews.swift': 1,
    'App/PlayerParityBViews.swift': 3,
    'App/ProfileFavoriteRemovalView.swift': 1,
    'App/ProfileOrderSourceDetailSections.swift': 1,
    'App/ProfileSelfMedalsSection.swift': 1,
    'App/ProfileSelfOrdersSection.swift': 1,
    'App/ProfileSelfProjectsSection.swift': 1,
    'App/RoamHistoryRemoteStatusBanner.swift': 1,
    'App/RoamNearbyParityExtras.swift': 1,
    'App/SocialRoamMounts.swift': 1,
    'App/SquareBrowserView.swift': 1,
    'App/SquareDetailView.swift': 3,
    'App/SquareXcxPostCard.swift': 1,
    'App/TicketWalletDetailView.swift': 1,
    'App/TicketWalletTeamView.swift': 1,
    'App/TopicLocationTodosSection.swift': 1,
    'App/TopicTeamsCard.swift': 1,
    'App/TopicTemplateUseSection.swift': 1,
    'CheinUI/Sources/L03RoamLive/PlaceCardVisitors.swift': 1,
    'CheinUI/Sources/L15Account/PrivacyYourData.swift': 1,
}


def strip(line):
    return re.sub(r'"(?:\\.|[^"\\])*"', '""', line).split('//')[0]


def close_of(lines, start):
    depth = 0
    for k in range(start, len(lines)):
        c = strip(lines[k])
        depth += c.count('{') - c.count('}')
        if depth == 0 and k > start:
            return k
    return len(lines) - 1


def may_be_empty(lines, i, k):
    """The Group body is one top-level `if` chain that can draw nothing: no final else, or a branch that is only
    `EmptyView()` (an EmptyView never appears either; checked with a small SwiftUI program on macOS)."""
    body = [l for l in lines[i + 1:k] if l.strip() and not l.strip().startswith('//')]
    if not body or not re.match(r'\s*if\b', body[0]):
        return False
    depth, final_else, empty_branch = 0, False, False
    for n, line in enumerate(body):
        c = strip(line)
        if depth == 0 and n > 0 and not re.match(r'\s*\}?\s*else\b', c):
            return False  # a second top-level view: the Group is never empty
        if re.search(r'\{\s*EmptyView\(\)\s*\}', c) or (depth >= 1 and c.strip() == 'EmptyView()'):
            empty_branch = True
        if re.search(r'\belse\s*\{', c) and not re.search(r'\belse\s+if\b', c) and depth <= 1:
            final_else = True
        depth += c.count('{') - c.count('}')
    return empty_branch or not final_else


def lifecycle_after(lines, k):
    m = k + 1
    while m < len(lines) and lines[m].strip().startswith('.'):
        if LIFE.match(lines[m]):
            return m
        d = 0
        for n in range(m, len(lines)):
            c = strip(lines[n])
            d += c.count('{') + c.count('(') - c.count('}') - c.count(')')
            if d <= 0:
                m = n + 1
                break
        else:
            return None
    return None


def scan(path):
    lines = path.read_text(encoding='utf-8', errors='ignore').split('\n')
    for i, line in enumerate(lines):
        if not re.search(r'(^|[^\w.])Group\s*\{\s*$', line):
            continue
        k = close_of(lines, i)
        if may_be_empty(lines, i, k) and lifecycle_after(lines, k) is not None:
            yield i + 1


def main():
    total, bad = 0, 0
    for top in ('App', 'Core', 'CheinUI/Sources'):
        for path in sorted((ROOT / top).rglob('*.swift')):
            rel = path.relative_to(ROOT).as_posix()
            lines = list(scan(path))
            total += len(lines)
            if len(lines) > KNOWN.get(rel, 0):
                bad += 1
                where = ', '.join(str(n) for n in lines)
                print(f'{rel}: {len(lines)} Group {{ if … }} without else carrying .task/.onAppear/.onReceive (lines {where}), '
                      f'{KNOWN.get(rel, 0)} allowed; it never runs while the Group is empty')
    print(f'check_empty_group_lifecycle: {total} found, {bad} file(s) over the ratchet')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
