import SwiftUI

/// Renders the I11 `"集章册"` / `"收到的章"` stamp section backed by `RoamReceivedStampReader`
/// and `RoamAlbumPager`, preserving honest sign-in-required and not-configured states when the
/// underlying reader is unconfigured.
/// mp-states r3: MP global 登录 (cy-empty no-permission · cta 登录) on 收到的章 / 集章册:
/// one ContentUnavailableView with the reason and a 登录 that opens the sign-in sheet (nil host = no dead button).
@MainActor struct RoamReceivedStampSignedOutState: View {
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    var subtitle: String? = nil
    var body: some View {
        let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch)
        return ContentUnavailableView {
            Label("roam.signInRequired", systemImage: "person.crop.circle")
        } description: {
            if let subtitle {
                Text(verbatim: subtitle)
            }
        } actions: { CYStateActions {
            if let signIn {
                Button("mp.common.signIn", action: signIn)
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.receivedStamp.signIn")
            }
        } }
        .accessibilityIdentifier("roam.receivedStamp.signInRequired")
    }
}

@MainActor struct RoamReceivedStampSectionView: View {
    @State private var model: RoamReceivedStampPresentation

    init(model: RoamReceivedStampPresentation) {
        _model = State(initialValue: model)
    }

    init(
        receivedReader: (any RoamExperienceReading)? = nil,
        collectedReader: (any RoamExperienceReading)? = nil,
        initialTab: RoamReceivedStampTab = .received
    ) {
        _model = State(
            initialValue: RoamReceivedStampPresentation(
                receivedReader: receivedReader,
                collectedReader: collectedReader,
                initialTab: initialTab
            )
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                Picker(
                    selection: Binding(
                        get: { model.selectedTab },
                        set: { tab in
                            model.selectTab(tab)
                            Task { await model.loadNextIfNeeded() }
                        }
                    )
                ) {
                    ForEach(model.tabs) { tab in
                        Text(verbatim: tab.title)
                            .tag(tab)
                            .accessibilityIdentifier(tab.accessibilityID)
                    }
                } label: {
                    Text(verbatim: model.selectedTab.title)
                }
                .cyAdaptiveSegmented()
                .accessibilityIdentifier("roam.receivedStamp.tabPicker")

                if let activeReader = model.activeReader {
                    RoamExperienceNotice(offline: activeReader.isOfflineExample)
                }

                switch model.activeAvailability {
                case .signInRequired:
                    RoamReceivedStampSignedOutState(subtitle: model.activeAvailability.statusSubtitle)

                case .notConfigured:
                    VStack(alignment: .leading, spacing: 8) {
                        RoamExperienceIssue(error: APIError.notConfigured)
                        if let subtitle = model.activeAvailability.statusSubtitle {
                            Text(verbatim: subtitle)
                                .cyText(.bodyCompact)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("roam.receivedStamp.notConfigured")

                case .ready:
                    readyContent
                }
            }
            .padding()
        }
        .navigationTitle(Text(verbatim: model.selectedTab.title)).navigationBarTitleDisplayMode(.inline)
        .task(id: model.selectedTab) {
            await model.loadNextIfNeeded()
        }
        .refreshable {
            await model.refresh()
        }
        .onDisappear {
            model.cancelPending()
        }
        .accessibilityIdentifier("roam.receivedStamp.section")
        .cyDomainScreen(.player)
    }

    @ViewBuilder private var readyContent: some View {
        if let total = model.totalCount {
            Text("roam.receivedStamp.total \(model.selectedTab.title) \(total)")
                .cyText(.bodyMedium)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("roam.receivedStamp.total")
        }

        if let error = model.error {
            // mp-states r3 (MP scene-roam-stamp-album wxml:25): 收到的邮票无法打开 · 重试.
            RoamExperienceIssue(error: error, retry: { Task { await model.loadNextIfNeeded() } }, failureTitle: "roam.receivedStamp.openFailed")
        }

        if model.isEmptyStateVisible {
            ContentUnavailableView {
                Label {
                    Text(verbatim: model.selectedTab.emptyTitle)
                } icon: {
                    Image(systemName: "rectangle.stack")
                }
            } description: {
                Text(verbatim: model.selectedTab.emptySubtitle)
            }
            .accessibilityIdentifier("roam.receivedStamp.empty")
        }

        let offline = model.activeReader?.isOfflineExample ?? false
        ForEach(model.visibleStamps) { stamp in
            NavigationLink {
                RoamStampDetailView(stamp: stamp, offline: offline)
            } label: {
                RoamStampCard(stamp: stamp, offline: offline)
                    .contentShape(RoundedRectangle(cornerRadius: CYRadius.hero, style: .continuous))
            }
            .buttonStyle(CYLiquidPressStyle())
            .accessibilityIdentifier("roam.receivedStamp.row")
        }

        if model.isLoading {
            if model.visibleStamps.isEmpty {
                // k60 #261 (P42): first page loads as stamp-card skeletons; the next page keeps the inline progress.
                CYSkeleton(variant: .card, label: "roam.stamps.loading")
                    .accessibilityIdentifier("roam.receivedStamp.loading")
            } else {
                ProgressView { Text("roam.stamps.loading") }
                    .accessibilityIdentifier("roam.receivedStamp.loadMoreProgress")
            }
        }

        if model.hasMore && !model.isLoading && model.error == nil && !model.visibleStamps.isEmpty {
            CYLoadMoreRow("roam.experience.loadMore") {
                Task { await model.loadNextIfNeeded() }
            }
            .accessibilityIdentifier("roam.receivedStamp.loadMore")
        }
    }
}
