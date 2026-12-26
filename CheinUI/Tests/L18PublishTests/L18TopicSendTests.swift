import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L18Publish

// publish-topic send (ui2 1222): the saved form never holds the identity fields, a saved draft comes back whole, the
// visit sends a retry to the same route (no second create), an unknown answer stays unknown, an account change
// forgets the visit, and the words say what happened.

@MainActor private final class TopicSendFake: L18PublishData {
    var l18SignedIn: Bool = true
    var l18AccountKey: String? = "7:1"
    var sends: [Int?] = []
    var saves: [Int?] = []
    var sendAnswers: [L18TopicSendResult] = []
    var saveAnswer: L18TopicDraftSaveResult = .saved(.device, topicID: nil)
    var lastPage: Data?
    var registered: [String] = []

    func l18ActivityAccess() async -> L18PublishAccess { .allowed }
    func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]> { .empty }
    func l18MerchantAccess() async -> L18MerchantAccess { .unavailable }
    func l18SearchPlaces(_ query: String) async -> CheinLoad<[L18PublishPlace]> { .empty }
    func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult { .failed(message: nil) }
    func l18UploadActivityCover(_ image: Data) async -> L18CoverUploadResult { .unavailable }
    func l18SubmitTopic(_ draft: L18TopicDraft) async -> L18TopicSubmitResult { .failed(message: nil) }
    func l18Partner(topicID: Int, type: String, partnerID: Int) async -> CheinLoad<L18PartnerInfo> { .empty }
    func l18UploadImage(_ image: Data, use: L18ImageUse) async -> L18CoverUploadResult { .unavailable }
    func l18MerchantTopic(topicID: Int) async -> CheinLoad<L18MerchantTopicInfo> { .empty }
    func l18MerchantApplyTarget(topicID: Int, nodeID: Int) async -> CheinLoad<L18MerchantApplyTarget> { .empty }
    func l18SubmitMerchantApply(_ draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult { .failed(message: nil) }

    func l18TopicNeedsIdentity(_ draft: L18TopicDraft) -> Bool { draft.tickets.contains { $0.price != "0" } }
    func l18PublisherIdentity() async -> L18PublisherIdentityStatus { .unregistered }
    func l18RegisterPublisher(_ registration: L18PublisherRegistration) async -> L18PublisherRegisterResult {
        registered.append(String(describing: registration))
        return .registered
    }
    func l18SaveTopicDraft(_ draft: L18TopicDraft, page: Data, topicID: Int?, loaded: L18TopicDraft?) async -> L18TopicDraftSaveResult {
        saves.append(topicID)
        lastPage = page
        return saveAnswer
    }
    func l18SendTopic(_ draft: L18TopicDraft, page: Data, countryCode: String?, topicID: Int?,
                      loaded: L18TopicDraft?) async -> L18TopicSendResult {
        sends.append(topicID)
        lastPage = page
        return sendAnswers.isEmpty ? .sent(.inReview, topicID: topicID ?? 501) : sendAnswers.removeFirst()
    }
}

private let topicSendObviouslyInvalidID = "ID-NOT-A-REAL-NUMBER"

private func topicSendForm() -> TopicEditorScreen.Draft {
    var form = TopicEditorScreen.Draft()
    form.name = "城市线索路线"
    form.desc = "沿着城市年轮找线索"
    form.coverV = "https://media.example/cover.jpg"
    form.cats = ["3"]
    form.chapters = [TopicEditorScreen.Chapter.fresh(id: "c1", title: "第一章")]
    form.chapters[0].nodes = [TopicEditorScreen.Stop(id: "n1", name: "思南公馆", addr: "复兴中路", game: "", desc: "", visit: 30, radius: 300, photos: 1)]
    form.tickets = [TopicEditorScreen.Ticket(id: "t1", name: "标准票", price: 39, stock: 80, child: false, saleStart: "", saleEnd: "", note: "")]
    form.realName = "测试姓名"
    form.idNo = topicSendObviouslyInvalidID
    return form
}

