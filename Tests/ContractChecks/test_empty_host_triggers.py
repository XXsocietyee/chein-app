"""QA-1226 / QA-520: a trigger (`onAppear`, `task`, `onChange`, `toolbar`, `sheet`, …) must not hang on a view that can be
empty, because SwiftUI never runs it there. The checker is check_empty_host_triggers.py; the findings are written up in
docs/qa/qa-1226-dead-triggers.md.

Every hit over App/ and CheinUI/Sources must be listed once below, keyed `path::Type::host` (lines move, keys do not):
- ALLOWED: judged harmless, with the reason.
- KNOWN_OPEN: a real finding of the report, still open. Repair it, then delete the line (the stale-entry test says so).
- SUSPECTED: not proven either way (report section "Suspicions").
A new hit that is in no list fails `test_every_hit_is_listed`.
"""
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import check_empty_host_triggers as check  # noqa: E402

# Real findings of docs/qa/qa-1226-dead-triggers.md, still open on this branch.
KNOWN_OPEN = {
    "App/ClubDetailQuickActions.swift::ClubManageQuickActions::Group": "F1",
    "App/ClubOperationsViews.swift::ClubOperationsProfileForm::Section": "F2",
    "App/PlayAreaPopupCloseSurfaces.swift::OfficialAttendanceSectionView::Group": "F3",
    "App/ClubTopicDirectorMount.swift::ClubTopicDirectorEmbeddedMount::content": "F4",
    "App/MemberTemplateDetailView.swift::MemberTemplateDetailView::Group": "F5",
    "App/FreeExploreBundleReadEntry.swift::FreeExploreBundleReadDestination::Group": "F6",
    "App/PlayerJourneyViews.swift::ParticipationFreeExploreBundlePage::Group": "F7",
    "App/NativeAttributeAuthorConditionEditor.swift::NativeAttributeAuthorConditionCatalogDestination::Group": "F8",
    "App/NativeAttributeAuthorProjectHost.swift::NativeAttributeAuthorPublishedDestination::Group": "F9",
    "App/PlayerGapViews.swift::OfficialSignupCommandSection::Group": "F10",
    "App/PlayerGapViews.swift::OfficialRoamActiveCardView::Group": "F11",
    "App/ClubOpsMemberActionCard.swift::ClubOpsMemberActionCard::Group": "F12",
    "App/ClubTopicDirectorOpsSections.swift::ClubTopicGenericOpsSection::Group": "F13",
    "App/ClubTopicDirectorOpsSections.swift::ClubTopicPlanFallbackSection::Group": "F14",
    "App/TeamSocialViews.swift::TeamSocialDirectorSection::Group": "F15",
    "App/CoopListParitySections.swift::CoopChapterApplicationSection::Group": "F16",
    "App/CoopListParitySections.swift::CoopOfficialInviteSection::Group": "F17",
    "App/MerchantWorkbenchProjectCards.swift::MerchantWorkbenchProjectCards::Group": "F18",
    "App/MerchantDecorR8Parity.swift::MerchantInactiveApplyAction::Group": "F19",
    "App/PlayerGapViews.swift::MerchantCityNodeFavoriteRow::Group": "F20",
    "App/TopicTeamsCard.swift::TopicTeamsCard::Group": "F21",
    "App/TopicLocationTodosSection.swift::TopicLocationTodosSection::Group": "F22",
    "App/SocialRoamMounts.swift::UnifiedSearchEntry::Group": "F23",
    "App/RoamNearbyParityExtras.swift::RoamPlaceExtrasMount::Group": "F24",
    "App/MPGap/XmasHunt/XmasHuntEntry.swift::XmasHuntEntrySection::Group": "F25",
    "App/MPGap/PlayerContent/PlayerContentRound2Views.swift::SocialArticleRemoteImage::Group": "F26",
    "App/PlayTeamBackpackView.swift::PlayTeamBackpackSections::Group": "F27",
    "App/PlayCompletedHistorySection.swift::PlayCompletedHistorySection::Group": "F28",
    "App/PlayerGapViews.swift::TeamTrailSection::Group": "F29",
    "App/SettingsInvoiceEntry.swift::SettingsInvoiceEntry::content": "F30",
    "App/RoamHistoryRemoteStatusBanner.swift::RoamHistoryRemoteStatusBanner::Group": "F31",
    "App/DesignSystem/CYSquareRouteMapCard.swift::CYSquareRouteMapCard::Group": "F32",
    "App/PlayThemePresentation.swift::PlayThemeReplayButton::Group": "F33",
    "App/PlayJourneyContentViews.swift::PlayAmbientView::Group": "F34",
    "App/MerchantDecorR8Parity.swift::MerchantDecorGalleryCount::Group": "F35",
    "App/TopicTemplateUseSection.swift::TopicTemplateNodeCredit::Group": "F36",
    "App/CreatorStudioMount.swift::CreatorStudioEntrySection::Group": "F37",
    "App/MPPassEntries.swift::MPPassExploreCard::Group": "F38",
    "App/MPPassEntries.swift::MPPassAnchorRow::Group": "F39",
}

