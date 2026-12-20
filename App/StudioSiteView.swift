import MapKit
import SwiftUI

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
                    if StudioSitePuzzle.allowsVisit(puzzle.landmark) {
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
                        .textFieldStyle(.roundedBorder)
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
                    .buttonStyle(.borderedProminent)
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
        .buttonStyle(.bordered)
        .accessibilityAddTraits(route == choice ? .isSelected : [])
        .accessibilityIdentifier(choice == .field ? "studio.site.field" : "studio.site.archive")
    }
}

/// Keep Apple's exact map item for the walking handoff. Only the displayed landmark
/// goes into a user-initiated search. No GPS request and no access to the puzzle key.
@MainActor struct StudioSiteSearch: View {
    let landmark: String
    var reviewedAddress: String? = nil
    var authorize: ((@escaping () -> Void) -> Void)? = nil
    @Environment(\.scenePhase) private var phase
    @State private var search: MKLocalSearch?
    @State private var results: [MKMapItem] = []
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(search == nil ? "用苹果地图搜索此地标" : "正在搜索…", action: find)
                .disabled(search != nil)
                .accessibilityIdentifier("studio.site.search")
            ForEach(results.indices, id: \.self) { index in
                let item = results[index]
                Button {
                    let open = {
                        guard phase == .active, results.contains(where: { $0 === item }) else { return }
                        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking],
                                        from: nil) { opened in
                            Task { @MainActor in
                                guard !opened, results.contains(where: { $0 === item }) else { return }
                                failed = true
                            }
                        }
                    }
                    if let authorize { authorize(open) } else { open() }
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
        .onChange(of: phase) { _, value in if value == .background { reset() } }
    }

    private func find() {
        guard search == nil, phase == .active else { return }
        reset()
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = (reviewedAddress.map { $0 + " " } ?? "") + landmark
        let current = MKLocalSearch(request: request)
        search = current
        Task { @MainActor in
            do {
                let response = try await current.start()
                guard search === current else { return }
                results = Array(response.mapItems.filter {
                    guard let name = $0.name, !name.isEmpty, CLLocationCoordinate2DIsValid($0.placemark.coordinate)
                    else { return false }
                    guard let reviewedAddress else { return true }
                    return name == landmark && $0.placemark.title?.contains(reviewedAddress) == true
                }.prefix(5))
                failed = results.isEmpty
            } catch {
                guard search === current else { return }
                failed = true
            }
            search = nil
        }
    }

    private func reset() {
        search?.cancel()
        search = nil
        results = []
        failed = false
    }
}