private func topicSendDraft(price: String = "39") -> L18TopicDraft {
    L18TopicDraft(name: "城市线索路线", about: "沿着城市年轮找线索", categoryIDs: [3], coverURL: "https://media.example/cover.jpg",
                  freeExplore: false, start: "2027-01-02 09:00", end: "2027-01-09 21:00", recruitDeadline: "",
                  chapters: [L18TopicChapter(title: "第一章", story: "开场", stops: [L18TopicStop(name: "思南公馆", address: "复兴中路", about: "", minutes: 30)])],
                  tickets: [L18TopicTicket(name: "标准票", price: price, stock: "80", saleStart: "", saleEnd: "", note: "")])
}

// MARK: saved form

@Test func savedFormNeverHoldsTheIDNumberOrTheName() throws {
    let data = L18TopicForm.archive(topicSendForm())
    let text = String(decoding: data, as: UTF8.self)
    #expect(!text.contains(topicSendObviouslyInvalidID))
    #expect(!text.contains("测试姓名"))
    let restored = try #require(L18TopicForm.restore(data))
    #expect(restored.idNo.isEmpty)
    #expect(restored.realName.isEmpty)
}

@Test func savedFormComesBackWhole() throws {
    var form = topicSendForm()
    form.realName = ""
    form.idNo = ""
    form.plot = "钟楼在 1937 年停摆"
    form.coversH = ["https://media.example/wide.jpg"]
    form.playMode = 2
    form.recruitDate = "2027-01-01"
    form.cast = []
    let restored = try #require(L18TopicForm.restore(L18TopicForm.archive(form)))
    #expect(restored == L18TopicForm.cleared(form))
    #expect(restored.chapters == form.chapters)
    #expect(restored.tickets == form.tickets)
    #expect(restored.plot == form.plot)
}

@Test func damagedOrOtherVersionFormIsNotRestored() {
    #expect(L18TopicForm.restore(nil) == nil)
    #expect(L18TopicForm.restore(Data("{}".utf8)) == nil)
    #expect(L18TopicForm.restore(Data(#"{"version":99,"form":{}}"#.utf8)) == nil)
}

@Test func seededFormShowsTheStoredRoute() {
    let form = L18TopicForm.seeded(topicSendDraft(price: "29.90"))
    #expect(form.name == "城市线索路线")
    #expect(form.cats == ["3"])
    #expect(form.chapters.count == 1)
    #expect(form.chapters.first?.nodes.first?.name == "思南公馆")
    #expect(form.tickets.first?.price == 29)
    #expect(form.idNo.isEmpty)
}

// MARK: the visit

@MainActor @Test func retryAfterAFailedStepGoesToTheSameRouteAndNeverCreatesTwice() async {
    let fake = TopicSendFake()
    fake.sendAnswers = [
        .failed(step: .country, topicID: 501, network: true, message: nil),
        .failed(step: .publish, topicID: 501, network: false, message: nil),
        .sent(.published, topicID: 501)
    ]
    let visit = L18TopicLive(data: fake, topicID: nil)
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(visit.topicID == 501)
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    let last = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(last == .sent(.published, topicID: 501))
    #expect(fake.sends == [nil, 501, 501])
    #expect(fake.sends.filter { $0 == nil }.count == 1)
    #expect(visit.outcome == .published)
}

@MainActor @Test func failedCloudDraftStepRetriesAsANewRouteOnlyWhenNothingWasCreated() async {
    let fake = TopicSendFake()
    fake.sendAnswers = [.failed(step: .draft, topicID: nil, network: false, message: nil), .sent(.inReview, topicID: 502)]
    let visit = L18TopicLive(data: fake, topicID: nil)
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(visit.topicID == nil)
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(fake.sends == [nil, nil])
    #expect(visit.outcome == .inReview)
}

@MainActor @Test func unknownAnswerStaysUnknown() async {
    let fake = TopicSendFake()
    fake.sendAnswers = [.unconfirmed(step: .publish, topicID: 501)]
    let visit = L18TopicLive(data: fake, topicID: nil)
    let result = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(result == .unconfirmed(step: .publish, topicID: 501))
    #expect(visit.unconfirmed == .publish)
    #expect(visit.outcome == nil)
    #expect(visit.topicID == 501)
    let words = L18TopicSend.unconfirmedWords(.publish)
    #expect(words.title.zh == "未确认")
    #expect(!words.title.zh.contains("未成功"))
    #expect(!words.line.zh.contains("已发布"))
}

