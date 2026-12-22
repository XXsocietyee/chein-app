import SwiftUI
import CheinDesign
import MapKit

/// No author location, coordinate conversion, navigation handoff or persistence of map items.
/// An estimate is requested only for two public landmarks explicitly picked in this view.
@MainActor struct StudioRouteSurveyMap: View {
    let origin: String
    let destination: String
    @Binding var estimate: StudioRouteSurveyRecord.Estimate?
    @Environment(\.scenePhase) private var phase
    @State private var selection: [Int: MKMapItem] = [:]
    @State private var choice: Int?
    @State private var results: [MKMapItem] = []
    @State private var agreed = false
    @State private var search: MKLocalSearch?
    @State private var walk: MKDirections?
    @State private var notice = ""

    private var busy: Bool { search != nil || walk != nil }

    var body: some View {
        DisclosureGroup("可选 · Apple 地图步行估算") {
            if let first = StudioRouteSurveyRecord.publicQuery(origin),
               let second = StudioRouteSurveyRecord.publicQuery(destination) {
                Text(verbatim: first + " → " + second)
                Toggle("确认两处均是公共地标，同意点按后向 Apple 地图发送所选地标查询和两点步行请求。", isOn: $agreed).toggleStyle(.chein)
                    .onChange(of: agreed) { _, value in if !value { reset() } }
                if agreed {
                    ForEach(0..<2, id: \.self) { endpoint in
                        Button(endpoint == 0 ? "搜索起点" : "搜索终点") {
                            lookup(endpoint, query: endpoint == 0 ? first : second)
                        }.disabled(busy)
                        if let item = selection[endpoint] {
                            Text(verbatim: item.placemark.title ?? item.name ?? "")
                        }
                        if choice == endpoint {
                            ForEach(results.indices, id: \.self) { i in
                                let item = results[i]
                                Button {
                                    selection[endpoint] = item
                                    choice = nil
                                    results = []
                                } label: {
                                    Text(verbatim: [item.name, item.placemark.title].compactMap { $0 }.joined(separator: " · "))
                                }
                            }
                        }
                    }
                    Button("按所选两点估算步行") { calculate() }
                        .disabled(busy || selection.count != 2)
                    if busy { Button("取消请求") { reset() } }
                    if !notice.isEmpty { Text(verbatim: notice) }
                }
            } else { Text("仅能查询公共地标简称。请先核对地标文字，或手工登记实测。") }
        }
        .buttonStyle(.borderless)
        .onDisappear { reset() }
        .onChange(of: phase) { _, phase in if phase != .active { reset() } }
    }

    private func reset() {
        agreed = false
        search?.cancel()
        search = nil
        walk?.cancel()
        walk = nil
        results = []
        choice = nil
        selection = [:]
        notice = ""
    }

    private func lookup(_ endpoint: Int, query: String) {
        guard phase == .active, agreed, !busy, let target = StudioSiteLookup(landmark: query, reviewedAddress: nil) else { return }
        notice = ""
        results = []
        selection[endpoint] = nil
        estimate = nil
        choice = endpoint
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = target.query
        request.resultTypes = [.pointOfInterest, .address]
        let current = MKLocalSearch(request: request)
        search = current
        Task { @MainActor in
            defer { if search === current { search = nil } }
            let response = try? await current.start()
            guard phase == .active, agreed, search === current else { return }
            results = Array((response?.mapItems ?? []).filter {
                CLLocationCoordinate2DIsValid($0.placemark.coordinate) &&
                target.accepts(name: $0.name, title: $0.placemark.title, isCurrentLocation: $0.isCurrentLocation)
            }.prefix(5))
            if results.isEmpty { notice = "未找到可确认的公共地点，请核实绑定或手动记录。" }
        }
    }

    private func calculate() {
        guard phase == .active, agreed, !busy, let first = selection[0], let second = selection[1] else { return }
        notice = ""
        estimate = nil
        let request = MKDirections.Request()
        request.transportType = .walking
        request.source = first
        request.destination = second
        let current = MKDirections(request: request)
        walk = current
        Task { @MainActor in
            defer { if walk === current { walk = nil } }
            let response = try? await current.calculate()
            guard phase == .active, agreed, walk === current else { return }
            guard let path = response?.routes.first, path.transportType == .walking, path.polyline.pointCount > 1,
                  let value = StudioRouteSurveyRecord.Estimate(seconds: path.expectedTravelTime, distance: path.distance)
            else { notice = "步行路线未知，请实走核实。"; return }
            estimate = value
            if !path.advisoryNotices.isEmpty { notice = "地图返回路线提醒，请现场核实通行风险。" }
        }
    }
}

extension StudioRouteSurveyRecord {
    /// A catalog address may include street numbers. A free-form draft query must not.
    static func publicLabel(_ text: String, limit: Int) -> Bool {
        guard (1...limit).contains(text.unicodeScalars.count), StudioSitePuzzle.allowsVisit(text),
              text.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else { return false }
        let folded = text.precomposedStringWithCompatibilityMapping.lowercased()
        let compact = folded.filter { $0.isLetter || $0.isNumber }
        return !compact.isEmpty && !["我家", "住宅", "住址", "公寓", "宿舍", "电话", "微信", "答案"]
            .contains(where: compact.contains) &&
            !folded.contains(#/:\/\/|www\.|[<>@]|(?:经度|纬度|经纬度|latitude|longitude|lng|lat|gps)\s*[:=]|\d{1,3}\.\d+\s*[,、\s]\s*-?\d{1,3}\.\d+/#) &&
            !compact.contains(#/1[3-9][0-9]{9}|[0-9]{17}[0-9x]/#)
    }

    static func publicQuery(_ text: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let safe = CharacterSet.letters.union(CharacterSet(charactersIn: " ·-"))
        guard publicLabel(name, limit: 64), name.filter(\.isLetter).count >= 2,
              name.unicodeScalars.allSatisfy({ safe.contains($0) })
        else { return nil }
        return name
    }
}
