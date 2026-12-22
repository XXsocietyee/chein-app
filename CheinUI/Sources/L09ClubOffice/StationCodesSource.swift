import CheinRoute
import Foundation

// MARK: - station-codes: data seam
//
// What the backend has today (XXsocietyee/chengyin, master, read 12-22):
// - every station (cms_topic_node) has a static `checkin_code` (32 hex, `CmsTopicNodeServiceImpl.newCheckinCode`);
//   `/api/play/checkin` resolves a scanned code to its station;
// - `POST /api/merchant/chapter-node/poster-code` returns that code to the shop owner only; there is no club-host read
//   of a session's station codes and no route that replaces a station's code ("换码会让已印好的海报全部作废，所以不做成自助按钮");
// - `POST /api/official/command` `attendance-rotate` (更换签到码 in the mini-program) rotates a participant's own
//   check-in credential (64 hex), not a station's.
// So the live source answers "not open yet" and nothing calls a server. The page needs, per session:
// the stations in route order with one `CHEIN-` code each, the viewer's role, and a replace-all call.

@MainActor public protocol StationCodesSource: AnyObject {
    /// Who is signed in ("" while signed out). A change reads the page again and drops the codes on screen.
    var stationCodesAccountKey: String { get }
    /// The session's stations with their current codes and the viewer's role in the club.
    func stationCodes(sessionID: Int) async -> CheinLoad<StationCodesSet>
    /// 换一套码: replaces every code of the session at once; the old ones stop working. Returns the new set.
    func replaceStationCodes(sessionID: Int) async -> CheinLoad<StationCodesSet>
}

public enum StationCodesMessage {
    /// The server part does not exist yet: the page shows its not-open state once, with a way back.
    public static let notOpen = "station-codes.not-open"
}

/// The live source until the routes exist: always "not open yet".
@MainActor public final class StationCodesNotOpen: StationCodesSource {
    public init() {}
    public var stationCodesAccountKey: String { "" }
    public func stationCodes(sessionID: Int) async -> CheinLoad<StationCodesSet> { .failed(message: StationCodesMessage.notOpen) }
    public func replaceStationCodes(sessionID: Int) async -> CheinLoad<StationCodesSet> { .failed(message: StationCodesMessage.notOpen) }
}

enum StationCodesSources {
    /// A registered source, the DEBUG sample when samples are allowed, otherwise not open.
    @MainActor static func current() -> StationCodesSource {
        if let live = CheinData.resolve(StationCodesSource.self) { return live }
        #if DEBUG
        if CheinData.samplesAllowed { return StationCodesSample.shared }
        #endif
        return StationCodesNotOpen()
    }

    /// `sessionId`, also `activityId` or the prototype's `id`.
    static func sessionID(_ params: [String: String]) -> Int? {
        L09Params.int(params, "sessionId") ?? L09Params.int(params, "activityId") ?? L09Params.int(params, "id")
    }
}

#if DEBUG
/// Previews, CheinHost and tests only.
@MainActor final class StationCodesSample: StationCodesSource {
    static let shared = StationCodesSample()
    static let names = ["外滩源", "钟楼下", "靠窗的位子", "外白渡桥", "老商会", "新天地", "老公寓", "邮政大楼", "圆明园路", "乍浦路桥", "黄浦公园", "虎丘路", "北京东路", "滇池路"]
    private var round = 0
    var stationCodesAccountKey: String { "sample" }
    var count = 4

    static func codes(seed: Int, count: Int) -> [String] {
        let alphabet = Array("23456789ABCDEFGHJKLMNPQRSTUVWXYZ")
        var x = UInt64(seed)
        return (0..<count).map { _ in
            "CHEIN-" + String((0..<8).map { _ in
                x = x &* 6364136223846793005 &+ 1442695040888963407
                return alphabet[Int((x >> 33) % UInt64(alphabet.count))]
            })
        }
    }

    static func set(count: Int, seed: Int, role: StationCodesRole = .host) -> StationCodesSet {
        let codes = codes(seed: seed, count: count)
        let stations = (0..<count).map { StationCodesStation(id: "n\($0 + 1)", number: $0 + 1, name: names[$0 % names.count], code: codes[$0]) }
        return StationCodesSet(sessionID: 1222, sessionName: "老楼散步", stations: stations, role: role)
    }

    func stationCodes(sessionID: Int) async -> CheinLoad<StationCodesSet> {
        try? await Task.sleep(for: .milliseconds(400))
        return .loaded(Self.set(count: count, seed: 311 + round))
    }

    func replaceStationCodes(sessionID: Int) async -> CheinLoad<StationCodesSet> {
        try? await Task.sleep(for: .milliseconds(600))
        round += 1
        return .loaded(Self.set(count: count, seed: 311 + round))
    }
}
#endif