@MainActor @Test func sendsAndSavesNeverCarryTheIDNumber() async {
    let fake = TopicSendFake()
    let visit = L18TopicLive(data: fake, topicID: nil)
    _ = await visit.save(topicSendDraft(), form: topicSendForm())
    #expect(!String(decoding: fake.lastPage ?? Data(), as: UTF8.self).contains(topicSendObviouslyInvalidID))
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(!String(decoding: fake.lastPage ?? Data(), as: UTF8.self).contains(topicSendObviouslyInvalidID))
    _ = await visit.register(name: "测试姓名", idNumber: topicSendObviouslyInvalidID, consent: true)
    #expect(fake.registered.allSatisfy { !$0.contains(topicSendObviouslyInvalidID) })
}

@MainActor @Test func registrationNeedsTheExplicitConsent() async {
    let fake = TopicSendFake()
    let visit = L18TopicLive(data: fake, topicID: nil)
    let refused = await visit.register(name: "测试姓名", idNumber: topicSendObviouslyInvalidID, consent: false)
    #expect(refused == .rejected)
    #expect(fake.registered.isEmpty)
    let needs = visit.needsRegistration(topicSendDraft())
    #expect(needs == true)
    let free = visit.needsRegistration(topicSendDraft(price: "0"))
    #expect(free == false)
    let accepted = await visit.register(name: "测试姓名", idNumber: topicSendObviouslyInvalidID, consent: true)
    #expect(accepted == .registered)
    #expect(visit.identity == .registered)
    let stillNeeds = visit.needsRegistration(topicSendDraft())
    #expect(stillNeeds == false)
}

@MainActor @Test func accountChangeForgetsTheVisit() async {
    let fake = TopicSendFake()
    fake.saveAnswer = .saved(.cloud, topicID: 501)
    let visit = L18TopicLive(data: fake, topicID: nil)
    _ = await visit.save(topicSendDraft(), form: topicSendForm())
    _ = await visit.register(name: "测试姓名", idNumber: topicSendObviouslyInvalidID, consent: true)
    #expect(visit.topicID == 501)
    #expect(visit.place == .cloud)
    let unchanged = visit.accountChanged()
    #expect(unchanged == false)
    fake.l18AccountKey = "8:2"
    let changed = visit.accountChanged()
    #expect(changed == true)
    #expect(visit.topicID == nil)
    #expect(visit.place == nil)
    #expect(visit.identity == nil)
    let again = visit.accountChanged()
    #expect(again == false)
}

@MainActor @Test func deviceSaveDoesNotBindACloudRoute() async {
    let fake = TopicSendFake()
    let visit = L18TopicLive(data: fake, topicID: nil)
    let result = await visit.save(topicSendDraft(), form: topicSendForm())
    #expect(result == .saved(.device, topicID: nil))
    #expect(visit.place == .device)
    #expect(visit.topicID == nil)
    #expect(L18TopicSend.savedWords(visit.place ?? .cloud).zh == "已保存到本机")
}

@MainActor @Test func openedRouteSendsNothingBeforeItsContentIsLoaded() async {
    let fake = TopicSendFake()
    let visit = L18TopicLive(data: fake, topicID: 77)
    let sent = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(sent == .readOnly)
    let saved = await visit.save(topicSendDraft(), form: topicSendForm())
    #expect(saved == .failed)
    #expect(fake.sends.isEmpty)
    #expect(fake.saves.isEmpty)
    visit.adopt(L18TopicEditSeed(topicID: 77, draft: topicSendDraft(), isCloudDraft: false, readOnly: false), echo: topicSendDraft())
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(fake.sends == [77])
}

@MainActor @Test func viewOnlyRouteIsNeverSent() async {
    let fake = TopicSendFake()
    let visit = L18TopicLive(data: fake, topicID: 77)
    visit.adopt(L18TopicEditSeed(topicID: 77, draft: topicSendDraft(), isCloudDraft: false, readOnly: true), echo: topicSendDraft())
    let sent = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(sent == .readOnly)
    #expect(fake.sends.isEmpty)
}

// MARK: route parameter, country

