import CoreLocation
import SwiftUI
import UIKit

/// Mount inside a NavigationStack. Identity resets clear drafts, private results, navigation and tasks.
@MainActor struct RoamExperienceHubView: View {
    let reader: any RoamExperienceReading
    var albumMetadataReader: RoamAlbumMetadataReader? = nil
    var tileMemoryReader: RoamTileMemoryReader? = nil
    var sessionFactReader: RoamSessionFactReader? = nil
    var stampDestination: (() -> AnyView)? = nil
    var liveDestination: (() -> AnyView)? = nil
    /// Passed into 漫游记录, where 那年今日 / 月度回顾 / 导出 live. Not rows on this hub.
    var toolsReader: (any RoamPassportToolsReading)? = nil
    /// 探索目标. Also passed into 漫游记录 for 导出. nil keeps 探索目标 on its not-configured page.
    var privateToolsReader: (any RoamPrivateToolsServing)? = nil
    /// Host's existing topic detail for an anniversary card's current route; nil = honestly unavailable.
    var anniversaryRouteDestination: ((String) -> AnyView)? = nil
    var body: some View {
        RoamExperienceMenu(reader: reader, albumMetadataReader: albumMetadataReader, tileMemoryReader: tileMemoryReader, sessionFactReader: sessionFactReader, stampDestination: stampDestination, liveDestination: liveDestination, toolsReader: toolsReader, privateToolsReader: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination).id(reader.identity)
    }
}
@MainActor private struct RoamExperienceMenu: View {
    let reader: any RoamExperienceReading
    let albumMetadataReader: RoamAlbumMetadataReader?
    let tileMemoryReader: RoamTileMemoryReader?
    let sessionFactReader: RoamSessionFactReader?
    let stampDestination: (() -> AnyView)?
    let liveDestination: (() -> AnyView)?
    let toolsReader: (any RoamPassportToolsReading)?
    let privateToolsReader: (any RoamPrivateToolsServing)?
    let anniversaryRouteDestination: ((String) -> AnyView)?
    @State private var passport = RoamPassportOverviewState()
    @Environment(\.playerGapService) private var gapService
    /// One open official event, from the existing gap service. Nil opens the task list.
    @State private var activeOfficial: OfficialRoamActiveCard?
    /// Same flag as 设置 · 附近的人位置分享. Off is the product default.
    @State private var presenceOn = false
    @State private var showSettingsFromRunners = false
    @State private var runnerToast: LocalizedStringKey?
    var body: some View {
        let _ = (tileMemoryReader, sessionFactReader)
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "figure.walk.circle.fill").font(.largeTitle).imageScale(.large).foregroundStyle(CYColor.textPrimary).accessibilityHidden(true)
                    Text("roam.experience.subtitle").cyText(.dataXL).foregroundStyle(CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    RoamExperienceNotice(offline: reader.isOfflineExample)
                }
                .padding(CYSpacing.lg).frame(maxWidth: .infinity, alignment: .leading)
                // native-r3-b: system secondary background (light + dark) instead of the decorative indigo gradient + edge.
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                .padding(.vertical, 4)
            }
            RoamPassportOverviewView(phase: passport.phase(reader: reader), retry: { passport.load(reader: reader) },
                                     officialEventDestination: { [reader] in AnyView(RoamActiveOfficialEventDestination(roamReader: reader, eventID: $0)) })
            // pages/roam/index de13d8e3: tiles, then the always-on play cards, then the three drawer rows.
            // 官方路线 is not listed: this hub has no preset route list to read.
            Section {
                NavigationLink { RoamHistoryView(reader: reader, liveDestination: liveDestination, toolsReader: toolsReader, privateToolsReader: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination) } label: { CYListRow("roam.experience.history", trailing: .none) { CYRowIcon(systemImage: "clock.arrow.circlepath") } }
                    .accessibilityIdentifier("roam.experience.history.open")
                NavigationLink {
                    if let albumMetadataReader { RoamAlbumMetadataDestination(reader: albumMetadataReader, stampDestination: stampDestination).id(albumMetadataReader.scope) }
                    else { RoamStampAlbumView(reader: reader, stampDestination: stampDestination) }
                } label: { CYListRow("roam.experience.album", trailing: .none) { CYRowIcon(systemImage: "rectangle.stack") } }
                    .accessibilityIdentifier("roam.experience.album.open")
                NavigationLink { RoamExplorationGoalsView(tools: privateToolsReader) } label: { CYListRow("roam.goals.title", trailing: .none) { CYRowIcon(systemImage: "flag") } }
                    .accessibilityIdentifier("roam.goals.open")
                NavigationLink {
                    RoamActiveOfficialEventDestination(roamReader: reader, eventID: activeOfficial?.count == 1 ? activeOfficial?.eventID : nil)
                } label: {
                    CYListRow("roam.w208.passport.play.event", meta: "roam.w208.passport.play.event.sub", trailing: .none) { CYRowIcon(systemImage: "calendar") }
                }
                .accessibilityIdentifier("roam.home.passport.play.event")
                NavigationLink { SessionRoamNearbyTeamsView() } label: {
                    CYListRow("roam.w208.passport.play.discover", meta: "roam.w208.passport.play.discover.sub", trailing: .none) { CYRowIcon(systemImage: "storefront") }
                }
                .accessibilityIdentifier("roam.home.passport.play.discover")
                Button {
                    if presenceOn { runnerToast = "roamTools.runners.empty" }
                    else { showSettingsFromRunners = true }
                } label: {
                    CYListRow("roamTools.runners.section", trailing: .chevron) { CYRowIcon(systemImage: "person.2") }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("roamTools.more.runners")
                NavigationLink { RoamPreflightRulesView() } label: { CYListRow("roamTools.more.howto", trailing: .none) { CYRowIcon(systemImage: "info.circle") } }
                    .accessibilityIdentifier("roam.preflightRules.open")
                NavigationLink { RoamHubSettingsView(presenceOn: $presenceOn) } label: { CYListRow("roamTools.more.settings", trailing: .none) { CYRowIcon(systemImage: "gearshape") } }
                    .accessibilityIdentifier("roamTools.more.settings")
            }
        }.cyGroupedSurface().cyPageTitle("roam.experience.title")
            .navigationDestination(isPresented: $showSettingsFromRunners) { RoamHubSettingsView(presenceOn: $presenceOn) }
            .cyToast(message: $runnerToast)
            .task { activeOfficial = await gapService?.activeOfficialForRoam() }
            .onAppear { passport.load(reader: reader) }
            .onChange(of: RoamPassportReadOwner(reader: reader)) { _, _ in passport.load(reader: reader) }
            .refreshable {
                passport.load(reader: reader)
                activeOfficial = await gapService?.activeOfficialForRoam()
            }
            .onDisappear { passport.invalidate() }
            // Hosted lookups list this hub's row ids but not the screen id below; the passport and history screens, which
            // carry a hosted probe in their background, do expose theirs. Same probe, no action.
            .background { RoamHostedAccessibilityGroup(items: [RoamHostedAccessibilityItem(identifier: "roam.experience.hub")]) }
            // A screen-level identifier is only exposed when the screen is an accessibility container (iOS 27 SwiftUI drops
            // it otherwise); `.contain` keeps every child element as it was.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("roam.experience.hub")
    }
}

