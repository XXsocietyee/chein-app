import SwiftUI

/// Read-only P045 calendar. It uses the existing service's access/me preflight;
/// it neither creates a new transport nor enables any dormant write capability.
@MainActor final class ClubEventCalendarReadModel: ObservableObject {
    @Published private(set) var reportSnapshot: ClubGovernanceSnapshot?
    @Published private(set) var snapshot: ClubEventCalendarSnapshot?
    @Published private(set) var activityOverview: ClubActivityOverview?
    @Published private(set) var context: ClubGovernanceReadContext?
    @Published private(set) var loading = false
    @Published private(set) var failure: ClubGovernanceFailure?
    private(set) var generation: UInt64 = 0
    private(set) var snapshotGeneration: UInt64 = 0
    private var active = true

    func invalidate() {
        generation &+= 1; reportSnapshot = nil; snapshot = nil; activityOverview = nil; context = nil; loading = false; failure = nil
    }
    func suspend() {
        active = false; generation &+= 1; loading = false
    }
    func resume() { active = true }
    func live(_ expected: ClubGovernanceReadContext, access: any ClubGovernanceAccess) -> Bool {
        expected.operation == .topics && (expected.scope.clubID ?? 0) > 0 &&
        (expected.identity?.accountID ?? 0) > 0 && access.isConfigured &&
        expected.identity == access.identity && expected.authorizationGeneration == access.authorizationGeneration &&
        expected.accessIdentity == ObjectIdentifier(access)
    }
    func accepted(_ expected: ClubGovernanceReadContext, access: any ClubGovernanceAccess) -> Bool {
        context == expected && snapshot != nil && live(expected, access: access)
    }
    func canSelect(_ expected: ClubGovernanceReadContext, access: any ClubGovernanceAccess) -> Bool {
        active && !loading && accepted(expected, access: access)
    }
    func load(_ expected: ClubGovernanceReadContext, access: any ClubGovernanceAccess, now: () -> Date = Date.init) async {
        invalidate(); let revision = generation
        guard active, !Task.isCancelled else { return }
        guard (expected.identity?.accountID ?? 0) > 0 else { failure = .signedOut; return }
        guard live(expected, access: access) else { failure = .notConfigured; return }
        loading = true
        defer { if revision == generation { loading = false } }
        func check() throws {
            guard active, revision == generation, live(expected, access: access), !Task.isCancelled else { throw CancellationError() }
        }
        do {
            // This check occurs before the first dispatch and after each await.
            try check()
            let response = try await access.read(.topics, scope: expected.scope, options: [:], check: check)
            try check()
            let projected = try ClubActivityOverview(snapshot: response, context: expected, now: now())
            reportSnapshot = response; context = expected; snapshotGeneration = revision; snapshot = projected.calendar; activityOverview = projected
        } catch {
            guard active, revision == generation, live(expected, access: access), !Task.isCancelled else { return }
            failure = error as? ClubGovernanceFailure ?? .malformed
        }
    }
}

