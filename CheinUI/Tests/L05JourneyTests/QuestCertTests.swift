#if DEBUG
import Foundation
import Testing
@testable import L05Journey

// quest-cert (通关凭证): field limits, links, read-backs, paging and what other people see.

private func card(stages: Int = 4, partners: Int = 2, decisions: Int = 1, savedAt: Int64 = 1_766_000_000_000,
                  expires: Int64? = nil, id: UUID = UUID()) -> QuestCertCard {
    QuestCertCard(cardId: id, stages: stages, partners: partners, decisions: decisions, savedAt: savedAt,
                  shareVersion: UUID(), shareExpiresAt: expires)
}

private let goodToken = String(repeating: "A", count: 42) + "E" // 32 bytes, canonical unpadded base64url

private func labels() -> QuestCertLabels {
    let name = "quest-cert-tests-\(UUID().uuidString)"
    return QuestCertLabels(defaults: UserDefaults(suiteName: name) ?? .standard)
}

/// A source whose replies the test sets one by one.
@MainActor
private final class QuestCertScripted: QuestCertSource {
    var shareOrigin: URL? = URL(string: "https://example.invalid/c")
    var accountID: String? = "a"
    var replies: [QuestCertReply] = []
    private(set) var routes: [QuestCertRoute] = []
    func run(teamID: Int, roomID: String) async -> QuestCertRunReply { .failed }
    func call(_ route: QuestCertRoute) async -> QuestCertReply {
        routes.append(route)
        return replies.isEmpty ? .failed : replies.removeFirst()
    }
}

// MARK: field limits

@Test func questCertFieldLimits() {
    #expect(card().valid)
    #expect(card(stages: 128, partners: 0, decisions: 4).valid)
    #expect(!card(stages: 0, partners: 0, decisions: 0).valid)
    #expect(!card(stages: 129, partners: 0, decisions: 0).valid)
    #expect(!card(stages: 4, partners: 5, decisions: 0).valid)
    #expect(!card(stages: 10, partners: 0, decisions: 5).valid)
    #expect(!card(stages: 4, partners: 3, decisions: 2).valid) // partners + decisions > stages
    #expect(!card(partners: -1).valid)
    #expect(!card(savedAt: 0).valid)
    #expect(!card(savedAt: 1_000, expires: 1_000).valid)
}

@Test func questCertPageLimits() {
    let twenty = (0..<20).map { _ in card() }
    #expect(QuestCertRules.accepts(QuestCertPage(items: twenty, hasMore: true), for: .list(before: nil)))
    #expect(!QuestCertRules.accepts(QuestCertPage(items: twenty + [card()]), for: .list(before: nil)))
    #expect(!QuestCertRules.accepts(QuestCertPage(items: Array(twenty.prefix(19)), hasMore: true), for: .list(before: nil)))
    let one = card()
    #expect(!QuestCertRules.accepts(QuestCertPage(items: [one, one]), for: .list(before: nil)))
    #expect(!QuestCertRules.accepts(QuestCertPage(items: [one]), for: .list(before: one.id)))
    #expect(!QuestCertRules.accepts(QuestCertPage(items: [card(stages: 0)]), for: .list(before: nil)))
    #expect(!QuestCertRules.accepts(QuestCertPage(items: [one], token: goodToken), for: .read(one.id)))
}

// MARK: links

@Test func questCertExpiredLink() {
    let now = Date(timeIntervalSince1970: 1_766_100_000)
    let ms = QuestCertRules.millis(now)
    #expect(QuestCertRules.linkState(card(savedAt: ms - 10_000_000, expires: ms - 1), now: now, revoked: false) == .expired)
    #expect(QuestCertRules.linkState(card(savedAt: ms - 10_000_000, expires: ms), now: now, revoked: false) == .expired)
    #expect(QuestCertRules.linkState(card(savedAt: ms - 1_000, expires: ms + 18 * 3_600_000 - 20 * 60_000), now: now, revoked: false) == .open(hoursLeft: 18))
    #expect(QuestCertRules.linkState(card(savedAt: ms - 1_000), now: now, revoked: false) == .noLink)
    #expect(QuestCertRules.linkState(card(savedAt: ms - 1_000), now: now, revoked: true) == .revoked)

    // a share reply must be live, at most 24 h (+1 min) long, with a new version and a canonical token
    let old = card(savedAt: ms - 1_000)
    func reply(_ expires: Int64, token: String? = goodToken, version: UUID = UUID()) -> QuestCertPage {
        QuestCertPage(items: [QuestCertCard(cardId: old.id, stages: 4, partners: 2, decisions: 1, savedAt: old.savedAt,
                                            shareVersion: version, shareExpiresAt: expires)], token: token)
    }
    let route = QuestCertRoute.share(old.id, expectedVersion: old.shareVersion)
    #expect(QuestCertRules.accepts(reply(ms + 86_400_000), for: route, now: now))
    #expect(!QuestCertRules.accepts(reply(ms - 1), for: route, now: now))
    #expect(!QuestCertRules.accepts(reply(ms + 86_400_000 + 120_000), for: route, now: now))
    #expect(!QuestCertRules.accepts(reply(ms + 86_400_000, token: nil), for: route, now: now))
    #expect(!QuestCertRules.accepts(reply(ms + 86_400_000, token: "short"), for: route, now: now))
    #expect(!QuestCertRules.accepts(reply(ms + 86_400_000, version: old.shareVersion), for: route, now: now))
}

