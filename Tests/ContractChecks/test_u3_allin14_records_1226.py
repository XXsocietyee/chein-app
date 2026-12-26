"""allin14 records (12-26): mini-program gaps on participation-detail and market-gift.

One class per point. Each test reads the Swift source the way the other contract checks do.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = 'CheinUI/Sources/L12Passes/L12PassesData.swift'
DETAIL = 'CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift'
CATALOG = 'CheinUI/Sources/L12Passes/Catalog.swift'
GIFT = 'CheinUI/Sources/L12Passes/GiftScreen.swift'
LIVE = 'App/CheinDataL12PassesLive.swift'


def read(path):
    return (ROOT / path).read_text()


def code_only(text):
    """Swift source without line comments, so a comment never satisfies a wiring check."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, start):
    """The braced block that opens at the first `{` after `start`."""
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced block after ' + start)


class OrientScoreFromTheRecord(unittest.TestCase):
    """(1) 本次定向成绩 opens orient-score only for a finished record that carries both ids."""

    def test_record_carries_score_ids_with_defaults(self):
        data = code_only(read(DATA))
        self.assertIn('public let scoreTopicID: String', data)
        self.assertIn('public let scoreActivityID: String', data)
        self.assertIn('scoreTopicID: String = "", scoreActivityID: String = ""', data)
        params = body_of(data, 'public var scoreParams')
        self.assertIn('!scoreTopicID.isEmpty, !scoreActivityID.isEmpty', params)
        self.assertIn('"topicId": scoreTopicID, "activityId": scoreActivityID', params)

    def test_protocol_member_has_a_default(self):
        data = code_only(read(DATA))
        self.assertIn('func orientScorePage(topicID: String, activityID: String) -> AnyView?\n', data)
        self.assertIn('func orientScorePage(topicID: String, activityID: String) -> AnyView? { nil }', data)

    def test_row_is_live_only_completed_and_openable(self):
        detail = code_only(read(DETAIL))
        gate = body_of(detail, 'private var liveScore')
        self.assertIn('live == "completed"', gate)
        self.assertIn('feed.scoreParams', gate)
        self.assertIn('L12OrientScore.canOpen(params)', gate)
        self.assertIn('session.open(L12OrientScore.pageID,', detail)
        self.assertIn('params: ["topicId": score.topic, "activityId": score.activity]', detail)
        # The id-less sample row stays behind `feed == nil`.
        self.assertIn('if feed == nil {\n                        L12PaperSection(title: L12Copy.roleScore.text(lang))', detail)

    def test_lane_draws_the_app_page_only_with_ids(self):
        catalog = code_only(read(CATALOG))
        start = catalog.index('case L12OrientScore.pageID:')
        case = catalog[start:catalog.index('default:', start)]
        self.assertIn('static let pageID = "participation-score"', catalog)
        self.assertIn('L12OrientScore.page(params)', case)
        self.assertIn('L12HandoffScreen(pageID: "orient-score"', case)
        page = body_of(catalog, 'static func page(_ params')
        self.assertIn('params["topicId"]', page)
        self.assertIn('params["activityId"]', page)
        self.assertIn('data.orientScorePage(topicID: topic, activityID: activity)', page)

    def test_app_uses_the_core_owner_rule_and_the_reviewed_page(self):
        live = code_only(read(LIVE))
        detail = body_of(live, 'func participation(id: String)')
        self.assertIn('ParticipationOrientScoreEntry.request(detail, accountID: session.account?.id)', detail)
        page = body_of(live, 'func orientScorePage(topicID: String, activityID: String)')
        self.assertIn('OrientScoreDeepLinkScreen(session: session, topicID: topic, activityID: activity)', page)
        self.assertIn('topic > 0', page)
        self.assertIn('activity >= 0', page)
        # The list read stays without score ids (no registration info per row).
        listing = body_of(live, 'func participations()')
        self.assertNotIn('score:', listing)



class GiftOpensWhatTheServerNamed(unittest.TestCase):
    """(3) 查看 after a claim opens that registration; 去玩 after a one-theme code opens that theme."""

    def test_claim_case_carries_the_ids(self):
        data = code_only(read(DATA))
        self.assertIn('case claimed\n', data)
        self.assertIn('case claimedOpening(registrationID: String?, topicID: String?)', data)
        digits = body_of(data, 'static func digits(')
        self.assertIn('value > 0, String(value) == text', digits)

    def test_dock_opens_the_named_page_else_the_old_one(self):
        gift = code_only(read(GIFT))
        dock = body_of(gift, 'private var dock')
        self.assertIn('if let topic = claimedTopic {', dock)
        self.assertIn('session.open(CheinLink.to("topic-detail"), params: ["id": topic])', dock)
        self.assertIn('session.open(CheinLink.to("market-library"))', dock)
        self.assertIn('if let registration = claimedRegistration {', dock)
        self.assertIn('session.open(CheinLink.to("order-detail"), params: ["id": registration])', dock)
        self.assertIn('session.open(CheinLink.to("participation-list"))', dock)
        apply = body_of(gift, 'private func applyLive')
        self.assertIn('case .claimedOpening(let registrationID, let topicID):', apply)
        self.assertIn('claimedRegistration = L12Live.digits(registrationID)', apply)
        self.assertIn('claimedTopic = L12Live.digits(topicID)', apply)

    def test_app_keeps_the_server_ids_and_sends_once(self):
        live = code_only(read(LIVE))
        claim = body_of(live, 'func claimGift(token giftToken: String)')
        self.assertIn('case .claimed(let registrationID):', claim)
        self.assertIn('return .claimedOpening(registrationID: registrationID, topicID: nil)', claim)
        self.assertEqual(claim.count('source.claim('), 1)
        redeem = body_of(live, 'func redeemCode(_ code: String)')
        self.assertIn('Self.singleTopic(envelope.dataJSON)', redeem)
        self.assertEqual(redeem.count('source.redeemPlatformCode('), 1)
        single = body_of(live, 'static func singleTopic(')
        self.assertIn('list.count == 1', single)
        self.assertIn('object["topicIds"]', single)

if __name__ == '__main__':
    unittest.main()
