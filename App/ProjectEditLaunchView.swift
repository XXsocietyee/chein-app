import SwiftUI

/// Both routes are pure local authoring. Guests can edit/review only in memory;
/// account-scoped Keychain saving requires the configured, authenticated session.
@MainActor struct ProjectEditLaunchView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    var body: some View {
        List {
            if session.account == nil {
                // mp-states r3: MP 登录后创建主题 + 去登录 (global 登录); guests can still draft below.
                Section {
                    Text("projectEdit.signIn")
                    if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                        Button("mp.common.signIn", action: signIn)
                            .buttonStyle(.cy(.primary, .l))
                            .accessibilityIdentifier("projectEdit.launch.signIn")
                    }
                }
            }
            Section {
                NavigationLink { SessionPublishingModesView().id(session.publishingSession?.epoch) } label: {
                    Label("publishModes.title", systemImage: "square.and.pencil")
                }.accessibilityIdentifier("projectEdit.openPublishingModes")
            }
            Section("projectEdit.title") {
                NavigationLink {
                    ProjectEditView(coordinator: session.projectEditor(product: .city), sessionRevision: session.sessionRevision, publisherClient: session.publisherLifecycleContext?.client, publisherHost: { AnyView(SessionPublisherLifecycleView(session: session, resource: $0)) }, cloudDraftProjectsHost: { AnyView(SessionCreatorProjectsView(session: session)) }).id(session.projectEditorContextID)
                } label: { Label("projectEdit.city", systemImage: "map") }
                    .accessibilityIdentifier("projectEdit.openCity")
                NavigationLink {
                    ProjectEditView(coordinator: session.projectEditor(product: .freeExplore), sessionRevision: session.sessionRevision, publisherClient: session.publisherLifecycleContext?.client, publisherHost: { AnyView(SessionPublisherLifecycleView(session: session, resource: $0)) }, cloudDraftProjectsHost: { AnyView(SessionCreatorProjectsView(session: session)) }).id(session.projectEditorContextID)
                } label: { Label("projectEdit.freeExplore", systemImage: "location.magnifyingglass") }
                    .accessibilityIdentifier("projectEdit.openFreeExplore")
            }
            Section {
                NavigationLink { SessionCreatorProjectsView(session: session) } label: { Label("creatorContent.projects", systemImage: "folder") }
                    .accessibilityIdentifier("projectRemote.myProjects")
            }
        }
        .navigationTitle("projectEdit.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyCreatorAuthoringRoot()
        .cyPageBackground()
    }
}
