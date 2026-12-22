import Foundation
import Testing
@testable import L18Publish

// studio2-public · 公开: which step for which data, permission days, old reviews, share/region/reason rules,
// request ids on a retry, read-back proof, stale answers, and nothing personal in what is sent.

private let now = Date(timeIntervalSince1970: 1_798_000_000)
private let t = Studio2PublicLogic.millis(now)
private let day: Int64 = 86_400_000

private func grant(_ status: Studio2PublicGrant.Status = .active, id: Int = 7, registered: Bool = true,
                   endsIn: Int64? = 22 * day) -> Studio2PublicGrant {
    Studio2PublicGrant(grantId: status == .none ? 0 : id, status: status, identityRegistered: registered,
                       appliedAt: status == .none ? nil : t - 8 * day, expiresAt: endsIn.map { t + $0 })
}

private func review(_ status: Studio2PublicReview.Status = .approved, id: Int = 12, grant: Int = 7, reason: String = "") -> Studio2PublicReview {
    status == .none ? .none : Studio2PublicReview(reviewId: id, grantId: grant, status: status, reason: reason, appliedAt: t - day)
}

private func snap(_ g: Studio2PublicGrant = grant(), _ r: Studio2PublicReview = review(),
                  release: Studio2PublicRelease = .never, live: Bool = true) -> Studio2PublicSnapshot {
    Studio2PublicSnapshot(grant: g, review: r, release: release, history: [], versionLive: live)
}

private func out(revision: Int = 2, version: Int = 3, rollout: Int = 10, region: String = "CN") -> Studio2PublicRelease {
    Studio2PublicRelease(revision: revision, version: version, rollout: rollout, region: region, reason: "第一次公开",
                         visible: rollout > 0, reviewId: 12)
}

// MARK: - which step

@Test func studio2PublicStepFollowsTheData() {
    #expect(Studio2PublicLogic.step(snap(grant(.none, endsIn: nil), .none), now: now) == .pass)
    #expect(Studio2PublicLogic.step(snap(grant(.pending, endsIn: nil), .none), now: now) == .pass)
    #expect(Studio2PublicLogic.step(snap(grant(), .none), now: now) == .check)
    #expect(Studio2PublicLogic.step(snap(grant(), review(.pending)), now: now) == .check)
    #expect(Studio2PublicLogic.step(snap(grant(), review(.rejected)), now: now) == .check)
    #expect(Studio2PublicLogic.step(snap(), now: now) == .who)
    // Without the real-name registration nothing goes further, even with an active permission.
    #expect(Studio2PublicLogic.step(snap(grant(registered: false)), now: now) == .pass)
    #expect(!Studio2PublicLogic.canAsk(grant(.none, registered: false, endsIn: nil), now: now))
}

@Test func studio2PublicPermissionAtZeroDaysCountsAsNone() {
    let ended = grant(endsIn: 0)
    #expect(!Studio2PublicLogic.passOK(ended, now: now))
    #expect(Studio2PublicLogic.daysLeft(ended, now: now) == 0)
    #expect(Studio2PublicLogic.passStatus(ended, now: now) == .expired)
    #expect(Studio2PublicLogic.canAsk(ended, now: now))
    #expect(Studio2PublicLogic.step(snap(ended), now: now) == .pass)
    // One millisecond left is still a day; 30 days is the most.
    #expect(Studio2PublicLogic.daysLeft(grant(endsIn: 1), now: now) == 1)
    #expect(Studio2PublicLogic.daysLeft(grant(endsIn: 30 * day), now: now) == 30)
    #expect(Studio2PublicLogic.daysLeft(grant(endsIn: 45 * day), now: now) == 30)
    // A pending or active permission cannot be asked for again.
    #expect(!Studio2PublicLogic.canAsk(grant(), now: now))
    #expect(!Studio2PublicLogic.canAsk(grant(.pending, endsIn: nil), now: now))
}

