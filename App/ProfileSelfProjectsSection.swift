import SwiftUI

@MainActor struct ProfileSelfProjectsAccess {
    let reader: any CreatorContentReading
    let owner: SocialAccountIdentity
    let scope: UUID
    let detail: (CreatorContentDestination) -> AnyView
    init(reader: any CreatorContentReading, owner: SocialAccountIdentity,
         detail: @escaping (CreatorContentDestination) -> AnyView) {
        self.reader = reader; self.owner = owner; scope = reader.scope; self.detail = detail
    }
    func context(memberID: Int, accountReader: any SocialAccountReading, isCurrent: Bool) -> ProfileSelfProjectsContext? {
        .capture(memberID: memberID, accountReader: accountReader, projectsReader: reader,
            owner: owner, ownerScope: scope, isCurrent: isCurrent)
    }
    /// Reuse normal account destinations. No editor, finance reader or new endpoint is injected.
    init(session: AppSession) {
        self.init(reader: session.creatorContentReader, owner: session.socialAccountReader.identity) { destination in
            switch destination {
            case .topic(let id): return AnyView(SessionTopicDetailView(id: id, session: session).id(session.topicReader.scope))
            case .activity(let id): return AnyView(ActivityDetailView(id: id, reader: session))
            case .playTemplate(let id): return AnyView(DiscoveryTemplateDetailView(id: id, reader: session))
            }
        }
    }
}
@MainActor struct ProfileSelfProjectsEntry: View {
    let memberID: Int
    let accountReader: any SocialAccountReading
    let access: ProfileSelfProjectsAccess
    let isCurrent: @MainActor () -> Bool
    /// 11-28: the host page's pull to refresh bumps this (MP pull-down only; no refresh row).
    var refreshTrigger: Int = 0
    var body: some View {
        if let context = access.context(memberID: memberID, accountReader: accountReader, isCurrent: isCurrent()) {
            ProfileSelfProjectsSection(context: context, accountReader: accountReader, access: access, isCurrent: isCurrent,
                refreshTrigger: refreshTrigger)
                .id(context)
        }
    }
}
struct ProfileSelfProjectSelection: Identifiable, Hashable {
    let id = UUID()
    let project: CreatorContentProject
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
@MainActor struct ProfileSelfProjectsSection: View {
    @State private var reader: ProfileSelfProjectsScopedReader
    @State private var model = ProfileSelfProjectsController()
    @State private var selection: ProfileSelfProjectSelection?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private let detail: (CreatorContentDestination) -> AnyView
    private let refreshTrigger: Int
    init(context: ProfileSelfProjectsContext, accountReader: any SocialAccountReading,
         access: ProfileSelfProjectsAccess, isCurrent: @escaping @MainActor () -> Bool, refreshTrigger: Int = 0) {
        _reader = State(initialValue: .init(context: context, accountReader: accountReader,
            projectsReader: access.reader, isCurrent: isCurrent)); detail = access.detail
        self.refreshTrigger = refreshTrigger
    }
    var body: some View {
        Group {
            if reader.isCurrentContext {
                Section("profile.selfProjects.title") {
                    if model.isLoading || model.loadedScope == nil {
                        if model.page == nil && model.issue == nil {
                            CYSkeleton(variant: .row, label: "creatorContent.loading")
                                .listRowBackground(Color.clear)
                        } else {
                            ProgressView("creatorContent.loading")
                        }
                    }
                    if let issue = model.issue {
                        issueRow(issue)
                    }
                    if let page = model.page {
                        let today = ProfileSelfProjectCalendar.today()
                        let preview = ProfileSelfProjectsPreview(page: page, today: today)
                        // MP profile wxml:189: no projects = no preview and no empty text; only the 管理全部 link stays.
                        if preview.sourceTruncated {
                            Text("profile.selfProjects.truncated").font(.footnote).foregroundStyle(.secondary)
                                .accessibilityIdentifier("profile.selfProjects.truncated")
                        }
                        ForEach(preview.rows) { project in
                            Button {
                                guard selection == nil, model.canOpen(project, reader: reader, today: ProfileSelfProjectCalendar.today()) else { return }
                                selection = .init(project: project)
                            } label: { row(project, today: today) }
                                .disabled(model.isLoading || model.issue != nil)
                                .accessibilityIdentifier("profile.selfProjects.project.\(project.id)")
                        }
                    }
                    NavigationLink {
                        ProfileSelfProjectsBrowser(reader: reader, detail: detail)
                    } label: { Label("profile.selfProjects.all", systemImage: "square.stack") }
                        .accessibilityIdentifier("profile.selfProjects.all")
                }
            }
        }
        .navigationDestination(item: $selection) { selected in
            ProfileSelfProjectDestination(selection: selected, reader: reader, detail: detail)
        }
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: refreshTrigger) { _, _ in
            guard !model.isLoading else { return }
            Task { await load() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await load() } } else { model.suspend() }
        }
        .onDisappear { model.suspend() }
    }
    private func load() async { await model.load(reader: reader) }
    /// mp-states r3: MP cy-inline-error 加载失败 · 重试 = one section-failure row, retry beside the message
    /// (kept rows note as its footnote; no retry for the signed-out issue).
    private func issueRow(_ issue: CreatorContentIssue) -> some View {
        let stale: Text? = model.page != nil ? Text("profile.selfProjects.stale") : nil
        return CYSectionFailure(detail: stale) {
            Text(LocalizedStringKey(issue.localizationKey)).accessibilityIdentifier("profile.selfProjects.issue")
        } actions: {
            if issue != .login {
                Button("creatorContent.retry") { Task { await load() } }
                    .disabled(model.isLoading).accessibilityIdentifier("profile.selfProjects.retry")
            }
        }
    }
    private func row(_ project: CreatorContentProject, today: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if project.title.isEmpty { Text("creatorContent.untitled") } else { Text(verbatim: project.title) }
            if let status = ProfileSelfProjectCalendar.status(start: project.startTime, end: project.endTime, today: today) {
                Text(LocalizedStringKey("profile.selfProjects.schedule." + status.rawValue)).font(.subheadline).foregroundStyle(.secondary)
            }
            if let start = project.startTime { Text(verbatim: LocaleDisplay.civil(start, locale: locale)).font(.subheadline).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(.primary)
    }
}
@MainActor struct ProfileSelfProjectsBrowser: View {
    let reader: ProfileSelfProjectsScopedReader
    let detail: (CreatorContentDestination) -> AnyView
    @State private var selection: ProfileSelfProjectSelection?
    var body: some View {
        Group {
            if reader.isCurrentContext {
                CreatorContentProjectsView(reader: reader, onOpenProject: { project, scope, _ in
                    guard selection == nil, reader.isCurrentContext, reader.scope == scope, project.destination != nil else { return }
                    selection = .init(project: project)
                }, onOpen: { _ in })
            } else { RouteUnavailableState(identifier: "profile.selfProjects.changed", title: Text("social.changed")) }
        }
        .navigationDestination(item: $selection) { selected in
            ProfileSelfProjectDestination(selection: selected, reader: reader, detail: detail)
        }
    }
}
@MainActor struct ProfileSelfProjectDestination: View {
    let selection: ProfileSelfProjectSelection
    let reader: ProfileSelfProjectsScopedReader
    let detail: (CreatorContentDestination) -> AnyView
    var body: some View {
        if reader.isCurrentContext, let destination = selection.project.destination { detail(destination) }
        else { RouteUnavailableState(identifier: "profile.selfProjects.project.changed", title: Text("social.changed")) }
    }
}
