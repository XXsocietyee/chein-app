import CheinDesign
import MapKit
import SwiftUI

private struct RoamPassportHistoryReaderKey: EnvironmentKey {
    static let defaultValue: (any RoamPassportHistoryReading)? = nil
}
extension EnvironmentValues {
    var roamPassportHistoryReader: (any RoamPassportHistoryReading)? {
        get { self[RoamPassportHistoryReaderKey.self] }
        set { self[RoamPassportHistoryReaderKey.self] = newValue }
    }
}
private func passportText(_ key: String) -> Text { Text(LocalizedStringKey("roam.serverHistory." + key), tableName: "RoamPassportHistory") }

/// mp-states r3: MP global 登录 (cy-empty no-permission · cta 登录) on 漫游记录 and its record page:
/// the sign-in sheet over the page instead of a bare 请先登录 line (nil host = no dead button).
@MainActor private struct RoamPassportSignedOutState: View {
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    var body: some View {
        let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch)
        return ContentUnavailableView {
            Label("roam.signInRequired", systemImage: "person.crop.circle")
        } actions: { CYStateActions {
            if let signIn {
                Button("mp.common.signIn", action: signIn)
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.serverHistory.signIn")
            }
        } }
        .accessibilityIdentifier("roam.serverHistory.signedOut")
    }
}