@Test func questCertTokenOnlyInFragment() throws {
    #expect(QuestCertRules.canonicalToken(goodToken))
    #expect(!QuestCertRules.canonicalToken(goodToken + "A"))
    #expect(!QuestCertRules.canonicalToken(String(repeating: "A", count: 42) + "B")) // non-canonical last character
    let origin = try #require(URL(string: "https://example.invalid/c"))
    let plainHTTP = try #require(URL(string: "http://example.invalid/c"))
    let withQuery = try #require(URL(string: "https://example.invalid/c?a=1"))
    let url = try #require(QuestCertRules.link(origin: origin, token: goodToken))
    #expect(url.fragment == goodToken)
    #expect(url.query == nil)
    #expect(!url.path.contains(goodToken))
    #expect(QuestCertRules.link(origin: plainHTTP, token: goodToken) == nil)
    #expect(QuestCertRules.link(origin: withQuery, token: goodToken) == nil)
}

@MainActor @Test func questCertRevokeThenNewLink() async throws {
    let source = QuestCertSample(state: "stubs")
    let store = QuestCertStore(source: source, labels: labels())
    await store.load()
    let first = try #require(store.cards.first)
    #expect(await store.share(first) == .done)
    let opened = try #require(store.card(first.id))
    let link1 = try #require(store.link)
    #expect(link1.cardID == first.id && link1.version == opened.shareVersion)
    #expect(QuestCertRules.linkState(opened, now: .now, revoked: false) == .open(hoursLeft: 24))

    #expect(await store.revoke(opened) == .done)
    let closed = try #require(store.card(first.id))
    #expect(store.link == nil)
    #expect(closed.shareExpiresAt == nil && closed.shareVersion != opened.shareVersion)
    #expect(QuestCertRules.linkState(closed, now: .now, revoked: store.revoked.contains(first.id)) == .revoked)

    #expect(await store.share(closed) == .done)
    let reopened = try #require(store.card(first.id))
    let link2 = try #require(store.link)
    #expect(link2.url != link1.url)
    #expect(reopened.shareVersion != closed.shareVersion)
    #expect(!store.revoked.contains(first.id))

    // a new link replaces the old one: the old version can no longer be revoked or shared
    #expect(await store.revoke(opened) == .unconfirmed)
}

// MARK: no success without the read-back

@MainActor @Test func questCertSaveNeedsReadBack() async {
    let run = QuestCertSample.finished
    let saved = card(stages: run.stages, partners: run.partners, decisions: run.decisions)
    let source = QuestCertScripted()
    let store = QuestCertStore(source: source, labels: labels())

    source.replies = [.page(QuestCertPage(items: [saved])), .failed]
    #expect(await store.keep(run) == .unconfirmed)
    #expect(store.cards.isEmpty)

    let other = QuestCertCard(cardId: saved.id, stages: saved.stages, partners: saved.partners, decisions: saved.decisions,
                              savedAt: saved.savedAt + 1, shareVersion: saved.shareVersion, shareExpiresAt: nil)
    source.replies = [.page(QuestCertPage(items: [saved])), .page(QuestCertPage(items: [other]))]
    #expect(await store.keep(run) == .unconfirmed)
    #expect(store.cards.isEmpty)

    // the server's numbers must be the run's numbers
    source.replies = [.page(QuestCertPage(items: [card(stages: 9, partners: 0, decisions: 0)]))]
    #expect(await store.keep(run) == .unconfirmed)

    source.replies = [.page(QuestCertPage(items: [saved])), .page(QuestCertPage(items: [saved]))]
    #expect(await store.keep(run) == .done)
    #expect(store.cards == [saved])
    #expect(source.routes.last == .read(saved.id))
    #expect(store.label(saved.id)?.title == run.title)

    source.replies = [.alreadyKept]
    #expect(await store.keep(run) == .alreadyKept)
}

