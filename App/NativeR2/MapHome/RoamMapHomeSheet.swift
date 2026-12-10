import SwiftUI
import MapKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The map home's bottom panel content: search, 漫游 actions, the 附近 list and the cards pushed over it.
@MainActor struct RoamMapHomeSheet: View {
    @Bindable var model: RoamMapHomeModel
    let dependencies: RoamMapHomeDependencies

    var body: some View {
        NavigationStack(path: $model.path) {
            RoamMapHomeSheetRoot(model: model, dependencies: dependencies)
                .navigationDestination(for: RoamMapHomeRoute.self) { route in
                    destination(route)
                }
        }
        .cyFullScreenCover(isPresented: $model.showsLive) {
            NavigationStack {
                if let live = dependencies.liveDestination {
                    // MP P-32 live strip: the same entry read (activity cards + nearby teams) rides into the live map.
                    live()
                        .environment(\.roamLiveCards, RoamLiveCardsFeed(cards: model.cards(reader: dependencies.entryReader), teams: model.teams,
                                                                        event: dependencies.eventDestination, team: dependencies.nearbyTeamDestination))
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("action.close") { model.showsLive = false }
                                    .accessibilityIdentifier("roam.mapHome.live.close")
                            }
                        }
                }
            }
        }
        .cyFullScreenCover(isPresented: $model.showsCityBoard) {
            if let board = dependencies.cityBoardDestination {
                board()
                    .overlay(alignment: .topTrailing) {
                        Button { model.showsCityBoard = false } label: {
                            Text("action.close")
                        }
                        .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                        .padding()
                        .accessibilityIdentifier("roam.mapHome.cityBoard.close")
                    }
            }
        }
        .cySheet(isPresented: $model.showsPassport) {
            dependencies.passportDestination?()
                .presentationDragIndicator(.visible)
        }
    }

    private func pin(_ id: String) -> RoamMapHomePin? {
        let center = (dependencies.entryReader?.searchArea ?? dependencies.roamReader.searchArea)?.coordinate
        return model.allPins(reader: dependencies.entryReader, center: center).first { $0.id == id }
    }

    @ViewBuilder private func destination(_ route: RoamMapHomeRoute) -> some View {
        switch route {
        case .pin(let id):
            if let pin = pin(id) {
                RoamMapHomePlaceCard(pin: pin, model: model, dependencies: dependencies)
            } else {
                ContentUnavailableView("nativeR2.mapHome.card.gone", systemImage: "mappin.slash")
            }
        case .placeDetail(let id):
            if let item = pin(id)?.roamItem, let make = dependencies.placeDetailDestination {
                make(item)
            } else {
                ContentUnavailableView("nativeR2.mapHome.card.gone", systemImage: "mappin.slash")
            }
        case .event(let target):
            if let make = dependencies.eventDestination {
                make(target)
            } else {
                ContentUnavailableView("nativeR2.mapHome.card.gone", systemImage: "calendar.badge.exclamationmark")
            }
        case .officialRoutes:
            if let reader = dependencies.officialRouteReader {
                RoamMapHomeRoutesList(reader: reader, model: model,
                                      xmas: dependencies.xmasTopicDestination == nil ? nil
                                          : .init(account: dependencies.xmasAccount, isLive: dependencies.xmasHuntLive))
            }
        case .officialRoute(let id):
            if let reader = dependencies.officialRouteReader {
                RoamMapHomeRouteCard(reader: reader, routeID: id, model: model)
            }
        case .xmasHunt:
            if let make = dependencies.xmasTopicDestination {
                XmasHuntHomeView(account: dependencies.xmasAccount, topicDestination: make)
            }
        case .xmasTopic(let id):
            dependencies.xmasTopicDestination?(id)
        case .nearbyTeams:
            dependencies.nearbyTeamsDestination?()
        case .myTeams:
            dependencies.myTeamsDestination?()
        case .team(let teamID):
            dependencies.nearbyTeamDestination?(teamID)
        }
    }
}

