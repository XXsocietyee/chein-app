import Foundation
import Testing
import CheinRoute
@testable import L03RoamLive

// poi-detail parts in the kit look (std-poi-parts-1224): report and block on a review, the photo of a check-in and the
// code scanner.

private func review(id: String = "88", member: Int? = 7) -> L03LiveReview {
    L03LiveReview(id: id, memberID: member, name: "林野", time: nil, stars: 5, text: "窗边的位置很好")
}

// MARK: Report and block

/// The report names its review: `api/comment/report` by the review's id; a review without a server id has no 举报.
@Test func reviewReportAlwaysNamesItsReview() {
    #expect(L03ReviewSafetyRule.target(review(id: "88")) == .review(id: 88))
    #expect(L03ReviewSafetyRule.target(review(id: "0")) == nil)
    #expect(L03ReviewSafetyRule.target(review(id: "r-1")) == nil)
}

/// ⋯ offers 屏蔽 and 举报 on another player's review, nothing on the player's own, and 屏蔽 only with an author id.
@Test func reviewMenuLeavesOutTheOwnReview() {
    #expect(L03ReviewSafetyRule.actions(review(), viewerID: 3) == [.block, .report])
    #expect(L03ReviewSafetyRule.actions(review(), viewerID: 7).isEmpty)
    #expect(L03ReviewSafetyRule.actions(review(member: nil), viewerID: 3) == [.report])
    #expect(L03ReviewSafetyRule.actions(review(id: "x", member: nil), viewerID: 3).isEmpty)
}

/// A blocked author's review is hidden; others stay.
@Test func blockedAuthorsReviewIsHidden() {
    #expect(L03ReviewSafetyRule.hidden(review(member: 7), blocked: [7]))
    #expect(!L03ReviewSafetyRule.hidden(review(member: 8), blocked: [7]))
    #expect(!L03ReviewSafetyRule.hidden(review(member: nil), blocked: [7]))
}

/// The thanks only after the server accepted the report; a refusal keeps the sheet open, an unknown result closes it
/// without sending again and never thanks.
@Test func reportThanksOnlyAfterTheServerAccepted() {
    #expect(L03ReviewSafetyRule.reportReply(.done) == L03SafetyCopy.reportSent)
    #expect(L03ReviewSafetyRule.reportReply(.failed(message: nil)) != L03SafetyCopy.reportSent)
    #expect(L03ReviewSafetyRule.reportReply(.unconfirmed) != L03SafetyCopy.reportSent)
    #expect(L03ReviewSafetyRule.reportReply(.failed(message: "已举报过")).zh == "已举报过")
    #expect(L03ReviewSafetyRule.reportCloses(.done))
    #expect(L03ReviewSafetyRule.reportCloses(.unconfirmed))
    #expect(!L03ReviewSafetyRule.reportCloses(.failed(message: nil)))
    #expect(!L03ReviewSafetyRule.reportCloses(.signedOut))
    #expect(L03ReviewSafetyRule.blockReply(.done) == L03SafetyCopy.blocked)
    #expect(L03ReviewSafetyRule.blockReply(.signedOut) != L03SafetyCopy.blocked)
}

/// The reasons are the HTML `report-reasons` list, in its order.
@Test func reportReasonsFollowTheHTML() {
    #expect(L03SafetyCopy.reasons.map { $0.title.zh } == ["垃圾广告或引流", "辱骂或人身攻击", "色情或低俗", "诈骗或虚假信息", "危险行为", "侵犯版权或隐私", "其他"])
}

// MARK: Photo

/// Never a success before the upload answered with an address.
@Test func photoSucceedsOnlyAfterTheUploadAnswered() {
    var flow = L03PhotoFlow()
    #expect(flow.access(.granted) == true)
    #expect(flow.url == nil)
    #expect(flow.shot(.taken) == true)
    #expect(flow.phase == .uploading)
    #expect(flow.url == nil)
    flow.uploaded(.uploaded("https://img.invalid/a.jpg"))
    #expect(flow.url == "https://img.invalid/a.jpg")
    var blank = L03PhotoFlow(phase: .uploading)
    blank.uploaded(.uploaded("  "))
    #expect(blank.phase == .failed)
}

/// A failed upload keeps the picture and offers 重试, which sends the same picture again.
@Test func failedUploadKeepsThePictureForRetry() {
    var flow = L03PhotoFlow(phase: .uploading)
    flow.uploaded(.failed)
    #expect(flow.phase == .failed)
    #expect(flow.showsPicture)
    #expect(flow.retry() == true)
    #expect(flow.phase == .uploading)
    #expect(!L03PhotoFlow(phase: .aim).showsPicture)
    var idle = L03PhotoFlow()
    #expect(idle.retry() == false)
}