/// Drawer 设置, in the live roam-settings order. Local map preferences write the same stores as the in-roam sheet.
/// 附近的人位置分享 and 清空本机缓存 use the roam session environment when the host provides it.
@MainActor private struct RoamHubSettingsView: View {
    @Binding var presenceOn: Bool
    @AppStorage(RoamFogPreference.storageKey) private var fogOff = false
    @AppStorage(FreeMapKind.storageKey) private var mapKindRaw = FreeMapKind.black.rawValue
    @AppStorage(PlayReducedMotionPreference.storageKey) private var reduceMotionStored = false
    @Environment(\.roamPresenceVisibility) private var presenceVisibility
    @Environment(\.roamClearLocal) private var clearLocal
    @Environment(\.socialRoamCapabilities) private var capabilities
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var locationStatus: CLAuthorizationStatus = .notDetermined
    @State private var presenceSubmitting = false
    @State private var presenceFailed = false
    @State private var presenceConsentShown = false
    @State private var clearAsk = false
    @State private var clearResult: LocalizedStringKey?

    var body: some View {
        List {
            Section {
                Toggle("roamTools.fog", isOn: Binding(
                    get: { !fogOff },
                    set: { fogOff = RoamFogPreference.setFogOff(!$0, in: .standard) }
                ))
                .accessibilityIdentifier("roamTools.fog")
                Picker("roamTools.mapStyle", selection: Binding(
                    get: { FreeMapKind(rawValue: mapKindRaw) ?? .black },
                    set: { kind in
                        _ = FreeMapKind.save(kind, in: .standard)
                        mapKindRaw = kind.rawValue
                    }
                )) {
                    ForEach(FreeMapKind.allCases, id: \.self) { kind in
                        Text(verbatim: kind.label).tag(kind)
                    }
                }
                .accessibilityIdentifier("roamTools.mapKind")
                Toggle("roamTools.reduceMotion", isOn: Binding(
                    get: { reduceMotionStored },
                    set: { on in
                        PlayReducedMotionPreference.set(on, in: .standard)
                        reduceMotionStored = on
                    }
                ))
                .accessibilityIdentifier("roamTools.reduceMotion")
                Toggle(isOn: Binding(get: { presenceOn }, set: { on in
                    if on { presenceConsentShown = true } else { Task { await submitPresence(false) } }
                })) {
                    Text(presenceSubmitting ? LocalizedStringKey("roamTools.presence.updating") : LocalizedStringKey("roamTools.presence.title"))
                }
                .disabled(presenceSubmitting)
                .accessibilityIdentifier("roamTools.presence")
                if presenceFailed {
                    Text("roamTools.presence.failed").cyText(.meta).foregroundStyle(CYColor.dangerText)
                }
            }
            Section {
                locationRow("roamTools.location.permission", on: locationAllowed, identifier: "roamTools.location.permission")
                locationRow("roamTools.location.background", on: locationStatus == .authorizedAlways, identifier: "roamTools.location.background")
                locationRow("roamTools.location.arrival", on: locationAllowed, identifier: "roamTools.location.arrival")
            }
            Section {
                Button("roamTools.clearCache", role: .destructive) { clearAsk = true }
                    .accessibilityIdentifier("roamTools.clearCache")
                if let clearResult {
                    Text(clearResult).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
            }
        }
        .cyGroupedSurface()
        .navigationTitle(Text("roamTools.more.settings"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reduceMotionStored = PlayReducedMotionPreference.isEnabled(in: .standard)
            locationStatus = CLLocationManager().authorizationStatus
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { locationStatus = CLLocationManager().authorizationStatus }
        }
        .cySheet(isPresented: $presenceConsentShown) {
            CYSheet("roamTools.presence.consentTitle", onClose: { presenceConsentShown = false }) {
                Text("roamTools.presence.disclosure")
                    .cyText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } footer: {
                VStack(spacing: CYDS.Space.x2) {
                    Button("roamTools.presence.agree") {
                        presenceConsentShown = false
                        Task { await submitPresence(true) }
                    }
                    .buttonStyle(.cy(.primary, .l))
                    Button("roamTools.presence.notNow") { presenceConsentShown = false }
                        .buttonStyle(.cy(.secondary, .l))
                }
            }
        }
        .cySheet(isPresented: $clearAsk) {
            CYSheet("roamTools.clearCache.confirmTitle", onClose: { clearAsk = false }) {
                Text("roamTools.clearCache.confirmMessage")
                    .cyText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } footer: {
                VStack(spacing: CYDS.Space.x2) {
                    Button("roamTools.clearCache.confirmAction") {
                        clearAsk = false
                        Task { await confirmClear() }
                    }
                    .buttonStyle(.cy(.destructive, .l))
                    Button("roamTools.clearCache.keep") { clearAsk = false }
                        .buttonStyle(.cy(.secondary, .l))
                }
            }
        }
        .accessibilityIdentifier("roamTools.more.settings.screen")
    }

    private var locationAllowed: Bool {
        locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
    }

    private func locationRow(_ title: LocalizedStringKey, on: Bool, identifier: String) -> some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        } label: {
            LabeledContent(title) {
                Text(on ? LocalizedStringKey("roamTools.value.on") : LocalizedStringKey("roamTools.value.off"))
            }
        }
        .foregroundStyle(CYColor.textPrimary)
        .accessibilityIdentifier(identifier)
    }

