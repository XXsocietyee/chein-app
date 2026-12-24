#if DEBUG
import CheinRoute
import Foundation

/// The signed-in app's own merchant and partner pages with scripted answers: the `@live` host states, listed in
/// `L17Topics/host-states.txt` (the publishing lane keeps `L18Publish/host-states.txt` to itself), beside the
/// approved pages' sample states. DEBUG only; the app never registers it.
enum L18LiveSample {
    static let pages: Set<String> = ["topic-merchant-info", "topic-merchant-apply", "topic-pricing-partner"]

    /// Registers the scripted provider and turns `live` into the page's own live state with the ids a real link
    /// carries. Nil when `state` is not live.
    @MainActor
    static func install(pageID: String, state: String, params: [String: String]) -> (state: String, params: [String: String])? {
        guard state == "live", pages.contains(pageID) else { return nil }
        CheinData.register(L18PublishData.self, L18LiveSampleData.shared)
        var next = params
        next["topicId"] = next["topicId"] ?? "301"
        switch pageID {
        case "topic-merchant-apply": next["nodeId"] = next["nodeId"] ?? "3012"
        case "topic-pricing-partner":
            next["toId"] = next["toId"] ?? "88"
            next["toType"] = next["toType"] ?? "club"
        default: break
        }
        return ("normal", next)
    }
}

@MainActor
private final class L18LiveSampleData: L18PublishData {
    static let shared = L18LiveSampleData()

    var l18SignedIn: Bool { true }
    func l18ActivityAccess() async -> L18PublishAccess { .allowed }
    func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]> { .empty }
    func l18MerchantAccess() async -> L18MerchantAccess { .allowed }
    func l18SearchPlaces(_ query: String) async -> CheinLoad<[L18PublishPlace]> { .empty }
    func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult { .unknown }
    func l18UploadActivityCover(_ image: Data) async -> L18CoverUploadResult { .unavailable }
    func l18SubmitTopic(_ draft: L18TopicDraft) async -> L18TopicSubmitResult { .unknown }
    func l18UploadImage(_ image: Data, use: L18ImageUse) async -> L18CoverUploadResult { .unavailable }
    func l18SubmitMerchantApply(_ draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult { .unknown }

    func l18Partner(topicID: Int, type: String, partnerID: Int) async -> CheinLoad<L18PartnerInfo> {
        .loaded(L18PartnerInfo(
            partnerID: partnerID, club: type == "club", name: "外滩夜行俱乐部",
            about: "专注城市夜行与老建筑导览，每周五、周六各带一场。",
            rows: [L18PartnerRow(label: "主理人", value: "陈一鸣"),
                   L18PartnerRow(label: "所在城市", value: "上海"),
                   L18PartnerRow(label: "集合点", value: "外滩源 · 圆明园路 97 号", mapLink: true),
                   L18PartnerRow(label: "成员", value: "86 人")],
            mode: 1, shareRate: 18, fixedFee: 0, foot: "开售后条款锁定"))
    }

    func l18MerchantTopic(topicID: Int) async -> CheinLoad<L18MerchantTopicInfo> {
        var info = L18MerchantTopicInfo(
            topicID: topicID, title: "老城厢年份线索",
            about: "沿着老城厢的门牌与石库门，找出每栋房子的建造年份。第二章在豫园路一带，玩家到店出示通行证完成一题。",
            coverURL: "topic-template/covers/topic-treasure-hunter.jpg", start: "2026-12-13", end: "2027-01-31",
            state: "done", reason: "", chapterTitle: "第二章 · 消失的钟楼", nodeName: "豫园路茶室",
            nodeAddress: "上海市黄浦区豫园路 88 号", nodeID: 3012, total: 42, verified: 31)
        info.registrationID = 7701
        return .loaded(info)
    }

    func l18MerchantApplyTarget(topicID: Int, nodeID: Int) async -> CheinLoad<L18MerchantApplyTarget> {
        let shop = L18MerchantPlace(name: "豫园路茶室", address: "上海市黄浦区豫园路 88 号", latitude: "31.2272", longitude: "121.4920")
        let node = L18MerchantPlace(name: "老城厢 · 钟楼旧址", address: "上海市黄浦区方浜中路 269 号", latitude: "31.2259", longitude: "121.4887")
        return .loaded(L18MerchantApplyTarget(
            topicID: topicID, nodeID: nodeID, topicTitle: "老城厢年份线索", chapterTitle: "第二章 · 消失的钟楼",
            nodeName: "老城厢 · 钟楼旧址", shop: shop, shopHours: "10:00–21:30",
            shopCoverURL: "topic-template/covers/game-diy-drink.jpg", places: [shop, node]))
    }
}
#endif