# Not proven by reading (report section "Suspicions").
SUSPECTED = {
    "App/ClubLeadPrimaryActionView.swift::ClubLeadPrimaryActionSection::Section": "S1",
    "App/CoopInviteSupplyStationSection.swift::CoopInviteSupplyStationSection::Group": "S2",
    "App/MerchantLedgerRedemptionsSection.swift::MerchantLedgerRedemptionsSections::Group": "S3",
    "App/MerchantLedgerPP5Parity.swift::PP5LedgerRedemptionsPage::Group": "S3",
    "App/NativeR2/Games/NativeGameKitsC.swift::NativeGameAccusationKit::Group": "S4",
    "App/RoamPOIActions.swift::RoamPOIActionRows::Group": "S5",
    "App/SquareXcxPostCard.swift::SquareXcxUpcomingStrip::Group": "S6",
    "App/PlayerGapViews.swift::AssetCreditText::Group": "S7",
    "CheinUI/Sources/L08Clubs/MeetupAlbumPage.swift::MeetupAlbumPage::content": "S8",
    "CheinUI/Sources/L18Publish/Studio2InviteJoinScreen.swift::Studio2InviteJoinScreen::content": "S8",
    "CheinUI/Sources/L18Publish/Studio2InviteScreen.swift::Studio2InviteScreen::content": "S8",
    "CheinUI/Sources/L18Publish/Studio2PublicScreen.swift::Studio2PublicScreen::content": "S8",
}

