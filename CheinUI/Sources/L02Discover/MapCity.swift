import SwiftUI
import CheinRoute
import CheinDesign
#if canImport(UIKit)
import UIKit
#endif

// search-map (proto home-search/search.js + zz-discover.js "搜索这片区域" / 图层) and
// city-picker (search.js + zz-fix.js A–Z scrub). Shared pieces live in L02MCKit.swift.

private struct L02MCAddress: Equatable {
    let name: String
    let address: String
}

struct L02SearchMap: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode = ""
    @State private var query = ""
    @State private var layer = 0
    @State private var pinned: String?
    @State private var selectedID: String?
    @State private var showList = false
    @State private var showFilter = false
    @State private var address: L02MCAddress?
    @State private var askLocation = false
    @State private var pan: CGSize = .zero
    @State private var panStart: CGSize?
    @State private var showArea = false
    @State private var searchingArea = false
    @State private var retrying = false
    @State private var dropToken = 0
    @State private var dropStagger: UInt64 = L02MCTiming.drop
    @State private var listID: String?
    @State private var layerTaps = 0
    @State private var areaTaps = 0
    @State private var areaDone = 0
    @State private var captionTaps = 0
    @State private var retryDone = 0
    @Namespace private var layerLens

    private var live: String { mode.isEmpty ? state : mode }

    /// Pins on the map: none while loading / empty / error (search.js render).
    private var points: [L02MapPoint] {
        guard live != "empty", live != "error", live != "loading" else { return [] }
        return mapPoints
    }

    private var mapPoints: [L02MapPoint] { L02Map.points }
    /// Live data registered: the real map (`L02SearchMapLive`); this drawn page is the sample only.
    private var isLive: Bool { L02Live.data != nil }

    /// `search-map@live` / `@live-empty` (CheinHost pictures): the live page with scripted places; never in Release.
    private static func script(_ state: String) -> L02SMScript? {
        #if DEBUG
        guard CheinData.samplesAllowed else { return nil }
        return L02SMScript.state(state)
        #else
        return nil
        #endif
    }

    private func visible(_ point: L02MapPoint) -> Bool {
        if layer == 1, point.merchant { return false }
        if layer == 2, !point.merchant { return false }
        return true
    }

    var body: some View {
        if isLive {
            L02SearchMapLive(script: nil)
        } else if let script = Self.script(state) {
            L02SearchMapLive(script: script)
        } else {
            samplePage
        }
    }

    private var samplePage: some View {
        ZStack {
            mapLayer
            chrome
            sheets
        }
        .animation(CheinMotion.pop, value: showArea)
        .animation(CheinMotion.glass, value: live)
        .animation(CheinMotion.pop, value: askLocation)
        .l02Screen()
        .cheinHaptic(.selection, trigger: layerTaps)
        .onAppear {
            if mode.isEmpty { mode = state }
            listID = mapPoints.first?.id
        }
        .onChange(of: state) { mode = state }
        .onChange(of: mode) { rerender() }
    }

    /// A state change re-renders the prototype page: the map recentres, markers drop in again,
    /// the layer switch returns to 全部 and 搜索这片区域 hides.
    private func rerender() {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            pan = .zero
            layer = 0
            pinned = nil
            showArea = false
            searchingArea = false
        }
        dropStagger = L02MCTiming.drop
        dropToken += 1
    }

    // MARK: map

    private var mapLayer: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                CheinColor.ground
                G1DBaseMap(lang: lang)
                    .frame(width: size.width * 1.4, height: size.height * 1.2)
                    .position(x: size.width / 2 + pan.width, y: size.height / 2 + pan.height)
                if live != "no-permission" {
                    G1DMeDot()
                        .position(x: size.width / 2, y: size.height / 2)
                        .accessibilityElement()
                        .accessibilityLabel(Text(L02MCCopy.me.l02(lang)))
                }
                ForEach(Array(points.enumerated()), id: \.element.id) { index, point in
                    pin(point, index: index)
                        .position(x: size.width * point.x, y: size.height * point.y - L02MCMetric.pin / 2)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .contentShape(Rectangle())
            .gesture(panGesture)
        }
        .ignoresSafeArea()
    }

    private func pin(_ point: L02MapPoint, index: Int) -> some View {
        let shown = visible(point)
        return G1DMapPin(
            merchant: point.merchant,
            selected: pinned == point.id,
            index: index,
            stagger: dropStagger,
            token: dropToken,
            label: "\(point.label.l02(lang))：\(point.name.l02(lang))"
        ) {
            pinned = point.id
            selectedID = point.id
        }
        .opacity(shown ? 1 : 0)
        .scaleEffect(shown ? 1 : 0.4, anchor: .bottom)
        .allowsHitTesting(shown)
        .accessibilityHidden(!shown)
        .animation(CheinMotion.pop, value: layer)
    }

    private var panGesture: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs)
            .onChanged { value in
                let start = panStart ?? pan
                if panStart == nil { panStart = pan }
                let limit = L02MCMetric.panLimit
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    pan = CGSize(
                        width: min(limit, max(-limit, start.width + value.translation.width)),
                        height: min(limit, max(-limit, start.height + value.translation.height))
                    )
                }
            }
            .onEnded { value in
                panStart = nil
                let moved = hypot(value.translation.width, value.translation.height)
                if moved > L02MCMetric.areaDrag, !showArea {
                    showArea = true
                }
            }
    }

    // MARK: chrome

    private var chrome: some View {
        VStack(spacing: CheinRadius.s) {
            topBar
            if live == "offline" {
                offlineBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if showArea {
                areaButton
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            Spacer(minLength: 0)
            bottomControls
        }
        .overlay(alignment: .topTrailing) {
            layers
                .padding(.trailing, CheinRadius.s)
                .padding(.top, CheinHit.minimum + CheinSpace.fieldHeight + (live == "offline" ? CheinSpace.rowHeight + CheinRadius.s : 0))
        }
    }

    private var topBar: some View {
        HStack(spacing: CheinRadius.xs) {
            L02Back { session.pop() }
                .background(.ultraThinMaterial, in: Circle())
                .accessibilityLabel(Text(L02Copy.back.l02(lang)))
            HStack(spacing: CheinRadius.xs - 2) {
                Image(systemName: "magnifyingglass")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityHidden(true)
                TextField(
                    "",
                    text: $query,
                    prompt: Text(L02MCCopy.mapSearch.l02(lang)).foregroundStyle(CheinColor.textSecondary)
                )
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .tint(CheinColor.accent)
                    .submitLabel(.search)
                    .onSubmit(runSearch)
                    .accessibilityLabel(Text(L02MCCopy.mapSearchLabel.l02(lang)))
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + 2)
            // zzz-a1-1219f.js `.mtop .searchf{background:rgba(118,104,88,.32)}` over the blur.
            .background(CheinPaper.searchFillDeep, in: Capsule())
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(CheinColor.separator, lineWidth: 0.5))
            L02IconButton(system: "line.3.horizontal.decrease", label: L02MCCopy.filterMap, haptic: .light) {
                showFilter = true
            }
            .background(.ultraThinMaterial, in: Circle())
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs - 2)
    }

    /// `P.ui.offline()` — the red `.banner.err` (12 pt radius, 14 × 12 pt, 13 pt text) with 重试连接 at its end.
    private var offlineBanner: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead))
                .accessibilityHidden(true)
            Text(L02Copy.offline.l02(lang))
                .font(.chein(.footnote))
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            L02MCBusyPill(title: L02MCCopy.retryConn.l02(lang), small: true) {
                mode = "normal"
            }
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.leading, CheinRadius.s + 2)
        .padding(.trailing, CheinRadius.xs / 2)
        .padding(.vertical, CheinRadius.xs / 2)
        .frame(minHeight: CheinSpace.rowHeight)
        .background {
            ZStack {
                CheinRadius.continuous(CheinRadius.s).fill(.ultraThinMaterial)
                CheinRadius.continuous(CheinRadius.s).fill(CheinColor.destructive.opacity(0.14))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }

    private var areaButton: some View {
        Button(action: searchArea) {
            HStack(spacing: CheinRadius.xs - 2) {
                if searchingArea {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(CheinColor.primaryText)
                } else {
                    Image(systemName: "magnifyingglass")
                        .accessibilityHidden(true)
                }
                Text((searchingArea ? L02MCCopy.searching : L02MCCopy.searchArea).l02(lang))
                    .lineLimit(1)
            }
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.primaryText)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.sectionTop + CheinRadius.xs - 2)
            .background(CheinColor.primaryFill, in: Capsule())
            .shadow(color: CheinColor.ground.opacity(0.35), radius: CheinRadius.s, y: CheinRadius.xs - 2)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(.medium, trigger: areaTaps)
        .cheinHaptic(.success, trigger: areaDone)
    }

    private var layers: some View {
        let titles = [L02Copy.all, L02Copy.events, L02Copy.shops]
        return VStack(spacing: 2) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                Button {
                    guard layer != index else { return }
                    layerTaps += 1
                    withAnimation(CheinMotion.pop) { layer = index }
                } label: {
                    Text(title.l02(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(layer == index ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .lineLimit(1)
                        .padding(.horizontal, CheinRadius.s - 2)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum - CheinRadius.xs)
                        .background {
                            if layer == index {
                                CheinRadius.continuous(CheinRadius.s)
                                    .fill(CheinColor.secondaryFill)
                                    .matchedGeometryEffect(id: "lens", in: layerLens)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle(scale: 0.94))
                .accessibilityAddTraits(layer == index ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(3)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L02MCCopy.layers.l02(lang)))
    }

    private var bottomControls: some View {
        VStack(spacing: CheinRadius.s) {
            if live == "no-permission" {
                permissionCard
            } else {
                HStack {
                    Spacer(minLength: 0)
                    locateButton
                }
            }
            caption
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    private var locateButton: some View {
        L02IconButton(system: "location", label: L02MCCopy.locate, haptic: .light) {
            withAnimation(CheinMotion.sheet) { pan = .zero }
            session.say(L02MCCopy.located, lang)
        }
        .frame(width: CheinSpace.cta - 4, height: CheinSpace.cta - 4)
        .background(.ultraThinMaterial, in: Circle())
    }

    private var permissionCard: some View {
        HStack(spacing: CheinRadius.s - 2) {
            CheinPin(style: .body)
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Text(L02MCCopy.permOff.l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            L02MCSmallPill(title: L02Copy.settings.l02(lang), primary: true) { askLocation = true }
                .accessibilityLabel(Text(L02MCCopy.permAccess.l02(lang)))
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .l02Rise()
    }

    private var caption: some View {
        Button(action: captionTap) {
            HStack(spacing: CheinRadius.xs) {
                captionContent
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(live == "error" && !retrying ? CheinColor.destructive : CheinColor.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, CheinSpace.side + 4)
            .frame(minHeight: CheinSpace.cta - 4)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(CheinColor.textTertiary, lineWidth: 0.5))
            .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(.light, trigger: captionTaps)
        .cheinHaptic(.success, trigger: retryDone)
        .accessibilityLabel(Text(L02MCCopy.openList.l02(lang)))
        .accessibilityValue(Text(captionValue))
    }

    @ViewBuilder
    private var captionContent: some View {
        if retrying {
            ProgressView().controlSize(.small).tint(CheinColor.textPrimary)
            Text(L02MCCopy.retrying.l02(lang))
        } else {
            switch live {
            case "loading":
                ProgressView().controlSize(.small).tint(CheinColor.textPrimary)
                Text(L02MCCopy.nearby.l02(lang))
            case "error":
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.chein(.footnote))
                    .accessibilityHidden(true)
                Text(L02MCCopy.loadFailTap.l02(lang))
            case "empty":
                Text(L02MCCopy.emptyArea.l02(lang))
            default:
                Text(allResults)
                    + Text(" · " + L02MCCopy.listOnly.l02(lang))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
    }

    private var allResults: String {
        let count = mapPoints.count
        return CheinCopy(zh: "查看全部 \(count) 个结果", en: "View all \(count) results").l02(lang)
    }

    private var captionValue: String {
        if retrying { return L02MCCopy.retrying.l02(lang) }
        switch live {
        case "loading": return L02MCCopy.nearby.l02(lang)
        case "error": return L02MCCopy.loadFailTap.l02(lang)
        case "empty": return L02MCCopy.emptyArea.l02(lang)
        default: return allResults + " · " + L02MCCopy.listOnly.l02(lang)
        }
    }

    // MARK: sheets

    /// Each layer presents the next one from inside itself, so a sheet opened over another stacks natively.
    @ViewBuilder
    private var sheets: some View {
        if showList {
            L02MCSheet(title: listTitle, detent: .full, onClose: { showList = false }) {
                listBody.overlay { pinLayer }
            }
        } else {
            pinLayer
        }
    }

    @ViewBuilder
    private var pinLayer: some View {
        if let id = selectedID, let point = mapPoints.first(where: { $0.id == id }) {
            L02MCSheet(title: point.name.l02(lang), detent: .medium, onClose: { selectedID = nil }) {
                selectedBody(point).overlay { filterLayer }
            }
            .id(id)
        } else {
            filterLayer
        }
    }

    @ViewBuilder
    private var filterLayer: some View {
        if showFilter {
            L02FilterSheet(map: true, onClose: { showFilter = false }) {
                showFilter = false
                reloadAfterFilter()
            }
        }
        addressLayer
    }

    @ViewBuilder
    private var addressLayer: some View {
        if let address {
            L02MCAddressSheet(name: address.name, address: address.address, onClose: { self.address = nil }) { outcome in
                session.say(outcome, lang)
            }
        }
        if askLocation {
            L02ConfirmCard(
                title: L02MCCopy.askTitle.l02(lang),
                message: L02MCCopy.askMsg.l02(lang),
                confirm: L02Copy.settings.l02(lang),
                cancel: L02Copy.cancel.l02(lang),
                onConfirm: {
                    askLocation = false
                    mode = "normal"
                },
                onCancel: { askLocation = false }
            )
        }
    }

    private var listTitle: String {
        if live == "normal" || live == "no-permission" || live == "offline" {
            let count = mapPoints.count
            return CheinCopy(zh: "全部 \(count) 个结果", en: "All \(count) results").l02(lang)
        }
        return L02MCCopy.results.l02(lang)
    }

    @ViewBuilder
    private var listBody: some View {
        switch live {
        case "error":
            errorBox
        case "empty":
            L02StateBox(title: L02MCCopy.emptyArea.l02(lang), detail: L02MCCopy.emptyHint.l02(lang), symbol: "mappin")
        case "loading":
            CheinRadius.continuous(CheinRadius.m)
                .fill(CheinColor.surface)
                .frame(maxWidth: .infinity)
                .frame(height: L02MCMetric.skeleton)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(L02Copy.loadingMore.l02(lang)))
        default:
            pager
        }
    }

    private var errorBox: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            Text(L02MCCopy.loadFail.l02(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            Text(L02Copy.net.l02(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            L02MCBusyPill(title: L02Copy.retry.l02(lang), primary: true, wide: true) {
                mode = "normal"
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
    }

    private var pager: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: CheinRadius.s) {
                    ForEach(mapPoints) { point in
                        card(point)
                            .containerRelativeFrame(.horizontal)
                            .id(point.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $listID)
            dots
            L02MCBusyPill(title: L02MCCopy.loadMore.l02(lang), wide: true) {
                session.say(L02MCCopy.allLoaded, lang)
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.side + 4)
        }
    }

    /// `.dots`: 6 pt dots 5 pt apart, the current one a 16 pt white bar; follows the card pager.
    private var dots: some View {
        let current = listID ?? mapPoints.first?.id
        let index = mapPoints.firstIndex { $0.id == current } ?? 0
        return HStack(spacing: CheinRadius.xs - 3) {
            ForEach(mapPoints) { point in
                let on = current == point.id
                Capsule()
                    .fill(on ? CheinColor.primaryFill : CheinColor.textTertiary)
                    .frame(width: on ? CheinSpace.side : CheinRadius.xs * 0.75, height: CheinRadius.xs * 0.75)
            }
        }
        .animation(CheinMotion.pop, value: listID)
        .padding(.top, CheinRadius.s - 2)
        .padding(.bottom, CheinRadius.xs / 2)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L02MCCopy.page.l02(lang)))
        .accessibilityValue(Text("\(index + 1) / \(mapPoints.count)"))
        .accessibilityAdjustableAction { direction in
            var next = index
            switch direction {
            case .increment: next = min(mapPoints.count - 1, index + 1)
            case .decrement: next = max(0, index - 1)
            @unknown default: break
            }
            withAnimation(CheinMotion.push) { listID = mapPoints[next].id }
        }
    }

    private func card(_ point: L02MapPoint) -> some View {
        L02MCActCard(point: point, onOpen: { open(point) }) {
            address = L02MCAddress(name: point.name.l02(lang), address: point.address.l02(lang))
        }
    }

    private func selectedBody(_ point: L02MapPoint) -> some View {
        VStack(spacing: CheinRadius.xs) {
            card(point)
                .padding(.bottom, CheinRadius.xs - 2)
            CheinButton((point.merchant ? L02MCCopy.poiDetail : L02MCCopy.eventDetail).l02(lang)) {
                open(point)
            }
            if !point.topicID.isEmpty {
                CheinButton(L02MCCopy.linkedTheme.l02(lang), kind: .secondary, haptic: .light) {
                    selectedID = nil
                    session.open(CheinLink.to("topic-detail"), item: point.topicID)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    // MARK: actions

    private func open(_ point: L02MapPoint) {
        selectedID = nil
        showList = false
        session.open(CheinLink.to(point.page), item: point.item ?? point.id)
    }

    private func captionTap() {
        captionTaps += 1
        if live == "error" {
            guard !retrying else { return }
            retrying = true
            Task {
                try? await Task.sleep(nanoseconds: L02MCTiming.busy)
                retrying = false
                retryDone += 1
                mode = "normal"
            }
        } else {
            listID = mapPoints.first?.id
            showList = true
        }
    }

    private func searchArea() {
        guard !searchingArea else { return }
        areaTaps += 1
        searchingArea = true
        Task {
            try? await Task.sleep(nanoseconds: L02MCTiming.search)
            searchingArea = false
            showArea = false
            dropStagger = L02MCTiming.redrop
            dropToken += 1
            areaDone += 1
            // zz-discover.js counts every rendered marker, including hidden layers.
            let count = points.count
            session.say(CheinCopy(zh: "这片区域有 \(count) 个结果", en: "This area has \(count) results"), lang)
        }
    }

    private func runSearch() {
        let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
        session.say(word.isEmpty ? L02MCCopy.showAll : CheinCopy(zh: "搜索「\(word)」", en: "Search “\(word)”"), lang)
        dropStagger = L02MCTiming.drop
        mode = "loading"
        Task {
            try? await Task.sleep(nanoseconds: L02MCTiming.busy)
            mode = word.hasPrefix("zzz") || word.hasPrefix("无") ? "empty" : "normal"
        }
    }

    private func reloadAfterFilter() {
        Task {
            try? await Task.sleep(nanoseconds: L02MCTiming.short)
            dropStagger = L02MCTiming.drop
            mode = "loading"
            try? await Task.sleep(nanoseconds: L02MCTiming.search)
            mode = "normal"
        }
    }
}

// MARK: - city-picker

/// Skeleton circle shown while locating (proto `.sk` 18 pt), breathing.
private struct L02MCBreathDot: View {
    /// PERF-1224: the loop pauses while the dot is off screen (a page pushed over the picker).
    @State private var onScreen = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !onScreen)) { timeline in
            let period = CheinUndo.window / 4
            let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            Circle()
                .fill(CheinColor.secondaryFill)
                .opacity(0.55 + 0.45 * abs(sin(phase * .pi)))
                .frame(width: L02MCMetric.dot, height: L02MCMetric.dot)
        }
        .accessibilityHidden(true)
        .onAppear { onScreen = true }
        .onDisappear { onScreen = false }
    }
}

struct L02CityPicker: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @AppStorage("homeIndex.manualCity") private var manualCity = ""
    @AppStorage("homeIndex.recentCities") private var manualRecent = ""
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mode = ""
    @State private var query = ""
    @State private var recent: [String] = L02City.recentSeed
    @State private var ask = false
    @State private var scrub: String?
    @State private var scrubbing = false
    @State private var axLetter = ""
    @State private var scrubTaps = 0
    @State private var pickTaps = 0
    @State private var choosing = false
    /// all-in 6 reasons, live: the home-city location consent, the located city, the consent card, one locate at a time.
    @State private var homeConsent: L02HomeCityConsent = .off
    @State private var locatedCity: L02City?
    @State private var consentCard = false
    @State private var agreeing = false
    @State private var locateTicket = 0
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    private var live: String { mode.isEmpty ? state : mode }
    /// The live picker (a session page with live data); the preview keeps its scripted states.
    private var locatesLive: Bool { sessionPage != nil && L02Live.data != nil }
    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func groups(_ q: String) -> [(String, [L02City])] {
        Self.groups(q, in: L02City.all)
    }

    /// Letter groups for a search: only letters with a hit, so no group is ever empty.
    static func groups(_ q: String, in cities: [L02City]) -> [(String, [L02City])] {
        let hits = cities.filter { city in
            q.isEmpty || city.zh.contains(q) || city.letter.lowercased() == q.lowercased()
                || (q.count > 1 && city.en.localizedCaseInsensitiveContains(q))
        }
        return Array(Set(hits.map(\.letter))).sorted().map { letter in
            (letter, hits.filter { $0.letter == letter })
        }
    }

    /// The A–Z index lists the initials of the groups on screen (every open city's initial without a search), so
    /// no letter scrolls to a group that is not there.
    private var letters: [String] { groups(trimmed).map(\.0) }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        content
                    }
                }
                .scrollDismissesKeyboard(.immediately)
                // The A–Z index sits in its own 44 pt column, grey, centred on the screen height (as the prototype shot shows).
                .overlay(alignment: .trailing) {
                    // Largest text: no index (as the system's lists), its letters lay on each other; search stays.
                    if !letters.isEmpty, !typeSize.isAccessibilitySize {
                        indexStrip(proxy)
                            .padding(.top, CheinSpace.sectionTop)
                    }
                }
            }
            if consentCard {
                Group {
                    if typeSize.isAccessibilitySize {
                        ScrollView { consentCardView }
                    } else {
                        consentCardView
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            }
            if ask {
                L02ConfirmCard(
                    title: L02MCCopy.needPerm.l02(lang),
                    message: L02MCCopy.needPermMsg.l02(lang),
                    confirm: L02Copy.settings.l02(lang),
                    cancel: L02Copy.notNow.l02(lang),
                    onConfirm: {
                        ask = false
                        if locatesLive {
                            #if canImport(UIKit)
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                            #endif
                        } else {
                            mode = "normal"
                        }
                    },
                    onCancel: { ask = false }
                )
                .transition(.opacity)
                .zIndex(2)
            }
        }
        .animation(CheinMotion.pop, value: ask)
        .animation(CheinMotion.glass, value: live)
        .l02Screen()
        // zzz-a1-1219f.js city-picker: large 选择城市 title; leading dismiss is the system one (back when pushed).
        .l02SNBar(CheinCopy(zh: "选择城市", en: "Choose city").l02(lang), onBack: { session.pop() })
        .cheinHaptic(.selection, trigger: pickTaps)
        .cheinHaptic(.selection, trigger: scrubTaps)
        .onAppear {
            if mode.isEmpty { mode = state }
            if sessionPage != nil {
                session.city = L02City.all.first { $0.zh == manualCity || $0.zh == manualCity + "市" } ?? .shanghai
                recent = manualRecent.split(separator: ",").map(String.init)
            } else {
                recent = L02MCRecent.cities
            }
        }
        .onChange(of: state) { mode = state }
        .task(id: live) {
            guard live == "locating", !locatesLive else { return }
            try? await Task.sleep(nanoseconds: L02MCTiming.locating)
            if live == "locating" { mode = "normal" }
        }
        .task { await readHomeConsent() }
        // u3-allin15: back from Settings with location now allowed, 定位权限未开启 locates again instead of staying put.
        .onChange(of: scenePhase) { _, next in
            guard next == .active, locatesLive, live == "no-permission", homeConsent == .given,
                  L02Live.data?.l02LocationAllowed == true else { return }
            relocate()
        }
    }

    // MARK: 当前定位, live (all-in 6 reasons)

    private var consentCardView: some View {
        L02HomeCityConsentCard(busy: agreeing, onDecline: {
            guard !agreeing else { return }
            L02Live.data?.l02DeclineHomeCity()
            withAnimation(CheinMotion.push) { consentCard = false }
        }, onAgree: { agreeHomeCity() })
    }

    /// The consent on record draws 当前定位 and locates once; none yet opens the consent card first.
    private func readHomeConsent() async {
        guard locatesLive, let data = L02Live.data else { return }
        let consent: L02HomeCityConsent = await data.l02HomeCityConsent()
        guard !Task.isCancelled else { return }
        homeConsent = consent
        switch consent {
        case .given: relocate()
        case .ask: withAnimation(CheinMotion.push) { consentCard = true }
        case .off: break
        }
    }

    private func agreeHomeCity() {
        guard !agreeing, let data = L02Live.data else { return }
        agreeing = true
        Task { @MainActor in
            let saved: Bool = await data.l02AgreeHomeCity()
            agreeing = false
            withAnimation(CheinMotion.push) { consentCard = false }
            guard saved else {
                session.say(CheinCopy(zh: "首页城市定位设置未保存，请重试", en: "Home city location setting not saved. Try again"), lang)
                return
            }
            homeConsent = .given
            relocate()
        }
    }

    /// 重新定位: one fix at a time (a newer tap wins); the city found is offered with 使用.
    private func relocate() {
        guard locatesLive, let data = L02Live.data else {
            mode = "locating"
            return
        }
        locateTicket += 1
        let ticket = locateTicket
        mode = "locating"
        Task { @MainActor in
            let fix: L02HomeCityFix = await data.l02LocateHomeCity()
            guard ticket == locateTicket else { return }
            switch fix {
            case .city(let name):
                if let city = L02City.all.first(where: { $0.zh == name || $0.zh == name + "市" }) {
                    locatedCity = city
                    mode = "normal"
                } else {
                    mode = "out-of-range"
                }
            case .outOfRange: mode = "out-of-range"
            case .denied: mode = "no-permission"
            case .failed: mode = "error"
            }
        }
    }

    private var content: some View {
        let recentCities = recent.filter { !L02City.hot.contains($0) }
        return VStack(alignment: .leading, spacing: 0) {
            searchField
            if sessionPage == nil || homeConsent == .given {
                groupTitle(L02MCCopy.current.l02(lang))
                current
            }
            if !recentCities.isEmpty {
                groupTitle(L02MCCopy.recent.l02(lang))
                chipGrid(recentCities, marksCurrent: false)
            }
            groupTitle(L02MCCopy.hot.l02(lang))
            chipGrid(L02City.hot, marksCurrent: true)
            cityList
                .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s - 2)
        }
    }

    private var searchField: some View {
        HStack(spacing: CheinRadius.xs - 2) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            TextField(
                "",
                text: $query,
                prompt: Text(L02MCCopy.searchCity.l02(lang)).foregroundStyle(CheinPaper.ink3)
            )
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .tint(CheinColor.accent)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityLabel(Text(L02MCCopy.searchCity.l02(lang)))
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill") // native-ok: text-field erase ⓧ (FORMS-REVOLUT), not a close
                        .font(.chein(.body))
                        .foregroundStyle(CheinPaper.ink3)
                        .frame(width: 32, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle(scale: 0.9))
                .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Remove").l02(lang)))
            }
        }
        // `.a1-searchf`: 40 pt (44 with Dynamic Type headroom), 12 pt corner, 12 pt sides, the warm translucent fill.
        .padding(.horizontal, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinPaper.searchFill, in: RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, CheinRadius.s)
    }

    /// `.group-title` (owner spacing block): 600 15 pt grey, 30 pt above, 20 pt in, 12 pt below; 44 pt clear of the index.
    private func groupTitle(_ title: String, top: CGFloat = 28) -> some View {
        Text(title)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.ink2)
            .l02Wrap()
            .padding(.leading, CheinPaperMetric.side)
            .padding(.trailing, CheinHit.minimum)
            .padding(.top, top)
            .padding(.bottom, CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var currentInner: some View {
        switch live {
        case "locating":
            L02MCBreathDot()
            Text(L02MCCopy.locating.l02(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        case "no-permission":
            Image(systemName: "lock")
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            Text(L02MCCopy.permOff.l02(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            L02MCSmallPill(title: L02Copy.settings.l02(lang)) { ask = true }
        case "error":
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Text(L02MCCopy.locateFail.l02(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            L02MCBusyPill(title: L02MCCopy.retryLocate.l02(lang), small: true) {
                if locatesLive { relocate() } else { mode = "normal" }
            }
        case "out-of-range":
            Image(systemName: "location")
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            Text(CheinCopy(zh: "附近没有可选城市，请在下方选择", en: "No city nearby. Choose one below.").l02(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            L02MCSmallPill(title: L02MCCopy.relocate.l02(lang), haptic: .light) { relocate() }
        default:
            let city: L02City? = locatesLive ? locatedCity : L02City.shanghai
            Image(systemName: "location.fill")
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            if locatesLive {
                Text((locatedCity?.name ?? L02MCCopy.locateFail).l02(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(L02City.shanghai.name.l02(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let city {
                L02MCSmallPill(title: L02MCCopy.use.l02(lang), haptic: .light) { choose(city) }
            }
            L02MCSmallPill(title: L02MCCopy.relocate.l02(lang), haptic: .light) { relocate() }
                .accessibilityLabel(Text(L02MCCopy.relocate.l02(lang)))
        }
    }

    private var current: some View {
        // Largest text: the city and its buttons one under the other, so no button is cut to ….
        let stacked = typeSize.isAccessibilitySize
        let line = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
                           : AnyLayout(HStackLayout(spacing: CheinRadius.s - 2))
        return line {
            currentInner
        }
        .font(.chein(.body))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, stacked ? CheinRadius.s : CheinRadius.xs / 2)
        .frame(minHeight: CheinSpace.rowHeight)
        // `.ccur{margin:0 20px;border-radius:20px;background:var(--a1-card);min-height:56px}`: full width.
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinPaperMetric.a1Radius))
        .padding(.horizontal, CheinPaperMetric.side)
        .accessibilityElement(children: .contain)
    }

    private func chipGrid(_ ids: [String], marksCurrent: Bool) -> some View {
        let cities = ids.compactMap { id in L02City.all.first { $0.zh == id } }
        // `.hot{gap:10px} .hot button{height:44px;border-radius:22px;background:var(--a1-card)}`, `.sel` = primary.
        // At the largest sizes one city a row, so no name is cut (as HomeFeed's grid).
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 3)
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(cities) { city in
                let on = marksCurrent && city.zh == session.city.zh
                Button { choose(city) } label: {
                    Text(city.short(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinPaper.onPrimary : CheinPaper.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(on ? CheinPaper.primary : CheinPaper.card, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L02PressStyle())
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.leading, CheinPaperMetric.side)
        // proto: the chip grid and the city cards stop 60 pt short of the edge, clear of the A–Z column.
        .padding(.trailing, CheinHit.minimum + CheinSpace.side)
    }

    @ViewBuilder
    private var cityList: some View {
        let found = groups(trimmed)
        if found.isEmpty, !trimmed.isEmpty {
            // No result: one line and the way back to every city, no empty groups.
            HStack(spacing: CheinRadius.s) {
                Text(L02MCCopy.noCity.l02(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                L02MCSmallPill(title: CheinCopy(zh: "清除", en: "Clear").l02(lang), haptic: .light) { query = "" }
                    .accessibilityLabel(Text(CheinCopy(zh: "清除搜索", en: "Clear search").l02(lang)))
            }
            .padding(.leading, CheinPaperMetric.side)
            .padding(.trailing, CheinHit.minimum + CheinSpace.side)
            .padding(.top, 22)
        } else if found.isEmpty {
            L02StateBox(
                title: L02MCCopy.noCity.l02(lang),
                detail: L02MCCopy.noCityOpen.l02(lang),
                symbol: "magnifyingglass"
            )
            .padding(.trailing, CheinHit.minimum)
        } else {
            // One container: a modifier on a bare ForEach (the caller's bottom padding) would repeat on every group
            // and open a ~30 pt gap between letters (parity 12-20 round 2).
            VStack(alignment: .leading, spacing: 0) {
                ForEach(found, id: \.0) { group in
                    // The title itself is the scroll target; the index jump anchors it below the nav (proto offsetTop − 110),
                    // so no tall anchor view sits between the letter and its card.
                    VStack(alignment: .leading, spacing: 0) {
                        groupTitle(group.0, top: 22)
                        cityGroup(group.1)
                    }
                    .id(group.0)
                }
            }
        }
    }

    /// `.group` + `.cell` (owner spacing block): 22 pt card, 6 pt inner padding, 62 pt rows, 500 17 pt, no separators.
    private func cityGroup(_ cities: [L02City]) -> some View {
        VStack(spacing: 0) {
            ForEach(cities) { city in
                Button { choose(city) } label: {
                    HStack(spacing: CheinSpace.side) {
                        Text(city.name.l02(lang))
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        Spacer(minLength: CheinSpace.side)
                        // `.cell .val`: the city's initial in ink3, then the ink ✓ on the current city.
                        Text(city.letter)
                            .font(.chein(.body))
                            .foregroundStyle(CheinPaper.ink3)
                            .accessibilityHidden(true)
                        if city.zh == session.city.zh {
                            Image(systemName: "checkmark")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side + 2)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle(scale: 0.97))
                .accessibilityAddTraits(city.zh == session.city.zh ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.vertical, CheinRadius.xs - 2)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.leading, CheinPaperMetric.side)
        .padding(.trailing, CheinHit.minimum + CheinSpace.side)
    }

    // MARK: A–Z index (zz-fix.js: one tall 44 pt strip; touch-drag scrubs, a bubble shows the letter)

    private func indexStrip(_ proxy: ScrollViewProxy) -> some View {
        let rows = letters
        let inset: CGFloat = CheinRadius.xs - 2
        let row = L02MCMetric.indexRow
        return VStack(spacing: 0) {
            ForEach(rows, id: \.self) { letter in
                Text(letter)
                    .font(.chein(.caption, weight: .bold))
                    // zzz-a1-1219f.js `.idx button{color:var(--accent)}`; the scrubbed letter lifts to ink.
                    .foregroundStyle(scrub == letter ? CheinColor.textPrimary : CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: row)
            }
        }
        .padding(.vertical, inset)
        .background {
            Capsule()
                .fill(CheinColor.secondaryFill)
                .opacity(scrubbing ? 1 : 0)
        }
        .contentShape(Rectangle())
        .overlay(alignment: .topTrailing) {
            if let scrub, let at = rows.firstIndex(of: scrub) {
                Text(scrub)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: L02MCMetric.bubble, height: L02MCMetric.bubble)
                    .background(CheinColor.surface, in: Circle())
                    .offset(x: -(CheinHit.minimum + CheinSpace.side), y: inset + CGFloat(at) * row + row / 2 - L02MCMetric.bubble / 2)
                    .allowsHitTesting(false)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.glass, value: scrubbing)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !rows.isEmpty else { return }
                    let index = min(rows.count - 1, max(0, Int((value.location.y - inset) / row)))
                    let letter = rows[index]
                    let firstTouch = !scrubbing
                    scrubbing = true
                    guard scrub != letter else { return }
                    scrub = letter
                    scrubTaps += 1
                    if firstTouch {
                        withAnimation(CheinMotion.push) { proxy.scrollTo(letter, anchor: L02MCMetric.letterAnchor) }
                    } else {
                        proxy.scrollTo(letter, anchor: L02MCMetric.letterAnchor)
                    }
                }
                .onEnded { _ in
                    scrubbing = false
                    scrub = nil
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L02MCCopy.index.l02(lang)))
        .accessibilityValue(Text(axLetter.isEmpty ? (rows.first ?? "") : axLetter))
        .accessibilityAdjustableAction { direction in
            guard !rows.isEmpty else { return }
            let now = rows.firstIndex(of: axLetter) ?? 0
            var next = now
            switch direction {
            case .increment: next = min(rows.count - 1, now + 1)
            case .decrement: next = max(0, now - 1)
            @unknown default: break
            }
            axLetter = rows[next]
            proxy.scrollTo(rows[next], anchor: .top)
        }
    }

    private func choose(_ city: L02City) {
        guard !choosing else { return }
        choosing = true
        pickTaps += 1
        if sessionPage != nil {
            manualCity = city.zh.hasSuffix("市") ? String(city.zh.dropLast()) : city.zh
            recent = [city.zh] + recent.filter { $0 != city.zh }.prefix(3)
            manualRecent = recent.joined(separator: ",")
        } else {
            recent = L02MCRecent.push(city.zh)
        }
        session.city = city
        session.say(CheinCopy(zh: "已切换到\(city.zh)", en: "Switched to \(city.en)"), lang)
        let origin = session.stack.last?.token
        let revision = CheinRoute.exitRevision
        Task {
            defer { choosing = false }
            try? await Task.sleep(nanoseconds: L02MCTiming.short)
            guard !Task.isCancelled, session.stack.last?.token == origin, CheinRoute.exitRevision == revision else { return }
            session.pop()
        }
    }
}
