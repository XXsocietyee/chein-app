import SwiftUI

private struct PlayGameStageKey: EnvironmentKey { static let defaultValue: PlayGameStage? = nil }
private struct PlayObjectCardPlaceKey: EnvironmentKey { static let defaultValue: String? = nil }

extension EnvironmentValues {
    /// The station a game is played at. The play host sets this once it knows the route.
    /// A kit opened without it shows no story header.
    var playGameStage: PlayGameStage? {
        get { self[PlayGameStageKey.self] }
        set { self[PlayGameStageKey.self] = newValue }
    }
    /// MP `placeName` for the object card's 地点 row: 「主题名 · 节点名」 from the play page (pages/play/index.js).
    var playObjectCardPlace: String? {
        get { self[PlayObjectCardPlaceKey.self] }
        set { self[PlayObjectCardPlaceKey.self] = newValue }
    }
}

/// 「第N站 · 站名」 with its chapter, then the station's lead line.
@MainActor struct PlayGameStageHeader: View {
    let stage: PlayGameStage
    var body: some View {
        if !stage.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if stage.ordinal != nil || stage.stationName != nil || stage.chapterTitle != nil {
                    VStack(alignment: .leading, spacing: 2) {
                        stationLine.font(.subheadline.weight(.semibold)).foregroundStyle(.primary) // MP `.st__head-s` ink, not the accent
                        if let chapter = stage.chapterTitle {
                            Text(verbatim: chapter).font(.footnote).foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                if let lead = stage.lead {
                    Text(verbatim: lead).font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("playGame.stage.lead")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("playGame.stage.header")
        }
    }
    @ViewBuilder private var stationLine: some View {
        switch (stage.ordinal, stage.stationName) {
        // MP play-stage `head.station`: only 第N站 — the station name is not repeated beside the number.
        case let (ordinal?, _): Text("playGame.stage.stationNumber \(ordinal)")
        case let (nil, name?): Text(verbatim: name)
        case (nil, nil): EmptyView()
        }
    }
}

/// The finished game, told in the story's voice. Pass and fail labels stay beside it.
@MainActor struct PlayGameResultLine: View {
    let outcome: PlayGameOutcome
    var open = false
    var body: some View {
        Label {
            Text(LocalizedStringKey(outcome.key(open: open))).font(.body)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(outcome == .passed ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        }
        .accessibilityIdentifier("playkit.result.story")
    }
    private var symbol: String {
        switch outcome {
        case .passed: return "checkmark.circle.fill"
        case .notPassed: return "arrow.uturn.backward.circle"
        case .recorded: return "bookmark.circle"
        case .noVerdict: return "ellipsis.circle"
        }
    }
}

/// Fixed 4:3 frame so a loading picture does not push the controls.
@MainActor struct PlayGameImagePlaceholder: View {
    let titleKey: LocalizedStringKey
    var systemImage = "photo"
    var loading = false
    var body: some View {
        RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous).fill(.quaternary)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                VStack(spacing: 8) {
                    if loading { ProgressView() } else { Image(systemName: systemImage).font(.title2).foregroundStyle(CYDS.Tone.text2) }
                    Text(titleKey).font(.footnote).foregroundStyle(CYDS.Tone.text2).multilineTextAlignment(.center)
                }.padding()
            }
            .accessibilityElement(children: .combine)
    }
}

/// CG-01-P2-5: the author's fill note, under a word puzzle.
@MainActor struct PlayKitHowToButton: View {
    let text: String
    var identifier = "playkit.hangman.howTo"
    @State private var open = false
    var body: some View {
        Button { open = true } label: { Label("playkit.hangman.howTo", systemImage: "questionmark.circle") }
            .buttonStyle(.cy(.text, fullWidth: false))
            .accessibilityIdentifier(identifier)
            .cySheet(isPresented: $open) {
                NavigationStack {
                    ScrollView {
                        Text(verbatim: text).font(.body).frame(maxWidth: .infinity, alignment: .leading).padding()
                            .accessibilityIdentifier(identifier + ".text")
                    }
                    .navigationTitle(Text("playkit.hangman.howTo"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("playkit.close") { open = false } } }
                }
                .cySheet()
            }
    }
}

/// Reference picture. Alt text is the accessibility label. Retry remounts the load.
@MainActor struct PlayKitReferenceButton: View {
    let source: String
    var alt: String? = nil
    var approvedHosts: Set<String> = []
    var nodeID: Int? = nil
    var kit: String? = nil
    /// MP hangman / qa read 看不清？查看资料图.
    var title: LocalizedStringKey = "playkit.reference.open"
    @State private var open = false
    var body: some View {
        Button { open = true } label: { Label(title, systemImage: "photo") }
            .buttonStyle(.cy(.text, fullWidth: false))
            .accessibilityIdentifier("playkit.reference.open")
            .cySheet(isPresented: $open) {
                PlayKitReferenceSheet(source: source, alt: alt, approvedHosts: approvedHosts, nodeID: nodeID, kit: kit)
            }
    }
}

@MainActor private struct PlayKitReferenceSheet: View {
    let source: String
    let alt: String?
    let approvedHosts: Set<String>
    let nodeID: Int?
    let kit: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.analyticsEventClient) private var analytics
    var body: some View {
        NavigationStack {
            ScrollView {
                PlayKitArtwork(source: source, approvedHosts: approvedHosts, alt: alt)
                    .padding()
                    .accessibilityIdentifier("playkit.reference.image")
            }
            .navigationTitle(Text("playkit.reference.open"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("playkit.close") { dismiss() } } }
        }
        .cySheet()
        .onAppear { PlayStageAnalytics.track(analytics, .materialView, nodeID: nodeID, kit: kit) }
    }
}

/// Issue categories. Hidden while the stage-analytics gate is off, so a closed gate is not a dead button.
@MainActor struct PlayKitIssueReportMenu: View {
    var nodeID: Int? = nil
    var kit: String? = nil
    var subtle: Bool = false
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.locale) private var locale
    /// PLAY-r11-3: MP toast 已记录 after a report (pages/play/utils/stage-events.js:36-50).
    @State private var recorded: LocalizedStringKey?
    private var subtleLabel: String {
        appLocalized("playkit.issue.subtleLabel", locale: locale)
    }
    var body: some View {
        // No client (no usage consent): nothing could be sent, so no menu. 已记录 only when the report was taken.
        if PlayStageAnalyticsGate.enabled, analytics != nil {
            Menu {
                ForEach(PlayStageIssueKind.allCases, id: \.self) { kind in
                    Button(LocalizedStringKey(kind.labelKey)) {
                        if PlayStageAnalytics.track(analytics, .stageIssueReport, nodeID: nodeID, kit: kit, issueKind: kind) {
                            recorded = "playkit.issue.recorded"
                        }
                    }
                }
            } label: {
                if subtle {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "exclamationmark.circle")
                            .accessibilityHidden(true)
                        Text(verbatim: subtleLabel)
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .frame(minHeight: CYDS.Size.touch)
                } else {
                    Text("playkit.issue.open")
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("playkit.issue.open")
            .cyToast(message: $recorded)
        }
    }
}

/// Read-only pairs already chosen, drawn above the match pickers.
@MainActor struct PlayGameMatchDiagram: View {
    let lines: [PlayGameMatchLine]
    let left: [String]
    let right: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(lines, id: \.self) { line in
                if left.indices.contains(line.left), right.indices.contains(line.right) {
                    Text(verbatim: left[line.left] + " — " + right[line.right]).font(.caption).foregroundStyle(CYDS.Tone.text2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("playkit.match.lines")
    }
}
