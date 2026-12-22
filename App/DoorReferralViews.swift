import SwiftUI

@MainActor struct DoorInviterSheet: View {
    let session: DoorReferralSession
    let queue: DoorReferralQueue
    let enabled: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var input = ""
    @State private var busy = false
    @State private var review = false
    @State private var errorKey: String?
    @State private var task: Task<Void, Never>?
    private var canReview: Bool {
        enabled && !busy && session.restored && session.accountID != nil && DoorParsing.inviter(input) != nil && DoorParsing.inviter(input) != session.accountID
    }
    var body: some View {
        NavigationStack {
            Form {
                Section { CYHeroHeader("door.inviter.title") }.e1HeroRow()
                Section {
                    Text("door.inviter.once")
                        .cyText(.body)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    TextField("door.inviter.placeholder", text: $input)
                        .keyboardType(.numberPad).accessibilityIdentifier("door.inviter.input")
                        .disabled(busy)
                    if let errorKey {
                        CYStatusChip(LocalizedStringKey(errorKey), tone: .danger, systemImage: "exclamationmark.triangle")
                            .accessibilityIdentifier("door.inviter.error")
                    }
                    if !enabled {
                        CYStatusChip("door.disabled", tone: .warning, systemImage: "lock")
                    }
                    if busy { CYSkeleton().accessibilityHidden(true) }
                }
                Section {
                    CYPillButton("door.inviter.review") { review = true }
                        .disabled(!canReview)
                        .accessibilityIdentifier("door.inviter.review")
                        .e1ActionRow()
                }
            }
            .formStyle(.grouped)
            .cyGroupedSurface()
            .cyHeroScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("door.close") { task?.cancel(); dismiss() } } }
        }
        .cyRevolutConfirmModal(
            isPresented: $review,
            title: appLocalized("door.inviter.once", locale: locale),
            primaryTitle: appLocalized("door.inviter.confirm", locale: locale),
            secondaryTitle: appLocalized("door.cancel", locale: locale),
            isBusy: busy,
            onPrimary: {
                review = false
                let scope = session; busy = true; errorKey = nil
                task = Task { @MainActor in
                    do { try await queue.manualBind(input)
                        guard !Task.isCancelled, scope == session else { return }; dismiss()
                    } catch DoorReferralFailure.rejected { errorKey = "door.inviter.remoteFailure" }
                    catch DoorReferralFailure.disabled { errorKey = "door.disabled" }
                    catch DoorReferralFailure.invalid { errorKey = "door.inviter.invalid" }
                    catch { errorKey = "door.inviter.unknown" }
                    busy = false
                }
            },
            onSecondary: {
                review = false
            }
        )
        .onChange(of: session) { _, _ in task?.cancel(); review = false; input = ""; dismiss() }
        .onDisappear { task?.cancel() }
        .interactiveDismissDisabled(busy)
    }
}

#if DEBUG
#endif
