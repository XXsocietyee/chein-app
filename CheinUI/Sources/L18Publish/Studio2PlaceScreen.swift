import CheinDesign
import CheinRoute
import MapKit
import SwiftUI

/// studio2-place · 选地点 (ui2-1222 spec, `#plc` phones 1 and 2; HTML `proto/pages/studio2/zz-studio2-place.js`).
///
/// The map is the page. The pin stays in the centre and the author moves the map under it; the circle is the area the
/// player must walk into. The card names the nearest place, sets the reach (到达范围, 20–200 m) and saves with 放在这里.
/// Search (the system search field) is the equal alternative to dragging, for VoiceOver too.
///
/// Route params: `draftID`, `chapterID`. Only that chapter's place changes.
struct Studio2PlaceScreen: View {
    var state: String
    @StateObject private var model: Studio2PlaceModel
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(state: String, params: [String: String]) {
        self.state = state
        _model = StateObject(wrappedValue: Studio2PlaceModel(draftID: params["draftID"] ?? "", chapterID: params["chapterID"] ?? ""))
    }

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    var body: some View {
        content
            .navigationTitle(t("选地点", "Place"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            #endif
            .task { await model.load(english: en) }
            .l18CloseWhenFirst { leave() }
            // Author look: light map, white card, black primary (AGENT-RULES · Look; Studio2Look). The merchant side
            // also makes the presentation light (status bar, bar buttons, menus, keyboard), same as #670.
            // This struct never reads `palette` itself: the side is set below its own environment.
            .studio2AuthorSide()
            .accessibilityIdentifier("studio2-place")
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .ready:
            Studio2PlaceMapPage(model: model, forced: state, leave: leave)
        case .loading:
            Studio2PlaceLoading()
        case .signedOut:
            unavailable(title: CheinCopy(zh: "请先登录", en: "Sign in first"), symbol: "person.crop.circle", detail: nil,
                        action: CheinCopy(zh: "返回", en: "Back")) { leave() }
        case .missing:
            unavailable(title: CheinCopy(zh: "找不到这一章", en: "Chapter not found"), symbol: "doc.questionmark", detail: nil,
                        action: CheinCopy(zh: "返回", en: "Back")) { leave() }
        case .unreadable:
            unavailable(title: CheinCopy(zh: "加载失败", en: "Couldn't load"), symbol: "exclamationmark.triangle",
                        detail: CheinCopy(zh: "草稿文件还在本机", en: "The draft file is still on this device"),
                        action: CheinCopy(zh: "重试", en: "Try again")) { Task { await model.load(english: en) } }
        }
    }

    /// The one studio2 state view (`L18Cuv`): icon, short title, one line, one action; the ground comes from the root.
    private func unavailable(title: CheinCopy, symbol: String, detail: CheinCopy?, action: CheinCopy, run: @escaping () -> Void) -> some View {
        ScrollView {
            L18Cuv(icon: symbol, title: title, detail: detail, button: action, action: run)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func leave() { l18Leave(popAction, dismiss) }
}

/// The map, the pin, and the card (or the search results while searching).
private struct Studio2PlaceMapPage: View {
    @ObservedObject var model: Studio2PlaceModel
    var forced: String
    var leave: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @State private var position: MapCameraPosition
    @State private var cameraDistance: CLLocationDistance = 900
    @State private var searching = false
    @State private var moving = false
    @State private var pinGround: CGPoint?
    @State private var circleCentre: CLLocationCoordinate2D?
    @State private var saveTick = 0
    @State private var failTick = 0
    @State private var picking = false
    @FocusState private var nameFocused: Bool

    private static let space = "studio2-place.map"

    /// Built only once the chapter is loaded, so the map opens on the saved point and no first camera event can
    /// replace it (see `Studio2PlaceLanding`).
    init(model: Studio2PlaceModel, forced: String, leave: @escaping () -> Void) {
        _model = ObservedObject(wrappedValue: model)
        self.forced = forced
        self.leave = leave
        if let c = model.initialCamera {
            _position = State(initialValue: .camera(MapCamera(centerCoordinate: c, distance: 900)))
        } else {
            _position = State(initialValue: .automatic)
        }
    }
    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    var body: some View {
        MapReader { proxy in
            Map(position: $position, interactionModes: [.pan, .zoom]) {
                if let c = moving ? (circleCentre ?? model.centre) : model.centre {
                    MapCircle(center: c, radius: CLLocationDistance(model.radius))
                        .foregroundStyle(palette.textPrimary.opacity(moving ? 0.03 : 0.09))
                        .stroke(palette.textPrimary.opacity(moving ? 0.25 : 0.6), lineWidth: 1.5)
                }
                ForEach(model.others) { other in
                    Annotation("", coordinate: other.coordinate, anchor: .center) {
                        Studio2PlaceOtherMark(number: other.number)
                            .accessibilityLabel(t("第 \(other.number) 章 · \(other.name)", "Chapter \(other.number) · \(other.name)"))
                    }
                }
            }
            .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
            .saturation(0) // grey map: the author look is black, white and grey only
            .mapControls { MapCompass() }
            .onMapCameraChange(frequency: .continuous) { context in
                if !moving { moving = true }
                let pin = under(proxy)
                model.cameraMoving(cameraCentre: context.camera.centerCoordinate, underPin: pin)
                circleCentre = pin ?? context.camera.centerCoordinate
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                moving = false
                cameraDistance = context.camera.distance
                model.cameraSettled(cameraCentre: context.camera.centerCoordinate, underPin: under(proxy))
            }
            .overlay {
                Studio2PlacePin(number: model.chapterNumber, lifted: moving && !reduceMotion)
                    .onGeometryChange(for: CGPoint.self) { geo in
                        let f = geo.frame(in: .named(Self.space))
                        return CGPoint(x: f.midX, y: f.maxY)
                    } action: { pinGround = $0 }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // Named after the overlay so the map and the pin share one space for `MapProxy.convert`.
            .coordinateSpace(.named(Self.space))
            // VoiceOver: the map is one element whose actions are the same as the buttons (search, back to the place).
            .accessibilityElement(children: .contain)
            .accessibilityLabel(t("地图", "Map"))
            .accessibilityValue(model.name.isEmpty ? t("未命名地点", "Unnamed place") : model.name)
            .accessibilityAction(named: Text(t("搜索地点", "Search places"))) { searching = true }
            .accessibilityAction(named: Text(t("回到这一章的地点", "Back to this chapter's place"))) { model.returnToSaved() }
        }
        .ignoresSafeArea(.container, edges: .top)
        // The keyboard must not move the map (it would change the point under the pin); the card still rises.
        .ignoresSafeArea(.keyboard)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottom }
        #if os(iOS)
        .searchable(text: $model.query, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text(t("搜索地点或地址", "Search places or addresses")))
        #else
        .searchable(text: $model.query, isPresented: $searching, prompt: Text(t("搜索地点或地址", "Search places or addresses")))
        #endif
        .onChange(of: model.fly) { _, target in
            guard let target else { return }
            let camera = MapCameraPosition.camera(MapCamera(centerCoordinate: target.coordinate, distance: cameraDistance))
            if reduceMotion || !target.animated { position = camera } else { withAnimation(.smooth(duration: 0.6)) { position = camera } }
        }
        .onAppear { applyForcedState() }
        // Only the author's own landings, not the page opening or a fly.
        .cheinHaptic(.light, trigger: model.landings)
        .cheinHaptic(.success, trigger: saveTick)
        .cheinHaptic(.error, trigger: failTick)
    }

    /// The point under the pin's ground dot, in the map's own system (GCJ-02 in mainland China, see `Studio2PlaceGeo`).
    private func under(_ proxy: MapProxy) -> CLLocationCoordinate2D? {
        guard let pinGround else { return nil }
        return proxy.convert(pinGround, from: .named(Self.space))
    }

    // MARK: bottom: locate button + card, or search results

    @ViewBuilder
    private var bottom: some View {
        VStack(alignment: .trailing, spacing: CheinFormMetrics.fieldGap) {
            if searching {
                if model.searchStatus != .idle { results }
            } else {
                Studio2PlaceRoundButton(symbol: "location", label: t("定位到我", "Show my location")) { Task { await model.locate() } }
                card
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs)
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: searching)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(t("第 \(model.chapterNumber) 章 · \(model.chapterTitle)", "Chapter \(model.chapterNumber) · \(model.chapterTitle)"))
                .font(.chein(.caption))
                .foregroundStyle(palette.textSecondary)
            TextField(t("地点名称", "Place name"), text: Binding(get: { model.name }, set: { model.typeName($0) }), prompt: Text(t("未命名地点", "Unnamed place")).foregroundStyle(palette.textPrimary))
                .font(.chein(.title2, weight: .heavy))
                .foregroundStyle(palette.textPrimary)
                .focused($nameFocused)
                .submitLabel(.done)
                .opacity(model.lookup == .moving || model.lookup == .looking ? 0.35 : 1)
            addressLine
            Studio2PlaceSlider(value: $model.radius, label: t("到达范围", "Reach"), unit: t("米", "m"))
                .padding(.top, CheinFormMetrics.fieldGap)
                .padding(.bottom, CheinFormMetrics.buttonGap)
            if model.locationDenied {
                Label(t("定位未开启", "Location off"), systemImage: "location.slash")
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.bottom, CheinRadius.xs)
            }
            if model.saveFailed {
                Label(t("未成功，请重试", "Didn't go through. Try again."), systemImage: "exclamationmark.triangle")
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.bottom, CheinRadius.xs)
            }
            Button { Task { await save() } } label: {
                HStack(spacing: CheinRadius.xs) {
                    if model.saving { ProgressView() }
                    Text(model.saving ? t("保存中…", "Saving…") : t("放在这里", "Place it here"))
                        .fontWeight(.semibold)
                }
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(!Studio2PlaceSaveGate.canSave(ready: model.phase == .ready, hasCentre: model.centre != nil,
                                                    mapMoving: moving || model.lookup == .moving, saving: model.saving))
        }
        .padding(CheinSpace.side)
        .modifier(Studio2PlaceFloatingCard())
    }

    @ViewBuilder
    private var addressLine: some View {
        Group {
            switch model.lookup {
            case .moving, .looking:
                Text(model.address.isEmpty ? t("中山东一路 33 号", "33 Zhongshan East 1st Rd") : model.address)
                    .redacted(reason: .placeholder)
            case .offline:
                Label(t("离线 · 坐标已记下", "Offline · location kept"), systemImage: "wifi.slash")
            case .unnamed:
                Text(t("拖到建筑入口，或自己取个名字", "Drag to the entrance, or name it"))
            case .known:
                Text(model.address)
            }
        }
        .font(.chein(.footnote))
        .foregroundStyle(palette.textSecondary)
        .padding(.top, 1)
    }

    private var results: some View {
        Group {
            switch model.searchStatus {
            case .results:
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.rows.enumerated()), id: \.element.id) { index, row in
                            Studio2PlaceResultRow(row: row, first: index == 0) { choose(row) }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 320)
            case .noResults:
                L18Cuv(icon: "magnifyingglass", title: CheinCopy(zh: "未找到「\(model.query)」", en: "No results for \"\(model.query)\""),
                       insets: Self.stateInsets)
            case .offline:
                L18Cuv(icon: "wifi.slash", title: CheinCopy(zh: "网络未连接", en: "No connection"),
                       detail: CheinCopy(zh: "可拖动地图选点", en: "Drag the map to choose"), insets: Self.stateInsets)
            case .failed:
                L18Cuv(icon: "exclamationmark.triangle", title: CheinCopy(zh: "无法搜索", en: "Unable to search"),
                       detail: CheinCopy(zh: "可拖动地图选点", en: "Drag the map to choose"), insets: Self.stateInsets)
            case .idle:
                EmptyView()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .modifier(Studio2PlaceFloatingCard())
        .disabled(picking)
    }

    /// `.none` inside the results card (18 / 4 / 14): the card already draws the side margin.
    private static let stateInsets = EdgeInsets(top: CheinSpace.side, leading: 0, bottom: CheinRadius.s, trailing: 0)

    private func choose(_ row: Studio2PlaceModel.Row) {
        picking = true
        Task {
            let ok = await model.pick(row)
            picking = false
            if ok { searching = false } else { failTick += 1 }
        }
    }

    private func save() async {
        nameFocused = false
        if await model.save() {
            saveTick += 1
            leave()
        } else {
            failTick += 1
        }
    }

    /// CheinHost / previews open a state from the catalogue. Live pages take their state from the data.
    private func applyForcedState() {
        #if DEBUG
        guard model.isSample || !CheinData.isLive else { return }
        switch forced {
        case "searching": searching = true; model.query = "和平"
        case "empty": searching = true; model.query = "和平码头xyz"
        default: break
        }
        #endif
    }
}

// MARK: parts

/// `.shc`: the floating white card over the map (8 pt from the edges), with its upward shadow.
private struct Studio2PlaceFloatingCard: ViewModifier {
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        content
            .background(palette.surface, in: CheinRadius.continuous(CheinRadius.l))
            .shadow(color: palette.textPrimary.opacity(0.14), radius: 22, y: -6)
    }
}

