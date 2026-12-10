import SwiftUI

/// The size sheet a player opens from an order (`SessionTeamCreateView`).
/// Live `cy-option-sheet` on the order detail: title 队伍人数, radio rows "N 人队伍"
/// (2 through the activity max, capped at 4), then 确定, which posts `api/team/create`.
/// Closing the sheet does not create a team. The order card keeps the invite-only switch.
@MainActor struct TeamCreateView: View {
    let activityID: Int
    /// Caller-passed invite-only flag. A started session is invite-only; this sheet does not ask again.
    let sessionStarted: Bool
    @StateObject private var model: TeamScreenModel
    @State private var selectedSize: Int?
    @State private var sheet = false
    @State private var createdTeamID: Int?
    @State private var toast: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.cyPalette) private var palette

    init(activityID: Int, coordinator: TeamCoordinator, sessionStarted: Bool = false) {
        self.activityID = activityID
        self.sessionStarted = sessionStarted
        _model = StateObject(wrappedValue: TeamScreenModel(coordinator))
    }

    var body: some View {
        Group {
            if let createdTeamID {
                TeamDetailView(lookup: .id(createdTeamID), coordinator: model.coordinator, makeCoordinator: { model.coordinator })
            } else {
                createHost
            }
        }
        .task { await reload() }
        .onDisappear { model.leave() }
        .themeDomain(.player)
    }

    private var createHost: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .accessibilityIdentifier("team.create")
            .cyGuardedBack(when: model.running) {}
            .onAppear { sheet = true }
            .onChange(of: model.coordinator.creation?.sizes ?? []) { _, sizes in
                if let selectedSize, !sizes.contains(selectedSize) { self.selectedSize = nil }
            }
            .cySheet(isPresented: $sheet, onDismiss: cancelled) {
                sizeSheet
                    .interactiveDismissDisabled(model.running)
                    .themeDomain(.player)
            }
    }

    private var sizeSheet: some View {
        CYSheet("team.size") {
            sheetBody
        } footer: {
            if model.coordinator.creation != nil {
                Button(action: submit) {
                    Text(verbatim: locale.pick("确定", "Confirm"))
                }
                .buttonStyle(.cy(.primary, busy: model.running))
                .disabled(selectedSize == nil || model.running)
                .accessibilityIdentifier("team.create.confirm")
            }
        }
        .accessibilityIdentifier("team.create.sheet")
        .cyToast(verbatimMessage: $toast, tone: .warning)
    }

    @ViewBuilder private var sheetBody: some View {
        if model.running && model.coordinator.creation == nil {
            CYSkeleton(variant: .formSection, label: "team.loading")
        } else if let context = model.coordinator.creation {
            VStack(spacing: 0) {
                ForEach(Array(context.sizes.enumerated()), id: \.element) { index, size in
                    sizeRow(size, last: index == context.sizes.count - 1)
                }
            }
            .accessibilityIdentifier("team.create.size")
        } else if model.coordinator.messageKey == "team.signIn" {
            CYEmptyState(systemImage: "person.crop.circle", "team.signIn", messageIdentifier: "team.signedOut")
        } else {
            CYErrorState("team.loadFailed") {
                Task { await reload() }
            }
        }
    }

    private func sizeRow(_ size: Int, last: Bool) -> some View {
        let selected = selectedSize == size
        let title = locale.pick("\(size) 人队伍", "\(size)-person team")
        return VStack(spacing: 0) {
            Button {
                selectedSize = size
            } label: {
                HStack(spacing: CYSpacing.md) {
                    Text(verbatim: title)
                        .cyText(.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CYSpacing.sm)
                    Image(systemName: selected ? "smallcircle.filled.circle" : "circle")
                        .cyText(.cardTitle)
                        .foregroundStyle(selected ? palette.selection : palette.textTertiary)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(CYListRowButtonStyle())
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("team.create.size.\(size)")
            if !last {
                Rectangle()
                    .fill(palette.borderSubtle)
                    .frame(height: CYDS.Size.hairline)
                    .accessibilityHidden(true)
            }
        }
    }

    /// 确定 posts the existing create request. The sheet stays up so a failure toast is visible; success opens the team.
    private func submit() {
        guard let context = model.coordinator.creation,
              let size = selectedSize, context.sizes.contains(size) else { return }
        guard !model.actionLocked else {
            toast = failureText
            return
        }
        let permit = model.captureRun()
        Task { await send(context, size: size, permit: permit) }
    }

    private func send(_ context: TeamCreationContext, size: Int, permit: TeamScreenModel.RunPermit) async {
        let finished = await model.run(permit: permit) {
            model.prepare(.create(context: context, size: size, inviteOnly: sessionStarted))
            guard let review = model.coordinator.review, case .create = review.action else { return }
            await model.coordinator.confirm(review)
        }
        guard finished else { return }
        if let id = model.coordinator.completedTeamID, id > 0,
           model.coordinator.writeState == .acknowledged || model.coordinator.writeState == .simulated {
            createdTeamID = id
            sheet = false
        } else {
            toast = failureText
        }
    }

    private var failureText: String {
        let server = model.coordinator.rejectionMessage?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !server.isEmpty { return server }
        if model.coordinator.writeState == .unknown {
            return locale.pick("网络异常，请稍后重试", "Network error. Try again later.")
        }
        return locale.pick("创建队伍失败，请稍后重试", "Couldn't create the team. Try again later.")
    }

    private func cancelled() {
        guard createdTeamID == nil, !model.running else { return }
        dismiss()
    }

    private func reload() async {
        await model.run { await model.coordinator.loadCreation(ownerID: activityID) }
    }
}