@Test func topicIDComesFromTheRouteParameter() {
    #expect(L18TopicSend.topicID(["topicId": "42"]) == 42)
    #expect(L18TopicSend.topicID(["id": "42"]) == 42)
    // The club page opens publish-topic with its own club id as `id`.
    #expect(L18TopicSend.topicID(["clubId": "9", "id": "9", "mode": "1"]) == nil)
    #expect(L18TopicSend.topicID(["topicId": "0"]) == nil)
    #expect(L18TopicSend.topicID(["name": "城市"]) == nil)
}

@Test func theRouteCountryComesFromThePlacesThenTheStorefront() {
    var draft = topicSendDraft()
    #expect(L18TopicSend.countryCode(of: draft, storefront: nil) == nil)
    #expect(L18TopicSend.countryCode(of: draft, storefront: "US") == "US")
    draft.chapters[0].stops[0].countryCode = "US"
    #expect(L18TopicSend.countryCode(of: draft, storefront: "CN") == "US")
}

// MARK: words match what happened

@Test func savedWordsSayWhereTheDraftIs() {
    #expect(L18TopicSend.savedWords(.device).zh == "已保存到本机")
    #expect(L18TopicSend.savedWords(.cloud).zh == "已保存到云端")
    #expect(L18TopicSend.bannerWords(.device).zh == "草稿已保存到本机")
    #expect(!L18TopicSend.bannerWords(.device).zh.contains("云端"))
    #expect(L18TopicSend.chipWords(.device).zh == "已存本机")
    #expect(L18TopicSend.chipWords(nil).zh == "未保存")
    #expect(L18TopicSend.savedWords(.device).en == "Saved on this device")
}

@Test func failureWordsNameTheStep() {
    #expect(L18TopicSend.failureWords(step: .country, network: false, message: nil).zh == "国家或地区未成功，请重试")
    #expect(L18TopicSend.failureWords(step: .draft, network: false, message: nil).zh == "云端草稿未成功，请重试")
    #expect(L18TopicSend.failureWords(step: .publish, network: true, message: nil).zh == "网络异常")
    #expect(L18TopicSend.registerWords(.unconfirmed).zh == "实名登记未确认")
}

@Test func outcomeWordsFollowTheServer() {
    #expect(L18TopicSend.outcomeWords(.published).title.zh == "已发布")
    #expect(L18TopicSend.outcomeWords(.published).title.en == "Published")
    #expect(L18TopicSend.outcomeWords(.inReview).title.zh == "审核中")
    #expect(L18TopicSend.outcomeWords(.inReview).title.en == "In review")
    #expect(!L18TopicSend.outcomeWords(.published).line.zh.contains("审核"))
    #expect(L18TopicSend.refusedWords("封面需要更换").title.zh == "未通过")
    #expect(L18TopicSend.refusedWords("封面需要更换").line.zh == "封面需要更换")
    #expect(L18TopicSend.refusedWords(nil).action.zh == "修改")
}

@MainActor @Test func refusedAndProblemsKeepTheRoute() async {
    let fake = TopicSendFake()
    fake.sendAnswers = [.problems([L18TopicProblem(code: nil, message: "节点缺少坐标")], topicID: 501), .refused(reason: "封面需要更换", topicID: 501)]
    let visit = L18TopicLive(data: fake, topicID: nil)
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(visit.topicID == 501)
    #expect(visit.outcome == nil)
    _ = await visit.send(topicSendDraft(), form: topicSendForm())
    #expect(fake.sends == [nil, 501])
    #expect(visit.refusal == .some("封面需要更换"))
    #expect(visit.outcome == nil)
}

// MARK: rows carry their stored keys

@Test func seededRowsCarryTheStoredKeys() {
    var draft = topicSendDraft()
    draft.chapters[0].id = "s100"
    draft.chapters[0].stops[0].id = "s1000"
    draft.tickets[0].id = "s500"
    let form = L18TopicForm.seeded(draft)
    #expect(form.chapters.first?.id == "s100")
    #expect(form.chapters.first?.nodes.first?.id == "s1000")
    #expect(form.tickets.first?.id == "s500")
}

