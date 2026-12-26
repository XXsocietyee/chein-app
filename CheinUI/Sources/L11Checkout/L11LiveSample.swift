#if DEBUG
import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

/// The live event pages with scripted answers, for CheinHost pictures and previews only (the app never shows them):
/// `activity-detail@live`, `@live-ended`, `@live-owner`, `@live-full`, `@live-waitlist`, `@live-empty`, `@live-error` and `official-detail@live`, `@live-joined`,
/// `@live-empty`, `@live-error`, `@live-nocover`. They draw `L11LiveDetailRoot`, the view Release draws, beside the sample
/// page's states. The scripted covers are bundled pictures the sample pages use; `live-nocover` keeps the missing-cover look.
enum L11LiveSample {
    static let states = ["live", "live-ended", "live-joined", "live-empty", "live-owner", "live-error", "live-nocover", "live-full", "live-waitlist"]

    /// The scheme of a scripted cover: `chein-sample:<bundled picture>`. Only this DEBUG file writes it and only
    /// `L11LiveCover` (DEBUG) reads it; Release takes https covers only.
    static let coverScheme = "chein-sample:"

    /// The bundled picture a scripted cover names, nil for every other address.
    static func bundledCover(_ raw: String?) -> String? {
        guard let raw, raw.hasPrefix(coverScheme) else { return nil }
        let path = String(raw.dropFirst(coverScheme.count))
        return path.isEmpty ? nil : path
    }

    static func handles(_ pageID: String, _ state: String) -> Bool {
        L11LiveDetailRoute.isLive(pageID) && states.contains(state)
    }

    @MainActor static func root(pageID: String, state: String) -> some View {
        L11LiveDetailRoot(pageID: pageID, rawID: pageID == "official-detail" ? "72" : "101", data: L11LiveSampleData(state: state))
    }
}

@MainActor
private final class L11LiveSampleData: L11CheckoutData {
    let state: String
    let isSignedIn = true

    init(state: String) { self.state = state }

    func activity(id: String) async -> L11LiveRead<L11LiveActivity> {
        switch state {
        case "live-empty": return .notFound
        case "live-error": return .failed
        default: break
        }
        let ended = state == "live-ended"
        // QA-521: a full event without and with a waitlist.
        let full = state == "live-full" || state == "live-waitlist"
        let action: L11LiveAction = switch state {
        case "live-ended": .unavailable(L11LiveCopy(zh: "活动已结束", en: "Event ended"))
        case "live-owner": .hostCancel
        case "live-full": .unavailable(L11LiveCopy(zh: "暂无可报名票种", en: "No tickets available"))
        case "live-waitlist": .waitlist(.join)
        default: .signUp
        }
        return .loaded(L11LiveActivity(
            id: id, name: "外滩夜行 · 冬夜篇", coverURL: cover, stage: ended ? .ended : (full ? .full : .open),
            statusText: nil, dateText: "12月12日 周六 19:30 – 22:00", category: "城市探索",
            place: "外滩源 · 圆明园路 169 号", joined: ended ? 86 : 42, rating: "4.8", reviewCount: 2,
            about: "跟着老建筑的灯光走完外滩源，七个节点，每到一处解开一段百年前的故事。全程步行约 3 公里，适合两到四人同行。",
            host: "外滩夜行俱乐部", hostIsShop: false,
            tickets: [
                L11LiveTicket(id: "1", name: "单人票", price: 68, left: ended || full ? 0 : 14,
                              when: "12月12日 周六 19:30 – 22:00", closed: ended)
            ],
            action: action,
            topicID: "88",
            hostMemberID: "7",
            plays: [L11LivePlay(id: "0", title: "老建筑寻光", players: "2-4", minutes: 90, templateID: "501")],
            reviews: [
                L11LiveReview(id: "0", author: "林小满", when: "12-13 22:41", rating: 5, text: "节点设计很用心，最后一站的灯光很惊喜。"),
                L11LiveReview(id: "1", author: "阿澈", when: "12-13 21:05", rating: 4, text: "路线不累，适合两个人慢慢走。")
            ]))
    }

    func officialEvent(id: String) async -> L11LiveRead<L11LiveOfficialEvent> {
        switch state {
        case "live-empty": return .notFound
        case "live-error": return .failed
        default: break
        }
        let joined = state == "live-joined"
        return .loaded(L11LiveOfficialEvent(
            id: id, title: "外滩夜行档案", subtitle: "一个月内，沿黄浦江完成四项城市任务", coverURL: cover,
            stage: .open, city: "上海 · 外滩", dateText: "12月1日 – 12月31日", participants: 1284,
            story: "十二月的每个夜晚，外滩的灯会为走完任务的人多亮一会儿。四项任务可以按任意顺序完成。",
            missions: [
                L11LiveMission(id: "m1", title: "点亮外白渡桥", detail: "在桥头完成一次打卡", done: joined ? true : nil),
                L11LiveMission(id: "m2", title: "找到海关大楼的钟", detail: "拍下整点的钟面", done: joined ? false : nil),
                L11LiveMission(id: "m3", title: "走完滨江步道", detail: "从十六铺走到外白渡桥", done: joined ? false : nil),
                L11LiveMission(id: "m4", title: "寄一张外滩明信片", detail: "在外滩邮局盖一枚纪念戳", done: joined ? false : nil)
            ],
            notice: nil,
            action: joined ? .unavailable(L11LiveCopy(zh: "已报名", en: "Signed up")) : .signUp,
            signedUp: joined, category: "城市探索"))
    }

    func registration(activityID: String) -> AnyView? { nil }

    func reviewWriteOpen(activityID: String) -> Bool { true }

    /// The app's own sign-up button stands in the dock; here a button that sends nothing.
    func officialSignup(eventID: String, refresh: @escaping @MainActor () async -> Bool) -> L11LiveOfficialSignup? {
        L11LiveOfficialSignup(recovery: AnyView(EmptyView()), safety: AnyView(EmptyView()),
                              button: AnyView(L11LiveSampleSignUp()))
    }

    /// The sample pages' cover (`activity.img`, the official hero): fe-night.jpg; none in `live-nocover`.
    private var cover: String? { state == "live-nocover" ? nil : L11LiveSample.coverScheme + "fe-night.jpg" }
}

private struct L11LiveSampleSignUp: View {
    @Environment(\.cheinLang) private var lang
    var body: some View { L11DockButton(title: CheinCopy(zh: "报名", en: "Sign up").text(lang)) {} }
}

#Preview("activity-detail live") { L11CheckoutRoot(pageID: "activity-detail", state: "live") }
#Preview("official-detail live, joined") { L11CheckoutRoot(pageID: "official-detail", state: "live-joined") }
#endif