    private func submitPresence(_ visible: Bool) async {
        guard !presenceSubmitting else { return }
        presenceSubmitting = true
        presenceFailed = false
        let saved: Bool?
        if let presenceVisibility { saved = await presenceVisibility(nil, visible) } else { saved = nil }
        presenceSubmitting = false
        if let saved {
            presenceOn = saved
        } else {
            presenceFailed = true
        }
    }

    /// Same order as the in-roam sheet: mark a pending revoke, wipe local history, then revoke shared links.
    private func confirmClear() async {
        guard let clearLocal else { clearResult = "roamTools.clearCache.failed"; return }
        if let capabilities { RoamShareRevokePending.mark(true, accountID: capabilities.accountID) }
        guard clearLocal() else { clearResult = "roamTools.clearCache.failed"; return }
        guard let capabilities else { clearResult = "roamTools.clearCache.done"; return }
        let revoked = await RoamPlayerExtrasService(client: capabilities.client).revokeShareSnapshots()
        if revoked { RoamShareRevokePending.mark(false, accountID: capabilities.accountID) }
        clearResult = revoked ? "roamTools.clearCache.done" : "roamTools.clearCache.revokeLater"
    }
}

@MainActor struct RoamLivePreparationView: View {
    let reader: any RoamExperienceReading
    var body: some View { RoamTileMemoryView(reader: reader, showsLiveUnavailable: true) }
}
/// Always reachable independently of live GPS/presence capability. No reads until requested.
@MainActor struct RoamTileMemoryView: View {
    let reader: any RoamExperienceReading
    var showsLiveUnavailable = false
    /// Captured at init, so a revoked/reissued grant on the same reader instance is a changed view input. Computed in
    /// `body` only, SwiftUI skipped the body (same reader reference) and kept the stale disabled page alive.
    private let owner: RoamTileMemoryPageOwner
    init(reader: any RoamExperienceReading, showsLiveUnavailable: Bool = false) {
        self.reader = reader; self.showsLiveUnavailable = showsLiveUnavailable; owner = .init(reader: reader)
    }
    var body: some View {
        RoamTileMemoryContent(reader: reader, showsLiveUnavailable: showsLiveUnavailable)
            .id(owner)
    }
}
/// This owner describes only the existing read capability, never location/reveal authority.
struct RoamTileMemoryPageOwner: Equatable, Hashable {
    let readerID: ObjectIdentifier
    let identity: RoamExperienceIdentity?
    let scope: UUID?
    let configured: Bool
    @MainActor init(reader: any RoamExperienceReading) {
        readerID = ObjectIdentifier(reader); identity = reader.identity
        scope = (reader as? RoamTileMemoryReader)?.scope; configured = reader.isConfigured
    }
}

