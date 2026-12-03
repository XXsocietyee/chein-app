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
        .onDisappear { model.suspend() }
        .refreshable { await model.read(refresh) }
        .cySheet(item: $selected) { selected in Group {
            if selected.owner == RoamPassportHistoryOwner(reader) {
                NavigationStack { RoamPassportRecordView(reader: reader, sessionID: selected.id, localReader: localReader, owner: selected.owner) }
            } else { passportText("changed") }
        }.cySheet(detents: [.large]) }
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
    @State private var model: RoamPassportRecordCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    init(reader: any RoamPassportHistoryReading, sessionID: String, localReader: (any RoamExperienceReading)? = nil, owner: RoamPassportHistoryOwner? = nil) {
        self.reader = reader; self.owner = owner ?? .init(reader)
        _model = State(initialValue: .init(reader: reader, sessionID: sessionID, localReader: localReader))
    }
    var body: some View {
        let retry = model.intent()
        List {
            if owner != RoamPassportHistoryOwner(reader) { passportText("changed") }
            else if reader.identity == nil { RoamPassportSignedOutState() }
            else if !reader.isConfigured { Text(LocalizedStringKey("roam.notConfigured")) }
            else if scenePhase == .active && model.isVisible {
                if model.isMissing {
                    CYEmptyState(systemImage: "questionmark.folder", "roam.experience.recordMissing")
                        .accessibilityIdentifier("roam.serverHistory.detail.missing")
                } else if let error = model.error { RoamExperienceIssue(error: error) { Task { await model.read(retry) } } }
                if let fact = model.fact {
                    Section {
                        Text("roam.experience.cityWalk").cyText(.cardTitle).cyWrapText()
                        if let date = passportDate(fact.timestamp) { Text(date, format: .dateTime.year().month().day().weekday(.abbreviated).hour().minute()) }
                        else { passportText("dateUnknown") }
                        LabeledContent { Text(verbatim: fact.distanceKM.map { LocaleDisplay.walkedKilometers($0, locale: locale) } ?? "—") } label: { passportText("distance") }
                        LabeledContent { Text(verbatim: fact.shops.map(String.init) ?? "—") } label: { passportText("shops") }
                        LabeledContent { Text(verbatim: fact.durationSeconds.map { passportDuration(Int($0), locale: locale) } ?? "—") } label: { passportText("duration") }
                        RoamPassportTrackView(track: model.track, places: model.supplement?.pois.map(\.point) ?? [])
                        passportText("trackBoundary").cyText(.meta).foregroundStyle(.secondary)
                    }
                    if let local = model.supplement {
                        Section {
                            if let zone = local.meaningfulZone { Text(verbatim: zone) }
                            LabeledContent { Text(verbatim: String(local.photos.count)) } label: { passportText("photos") }
                            passportText("localBoundary").cyText(.meta).foregroundStyle(.secondary)
                        } header: { passportText("localSupplement") }
                    }
                }
                if model.busy { ProgressView { Text("roamSub.w208.history.loading") } }
                else if model.fact == nil && model.error == nil { Button("action.retry") { Task { await model.read(retry) } }.accessibilityIdentifier("roam.serverHistory.detail.retry") }
            }
        }.cyGroupedSurface()
        .navigationTitle(passportText("recordTitle")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let fact = model.fact {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: shareSummary(for: fact)) {
                        Label("roam.share.title", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("roam.serverHistory.detail.share")
                }
            }
            ToolbarItem(placement: .confirmationAction) { CYTextPill("action.close") { dismiss() } }
        }
        .task {
            guard scenePhase == .active, owner == RoamPassportHistoryOwner(reader), !Task.isCancelled else { return }
            model.activate(); await model.read(model.intent())
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.activate() } else { model.suspend() } }
        .onChange(of: RoamPassportHistoryOwner(reader)) { _, _ in model.suspend() }
        .onDisappear { model.suspend() }
        .privacySensitive().accessibilityIdentifier("roam.serverHistory.detail")
        .cyDomainScreen(.player)
    }
    private func shareSummary(for fact: RoamPassportHistoryFact) -> String {
        let title = model.supplement?.meaningfulZone ?? appLocalized("roam.experience.cityWalk", locale: locale)
        var parts: [String] = [title]
        if let km = fact.distanceKM {
            parts.append(LocaleDisplay.walkedKilometers(km, locale: locale))
        }
        if let seconds = fact.durationSeconds {
            parts.append(passportDuration(Int(seconds), locale: locale))
        }
        if let stops = fact.shops {
            parts.append(LocaleDisplay.isChinese(locale) ? "\(stops) 站" : "\(stops) stops")
        }
        return parts.joined(separator: " · ")
    }
}
private func passportDate(_ timestamp: Int64) -> Date? {
    guard timestamp > 0 && timestamp <= 253_402_300_799_999 else { return nil }
    return Date(timeIntervalSince1970: Double(timestamp) / 1000)
}
private struct RoamPassportTrackView: View {
    let track: [RoamHistoryPoint]
    let places: [RoamHistoryPoint]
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
                        Circle().fill(.orange).overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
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
                        Circle().fill(CYColor.brand).overlay(Circle().strokeBorder(.white, lineWidth: 2))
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
                if sketch.track.isEmpty { Text("roam.experience.noTrack").cyText(.meta) }
                else {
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
                .accessibilityLabel(Text(sketch.track.isEmpty ? "roam.experience.noTrack" : "roam.experience.routeSketch"))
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