@Test func restoredCloudDraftRowsTakeTheStoredKeysInOrder() {
    var form = topicSendForm()
    var stored = topicSendDraft()
    stored.chapters[0].id = "s100"
    stored.chapters[0].stops[0].id = "s1000"
    stored.tickets[0].id = "s500"
    L18TopicForm.rekey(&form, to: stored)
    #expect(form.chapters.first?.id == "s100")
    #expect(form.chapters.first?.nodes.first?.id == "s1000")
    #expect(form.tickets.first?.id == "s500")
    // A row with no stored row at its place stays new; the matching one still takes its key.
    var other = topicSendForm()
    other.tickets.append(TopicEditorScreen.Ticket(id: "t2", name: "亲子票", price: 59, stock: 10, child: true, saleStart: "", saleEnd: "", note: ""))
    L18TopicForm.rekey(&other, to: stored)
    #expect(other.tickets.map { $0.id } == ["s500", "t2"])
}

/// The review's example: open the cloud draft, delete stop 1, add a stop at the end, save on this device only, open
/// again. Both lists have three stops, but no stop takes another stop's key.
@Test func rekeyNeverHandsAStoredKeyToAnotherStop() {
    var stored = topicSendDraft()
    stored.chapters[0].id = "s100"
    stored.chapters[0].stops = [
        L18TopicStop(name: "站一", address: "一号路", about: "", minutes: 30, id: "s1000"),
        L18TopicStop(name: "站二", address: "二号路", about: "", minutes: 30, id: "s1001"),
        L18TopicStop(name: "站三", address: "三号路", about: "", minutes: 30, id: "s1002")
    ]
    var form = topicSendForm()
    form.chapters[0].id = "s100"
    form.chapters[0].nodes = [
        TopicEditorScreen.Stop(id: "s1001", name: "站二", addr: "二号路", game: "", desc: "", visit: 30, radius: 300, photos: 1),
        TopicEditorScreen.Stop(id: "s1002", name: "站三", addr: "三号路", game: "", desc: "", visit: 30, radius: 300, photos: 1),
        TopicEditorScreen.Stop(id: "page-n9", name: "新站", addr: "新路", game: "", desc: "", visit: 30, radius: 300, photos: 1)
    ]
    L18TopicForm.rekey(&form, to: stored)
    #expect(form.chapters[0].nodes.map { $0.id } == ["s1001", "s1002", "page-n9"])
    // A row without a stored key takes the key at its place only when name and address match.
    form.chapters[0].nodes[2] = TopicEditorScreen.Stop(id: "page-n10", name: "站三", addr: "三号路", game: "", desc: "", visit: 30, radius: 300, photos: 1)
    form.chapters[0].nodes[1].id = "page-n11"
    L18TopicForm.rekey(&form, to: stored)
    #expect(form.chapters[0].nodes.map { $0.id } == ["s1001", "page-n11", "s1002"])
}

// MARK: publish-check codes and the result states

@Test func eachCheckCodeLeadsToItsPlace() {
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: "SALE_CLUB_REQUIRED")) == .club)
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: "NODE_COUNTRY_REQUIRED")) == .place(stopID: nil))
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: "NODE_POSITION_OUTSIDE_COUNTRY", stopID: "s1001")) == .place(stopID: "s1001"))
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: "NODE_POSITION_INVALID", stopID: "s1002")) == .place(stopID: "s1002"))
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: "NODE_TIMEZONE_REQUIRED", stopID: "s1004")) == .place(stopID: "s1004"))
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: "NODE_TIMEZONE_REQUIRED", message: "server"))
        == CheinCopy(zh: "无法确认节点所在时区，请重试或重新选择地点", en: "Couldn't confirm this stop's time zone. Try again or pick its place again."))
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: "QUESTION_UNANSWERABLE", stopID: "s1000")) == .stop(stopID: "s1000"))
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: "STOP_NOT_COMPLETABLE", stopID: "s1003")) == .stop(stopID: "s1003"))
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: "STOP_NOT_COMPLETABLE", message: "服务器的话"))
        == CheinCopy(zh: "玩家无法完成该节点，请更换玩法", en: "Players can't finish this stop. Choose another way to play."))
    #expect(L18TopicSend.problemPlace(L18TopicProblem(code: L18TopicProblem.datesCode)) == .nothing)
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: L18TopicProblem.datesCode)).zh == "有效期无效，请重试")
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: "SALE_CLUB_REQUIRED", message: "server")).zh == "请选择归属俱乐部")
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: "QUESTION_UNANSWERABLE")).en.hasPrefix("Players can't answer this stop yet."))
    // A code we don't know: its reason, on the Chinese page only.
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: "NEW_CODE", message: "服务器的话")).zh == "服务器的话")
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: "NEW_CODE", message: "服务器的话")).en == "This needs a change. Edit it and try again.")
    #expect(L18TopicSend.problemWords(L18TopicProblem(code: "NEW_CODE", message: "")).zh == "这一项还需修改，请修改后重试")
    #expect(L18TopicSend.failureWords(step: .publish, network: false, message: "服务器的话").zh == "发布未成功：服务器的话")
    #expect(L18TopicSend.failureWords(step: .publish, network: false, message: "服务器的话").en == "Publishing didn't complete. Try again.")
    #expect(L18Reason.words("This photo can't be the cover. Choose another.", else: CheinCopy(zh: "失败", en: "Failed")).en == "This photo can't be the cover. Choose another.")
    #expect(L18Reason.words("Internal Server Error", else: CheinCopy(zh: "失败", en: "Failed")).en == "Failed")
}