/// A rendered read intent is consumed once. The original pager still owns its cursor and errors.
@MainActor final class RoamTileMemoryPresentation: ObservableObject {
    let reader: any RoamExperienceReading
    let pager: RoamTileMemoryPager
    private let owner: RoamTileMemoryPageOwner
    @Published private var revision = 0
    @Published private(set) var loading = false
    private var mounted = false
    private var foreground = false
    private var operation = UUID()
    private var work: Task<Void, Never>?
    var isVisible: Bool { mounted && foreground && owner == RoamTileMemoryPageOwner(reader: reader) }
    init(reader: any RoamExperienceReading) {
        self.reader = reader; owner = .init(reader: reader); pager = .init(reader: reader)
    }
    func appear(foreground: Bool) {
        mounted = true; self.foreground = foreground; retire()
    }
    func disappear() { mounted = false; retire() }
    func setForeground(_ value: Bool) {
        guard foreground != value else { return }
        foreground = value; retire()
        // Returning only offers a new explicit read. It never dispatches a request.
    }
    private func retire() {
        operation = UUID(); work?.cancel(); work = nil
        pager.reset(); loading = false; revision &+= 1
    }
    private func accepts(_ offered: UUID) -> Bool {
        isVisible && operation == offered && !Task.isCancelled && reader.identity != nil && reader.isConfigured
    }
    func readAction() -> () -> Void {
        let offered = operation
        return { [weak self] in
            guard let self, self.accepts(offered), !self.loading, self.pager.hasMore else { return }
            self.operation = UUID(); let issued = self.operation
            self.loading = true
            self.work = Task { [weak self] in
                guard let self else { return }
                await self.read(issued: issued)
            }
        }
    }
    func refreshAction() -> () async -> Void {
        let offered = operation
        return { [weak self] in
            guard let self, self.accepts(offered) else { return }
            self.retire(); let issued = self.operation
            self.loading = true
            await self.read(issued: issued)
        }
    }
    private func read(issued: UUID) async {
        guard operation == issued else { return }
        guard accepts(issued) else { retire(); return }
        await pager.loadNext()
        guard operation == issued else { return }
        guard accepts(issued) else { retire(); return }
        loading = false; work = nil; operation = UUID(); revision &+= 1
    }
}

