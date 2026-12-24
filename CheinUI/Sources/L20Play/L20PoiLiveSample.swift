import SwiftUI
import CheinRoute

/// The live data poi-challenge reads: the scripted provider of `poi-challenge@live` (DEBUG only), else the app's.
@MainActor func l20PoiData() -> L20PlayData? {
    #if DEBUG
    if let scripted = L20PoiLiveSample.data { return scripted }
    #endif
    return CheinData.resolve(L20PlayData.self)
}

#if DEBUG
/// `poi-challenge@live` (PAGE-STANDARD "Pictures for 27", std-poi-detail-1223): the real live challenge with scripted,
/// real-looking answers that arrive late (a public place, no player data). CheinHost and previews only.
enum L20PoiLiveSample {
    nonisolated(unsafe) static var data: L20PlayData?
    static let poiID = "3102"

    /// Called by the host for its root page: installs the script for `poi-challenge@live`, removes it otherwise.
    @MainActor static func prepare(pageID: String, state: String, params: [String: String]) -> (state: String, params: [String: String]) {
        guard pageID == "poi-challenge", state == "live" else {
            data = nil
            return (state, params)
        }
        data = L20PoiLiveSampleData()
        return ("loading", ["poiId": poiID])
    }
}

@MainActor final class L20PoiLiveSampleData: L20PlayData {
    func l20Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }

    func l20PlayScan(activityID: Int?, topicID: Int?, nodeID: Int, code: String) async -> L20PlayScanResult { .unavailable }

    var l20SignedIn: Bool { true }

    var l20CodeOpen: Bool { false }

    func l20PoiNode(id: Int) async -> CheinLoad<L20PoiNode> {
        try? await Task.sleep(nanoseconds: 900_000_000)
        return .loaded(L20PoiNode(
            id: id, name: "苏州河书店", address: "北苏州路 470 号", photoRequired: true,
            photoRequirement: "画面包含二楼的河景窗", question: "二楼的河景窗正对着哪座桥？",
            options: [L20PoiOption(id: "A", text: "外白渡桥"), L20PoiOption(id: "B", text: "乍浦路桥")],
            completed: false, availability: .open, latitude: 31.24205, longitude: 121.48455, badgeCode: nil
        ))
    }

    func l20PoiUploadPhoto(id: Int, jpeg: Data, width: Int, height: Int) async -> L20PoiPhotoResult {
        try? await Task.sleep(nanoseconds: 600_000_000)
        return .unavailable
    }

    func l20PoiSubmit(node: L20PoiNode, photoURL: String?, optionIndex: Int?) async -> L20PoiSubmitResult {
        try? await Task.sleep(nanoseconds: 600_000_000)
        return .unavailable
    }
}
#endif