@Test func studio2PublicReviewWithAnOldPermissionIsSpent() {
    // Approved with permission 6, but the author now holds permission 7.
    let s = snap(grant(id: 7), review(.approved, id: 11, grant: 6))
    #expect(Studio2PublicLogic.checkStatus(s) == .invalidated)
    #expect(!Studio2PublicLogic.checkOK(s, now: now))
    #expect(Studio2PublicLogic.step(s, now: now) == .check)
    #expect(!Studio2PublicLogic.canRelease(s, now: now))
    #expect(Studio2PublicLogic.canSend(s, now: now, materials: true, privacy: true))
    // Both confirmations, every time.
    #expect(!Studio2PublicLogic.canSend(s, now: now, materials: true, privacy: false))
    #expect(!Studio2PublicLogic.canSend(s, now: now, materials: false, privacy: true))
}

@Test func studio2PublicNewPermissionNeverBringsAnOldReleaseBack() {
    // Stopped when the old permission ended; a new permission and a new review: still the first release.
    let s = snap(grant(id: 8), review(.approved, id: 13, grant: 8), release: out(revision: 3, rollout: 0))
    #expect(!Studio2PublicLogic.isOut(s))
    #expect(Studio2PublicLogic.change(s, version: 3, share: 10, region: "CN") == .first)
}

@Test func studio2PublicAppealOnlyWithAReviewersReason() {
    #expect(Studio2PublicLogic.offersAppeal(snap(grant(), review(.rejected, reason: "第 2 章的照片里能看清路人的脸。"))))
    #expect(Studio2PublicLogic.offersAppeal(snap(grant(), review(.revoked, reason: "有人举报。"))))
    // REVOKED alone cannot tell an operator from the author.
    #expect(!Studio2PublicLogic.offersAppeal(snap(grant(), review(.revoked))))
    #expect(!Studio2PublicLogic.offersAppeal(snap(grant(), review(.revoked, reason: "   "))))
    // A refusal made with another permission is not this permission's appeal.
    #expect(!Studio2PublicLogic.offersAppeal(snap(grant(id: 8), review(.rejected, grant: 7, reason: "x"))))
}

@Test func studio2PublicReleaseNeedsLiveVersionPermissionAndSameReview() {
    #expect(Studio2PublicLogic.canRelease(snap(), now: now))
    #expect(!Studio2PublicLogic.canRelease(snap(live: false), now: now))
    #expect(!Studio2PublicLogic.canRelease(snap(grant(endsIn: -day)), now: now))
    #expect(!Studio2PublicLogic.canRelease(snap(grant(), review(.pending)), now: now))
    // Change kinds.
    let mine = snap(release: out())
    #expect(Studio2PublicLogic.change(mine, version: 3, share: 10, region: "CN") == .same)
    #expect(Studio2PublicLogic.change(mine, version: 3, share: 50, region: "CN") == .edit)
    #expect(Studio2PublicLogic.change(mine, version: 3, share: 10, region: "CN-310000") == .edit)
    #expect(Studio2PublicLogic.change(snap(release: out(version: 2)), version: 3, share: 10, region: "CN") == .swap)
}

// MARK: - share, region, reason

