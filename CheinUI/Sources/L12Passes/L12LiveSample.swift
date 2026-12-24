#if DEBUG
import CheinRoute
import Foundation
import SwiftUI

/// The live participation pages with scripted answers, for CheinHost pictures and previews only (the app never shows
/// them): `participation-list@live`, `@live-empty`, `@live-error`, `participation-detail@live`, `@live-completed`, and
/// `market-membership@owned` (a pass bought in the mini-program, read outside the Apple sale: no plans, no buying).
/// The screens run their live path (`L12Live.data`), the one Release draws, beside the sample states.
enum L12LiveSample {
    static let states = ["live", "live-empty", "live-error", "live-completed"]
    static let pages: Set<String> = ["participation-list", "participation-detail"]

    static func handles(_ pageID: String, _ state: String) -> Bool {
        (pages.contains(pageID) && states.contains(state)) || (pageID == "market-membership" && state == "owned")
    }

    /// The record a detail picture opens: an upcoming activity that can still be cancelled, or a completed topic.
    static func recordID(_ state: String) -> String { state == "live-completed" ? "9003" : "9001" }

    /// Set by the passes root for a `live*` state of these pages, cleared for every other state.
    @MainActor static var data: L12PassesData?

    @MainActor static func use(pageID: String, state: String) {
        data = handles(pageID, state) ? L12LiveSampleData(state: state) : nil
    }
}

@MainActor
private final class L12LiveSampleData: L12PassesData {
    let state: String
    let isSignedIn = true

    init(state: String) { self.state = state }

    func requestSignIn() {}
    func market() async -> CheinLoad<L12LiveMarket> { .empty }
    func passDetail(productID: String) async -> CheinLoad<L12LivePassDetail> { .empty }
    func passOrder(orderNo: String) async -> CheinLoad<L12LivePassOrder> { .empty }
    /// The owned pass as `L12PassesLive.ownedOnly` answers it: the active page with its dates, no plans, no buying.
    func membership() async -> CheinLoad<L12LiveMembership> {
        guard state == "owned" else { return .failed(message: "") }
        return .loaded(L12LiveMembership(pageState: "active", active: true, validTo: "2027.01.12", daysTotal: 30,
                                         daysRemaining: 19, libraryCount: 12, plans: [], purchasesEnabled: false))
    }
    func library(kind: String) async -> CheinLoad<[L12LiveTheme]> { .empty }
    func claimGift(token: String) async -> L12LiveClaim { .missing }
    func redeemEnabled() async -> Bool { false }
    func redeemCode(_ code: String) async -> L12LiveClaim { .unknown }

    func participations() async -> CheinLoad<[L12LiveRecord]> {
        switch state {
        case "live-empty": return .empty
        case "live-error": return .failed(message: "")
        default: return .loaded(Self.records)
        }
    }

    func participation(id: String) async -> CheinLoad<L12LiveRecord> {
        guard let record = Self.records.first(where: { $0.id == id }) else { return .empty }
        return .loaded(record)
    }

    private static let records: [L12LiveRecord] = [
        L12LiveRecord(id: "9001", sourceID: "101", isTopic: false, name: "外滩夜行 · 冬夜篇", state: "notStarted", kind: "activity",
                      date: "12.27", address: "外滩源 · 圆明园路 169 号", verified: false, voucher: true,
                      cover: picture("fe-night.jpg"), canCancel: true),
        L12LiveRecord(id: "9002", sourceID: "88", isTopic: true, name: "苏州河胶片计划", state: "inProgress", kind: "topic",
                      date: "12.20 – 12.31", address: "苏州河 · 四行仓库", verified: nil, voucher: false,
                      cover: picture("shanghai-slice.jpg"), canCancel: false),
        L12LiveRecord(id: "9003", sourceID: "93", isTopic: true, name: "街头寻味猎人", state: "completed", kind: "topic",
                      date: "12.08", address: "愚园路 · 江苏路口", verified: true, voucher: true,
                      cover: picture("flavor-tour.jpg"), canCancel: false),
        L12LiveRecord(id: "9004", sourceID: "77", isTopic: false, name: "城市相机 · 秋日限定", state: "refunded", kind: "activity",
                      date: "11.15", address: "武康路 · 武康大楼", verified: nil, voucher: false,
                      cover: picture("city-camera.jpg"), canCancel: false)
    ]

    /// A bundled picture by address, so the page loads it the way it loads a server's.
    private static func picture(_ path: String) -> String {
        Bundle.main.url(forResource: "CheinUI_CheinAssets", withExtension: "bundle").flatMap(Bundle.init(url:))?
            .url(forResource: path, withExtension: nil, subdirectory: "assets")?.absoluteString ?? ""
    }
}

#Preview("participation-list live") { L12PassesRoot(pageID: "participation-list", state: "live") }
#Preview("market-membership owned") { L12PassesRoot(pageID: "market-membership", state: "owned") }
#Preview("participation-detail live") { L12PassesRoot(pageID: "participation-detail", state: "live") }
#endif