@MainActor private struct RoamTileMemoryContent: View {
    let reader: any RoamExperienceReading
    let showsLiveUnavailable: Bool
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var presentation: RoamTileMemoryPresentation
    init(reader: any RoamExperienceReading, showsLiveUnavailable: Bool) {
        self.reader = reader; self.showsLiveUnavailable = showsLiveUnavailable
        _presentation = StateObject(wrappedValue: RoamTileMemoryPresentation(reader: reader))
    }
    private var pager: RoamTileMemoryPager { presentation.pager }
    var body: some View {
        let read = presentation.readAction(), refresh = presentation.refreshAction()
        List {
            Section {
                RoamExperienceNotice(offline: reader.isOfflineExample)
                if showsLiveUnavailable {
                    CYEmptyState(systemImage: "location.slash", "roam.experience.liveUnavailable", detail: "roam.experience.liveHint")
                }
            }
            Section("roam.experience.tileMemory") {
                if presentation.isVisible {
                if pager.loaded {
                    LabeledContent("roam.experience.loadedTiles", value: String(pager.tiles.count))
                        .accessibilityIdentifier("roam.experience.tiles.loaded")
                    Text(pager.hasMore ? "roam.experience.tilePartial" : "roam.experience.tileComplete").font(.caption).foregroundStyle(.secondary)
                }
                if let error = pager.error {
                    if CollectionReadAccess(error) == .denied {
                        Label("roam.w208.entry.denied", systemImage: "lock")
                            .accessibilityIdentifier("roam.experience.tiles.denied")
                    } else { RoamExperienceIssue(error: error, retry: read) }
                }
                if presentation.loading { CYSkeleton(label: "roam.loading") }
                if !presentation.loading && pager.hasMore {
                    CYPillButton(pager.loaded ? "roam.experience.loadMore" : "roam.experience.readTiles", style: .secondary, action: read)
                        .listRowBackground(Color.clear)
                        .disabled(reader.identity == nil || !reader.isConfigured)
                        .accessibilityIdentifier("roam.experience.tiles.load")
                }
                if reader.identity == nil { RoamExperienceIssue(error: APIError.unauthorized) }
                else if !reader.isConfigured { Text("roam.notConfigured") }
                } else { CYSkeleton(label: "roam.loading") }
            }
        }.cyGroupedSurface().navigationTitle(showsLiveUnavailable ? "roam.experience.live" : "roam.experience.tileMemory").navigationBarTitleDisplayMode(.inline)
            .refreshable { await refresh() }
            .onAppear { presentation.appear(foreground: scenePhase != .background) }
            .onChange(of: scenePhase) { _, phase in
                guard phase != .inactive else { return }
                presentation.setForeground(phase == .active)
            }
            .onDisappear { presentation.disappear() }
            // iOS 27.2 does not surface the container identifier below on a List, so hosted lookups could not tell
            // whether this page was still mounted. The hosted probe lives exactly as long as this content.
            .background {
                RoamHostedAccessibilityGroup(items: [
                    RoamHostedAccessibilityItem(identifier: showsLiveUnavailable ? "roam.experience.live" : "roam.experience.tileMemory")
                ])
            }
            // Same as the hub (73a06a74f): iOS 27 only exposes a screen-level identifier on an accessibility container.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(showsLiveUnavailable ? "roam.experience.live" : "roam.experience.tileMemory")
    }
}
