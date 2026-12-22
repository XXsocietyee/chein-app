import CheinRoute
import SwiftUI

/// Team run section of the hint dialog and run header (contract §4 / §25.1).
/// Hints, skips, live shared timer countdown, and single `teamScore` belong to the whole team.
/// No client points or money are spent or written here.
@MainActor struct TeamPoolHintSection: View {
    @Bindable var model: TeamPoolHintModel
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var confirmingSkip = false

    /// Counts and the hint / skip pair stack at accessibility sizes so labels never break mid-word.
    private var rowLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
    }


    var body: some View {
        GroupBox {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("teamPool.title").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityHint(Text(verbatim: appLocalized("teamPool.rules", locale: locale)))
                Spacer()
                if let pool = model.pool {
                    Text(verbatim: appLocalized("teamPool.totalScore \(Self.scoreText(pool))", locale: locale))
                        .font(.subheadline).monospacedDigit()
                        .accessibilityIdentifier("teamPool.score")
                        .accessibilityLabel(Text(verbatim: appLocalized("teamPool.totalScore.label", locale: locale)))
                        .accessibilityValue(Text(verbatim: Self.scoreText(pool)))
                }
            }
            if let pool = model.pool {
                rowLayout {
                    if let left = pool.hintsLeft, let total = pool.hintsTotal {
                        Text("teamPool.hintsLeft \(left) \(total)").accessibilityLabel(Text("teamPool.hintsLeft.a11y \(left) \(total)")).accessibilityIdentifier("teamPool.hintsLeft")
                    }
                    if let left = pool.skipsLeft, let total = pool.skipsTotal {
                        Text("teamPool.skipsLeft \(left) \(total)").accessibilityLabel(Text("teamPool.skipsLeft.a11y \(left) \(total)")).accessibilityIdentifier("teamPool.skipsLeft")
                    }
                    if let solved = pool.solvedNodeIds {
                        Text(verbatim: appLocalized("teamPool.solved \(solved.count)", locale: locale))
                            .accessibilityIdentifier("teamPool.solvedCount")
                    }
                }
                .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)

                teamTimerRow(pool)
            }

            if let hint = model.hint {
                VStack(alignment: .leading, spacing: 4) {
                    Text("teamPool.hintLevel \(hint.level)").font(.subheadline).foregroundStyle(.secondary)
                    Text(verbatim: hint.content)
                        .font(hint.type == "LETTER" || hint.type == "DIGIT" ? Font.title.bold() : Font.body)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("teamPool.hint")
                    if model.coveredByTeam {
                        Text("teamPool.coveredByTeam").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } else if model.canRecover && model.notice == .unknown {
                Button { Task { await model.recover() } } label: { Text("teamPool.keepChecking") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("teamPool.recover")
            } else {
                rowLayout {
                    Button { Task { await model.requestHint() } } label: { Text("teamPool.useHint") }
                        .buttonStyle(.cy(.secondary))
                        .disabled(!model.canRequestHint)
                        .accessibilityIdentifier("teamPool.useHint")
                        .accessibilityLabel(Text("teamPool.useHint"))
                        .accessibilityHint(hintCountHint)
                    Button { confirmingSkip = true } label: { Text(verbatim: appLocalized("teamPool.teamSkip", locale: locale)) }
                        .buttonStyle(.cy(.secondary))
                        .disabled(!model.canRequestSkip)
                        .accessibilityIdentifier("teamPool.useSkip")
                        .accessibilityLabel(Text(verbatim: appLocalized("teamPool.teamSkip", locale: locale)))
                        .accessibilityHint(Text(verbatim: appLocalized("teamPool.skip.cost", locale: locale)))
                }
            }

            if model.skipResult != nil || model.isNodeSolvedByTeam {
                Text(verbatim: model.skippedByTeam
                     ? appLocalized("teamPool.skippedByTeammate", locale: locale)
                     : appLocalized("teamPool.skipApplied", locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("teamPool.skipped")
            }

            if let notice = model.notice { noticeText(notice) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("teamPool.section")
        .accessibilityLabel(Text("teamPool.title"))
        // G11: the skip confirm is a sheet with pinned buttons (was a system action sheet); same copy and identifier.
        .modifier(PlayResolvedConfirmSheet(
            isPresented: $confirmingSkip,
            title: appLocalized("teamPool.skip.confirmTitle", locale: locale),
            message: appLocalized("teamPool.skip.cost", locale: locale),
            confirmTitle: appLocalized("teamPool.skip.confirmAction", locale: locale),
            cancelTitle: appLocalized("action.cancel", locale: locale),
            identifier: "teamPool.skip",
            onConfirm: { Task { await model.requestSkip() } }
        ))
    }

    @ViewBuilder private func teamTimerRow(_ pool: TeamPoolSnapshot) -> some View {
        if let limit = pool.timerLimitSec, limit > 0 {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if pool.isTimerExpired(at: context.date) {
                    Text("teamPool.timerExpired")
                        .font(.subheadline).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("teamPool.timerExpired")
                        .accessibilityLabel(Text("teamPool.timerExpired"))
                } else if let remaining = pool.remainingTimerSeconds(at: context.date) {
                    let line = appLocalized("teamPool.timerRemaining \(Self.formatDuration(remaining))", locale: locale)
                    Text(verbatim: line)
                        .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                        .accessibilityIdentifier("teamPool.timerRemaining")
                        .accessibilityLabel(Text(verbatim: line))
                        .accessibilityValue(Text(verbatim: Self.formatDuration(remaining)))
                } else if model.canStartTimer {
                    let line = appLocalized("teamPool.timerStart \(Self.formatDuration(limit))", locale: locale)
                    Button { Task { await model.startTimer() } } label: {
                        Text(verbatim: line)
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("teamPool.timerStart")
                    .accessibilityLabel(Text(verbatim: line))
                    .accessibilityHint(Text(verbatim: appLocalized("teamPool.rules", locale: locale)))
                }
            }
        }
    }

    static func scoreText(_ pool: TeamPoolSnapshot) -> String {
        pool.teamScore.map(String.init) ?? "—"
    }

    private var hintCountHint: Text {
        if let left = model.pool?.hintsLeft, let total = model.pool?.hintsTotal {
            return Text("teamPool.hintsLeft.a11y \(left) \(total)")
        }
        return Text("teamPool.unknown")
    }

    static func formatDuration(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func noticeText(_ notice: TeamPoolHintModel.Notice) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Group {
                switch notice {
                case .exhausted: Text("teamPool.exhausted")
                case .timerExpired: Text("teamPool.timerExpired")
                case .timerDisabled: Text(verbatim: appLocalized("teamPool.timerDisabled", locale: locale))
                case .disabled, .unavailable: Text("teamPool.unavailable")
                case .hintUnavailable: Text("teamPool.hintUnavailable")
                case .notMember: Text("teamPool.notMember")
                case .nodeNotFound: Text(verbatim: appLocalized("teamPool.nodeNotFound", locale: locale))
                case .requestConflict: Text(verbatim: appLocalized("teamPool.requestConflict", locale: locale))
                case .unknown: Text("teamPool.unknown")
                case .failed: Text("teamPool.failed")
                }
            }
            .font(.subheadline).foregroundStyle(CYColor.dangerText)
            .accessibilityIdentifier("teamPool.notice")
            if notice == .unknown || notice == .failed,
               let row = RequestReferenceRow(pathFragment: "/api/team/pool") { row }
        }
    }
}

/// Run-level team shared resource bar mounted on `PlayExperienceView` (`orientationList`) for §25.1.
@MainActor struct TeamPoolRunStatusSection: View {
    @Bindable var model: TeamPoolHintModel
    @Environment(\.locale) private var locale


    var body: some View {
        if let pool = model.pool, pool.enabled {
            Section {
                HStack {
                    Label {
                        Text(verbatim: appLocalized("teamPool.totalScore.label", locale: locale))
                    } icon: {
                        Image(systemName: "person.3.fill")
                    }
                    Spacer()
                    Text(verbatim: TeamPoolHintSection.scoreText(pool))
                        .font(.headline).monospacedDigit()
                        .accessibilityIdentifier("teamPool.run.score")
                        .accessibilityLabel(Text(verbatim: appLocalized("teamPool.totalScore.label", locale: locale)))
                        .accessibilityValue(PageTemplateVoiceOver.spoken(TeamPoolHintSection.scoreText(pool), locale: locale))
                }
                HStack(spacing: 12) {
                    if let left = pool.hintsLeft, let total = pool.hintsTotal {
                        Text("teamPool.hintsLeft \(left) \(total)").accessibilityLabel(Text("teamPool.hintsLeft.a11y \(left) \(total)"))
                    }
                    if let left = pool.skipsLeft, let total = pool.skipsTotal {
                        Text("teamPool.skipsLeft \(left) \(total)").accessibilityLabel(Text("teamPool.skipsLeft.a11y \(left) \(total)"))
                    }
                    if let solved = pool.solvedNodeIds {
                        Text(verbatim: appLocalized("teamPool.run.solved \(solved.count)", locale: locale))
                    }
                }
                .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)

                if let limit = pool.timerLimitSec, limit > 0 {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        if pool.isTimerExpired(at: context.date) {
                            Text("teamPool.timerExpired")
                                .foregroundStyle(CYColor.dangerText)
                        } else if let remaining = pool.remainingTimerSeconds(at: context.date) {
                            Text(verbatim: appLocalized("teamPool.timerRemaining \(TeamPoolHintSection.formatDuration(remaining))", locale: locale))
                                .monospacedDigit()
                                .accessibilityIdentifier("teamPool.run.timer")
                        } else if model.canStartTimer {
                            Button { Task { await model.startTimer() } } label: {
                                Text(verbatim: appLocalized("teamPool.timerStart \(TeamPoolHintSection.formatDuration(limit))", locale: locale))
                            }
                            .accessibilityIdentifier("teamPool.run.timerStart")
                        }
                    }
                }
                Text(verbatim: appLocalized("teamPool.rules", locale: locale))
                    .font(.footnote).foregroundStyle(.secondary)
            } header: {
                Text("teamPool.title")
            }
            .accessibilityIdentifier("teamPool.run.section")
            .accessibilityLabel(Text("teamPool.title"))
            .accessibilityValue(PageTemplateVoiceOver.spoken(TeamPoolHintSection.scoreText(pool), locale: locale))
            .accessibilityHint(Text(verbatim: appLocalized("teamPool.rules", locale: locale)))
        }
    }
}

extension AppSession {
    /// The team pool for one stop (or `nodeID == 0` for run-level shared score/timer/pool bar) of a run.
    func teamPoolHint(topicID: Int?, nodeID: Int, runTeamID: Int? = nil) -> TeamPoolHintModel? {
        // 1.0: the team pool is not served (`api/team/pool*`, CheinUnservedFeature.teamPool). No model: the help section,
        // the run status and the read the station page sends on opening all stay away.
        guard CheinUnservedFeature.teamPool.isShown else { return nil }
        guard let topicID, topicID > 0, nodeID >= 0, let configuration = regionalConfiguration?.apiConfiguration,
              let context = currentRuntimeDependencyContext, composition.playerWriteGrant(context) != nil else { return nil }
        let service = TeamPoolService(configuration: configuration, transport: runtimeHTTPTransport, token: { [weak self] in
            guard let self, self.currentRuntimeDependencyContext == context else { return nil }
            return self.token
        })
        let teams = makeTeamCoordinator()
        return TeamPoolHintModel(service: service, nodeID: Int64(nodeID)) { [weak self] in
            guard self?.currentRuntimeDependencyContext == context else { return nil }
            if let runTeamID, runTeamID > 0 { return Int64(runTeamID) }
            await teams.loadTeams()
            let live: [TeamStatus] = [.recruiting, .full, .inProgress]
            return teams.teams.first { $0.ownerType == 1 && $0.ownerID == topicID && live.contains($0.status) }.map { Int64($0.id) }
        }
    }
}