/// The centre pin: a round black head with the chapter number on a short stem, and a small ground dot on the point.
/// While the map moves the head lifts; on release it lands.
private struct Studio2PlacePin: View {
    static let dotRadius: CGFloat = 4.5
    var number: Int
    var lifted: Bool
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        VStack(spacing: 3) {
            Circle()
                .fill(palette.primaryFill)
                .frame(width: 46, height: 46)
                .overlay {
                    Text(verbatim: "\(number)")
                        .font(.chein(.title3, weight: .bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(palette.primaryText)
                }
                .overlay(Circle().strokeBorder(palette.surface, lineWidth: 3).padding(-3))
                .shadow(color: palette.textPrimary.opacity(0.3), radius: 11, y: 10)
            Capsule()
                .fill(palette.primaryFill)
                .frame(width: 3, height: 13)
        }
        .offset(y: lifted ? -18 : 0)
        .animation(.spring(response: 0.34, dampingFraction: 0.6), value: lifted)
        .padding(.bottom, 3)
        .overlay(alignment: .bottom) {
            Circle()
                .fill(palette.primaryFill)
                .frame(width: Self.dotRadius * 2, height: Self.dotRadius * 2)
                .overlay(Circle().strokeBorder(palette.surface, lineWidth: 2.5).padding(-2.5))
                .offset(y: Self.dotRadius)
        }
        // The ground dot sits on the view's centre line: push the head up by its own height.
        .alignmentGuide(VerticalAlignment.center) { d in d[.bottom] }
    }
}

/// Another chapter's place: a white disc with its number.
private struct Studio2PlaceOtherMark: View {
    var number: Int
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Circle()
            .fill(palette.surface)
            .frame(width: 28, height: 28)
            .overlay {
                Text(verbatim: "\(number)")
                    .font(.chein(.footnote, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
            }
            .overlay(Circle().strokeBorder(palette.textPrimary, lineWidth: 1.5))
            .shadow(color: palette.textPrimary.opacity(0.18), radius: 6, y: 4)
    }
}

/// A round floating map control (glass on iOS 26).
private struct Studio2PlaceRoundButton: View {
    var symbol: String
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .modifier(Studio2PlaceGlassCircle())
        .accessibilityLabel(label)
    }
}

private struct Studio2PlaceGlassCircle: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cheinPalette) private var palette

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *), !reduceTransparency {
            content.buttonStyle(.glass).buttonBorderShape(.circle)
        } else {
            content
                .buttonStyle(.plain)
                .foregroundStyle(palette.textPrimary)
                .background(palette.surface, in: Circle())
                .shadow(color: palette.textPrimary.opacity(0.08), radius: 9, y: 6)
        }
    }
}