@MainActor @Test func questCertShareRevokeRemoveNeedReadBack() async throws {
    let now = Date()
    let ms = QuestCertRules.millis(now)
    let first = card(savedAt: ms - 1_000)
    let source = QuestCertScripted()
    let store = QuestCertStore(source: source, labels: labels())
    source.replies = [.page(QuestCertPage(items: [first]))]
    await store.load()
    #expect(store.phase == .ready)

    let issued = QuestCertCard(cardId: first.id, stages: 4, partners: 2, decisions: 1, savedAt: first.savedAt,
                               shareVersion: UUID(), shareExpiresAt: ms + 86_400_000)
    source.replies = [.page(QuestCertPage(items: [issued], token: goodToken)), .failed]
    #expect(await store.share(first) == .unconfirmed)
    #expect(store.link == nil)
    #expect(store.card(first.id) == first)

    let revokedCard = QuestCertCard(cardId: first.id, stages: 4, partners: 2, decisions: 1, savedAt: first.savedAt,
                                    shareVersion: UUID(), shareExpiresAt: nil)
    source.replies = [.page(QuestCertPage(items: [revokedCard])), .page(QuestCertPage(items: [first]))]
    #expect(await store.revoke(first) == .unconfirmed)
    #expect(!store.revoked.contains(first.id))

    // removal is confirmed only by an authenticated "missing" on the read-back
    source.replies = [.page(QuestCertPage(items: [], removed: first.id)), .page(QuestCertPage(items: [first]))]
    #expect(await store.remove(first) == .unconfirmed)
    #expect(store.cards == [first])
    source.replies = [.page(QuestCertPage(items: [], removed: first.id)), .failed]
    #expect(await store.remove(first) == .unconfirmed)
    #expect(store.cards == [first])
    source.replies = [.page(QuestCertPage(items: [], removed: first.id)), .missing]
    #expect(await store.remove(first) == .done)
    #expect(store.cards.isEmpty)

    // no share origin from the server: no link at all
    source.shareOrigin = nil
    #expect(await store.share(first) == .notOpen)
}

// MARK: paging

@MainActor @Test func questCertPagingWithoutDoubles() async throws {
    let store = QuestCertStore(source: QuestCertSample(state: "many"), labels: labels())
    await store.load()
    #expect(store.cards.count == 20)
    #expect(store.hasMore)
    #expect(await store.loadOlder())
    #expect(store.cards.count == 26)
    #expect(Set(store.cards.map(\.id)).count == 26)
    #expect(!store.hasMore)
    #expect(store.cards == QuestCertRules.newestFirst(store.cards))
    #expect(await store.loadOlder() == false)

    let shown = (0..<20).map { card(savedAt: 2_000_000 - Int64($0)) }
    let source = QuestCertScripted()
    let other = QuestCertStore(source: source, labels: labels())
    source.replies = [.page(QuestCertPage(items: shown, hasMore: true))]
    await other.load()
    source.replies = [.page(QuestCertPage(items: [shown[3], card(savedAt: 1_000)]))]
    #expect(await other.loadOlder() == false)
    #expect(other.cards == shown)
    #expect(source.routes.last == .list(before: shown.last?.id))
    #expect(QuestCertRules.appending([shown[0]], to: shown) == nil)
}

// MARK: what other people see

@Test func questCertSharedTextHasNothingPersonal() {
    let now = Date()
    let kept = card(stages: 4, partners: 2, decisions: 1, savedAt: QuestCertRules.millis(now) - 86_400_000 * 3)
    let title = QuestCertSample.finished.title
    for en in [false, true] {
        let text = QuestCertRules.shared(kept, en: en)
        #expect(text.contains("4") && text.contains("2") && text.contains("1"))
        #expect(!text.contains(title))
        #expect(!text.contains(QuestCertRules.dayLabel(kept, now: now, en: en)))
        #expect(!text.contains(kept.cardId.uuidString))
        #expect(!text.contains("\(kept.savedAt)"))
        for word in ["月", "日", "到过", "去过", "在", "@", "http"] { #expect(!text.contains(word)) }
    }
}

@Test func questCertDayLabel() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    let now = Date(timeIntervalSince1970: 1_766_394_000) // 2025-12-22 17:00 +08
    #expect(QuestCertRules.dayLabel(card(savedAt: QuestCertRules.millis(now) - 3_600_000), now: now, calendar: calendar, en: false) == "今天")
    #expect(QuestCertRules.dayLabel(card(savedAt: QuestCertRules.millis(now) - 86_400_000), now: now, calendar: calendar, en: false) == "12月21日")
}