# Judged harmless: the host is empty only where the trigger has nothing to do.
ALLOWED = {
    "App/AccountView.swift::AccountRoleSections::Group":
        "navigationDestination is pushed only from the rows of this group; with the gates off there is no row to tap",
    "App/ApprovedReleaseOriginalRecovery.swift::ApprovedReleaseOriginalRecoverySection::Section":
        "the controller lifecycle matters only while an opening / original row is shown",
    "App/ClubFEReferenceSettlementHost.swift::ClubFEReferenceSettlementHost::Group":
        "starts in .loading (skeleton row); empty only after a read with no items",
    "App/ClubMerchantDiscoveryView.swift::ClubMerchantDiscoveryView::Group":
        "gated on the caller's scope.canRead; nothing may be read without it",
    "App/ClubPayoutReceiverView.swift::ClubDirectLedgerSection::Group":
        "empty only when reads are closed or after a club ledger read with no rows",
    "App/ClubPostDiscussion.swift::ClubPostDiscussionPanel::Group":
        "`active` starts true; empty only after collapse or when the post is no longer current",
    "App/ClubRoleAssignmentPicker.swift::ClubRoleAssignmentPicker::Group":
        "never empty in practice: skeleton until a permit, then the error row or the refresh row",
    "App/ClubRoleAssignmentRecoverySection.swift::ClubRoleAssignmentRecoverySection::Section":
        "gated on the injected `configured`; no restore without it",
    "App/ClubRoleRevocationRecoverySection.swift::ClubRoleRevocationRecoverySection::Section":
        "gated on the injected `configured`; no restore without it",
    "App/CoopFinanceProfitView.swift::CoopFinanceFundsStagesSection::Section":
        "skeleton row whenever a wallet scope exists; empty only without a scope (nothing to read)",
    "App/CooperationBrowserView.swift::CooperationBrowserView::topicFilterSection":
        "the topic seed only filters the inbox's own topics; when they arrive the section appears and seeds",
    "App/CooperationContextualViews.swift::CoopInviteReceiptSections::Group":
        "the task reads only when showsRequests, and the rows appear (and the task runs) when it turns true",
    "App/DesignSystem/CYBurst.swift::CYBurst::Group":
        "decorative particles, off under Reduce Motion / the light budget on purpose",
    "App/DiscoveryTemplateDetailView.swift::DiscoveryTemplateDetailView::Group":
        "the last `else if let` is exhaustive after the loading and error branches",
    "App/ExploreCompletionView.swift::ExploreCompletionEntry::Group":
        "gated on the provider and order inputs; the pushed page opens only from its row",
    "App/FreeExploreBundleReadEntry.swift::FreeExploreBundleReadEntry::Group":
        "gated on the provider and order inputs; the pushed page opens only from its row",
    "App/MPGap/AccountPublish/AccountPublishR8Mounts.swift::TeamDetailApplicantsHost::Group":
        "`hidden` starts false; the block hides only after the server says so",
    "App/MerchantOperatorInvitationReceiptView.swift::MerchantOperatorInvitationReceiptView::Group":
        "metadata is the owner's state, not read here; without it there is nothing to show or retire",
    "App/MerchantVerifyRecordsSections.swift::MerchantVerifyRecordsTodaySection::Group":
        "starts in .loading; .hidden only after the read says it is not offered",
    "App/NativeAttributeAuthorProjectHost.swift::NativeAttributeAuthorProjectEntrySection::Group":
        "gated on fullEdit; it closes presentations that open only from its rows",
    "App/NativeChannelNotificationConversationView.swift::NativeChannelNotificationStatusSection::Section":
        "only resets a confirmation that lives in its own rows",
    "App/PlayPlayerTeamStatusView.swift::PlayPlayerTeamStatusView::Group":
        "empty only in .empty, where there is no team status to publish; turning empty runs onDisappear",
    "App/PlayRuntimeGapViews.swift::PlayTopicPrepSection::Group":
        "gated on the injected topic client; nothing can be read without it",
    "App/PlayerParityBViews.swift::SharedRunControlSection::Group":
        "empty only without a service; P42 already puts a skeleton row in front of the first read",
    "App/PlayerParityBViews.swift::SharedRunControlEntry::Group":
        "empty only without a service; P42 skeleton row before the probe",
    "App/PlayerParityBViews.swift::CircleThemeHostSection::Group":
        "empty only without a service; skeleton row before the probe",
    "App/ProfileBadgesView.swift::ProfileBadgesView::page":
        "the last `else if let wall` is exhaustive (wall == nil is the loading branch)",
    "App/ProfileFavoriteRemovalView.swift::ProfileFavoriteRemovalEntry::Group":
        "gated on the caller's availability; the triggers only record and retire its own presentation",
    "App/ProfileFavoriteRemovalView.swift::ProfileFavoriteRecoverySection::Group":
        "gated on the caller's availability; the triggers only record and retire its own presentation",
    "App/ProfileSelfMedalsSection.swift::ProfileSelfMedalsSection::Group":
        "gated on the injected context; nothing to read without it",
    "App/ProfileSelfOrdersSection.swift::ProfileSelfOrdersSection::Group":
        "gated on reader.isCurrentContext; a stale context must not read",
    "App/ProfileSelfProjectsSection.swift::ProfileSelfProjectsSection::Group":
        "gated on reader.isCurrentContext; a stale context must not read",
    "App/ProjectNodeTemplateCreationField.swift::ProjectNodeTemplateCreationHost::Group":
        "closes a selector that is open only while its rows are shown",
    "App/ProjectTeamConfigurationEditor.swift::ProjectTeamConfigurationEntry::Section":
        "controller sync / retire only matter while its rows are shown",
    "App/ProjectTopicMediaHost.swift::ProjectTopicMediaHost::Section":
        "controller sync / retire only matter while its rows are shown",
    "App/SessionRestorationRetrySection.swift::SessionRestorationRetrySection::Group":
        "cancels a retry that is offered only while its row is shown",
    "App/SocialAccountComponents.swift::SocialReadScreen::Group":
        "the last `else if let value` is exhaustive after the skeleton (loadedKey != key) and error branches",
    "App/SquareComponents.swift::SquareThreadsMediaStrip::Group":
        "invalidates a selection that exists only while there are sources",
    "App/TemplateAdditionalSampleBrowserView.swift::TemplateAdditionalSamplePresentationView::Group":
        "the toolbar belongs to the presentation it gates; nothing to close when it is not visible",
    "App/TemplateAdoptionViews.swift::TemplateLocationTodosSection::Group":
        "the read was already moved to an always-present host (line 71); sheet and toolbar need the rows",
    "App/TemplateSampleBrowserView.swift::TemplateSamplePresentationView::Group":
        "the toolbar belongs to the presentation it gates; nothing to close when it is not visible",
    "App/TicketWalletTeamView.swift::TicketWalletTeamEntrySection::Group":
        "gated on context, sign-in and configuration inputs; the push opens only from its row",
    "App/TopicDetailView.swift::TopicDetailView::Group":
        "skeleton until the first read for the key; EmptyView only after an .empty answer",
    "CheinUI/Sources/L11Checkout/Chrome.swift::L11SheetStage::level":
        "real pattern, but L11SheetStage is mounted only in the preview catalogue (L11CheckoutRoot.preview, PR #1104)",
    "CheinUI/Sources/L15Account/MyDataCopyScreen.swift::MyDataCopyShareSheet::EmptyView":
        "non-iOS fallback only (#else of the UIKit share sheet)",
    "CheinUI/Sources/L20Play/Explore.swift::LaneLayer::Group":
        "gated on `active`, and the onChange itself returns when not active",
}

SCANNED = [os.path.join(ROOT, "App"), os.path.join(ROOT, "CheinUI", "Sources")]