/// QA-592: a picture without a source is named by its place on the page, never by its key.
@Test func aPictureWithoutASourceIsNamedByItsPlace() {
    var form = TopicEditorScreen.Draft.step2()
    form.coverV = "media-asset:10"
    form.coversH = ["https://a.example/b.jpg", "media-asset:11"]
    var stop = TopicEditorScreen.Stop(id: "s1", name: "钟楼", addr: "", game: "", desc: "", visit: 30, radius: 300, photos: 1)
    stop.photoURL = "media-asset:12"
    form.chapters[0].nodes = [stop]
    var block = TopicEditorScreen.Block(id: "b1", type: "image", text: "", node: "", playing: false, img: 0)
    block.url = "media-asset:13"
    form.chapters[0].blocks.append(block)
    func spot(_ key: String) -> L18TopicSend.PictureSpot {
        L18TopicSend.pictureSpot(L18TopicProblem(code: "ASSET_LICENSE_MISSING", message: "请补充素材来源和授权声明后再公开：\(key)"), in: form)
    }
    #expect(spot("media-asset:10") == .cover)
    #expect(spot("media-asset:11") == .wideCover)
    #expect(spot("media-asset:12") == .stop(chapter: 0, index: 0, name: "钟楼"))
    #expect(spot("media-asset:13") == .story(chapter: 0, title: "第一章"))
    // Another picture whose number only starts the same is not taken for it.
    #expect(spot("media-asset:101") == .unknown)
    #expect(L18TopicSend.pictureWords(spot("media-asset:12")).zh == "节点「钟楼」的图片缺少来源说明")
    #expect(L18TopicSend.pictureWords(.unknown).en == "A picture has no source on record")
}

/// A stored cover that is not a web link must not read as removed when the theme is saved.
@Test func aStoredCoverStaysOnSave() {
    #expect(L18TopicSend.isStoredPicture("https://a.example/b.jpg"))
    #expect(L18TopicSend.isStoredPicture("/profile/upload/b.jpg"))
    #expect(L18TopicSend.isStoredPicture("media-asset:12"))
    #expect(!L18TopicSend.isStoredPicture("topic-template/covers/game-relay.jpg"))
    #expect(!L18TopicSend.isStoredPicture(""))
}

@Test func aServerKeyIsNeverShownAsAReason() {
    let general = CheinCopy(zh: "失败", en: "Failed")
    #expect(L18Reason.words("请补充素材来源：media-asset:990106", else: general) == general)
    #expect(L18Reason.words("SALE_DATES_MISSING：请补充", else: general) == general)
    #expect(L18Reason.words("ASSET_LICENSE_MISSING：请补充素材来源", else: general).zh == "有一张图片缺少来源说明")
    #expect(L18TopicSend.sourceNote(0) == nil)
    #expect(L18TopicSend.sourceNote(2)?.zh == "2 个素材的来源待确认")
    #expect(L18Reason.words("封面尺寸不符合要求", else: general).zh == "封面尺寸不符合要求")
}

