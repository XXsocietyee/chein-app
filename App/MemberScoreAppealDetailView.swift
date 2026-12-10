import SwiftUI

@MainActor struct MemberScoreAppealDetailView: View {
    let selection: MemberScoreAppealSelection
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var scene
    @Environment(\.locale) private var locale
    @State private var flow: MemberScoreAppealReadCoordinator?
    @State private var owner: MemberScoreReadPresentation?
    @State private var visible = false
    var body: some View {
        let rendered = readIntent()
        // Liquid Dark: one grouped card of facts on the canvas; pull to refresh re-reads.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x6) {
                if let flow, let row = flow.detailRow {
                    CYGroupedCard {
                        Label {
                            Text(verbatim: playerFactOrDash(row.title)).accessibilityLabel(PageTemplateVoiceOver.spoken(optional: playerFactOrDash(row.title)))
                        } icon: {
                            Image(systemName: row.kind == .appeal ? "text.bubble" : "flag")
                        }
                        memberScoreText("score.kind.\(row.kind.rawValue)")
                            .foregroundStyle(.secondary)
                        Text(verbatim: sessionLine(row))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        if let value = flow.detail {
                            MemberScoreStatusChip(status: value.status)
                            if let note = value.resolutionNote, !note.isEmpty {
                                Text(verbatim: note)
                                    .foregroundStyle(.primary)
                                    .textSelection(.enabled)
                            }
                            LabeledContent {
                                Text(verbatim: OrientScoreFormat.centi(Int(value.totalCenti)))
                                    .cyText(.numericTitle)
                            } label: {
                                memberScoreText("score.detail.centi")
                            }
                            .accessibilityElement(children: .combine)
                        }
                        if flow.busy && flow.detail == nil {
                            // mp-mine r3 (P42): the first detail read (status, note, score not on screen yet) is the row skeleton;
                            // a pull-to-refresh over a loaded detail keeps the inline spinner (P10).
                            CYSkeleton(variant: .row, labelText: Text("score.detail.loading", tableName: "MemberScoreAppealList"))
                                .accessibilityIdentifier("score.detail.loading")
                        } else if flow.busy {
                            ProgressView { Text("score.detail.loading", tableName: "MemberScoreAppealList") }
                                .frame(maxWidth: .infinity)
                        }
                        if let failure = flow.failure {
                            CYInlineError(
                                text: memberScoreText("score.error.\(failure)"),
                                retryTitle: "action.retry",
                                retryIdentifier: "score.detail.retry"
                            ) {
                                load(readIntent())
                            }
                        }
                    }
                } else {
                    CYEmptyState(systemImage: "exclamationmark.triangle", "score.error.disabled", tableName: "MemberScoreAppealList")
                }
                // PLY-30-5: MP appeal-mine openAppeal lands on that round's scoring; the app opens 本局计分 for the session.
                if let row = flow?.detailRow, let topicID = row.topicID, topicID > 0, let topic = Int(exactly: topicID) {
                    CYGroupedCard {
                        NavigationLink {
                            OrientScoreDeepLinkScreen(session: session, topicID: topic, sessionID: row.sessionID.flatMap { Int(exactly: $0) })
                        } label: {
                            CYCardRow(systemImage: "list.number", title: "member.score.detail.openRoundScore", action: nil) {
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("score.detail.openOrientScore")
                    }
                }
                // R7-MEM-30-2: no developer boundary copy and no 刷新 pill; pull to refresh re-reads.
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .refreshable { load(readIntent()) }
        .cyLiquidCanvas()
        .navigationTitle(Text("score.detail.title", tableName: "MemberScoreAppealList")).navigationBarTitleDisplayMode(.inline).privacySensitive()
        .accessibilityIdentifier("score.mine.detail")
        .onAppear { visible = true; start() }
        .onDisappear { visible = false; retire() }
        .onChange(of: scene) { _, phase in retire(); if phase == .active { start() } }
        .onChange(of: session.memberScoreReadIdentity) { _, _ in retire() }
        .onChange(of: selection.client.isCurrent) { _, valid in if !valid { retire() } }
        .cyDomainScreen(.player)
    }
    private func sessionLine(_ row: MemberScoreAppealRow) -> String {
        let session = row.sessionID.map { "#\($0)" } ?? "—"
        return "\(session) · #\(row.recordID)"
    }
    private func start() {
        guard visible, scene == .active else { return }; retire()
        guard selection.client.isCurrent else { return }
        let value = selection.client.makeCoordinator(); flow = value; owner = value.beginDetail(selection.row)
        load(readIntent())
    }
    private func readIntent() -> (MemberScoreAppealReadCoordinator, MemberScoreReadIntent)? {
        guard visible, scene == .active, let flow, let owner, let intent = flow.capture(owner) else { return nil }
        return (flow, intent)
    }
    private func load(_ read: (MemberScoreAppealReadCoordinator, MemberScoreReadIntent)?) {
        guard let (original, intent) = read, original.accepts(intent) else { return }
        Task { await original.loadDetail(intent: intent) }
    }
    private func retire() { if let owner { flow?.end(owner) }; flow = nil; owner = nil }
}