/// Additive entry from the original local-history page. Nil hosts keep their existing page unchanged.
@MainActor struct RoamPassportHistoryNavigation: ViewModifier {
    @Environment(\.roamPassportHistoryReader) private var reader
    let localReader: any RoamExperienceReading
    @State private var target: Target?
    private struct Target: Hashable { let id = UUID(); let owner: RoamPassportHistoryOwner }
    func body(content: Content) -> some View {
        if let reader {
            let offered = RoamPassportHistoryOwner(reader)
            let canOpen = offered.configured && offered.storageKey != nil
            let openAction: () -> Void = {
                guard offered == RoamPassportHistoryOwner(reader), offered.configured, offered.storageKey != nil, target == nil else { return }
                target = Target(owner: offered)
            }
            content.safeAreaInset(edge: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Button(action: openAction) { Label { passportText("open") } icon: { Image(systemName: "icloud") } }
                        .disabled(!canOpen)
                        .background {
                            RoamHostedAccessibilityAnchor(
                                identifier: "roam.serverHistory.open",
                                isEnabled: canOpen,
                                action: openAction
                            )
                        }
                        .accessibilityIdentifier("roam.serverHistory.open")
                    if !offered.configured { Text(LocalizedStringKey(reader.identity == nil ? "roam.signInRequired" : "roam.notConfigured")).cyText(.meta) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding().cyGlass(in: Rectangle())
            }
            .onChange(of: offered) { _, _ in target = nil }
            // The destination belongs to the outer page, never a lazy list row.
            .navigationDestination(item: $target) { target in
                if target.owner == RoamPassportHistoryOwner(reader) {
                    RoamPassportHistoryView(reader: reader, localReader: localReader, owner: target.owner)
                } else { passportText("changed") }
            }
        } else { content }
    }
}

@MainActor struct RoamPassportHistoryView: View {
    let reader: any RoamPassportHistoryReading
    let localReader: (any RoamExperienceReading)?
    let owner: RoamPassportHistoryOwner
    @State private var model: RoamPassportHistoryCoordinator
    @State private var selected: Selection?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private struct Selection: Identifiable { let id: String; let owner: RoamPassportHistoryOwner }
    init(reader: any RoamPassportHistoryReading, localReader: (any RoamExperienceReading)? = nil, owner: RoamPassportHistoryOwner? = nil) {
        self.reader = reader; self.localReader = localReader; self.owner = owner ?? .init(reader)
        _model = State(initialValue: .init(reader: reader))
    }
    var body: some View {
        let refresh = model.intent(.refresh), more = model.intent(.more), retry = model.intent(model.retryOperation), summary = model.intent(.summary)
        List {
            if owner != RoamPassportHistoryOwner(reader) { passportText("changed") }
            else if reader.identity == nil { RoamPassportSignedOutState() }
            else if !reader.isConfigured { Text(LocalizedStringKey("roam.notConfigured")) }
            else if scenePhase == .active {
                Section { passportText("boundary").cyText(.bodyCompact).foregroundStyle(.secondary) }
                if model.isVisible {
                    Section {
                        if let value = model.summary {
                            metric("trips", String(value.trips)); metric("distance", value.distanceM.map { LocaleDisplay.walkedKilometers(Double($0) / 1000, locale: locale) } ?? "—")
                            metric("days", value.days.map(String.init) ?? "—"); metric("shops", value.shops.map(String.init) ?? "—")
                        }
                        if let error = model.summaryError {
                            RoamExperienceIssue(error: error) { Task { await model.read(summary) } }
                        }
                        if model.summary == nil && model.summaryError == nil { passportText("summaryPending") }
                    } header: { passportText("summary") }
                    Section {
                        if let error = model.pageError { RoamExperienceIssue(error: error) { Task { await model.read(retry) } } }
                        if model.loaded && model.items.isEmpty { ContentUnavailableView { Label { passportText("empty") } icon: { Image(systemName: "figure.walk") } }.accessibilityIdentifier("roam.serverHistory.empty") }
                        ForEach(model.items) { item in
                            Button {
                                guard model.isVisible, owner == RoamPassportHistoryOwner(reader), model.items.contains(item), selected == nil else { return }
                                selected = .init(id: item.sessionID, owner: owner)
                            } label: {
                                // MP scene-roam-history RunCard for a server fact (`roam-passport-read.js` fact: no zone →
                                // 城市漫游, dateCard, km / 探店 / 用时); never the raw session number.
                                HStack(alignment: .center, spacing: CYSpacing.sm) {
                                    RoamServerRunCard(fact: item)
                                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold))
                                        .foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
                                }
                                .contentShape(Rectangle())
                            }.accessibilityIdentifier("roam.serverHistory.record")
                        }
                        if model.busy { ProgressView { Text("roamSub.w208.history.loading") } }
                        else if model.hasMore && model.pageError == nil {
                            CYLoadMoreRow("roamSub.g1.history.loadMore") { Task { await model.read(more) } }.accessibilityIdentifier("roam.serverHistory.more")
                        }
                        if !model.busy {
                            Button("action.retry") { Task { await model.read(refresh) } }.accessibilityIdentifier("roam.serverHistory.refresh")
                        }
                    } header: { passportText("records") }
                }
            }
        }.cyGroupedSurface()
        .navigationTitle(passportText("title")).navigationBarTitleDisplayMode(.inline)
        .task {
            guard scenePhase == .active, owner == RoamPassportHistoryOwner(reader), !Task.isCancelled else { return }
            model.activate(); await model.read(model.intent(.refresh))
        }
        .onChange(of: scenePhase) { _, phase in
            selected = nil
            if phase == .active { model.activate() } else { model.suspend() }
        }
        .onChange(of: RoamPassportHistoryOwner(reader)) { _, _ in selected = nil; model.suspend() }
        // burn6: a pushed record covers this page; keep the list live under it (it was a sheet before).
        .onDisappear { if selected == nil { model.suspend() } }
        .refreshable { await model.read(refresh) }
        // burn6 (std-refs §10.1): the record (with its 分享足迹卡 form) is a pushed page, as from MP deep links.
        .navigationDestination(isPresented: selectedShown) {
            if let selected {
                if selected.owner == RoamPassportHistoryOwner(reader) {
                    RoamPassportRecordView(reader: reader, sessionID: selected.id, localReader: localReader, owner: selected.owner)
                } else { passportText("changed") }
            }
        }
        .background {
            if owner == RoamPassportHistoryOwner(reader), reader.isConfigured, reader.identity != nil,
               scenePhase == .active, model.isVisible {
                ZStack {
                    if let first = model.items.first {
                        RoamHostedAccessibilityAnchor(
                            identifier: "roam.serverHistory.record",
                            action: {
                                guard model.isVisible, owner == RoamPassportHistoryOwner(reader),
                                      model.items.contains(first), selected == nil else { return }
                                selected = .init(id: first.sessionID, owner: owner)
                            }
                        )
                    }
                    if model.loaded && model.items.isEmpty {
                        RoamHostedAccessibilityAnchor(identifier: "roam.serverHistory.empty")
                    }
                    if !model.busy && model.hasMore {
                        RoamHostedAccessibilityAnchor(
                            identifier: "roam.serverHistory.more",
                            action: { Task { await model.read(more) } }
                        )
                    }
                    if !model.busy {
                        RoamHostedAccessibilityAnchor(
                            identifier: "roam.serverHistory.refresh",
                            action: { Task { await model.read(refresh) } }
                        )
                    }
                }
            }
        }
        .privacySensitive().accessibilityIdentifier("roam.serverHistory.page")
        .cyDomainScreen(.player)
    }
    private var selectedShown: Binding<Bool> {
        Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })
    }
    private func metric(_ key: String, _ value: String) -> some View { LabeledContent { Text(verbatim: value).accessibilityLabel(PageTemplateVoiceOver.spoken(value, locale: locale)) } label: { passportText(key) } }
}

