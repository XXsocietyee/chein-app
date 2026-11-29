import SwiftUI

@MainActor struct ProfileSelfMedalsSection: View {
    let memberID: Int
    let accountReader: any SocialAccountReading
    let profileReader: any ProfileReading
    var isCurrent: @MainActor () -> Bool = { true }
    /// 11-28 continue 56 (P30, MP pull-down only): the host's pull to refresh bumps this; there is no refresh row.
    var refreshTrigger: Int = 0
    @State private var model = ProfileSelfMedalsController()
    private var context: ProfileSelfMedalsContext? {
        .capture(memberID: memberID, accountReader: accountReader, profileReader: profileReader, isCurrent: isCurrent())
    }
    var body: some View {
        Group {
            if let context {
                Section("profile.selfMedals.title") {
                    if model.context != context { ProgressView("social.loading") }
                    else {
                        if model.isLoading { ProgressView("social.loading") }
                        if let issue = model.issue {
                            Text(LocalizedStringKey(issue == .signIn ? "social.signIn" : "profile.selfMedals.failed"))
                                .accessibilityIdentifier("profile.selfMedals.issue")
                            if model.medals != nil { Text("profile.selfMedals.retained").cyText(.meta) }
                            Button("action.retry") { Task { await load() } }.disabled(model.isLoading)
                                .accessibilityIdentifier("profile.selfMedals.retry")
                        }
                        if let medals = model.medals {
                            // Design pass me (P1): the medal count is the one number here: label small above,
                            // value large and monospaced; it rolls when a refresh brings a new medal.
                            VStack(alignment: .leading, spacing: 2) {
                                Text("profile.selfMedals.loadedCount").cyText(.caption).foregroundStyle(.secondary)
                                Text(verbatim: String(medals.count)) // the loaded rows, never an invented total
                                    .cyText(.dataXL, monospacedDigit: true)
                                    .contentTransition(.numericText(value: Double(medals.count)))
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text("profile.selfMedals.loadedCount"))
                            .accessibilityValue(Text(verbatim: String(medals.count)))
                            .accessibilityIdentifier("profile.selfMedals.count")
                            if medals.isEmpty { ContentUnavailableView("profile.selfMedals.empty", systemImage: "medal").accessibilityIdentifier("profile.selfMedals.empty") }
                            ForEach(Array(medals.enumerated()), id: \.offset) { index, medal in
                                Label {
                                    if medal.medalName.isEmpty { Text("profile.badges.medals") }
                                    else { Text(verbatim: medal.medalName) }
                                } icon: {
                                    // ds-consistency run 58 (ADA "one collection object"): the medal's own server art
                                    // (MP `medalImg`), drawn by the same tile as the badge wall and the Me records row.
                                    ObjectBadgeTileArtwork(url: medal.medalImage, locked: false)
                                        .frame(width: 28, height: 28)
                                }
                                .accessibilityIdentifier("profile.selfMedals.row.\(index)")
                            }
                        }
                    }
                    NavigationLink {
                        ProfileSelfMedalsWallDestination(context: context, memberID: memberID,
                            accountReader: accountReader, profileReader: profileReader, isCurrent: isCurrent)
                    } label: { Label("profile.selfMedals.openWall", systemImage: "medal") }
                        .accessibilityIdentifier("profile.selfMedals.openWall")
                }
            }
        }
        .task(id: context) { await load() }
        .onDisappear { model.suspend() }
        .onChange(of: refreshTrigger) { _, _ in
            guard !model.isLoading else { return }
            Task { await load() }
        }
    }
    private func load() async {
        await model.load(memberID: memberID, accountReader: accountReader, profileReader: profileReader, isCurrent: isCurrent)
    }
}

/// Prevent an old own-profile link from opening a replacement account's personal wall.
@MainActor struct ProfileSelfMedalsWallDestination: View {
    private let context: ProfileSelfMedalsContext
    @State private var scopedReader: ProfileSelfMedalsScopedReader
    init(context: ProfileSelfMedalsContext, memberID: Int, accountReader: any SocialAccountReading,
         profileReader: any ProfileReading, isCurrent: @escaping @MainActor () -> Bool) {
        self.context = context
        _scopedReader = State(initialValue: .init(context: context, accountReader: accountReader,
            profileReader: profileReader, isCurrent: { isCurrent() && memberID == context.memberID }))
    }
    var body: some View {
        Group {
            if scopedReader.identity == context.owner, scopedReader.isConfigured {
                ObjectBadgeWallView(reader: scopedReader)
            } else { Text("social.changed") }
        }
    }
}