/// An answer that is no longer awaited (after 重拍) changes nothing.
@Test func staleUploadAnswerIsIgnored() {
    var flow = L03PhotoFlow(phase: .uploading)
    flow.retake()
    flow.uploaded(.uploaded("https://img.invalid/old.jpg"))
    #expect(flow.phase == .aim)
    #expect(flow.url == nil)
}

/// Camera refused: 相机没有打开 · 打开设置; no camera: 相机暂时打不开 · 重试; the app's prompt closed: nothing changes.
@Test func cameraRefusalHasItsOwnState() {
    var flow = L03PhotoFlow()
    #expect(flow.access(.denied) == false)
    #expect(flow.phase == .denied)
    #expect(flow.access(.unavailable) == false)
    #expect(flow.phase == .cameraFailed)
    var declined = L03PhotoFlow()
    #expect(declined.access(.declined) == false)
    #expect(declined.phase == .aim)
    var cancelled = L03PhotoFlow()
    #expect(cancelled.shot(.cancelled) == false)
    #expect(cancelled.phase == .aim)
    #expect(cancelled.shot(.failed) == false)
    #expect(cancelled.phase == .cameraFailed)
}

/// The engine bases have no camera: without the app nothing is taken or scanned.
@MainActor @Test func captureEngineBasesHaveNoCamera() async {
    let photo = L03PhotoEngine()
    #expect(photo.camera(finished: { _ in }) == nil)
    #expect(await photo.cameraAccess() == .unavailable)
    #expect(await photo.upload() == .failed)
    let scan = L03ScanEngine()
    #expect(scan.camera(onCode: { _ in }) == nil)
    #expect(!scan.torchAvailable)
    #expect(!scan.setTorch(true))
}

// MARK: Scanner

/// A readable code goes to the check-in unchanged; an unknown one is refused, so scanning goes on.
@Test func unknownCodeKeepsScanning() {
    #expect(L03ScanCode.accept("CY-3102-A") == "CY-3102-A")
    #expect(L03ScanCode.accept(" CY-1 ") == " CY-1 ")
    #expect(L03ScanCode.accept("   ") == nil)
    #expect(L03ScanCode.accept("") == nil)
    #expect(L03ScanCode.accept("CY\u{0007}1") == nil)
    #expect(L03ScanCode.accept(String(repeating: "a", count: 8193)) == nil)
}

/// The picture states of 28 are listed for the host and reached only for poi-detail.
@Test func pictureStatesOf28AreListed() {
    let states = L03RoamLive.pages.first { $0.id == "poi-detail" }?.states ?? []
    for state in ["live-review", "live-report", "live-photo", "live-photo-failed", "live-photo-denied", "live-scan", "live-scan-denied", "live-shop"] {
        #expect(states.contains(state))
        #if DEBUG
        #expect(L03LiveCaptureSample.handles("poi-detail", state))
        #expect(!L03LiveCaptureSample.handles("place-card", state))
        #endif
    }
}

// MARK: Card rule (#1026 Open 3)

/// The challenge card opens poi-challenge only for a node it can finish (a photo or a quiz, nothing typed or scanned
/// besides); photo + answer and photo + code finish from 我的进度 instead.
@Test func challengeCardOpensOnlyWhatPoiChallengeCanFinish() {
    func rule(_ method: L03CheckInMethod, photo: Bool) -> L03CheckInRule {
        L03CheckInRule(method: method, photoFirst: photo, question: "几号门？",
                       options: method == .choice ? [L03CheckInOption(id: "A", text: "3")] : [], photoNote: nil, radiusMeters: 50)
    }
    #expect(rule(.choice, photo: false).challengeFinishes)
    #expect(rule(.choice, photo: true).challengeFinishes)
    #expect(rule(.plain, photo: true).challengeFinishes)
    #expect(rule(.photo, photo: true).challengeFinishes)
    #expect(!rule(.plain, photo: false).challengeFinishes)
    #expect(!rule(.photo, photo: false).challengeFinishes)
    #expect(!rule(.answer, photo: false).challengeFinishes)
    #expect(!rule(.code, photo: false).challengeFinishes)
    #expect(!rule(.answer, photo: true).challengeFinishes)
    #expect(!rule(.code, photo: true).challengeFinishes)
}