// MARK: real build: not open yet

@MainActor @Test func questCertLiveSourceIsNotOpen() async {
    let store = QuestCertStore(source: QuestCertNotOpen(), labels: labels())
    await store.load()
    #expect(store.phase == .notOpen)
    #expect(store.cards.isEmpty)
    #expect(await store.keep(QuestCertSample.finished) == .notOpen)
    #expect(store.link == nil)
}

@MainActor @Test func questCertEverySampleCardIsValid() throws {
    let spec = try #require(L05Journey.pages.first { $0.id == "quest-cert" })
    #expect(spec.states.contains("many"))
    for state in spec.states {
        let sample = QuestCertSample(state: state)
        for card in sample.cards {
            #expect(card.valid, "\(state): \(card.stages) stages, \(card.partners) partners, \(card.decisions) decisions")
        }
    }
}
#endif

// MARK: review fixes

#if DEBUG
@Test func questCertHoldResetsAfterFailedSave() {
    var hold = QuestCertHold()
    hold.press()
    hold.release()
    #expect(hold == QuestCertHold()) // letting go early springs back
    hold.press()
    hold.complete()
    #expect(hold.held && hold.progress == 1)
    hold.release()
    #expect(hold.progress == 1) // a completed hold does not spring back by itself
    hold.press()
    #expect(hold.held)
    hold.reset() // the save ended without success
    #expect(!hold.held && hold.progress == 0)
    hold.press()
    #expect(hold.progress == 1) // a second hold fills again
    hold.release()
    #expect(hold.progress == 0)
    #expect(QuestCertHold(seed: 0.5).progress == 0.5)
    #expect(QuestCertHold(seed: 3).progress == 1)
}
#endif

@MainActor @Test func questCertTitleCountsOnlyWhenAllLoaded() async {
    #expect(QuestCertCopy.heading(ready: true, count: 20, hasMore: true) == QuestCertCopy.title)
    #expect(QuestCertCopy.heading(ready: true, count: 4, hasMore: false).zh == "4 张凭证")
    #expect(QuestCertCopy.heading(ready: true, count: 0, hasMore: false) == QuestCertCopy.title)
    #expect(QuestCertCopy.heading(ready: false, count: 4, hasMore: false) == QuestCertCopy.title)

    #if DEBUG
    let store = QuestCertStore(source: QuestCertSample(state: "many"), labels: labels())
    await store.load()
    #expect(QuestCertCopy.heading(ready: store.phase == .ready, count: store.cards.count, hasMore: store.hasMore) == QuestCertCopy.title)
    await store.loadOlder()
    #expect(QuestCertCopy.heading(ready: store.phase == .ready, count: store.cards.count, hasMore: store.hasMore).zh == "26 张凭证")
    #endif
}

@Test func questCertNotFinishedIsNotAnError() {
    #expect(QuestCertFinishPhase.after(.notFinished) == .notFinished)
    #expect(QuestCertFinishPhase.after(.failed) == .failed)
    #expect(QuestCertFinishPhase.after(.notFinished) != QuestCertFinishPhase.after(.failed))
    #expect(!QuestCertFinishPhase.notFinished.retries)
    #expect(QuestCertFinishPhase.failed.retries)
    #expect(QuestCertCopy.notFinished.zh == "故事未完成")
    #expect(QuestCertCopy.notFinished.en == "Story not finished")
    #expect(QuestCertCopy.notFinished != QuestCertCopy.failed)
    #expect(QuestCertFinishPhase.after(.signedOut) == .signedOut)
    #expect(QuestCertFinishPhase.after(.notOpen) == .notOpen)
}