private func passportDuration(_ seconds: Int, locale: Locale) -> String {
    if LocaleDisplay.isChinese(locale) {
        return "\(seconds / 3600):" + String(format: "%02lld", seconds % 3600 / 60)
    }
    return LocaleDisplay.duration(seconds: Double(seconds), locale: locale) ?? "—"
}

@MainActor struct RoamPassportRecordView: View {
    let reader: any RoamPassportHistoryReading
    let owner: RoamPassportHistoryOwner
    /// Local archive for the same session. The live page shows 分享足迹卡 only when that supplement exists.
    let localReader: (any RoamExperienceReading)?
    @State private var model: RoamPassportRecordCoordinator
    @State private var showShare = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    init(reader: any RoamPassportHistoryReading, sessionID: String, localReader: (any RoamExperienceReading)? = nil, owner: RoamPassportHistoryOwner? = nil) {
        self.reader = reader; self.localReader = localReader; self.owner = owner ?? .init(reader)
        _model = State(initialValue: .init(reader: reader, sessionID: sessionID, localReader: localReader))
    }
    var body: some View {
        let retry = model.intent()
        // Parity 1220 · R4 roam-record (proto roam-journey/zzzz-r4-1219f.js): a scrolling 朱印 page, not a grouped list.
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            if owner != RoamPassportHistoryOwner(reader) { passportText("changed") }
            else if reader.identity == nil { RoamPassportSignedOutState() }
            else if !reader.isConfigured { Text(LocalizedStringKey("roam.notConfigured")) }
            else if scenePhase == .active && model.isVisible {
                if model.isMissing {
                    // Scene empty: 找不到这次漫游 + 返回漫游历史.
                    CYEmptyState(systemImage: "info.circle", "roam.experience.recordMissing",
                                 actionTitle: "roamSub.w208.session.missingBack", action: { dismiss() })
                        .accessibilityIdentifier("roam.serverHistory.detail.missing")
                } else if let error = model.error {
                    RoamExperienceIssue(error: error, retry: { Task { await model.read(retry) } }, failureTitle: "roam.session.openFailed")
                }
                if let fact = model.fact {
                    sessionBody(fact)
                }
                if model.busy { ProgressView { Text("roam.session.loading") } }
                else if model.fact == nil && model.error == nil { Button("action.retry") { Task { await model.read(retry) } }.accessibilityIdentifier("roam.serverHistory.detail.retry") }
            }
          }
          .padding(.bottom, 40)
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            // `.r4-cta`: the one primary action docked at the bottom, shown only with the local supplement.
            if model.fact != nil, model.supplement != nil, localReader != nil {
                Button { showShare = true } label: {
                    Label("roam.share.title", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
                .accessibilityIdentifier("roam.serverHistory.detail.share")
                .padding(.horizontal, CheinPaper.side)
                .padding(.top, 14)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle(Text("roamSub.w208.session.title")).navigationBarTitleDisplayMode(.inline)
        // burn6 (std-refs §10.1): 分享足迹卡 switches visibility segments, so it is a pushed page, not a sheet.
        .navigationDestination(isPresented: $showShare) {
            if let record = model.supplement, let localReader, scenePhase == .active {
                RoamHistoryShareView(record: record, reader: localReader, sessionFootprintCopy: true)
            }
        }
        .task {
            guard scenePhase == .active, owner == RoamPassportHistoryOwner(reader), !Task.isCancelled else { return }
            model.activate(); await model.read(model.intent())
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.activate() } else { showShare = false; model.suspend() }
        }
        .onChange(of: RoamPassportHistoryOwner(reader)) { _, _ in showShare = false; model.suspend() }
        .onChange(of: model.supplement?.ts) { _, ts in if ts == nil { showShare = false } }
        // burn6: the pushed 分享足迹卡 page covers this one; keep the record (and its supplement) live under it.
        .onDisappear { if !showShare { model.suspend() } }
        .privacySensitive().accessibilityIdentifier("roam.serverHistory.detail")
        .cyDomainScreen(.player)
    }
    /// `subpackageRoam/session` body for a server record, laid out as R4 roam-record: moment title + date line,
    /// the route map, a 3-column stat grid (距离 / 用时 / 探索度 / 探店 / 到达), 点亮地点 seal rows, 解锁奖励 rows.
    @ViewBuilder private func sessionBody(_ fact: RoamPassportHistoryFact) -> some View {
        let places = model.supplement?.pois ?? []
        let medals = [model.supplement?.medal, model.supplement?.shopMedalName].compactMap { $0 }.filter { !$0.isEmpty }
        VStack(alignment: .leading, spacing: 6) {
            Text("roamSub.w208.session.routeEyebrow")
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            sessionDateLine(fact)
        }
        .padding(.horizontal, CheinPaper.side)
        .padding(.top, 8)
        Group {
            if let record = model.supplement, let localReader, record.track.count >= 2 {
                RoamSavedRouteReplayView(reader: localReader, record: record)
            } else {
                RoamPassportTrackView(track: model.track, places: places.map(\.point))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, CheinPaper.side)
        .padding(.top, 18)
        sessionStats(fact).padding(.top, 24)
        CheinPaperGroupTitle(appLocalized("roam.experience.recordedPlaces", locale: locale))
        CheinPaperList(radius: CheinPaperMetric.a1Radius) {
            if places.isEmpty {
                // QA-260: no archived place list; the settled counts the finish recap showed, else 这次没有点亮新地点.
                CheinPaperA1Row(title: RoamRecordLitSummary(model.supplement).countsLine(locale)
                                    ?? appLocalized("roam.experience.recordedPlacesEmpty", locale: locale),
                                dense: true, chevron: false)
            }
            ForEach(Array(places.enumerated()), id: \.offset) { index, place in
                CheinPaperA1Row(
                    lead: .seal(String(place.name.prefix(1)), angle: [-5, 3, -2, 6][index % 4]),
                    title: place.name,
                    sub: appLocalized("roamSub.w208.share.lit", locale: locale),
                    chevron: false,
                    divider: index > 0
                )
            }
        }
        CheinPaperGroupTitle(appLocalized("roam.experience.rewards", locale: locale))
        CheinPaperList(radius: CheinPaperMetric.a1Radius) {
            if medals.isEmpty {
                CheinPaperA1Row(title: appLocalized("roam.experience.rewardsEmpty", locale: locale), dense: true, chevron: false)
            }
            ForEach(Array(medals.enumerated()), id: \.offset) { index, medal in
                CheinPaperA1Row(lead: .icon("star.fill", tint: CheinPaper.tintGold), title: medal,
                              sub: appLocalized("roamSub.w208.session.medalCategory", locale: locale),
                              chevron: false, divider: index > 0)
            }
        }
    }
    /// `R4.stats([...], { cols: 3 })`: 30 pt values in two rows of three.
    private func sessionStats(_ fact: RoamPassportHistoryFact) -> some View {
        let km = fact.distanceKM.map { String(format: "%.1f", $0) } ?? "0.0"
        let time = fact.durationSeconds.map { passportDuration(Int($0), locale: locale) } ?? "—"
        return CheinPaperStats([
            CheinPaperStat(appLocalized("roam.experience.distance", locale: locale), value: km, unit: "km"),
            CheinPaperStat(appLocalized("roam.experience.duration", locale: locale), value: time),
            CheinPaperStat(appLocalized("roam.experience.explorePct", locale: locale), value: exploreText),
            CheinPaperStat(appLocalized("roam.experience.shops", locale: locale), value: "\(Int(fact.shops ?? 0))"),
            CheinPaperStat(appLocalized("roam.session.arrived", locale: locale), value: "\(model.supplement?.footprintCount ?? 0)")
        ], size: 30, columns: 3)
    }
    /// Scene explore: a percent above 100, or none at all, paints 0.
    private var exploreText: String {
        let value = model.supplement?.explorePct
        let shown = value.flatMap { (0...100).contains($0) ? $0 : nil } ?? 0
        return "\(shown)%"
    }
    /// Route-card date (`dateFull`), without the start clock that sits on the page subtitle.
    @ViewBuilder private func routeDate(_ fact: RoamPassportHistoryFact) -> some View {
        if let date = sessionClock(fact) {
            Text(date, format: .dateTime.month().day().weekday(.abbreviated))
                .environment(\.timeZone, RoamShanghaiCalendar.timeZone)
                .cyText(.caption).foregroundStyle(CYColor.textSecondary)
        } else {
            Text("roamSub.w208.history.dateUnavailable").cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }
    }
    private func sessionStat(_ label: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent { Text(verbatim: value).accessibilityLabel(PageTemplateVoiceOver.spoken(value, locale: locale)) } label: { Text(label) }
    }
    @ViewBuilder private func sessionDateLine(_ fact: RoamPassportHistoryFact) -> some View {
        if let date = sessionClock(fact) {
            HStack(spacing: 4) {
                Text(date, format: .dateTime.month().day().weekday(.abbreviated))
                if let start = sessionStartText(fact) { Text(verbatim: "· " + start).monospacedDigit() }
            }
            // QA-260: the walk's China day, as the 漫游记录 row shows it, never the phone's zone.
            .environment(\.timeZone, RoamShanghaiCalendar.timeZone)
            .cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
            .accessibilityElement(children: .combine)
        } else {
            Text("roamSub.w208.history.dateUnavailable").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
        }
    }
    /// Page subtitle date: `startedAt`, else the record timestamp (`sessionDateParts`).
    private func sessionClock(_ fact: RoamPassportHistoryFact) -> Date? {
        if let started = fact.startedAt, let date = passportDate(started) { return date }
        return passportDate(fact.timestamp)
    }
    /// `formatStartTime`: zero-padded `HH:mm` of the start. Empty when the record has no start.
    private func sessionStartText(_ fact: RoamPassportHistoryFact) -> String? {
        guard let date = fact.startedAt.flatMap(passportDate) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = RoamShanghaiCalendar.timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        guard let hour = parts.hour, let minute = parts.minute else { return nil }
        return String(format: "%02d:%02d", hour, minute)
    }
}
private func passportDate(_ timestamp: Int64) -> Date? {
    guard timestamp > 0 && timestamp <= 253_402_300_799_999 else { return nil }
    return Date(timeIntervalSince1970: Double(timestamp) / 1000)
}
private struct RoamPassportTrackView: View {
    let track: [RoamHistoryPoint]
    let places: [RoamHistoryPoint]
    @Environment(\.locale) private var locale
    /// Server session with no drawable route (`serverFact` is always set on this page).
    static func serverRouteMissing(_ locale: Locale) -> String {
        locale.pick(
            "这台设备没有本次路线；仅显示平台记录的完成统计",
            "This device doesn't have this route. Only the platform's completion stats are shown."
        )
    }
    private var validTrackCoordinates: [CLLocationCoordinate2D] {
        track.compactMap { point in
            guard (-90...90).contains(point.lat), (-180...180).contains(point.lng),
                  !(point.lat == 0 && point.lng == 0) else { return nil }
            return CLLocationCoordinate2D(latitude: point.lat, longitude: point.lng)
        }
    }
    private var validPlaceCoordinates: [CLLocationCoordinate2D] {
        places.compactMap { point in
            guard (-90...90).contains(point.lat), (-180...180).contains(point.lng),
                  !(point.lat == 0 && point.lng == 0) else { return nil }
            return CLLocationCoordinate2D(latitude: point.lat, longitude: point.lng)
        }
    }
    var body: some View {
        let line = validTrackCoordinates
        let stops = validPlaceCoordinates
        if line.count >= 2, let region = RoamRouteThumbView.region(fitting: line + stops) {
            Map(initialPosition: .region(region)) {
                MapPolyline(coordinates: line)
                    .stroke(CYColor.brand, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                ForEach(Array(stops.enumerated()), id: \.offset) { _, place in
                    Annotation("", coordinate: place) {
                        Circle().fill(.orange).overlay(Circle().strokeBorder(CYDS.Tone.onMedia, lineWidth: 1.5))
                            .frame(width: 8, height: 8).accessibilityHidden(true)
                    }
                }
                if let start = line.first {
                    Annotation("", coordinate: start) {
                        Circle().fill(.background).overlay(Circle().strokeBorder(CYColor.brand, lineWidth: 2.5))
                            .frame(width: 12, height: 12).accessibilityHidden(true)
                    }
                }
                if let end = line.last {
                    Annotation("", coordinate: end) {
                        Circle().fill(CYColor.brand).overlay(Circle().strokeBorder(CYDS.Tone.onMedia, lineWidth: 2))
                            .frame(width: 12, height: 12).accessibilityHidden(true)
                    }
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("roam.experience.routeSketch"))
        } else {
            let sketch = RoamRouteSketch(track: track, places: places)
            ZStack {
                RoundedRectangle(cornerRadius: CYRadius.card).fill(CYColor.brand.opacity(0.08))
                if sketch.track.isEmpty {
                Text(verbatim: Self.serverRouteMissing(locale)).cyText(.meta).multilineTextAlignment(.center)
            } else {
                    Canvas { context, size in
                        var path = Path()
                        for (index, point) in sketch.track.enumerated() {
                            let p = CGPoint(x: point.x * size.width, y: point.y * size.height)
                            if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
                        }
                        context.stroke(path, with: .color(CYColor.brand), lineWidth: 3)
                        for point in sketch.places {
                            context.fill(Path(ellipseIn: CGRect(x: point.x * size.width - 3, y: point.y * size.height - 3, width: 6, height: 6)), with: .color(.primary))
                        }
                    }.padding(8).accessibilityHidden(true)
                }
            }.frame(height: 180).accessibilityElement(children: .ignore)
                .accessibilityLabel(sketch.track.isEmpty ? Text(verbatim: Self.serverRouteMissing(locale)) : Text("roam.experience.routeSketch"))
        }
    }
}

/// `scene-roam-history` RunCard body for a server-only passport fact: title, date line, then km / 探店 / 用时.
/// Unknown values stay "—" (MP `formatDistance` / `formatDuration` read nothing that is not there).
@MainActor struct RoamServerRunCard: View {
    let fact: RoamPassportHistoryFact
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text("roam.experience.cityWalk").cyText(.cardTitle).bold().foregroundStyle(CYColor.textPrimary).cyWrapText()
            RoamRunCardDateLine(date: passportDate(fact.timestamp))
            let statLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                : AnyLayout(HStackLayout(spacing: 0))
            statLayout {
                stat(distanceText, "roamSub.w208.history.km")
                stat(fact.shops.map { String($0) } ?? "—", "roamSub.w208.history.shops")
                stat(durationText, "roamSub.w208.history.duration")
            }
        }
        .accessibilityElement(children: .combine)
    }
    private var distanceText: String {
        guard let km = fact.distanceKM else { return "—" }
        return km.formatted(.number.precision(.fractionLength(0...2)))
    }
    private var durationText: String {
        guard let seconds = fact.durationSeconds else { return "—" }
        return String(format: "%02d:%02d", Int(seconds / 60), Int(seconds % 60))
    }
    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.headline.monospacedDigit()).cyWrapText()
            Text(label).cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