/// The sheet's root list (Maps home sheet). Peek shows the search field only.
@MainActor private struct RoamMapHomeSheetRoot: View {
    @Bindable var model: RoamMapHomeModel
    let dependencies: RoamMapHomeDependencies
    @State private var location: RoamLocationSettingsSnapshot?
    /// MP `_entryLocating` / the 开启定位 fail branch: one locate at a time; a non-denied failure shows a retry line.
    @State private var locating = false
    @State private var locateFailed = false
    /// MP `unfinishedRoam` / `recoveryError`: the same local journal read the roam browser's 走起 tab uses.
    @State private var recoveryEntry = RoamHomeRecoveryEntry()
    /// MP `entryStripTab` ('near' | 'city'): the entry-peek tabs 附近活动 / 本城推荐.
    @State private var showsCityTab = false
    /// MP `onEntryCityPlaceTap` toast when the card's seeded place is not in the loaded read.
    @State private var cityOpenFailed = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private var recoveryBanner: RoamHomeRecoveryBanner? { recoveryEntry.banner(reader: dependencies.experienceReader) }
    private var hasLiveDestination: Bool { dependencies.liveDestination != nil }

    private var area: RoamSearchArea? { dependencies.entryReader?.searchArea ?? dependencies.roamReader.searchArea }
    private var entryState: RoamEntryPeekState? { dependencies.entryReader.map { model.entry.visibleState(reader: $0) } }
    private var pins: [RoamMapHomePin] {
        let rows = model.listPins(from: model.allPins(reader: dependencies.entryReader, center: area?.coordinate))
        // MP 附近活动 strip lists the entry read's activities and places; teams live on the nearby page (ticket NO.02).
        guard model.category == .all else { return rows }
        return rows.filter { $0.category == .activities || $0.category == .places }
    }
    private var isSearching: Bool { !model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var isPeeking: Bool { model.detent == RoamMapHomeModel.peek && !model.searchActive }
    private var locationDenied: Bool {
        guard let location else { return false }
        return !location.servicesEnabled || location.authorization == .denied || location.authorization == .restricted
    }
    private var isLoading: Bool {
        entryState == .loading || model.placesPhase == .loading || (model.category == .routes && model.stopsPhase == .loading)
    }
    private var readFailed: Bool {
        entryState == .failed || model.placesPhase == .failed || (model.category == .routes && model.stopsPhase == .failed)
    }

    var body: some View {
        Group {
            if isPeeking {
                peekTray
            } else {
                expandedList
            }
        }
        .task { await syncLocation(automatic: true) }
        .onAppear {
            recoveryEntry.appear(reader: dependencies.experienceReader, foreground: scenePhase == .active, hasDestination: hasLiveDestination)
        }
        .onDisappear { recoveryEntry.disappear() }
        .onChange(of: scenePhase) { _, phase in
            recoveryEntry.setForeground(phase == .active, reader: dependencies.experienceReader, hasDestination: hasLiveDestination)
            // MP `_syncRoamPermission` on onShow: back from Settings, re-read the status (and locate if now allowed).
            if phase == .active { Task { await syncLocation(automatic: true) } }
        }
        // Closing the live cover can finish or leave a walk: re-read so 继续漫游 / 走起 is current.
        .onChange(of: model.showsLive) { _, showing in
            if !showing { recoveryEntry.reload(reader: dependencies.experienceReader, hasDestination: hasLiveDestination) }
        }
        .accessibilityIdentifier("roam.mapHome.sheet")
    }

    /// MP `pages/roam/index.wxml:37-50` (`entry-peek`): `附近活动` header + horizontal scrollable row of rich cover cards.
    private var peekTray: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack {
                Text("roam.w208.entry.title")
                    .cyText(.sectionTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x1)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("city.roam.nearby")

            if !pins.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: CYDS.Space.x3) {
                        ForEach(pins) { pin in
                            RoamMapHomePeekCard(pin: pin) {
                                model.selectedPinID = pin.id
                            }
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                .frame(height: RoamMapHomePeekCard.height)
            } else if isLoading {
                CYSkeleton(variant: .row, label: "nativeR2.mapHome.loading")
                    .padding(.horizontal, CYDS.Space.pageX)
            } else if readFailed {
                Button { model.reloadGeneration += 1 } label: {
                    VStack(spacing: CYDS.Space.x1) {
                        Text("nativeR2.mapHome.nearby.failed")
                            .cyText(.body, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text)
                        Text("action.retry")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: RoamMapHomePeekCard.height)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("roam.home.peek.refresh")
            } else if area == nil {
                Button { model.detent = .medium } label: {
                    VStack(spacing: CYDS.Space.x1) {
                        Text(locationDenied ? "nativeR2.mapHome.location.denied" : "nativeR2.mapHome.location.prime.title")
                            .cyText(.body, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(locationDenied ? "nativeR2.mapHome.location.openSettings" : "nativeR2.city.enableLocation")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: RoamMapHomePeekCard.height)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CYDS.Space.pageX)
            } else {
                VStack(spacing: CYDS.Space.x1) {
                    Text("roam.w208.entry.empty")
                        .cyText(.body, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text)
                    Text("nativeR2.mapHome.empty.moveMap")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .frame(maxWidth: .infinity)
                .frame(height: RoamMapHomePeekCard.height)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .padding(.horizontal, CYDS.Space.pageX)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CYDS.Tone.bg)
    }

    private var expandedList: some View {
        List {
            if isSearching {
                searchSections
            } else {
                // MP pages/roam/index order: location permission (需要定位才能开始漫游 · 去设置) and the
                // 上次漫游需要确认 card sit above the intro tickets; then the tickets; then 附近活动.
                if area == nil {
                    if locationDenied { locationSection } else { areaSection }
                }
                recoverySection
                roamSection
                nearbySection
                moreSection
            }
        }
        .listStyle(.insetGrouped)
        // mp-nav r3 (OWNER RULE 2): the 漫游 tab root carries the same large top-left title as the other four roots.
        .cyRootHeader(.roam)
        .searchable(text: $model.query, isPresented: $model.searchActive,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text("nativeR2.mapHome.search.prompt"))
        .onChange(of: model.searchActive) { _, active in
            if active { model.detent = .large }
            else if model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && model.path.isEmpty {
                model.detent = RoamMapHomeModel.peek
            }
        }
        // P-037: submit searches the map's area and drops the results as pins on the home map (Maps' search).
        .onSubmit(of: .search) { submitSearch() }
        .onChange(of: model.query) { _, text in
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { model.clearSearch() }
        }
        .onChange(of: model.searchPhase) { _, phase in announceSearch(phase) }
        .refreshable { model.reloadGeneration += 1 }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { mapMenu }
        }
    }

    // MARK: Sections

    /// MP entry-peek 开启定位 (`enableEntryLocation`), shown on the first roam open and never at launch. P40 priming
    /// when this host can locate: symbol + a title naming the gain, one sentence of what appears, a privacy line, one
    /// `.borderedProminent` 开启定位 and the quiet 选择搜索区域 as the honest "not now". Hosts that cannot locate keep
    /// the plain 先选择漫游区域 state with the area picker as the action.
    private var canLocate: Bool { dependencies.locateArea != nil }

    @ViewBuilder private var areaSection: some View {
        Section {
            ContentUnavailableView {
                if canLocate {
                    Label("nativeR2.mapHome.location.prime.title", systemImage: "location.circle")
                } else {
                    Label("nativeR2.mapHome.area.required", systemImage: "mappin.and.ellipse")
                }
            } description: {
                if canLocate {
                    VStack(spacing: CYSpacing.sm) {
                        Text("nativeR2.mapHome.location.prime.detail")
                        Label("nativeR2.mapHome.location.privacy", systemImage: "lock.fill")
                            .font(.footnote)
                            .accessibilityIdentifier("roam.mapHome.locate.privacy")
                    }
                } else {
                    Text("nativeR2.mapHome.area.required.detail")
                }
            } actions: { CYStateActions {
                if canLocate {
                    Button { Task { await locate(automatic: false) } } label: {
                        CYBusyLabel(busy: locating) { Text("nativeR2.city.enableLocation") }
                    }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .disabled(locating)
                    .accessibilityIdentifier("roam.mapHome.locate")
                }
                if let onChooseArea = dependencies.onChooseArea {
                    if canLocate {
                        Button("roam.area.title", action: onChooseArea)
                            .buttonStyle(.cy(.text, .l, fullWidth: false))
                            .accessibilityIdentifier("roam.mapHome.area")
                    } else {
                        Button("roam.area.title", action: onChooseArea)
                            .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                            .accessibilityIdentifier("roam.mapHome.area")
                    }
                }
            } }
            if locateFailed {
                Text("nearby.locationFailed")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("roam.mapHome.locate.failed")
            }
        }
    }

    /// MP `goStart`: a guest signs in first (登录后继续) and the walk starts after sign-in; 暂不登录 leaves the page as is.
    private func startRoam() {
        let model = model
        if let gate = dependencies.signInToStart { gate { model.showsLive = true } } else { model.showsLive = true }
    }

    /// MP `_syncRoamPermission`: read the system status; when location is already allowed and no area is set yet,
    /// locate silently (MP `enableEntryLocation(true)`: no prompt, no error on failure).
    private func syncLocation(automatic: Bool) async {
        guard let settings = dependencies.locationSettings else { return }
        location = try? await settings.readStatus()
        guard area == nil, let status = location, status.servicesEnabled,
              status.authorization == .whenInUse || status.authorization == .always else { return }
        await locate(automatic: automatic)
    }

    /// MP `enableEntryLocation`: one fix becomes the search area; the map recentres and the entry read reloads
    /// through the area change. A tap that fails shows 没有取到定位，请重试; denied re-reads the status so the
    /// 需要定位 · 去设置 section replaces this one.
    private func locate(automatic: Bool) async {
        guard let locateArea = dependencies.locateArea, !locating else { return }
        locating = true
        defer { locating = false }
        do {
            _ = try await locateArea()
            locateFailed = false
        } catch is CancellationError {
            return
        } catch {
            if let settings = dependencies.locationSettings { location = try? await settings.readStatus() }
            if !automatic && !locationDenied { locateFailed = true }
        }
    }

    /// MP `cy-state-shell kind="no-permission"`: 需要定位才能开始漫游 + 去设置, at the top of the page.
    @ViewBuilder private var locationSection: some View {
        Section {
            ContentUnavailableView {
                Label("nativeR2.mapHome.location.denied", systemImage: "location.slash")
            } description: {
                Text("nativeR2.mapHome.location.privacy")
            } actions: { CYStateActions {
                if let settings = dependencies.locationSettings {
                    Button("nativeR2.mapHome.location.openSettings") { Task { _ = await settings.openAppSettings() } }
                        .buttonStyle(.cy(.primary, .l, fullWidth: false))
                        .accessibilityIdentifier("roam.mapHome.location.openSettings")
                }
                if let onChooseArea = dependencies.onChooseArea {
                    Button("roam.area.title", action: onChooseArea)
                        .accessibilityIdentifier("roam.mapHome.area")
                }
            } }
        }
    }

    /// MP `cy-error` 上次漫游需要确认 · 确认漫游记录 (`recoverRoam`), above the tickets.
    @ViewBuilder private var recoverySection: some View {
        if recoveryBanner == .needsCheck, let reader = dependencies.experienceReader {
            Section {
                Label(LocalizedStringKey(RoamHomeRecoveryBanner.needsCheck.titleKey), systemImage: "exclamationmark.circle")
                    .accessibilityIdentifier(RoamHomeRecoveryBanner.needsCheck.accessibilityID)
                NavigationLink { RoamRecoveryView(reader: reader) } label: { Text("roam.w208.recovery.check") }
                    .accessibilityIdentifier("roam.home.recovery.check")
            }
        }
    }

    /// The 开始漫游 tickets this host can open; a host with none shows no empty 开始漫游 header (sweep 11-28 22:13).
    private var hasRoamTickets: Bool {
        dependencies.liveDestination != nil || dependencies.nearbyTeamsDestination != nil || dependencies.myTeamsDestination != nil
    }

    @ViewBuilder private var roamSection: some View {
        if hasRoamTickets { roamTickets }
    }

    @ViewBuilder private var roamTickets: some View {
        Section {
            if dependencies.liveDestination != nil {
                // MP ticket NO.01: 继续漫游 when a walk is unfinished, else 开始漫游. No sub line: the MP removed
                // 走到哪，雾散到哪 (round11-g2 F9, `introCards[0].sub: ''`).
                let resumes = recoveryBanner == .recovered
                LabeledContent {
                    // v3 §5: one solid white primary per screen — while the location / area card above is shown
                    // (area == nil) its button is the primary and 开始漫游 steps down to secondary.
                    Button("nativeR2.mapHome.start.action", action: startRoam)
                        .buttonStyle(.cy(area == nil ? .secondary : .primary, .l, fullWidth: false))
                        .accessibilityIdentifier("roam.go")
                } label: {
                    Label {
                        Text(LocalizedStringKey(resumes ? "roam.w208.recovery.continue" : "nativeR2.mapHome.start"))
                    } icon: {
                        Image(systemName: "figure.walk")
                    }
                }
            }
            if dependencies.nearbyTeamsDestination != nil {
                // MP ticket NO.02 (`openNearbyMap`): 打开地图 · 寻找组队 → subpackageRoam/nearby, with the live line
                // 附近 N 支队伍在组队 (`introTeamsLive`) only from a team read that returned rows. The native-only
                // 找队伍 filter row is gone: MP has three tickets, and the nearby page is where teams are found.
                Button { model.push(.nearbyTeams) } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("roam.w208.intro.map")
                            Text("roam.w208.intro.map.sub").font(.footnote).foregroundStyle(.secondary)
                            if !model.teams.isEmpty {
                                Text("roam.w208.intro.live \(model.teams.count)")
                                    .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                                    .accessibilityIdentifier("roam.home.intro.live")
                            }
                        }
                    } icon: {
                        Image(systemName: "map")
                    }
                }
                .accessibilityIdentifier("roam.home.intro.map")
            }
            if dependencies.myTeamsDestination != nil {
                // MP ticket NO.03: 我的队伍, no sub line (MP `introCards[2].sub: ''`; F9 dropped 已加入 · 申请中).
                Button { model.push(.myTeams) } label: {
                    Label {
                        Text("nativeR2.mapHome.myTeams")
                    } icon: {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                    }
                }
                .accessibilityIdentifier("roam.mapHome.myTeams")
            }
        } header: {
            // MP `introTabs[0]` 开始漫游: the tickets group is named after the MP tab, not the 漫游 title it sits under.
            Text("nativeR2.mapHome.section.roam")
        }
    }

