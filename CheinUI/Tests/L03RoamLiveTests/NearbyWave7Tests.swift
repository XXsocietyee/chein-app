import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L03RoamLive

/// A provider that answers only what the protocol asks for; its defaults say what this build cannot do.
@MainActor
private final class BareRoamData: L03RoamLiveData {
    let isSignedIn = true
    let locationAllowed = true
    let areaLabel: String? = nil
    func requestLocation() async -> Bool { true }
    func officialRoutes() async -> CheinLoad<[L03LiveRoute]> { .empty }
    func officialRoute(id: String) async -> CheinLoad<L03LiveRouteDetail> { .empty }
    func recentRoams() async -> CheinLoad<[L03LivePast]> { .empty }
    func walkStatus() -> L03LiveWalk { .none }
    func nearbyPlaces(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> { .empty }
    func nearbyGate() -> L03NearbyGate { .ready }
    func nearbyTeams(radiusMeters: Int) async -> CheinLoad<L03LiveNearby> { .empty }
    func applyToTeam(id: String) async -> L03JoinResult { .applied }
}

/// Keeps every team report it is asked to send and answers `answer`.
@MainActor
private final class ReportingRoamData: L03RoamLiveData {
    let isSignedIn = true
    let locationAllowed = true
    let areaLabel: String? = nil
    let canReportTeams = true
    var answer: CheinSafetyResult = .done
    var sent: [String] = []
    func requestLocation() async -> Bool { true }
    func officialRoutes() async -> CheinLoad<[L03LiveRoute]> { .empty }
    func officialRoute(id: String) async -> CheinLoad<L03LiveRouteDetail> { .empty }
    func recentRoams() async -> CheinLoad<[L03LivePast]> { .empty }
    func walkStatus() -> L03LiveWalk { .none }
    func nearbyPlaces(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> { .empty }
    func nearbyGate() -> L03NearbyGate { .ready }
    func nearbyTeams(radiusMeters: Int) async -> CheinLoad<L03LiveNearby> { .empty }
    func applyToTeam(id: String) async -> L03JoinResult { .applied }
    func reportTeam(id: String, reason: String) async -> CheinSafetyResult {
        sent.append(id + "|" + reason)
        return answer
    }
}

/// 附近的局, 举报队伍 and 原地停留中: the rules that no other test calls.
@MainActor
@Suite struct NearbyWave7Tests {
    private func place(_ id: String, shop: Bool = false, tags: [String] = [], kind: L03LivePlaceKind = .place) -> L03LivePlace {
        L03LivePlace(id: id, name: "地点" + id, isShop: shop, address: "", found: false, pendingRedeem: false, tags: tags, kind: kind)
    }

    private func detail(completed: Bool = false, redeem: Bool = false, rating: String? = nil, count: Int? = nil) -> L03LivePlaceDetail {
        L03LivePlaceDetail(id: 3, name: "老码头", merchantName: nil, address: nil, description: nil, tags: [], challengeTitle: nil,
                           completed: completed, pendingRedeem: redeem, favourited: false, rating: rating, latitude: nil,
                           longitude: nil, ratingCount: count)
    }

    private func ids(_ load: CheinLoad<[L03LivePlace]>) -> [String]? {
        if case .loaded(let rows) = load { return rows.map(\.nearbyID) }
        return nil
    }

    // MARK: the two reads of 附近

    @Test func bothAnswersStandInOneListPlacesFirst() {
        let both = L03NearbyPlaces.joined(.loaded([place("1")]), .loaded([place("1", kind: .event)]))
        #expect(ids(both.load) == ["place-1", "event-1"])
        #expect(!both.cut)
        let eventsOnly = L03NearbyPlaces.joined(.empty, .loaded([place("2", kind: .event)]))
        #expect(ids(eventsOnly.load) == ["event-2"])
        #expect(!eventsOnly.cut)
    }

    /// The events alone answered: they are shown, and the list says that the places are missing.
    @Test func eventsStayWhenThePlacesFail() {
        let half = L03NearbyPlaces.joined(.failed(message: "x"), .loaded([place("2", kind: .event)]))
        #expect(ids(half.load) == ["event-2"])
        #expect(half.cut)
    }

    /// A read that was cut off is no answer, whatever the other one said.
    @Test func aCutOffReadIsStillLoading() {
        let one = L03NearbyPlaces.joined(.loaded([place("1")]), .loading)
        let other = L03NearbyPlaces.joined(.loading, .failed(message: "x"))
        for answer in [one, other] {
            if case .loading = answer.load {} else { Issue.record("a cut-off read became an answer") }
            #expect(!answer.cut)
        }
    }

