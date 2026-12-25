#if DEBUG
import CheinRoute
import Foundation

/// The live publishing pages with scripted answers: the `@live` CheinHost picture states (host-states.txt) of
/// publish-topic, project-edit, template-editor, publish-activity and publish-map. Each shot is its own app start, so the
/// provider registered here never reaches another page. Debug only; the app itself never shows it.
@MainActor
final class L18PublishLiveSample: L18PublishData {
    /// Registers the scripted provider unless a real one is there (Debug host only).
    static func install() {
        guard CheinData.resolve(L18PublishData.self) == nil else { return }
        CheinData.register(L18PublishData.self, L18PublishLiveSample())
    }

    /// A route on the Bund, as an author would publish it: places with their real coordinates.
    static let places: [String: (latitude: Double, longitude: Double)] = [
        "思南公馆": (31.21562, 121.46828), "周公馆": (31.21640, 121.47003), "上海音乐厅": (31.22711, 121.47960),
        "大世界": (31.22981, 121.48123), "和平饭店": (31.24083, 121.49040), "外滩信号塔": (31.23512, 121.49398)
    ]

    var l18SignedIn: Bool = true
    var l18AccountKey: String? = "live-sample"
    var l18StorefrontCountry: String? { "CN" }

    func l18ActivityAccess() async -> L18PublishAccess { .allowed }