    @ViewBuilder private var nearbySection: some View {
        Section {
            if showsCityTab, let strip = cityStrip {
                // MP entry-peek city tab: the 本城推荐 cards (cy-roam-city-strip), same cards as the roam browser.
                RoamCityGuideCards(strip: strip, places: model.places, onOpen: openCityPlace)
                    .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                if cityOpenFailed {
                    Label("roam.cityGuide.openFailed", systemImage: "exclamationmark.triangle")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                nearbyRows
            }
        } header: {
            // MP entry-peek head: 附近活动 tab, then the 本城推荐 / `<城市> · N 处推荐` tab when a city strip exists.
            // This replaces the native r2 all/activities/places/routes/teams picker (MP structure wins).
            if let strip = cityStrip {
                // MP entry-peek tabs are plain text (`entry-peek__tab` 附近活动 / entryCityLabel), the same chip rail as the roam browser.
                HStack(spacing: CYSpacing.sm) {
                    CYFilterChip("roam.w208.entry.title", systemImage: "", isSelected: !showsCityTab) { showsCityTab = false }
                    cityTabChip(strip)
                }
                .textCase(nil)
                .accessibilityIdentifier("city.roam.nearby")
            } else {
                // P29: the 附近活动 header states how many places / activities are nearby (OpenTable "331 restaurants").
                HStack {
                    Text("roam.w208.entry.title")
                    Spacer()
                    if !pins.isEmpty {
                        Text(pins.count, format: .number).monospacedDigit()
                            .accessibilityIdentifier("roam.mapHome.nearby.count")
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("city.roam.nearby")
            }
        } footer: {
            if dependencies.roamReader.isOfflineExample {
                Label("nativeR2.mapHome.offline", systemImage: "wifi.slash")
            } else if !pins.isEmpty, readFailed {
                Label("nativeR2.mapHome.partialFailure", systemImage: "exclamationmark.triangle")
            }
        }
    }

    /// MP 附近活动 tab body: loaded rows, skeleton, sign-in / denied / cy-error / empty states.
    @ViewBuilder private var nearbyRows: some View {
        if !pins.isEmpty {
            ForEach(pins) { pin in RoamMapHomePinRow(pin: pin, onGo: goHere) }
        } else if isLoading {
            CYSkeleton(variant: .row, label: "nativeR2.mapHome.loading")
        } else if entryState == .login, model.places.isEmpty {
            ContentUnavailableView {
                Label("nativeR2.mapHome.signIn.title", systemImage: "person.crop.circle")
            } actions: { CYStateActions {
                if let onOpenAccount = dependencies.onOpenAccount {
                    Button("nativeR2.mapHome.signIn", action: onOpenAccount).buttonStyle(.cy(.secondary, .l, fullWidth: false))
                }
            } }
        } else if entryState == .denied, model.places.isEmpty {
            ContentUnavailableView("nativeR2.mapHome.denied", systemImage: "lock")
        } else if readFailed {
            ContentUnavailableView {
                Label("nativeR2.mapHome.nearby.failed", systemImage: "exclamationmark.triangle")
            } actions: { CYStateActions {
                Button("action.retry") { model.reloadGeneration += 1 }
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.home.peek.refresh")
            } }
        } else if area != nil {
            // MP entry-peek__state: 附近暂无活动 · 打开地图寻找附近活动, the tap opens subpackageRoam/nearby.
            ContentUnavailableView {
                Label("roam.w208.entry.empty", systemImage: "mappin.slash")
            } actions: { CYStateActions {
                if dependencies.nearbyTeamsDestination != nil {
                    Button("roam.w208.entry.emptyHint") { model.push(.nearbyTeams) }
                        .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                        .accessibilityIdentifier("roam.mapHome.nearby.openMap")
                }
            } }
        }
    }

    /// MP `stripFor(nearestCity || defaultCity())` at the sheet's area.
    private var cityStrip: RoamCityGuideStrip? {
        RoamCityGuideStrip.resolve(latitude: area?.coordinate.latitude, longitude: area?.coordinate.longitude)
    }

    /// MP `entryCityLabel`: `<城市> · N 处推荐` when the map faces a catalog city, else 本城推荐.
    @ViewBuilder private func cityTabChip(_ strip: RoamCityGuideStrip) -> some View {
        if strip.inCity {
            let name = appLocalized(String.LocalizationValue(strip.city.name), locale: locale)
            CYFilterChip("roam.cityGuide.tab.inCity \(name) \(strip.items.count)", systemImage: "", isSelected: showsCityTab) { showsCityTab = true }
        } else {
            CYFilterChip("roam.cityGuide.tab.default", systemImage: "", isSelected: showsCityTab) { showsCityTab = true }
        }
    }

    /// MP `onEntryCityPlaceTap`: open the loaded place that carries the card's seed tag (never matched by name).
    private func openCityPlace(_ item: RoamCityGuidePlace) {
        if let row = model.places.first(where: { $0.carriesCityGuideSeed(item.seed) }) {
            cityOpenFailed = false
            model.open(pinID: "place-" + String(row.id))
        } else {
            cityOpenFailed = true
        }
    }

    @ViewBuilder private var moreSection: some View {
        Section {
            if dependencies.passportDestination != nil {
                Button { model.showsPassport = true } label: {
                    Label("nativeR2.mapHome.passport", systemImage: "book.closed")
                }
                .accessibilityIdentifier("city.roam.passport")
            }
            if dependencies.officialRouteReader != nil {
                NavigationLink(value: RoamMapHomeRoute.officialRoutes) {
                    Label("nativeR2.mapHome.officialRoutes", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                }
                .accessibilityIdentifier("roam.mapHome.officialRoutes")
            }
            if dependencies.cityBoardDestination != nil {
                Button { model.showsCityBoard = true } label: {
                    Label("nativeR2.mapHome.cityBoard", systemImage: "square.grid.3x3")
                }
                .accessibilityIdentifier("city.roam.board")
            }
        }
    }

    /// MP 去这儿: fly to the place and open its place page (the card alone when no page is wired).
    private func goHere(_ pin: RoamMapHomePin) {
        model.goHere(pin, opensDetail: dependencies.placeDetailDestination != nil)
    }

    private var canSearchMap: Bool {
        guard let reader = dependencies.searchReader else { return false }
        return reader.isConfigured && area != nil
    }

    private func submitSearch() {
        guard canSearchMap else { model.detent = .medium; return }
        model.submitSearch(reader: dependencies.searchReader, area: area)
        model.detent = .medium
    }

    /// VoiceOver hears the result of a submitted search; the pins appear on the map at the same time.
    private func announceSearch(_ phase: RoamMapHomeLoadPhase) {
        switch phase {
        case .loaded:
            let count = model.searchPins(center: area?.coordinate).count
            let key = count == 0 ? "nativeR2.mapHome.search.announce.none" : "nativeR2.mapHome.search.announce.count"
            let format = appLocalized(String.LocalizationValue(key), locale: locale)
            AccessibilityNotification.Announcement(String(format: format, count)).post()
        case .failed:
            AccessibilityNotification.Announcement(appLocalized("nativeR2.mapHome.search.failed", locale: locale)).post()
        default:
            break
        }
    }

    @ViewBuilder private var searchSections: some View {
        Section {
            if pins.isEmpty, model.searchPhase == .loading {
                CYSkeleton(variant: .row, label: "nativeR2.mapHome.loading")
            } else if pins.isEmpty, model.hasSubmittedSearch, model.searchPhase == .failed {
                ContentUnavailableView {
                    Label("nativeR2.mapHome.search.failed", systemImage: "wifi.slash")
                } actions: { CYStateActions {
                    Button("action.retry") { submitSearch() }
                        .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                        .accessibilityIdentifier("roam.mapHome.search.retry")
                } }
            } else if pins.isEmpty {
                ContentUnavailableView.search(text: model.query)
            } else {
                ForEach(pins) { pin in RoamMapHomePinRow(pin: pin, onGo: goHere) }
            }
        } footer: {
            if model.hasSubmittedSearch, model.searchPhase == .failed, !pins.isEmpty {
                Label("nativeR2.mapHome.search.failed", systemImage: "exclamationmark.triangle")
            }
        }
        if canSearchMap {
            Section {
                // Was a push of the search map explorer (a second map in the sheet). Now: results land as pins here.
                Button(action: submitSearch) {
                    LabeledContent {
                        if model.searchPhase == .loading, model.hasSubmittedSearch {
                            ProgressView()
                        } else {
                            Text(verbatim: model.query)
                        }
                    } label: {
                        Label("nativeR2.mapHome.searchMap", systemImage: "magnifyingglass")
                    }
                }
                .disabled(model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("roam.search")
            } footer: {
                if model.hasSubmittedSearch, model.searchUnauthorized, let onOpenAccount = dependencies.onOpenAccount {
                    Button("nativeR2.mapHome.signIn", action: onOpenAccount)
                }
            }
        }
    }

    // MARK: Toolbar menus

    /// Maps' "Choose Map": map style, range, the City board mode and the search area.
    private var mapMenu: some View {
        Menu {
            Picker("nativeR2.mapHome.mapModes", selection: $model.satellite) {
                Label("nativeR2.mapHome.mapStyle.explore", systemImage: "map").tag(false)
                Label("nativeR2.mapHome.mapStyle.satellite", systemImage: "globe.asia.australia").tag(true)
            }
            .accessibilityIdentifier("roam.layer")
            Picker("nativeR2.mapHome.range", selection: $model.radius) {
                ForEach(RoamMapHomeModel.radiusOptions, id: \.self) { meters in
                    Text(Measurement(value: Double(meters) / 1000, unit: UnitLength.kilometers),
                         format: .measurement(width: .abbreviated, usage: .road)).tag(meters)
                }
            }
            .accessibilityIdentifier("roam.radius")
            if dependencies.cityBoardDestination != nil {
                Button { model.showsCityBoard = true } label: {
                    Label("nativeR2.mapHome.cityBoard", systemImage: "square.grid.3x3")
                }
            }
            if let onChooseArea = dependencies.onChooseArea {
                Button(action: onChooseArea) { Label("roam.area.title", systemImage: "mappin.and.ellipse") }
            }
        } label: {
            Label("nativeR2.mapHome.mapModes", systemImage: "square.stack.3d.up")
        }
        .accessibilityIdentifier("roam.mapHome.mapModes")
    }
}

/// One 附近 row: kind symbol, title, kind · distance (Maps' search result row).
@MainActor struct RoamMapHomePinRow: View {
    let pin: RoamMapHomePin
    /// MP 去这儿 (`poi__go`): a text link at the row's end for places with a place page. Nil hides it.
    var onGo: ((RoamMapHomePin) -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// a11y-dt r3: one line each at normal sizes (Maps row); at AX sizes the title wraps to 2 lines and kind · distance stacks.
    private var lines: Int { dynamicTypeSize.isAccessibilitySize ? 2 : 1 }
    private var metaLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 4))
    }
    /// Walking minutes at about 80 m a minute (4.8 km/h), rounded up; nil past 3 km, where walking is not the hint.
    nonisolated static func walkMinutes(_ meters: Double) -> Int? {
        guard meters >= 0, meters <= 3000 else { return nil }
        return max(1, Int((meters / 80).rounded(.up)))
    }

    var body: some View {
        NavigationLink(value: RoamMapHomeRoute.pin(pin.id)) {
            HStack(spacing: CYDS.Space.x2) {
                label
                if let onGo, pin.offersGoHere {
                    Spacer(minLength: 0)
                    Button { onGo(pin) } label: { Text("nativeR2.mapHome.goHere") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityLabel(Text("nativeR2.mapHome.goHere.a11y \(pin.title)"))
                        .accessibilityIdentifier("roam.mapHome.goHere." + pin.id)
                }
            }
        }
        .accessibilityIdentifier("city.nearby." + pin.id)
    }

    private var label: some View {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: pin.title).lineLimit(lines)
                    metaLayout {
                        Text(pin.tagKey)
                        if let meters = pin.distanceMeters {
                            if !dynamicTypeSize.isAccessibilitySize { Text(verbatim: "·").accessibilityHidden(true) }
                            Text(Measurement(value: meters, unit: UnitLength.meters), format: .measurement(width: .abbreviated, usage: .road))
                            // P29: walk time next to the distance (about 80 m a minute), only within walking range.
                            if let minutes = RoamMapHomePinRow.walkMinutes(meters) {
                                if !dynamicTypeSize.isAccessibilitySize { Text(verbatim: "·").accessibilityHidden(true) }
                                Text("nativeR2.mapHome.walkMinutes \(minutes)")
                            }
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(lines)
                }
            } icon: {
                Image(systemName: pin.systemImage).foregroundStyle(pin.tint)
            }
    }
}

/// MP `pages/roam/index.wxml:41-47` (`entry-card`): ~230×140pt cover card with dark bottom scrim,
/// glass tag pill, bold title, and distance/meta line (`距你 1.1km`).
@MainActor private struct RoamMapHomePeekCard: View {
    let pin: RoamMapHomePin
    let onTap: () -> Void
    @Environment(\.locale) private var locale

    static let width: CGFloat = 230
    static let height: CGFloat = 140

    /// MP `距你 1.1km`: the distance in the app's language (`LocaleDisplay`), else the address, else 查看详情.
    private var metaText: String {
        if let meters = pin.distanceMeters, let formatted = LocaleDisplay.distance(meters: meters, locale: locale) {
            return appLocalized("roam.w208.entry.away \(formatted)", locale: locale)
        }
        if let address = pin.address { return address }
        return appLocalized("roam.w208.entry.viewDetail", locale: locale)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        Button(action: onTap) {
            ZStack(alignment: .bottomLeading) {
                coverLayer

                LinearGradient(
                    colors: [.clear, CYDS.Tone.bg.opacity(0.35), CYDS.Tone.bg.opacity(0.88)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(pin.tagKey)
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, 3)
                        .background(CYDS.Tone.bg.opacity(0.65), in: Capsule())

                    Text(verbatim: pin.title)
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)

                    Text(verbatim: metaText)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
                .padding(CYDS.Space.x3)
            }
            .frame(width: Self.width, height: Self.height)
            .clipShape(shape)
            .overlay(shape.strokeBorder(CYDS.Tone.hairline.opacity(0.45), lineWidth: CYDS.Size.hairline))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("city.nearby." + pin.id)
    }

    @ViewBuilder private var coverLayer: some View {
        if let url = pin.imageURL {
            CYAsyncImage(url: url, maxPixel: 480) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                placeholderSurface
            }
            .frame(width: Self.width, height: Self.height)
            .clipped()
        } else {
            placeholderSurface
        }
    }

    private var placeholderSurface: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(
                colors: [CYDS.Tone.raised, CYDS.Tone.card],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: pin.systemImage)
                .cyText(.display)
                .foregroundStyle(CYDS.Tone.text3.opacity(0.35))
                .padding(CYDS.Space.x4)
        }
        .frame(width: Self.width, height: Self.height)
    }
}