@MainActor struct ClubEventCalendarView: View {
    let clubID: Int
    let identity: ClubReadIdentity
    let governance: ClubGovernanceContext
    var reportClub: ClubRecord? = nil
    var reportReader: (any ClubReading)? = nil
    @StateObject private var reportPresentation = ClubActivityReportPresentation()
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = ClubEventCalendarReadModel()
    @State private var month = ClubEventMonth()
    @State private var calendarMode = false
    @State private var selectedDay: ClubEventDay?
    @State private var destination: ClubEventTopicRoute?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var daySide: CGFloat = 44
    private var readContext: ClubGovernanceReadContext {
        .init(operation: .topics, scope: .init(clubID: clubID), identity: identity,
              viewerRevision: governance.viewerRevision, authorizationGeneration: governance.access.authorizationGeneration,
              accessIdentity: ObjectIdentifier(governance.access))
    }
    private var reportHost: ClubActivityReportPresentation.Host {
        .init(context: readContext, readerID: reportReader.map { ObjectIdentifier($0) }, club: reportClub)
    }
    private var accepted: ClubEventCalendarSnapshot? {
        model.accepted(readContext, access: governance.access) ? model.snapshot : nil
    }
    var body: some View {
        List {
            Picker("club.calendar.display", selection: $calendarMode) {
                Text("club.calendar.list").tag(false)
                Text("club.calendar.monthView").tag(true)
            }
            .cyAdaptiveSegmented()
            .accessibilityIdentifier("club.calendar.mode")
            if model.loading {
                CYSkeleton(variant: .row).listRowBackground(Color.clear).accessibilityIdentifier("club.calendar.loading")
            }
            if let failure = model.failure {
                ContentUnavailableView {
                    Label { Text(LocalizedStringKey(failure.localizationKey)) } icon: { Image(systemName: "exclamationmark.triangle") }
                } actions: { CYStateActions {
                    Button { refresh() } label: { Text("action.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .disabled(model.loading)
                } }
                .accessibilityIdentifier("club.calendar.error").listRowBackground(Color.clear)
            }
            if let snapshot = accepted {
                if calendarMode { calendar(snapshot) }
                else if let overview = model.activityOverview {
                    let renderedContext = readContext, renderedGeneration = model.snapshotGeneration
                    ClubActivityListContent(overview: overview, canOpen: governance.topicDestination != nil && model.canSelect(readContext, access: governance.access), open: { row in
                        guard overview == model.activityOverview, renderedContext == readContext, renderedGeneration == model.snapshotGeneration,
                              overview.rows.contains(row) else { return }
                        select(row.id)
                    }, report: { row in AnyView(reportButton(row.id)) })
                }
            }
            NavigationLink {
                ClubCalendarSessionsView(context: readContext, access: governance.access)
            } label: { sessionsRow }
                .accessibilityIdentifier("club.calendar.sessions.open")
            // mp-club r3 pass 56: MP detail 活动 tab refreshes only by pull-down (enablePullDownRefresh); the in-list
            // 刷新 row is gone, `.refreshable` below and the error state's 重试 cover it.
        }
        .cyHaptic(.selection, trigger: selectedDay?.id ?? "")
        .background {
            if let item = reportPresentation.presented {
                ClubActivityReportSheetOwner(item: item, presentation: reportPresentation,
                    coordinator: governance.coordinator, dismissed: reportDismissed).id(item.id)
            }
        }
        .navigationDestination(item: $destination) { target in
            if current(target), let detail = governance.topicDestination {
                detail(target.topicID).id(target.id)
            } else {
                Color.clear.onAppear { if destination?.id == target.id { destination = nil } }
            }
        }
        .task(id: reportHost) { await loadCalendar() }
        .onChange(of: accepted) { _, snapshot in // R-island: today's event nudges once
            if let snapshot { QuestPlanActivityCenter.shared.clubEvents(clubID: clubID, clubName: reportClub?.name, events: snapshot.events) }
        }
        .onChange(of: reportHost) { _, host in
            if reportPresentation.bind(host, active: scenePhase == .active) { governance.coordinator.cancelReview() }
            destination = nil; selectedDay = nil; model.invalidate()
            if reportPresentation.visible && scenePhase == .active { scheduleCalendarRead() }
        }
        .onChange(of: scenePhase) { _, phase in
            if reportPresentation.bind(reportHost, active: phase == .active) { governance.coordinator.cancelReview() }
            if phase != .active { model.suspend() }
            else if reportPresentation.visible { model.resume(); scheduleCalendarRead() }
        }
        .onAppear {
            if reportPresentation.appear(reportHost, active: scenePhase == .active) { governance.coordinator.cancelReview() }
            if scenePhase == .active { model.resume() }
            if reportPresentation.hasPendingReturn { scheduleCalendarRead(returning: true) }
            else if model.context == nil { scheduleCalendarRead() }
        }
        .onDisappear {
            reportPresentation.disappear()
            if reportPresentation.presented == nil { model.suspend() }
        }
        .refreshable { closeReport(); destination = nil; await loadCalendar() }
        .socialLiquidCanvas()
        .cyPageTitle("club.calendar.title")
    }
    @ViewBuilder private func calendar(_ snapshot: ClubEventCalendarSnapshot) -> some View {
        Section {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.plain)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(month.shifted(by: -1) == nil)
                    .accessibilityLabel("club.calendar.previous")
                    .accessibilityIdentifier("club.calendar.previous")
                Spacer(minLength: 8)
                Text(verbatim: month.key)
                    .font(.headline)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(Text(verbatim: spokenMonth))
                    .accessibilityIdentifier("club.calendar.month")
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button { shift(1) } label: { Image(systemName: "chevron.forward") }
                    .buttonStyle(.plain)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(month.shifted(by: 1) == nil)
                    .accessibilityLabel("club.calendar.next")
                    .accessibilityIdentifier("club.calendar.next")
            }
            Text("club.calendar.startDates")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            let cells = month.cells(events: snapshot.events)
            if dynamicTypeSize.isAccessibilitySize {
                // Keep long names and every event reachable with large text.
                ForEach(cells.filter { !$0.events.isEmpty }) { cell in
                    Text(verbatim: cell.day.id)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text(verbatim: spokenDay(cell.day)))
                        .accessibilityAddTraits(.isHeader)
                    ForEach(cell.events) { event in eventRow(event, showDate: false) }
                }
            } else {
                // Calendar-style month grid (no system month view shows per-day events); system colours and fonts only.
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                    ForEach(1...7, id: \.self) { day in
                        Text(LocalizedStringKey("club.calendar.weekday." + String(day)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityHidden(true)
                    }
                    ForEach(cells) { cell in
                        let selected = selectedDay == cell.day
                        Button { selectedDay = cell.day } label: {
                            VStack(spacing: 2) {
                                Text(cell.day.day, format: .number)
                                    .font(selected ? Font.body.weight(.semibold) : Font.body)
                                    .monospacedDigit()
                                    .foregroundStyle(selected ? Color.white : (cell.inMonth ? Color.primary : Color.secondary))
                                    .frame(minWidth: daySide, minHeight: daySide)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .background(selected ? CYColor.brand : Color.clear, in: Circle())
                                Circle()
                                    .fill(cell.events.isEmpty ? Color.clear : Color.secondary)
                                    .frame(width: 5, height: 5)
                                    .accessibilityHidden(true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: spokenDay(cell.day) + ", ") + Text("club.calendar.dayCount \(cell.events.count)"))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("club.calendar.day.\(cell.day.id)")
                    }
                }
                if let selectedDay {
                    Text(verbatim: selectedDay.id)
                        .font(.headline)
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text(verbatim: spokenDay(selectedDay)))
                        .accessibilityAddTraits(.isHeader)
                    let events = snapshot.events.filter { $0.startDay == selectedDay }
                    if events.isEmpty {
                        Label("club.calendar.noDayEvents", systemImage: "calendar.badge.clock")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(events) { event in eventRow(event, showDate: false) }
                } else {
                    Text("club.calendar.pickDay")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !cells.contains(where: { $0.inMonth && !$0.events.isEmpty }) {
                ContentUnavailableView {
                    Label { Text("club.calendar.noMonthEvents").accessibilityIdentifier("club.calendar.monthEmpty") } icon: {
                        Image(systemName: "calendar")
                    }
                }
            }
        }
        if !snapshot.undated.isEmpty {
            Section("club.calendar.undated") {
                Text("club.calendar.undatedHint")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(snapshot.undated) { event in eventRow(event, showDate: false) }
            }
        }
    }
    /// VoiceOver reads the visible MP "2026-11" / "2026-11-29" as numbers with dashes; speak the written date instead.
    private var spokenCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }
    private var spokenMonth: String {
        let calendar = spokenCalendar
        guard let date = calendar.date(from: DateComponents(year: month.year, month: month.month, day: 1)) else { return month.key }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year().month(.wide)
        return date.formatted(style)
    }
    private func spokenDay(_ day: ClubEventDay) -> String {
        let calendar = spokenCalendar
        guard let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) else { return day.id }
        let style = Date.FormatStyle(date: .long, time: .omitted, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        return date.formatted(style)
    }
    @ViewBuilder private func eventRow(_ event: ClubCalendarEvent, showDate: Bool) -> some View {
        if governance.topicDestination != nil {
            Button { select(event.id) } label: { eventLabel(event, showDate: showDate) }
                .accessibilityIdentifier("club.calendar.topic.\(event.id)")
        } else { eventLabel(event, showDate: showDate) }
        reportButton(event.id)
    }
    private func eventLabel(_ event: ClubCalendarEvent, showDate: Bool) -> some View {
        let title = event.name ?? appLocalized("club.calendar.untitled", locale: locale)
        let meta: String? = showDate ? (event.startDay?.id ?? appLocalized("club.calendar.dateUnknown", locale: locale)) : nil
        let shown = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return HStack(spacing: 8) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: shown.isEmpty ? "—" : shown)
                    if let meta { Text(verbatim: meta).font(.subheadline).foregroundStyle(.secondary) }
                }
            } icon: { Image(systemName: "calendar") }
            Spacer(minLength: 0)
            if governance.topicDestination != nil {
                // Same disclosure as a NavigationLink row; the Button keeps the route guard in `select`.
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Color.primary)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
    /// The sessions title lives in ClubCalendarSessions, not the default catalog.
    private var sessionsRow: some View {
        Label {
            Text("sessions.title", tableName: "ClubCalendarSessions")
                .fixedSize(horizontal: false, vertical: true)
        } icon: { Image(systemName: "calendar.badge.clock") }
    }
    private func reportSource(_ topicID: Int) -> ClubActivityReportSource? {
        guard reportPresentation.canOpen(reportHost), destination == nil, let reportClub, let reportReader,
              reportReader.clubIdentity == identity, reportReader.isClubConfigured,
              model.canSelect(readContext, access: governance.access), let snapshot = model.reportSnapshot else { return nil }
        return .init(topicID: topicID, club: reportClub, snapshot: snapshot, context: readContext, generation: model.snapshotGeneration)
    }
    @ViewBuilder private func reportButton(_ topicID: Int) -> some View {
        if ClubActivityReportExposure.playerEntryVisible, let source = reportSource(topicID) {
            Button { openReport(source) } label: { Label("club.activityReport.action", systemImage: "flag") }
                .buttonStyle(.cy(.text, fullWidth: false)).accessibilityIdentifier("club.activityReport.open.\(topicID)")
        }
    }
    private func openReport(_ source: ClubActivityReportSource) {
        guard let reportReader, let current = reportSource(source.topicID),
              current.context == source.context, current.generation == source.generation,
              current.authorID == source.authorID else { return }
        let host = reportHost, owner = reportPresentation, readModel = model, access = governance.access
        let flow = ClubActivityReportFlow(source: source, reader: reportReader, access: access, sourceIsCurrent: { [weak owner, weak readModel] in
            guard let owner, let readModel else { return false }
            return owner.isPresenting(source.id, host: host) && readModel.snapshotGeneration == source.generation &&
                readModel.generation == source.generation && readModel.accepted(source.context, access: access)
        })
        _ = owner.open(flow, host: host)
    }
    private func closeReport() {
        if reportPresentation.cancel() { governance.coordinator.cancelReview() }
    }
    private func reportDismissed(_ id: UUID) {
        guard reportPresentation.dismissed(id) else { return }
        governance.coordinator.cancelReview()
        if !reportPresentation.visible { model.suspend(); return }
        scheduleCalendarRead(returning: true)
    }
    private func scheduleCalendarRead(returning: Bool = false) {
        guard let ticket = reportPresentation.beginRead(reportHost, returning: returning) else { return }
        Task { await performCalendarRead(ticket) }
    }
    private func loadCalendar() async {
        guard let ticket = reportPresentation.beginRead(reportHost) else { return }
        await performCalendarRead(ticket)
    }
    private func performCalendarRead(_ ticket: ClubActivityReportPresentation.ReadTicket) async {
        defer { reportPresentation.endRead(ticket) }
        guard reportPresentation.canRead(ticket), !Task.isCancelled else { return }
        destination = nil; selectedDay = nil; model.resume()
        await model.load(ticket.host.context, access: governance.access)
    }
    private func shift(_ delta: Int) {
        guard let next = month.shifted(by: delta) else { return }
        month = next; selectedDay = nil
    }
    private func refresh() {
        closeReport(); destination = nil
        scheduleCalendarRead()
    }
    private func select(_ topicID: Int) {
        guard destination == nil, governance.topicDestination != nil,
              model.canSelect(readContext, access: governance.access), let snapshot = accepted else { return }
        destination = .init(topicID: topicID, snapshot: snapshot, context: readContext, snapshotGeneration: model.snapshotGeneration)
    }
    private func current(_ route: ClubEventTopicRoute) -> Bool {
        governance.topicDestination != nil && model.accepted(readContext, access: governance.access) &&
        route.isCurrent(snapshot: accepted, context: readContext, snapshotGeneration: model.snapshotGeneration)
    }
}