def key(path, owner, host):
    return f"{os.path.relpath(path, ROOT).replace(os.sep, '/')}::{owner}::{host}"


class CheckerTests(unittest.TestCase):
    def hits(self, source):
        with tempfile.TemporaryDirectory() as folder:
            name = os.path.join(folder, "Page.swift")
            with open(name, "w", encoding="utf-8") as handle:
                handle.write(source)
            found, _ = check.scan([folder])
        return [(host, trigger) for _, _, host, trigger, _ in found]

    QA520 = """
struct Kit: View {
    var body: some View {
        Group {
            kickerSection
                .onAppear { start() }
                .onChange(of: key, initial: true) { _, _ in publish(action) }
            Text("x")
        }
    }
    @ViewBuilder private var kickerSection: some View {
        if let kicker { Section { Text(kicker) } }
    }
}
"""

    def test_flags_the_qa520_shape(self):
        self.assertIn(("kickerSection", "onAppear"), self.hits(self.QA520))

    def test_accepts_the_qa520_repair(self):
        repaired = self.QA520.replace("kickerSection\n                .onAppear", "container(rows)\n                .onAppear")
        self.assertNotIn(("kickerSection", "onAppear"), self.hits(repaired))

    def test_flags_a_load_on_a_group_that_shows_only_the_loaded_value(self):
        source = """
struct Card: View {
    @State private var card: Int?
    var body: some View {
        Group {
            if let card { Text("\\(card)") }
        }
        .task { card = await load() }
    }
}
"""
        self.assertEqual(self.hits(source), [("Group", "task")])

    def test_an_else_or_a_header_keeps_the_host(self):
        with_else = "struct A: View { var body: some View { Group { if x { Text(\"a\") } else { ProgressView() } }.task { } } }"
        header = "struct B: View { var body: some View { Section { if x { Text(\"a\") } } header: { Text(\"h\") }.onAppear { } } }"
        empty_header = ("struct C: View { var body: some View { Section { if x { Text(\"a\") } } header: { if y { Text(\"h\") } }"
                        ".onAppear { } } }")
        self.assertEqual(self.hits(with_else), [])
        self.assertEqual(self.hits(header), [])
        self.assertEqual(self.hits(empty_header), [("Section", "onAppear")])

    def test_switch_with_an_empty_case(self):
        source = ("struct D: View { var body: some View { Group { switch p {\n case .idle: EmptyView()\n"
                  " case .ready: Text(\"r\")\n } }.task { await load() } } }")
        self.assertEqual(self.hits(source), [("Group", "task")])

    def test_escape_hatch_and_parameter_names(self):
        hatch = ("struct E: View { var body: some View {\n// empty-host-ok: only resets its own rows\n"
                 "Group { if x { Text(\"a\") } }.onDisappear { } } }")
        modifier = ("struct F: ViewModifier { func body(content: Content) -> some View { content.onAppear { } }\n"
                    "@ViewBuilder var content: some View { if x { Text(\"a\") } } }")
        self.assertEqual(self.hits(hatch), [])
        self.assertEqual(self.hits(modifier), [])

    def test_the_repaired_qa520_kits_stay_clean(self):
        found, _ = check.scan([os.path.join(ROOT, "App", "NativeR2", "Games", name) for name in
                               ("NativeGameSensorKit.swift", "NativeGameTimedKit.swift", "NativeGameScreenHost.swift")])
        self.assertEqual(found, [])


class TreeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        found, cls.scanned = check.scan(SCANNED)
        cls.hits = {}
        for path, line, host, trigger, owner in found:
            cls.hits.setdefault(key(path, owner, host), f"{os.path.relpath(path, ROOT)}:{line} .{trigger}")

    def test_scanned_the_tree(self):
        self.assertGreater(self.scanned, 500)

    def test_lists_do_not_overlap(self):
        self.assertFalse(set(ALLOWED) & set(KNOWN_OPEN) | set(ALLOWED) & set(SUSPECTED) | set(KNOWN_OPEN) & set(SUSPECTED))
        self.assertTrue(all(reason.strip() for reason in ALLOWED.values()))

    def test_every_hit_is_listed(self):
        listed = set(ALLOWED) | set(KNOWN_OPEN) | set(SUSPECTED)
        new = sorted(f"{where}  ({k})" for k, where in self.hits.items() if k not in listed)
        self.assertEqual(new, [], "a trigger hangs on a view that can be empty (QA-520): move it onto a view that is always "
                                  "there, or list it in ALLOWED with the reason")

    def test_no_stale_entries(self):
        stale = sorted(k for k in list(ALLOWED) + list(KNOWN_OPEN) + list(SUSPECTED) if k not in self.hits)
        self.assertEqual(stale, [], "repaired or moved: delete these lines (and close the finding in the report)")


if __name__ == "__main__":
    unittest.main()