@Test func resultWordsFollowTheNextStep() {
    #expect(L18TopicSend.outcomeWords(.pricingNeeded).title.zh == "待定价")
    #expect(L18TopicSend.outcomeWords(.pricingNeeded).title.en == "Pricing needed")
    #expect(L18TopicSend.outcomeWords(.recruiting).title.zh == "招募中")
    #expect(L18TopicSend.outcomeWords(.recruiting).title.en == "Recruiting")
}

@Test func anUploadThatWasRunningWhenTheDraftWasKeptIsFailedWhenOpened() throws {
    var form = topicSendForm()
    form.chapters[0].blocks.append(TopicEditorScreen.Block(id: "b9", type: "image", text: "", node: "", playing: false, img: 0, upload: "uploading"))
    let restored = try #require(L18TopicForm.restore(L18TopicForm.archive(form)))
    #expect(restored.chapters[0].blocks.last?.upload == "failed")
    #expect(restored.chapters[0].blocks.last?.url == "")
}

// MARK: 归属俱乐部

@Test func anOpenedRouteKeepsItsStoredClub() {
    let one = [L18PublishOption(id: 1, name: "城市漫游社")]
    let two = one + [L18PublishOption(id: 2, name: "夜跑团")]
    // A club the author doesn't own (any more) stays; only the author's pick changes it.
    #expect(L18TopicSend.club(current: "9", owned: one, opened: true, pass: false) == "9")
    #expect(L18TopicSend.club(current: "9", owned: [], opened: true, pass: true) == "9")
    // Without a club it stays empty, unless it is a pass route and there is exactly one owned club.
    #expect(L18TopicSend.club(current: "", owned: one, opened: true, pass: false) == "")
    #expect(L18TopicSend.club(current: "", owned: one, opened: true, pass: true) == "1")
    #expect(L18TopicSend.club(current: "", owned: two, opened: true, pass: true) == "")
}

@Test func aNewRouteFillsInTheSingleOwnedClub() {
    let one = [L18PublishOption(id: 1, name: "城市漫游社")]
    let two = one + [L18PublishOption(id: 2, name: "夜跑团")]
    #expect(L18TopicSend.club(current: "", owned: one, opened: false, pass: false) == "1")
    #expect(L18TopicSend.club(current: "", owned: two, opened: false, pass: true) == "")
    #expect(L18TopicSend.club(current: "2", owned: two, opened: false, pass: true) == "2")
    #expect(L18TopicSend.club(current: "", owned: [], opened: false, pass: true) == "")
    // A restored pick the author no longer owns gives way to the single owned club.
    #expect(L18TopicSend.club(current: "9", owned: one, opened: false, pass: false) == "1")
}

@Test func aFailedClubReadChangesNothing() {
    #expect(L18TopicSend.club(current: "9", owned: nil, opened: true, pass: true) == "9")
    #expect(L18TopicSend.club(current: "", owned: nil, opened: false, pass: true) == "")
    #expect(L18TopicSend.club(current: "2", owned: nil, opened: false, pass: false) == "2")
}

@Test func twoStopsWithTheSameNameKeepTheirOwnBlocks() {
    var draft = topicSendDraft()
    draft.chapters[0].stops = [
        L18TopicStop(name: "钟楼", address: "一号路", about: "", minutes: 30, id: "s1000"),
        L18TopicStop(name: "钟楼", address: "二号路", about: "", minutes: 30, id: "s1001")
    ]
    draft.chapters[0].blocks = [
        L18TopicStoryBlock(kind: .text, content: "开场"),
        L18TopicStoryBlock(kind: .node, stopID: "s1000"),
        L18TopicStoryBlock(kind: .node, stopID: "s1001")
    ]
    let form = L18TopicForm.seeded(draft)
    let wire = L18TopicWire.story(form.chapters[0], index: 0)
    #expect(wire.gaps.isEmpty)
    #expect(wire.blocks.filter { $0.kind == .node }.map { $0.stopID } == ["s1000", "s1001"])
}