/// The scan frame stays centred with room, shrinks at the largest text sizes, and the hint never goes under the ×.
@Test func scanFrameStaysCentredAndShrinksForLargeText() {
    // 402 × 874 phone, default text.
    let roomy = L03ScanLayout.place(width: 402, height: 874, top: 111, bottom: 34, hint: 60, below: 62)
    #expect(roomy.side == L03ScanLayout.preferred)
    #expect(roomy.frameTop == (874 - L03ScanLayout.preferred) / 2)
    // 375 × 667 phone at accessibility5: tall hint and block.
    let large = L03ScanLayout.place(width: 375, height: 667, top: 72, bottom: 0, hint: 220, below: 160)
    #expect(large.side < L03ScanLayout.preferred)
    #expect(large.side >= L03ScanLayout.minimum)
    #expect(large.hintTop >= 72)
    #expect(large.frameTop + large.side + L03ScanLayout.gap + 160 <= 667)
    // No room at all: the minimum frame, the hint still below the ×, the column scrolls.
    let tight = L03ScanLayout.place(width: 320, height: 568, top: 72, bottom: 0, hint: 300, below: 200)
    #expect(tight.side == L03ScanLayout.minimum)
    #expect(tight.hintTop == 72)
    // A narrow phone caps the frame by its width.
    #expect(L03ScanLayout.place(width: 280, height: 874, top: 111, bottom: 34, hint: 60, below: 62).side == 232)
}

// MARK: Shop id (part 5)

/// `merchantId` is a positive whole number, read only when no node id came along: `id` / `poiId` win.
@Test func shopIdOnlyWithoutANodeId() {
    #expect(L03PlaceDetailWire.merchantParam(["merchantId": "12"]) == 12)
    #expect(L03PlaceDetailWire.merchantParam(["merchantId": "12", "id": "42"]) == nil)
    #expect(L03PlaceDetailWire.merchantParam(["merchantId": "12", "poiId": "7"]) == nil)
    #expect(L03PlaceDetailWire.param(["merchantId": "12", "id": "42"]) == "42")
    #expect(L03PlaceDetailWire.merchantParam(["merchantId": "0"]) == nil)
    #expect(L03PlaceDetailWire.merchantParam(["merchantId": "m12"]) == nil)
    #expect(L03PlaceDetailWire.merchantParam([:]) == nil)
}

/// The four answers: the shop's place, a shop without a place, a closed or unknown shop, a failed read.
@Test func shopIdOpensItsPlaceTheShopOrAState() {
    let shop = L03LiveMerchant(id: 12, name: "河岸面包房", business: .open, hours: nil, cityRole: nil, tags: [], categories: [],
                               charge: .unknown, address: nil, photos: [], storyTitle: nil, story: nil, featuredName: nil, featured: .nothing)
    #expect(L03ShopRead.decide(.node(3102), merchant: nil) == .place(3102))
    #expect(L03ShopRead.decide(.none, merchant: .loaded(shop)) == .shopOnly(shop))
    #expect(L03ShopRead.decide(.none, merchant: .empty) == .notFound)
    #expect(L03ShopRead.decide(.failed, merchant: nil) == .failed)
    #expect(L03ShopRead.decide(.none, merchant: .failed) == .failed)
    #expect(L03ShopRead.decide(.signedOut, merchant: nil) == .signedOut)
}

/// The shop-only page carries no place: no node, no point, not published.
@Test func shopOnlyPageCarriesNoPlace() {
    let shop = L03LiveMerchant(id: 12, name: nil, business: .unknown, hours: nil, cityRole: nil, tags: [], categories: [],
                               charge: .unknown, address: "南苏州路 210 号", photos: [], storyTitle: nil, story: nil, featuredName: nil, featured: .nothing)
    let carrier = L03LivePlaceDetail.shopCarrier(shop)
    #expect(carrier.id == 0)
    #expect(!carrier.published)
    #expect(!carrier.located)
    #expect(carrier.address == "南苏州路 210 号")
}

/// Without the app's shop read a shop id opens nothing.
@MainActor @Test func shopReadNeedsTheApp() async {
    let live = L03PlaceDetailLive(read: { _ in .notFound })
    #expect(await live.shop(merchantID: 12) == .notFound)
    let wired = L03PlaceDetailLive(read: { _ in .notFound }, shop: { id in .place(id + 1) })
    #expect(await wired.shop(merchantID: 12) == .place(13))
    #expect(await wired.shop(merchantID: 0) == .notFound)
}
