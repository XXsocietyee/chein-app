"""taps-1226 (ui-1): what a tap of the six lanes opens, and the locks that make two quick taps one request.
One line of code per row: the file, the line and what it holds. A changed line is fine when the tap still ends there;
then change the row with it."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
UI = 'CheinUI/Sources/'

# The tap names its page and hands over the id that page reads.
OPENS = [
    ('L01Frame/L01MeLive.swift', 'action: { session.open("order-detail", params: ["id": order.id]) }', 'an order row opens that order'),
    ('L01Frame/L01MeLive.swift', '{ session.open("follow-list", params: ["tab": "1"]) }', '粉丝 opens the followers'),
    ('L01Frame/L01HomeA1.swift', 'session.open(card.isActivity ? "activity-detail" : "topic-detail", params: isSample ? [:] : ["id": card.id])', 'a home card opens its own page'),
    ('L01Frame/L01Clubs.swift', 'session.open("club-detail", params: ["id": club.id])', 'a club row opens that club'),
    ('L01Frame/L01PostFeed.swift', 'session.open("club-detail", params: ["id": String(clubID)])', 'a club post opens its club'),
    ('L01Frame/L01Template.swift', 'theme ? "topic-template-detail" : "template-detail"', 'a theme and a game open different pages'),
    ('L01Frame/L01Roam.swift', 'session.open(activity.page, params: ["id": activity.id])', 'a card of 附近活动 opens its event or theme'),
    ('L01Frame/L01RoamPassportPane.swift', 'guest ? "login" : page', 'a guest is asked to sign in'),
    ('L03RoamLive/OfficialViews.swift', 'chrome.go(CheinLink.to("roam-start"), params: ["id": route.id])', '沿这条线路漫游 hands the route over'),
    ('L03RoamLive/RoamStartView.swift', 'chrome.go(CheinLink.to("roam-session"), params: L03StartLive.sessionParams(', 'GO opens the walk with the picked route'),
    ('L03RoamLive/RoamNearbyView.swift', 'chrome.go(CheinLink.to("team-detail"), params: ["teamId": team.id])', '进入队伍 names its team'),
    ('L04Passport/HistoryPage.swift', 'session.open(CheinLink.to("roam-record"), state: "normal", params: ["ts": run.id])', 'a walk row opens its record'),
    ('L04Passport/L04Chrome.swift', 'case "official-detail": return .officialEvent', '官方活动 never opens a page without an id'),
    ('L05Journey/JourneyReportExtras.swift', 'l05.open(CheinLink.to("activity-detail") + "?id=\\(nearby.activityID)")', 'the nearby card opens its own event'),
    ('L13Orders/OrderDetailView.swift', 'session.go("journey-seats", params: ["registrationId": registration])', '管理席位 opens the lobby of this order'),
    ('L19Games/L19FinishRecord.swift', 'model.go("journey-report", params: report)', '查看成绩 opens the report of this run'),
    ('L15Account/SettingsScreen.swift', 'hub.go(CheinLink.to("address-list"))', '参与人信息 opens its list'),
    ('L15Account/UserProfileScreen.swift', 'hub.go("im-chat", params: ["conversation": String(conversation)])', '发消息 opens the real conversation'),
    ('L15Account/UserProfileScreen.swift', 'hub.go("report", params: ["target": "用户", "memberID": String(memberID)])', '举报 names the member'),
    ('L15Account/FollowListScreen.swift', 'live ? "member-profile" : "user-profile"', 'a person in the list opens the live profile'),
    ('L16Growth/GrowthPages.swift', 'bus.push("member-profile", param: id, lang: lang)', 'a leaderboard row opens that member'),
    ('L16Growth/InvitePage.swift', 'bus.push("member-profile", param: id, lang: lang)', 'an invited friend opens that member'),
    ('L16Growth/CharacterPage.swift', 'bus.push(CheinLink.to("play-session"), params: ["topicId": topicID], lang: lang)', 'the character starts its own theme'),
    ('L16Growth/L16Chrome.swift', 'if L16Live.data != nil, sessionPage != nil, dest.showsBadgeWall {', 'there is one badge wall'),
]

# The id is let through between the lanes.
ROOT_KEYS = [
    'case "poi-detail": keys = ["id", "poiId", "merchantId"]',
    'case "roam-start", "official-route": keys = ["id"]',
    'case "roam-record": keys = ["ts"]',
    'case "citynode-code": keys = ["poiId"]',
    'params: L05SeatsAsk.params(params)))',
    'memberID: id == "report" ? params["memberID"].flatMap { Int($0) } : nil))',
]

# Two quick taps send once: the lock is set before the request starts.
ONCE = [
    (UI + 'L01Frame/L01PostFeed.swift', 'guard let id = card.liveID, !liking, !asksSignIn() else { return }', 'like'),
    (UI + 'L03RoamLive/RoamNearbyView.swift', 'guard !joining else { return }', 'apply to a team'),
    (UI + 'L03RoamLive/RoamNearbyView.swift', 'guard !withdrawing else { return }', 'withdraw an application'),
    (UI + 'L04Passport/ToolsPages.swift', 'guard let goal = selectedGoal, cancelling == false else { return }', 'cancel a goal'),
    (UI + 'L04Passport/ToolsPages.swift', 'guard preparing == false, choosing else { return }', 'prepare an export'),
    (UI + 'L05Journey/AlbumStamps.swift', 'guard !liveSave.running else { return }', 'save a stamp'),
    ('App/CheinDataL05JourneySettleLive.swift', 'guard model.rate != .busy, review.missing == nil else { return }', 'send a review'),
    (UI + 'L15Account/AddressScreens.swift', 'guard !saving, !removing, !finished else { return }', 'save a participant'),
    ('App/CheinDataSafetyLive.swift', 'if let running = runningWrites[key] { return await running.value }', 'report or block'),
    (UI + 'L16Growth/ReportPages.swift', 'guard covers.last == .confirm, !sending else { return }', 'appeal a report'),
]

# Left out of 1.0, so no tap may lead there; and ways out that must stay.
KEPT = [
    ('App/CheinDataL03RoamWalkLive.swift', 'private static let nearbyPresenceOffered = false', 'nearby presence is not offered'),
    ('App/MPParityKit.swift', 'static let applePassOnSale = false', 'no pass row on 主页'),
    (UI + 'L01Frame/Catalog.swift', 'case "safety-share" where !loginHost.isPreview,', 'the sample safety page never shows in the app'),
    (UI + 'L01Frame/Catalog.swift', 'if case .host = loginHost { U3ChannelLiveRoot() }', 'the app draws the live channel page'),
    (UI + 'L03RoamLive/RoamWalkLiveView.swift', 'if snap.phase == .active { confirmingLeave = true } else { chrome.pop() }', 'back asks on a running walk and leads out'),
    (UI + 'L04Passport/RecordShareSheet.swift', 'if saveAfter { saveAfter = false; onSaveImage() }', 'the picture sheet opens after the share sheet closed'),
    (UI + 'L01Frame/U3ChannelLivePage.swift', 'guard session.rootID == root, session.stack == depth else {', 'a late chat answer opens over no other page'),
]


def code(path):
    lines = (ROOT / path).read_text(encoding='utf-8').split('\n')
    return '\n'.join(line for line in lines if not line.lstrip().startswith('//'))


class TapTargetTests(unittest.TestCase):
    def check(self, rows):
        for path, line, why in rows:
            with self.subTest(file=path, why=why):
                self.assertTrue(line in code(path), '%s: %s' % (why, line))

    def test_a_tap_opens_its_own_page(self):
        self.check([(UI + path, line, why) for path, line, why in OPENS])

    def test_the_root_lets_the_ids_through(self):
        self.check([(UI + 'CheinApp/CheinAppRoot.swift', line, 'the page gets its id') for line in ROOT_KEYS])

    def test_two_quick_taps_send_once(self):
        self.check(ONCE)

    def test_what_is_left_out_stays_out_and_the_ways_out_stay(self):
        self.check(KEPT)


if __name__ == '__main__':
    unittest.main()