@Test func aRouteIsLoadedOncePerAccountAndTopic() {
    // Nothing finished yet (or a cancelled read): read.
    #expect(!L18TopicSend.routeLoaded(nil, account: "a1", topicID: 501))
    let key = L18TopicSend.routeKey(account: "a1", topicID: 501)
    // Back from a pushed page: not read again.
    #expect(L18TopicSend.routeLoaded(key, account: "a1", topicID: 501))
    // Another account or another topic: read.
    #expect(!L18TopicSend.routeLoaded(key, account: "a2", topicID: 501))
    #expect(!L18TopicSend.routeLoaded(key, account: "a1", topicID: 502))
    // A new route has its own key; signed out has none.
    #expect(L18TopicSend.routeKey(account: "a1", topicID: nil) == "a1:0")
    #expect(L18TopicSend.routeKey(account: nil, topicID: 501) == nil)
}

@Test func anOpenedStopShowsItsStoredPhotoAndNoSample() {
    var draft = topicSendDraft()
    draft.chapters[0].stops = [
        L18TopicStop(name: "钟楼", address: "一号路", about: "", minutes: 30, id: "s1000", photoURL: "https://media.example/stop.jpg"),
        L18TopicStop(name: "鼓楼", address: "二号路", about: "", minutes: 30, id: "s1001")
    ]
    let form = L18TopicForm.seeded(draft)
    #expect(form.chapters[0].nodes.map { $0.photos } == [0, 0])
    #expect(form.chapters[0].nodes.map { $0.photoURL } == ["https://media.example/stop.jpg", nil])
    // The page sends the photo back as it is.
    #expect(L18TopicWire.stops(form.chapters[0]).map { $0.photoURL } == ["https://media.example/stop.jpg", nil])
}

@Test func anOpenedStopShowsItsTemplateTitleAndAVisitMethod() {
    var draft = topicSendDraft()
    draft.chapters[0].stops = [
        L18TopicStop(name: "钟楼", address: "一号路", about: "", minutes: 45, id: "s1000", templateID: 77),
        L18TopicStop(name: "鼓楼", address: "二号路", about: "", minutes: 30, id: "s1001")
    ]
    let form = L18TopicForm.seeded(draft)
    // 到访方式 is an index: GPS, never the minutes.
    #expect(form.chapters[0].nodes.map { $0.visit } == [0, 0])
    #expect(form.chapters[0].nodes.map { $0.game } == ["", ""])
    let rows = [Studio2GameRef(templateID: 77, title: "细节观察")]
    let filled = L18TopicForm.templateTitles(form.chapters, rows: rows)
    #expect(filled[0].nodes.map { $0.game } == ["细节观察", ""])
    // A title already shown is never replaced.
    var named = form.chapters
    named[0].nodes[0].game = "我的玩法"
    #expect(L18TopicForm.templateTitles(named, rows: rows)[0].nodes[0].game == "我的玩法")
}

@Test func theRouteIDTravelsWithTheSavedPageAndOlderPagesStillOpen() {
    var form = TopicEditorScreen.Draft()
    form.routeID = "route-a"
    form.name = "钟楼线"
    let page = L18TopicForm.archive(form)
    #expect(L18TopicPage.routeID(page) == "route-a")
    #expect(L18TopicForm.restore(page)?.routeID == "route-a")
    // A page saved before the id existed opens, without one.
    var older = TopicEditorScreen.Draft()
    older.name = "钟楼线"
    let olderPage = L18TopicForm.archive(older)
    #expect(L18TopicPage.routeID(olderPage) == nil)
    #expect(L18TopicForm.restore(olderPage)?.name == "钟楼线")
}

/// 发布到创意广场: no live send carries it, so a live page shows no switch.
@Test func aLivePageHasNoPlazaSwitch() {
    #expect(L18TopicSend.offersCreativePlaza(live: true) == false)
    #expect(L18TopicSend.offersCreativePlaza(live: false) == true)
}

/// A refusal's own sentence shows whole up to 80 characters; a longer one gives our general line, never a cut one.
@Test func aRefusalShowsWholeUpToEightyCharacters() {
    let general = CheinCopy(zh: "未能保存到访方式", en: "Visit method not saved")
    let seventy: String = String(repeating: "该", count: 70)
    #expect(L18Reason.words(seventy, else: general).zh == seventy)
    let eighty: String = String(repeating: "该", count: 80)
    #expect(L18Reason.words(eighty, else: general).zh == eighty)
    let longer: String = String(repeating: "该", count: 81)
    #expect(L18Reason.words(longer, else: general) == general)
}