/// One search result: the name with the matched characters white on black, the address, and the distance.
/// Rows after the first draw the hairline from the text column (`.r+.r:before`, left 54).
private struct Studio2PlaceResultRow: View {
    var row: Studio2PlaceModel.Row
    var first: Bool
    var action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    /// `.q`: the 38 pt round mark.
    @ScaledMetric(relativeTo: .body) private var markSide: CGFloat = 38

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinFormMetrics.fieldGap) {
                Image(systemName: "mappin")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(first ? palette.primaryText : palette.textPrimary)
                    .frame(width: markSide, height: markSide)
                    .background(first ? palette.primaryFill : palette.secondaryButton, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    if !row.subtitle.isEmpty {
                        Text(row.subtitle)
                            .font(.chein(.caption))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let d = row.distance {
                    Text(Studio2PlaceGeo.distanceText(d, english: lang == .en))
                        .font(.chein(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) {
            if !first { Studio2Hairline(inset: markSide + CheinFormMetrics.fieldGap) }
        }
        .accessibilityElement(children: .combine)
    }

    private var title: AttributedString {
        var out = AttributedString()
        for run in Studio2PlaceHighlight.runs(row.title, ranges: row.ranges) {
            var part = AttributedString(run.text)
            if run.matched {
                // Matched characters are white on black (spec): the primary ink pair of the light author side.
                part.foregroundColor = palette.primaryText
                part.backgroundColor = palette.primaryFill
            }
            out.append(part)
        }
        return out
    }
}

/// Loading: the card's shape on the author ground, before the map opens on the chapter's place.
private struct Studio2PlaceLoading: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(verbatim: "第 1 章 · 外滩源").font(.chein(.caption))
            Text(verbatim: "外滩源 33 号").font(.chein(.title2, weight: .heavy))
            Text(verbatim: "中山东一路 33 号").font(.chein(.footnote))
            Capsule().fill(palette.secondaryButton).frame(height: CheinHit.minimum).padding(.vertical, CheinFormMetrics.buttonGap)
            Capsule().fill(palette.disabledFill).frame(height: CheinHit.minimum)
        }
        .foregroundStyle(palette.textPrimary)
        .redacted(reason: .placeholder)
        .padding(CheinSpace.side)
        .modifier(Studio2PlaceFloatingCard())
        .padding(CheinRadius.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang == .en ? "Loading place" : "正在载入地点")
    }
}