    func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]> {
        switch kind {
        case .activityCategories:
            return .loaded([L18PublishOption(id: 1, name: "城市漫步"), L18PublishOption(id: 2, name: "摄影"),
                            L18PublishOption(id: 3, name: "美食探店"), L18PublishOption(id: 4, name: "历史建筑")])
        case .templateCategories:
            return .loaded([L18PublishOption(id: 41, name: "解谜"), L18PublishOption(id: 42, name: "拍照"),
                            L18PublishOption(id: 43, name: "观察")])
        case .topicCategories:
            return .loaded([L18PublishOption(id: 11, name: "城市定向"), L18PublishOption(id: 12, name: "历史人文"),
                            L18PublishOption(id: 13, name: "美食"), L18PublishOption(id: 14, name: "夜游")])
        case .templates:
            return .loaded([L18PublishOption(id: 21, name: "门牌上的年份", detail: "2-4 人"),
                            L18PublishOption(id: 22, name: "钟楼的第十三声", detail: "1-6 人")])
        case .collaborators:
            return .loaded([L18PublishOption(id: 31, name: "林野", detail: "外滩夜行俱乐部"),
                            L18PublishOption(id: 32, name: "阿柚", detail: "苏州河摄影社")])
        }
    }

    func l18MerchantAccess() async -> L18MerchantAccess { .unavailable }

    func l18SearchPlaces(_ query: String) async -> CheinLoad<[L18PublishPlace]> {
        let rows: [L18PublishPlace] = Self.places
            .filter { (entry: (key: String, value: (latitude: Double, longitude: Double))) -> Bool in query.isEmpty || entry.key.contains(query) }
            .map { (entry: (key: String, value: (latitude: Double, longitude: Double))) -> L18PublishPlace in
                L18PublishPlace(name: entry.key, address: "上海市黄浦区", latitude: entry.value.latitude, longitude: entry.value.longitude, countryCode: "CN")
            }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    /// Stored, after a moment on 正在发布 (`publish-activity@live-sent`).
    func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult {
        try? await Task.sleep(nanoseconds: 600_000_000)
        return .published
    }
    func l18UploadActivityCover(_ image: Data) async -> L18CoverUploadResult { .unavailable }
    func l18SubmitTopic(_ draft: L18TopicDraft) async -> L18TopicSubmitResult { .failed(message: nil) }
    func l18Partner(topicID: Int, type: String, partnerID: Int) async -> CheinLoad<L18PartnerInfo> { .empty }
    func l18UploadImage(_ image: Data, use: L18ImageUse) async -> L18CoverUploadResult { .unavailable }
    func l18MerchantTopic(topicID: Int) async -> CheinLoad<L18MerchantTopicInfo> { .empty }
    func l18MerchantApplyTarget(topicID: Int, nodeID: Int) async -> CheinLoad<L18MerchantApplyTarget> { .empty }
    func l18SubmitMerchantApply(_ draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult { .failed(message: nil) }

    func l18TopicNeedsIdentity(_ draft: L18TopicDraft) -> Bool { false }
    func l18PublisherIdentity() async -> L18PublisherIdentityStatus { .notRequired }
    func l18RegisterPublisher(_ registration: L18PublisherRegistration) async -> L18PublisherRegisterResult { .registered }
    func l18SaveTopicDraft(_ draft: L18TopicDraft, page: Data, topicID: Int?, loaded: L18TopicDraft?) async -> L18TopicDraftSaveResult {
        .saved(.device, topicID: nil)
    }
    func l18SendTopic(_ draft: L18TopicDraft, page: Data, countryCode: String?, topicID: Int?,
                      loaded: L18TopicDraft?) async -> L18TopicSendResult {
        .sent(.inReview, topicID: topicID ?? 501)
    }

    func l18OwnedClubs() async -> CheinLoad<[L18PublishOption]> {
        .loaded([L18PublishOption(id: 101, name: "外滩夜行俱乐部"), L18PublishOption(id: 102, name: "苏州河摄影社")])
    }

    /// project-edit@live: one of the author's published routes, as its edit detail reads.
    func l18TopicEditSeed(topicID: Int) async -> CheinLoad<L18TopicEditSeed> {
        func stop(_ name: String, _ address: String) -> L18TopicStop {
            let point = Self.places[name]
            return L18TopicStop(name: name, address: address, about: "", minutes: 30, latitude: point?.latitude,
                                longitude: point?.longitude, countryCode: "CN")
        }
        let draft = L18TopicDraft(
            name: "外滩夜行线", about: "从思南路走到外滩，在老建筑的门牌和钟声里找出城市的年份。", categoryIDs: [11, 14],
            coverURL: nil, freeExplore: false, start: "2027-01-09 19:00", end: "2027-03-31 22:00", recruitDeadline: "",
            chapters: [
                L18TopicChapter(title: "第一章 · 门牌上的年份", story: "老城厢的门牌藏着建筑落成的年份。", stops: [stop("思南公馆", "复兴中路 505 号"), stop("周公馆", "思南路 73 号")]),
                L18TopicChapter(title: "第二章 · 消失的钟楼", story: "钟楼在 1937 年停摆。", stops: [stop("上海音乐厅", "延安东路 523 号"), stop("大世界", "西藏南路 1 号")]),
                L18TopicChapter(title: "第三章 · 年轮的终点", story: "最后一组数字指向外滩。", stops: [stop("和平饭店", "南京东路 20 号"), stop("外滩信号塔", "中山东二路 1 号")])
            ],
            tickets: [L18TopicTicket(name: "标准票", price: "68", stock: "120", saleStart: "", saleEnd: "", note: ""),
                      L18TopicTicket(name: "双人票", price: "118", stock: "40", saleStart: "", saleEnd: "", note: "")]
        )
        return .loaded(L18TopicEditSeed(topicID: topicID, draft: draft, isCloudDraft: false, readOnly: false))
    }

    /// template-editor@live: one of the author's own templates, read into the form.
    func l18LoadTemplate(id: Int, visit: UUID) async -> L18TemplateLoadResult {
        var form = L18TemplateDraft(title: "钟楼的第十三声", highlights: "听钟声数年份，找出停摆的那一刻", categoryIDs: [12],
                                    materials: "手机", rules: ["到达上海音乐厅门口", "数清钟楼浮雕上的数字", "输入答案"],
                                    modules: ["finish", "reward"], game: "qaText", join: "gps",
                                    question: "钟楼停摆的那一年是？", answer: "1937")
        form.rewardMedal = true
        form.medalName = "守钟人"
        form.hints = true
        form.hint1 = "留意门楣上的浮雕"
        return .loaded(form, isDraft: false)
    }

    /// template-editor@live-adopt: 应用 a library template, the copy opened as this account's draft (12);
    /// template-editor@live-adopt-unknown: the adoption was sent and its answer is not known yet (any other id).
    func l18AdoptTemplate(sourceID: Int, visit: UUID) async -> L18TemplateAdoptResult {
        guard sourceID == 12 else { return .pending }
        var form = L18TemplateDraft(title: "门牌上的年份", highlights: "沿街读门牌，拼出建筑落成的年份", categoryIDs: [12],
                                    materials: "手机", rules: ["找到思南公馆的门牌", "记下门牌上的年份", "输入答案"],
                                    modules: ["finish", "reward"], game: "qaText", join: "gps",
                                    question: "思南公馆门牌上写着哪一年？", answer: "1926")
        form.rewardMedal = true
        form.medalName = "读门人"
        return .loaded(form, id: 501)
    }
}
#endif