@Test func studio2PublicShareAndRegionRules() {
    #expect(Studio2PublicLogic.shares == [1, 10, 25, 50, 100])
    for n in [0, 2, 5, 20, 75, 101, -1] { #expect(!Studio2PublicLogic.validShare(n)) }
    #expect(Studio2PublicLogic.validRegion("CN"))
    #expect(Studio2PublicLogic.validRegion("CN-310000"))
    for bad in ["", "cn", "CN-", "CN-31000", "CN-3100000", "CN-31000a", "CN-３１００００", "US-310000", "CN310000", " CN"] {
        #expect(!Studio2PublicLogic.validRegion(bad), "\(bad)")
    }
    // One table, every code valid and once; names only for people.
    let codes = Studio2PublicRegions.all.map(\.code)
    #expect(Set(codes).count == codes.count)
    #expect(codes.allSatisfy(Studio2PublicLogic.validRegion))
    #expect(codes.first == "CN")
    #expect(Studio2PublicRegions.name("CN-310100", english: false) == "上海")
    // City level for every city, the four municipalities too (backend, 12-22).
    for (city, code) in [("上海", "CN-310100"), ("北京", "CN-110100"), ("天津", "CN-120100"), ("重庆", "CN-500100")] {
        #expect(Studio2PublicRegions.all.first(where: { $0.zh == city })?.code == code)
    }
    #expect(!codes.contains(where: { Studio2PublicRegions.legacy[$0] != nil }))
    // An old municipality code still reads as its city and is sent as the city code.
    #expect(Studio2PublicRegions.name("CN-310000", english: false) == "上海")
    #expect(Studio2PublicRegions.current("CN-500000") == "CN-500100")
    #expect(Studio2PublicRegions.current("CN-440100") == "CN-440100")
    #expect(Studio2PublicRegions.name("CN-999999", english: false) == "其他地区")
    #expect(Studio2PublicRegions.find("上").map(\.code) == ["CN-310100"])
    #expect(Studio2PublicRegions.find("").count == Studio2PublicRegions.all.count)
    #expect(Studio2PublicRegions.find("没有这个城市").isEmpty)
}

@Test func studio2PublicReasonRule() {
    #expect(Studio2PublicLogic.cleanReason("第一次公开") == "第一次公开")
    #expect(Studio2PublicLogic.cleanReason("  反馈不错，多放一些  ") == "反馈不错，多放一些")
    #expect(Studio2PublicLogic.cleanReason(String(repeating: "好", count: 200)) != nil)
    #expect(Studio2PublicLogic.cleanReason(String(repeating: "好", count: 201)) == nil)
    #expect(Studio2PublicLogic.reasonProblem(String(repeating: "好", count: 201)) == .tooLong)
    #expect(Studio2PublicLogic.cleanReason("") == nil)
    #expect(Studio2PublicLogic.cleanReason("   ") == nil)
    #expect(Studio2PublicLogic.reasonProblem(" ") == .empty)
    // One line.
    #expect(Studio2PublicLogic.cleanReason("要改\n故事") == nil)
    #expect(Studio2PublicLogic.cleanReason("要改\t故事") == nil)
    // No link.
    for bad in ["看 https://example.com", "www.example.com", "example.cn", "mailto:a@b.cn", "去 chein.app 看"] {
        #expect(Studio2PublicLogic.cleanReason(bad) == nil, "\(bad)")
    }
    // No phone number or WeChat id.
    #expect(Studio2PublicLogic.cleanReason("打 13800138000") == nil)
    #expect(Studio2PublicLogic.cleanReason("想聊剧情加微信号 yuye") == nil)
    #expect(Studio2PublicLogic.cleanReason("私信我") == nil)
    #expect(Studio2PublicLogic.reasonProblem("想聊剧情加微信号 yuye") == .contact)
    // Full-width digits and letters are folded first.
    #expect(Studio2PublicLogic.cleanReason("打 １３８００１３８０００") == nil)
    #expect(Studio2PublicLogic.cleanReason("ｗｗｗ．ｅｘａｍｐｌｅ．ｃｏｍ") == nil)
    #expect(Studio2PublicLogic.cleanReason("ＨＴＴＰＳ：／／ｘ") == nil)
    #expect(Studio2PublicLogic.cleanReason("去 ｃｈｅｉｎ．ａｐｐ") == nil)
    // Short numbers and full-width text that is not a contact are fine.
    #expect(Studio2PublicLogic.cleanReason("第 ３ 版有问题") != nil)
    #expect(Studio2PublicLogic.cleanReason("先放 10%") != nil)
}

// MARK: - proof and stale answers

@Test func studio2PublicChangeIsProvenOnlyByTheNextRevision() {
    let base = snap(release: out(revision: 2))
    let w = Studio2PublicChange(requestId: UUID(), work: "w", version: 3, expectedRevision: 2, reviewId: 12,
                                rollout: 50, region: "CN", reason: "反馈不错，多放一些")
    var landed = out(revision: 3, rollout: 50)
    landed.reason = "反馈不错，多放一些"
    #expect(Studio2PublicLogic.proves(.change(w), base: base, read: snap(release: landed)))
    // Same fields but a later revision (someone wrote after us): not proof.
    var later = landed
    later.revision = 4
    #expect(!Studio2PublicLogic.proves(.change(w), base: base, read: snap(release: later)))
    // Unchanged: not proof.
    #expect(!Studio2PublicLogic.proves(.change(w), base: base, read: base))
    // Another share: not proof.
    var other = landed
    other.rollout = 25
    #expect(!Studio2PublicLogic.proves(.change(w), base: base, read: snap(release: other)))
}

@Test func studio2PublicOlderAnswerIsDetected() {
    let current = snap(release: out(revision: 5))
    #expect(Studio2PublicLogic.isOlder(snap(release: out(revision: 4)), than: current))
    #expect(Studio2PublicLogic.isOlder(snap(grant(id: 6), release: out(revision: 5)), than: current))
    #expect(!Studio2PublicLogic.isOlder(snap(release: out(revision: 5)), than: current))
    #expect(!Studio2PublicLogic.isOlder(snap(release: out(revision: 6)), than: current))
    #expect(!Studio2PublicLogic.isOlder(current, than: nil))
}

// MARK: - the store

@MainActor
private final class FakeSource: Studio2PublicSource {
    var reads: [Studio2PublicSnapshot]
    var writeError: Studio2PublicFailure?
    var readError: Studio2PublicFailure?
    var sent: [Studio2PublicWrite] = []
    /// Runs on every write (to change what the next read returns).
    var onWrite: ((Studio2PublicWrite) -> Void)?
    /// Holds a write open until the test lets it go.
    var hold: (() async -> Void)?

    init(_ reads: [Studio2PublicSnapshot]) { self.reads = reads }

    func read(work: String, version: Int) async throws -> Studio2PublicSnapshot {
        if let readError { throw readError }
        return reads.count > 1 ? reads.removeFirst() : reads[0]
    }

    private func write(_ w: Studio2PublicWrite) async throws {
        sent.append(w)
        onWrite?(w)
        if let hold { await hold() }
        if let writeError { throw writeError }
    }

    func ask(_ w: Studio2PublicAsk) async throws { try await write(.ask(w)) }
    func giveBack(_ w: Studio2PublicGiveBack) async throws { try await write(.giveBack(w)) }
    func send(_ w: Studio2PublicSend) async throws { try await write(.send(w)) }
    func takeBack(_ w: Studio2PublicTakeBack) async throws { try await write(.takeBack(w)) }
    func change(_ w: Studio2PublicChange) async throws { try await write(.change(w)) }
}

@MainActor
private func store(_ source: FakeSource) async -> Studio2PublicStore {
    let s = Studio2PublicStore(work: "w", version: 3, source: source, now: { now }, account: { "a" })
    await s.load()
    return s
}

@MainActor
@Test func studio2PublicRetryKeepsTheSameRequestId() async {
    let base = snap()
    let source = FakeSource([base])
    source.writeError = .unknown
    let s = await store(source)
    s.share = 25
    let first = s.makeRelease(reason: "第一次公开")
    #expect(first != nil)
    if let first { await s.perform(first) }
    // No answer, and the read shows nothing changed: it did not land; no success.
    #expect(s.success == nil)
    #expect(s.note == .notApplied)
    #expect(s.retry == first)
    // The same release again carries the same request id; something else gets a new one.
    let again = s.makeRelease(reason: "第一次公开")
    #expect(again?.requestId == first?.requestId)
    let different = s.makeRelease(reason: "先给少数人看看")
    #expect(different != nil && different?.requestId != first?.requestId)
}

@MainActor
@Test func studio2PublicNoSuccessWithoutTheReadBack() async {
    let base = snap()
    let source = FakeSource([base])
    let s = await store(source)
    // The server says yes, but the read does not show it.
    guard let w = s.makeRelease(reason: "第一次公开") else { Issue.record("no write"); return }
    let ok = await s.perform(w)
    #expect(!ok)
    #expect(s.success == nil)
    #expect(s.note == .unknown)
    #expect(s.locked)
    // While the answer is unknown nothing new can be sent.
    let sentBefore = source.sent.count
    if let other = s.makeAsk(consent: true) ?? s.makeRelease(reason: "先给少数人看看") {
        #expect(await s.perform(other) == false)
    }
    #expect(source.sent.count == sentBefore)
    // 再查一次: now the read proves it.
    guard case .change(let c) = w else { return }
    var landed = Studio2PublicRelease(revision: 1, version: 3, rollout: c.rollout, region: c.region, reason: c.reason,
                                      visible: true, reviewId: 12)
    landed.changedAt = t
    source.reads = [snap(release: landed)]
    await s.recheck()
    #expect(s.success == .released(10))
    #expect(s.note == nil)
    #expect(!s.locked)
}

@MainActor
@Test func studio2PublicChangeElsewhereIsSaidOnce() async {
    let source = FakeSource([snap(grant(.none, endsIn: nil), .none)])
    let s = await store(source)
    guard let w = s.makeAsk(consent: true) else { Issue.record("no write"); return }
    // Another device gave back nothing but the read shows a review appeared; the ask itself is not proven.
    source.onWrite = { _ in source.reads = [snap(grant(.none, endsIn: nil), review(.withdrawn, grant: 0))] }
    await s.perform(w)
    #expect(s.success == nil)
    #expect(s.note == .changed)
    #expect(!s.locked)
    s.dismissNote()
    #expect(s.note == nil)
}

@MainActor
@Test func studio2PublicAskNeedsConsentAndIsProvenByANewPermission() async {
    let source = FakeSource([snap(grant(.none, endsIn: nil), .none)])
    let s = await store(source)
    #expect(s.makeAsk(consent: false) == nil)
    guard let w = s.makeAsk(consent: true), case .ask(let a) = w else { Issue.record("no write"); return }
    #expect(a.accepted && a.expectedGrantId == 0)
    source.onWrite = { _ in source.reads = [snap(Studio2PublicGrant(grantId: 1, status: .pending, identityRegistered: true, appliedAt: t), .none)] }
    #expect(await s.perform(w))
    #expect(s.success == .asked)
    // Applying never makes anything public.
    #expect(s.snapshot.map(Studio2PublicLogic.isOut) == false)
}

@MainActor
@Test func studio2PublicOldMunicipalityCodeReadsAsItsCity() async {
    let source = FakeSource([snap(release: out(revision: 2, rollout: 10, region: "CN-310000"))])
    let s = await store(source)
    #expect(s.region == "CN-310100")
    // Nothing to change until the author changes something.
    #expect(s.snapshot.map { Studio2PublicLogic.change($0, version: 3, share: s.share, region: s.region) } == .same)
    #expect(s.makeRelease(reason: "反馈不错，多放一些") == nil)
    s.share = 25
    guard let w = s.makeRelease(reason: "反馈不错，多放一些"), case .change(let c) = w else { Issue.record("no write"); return }
    #expect(c.region == "CN-310100")
}

@MainActor
@Test func studio2PublicOlderAnswerIsDropped() async {
    let source = FakeSource([snap(release: out(revision: 5))])
    let s = await store(source)
    source.reads = [snap(release: out(revision: 4, rollout: 50))]
    await s.load()
    #expect(s.snapshot?.release.revision == 5)
    #expect(s.share == 10)
}

@MainActor
@Test func studio2PublicSendNeedsBothTicksAndCarriesThePermission() async {
    let source = FakeSource([snap(grant(id: 7), review(.approved, id: 11, grant: 6))])
    let s = await store(source)
    #expect(s.makeSend() == nil)
    s.materials = true
    #expect(s.makeSend() == nil)
    s.privacy = true
    guard let w = s.makeSend(), case .send(let send) = w else { Issue.record("no write"); return }
    #expect(send.grantId == 7 && send.expectedReviewId == 11 && send.materialsAuthorized && send.privacyAuthorized)
    source.onWrite = { _ in source.reads = [snap(grant(id: 7), review(.pending, id: 12, grant: 7))] }
    #expect(await s.perform(w))
    #expect(s.success == .sent)
    // The ticks are asked again next time.
    #expect(!s.materials && !s.privacy)
}

@MainActor
@Test func studio2PublicStopSendsShareZero() async {
    let source = FakeSource([snap(release: out(revision: 2, version: 2, rollout: 25, region: "CN-310000"))])
    let s = await store(source)
    #expect(s.makeStop(reason: "") == nil)
    guard let w = s.makeStop(reason: "要改故事"), case .change(let c) = w else { Issue.record("no write"); return }
    // Written with the old Shanghai code: the stop sends the city code.
    #expect(c.rollout == 0 && c.version == 2 && c.region == "CN-310100" && c.expectedRevision == 2 && c.reviewId == 12)
}

@MainActor
@Test func studio2PublicStopWorksInEveryStepAndNeverSilently() async {
    // Version 2 is public; this page is for version 3, which still needs a review (step 2).
    let source = FakeSource([snap(grant(), .none, release: out(revision: 2, version: 2, rollout: 10))])
    let s = await store(source)
    #expect(s.snapshot.map { Studio2PublicLogic.step($0, now: now) } == .check)
    guard let w = s.makeStop(reason: "要改故事"), case .change(let c) = w else { Issue.record("no stop"); return }
    #expect(c.version == 2 && c.rollout == 0 && c.reviewId == 12)
    // Without the release's review id the stop is still sent, with the id left out (never invented).
    var bare = out(revision: 2, version: 2, rollout: 10)
    bare.reviewId = nil
    let other = await store(FakeSource([snap(grant(endsIn: -day), review(), release: bare)]))
    guard let ws = other.makeStop(reason: "要改故事"), case .change(let stop) = ws else { Issue.record("no stop"); return }
    #expect(stop.reviewId == nil && stop.rollout == 0)
    let encoded = String(decoding: (try? JSONEncoder().encode(stop)) ?? Data(), as: UTF8.self)
    #expect(!encoded.contains("reviewId"))
    // A write the page cannot build at all shows the refused note, never nothing.
    other.refuse()
    #expect(other.note == .refused)
    #expect(other.success == nil)
}

@MainActor
@Test func studio2PublicOlderReadAfterAWriteKeepsItUnknown() async {
    let source = FakeSource([snap(release: out(revision: 5))])
    let s = await store(source)
    s.share = 50
    guard let w = s.makeRelease(reason: "反馈不错，多放一些") else { Issue.record("no write"); return }
    // The read after the write comes from a lagging replica: revision 4.
    source.onWrite = { _ in source.reads = [snap(release: out(revision: 4))] }
    #expect(await s.perform(w) == false)
    #expect(s.success == nil)
    #expect(s.note == .unknown)
    #expect(s.locked)
    #expect(s.snapshot?.release.revision == 5)
    // 再查一次 with the write landed.
    guard case .change(let c) = w else { return }
    var landed = out(revision: 6, rollout: 50)
    landed.reason = c.reason
    source.reads = [snap(release: landed)]
    await s.recheck()
    #expect(s.success == .changed)
    #expect(!s.locked)
}

@MainActor
@Test func studio2PublicAccountChangeStartsFromNothing() async {
    var who: String? = "a"
    // Account a: release revision 5 at 50%, a write whose answer is unknown.
    let source = FakeSource([snap(release: out(revision: 5, rollout: 50))])
    let s = Studio2PublicStore(work: "w", version: 3, source: source, now: { now }, account: { who })
    await s.load()
    #expect(s.share == 50)
    s.share = 100
    if let w = s.makeRelease(reason: "反馈不错，多放一些") { await s.perform(w) }
    #expect(s.note == .unknown && s.locked)
    // Account b has lower ids everywhere: its read must not be dropped as older.
    who = "b"
    source.reads = [snap(grant(id: 2), review(.approved, id: 3, grant: 2), release: out(revision: 1, rollout: 1))]
    await s.load()
    #expect(s.snapshot?.release.revision == 1)
    #expect(s.snapshot?.grant.grantId == 2)
    #expect(s.note == nil && !s.locked && s.retry == nil)
    #expect(s.share == 1)
    // Signed out: nothing of b stays.
    who = nil
    await s.load()
    #expect(s.phase == .signedOut)
    #expect(s.snapshot == nil)
}

@MainActor
@Test func studio2PublicWriteOnItsWayDoesNotReachTheNextAccount() async {
    var who: String? = "a"
    let source = FakeSource([snap(grant(.none, endsIn: nil), .none)])
    let s = Studio2PublicStore(work: "w", version: 3, source: source, now: { now }, account: { who })
    await s.load()
    guard let w = s.makeAsk(consent: true) else { Issue.record("no write"); return }
    // A's ask waits, then times out.
    var letGo: CheckedContinuation<Void, Never>?
    source.hold = { await withCheckedContinuation { letGo = $0 } }
    source.writeError = .unknown
    let running = Task { await s.perform(w) }
    while letGo == nil { await Task.yield() }
    #expect(s.busy)
    // The account becomes b and b's page loads, while A's request is still out.
    who = "b"
    let bPage = snap(grant(id: 2), review(.approved, id: 3, grant: 2), release: out(revision: 1, rollout: 1))
    source.reads = [bPage]
    await s.load()
    #expect(s.snapshot == bPage)
    #expect(!s.locked)
    // A's write fails with a timeout: nothing of it lands on b's page.
    letGo?.resume()
    #expect(await running.value == false)
    #expect(s.snapshot == bPage)
    #expect(s.note == nil)
    #expect(s.retry == nil)
    #expect(s.pending == nil)
    #expect(!s.locked)
}

@MainActor
@Test func studio2PublicClosedSourceShowsNotOpen() async {
    let s = Studio2PublicStore(work: "w", version: 3, source: Studio2PublicClosedSource(), now: { now }, account: { "a" })
    await s.load()
    #expect(s.phase == .closed)
    let out = Studio2PublicStore(work: "w", version: 3, source: Studio2PublicClosedSource(), now: { now }, account: { nil })
    await out.load()
    #expect(out.phase == .signedOut)
}

// MARK: - nothing personal

@Test func studio2PublicNothingPersonalIsSentOrKept() throws {
    let encoder = JSONEncoder()
    func keys<T: Encodable>(_ value: T) throws -> Set<String> {
        let object = try JSONSerialization.jsonObject(with: encoder.encode(value)) as? [String: Any]
        return Set(object?.keys.map { $0 } ?? [])
    }
    let id = UUID()
    let allowed: Set<String> = ["requestId", "accepted", "expectedGrantId", "grantId", "expectedStatus", "work", "version",
                                "expectedReviewId", "materialsAuthorized", "privacyAuthorized", "reviewId",
                                "expectedRevision", "rollout", "region", "reason"]
    let all: [Set<String>] = [
        try keys(Studio2PublicAsk(requestId: id, accepted: true, expectedGrantId: 0)),
        try keys(Studio2PublicGiveBack(requestId: id, grantId: 1, expectedStatus: .active)),
        try keys(Studio2PublicSend(requestId: id, work: "w", version: 3, grantId: 1, expectedReviewId: 0,
                                   materialsAuthorized: true, privacyAuthorized: true)),
        try keys(Studio2PublicTakeBack(requestId: id, work: "w", version: 3, reviewId: 1, expectedStatus: .pending)),
        try keys(Studio2PublicChange(requestId: id, work: "w", version: 3, expectedRevision: 0, reviewId: 1,
                                     rollout: 10, region: "CN", reason: "第一次公开")),
    ]
    for k in all { #expect(k.isSubset(of: allowed), "\(k.subtracting(allowed))") }
    // What the page keeps about the author: a flag, never a name, ID number, phone or position.
    let personal = ["name", "realname", "idcard", "card", "identity", "phone", "mobile", "wechat", "latitude", "longitude", "location"]
    for label in Mirror(reflecting: grant()).children.compactMap(\.label) {
        let l = label.lowercased()
        #expect(l == "identityregistered" || !personal.contains(where: { l.contains($0) }), "\(label)")
    }
    for k in all.flatMap({ $0 }) {
        let l = k.lowercased()
        #expect(!personal.contains(where: { l.contains($0) }), "\(k)")
    }
    // A reason with a phone number never becomes a write.
    #expect(Studio2PublicLogic.cleanReason("加我 13912345678") == nil)
}
