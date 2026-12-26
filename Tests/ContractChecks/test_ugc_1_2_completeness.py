"""App Store Guideline 1.2 (UGC completeness) source and grant verification."""
import json
import re
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class UGC12CompletenessContractTests(unittest.TestCase):
    def read(self, rel: str) -> str:
        return (ROOT / rel).read_text(encoding="utf-8")

    def test_xcstrings_translations_complete_en_and_zh_hans(self):
        data = json.loads(self.read("Resources/UGCSafety.xcstrings"))
        strings = data["strings"]
        self.assertGreaterEqual(len(strings), 25)
        for key, entry in strings.items():
            locs = entry["localizations"]
            self.assertEqual(set(locs.keys()), {"en", "zh-Hans"}, key)
            for lang in ("en", "zh-Hans"):
                unit = locs[lang]["stringUnit"]
                self.assertEqual(unit["state"], "translated", f"{key}.{lang}")
                self.assertTrue(unit["value"].strip(), f"{key}.{lang}")

    def test_both_grant_lists_include_ugc_safety_routes(self):
        china_cap = self.read("Core/ChinaReviewedRouteCapability.swift")
        player_leases = self.read("App/ReviewedPlayerWriteLeases.swift")
        required_routes = [
            "api/v1/community/capabilities",
            "api/v1/community/reports",
            "api/v1/community/appeals",
            "api/topic/report",
            "api/template/report",
            "api/template/personal-report",
            "api/creativesquare/report",
            "api/comment/report",
            "api/club/post/report",
            "api/club/post/comment/report",
            "api/club/governance/cases/report",
            "api/club/governance/cases/appeal",
            "api/merchant/reviews/report",
            "api/team/report",
            "api/external-game/reports",
            "api/mod-owned-report",
            "api/im/report",
            "api/im/block",
            "api/im/unblock",
            "api/native/blacklist/list",
            "api/ai/safety/precheck",
            "api/community-trust/reports/taxonomy",
            "api/community-trust/reports/mine",
        ]
        for route in required_routes:
            self.assertIn(f"/{route}", china_cap, f"ChinaReviewedRouteCapability missing /{route}")
            self.assertIn(route, player_leases, f"ReviewedPlayerWriteLeases missing {route}")

    def test_blocked_content_filtering_and_safety_menus_wired_across_surfaces(self):
        checks = {
            # The injection moved off the retired root into NativeSessionServices, which the app root applies.
            "App/QuestifyApp.swift": ".modifier(NativeSessionServices(session: session))",
            "App/NativeSessionServices.swift": ".environment(\\.ugcSafetyContext, session.makeUGCSafetyContext())",
            "App/SquareBrowserView.swift": "UGCBlockedFilterContainer",
            "App/SquareDetailView.swift": "UGCBlockedFilterContainer",
            "App/TopicDetailView.swift": "UGCSafetyMenuButton",
            "App/TopicReviewsContent.swift": "UGCBlockedFilterContainer",
            "App/TopicXcxSections.swift": "UGCBlockedFilterContainer",
            "App/ActivityDetailView.swift": "UGCSafetyMenuButton",
            "App/ActivityReviewsSection.swift": "UGCBlockedFilterContainer",
            "App/ClubCommunityViews.swift": "UGCBlockedFilterContainer",
            "App/ClubPostDiscussion.swift": "UGCBlockedFilterContainer",
            "App/ClubChannelMessagingView.swift": "ugcSafety?.blockedStore.blockedMemberIDs",
            "App/MessagingHomeView.swift": "UGCBlockedFilterContainer",
            "App/MessagingHistoryView.swift": "UGCBlockedFilterContainer",
            "App/IMConversationSafetyViews.swift": "ugcSafety?.blockedStore.recordLocalBlock",
            # Profile 举报 / 拉黑 moved from UGCProfileSafetyActionsSection into the ⋯ menu (462e09b2d, QA-153).
            "App/SocialPublicProfileView.swift": 'UGCReportSheet(presentation: target, title: "ugc.safety.sheet.reportMember")',
            "App/MemberIdentityAvatarView.swift": "UGCReviewSafetyFooter",
            "App/DiscoveryTemplateDetailView.swift": "UGCSafetyMenuButton",
            "App/PublicMerchantReviewsView.swift": "UGCBlockedFilterContainer",
            "App/WorkshopPurchasedLibraryView.swift": "UGCSafetyMenuButton",
            "App/RoamNearbyParityExtras.swift": "UGCReviewSafetyFooter",
        }
        for path, token in checks.items():
            self.assertIn(token, self.read(path), f"{path} missing {token}")
        profile = self.read("App/SocialPublicProfileView.swift")
        self.assertIn("@Environment(\\.ugcSafetyContext) private var profileSafety", profile)
        menu = profile.split("@ViewBuilder private func profileMoreMenu(_ profile: SocialPublicProfile) -> some View {", 1)[1].split("\n        } label: {\n", 1)[0]
        for token in ("reportTarget = UGCReportPresentationTarget(", "target: .member(memberID: memberID),",
                      "if let profileSafety, isOtherProfile(profile), profileSafety.canActOnAuthor(memberID: profile.id) {",
                      "confirmProfileBlock = true", "Task { await setProfileBlocked(false, profile: profile) }",
                      'accessibilityIdentifier("social.profile.block")', 'accessibilityIdentifier("social.profile.unblock")'):
            self.assertIn(token, menu)
        self.assertIn("Task { await setProfileBlocked(true, profile: profile) }", profile)
        self.assertIn(".cySheet(item: $reportTarget) { target in", profile)

    def test_appsession_ratchet_not_violated(self):
        lines = len(self.read("App/AppSession.swift").splitlines())
        self.assertLessEqual(lines, 8171)

    def test_no_safety_action_hides_its_failure(self):
        """`try? await …blockUser(…)` made a refused request look like a success."""
        hidden = re.compile(
            r"try\?\s*await\s+[\w.?!]*\.(?:blockUser|unblockUser|submitReport|report\w*|mute\w*|unmute\w*"
            r"|follow\w*|unfollow\w*|setFollow|leave\w*|quit\w*)\("
        )
        self.assertTrue(hidden.search("try? await safety?.unblockUser(memberID: 1)"))
        for folder in ("App", "CheinUI/Sources"):
            for path in sorted((ROOT / folder).rglob("*.swift")):
                found = hidden.search(path.read_text(encoding="utf-8"))
                self.assertIsNone(found, f"{path.relative_to(ROOT)}: {found and found.group()}")


if __name__ == "__main__":
    unittest.main()