    /// Nothing at all came: the whole list failed, so there is no row for a note about a missing half.
    @Test func twoFailedReadsAreOneFailure() {
        let none = L03NearbyPlaces.joined(.failed(message: "x"), .failed(message: "y"))
        if case .failed = none.load {} else { Issue.record("two failed reads are not an empty area") }
        #expect(!none.cut)
        // An answer with no rows is an empty area, not a list.
        let empty = L03NearbyPlaces.joined(.loaded([]), .loaded([]))
        if case .empty = empty.load {} else { Issue.record("no rows are an empty area") }
    }

    // MARK: the kinds under a chip

    @Test func aChipListsAtMostTwelveKinds() {
        #expect(L03NearbyPlaces.kindLimit == 12)
        let words = (1...15).map { "类\($0)" }
        let rows = [place("1", tags: words), place("2", kind: .theme(free: true)), place("3", kind: .event)]
        let kinds = L03NearbyPlaces.tags(rows)
        #expect(kinds.count == 12)
        // 主题 and 活动 come first, so the limit never cuts them.
        #expect(Array(kinds.prefix(3)) == ["主题", "活动", "类1"])
        #expect(kinds.last == "类10")
    }

    @Test func shopsAreNeverFiledUnderThemes() {
        let rows = [place("1", kind: .theme(free: false)), place("2", shop: true, tags: ["咖啡", "咖啡"])]
        #expect(L03NearbyPlaces.tags(rows, shops: true) == ["咖啡"])
        #expect(L03NearbyPlaces.tags(rows) == ["主题"])
        #expect(L03NearbyPlaces.tags([]).isEmpty)
        // A shop is not a place to play, also when its kind is picked.
        #expect(L03NearbyPlaces.shown(rows, filter: 2, tag: "咖啡").isEmpty)
        #expect(L03NearbyPlaces.shown(rows, filter: 0, tag: "咖啡").count == 2)
    }

    @Test func onlyOurOwnKindsAreTranslated() {
        #expect(L03NearbyPlaces.word("活动") == CheinCopy(zh: "活动", en: "Event"))
        #expect(L03NearbyPlaces.word("里弄建筑") == CheinCopy(zh: "里弄建筑", en: "里弄建筑"))
    }

    @Test func aRowNamesAndMarksWhatItIs() {
        #expect(L03NearbyPlaces.badge(place("1", kind: .theme(free: false))).en == "City Orienteering")
        #expect(L03NearbyPlaces.badge(place("1", kind: .event)).zh == "热门活动")
        #expect(L03NearbyPlaces.badge(place("1")) == L03POILiveCopy.cityNode)
        let rows = [place("1"), place("1", shop: true), place("1", kind: .theme(free: true)), place("1", kind: .event)]
        #expect(Set(rows.map(\.symbol)).count == 4)
    }

    // MARK: the line under an address

    @Test func aRatingWithoutACountShowsOnlyTheRating() {
        #expect(L03PartsCopy.score("4.8", count: nil) == CheinCopy(zh: "4.8 分", en: "★ 4.8"))
        // Zero reviews cannot make a rating of a place.
        #expect(detail(rating: "4.8", count: 0).ratingCount == nil)
        #expect(detail(rating: "4.8", count: -2).ratingCount == nil)
        #expect(detail(rating: " ", count: 3).rating == nil)
    }

    /// 已完成挑战 says more than 到过, so a finished place does not say both.
    @Test func aFinishedPlaceDoesNotAlsoSayVisited() {
        let done = L03NearbyPlaceFacts(detail(completed: true, rating: "4.8", count: 1), challengeOpen: true)
        #expect(L03NearbyPlaceFacts.line(done, visited: true, lang: .en) == "★ 4.8 · 1 review · Challenge completed")
        #expect(L03NearbyPlaceFacts.line(done, visited: false, lang: .zh) == "4.8 分 · 1 条评价 · 已完成挑战")
    }

    /// The reward still waits: the place was visited, but its challenge is not called done.
    @Test func aWaitingRewardIsNotDone() {
        let waiting = L03NearbyPlaceFacts(detail(completed: true, redeem: true), challengeOpen: true)
        #expect(waiting.start == .redeem)
        #expect(L03NearbyPlaceFacts.line(waiting, visited: true, lang: .en) == "Visited")
        #expect(L03NearbyPlaceFacts.line(waiting, visited: false, lang: .en).isEmpty)
    }

    // MARK: 举报队伍

