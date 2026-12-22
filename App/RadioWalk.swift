import SwiftUI
import CheinDesign
import MapKit

/// Station four. Navigation is optional and has no role in awarding progress.
@MainActor
struct RadioWalk: View {
    let raining: Bool
    let brief: Bool
    var studio = false
    let onChoice: (String) -> Void

    private enum Sound: String, CaseIterable {
        case wind = "风吹树叶", rain = "雨落窗边", traffic = "远处的车"

        var symbol: String {
            switch self {
            case .wind: "leaf"
            case .rain: "cloud.rain"
            case .traffic: "car"
            }
        }

        var identifier: String {
            switch self {
            case .wind: "radio.walk.wind"
            case .rain: "radio.walk.rain"
            case .traffic: "radio.walk.traffic"
            }
        }
    }

    @State private var expanded = false
    @State private var query = ""
    @State private var search: MKLocalSearch?
    @State private var results: [MKMapItem] = []
    @State private var selection: MKMapItem?
    @State private var feedback = ""
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !studio {
                Text("小满说：“最后一句说完，我想留一小段空白。你帮我挑个声音，让人听见这座城还醒着。”")
                    .font(.headline)
            }
            if raining || brief {
                Text(raining ? "留在室内，想象窗外的动静。" : "不用出门。停十秒，听听周围。")
            } else {
                Text("在屋里听一会儿，或走到安全的公共休息点。停稳后，听听最远的声音。")
                DisclosureGroup("可选 · 找个公共休息点", isExpanded: $expanded) {
                    places
                }
                .accessibilityIdentifier("radio.walk.places")
                .onChange(of: expanded) { _, open in if !open { clearSearch() } }
            }
            Text(studio ? "选一种最接近这段场景的声音，不会录音。" : "选一种声音写入片尾，不会录音。").font(.subheadline)
            ForEach(Sound.allCases, id: \.self) { sound in
                Button {
                    clearSearch()
                    onChoice(sound.rawValue)
                } label: {
                    Label(sound.rawValue, systemImage: sound.symbol)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.cheinSecondary)
                .accessibilityIdentifier(sound.identifier)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .onDisappear { clearSearch() }
        .onChange(of: scenePhase) { _, phase in if phase == .background { clearSearch() } }
        .onChange(of: raining || brief) { _, indoor in
            if indoor { expanded = false; clearSearch() }
        }
    }

    private var places: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("搜索时将关键词发给苹果地图。请自行确认开放时间与步行安全。")
                .font(.footnote)
            TextField("城市或街区，公园或图书馆名", text: $query)
                .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                .submitLabel(.search)
                .onSubmit(findPlaces)
                .onChange(of: query) { _, _ in resetResults() }
                .accessibilityIdentifier("radio.walk.query")
            Button("搜索公园和图书馆", action: findPlaces)
                .disabled(search != nil || keyword.isEmpty)
                .accessibilityIdentifier("radio.walk.search")
            if search != nil { ProgressView("正在搜索") }
            ForEach(results.indices, id: \.self) { index in
                let item = results[index]
                Button {
                    selection = item
                    feedback = ""
                } label: {
                    HStack {
                        Image(systemName: selection === item ? "checkmark.circle.fill" : "circle")
                        VStack(alignment: .leading) {
                            Text(verbatim: item.name ?? "")
                            if let address = item.placemark.title {
                                Text(verbatim: address).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .accessibilityIdentifier("radio.walk.place.\(index)")
            }
            if let destination = selection {
                Button("用苹果地图步行导航") {
                    guard scenePhase == .active, !brief, !raining, selection === destination else { return }
                    // Keep the original MapKit destination. Apple Maps chooses the origin.
                    destination.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking], from: nil) { opened in
                        Task { @MainActor in
                            guard !opened, selection === destination else { return }
                            feedback = "暂时打不开苹果地图，可以留在原地选声音。"
                        }
                    }
                }
                .buttonStyle(.cheinPrimary)
                .accessibilityIdentifier("radio.walk.navigate")
            }
            if !feedback.isEmpty { Text(feedback).font(.footnote) }
        }
        .padding(.top, 10)
    }

    private var keyword: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func findPlaces() {
        guard expanded, !brief, !raining, search == nil, !keyword.isEmpty else { return }
        resetResults()
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = keyword
        request.resultTypes = .pointOfInterest
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.park, .library])
        let current = MKLocalSearch(request: request)
        search = current
        Task { @MainActor in
            do {
                let response = try await current.start()
                guard search === current else { return }
                results = Array(response.mapItems.filter { item in
                    guard item.name?.isEmpty == false, CLLocationCoordinate2DIsValid(item.placemark.coordinate) else { return false }
                    return item.pointOfInterestCategory == .park || item.pointOfInterestCategory == .library
                }.prefix(5))
                if results.isEmpty { feedback = "没有匹配的地点，换个名称试试，或直接在室内选声音。" }
            } catch {
                guard search === current else { return }
                feedback = "暂时搜不到地点，可以直接在室内选声音。"
            }
            search = nil
        }
    }

    private func resetResults() {
        search?.cancel()
        search = nil
        results = []
        selection = nil
        feedback = ""
    }

    private func clearSearch() {
        resetResults()
        query = ""
    }
}
