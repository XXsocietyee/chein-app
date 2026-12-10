import SwiftUI

@MainActor struct PublishingProjectsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    let service: PublishingService?
    let account: PublishingSession?
    var openResource: (PublishedResource) -> Void
    var readOnly = false
    /// MP `myproject/index?type=club_activity` lands on one type tab. Applied once, on first appearance.
    var initialType: String? = nil
    #if DEBUG
    /// Design fixture only (DEBUG): "rows" | "empty" | "loading" bypasses the service read with synthetic projects.
    var designPreview: String? = nil
    #endif
    @State private var type = "topic"
    @State private var appliedInitialType = false
    @State private var state = "all"
    @State private var owner = "all"
    @State private var rows: [PublishingProject] = []
    @State private var requests: [ProjectStateRequestContract.Saved] = []
    @State private var requestAccount: PublishingSession?
    @State private var total = 0
    @State private var unknown = 0
    @State private var busy = false
    @State private var failed = false
    @State private var review: PublishingReview?
    @State private var message = ""
    @State private var generation = 0
    private var query: PublishingRead { .projects(type: type, state: state, ownerType: owner, scope: "", pageSize: 200) }
    private static let typeTabs = ["topic", "activity", "template"]
    private static let typeFilters = ["all", "topic", "activity", "template"]
    private static let stateFilters = ["all", "draft", "pending", "rejected", "running", "notStarted", "offline", "completed"]
    private static let ownerFilters = ["all", "member", "club", "merchant"]
    private var hasRowOps: Bool {
        !readOnly && rows.contains { $0.canToggle || $0.canDelete }
    }
    var body: some View {
        // Mini-program subpackageA/pages/myproject: light creator surface, bold page title,
        // 3 underline type tabs (主题 / 活动 / 模板), long-press hint, and compact white project cards.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("publishModes.projects")
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x2)
                    .padding(.bottom, CYDS.Space.x3)

                CYTextTabBar(
                    Self.typeTabs.map { CYTabBarItem($0, LocalizedStringKey("publishModes.filter." + $0)) },
                    selection: $type
                )
                .padding(.horizontal, CYDS.Space.pageX)
                .disabled(busy)
                .accessibilityIdentifier("publishModes.projects.typeTabs")

                Rectangle()
                    .fill(CYDS.Tone.hairline.opacity(0.45))
                    .frame(height: CYDS.Size.hairline)

                if hasRowOps && !busy && !failed {
                    Text("myProject.longPressHint")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x2)
                }

                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    if busy {
                        // k60-states row 76: page loader = kit skeleton rows (P42).
                        CYSkeleton(variant: .row, label: "cy.state.loading")
                            .padding(.top, CYDS.Space.x2)
                    }
                    if failed {
                        ContentUnavailableView {
                            Label("publishModes.readFailed", systemImage: "exclamationmark.triangle")
                        } actions: { CYStateActions {
                            Button("publishModes.retry") { Task { await load() } }.buttonStyle(.cy(.secondary))
                        } }
                        .padding(.top, CYDS.Space.x6)
                    }
                    if rows.isEmpty && !busy && !failed {
                        ContentUnavailableView("publishModes.empty", systemImage: "square.stack")
                            .padding(.top, CYDS.Space.x6)
                    }
                    if requestAccount == account, service?.currentSession == account, !requests.isEmpty {
                        pendingRequestsSection
                    }
                    if !rows.isEmpty {
                        LazyVStack(spacing: CYDS.Space.x3) {
                            ForEach(rows) { project in
                                projectCard(project)
                            }
                        }
                        if total > rows.count + unknown || unknown > 0 {
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                if total > rows.count + unknown {
                                    Text("publishModes.truncated").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                                }
                                if unknown > 0 {
                                    Text("publishModes.unknownTypes").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                                }
                            }
                            .padding(.horizontal, CYDS.Space.x1)
                        }
                    }
                    if !message.isEmpty {
                        Text(message)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.x1)
                            .accessibilityIdentifier("publishModes.management.message")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x6)
            }
        }
        .cyCreatorAuthoringRoot()
        .cyPageBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("publishModes.state", selection: $state) {
                        ForEach(Self.stateFilters, id: \.self) {
                            Text(LocalizedStringKey("publishModes.filter." + $0)).tag($0)
                        }
                    }
                    Picker("publishModes.owner", selection: $owner) {
                        ForEach(Self.ownerFilters, id: \.self) {
                            Text(LocalizedStringKey("publishModes.filter." + $0)).tag($0)
                        }
                    }
                } label: {
                    Image(systemName: (state == "all" && owner == "all") ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                        .foregroundStyle(CYDS.Tone.text)
                }
                .disabled(busy)
                .accessibilityLabel(Text("publishModes.state"))
            }
        }
        .task {
            if !appliedInitialType, let initialType {
                appliedInitialType = true
                let mapped = initialType == "club_activity" ? "activity" : (Self.typeTabs.contains(initialType) ? initialType : (initialType == "all" ? "topic" : nil))
                if let mapped, type != mapped {
                    type = mapped
                    return
                }
            }
            await load()
        }.refreshable { await load() }
        .onChange(of: type) { _, _ in Task { await load() } }
        .onChange(of: state) { _, _ in Task { await load() } }
        .onChange(of: owner) { _, _ in Task { await load() } }
        .onChange(of: account) { _, _ in generation += 1; service?.invalidateReviews(); review = nil; rows = []; requests = []; requestAccount = nil; total = 0; message = ""; Task { await load() } }
        .onDisappear { generation += 1; if let review { service?.cancel(review) }; review = nil; busy = false }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { generation += 1; if let review { service?.cancel(review) }; review = nil; busy = false }
        }
        .confirmationDialog(reviewQuestion(review), isPresented: Binding(get: { review != nil }, set: { if !$0 { review = nil } }),
                            titleVisibility: .visible, presenting: review) { snapshot in
            Button(LocalizedStringKey(snapshot.action == .remove ? "publishModes.remove" : snapshot.baseline?.online == true ? "publishModes.takeOffline" : "publishModes.putOnline"),
                   role: snapshot.action == .remove ? .destructive : nil) { Task { await submit(snapshot) } }
                .disabled(service?.mutationsConfigured != true || busy)
            Button("publishModes.cancel", role: .cancel) { service?.cancel(snapshot); review = nil }
        }
    }
    private var pendingRequestsSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("publishModes.request.header")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x1)
            ForEach(requests) { saved in
                // mp-publish (OWNER GOAL P1): player copy for a toggle / delete request whose result is still being confirmed.
                // MP myproject toasts 操作成功 / 操作失败 / 网络异常，请重试; no request IDs or writer/lock wording.
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(saved.title).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Text(LocalizedStringKey(Self.requestActionKey(saved)))
                        .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    if let receipt = saved.receipt {
                        Text(LocalizedStringKey(receipt.applied ? "publishModes.request.done" : receipt.terminal ? "publishModes.request.notApplied" : "publishModes.request.pending"))
                            .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        if let reason = receipt.originalResult?.object?["msg"]?.text {
                            Text(reason).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        }
                    } else {
                        Text("publishModes.request.pending").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    }
                    Button("publishModes.request.check") { Task { await readOutcome(saved) } }
                        .buttonStyle(.cy(.secondary))
                        .disabled(busy || service?.canReadStateReceipt != true)
                        .padding(.top, CYDS.Space.x1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .stroke(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline)
                )
            }
            Text("publishModes.request.footer")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
                .padding(.horizontal, CYDS.Space.x1)
        }
    }
    private func reviewQuestion(_ snapshot: PublishingReview?) -> Text {
        guard let snapshot else { return Text(verbatim: "") }
        if snapshot.action == .remove { return Text("publishModes.removeQuestion \(snapshot.baseline?.title ?? "")") }
        if snapshot.baseline?.online == true { return Text("publishModes.offlineQuestion \(snapshot.baseline?.title ?? "")") }
        return Text("publishModes.onlineQuestion \(snapshot.baseline?.title ?? "")")
    }
    @ViewBuilder
    private func projectCard(_ project: PublishingProject) -> some View {
        let cardContent = projectCardBody(project)
            .padding(CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .stroke(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .contextMenu {
                projectActionButtons(project)
            }

        if readOnly {
            cardContent
        } else {
            Button { openProject(project.resource) } label: { cardContent }
                .buttonStyle(.plain)
        }
    }
    private func projectCardBody(_ project: PublishingProject) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            // Top row: leading role & type pills, trailing semantic status capsule.
            HStack(spacing: CYDS.Space.x2) {
                cardTagPill(roleLabel(for: project))
                cardTagPill(projectTypeLabel(for: project))
                Spacer(minLength: CYDS.Space.x2)
                statusBadge(for: project)
            }

            // Middle row: 80x80 rounded cover thumbnail + right metadata stack.
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                projectCover(project)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    if let when = scheduleText(for: project) {
                        Text(verbatim: when)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .lineLimit(1)
                    }
                    HStack(alignment: .center, spacing: 6) {
                        if showsAttentionDot(for: project) {
                            Circle()
                                .fill(CYDS.Tone.danger)
                                .frame(width: 7, height: 7)
                                .accessibilityHidden(true)
                        }
                        Text(project.title)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    if let address = addressText(for: project) {
                        Text(verbatim: address)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }

            // Bottom meta row: signup · views · owner + subtle trailing actions menu.
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                Text(verbatim: metaSummary(for: project))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .monospacedDigit()
                    .lineLimit(1)
                Spacer(minLength: 0)
                if !readOnly && (project.canToggle || project.canDelete) {
                    Menu {
                        projectActionButtons(project)
                    } label: {
                        Image(systemName: "ellipsis")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text3)
                            .padding(.horizontal, CYDS.Space.x1)
                            .padding(.vertical, CYDS.Space.x1)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(Text(project.title))
                }
            }

            if !readOnly && project.canCancelWithRefund {
                Text("publishModes.refundHandoff")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
            }
        }
    }
    @ViewBuilder
    private func projectActionButtons(_ project: PublishingProject) -> some View {
        if !readOnly && (project.canToggle || project.canDelete) {
            if project.canToggle {
                Button {
                    Task { await prepare(project, action: .toggle) }
                } label: {
                    Label(
                        LocalizedStringKey(project.online ? "publishModes.takeOffline" : "publishModes.putOnline"),
                        systemImage: project.online ? "arrow.down.circle" : "arrow.up.circle"
                    )
                }
                .disabled(busy || hasPendingRequest(project.resource))
            }
            if project.canDelete {
                Button(role: .destructive) {
                    Task { await prepare(project, action: .remove) }
                } label: {
                    Label("publishModes.remove", systemImage: "trash")
                }
                .disabled(busy || hasPendingRequest(project.resource))
            }
        }
    }
    private func cardTagPill(_ text: String) -> some View {
        Text(verbatim: text)
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text2)
            .padding(.horizontal, CYDS.Space.x2)
            .padding(.vertical, 3)
            .background(CYDS.Tone.raised.opacity(0.65), in: Capsule())
    }
    private func statusBadge(for project: PublishingProject) -> some View {
        let style = statusAppearance(for: project.state)
        let label = project.stateText ?? fallbackStateText(for: project.state)
        return HStack(spacing: CYDS.Space.x1) {
            if project.state == "pending" {
                Image(systemName: "clock")
                    .cyText(.caption)
            }
            Text(verbatim: label)
                .cyText(.micro)
        }
        .foregroundStyle(style.foreground)
        .padding(.horizontal, 10)
        .padding(.vertical, CYDS.Space.x1)
        .background(style.background, in: Capsule())
    }
    private func projectCover(_ project: PublishingProject) -> some View {
        let url = coverURL(for: project)
        return CYAsyncImage(url: url, maxPixel: 240) { phase in
            if let image = phase.image {
                image
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    CYDS.Tone.raised.opacity(0.75)
                    Image(systemName: fallbackCoverSymbol(for: project.resource.kind))
                        .cyText(.sectionTitle)
                        .foregroundStyle(CYDS.Tone.text3)
                }
            }
        }
        .frame(width: 80, height: 80)
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .stroke(CYDS.Tone.hairline.opacity(0.25), lineWidth: CYDS.Size.hairline)
        )
    }
    private func roleLabel(for project: PublishingProject) -> String {
        if let rawRole = project.raw["roleText"]?.text, !rawRole.isEmpty { return rawRole }
        if let rawRole = project.raw["role"]?.text, rawRole == "contractor" || rawRole == "undertaker" { return appLocalized("myProject.role.coHost", locale: locale) }
        return appLocalized("myProject.role.host", locale: locale)
    }
    private func projectTypeLabel(for project: PublishingProject) -> String {
        if let text = project.raw["projectTypeText"]?.text, !text.isEmpty { return text }
        switch project.resource.kind {
        case .topic: return appLocalized("myProject.type.topic", locale: locale)
        case .activity: return appLocalized("myProject.type.activity", locale: locale)
        case .template: return appLocalized("myProject.type.template", locale: locale)
        }
    }
    private func fallbackStateText(for state: String) -> String {
        switch state {
        case "draft": return appLocalized("myProject.state.draft", locale: locale)
        case "pending": return appLocalized("myProject.state.pending", locale: locale)
        case "running": return appLocalized("myProject.state.running", locale: locale)
        case "notStarted": return appLocalized("myProject.state.notStarted", locale: locale)
        case "offline": return appLocalized("myProject.state.offline", locale: locale)
        case "rejected": return appLocalized("myProject.state.rejected", locale: locale)
        case "completed": return appLocalized("myProject.state.completed", locale: locale)
        default: return state
        }
    }
    private func statusAppearance(for state: String) -> (foreground: Color, background: Color) {
        switch state {
        case "running":
            return (CYDS.Tone.success, CYDS.Tone.success.opacity(0.12))
        case "notStarted":
            return (CYDS.Tone.info, CYDS.Tone.info.opacity(0.12))
        case "pending":
            return (CYDS.Tone.warning, CYDS.Tone.warning.opacity(0.14))
        case "rejected":
            return (CYDS.Tone.danger, CYDS.Tone.danger.opacity(0.12))
        default:
            return (CYDS.Tone.neutral, CYDS.Tone.raised.opacity(0.75))
        }
    }
    private func showsAttentionDot(for project: PublishingProject) -> Bool {
        ["draft", "pending", "rejected"].contains(project.state)
    }
    private func coverURL(for project: PublishingProject) -> URL? {
        for key in ["cover", "imgUrl", "coverUrl", "coverImage"] {
            if let text = project.raw[key]?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty,
               let url = URL(string: text) {
                return url
            }
        }
        return nil
    }
    private func fallbackCoverSymbol(for kind: PublishedResource.Kind) -> String {
        switch kind {
        case .topic: return "map"
        case .activity: return "calendar"
        case .template: return "square.grid.2x2"
        }
    }
    private func addressText(for project: PublishingProject) -> String? {
        for key in ["addressName", "address", "location", "cityName"] {
            if let text = project.raw[key]?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                return text
            }
        }
        return nil
    }
    private func scheduleText(for project: PublishingProject) -> String? {
        let start = project.raw["startTime"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let end = project.raw["endTime"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !start.isEmpty, let startDay = Self.formatMonthDay(start, locale: locale) else { return nil }
        let endDay = Self.formatMonthDay(end, locale: locale)
        let startClock = Self.formatClock(start)
        let endClock = Self.formatClock(end)
        if let endDay, endDay != startDay {
            return "\(startDay) – \(endDay)"
        }
        if let startClock, let endClock {
            return "\(startDay) \(startClock)—\(endClock)"
        }
        return startClock.map { "\(startDay) \($0)" } ?? appLocalized("myProject.schedule.allDay \(startDay)", locale: locale)
    }
    private static func formatMonthDay(_ raw: String, locale: Locale) -> String? {
        let parts = raw.prefix(10).split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        return LocaleDisplay.monthDay(month: month, day: day, year: Int(parts[0]) ?? 2000, locale: locale)
    }
    private static func formatClock(_ raw: String) -> String? {
        guard raw.count >= 16 else { return nil }
        let sepIndex = raw.index(raw.startIndex, offsetBy: 10)
        let sep = raw[sepIndex]
        guard sep == " " || sep == "T" else { return nil }
        let start = raw.index(after: sepIndex)
        let end = raw.index(start, offsetBy: 5)
        let clock = String(raw[start..<end])
        return clock == "00:00" ? nil : clock
    }
    private func metaSummary(for project: PublishingProject) -> String {
        let views = project.raw["viewCount"]?.integer ?? 0
        let ownerLabel: String
        switch project.ownerType {
        case "club": ownerLabel = appLocalized("publishModes.filter.club", locale: locale)
        case "merchant": ownerLabel = appLocalized("publishModes.filter.merchant", locale: locale)
        default: ownerLabel = appLocalized("publishModes.filter.member", locale: locale)
        }
        return appLocalized("myProject.statsLine \(project.signupCount) \(views)", locale: locale) + " · " + ownerLabel
    }
    /// The result destination must not escape into detail editors or lifecycle actions.
    func openProject(_ resource: PublishedResource) { guard !readOnly else { return }; openResource(resource) }
    private func load() async {
        generation += 1; let stamp = generation; if let review { service?.cancel(review) }; review = nil; busy = true; failed = false; rows = []
        #if DEBUG
        if let designPreview {
            if designPreview == "rows" { rows = PublishDesignFixtures.sampleProjects; total = rows.count }
            busy = designPreview == "loading"; return
        }
        #endif
        guard let service, let account else { busy = false; failed = true; return }
        do { requests = try service.stateRequests(session: account); requestAccount = account; let page = try PublishingContracts.decodeProjects(await service.read(query, session: account)); guard stamp == generation else { return }; rows = page.rows; total = page.total; unknown = page.unknownRows.count; busy = false }
        catch { guard stamp == generation else { return }; busy = false; failed = true }
    }
    private static func requestActionKey(_ saved: ProjectStateRequestContract.Saved) -> String {
        if saved.action == .remove { return "publishModes.request.remove" }
        return saved.submit.command?.expectedOnline == true ? "publishModes.request.offline" : "publishModes.request.online"
    }
    private func hasPendingRequest(_ resource: PublishedResource) -> Bool {
        guard let account, let service else { return true }
        return (try? service.hasUncertainOutcome(targetKey: "publishModes:\(resource.kind.rawValue):\(resource.value)", session: account)) ?? true
    }
    private func prepare(_ project: PublishingProject, action: PublishingProjectAction) async {
        guard !readOnly, !busy, !hasPendingRequest(project.resource), let service, let account else { return }; let stamp = generation; busy = true
        do { let value = try await service.prepareProject(project, action: action, query: query, session: account); guard stamp == generation else { service.cancel(value); return }; review = value; busy = false }
        catch { guard stamp == generation else { return }; busy = false; message = appLocalized("publishModes.conflict", locale: locale) }
    }
    private func readOutcome(_ saved: ProjectStateRequestContract.Saved) async {
        guard !busy, let service, let account else { return }
        let stamp = generation; busy = true
        do {
            _ = try await service.readStateOutcome(saved, session: account)
            guard stamp == generation, service.currentSession == account else { return }
            requests = try service.stateRequests(session: account); busy = false
            message = appLocalized("publishModes.request.checked", locale: locale)
        } catch {
            guard stamp == generation else { return }; busy = false
            message = appLocalized("publishModes.request.checkFailed", locale: locale)
        }
    }
    private func submit(_ snapshot: PublishingReview) async {
        guard !readOnly, !busy, let service else { return }; let stamp = generation; busy = true; review = nil
        let outcome = await service.submit(snapshot); guard stamp == generation, service.currentSession == account else { return }; busy = false
        if let account { requests = (try? service.stateRequests(session: account)) ?? requests; requestAccount = account }
        switch outcome {
        case .acknowledged: message = appLocalized("publishModes.acknowledged", locale: locale); await load()
        case .rejected(let text): message = text.isEmpty ? appLocalized("publishModes.rejected", locale: locale) : text
        case .notSent: message = appLocalized("publishModes.notSent", locale: locale)
        case .unknown: message = appLocalized("publishModes.unknown", locale: locale)
        }
    }
}
@MainActor struct PublishingIdentityStatusView: View {
    let service: PublishingService?
    let account: PublishingSession?
    private enum Status { case unconfigured, loading, failed, registered, notRegistered }
    @State private var status: Status = .unconfigured
    @State private var reloadToken = 0
    var body: some View {
        List {
            if account?.region == .unitedStates { Text("publishModes.identityUSUnsupported") }
            else {
                switch status {
                case .unconfigured: Text("publishModes.offlineNotice")
                case .loading:
                    // mp-states-b r3: the status read says what it is reading (P10), never a silent spinner.
                    CYSkeleton(variant: .formSection, label: "publishModes.identityLoading") // P42, same words
                        .accessibilityIdentifier("publishModes.identity.loading").listRowBackground(Color.clear)
                case .failed:
                    // mp-states-b r3 (MP cy-error load-failure · 重试): one titled state with a retry, not a "list" sentence.
                    ContentUnavailableView {
                        Label("publishModes.identityReadFailed", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text("cy.kit.offline.body")
                    } actions: { CYStateActions {
                        Button("publishModes.retry") { reloadToken += 1 }
                            .buttonStyle(.cy(.secondary, .l))
                            .accessibilityIdentifier("publishModes.identity.retry")
                    } }
                    .accessibilityIdentifier("publishModes.identity.failed").listRowBackground(Color.clear)
                case .registered:
                    Text("publishModes.registered")
                    Text("publishModes.identityChange").foregroundStyle(.secondary)
                case .notRegistered:
                    Text("publishModes.notRegistered")
                    Text("publishModes.identityHandoff").foregroundStyle(.secondary)
                }
                Text("publishModes.identityPrivacy").font(.footnote).foregroundStyle(.secondary)
            }
        }.navigationTitle(Text("publishModes.identity")).navigationBarTitleDisplayMode(.inline)
        .task(id: "\(account?.epoch.uuidString ?? "")-\(reloadToken)") {
            status = .unconfigured
            guard let account, let service, account.region == .china else { return }
            status = .loading
            do {
                let registered = try await service.identityRegistered(session: account)
                guard !Task.isCancelled, service.currentSession == account else { return }
                status = registered ? .registered : .notRegistered
            } catch {
                guard !Task.isCancelled, service.currentSession == account else { return }
                status = .failed
            }
        }
    }
}
/// Embed in full-scope ProjectEdit forms only. Existing whitelist locks remain authoritative.
struct PublishingTopicRewardsForm: View {
    @Binding var rewards: PublishingTopicRewards
    var fullEdit: Bool
    var isMerchant: Bool = false
    @Environment(\.rewardCouponSource) private var couponSource
    @State private var couponName = ""
    private var couponText: Binding<String> {
        Binding(get: { rewards.couponID > 0 ? String(rewards.couponID) : "" },
                set: { rewards.couponID = Int($0) ?? 0 })
    }
    var body: some View {
        Section("publishModes.rewards") {
            if !isMerchant {
                Toggle("publishModes.selfPlay", isOn: $rewards.selfPlay)
                if rewards.selfPlay {
                    TextField("publishModes.price", text: $rewards.selfPlayPrice).keyboardType(.decimalPad)
                    TextField("publishModes.quota", text: $rewards.selfPlayQuota).keyboardType(.numberPad)
                }
            }
            TextField("publishModes.medalName", text: $rewards.medalName)
            TextField("publishModes.medalImage", text: $rewards.medalImage).textInputAutocapitalization(.never).autocorrectionDisabled()
            Text("publishModes.uploadDisabled").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            if let couponSource {
                // MP runtime-editor.wxml:28 主题通关奖励: cy-reward-selector, occasion topic, placeholder 选择优惠券.
                RewardCouponSelectorRow(source: couponSource, couponID: couponText, couponName: $couponName,
                                        label: "rewardCoupon.label.default", occasion: "rewardCoupon.occasion.topic")
            } else {
                TextField("publishModes.coupon", value: $rewards.couponID, format: .number).keyboardType(.numberPad)
                Text("publishModes.couponNotice").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
        }
        .listRowBackground(CYDS.Tone.card)
        .disabled(!fullEdit)
    }
}
