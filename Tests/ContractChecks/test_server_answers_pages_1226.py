"""allin10-11 (12-26): what the passport, journey, account, settings and growth readers take from the server.

Facts that must stay, each held at one line of the reader. A place where the app reads an answer wrongly is in the
report of the pull request and is not held here, so that its repair does not have to change this file.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def source(name):
    return (ROOT / name).read_text(encoding="utf-8")


class Lines(unittest.TestCase):
    def held(self, name, *lines):
        text = source(name)
        for line in lines:
            with self.subTest(file=name, line=line[:70]):
                self.assertIn(line, text)


class Passport(Lines):
    def test_a_recap_row_without_a_title_or_an_object_is_read(self):
        self.held("Core/RoamPassportTools.swift",
                  "struct Item: Decodable { let id: RoamRecapID; let objectId: RoamToolID?; let title: String?; let occurredAt: String }")

    def test_a_recap_id_may_be_negative_but_not_zero(self):
        self.held("Core/RoamPassportTools.swift",
                  "guard let parsed = Int64(text), parsed != 0, String(parsed) == text else { throw APIError.malformedResponse }")

    def test_an_anniversary_title_may_be_missing(self):
        self.held("Core/RoamPassportTools.swift",
                  "struct Item: Decodable { let id: RoamToolID; let topicId: RoamToolID; let title: String?; let completedAt: String; let year: Int; let yearsAgo: Int }")

    def test_a_goal_may_have_no_progress_and_a_list_no_cursor(self):
        self.held("Core/RoamExplorationGoals.swift",
                  "let startDate: String; let endDateExclusive: String; let progress: Int64?; let state: String",
                  "struct Raw: Decodable { let items: [RoamExplorationGoal.Raw]; let hasMore: Bool; let nextBeforeId: String? }")

    def test_an_export_row_may_miss_its_route_and_time(self):
        self.held("Core/RoamExplorationExport.swift",
                  "let routeVersion: String?; let elapsedSeconds: Int64?; let routeTitle: String?")

    def test_the_names_of_the_summary_and_of_an_exchange(self):
        self.held("Core/RoamPassportHistoryContracts.swift", "enum CodingKeys: String, CodingKey { case trips, distanceM, days, shops }")
        self.held("Core/RoamExperienceMutationContracts.swift", "enum CodingKeys: String, CodingKey { case exchanged, reason, stamp, idempotent }")


class Journey(Lines):
    def test_a_rank_counts_only_when_the_server_says_it_does(self):
        self.held("Core/PostGameReport.swift",
                  'let ranked = (rank["qualified"] as? Bool) == true ? PostGameJSON.int(rank["rank"]) : nil',
                  'guard PostGameJSON.string(object["scope"]) == scope, echoedID == (scopeID ?? ""),')

    def test_a_seat_is_offered_only_to_the_buyer_who_may_write(self):
        self.held("App/PlayerJourneyReadBindings.swift",
                  'let canInvite = object["buyerIsCaller"] as? Bool == true && object["readOnly"] as? Bool == false && (free ?? 0) > 0')

    def test_a_server_fault_of_a_write_is_not_a_refusal(self):
        self.held("Core/JourneyLoopSource.swift", "if let code, let number = Int(code), number >= 500 { return true }")

    def test_a_stamp_page_has_its_numbers(self):
        self.held("Core/RoamExperienceContracts.swift",
                  "guard total >= 0, pageNum > 0, (1...100).contains(pageSize), list.count <= pageSize else { throw APIError.malformedResponse }",
                  "picUrl = try c.decodeIfPresent(String.self, forKey: .picUrl) ?? \"\"")


class Account(Lines):
    def test_the_follow_list_and_the_follow_state(self):
        self.held("Core/ProfileFollowListContracts.swift",
                  'case ownerID = "owner_id", kind, rows, hasMore = "has_more", nextCursor = "next_cursor"')
        self.held("Core/SocialAccountContracts.swift", 'isFollowed = v["isFollow"].flag')

    def test_a_member_who_is_gone_is_known_by_the_sentence_of_the_server(self):
        self.held("App/CheinDataL15AccountProfileLive.swift", 'static let memberGone = "用户不存在或不可用"')

    def test_the_level_and_the_lit_badges(self):
        self.held("Core/GrowthCenterContracts.swift", "level = try growth.growthInteger(.levelNo)")
        self.held("Core/ProfileContracts.swift",
                  "unlocked = try c.decodeIfPresent(ProfileWireBoolean.self, forKey: .unlocked)?.value ?? false")

    def test_the_words_of_an_appeal(self):
        self.held("Core/MemberScoreAppealReadContracts.swift",
                  "public enum MemberScoreAppealStatus: String, Decodable { case open, accepted, rejected }")


class Settings(Lines):
    def test_a_missing_deletion_status_is_unknown_and_never_normal(self):
        self.held("Core/AccountComplianceContracts.swift",
                  "enum CodingKeys: String, CodingKey { case status, blockers, executeAfter, verificationMethod, impact }",
                  'status = try c.decodeIfPresent(String.self, forKey: .status) ?? "UNKNOWN"')

    def test_the_methods_of_the_precheck_win_over_the_single_one(self):
        self.held("Core/MPGap/AccountPublish/AccountPublishGapModels.swift",
                  'if let list = object["availableMethods"], !(list is NSNull) {')

    def test_the_names_of_own_media_and_of_a_merchant_consent(self):
        self.held("Core/OwnMediaReview.swift",
                  "enum CodingKeys: String, CodingKey { case assetId, reviewState, reviewReason, mediaType, createdAt }")
        self.held("Core/AccountComplianceContracts.swift",
                  "case merchantRowId, merchantOwnerMemberId, merchantName, merchantLogo, inAppOptedIn, couponOptedIn")


class Routes(unittest.TestCase):
    def test_the_routes_of_these_pages_are_live_in_the_release_table(self):
        table = source("Core/ChinaReviewedRouteCapability.swift")
        for path in ("/api/monthly-recap", "/api/roam/stamp/list", "/api/topic/list", "/api/registration/list",
                     "/api/user/follow/action", "/api/im/conversations"):
            with self.subTest(path=path):
                self.assertIn(f'"{path}": .liveInProduction', table)


if __name__ == "__main__":
    unittest.main()
