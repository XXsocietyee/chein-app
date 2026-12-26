import Foundation
import SwiftUI
import CheinRoute

/// Every live read of this lane goes through here: the provider the app registered, or (DEBUG only, the `@live`
/// picture states) the scripted one installed by `L04LiveSampleRoot`.
@MainActor func l04Live<T>(_ type: T.Type) -> T? {
    #if DEBUG
    if let scripted = L04LiveSampleStore.providers[ObjectIdentifier(type)] as? T { return scripted }
    #endif
    return CheinData.resolve(type)
}

#if DEBUG
/// The scripted providers of a `<page>@live` state. Empty outside it; never used in Release.
enum L04LiveSampleStore {
    nonisolated(unsafe) static var providers: [ObjectIdentifier: Any] = [:]

    static func install<T>(_ type: T.Type, _ provider: T) { providers[ObjectIdentifier(type)] = provider }
    static func reset() { providers.removeAll() }
}

/// `roam-passport@live`, `roam-history@live`, `roam-record@live` (PAGE-STANDARD "Pictures for 27"): the live page of the
/// signed-in app with scripted, real-looking answers (no real player data). CheinHost and previews only.
@MainActor struct L04LiveSampleRoot: View {
    let pageID: String
    let params: [String: String]

    init(pageID: String, params: [String: String]) {
        self.pageID = pageID
        self.params = params
        L04LiveSampleStore.reset()
        if let doc = try? CheinFixtureWorld.document(json: Data(L04LiveSampleData.passportJSON.utf8), role: .member) {
            L04LiveSampleStore.install(L04PassportData.self, L04PassportFixtureData(doc) as L04PassportData)
        }
        L04LiveSampleStore.install(L04RecordData.self, L04RecordLive { id in
            // A walk that is read a moment later, as the server answers.
            try? await Task.sleep(nanoseconds: 400_000_000)
            return .loaded(L04LiveSampleData.record(id: id))
        } as L04RecordData)
    }

    var body: some View {
        L04Host(pageID: pageID, state: "normal", params: pageID == "roam-record" ? ["ts": L04LiveSampleData.recordID] : params)
    }
}

enum L04LiveSampleData {
    static let recordID = "server:70412"

    /// A walk along the Bund and Suzhou Creek: public streets, no player's home or route.
    static func record(id: String) -> L04LiveRecord {
        let track: [RecordSharePoint] = [
            (31.23525, 121.48533), (31.23610, 121.48590), (31.23755, 121.48640), (31.23890, 121.48662),
            (31.24030, 121.48690), (31.24140, 121.48610), (31.24205, 121.48455), (31.24240, 121.48280),
            (31.24260, 121.48105), (31.24225, 121.47950)
        ].map { RecordSharePoint(lat: $0.0, lng: $0.1) }
        return L04LiveRecord(
            id: id, shareRunID: "1797732720000", zone: "外滩源", startedAtMs: 1_797_732_720_000,
            kilometers: 3.2, seconds: 3_120, explorePct: 18, shops: 2, arrived: 4, stamps: 2,
            places: [
                L04LiveRecordPlace(name: "外白渡桥", poiID: "3101"),
                L04LiveRecordPlace(name: "苏州河书店", poiID: "3102"),
                L04LiveRecordPlace(name: "河畔咖啡", poiID: nil)
            ],
            medals: ["初次漫游"],
            track: track
        )
    }

    /// The passport fixture shape (`handoff/fixtures/fixture-passport-1224.json`) with real-looking values.
    static let passportJSON = """
    {
      "signedIn": true,
      "summary": { "trips": 6, "shops": 9, "days": 7, "kilometers": 21.4, "streakDays": 3, "level": 4, "experience": 1280 },
      "activeEvents": { "title": "外滩夜行", "count": 2 },
      "officialRoutes": 6,
      "history": {
        "walkInProgress": false,
        "runs": [
          { "id": "server:70412", "zone": "外滩源", "recordedAtMs": 1797732720000, "kilometers": 3.2, "shops": 2, "duration": "0:52", "seconds": 3120, "medals": ["初次漫游"], "stamps": 2, "syncing": false },
          { "id": "server:70388", "zone": "人民广场", "recordedAtMs": 1797233400000, "kilometers": 4.8, "shops": 3, "duration": "1:15", "seconds": 4500, "medals": [], "stamps": 1, "syncing": false },
          { "id": "server:70301", "zone": "豫园", "recordedAtMs": 1796521500000, "kilometers": 2.1, "shops": 1, "duration": "0:38", "seconds": 2280, "medals": ["夜行者"], "stamps": 3, "syncing": false },
          { "id": "server:70215", "zone": "武康路", "recordedAtMs": 1795845900000, "kilometers": 5.6, "shops": 2, "duration": "1:32", "seconds": 5520, "medals": [], "stamps": 0, "syncing": false },
          { "id": "server:70107", "zone": "徐家汇", "recordedAtMs": 1794725100000, "kilometers": 3.9, "shops": 1, "duration": "1:04", "seconds": 3840, "medals": [], "stamps": 1, "syncing": false },
          { "id": "server:70012", "zone": "新天地", "recordedAtMs": 1793512800000, "kilometers": 1.8, "shops": 0, "duration": "0:29", "seconds": 1740, "medals": [], "stamps": 0, "syncing": false }
        ]
      },
      "recapMonths": [],
      "goals": [],
      "cityStampEnabled": true
    }
    """
}
#endif
