import SwiftUI

/// Renders only the validated encounter projection. There is no role picker,
/// team-order inference or fallback to author configuration in player UI.
@MainActor struct JourneyRoleViewSection: View {
    @Environment(\.locale) private var locale
    @Bindable var model: JourneyRoleViewCoordinator
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Group {
            switch model.status {
            case .idle, .absent: EmptyView()
            case .loading:
                Section {
                    VStack(alignment: .leading, spacing: CYSpacing.md) {
                        CYSectionHeader("roleView.title")
                        CYSkeleton(label: "roleView.loading")
                    }
                    .listRowInsets(Self.gutter)
                }
            case .closed:
                Button { Task { await model.refresh() } } label: { Text("roleView.open").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("roleView.reopen")
                    .listRowInsets(Self.gutter)
                    .listRowBackground(Color.clear)
            case .unavailable:
                Section {
                    VStack(alignment: .leading, spacing: CYSpacing.md) {
                        CYSectionHeader("roleView.title")
                        Text("roleView.unavailable")
                            .cyText(.body)
                            .foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("roleView.unavailable")
                    }
                    .listRowInsets(Self.gutter)
                    Button { Task { await model.refresh() } } label: { Text("roleView.refresh").frame(maxWidth: .infinity) }
                        // Refresh is a secondary action (std-refs §5); the section's one primary is 打开 / Open.
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("roleView.refresh")
                        .e1ActionRow()
                }
            case .ready:
                if let meet = model.rendezvous { rendezvousSection(meet) }
                if let projection = model.projection {
                    Section {
                        VStack(alignment: .leading, spacing: CYSpacing.md) {
                            CYSectionHeader("roleView.title")
                            readyBody(projection)
                        }
                        .listRowInsets(Self.gutter)
                        Button { Task { await model.refresh() } } label: { Text("roleView.refresh").frame(maxWidth: .infinity) }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("roleView.refresh")
                            .e1ActionRow()
                        Button("roleView.close") { model.dismiss() }
                            .buttonStyle(.cy(.text, fullWidth: false))
                            .accessibilityIdentifier("roleView.close")
                            .e1ActionRow()
                    }
                    .privacySensitive()
                }
            }
        }
    }

    @ViewBuilder private func readyBody(_ projection: JourneyRoleProjection) -> some View {
        if projection.assignment == .missing {
            CYEmptyState(
                systemImage: "person.crop.circle.badge.questionmark",
                "roleView.missing",
                detail: "roleView.missingDetail",
                messageIdentifier: "roleView.missing"
            )
        } else {
            Group {
                if let own = projection.roleLabel { Text("roleView.yourRole \(own)") }
                else { Text(LocalizedStringKey("roleView.assignment." + projection.assignment.rawValue)) }
            }
            .font(.headline)
            .foregroundStyle(CYColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("roleView.assignment")
            if !projection.otherRoleLabels.isEmpty {
                LabeledContent("roleView.otherRole") {
                    Text(verbatim: LocaleDisplay.list(projection.otherRoleLabels, locale: locale))
                }
                .font(.body)
                .foregroundStyle(CYColor.textPrimary)
                .accessibilityIdentifier("roleView.otherRoles")
            }
            ForEach(projection.views) { view in
                // r17 L15: several clue pieces in one hand keep their role headings, like SOLO.
                roleCard(view, solo: projection.assignment == .solo || projection.views.count > 1)
            }
            if let pieces = projection.fragments {
                Text("roleView.fragments \(pieces.held) \(pieces.total)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roleView.fragments")
            } else if projection.assignment != .solo {
                Text("roleView.teammatesOther")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roleView.teammatesOther")
            }
        }
        Text("roleView.serverAssigned")
            .cyText(.meta)
            .foregroundStyle(CYColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func roleCard(_ view: JourneyRoleContent, solo: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            if solo {
                Group {
                    if let label = view.label { Text(verbatim: label) }
                    else { Text(LocalizedStringKey("roleView.assignment." + view.roleID)) }
                }
                .font(.headline)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("roleView.heading." + view.roleID)
            }
            if !view.title.isEmpty {
                Text(verbatim: view.title)
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roleView.title." + view.roleID)
            }
            if !view.body.isEmpty {
                Text(verbatim: view.body)
                    .cyText(.body)
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roleView.body." + view.roleID)
            }
            ForEach(view.items) { item in
                CYListRow(
                    verbatim: item.label.trimmingCharacters(in: .whitespacesAndNewlines),
                    meta: Self.itemMeta(item.text),
                    trailing: .none
                ) {
                    CYRowIcon(systemImage: "text.alignleft")
                }
                .accessibilityIdentifier("roleView.item." + view.roleID + "." + String(item.id))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, typeSize.isAccessibilitySize ? CYSpacing.sm : 0)
    }

    /// r17 L15 meeting point: gathering = who is here and who is still coming; open = the author's text.
    /// While gathering it re-reads every 8 s (mini-program `_meetT`); the server closes the station's check meanwhile.
    @ViewBuilder private func rendezvousSection(_ meet: JourneyRendezvous) -> some View {
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Group {
                    if meet.open { if let title = meet.title { Text(verbatim: title) } }
                    else { Text("roleView.meet.title \(meet.arrived) \(meet.total)") }
                }
                .cyText(.sectionTitle)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                if meet.open {
                    if let body = meet.body {
                        Text(verbatim: body).cyText(.body).foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if meet.timedOut { Text("roleView.meet.timedOut").font(.footnote).foregroundStyle(.secondary) }
                } else {
                    if !meet.waiting.isEmpty {
                        Text("roleView.meet.waiting \(meet.waiting.joined(separator: "、"))").cyText(.body)
                            .foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    }
                    if meet.waitSeconds > 0 { Text("roleView.meet.wait \(meet.waitMinutes)").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowInsets(Self.gutter)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roleView.meet")
        }
        .task(id: meet.open ? "open" : "wait") {
            while !Task.isCancelled, model.rendezvous?.open == false {
                try? await Task.sleep(nanoseconds: PlayerGapService.rendezvousRecheckSeconds * 1_000_000_000)
                guard !Task.isCancelled else { return }
                await model.recheckRendezvous()
            }
        }
    }

    private static var gutter: EdgeInsets {
        EdgeInsets(top: CYSpacing.md, leading: CYSpacing.pageHorizontal, bottom: CYSpacing.sm, trailing: CYSpacing.pageHorizontal)
    }

    /// An item without text keeps its label only; no "—" meta line.
    static func itemMeta(_ text: String) -> String? {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }
}

/// Stable, node-scoped host for chapter-inline gameplay. Its task is attached to
/// an actual stack, never an initially empty conditional Group.
@MainActor struct JourneyRoleViewInlineHost: View {
    @Bindable var model: JourneyRoleViewCoordinator
    let sessionIdentity: String?
    let runID: Int?
    let stateVersion: Int?
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) { JourneyRoleViewSection(model: model) }
            .frame(maxWidth: .infinity, alignment: .leading)
            .privacySensitive()
            .task(id: [sessionIdentity, runID.map(String.init), stateVersion.map(String.init)]) {
                await model.load(expectedRunID: runID, minimumStateVersion: stateVersion)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await model.load(expectedRunID: runID, minimumStateVersion: stateVersion) } }
                else { model.close() }
            }
            .onDisappear { model.close() }
    }
}