#if DEBUG
@MainActor @Test func questCertFailedLinkActionRereadsOneCard() async throws {
    let now = Date()
    let ms = QuestCertRules.millis(now)
    let first = (0..<20).map { card(savedAt: ms - 1_000 - Int64($0)) }
    let older = card(savedAt: ms - 100_000)
    let source = QuestCertScripted()
    let store = QuestCertStore(source: source, labels: labels())
    source.replies = [.page(QuestCertPage(items: first, hasMore: true))]
    await store.load()
    source.replies = [.page(QuestCertPage(items: [older]))]
    #expect(await store.loadOlder())
    #expect(store.cards.count == 21)

    // the share of the page-2 card is not confirmed: read that card again, keep both pages
    source.replies = [.failed]
    #expect(await store.share(older) == .unconfirmed)
    let opened = QuestCertCard(cardId: older.id, stages: older.stages, partners: older.partners, decisions: older.decisions,
                               savedAt: older.savedAt, shareVersion: UUID(), shareExpiresAt: ms + 86_400_000)
    source.replies = [.page(QuestCertPage(items: [opened]))]
    #expect(await store.reread(older.id))
    #expect(source.routes.last == .read(older.id))
    #expect(store.cards.count == 21)
    #expect(store.card(older.id) == opened)
    #expect(store.link == nil) // no token came back, so nothing to send

    // a failed read-back leaves what is shown
    source.replies = [.failed]
    #expect(await store.reread(older.id) == false)
    #expect(store.card(older.id) == opened && store.cards.count == 21)

    // another card's reply is refused
    source.replies = [.page(QuestCertPage(items: [first[0]]))]
    #expect(await store.reread(older.id) == false)
    #expect(store.card(older.id) == opened)

    // gone on the server: only that card leaves
    source.replies = [.missing]
    #expect(await store.reread(older.id))
    #expect(store.cards == first)
    #expect(source.routes.filter { $0 == .list(before: nil) }.count == 1) // the first page was never asked for again
}
#endif

#if DEBUG
@MainActor @Test func questCertLabelsPerAccountAndClearedAtSignOut() async {
    let name = "quest-cert-tests-\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: name) else { return }
    let labels = QuestCertLabels(defaults: defaults)
    let id = UUID()
    labels.set(.init(title: "老楼散步", cover: nil), for: id, account: "a")
    #expect(labels.label(id, account: "a")?.title == "老楼散步")
    #expect(labels.label(id, account: "b") == nil) // another account never sees it
    labels.set(.init(title: "x", cover: nil), for: id, account: nil)
    #expect(labels.label(id, account: nil) == nil) // nothing stored while signed out
    labels.set(.init(title: "雾港来信", cover: nil), for: id, account: "b")
    QuestCertLabels.clearAll(defaults: defaults) // sign-out and account deletion
    #expect(labels.label(id, account: "a") == nil)
    #expect(labels.label(id, account: "b") == nil)
    #expect(defaults.stringArray(forKey: QuestCertLabels.index) == nil)
    defaults.removePersistentDomain(forName: name)
}

@MainActor @Test func questCertAccountChangeDropsOldStubs() async throws {
    let first = card()
    let source = QuestCertScripted()
    let store = QuestCertStore(source: source, labels: labels())
    source.replies = [.page(QuestCertPage(items: [first]))]
    await store.load()
    #expect(store.cards == [first] && store.account == "a")
    #expect(await store.syncAccount() == false) // same account: nothing changes

    // another account signs in while the page is open
    source.accountID = "b"
    let theirs = card()
    #expect(await store.share(first) == .signedOut) // no write under the wrong account
    #expect(store.account == "b")
    #expect(!store.cards.contains(first))
    source.replies = [.page(QuestCertPage(items: [theirs]))]
    #expect(await store.syncAccount(force: true))
    #expect(store.cards == [theirs])
    #expect(store.link == nil)

    // signed out
    source.accountID = nil
    source.replies = [.signedOut]
    #expect(await store.syncAccount())
    #expect(store.cards.isEmpty && store.phase == .signedOut)
    source.replies = [.signedOut]
    #expect(await store.keep(QuestCertSample.finished) == .signedOut)
}
#endif

@Test func questCertCopyIsShort() {
    let card = QuestCertCard(cardId: UUID(), stages: 4, partners: 2, decisions: 1, savedAt: 1_766_000_000_000,
                             shareVersion: UUID(), shareExpiresAt: nil)
    #expect(QuestCertRules.shared(card, en: false) == "通关凭证：4 章 · 2 题 · 1 个分支")
    #expect(QuestCertRules.shared(card, en: true) == "Certificate: 4 chapters · 2 puzzles · 1 branch")
    #expect(QuestCertCopy.numbers(1, 0, 0).en == "1 chapter · 0 puzzles · 0 branches")
    #expect(QuestCertCopy.keep.zh == "收藏" && QuestCertCopy.keep.en == "Collect")
    #expect(QuestCertCopy.onlyYou.zh == "仅自己可见")
    #expect(QuestCertCopy.removeDetail.zh == "删除后无法恢复")
    #expect(QuestCertCopy.revokedLine.zh == "已分享的链接已失效")
}
