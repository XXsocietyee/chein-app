import MapKit
import SwiftUI
import CheinDesign

/// Story, prompt, hint and success text are owned by the Studio scene runner.
@MainActor struct StudioSiteView: View {
    let scene: StudioStory.Scene
    let done: () -> Void
    @State private var route: StudioSitePuzzle.Route?
    @State private var answer = ""
    @State private var mismatch = false
    @FocusState private var editing: Bool

    var body: some View {
        if let puzzle = StudioSitePuzzle(scene: scene) {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: puzzle.landmark).font(.headline)
                HStack {
                    if StudioRouteSurveyRecord.publicQuery(puzzle.landmark) != nil {
                        routeButton(.field, title: "现场观察")
                    }
                    routeButton(.archive, title: "闭场或室内查档")
                }
                if let route {
                    switch route {
                    case .field:
                        Text("请先确认开放情况，在安全的公共区域停稳后观察。看不清或现场有变化，可切换查档。")
                            .font(.callout)
                        StudioSiteSearch(landmark: puzzle.landmark)
                        #if DEBUG
                        StudioDirectorObservation(landmark: puzzle.landmark)
                        #endif
                    case .archive:
                        Text(verbatim: puzzle.evidence)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("studio.site.evidence")
                    }
                    TextField(route == .field ? "你的观察结果" : "根据档案填写推断", text: $answer)
                        .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                        .focused($editing)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: answer) { _, _ in mismatch = false }
                        .accessibilityIdentifier("studio.site.answer")
                    Button("核对线索") {
                        editing = false
                        if puzzle.accepts(answer, via: route) { done() }
                        else { mismatch = true }
                    }
                    .buttonStyle(.cheinPrimary)
                    .disabled(answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("studio.site.submit")
                    if mismatch {
                        Text(route == .field ? "和记录不符。再检查观察位置，或对照档案。" : "和记录不符。再对照问题与档案里的细节。")
                            .font(.callout)
                            .accessibilityIdentifier("studio.site.mismatch")
                    }
                }
            }
        } else {
            Text("请在场景编辑中补齐地标、档案与答案。")
        }
    }

    private func routeButton(_ choice: StudioSitePuzzle.Route, title: String) -> some View {
        Button(title) {
            guard route != choice else { return }
            editing = false
            route = choice
            answer = ""
            mismatch = false
        }
        .buttonStyle(.cheinSecondary)
        .accessibilityAddTraits(route == choice ? .isSelected : [])
        .accessibilityIdentifier(choice == .field ? "studio.site.field" : "studio.site.archive")
    }
}

/// MapKit can classify public landmarks as POIs or named addresses.
/// Only a reviewed catalog entry may include its address in the query.
struct StudioSiteLookup {
    let id = UUID()
    let landmark: String
    let address: String?

    init?(landmark: String, reviewedAddress: String?) {
        if let reviewedAddress {
            guard StudioRouteSurveyRecord.publicLabel(landmark, limit: 128),
                  StudioRouteSurveyRecord.publicLabel(reviewedAddress, limit: 256) else { return nil }
            self.landmark = landmark
        } else {
            guard let name = StudioRouteSurveyRecord.publicQuery(landmark) else { return nil }
            self.landmark = name
        }
        address = reviewedAddress
    }

    var query: String { (address.map { $0 + " " } ?? "") + landmark }

    func accepts(name: String?, title: String?, isCurrentLocation: Bool) -> Bool {
        guard !isCurrentLocation, let name, StudioRouteSurveyRecord.publicLabel(name, limit: 128) else { return false }
        if let address { return name == landmark && title?.contains(address) == true }
        func compact(_ text: String) -> String {
            text.precomposedStringWithCompatibilityMapping.lowercased().filter { $0.isLetter || $0.isNumber }
        }
        let source = compact(landmark), label = compact(name)
        return label.count >= 2 && (source.hasSuffix(label) || label.hasSuffix(source))
    }

    func isCurrent(_ current: Self?, active: Bool) -> Bool { active && current?.id == id }
}

/// Keep Apple's exact map item for the walking handoff. Only the displayed public label
/// goes into a user-initiated search. No GPS request and no access to the puzzle key.
@MainActor struct StudioSiteSearch: View {
    let landmark: String
    var reviewedAddress: String? = nil
    var authorize: ((@escaping () -> Void) -> Void)? = nil
    @Environment(\.scenePhase) private var phase
    @State private var lookup: StudioSiteLookup?
    @State private var search: MKLocalSearch?
    @State private var results: [MKMapItem] = []
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(search == nil ? "用苹果地图搜索此地标" : "正在搜索…", action: find)
                .disabled(search != nil || phase != .active)
                .accessibilityIdentifier("studio.site.search")
            ForEach(results.indices, id: \.self) { index in
                let item = results[index]
                Button {
                    guard let target = lookup else { return }
                    let open = {
                        guard target.isCurrent(lookup, active: phase == .active),
                              results.contains(where: { $0 === item }) else { return }
                        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking],
                                        from: nil) { opened in
                            Task { @MainActor in
                                guard !opened, target.isCurrent(lookup, active: phase == .active) else { return }
                                failed = true
                            }
                        }
                    }
                    if let authorize { authorize(open) } else if target.address == nil { open() }
                } label: {
                    VStack(alignment: .leading) {
                        Label("步行前往\(item.name ?? "")", systemImage: "figure.walk")
                        if let address = item.placemark.title { Text(verbatim: address).font(.caption) }
                    }
                }
                .accessibilityIdentifier("studio.site.walk.\(index)")
            }
            if failed {
                Text("地图暂不可用或没有匹配地点。可直接观察，或切换查档。").font(.footnote)
            }
        }
        .onDisappear { reset() }
        .onChange(of: phase) { _, value in if value != .active { reset() } }
        .onChange(of: landmark) { _, _ in reset() }
        .onChange(of: reviewedAddress) { _, _ in reset() }
    }

    private func find() {
        guard search == nil, phase == .active else { return }
        reset()
        guard let target = StudioSiteLookup(landmark: landmark, reviewedAddress: reviewedAddress),
              reviewedAddress == nil || authorize != nil else { failed = true; return }
        lookup = target
        if let authorize { authorize { begin(target) } } else { begin(target) }
    }

    private func begin(_ target: StudioSiteLookup) {
        guard target.isCurrent(lookup, active: phase == .active), search == nil else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = target.query
        request.resultTypes = [.pointOfInterest, .address]
        let current = MKLocalSearch(request: request)
        search = current
        Task { @MainActor in
            do {
                let response = try await current.start()
                guard target.isCurrent(lookup, active: phase == .active), search === current else { return }
                results = Array(response.mapItems.filter {
                    CLLocationCoordinate2DIsValid($0.placemark.coordinate) &&
                    target.accepts(name: $0.name, title: $0.placemark.title, isCurrentLocation: $0.isCurrentLocation)
                }.prefix(5))
                failed = results.isEmpty
            } catch {
                guard target.isCurrent(lookup, active: phase == .active), search === current else { return }
                failed = true
            }
            search = nil
        }
    }

    private func reset() {
        lookup = nil
        search?.cancel()
        search = nil
        results = []
        failed = false
    }
}