    /// What this provider cannot do is not offered, and a report that went nowhere is never thanked for.
    @Test func aProviderWithoutTheNewReadsOffersNothing() async {
        let data = BareRoamData()
        #expect(!data.canReportTeams)
        #expect(await data.reportTeam(id: "41", reason: "其他") == .failed(message: nil))
        let events = await data.nearbyEvents(radiusMeters: 3000)
        if case .empty = events {} else { Issue.record("no such read is an empty answer") }
    }

    /// The sheet sends the picked team once per tap, in one text, and hands back the server's answer unchanged.
    @Test func theReportSheetSendsOneTextForItsTeam() async {
        let data = ReportingRoamData()
        let sheet = L03ReviewReportSheet(teamID: "41", data: data) { _ in }
        #expect(await sheet.send("其他", "队名不当") == .done)
        data.answer = .unconfirmed
        #expect(await sheet.send("其他", "") == .unconfirmed)
        data.answer = .failed(message: "请勿重复举报")
        #expect(await sheet.send("其他", "") == .failed(message: "请勿重复举报"))
        #expect(data.sent == ["41|其他：队名不当", "41|其他", "41|其他"])
        #expect(sheet.title == L03Text.reportTeam)
    }

    @Test func aReportIsCutAtTheLimitAndKeepsItsReason() {
        let whole = L03TeamReport.text("其他", note: String(repeating: "长", count: 197))
        #expect(whole.count == L03TeamReport.limit)
        let cut = L03TeamReport.text("其他", note: String(repeating: "长", count: 198))
        #expect(cut == whole)
        #expect(cut.hasPrefix("其他："))
    }

    /// The report is written over its team: a read that drops the team does not close the sheet.
    @Test func theReportSheetDoesNotNeedItsTeam() {
        #expect(NearbySheet.report("41").teamID == nil)
        #expect(NearbySheet.report("41").id == "report-41")
        #expect(NearbySheet.report("41").id != NearbySheet.team("41").id)
    }

    // MARK: the server's sentence

    @Test func aMissingSentenceIsThePagesOwnLine() {
        let own = CheinCopy(zh: "没有成功", en: "Didn't work")
        #expect(L03ServerLine.shown(nil, .zh, own: own) == "没有成功")
        #expect(L03ServerLine.shown(" \n", .en, own: own) == "Didn't work")
        #expect(L03ServerLine.shown(" 队伍已满员 ", .zh, own: own) == "队伍已满员")
        #expect(L03ServerLine.shown("Team 已满", .en) == nil)
    }

    // MARK: 原地停留中

    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// About 2.2 m to the north per step.
    private func point(_ steps: Int) -> L03WalkPoint {
        L03WalkPoint(latitude: 31.24310 + Double(steps) * 0.00002, longitude: 121.48660)
    }

    /// The position trembles by two metres while the player stands: that is no walk.
    @Test func aSmallTrembleIsStillStanding() {
        var still = L03WalkIdle()
        #expect(still.update(point(0), now: start) == false)
        #expect(still.update(point(1), now: start.addingTimeInterval(30)) == false)
        #expect(still.update(point(0), now: start.addingTimeInterval(60)) == true)
    }

    /// Small steps one way add up: they are measured from where the player stopped, not from the last fix.
    @Test func aSlowWalkIsNotStanding() {
        var still = L03WalkIdle()
        #expect(still.update(point(0), now: start) == false)
        #expect(still.update(point(1), now: start.addingTimeInterval(30)) == false)
        #expect(still.update(point(2), now: start.addingTimeInterval(60)) == false)
        #expect(still.update(point(2), now: start.addingTimeInterval(119)) == false)
        #expect(still.update(point(2), now: start.addingTimeInterval(120)) == true)
    }

    /// The phone's clock went back, or the walk paused: the minute starts again.
    @Test func theMinuteStartsAgainAfterAClockChangeOrAPause() {
        var still = L03WalkIdle()
        #expect(still.update(point(0), now: start) == false)
        #expect(still.update(point(0), now: start.addingTimeInterval(-600)) == false)
        #expect(still.update(point(0), now: start.addingTimeInterval(-540)) == true)
        still.reset()
        #expect(still.update(point(0), now: start) == false)
        #expect(still.update(point(0), now: start.addingTimeInterval(59)) == false)
    }

    /// VoiceOver names are joined in the language on screen.
    @Test func partsAreJoinedInThePagesLanguage() {
        #expect(L03Text.comma(.zh) == "，")
        #expect(L03Text.comma(.en) == ", ")
    }
}
