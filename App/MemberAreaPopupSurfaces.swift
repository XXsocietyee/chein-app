import SwiftUI

/// Bilingual helpers for member/settings/wallet/orders/tickets/coupons popups.
/// zh-Hans copy comes verbatim from the mini-program (`chengyinhub-xcx`).
enum MemberPopupCopy {
    static func text(_ zh: String, _ en: String, locale: Locale) -> String {
        locale.language.languageCode?.identifier == "zh" ? zh : en
    }

    static func table(_ key: String.LocalizationValue, table: String, locale: Locale) -> String {
        String(localized: LocalizedStringResource(key, table: table, locale: locale))
    }
}

/// Sign-out confirmation (`account.logout`, `pages/shezhi/shezhi.js:317` + `utils/danger-actions.js:1179`).
/// Design P1 G-047: the system action sheet (Settings › Sign Out), not a custom sheet. `presenting` carries the
/// account snapshot captured when the row was tapped, so the confirm acts on exactly that sign-in.
struct MemberSignOutConfirmation<Expected>: ViewModifier {
    let isPresented: Binding<Bool>
    let expected: Expected?
    let message: LocalizedStringKey
    let confirmIdentifier: String
    let onConfirm: (Expected) -> Void

    func body(content: Content) -> some View {
        content.cyDialogSheet(Text("auth.signOutConfirm"), isPresented: isPresented,
                                   titleVisibility: .visible, presenting: expected) { value in
            Button(role: .destructive) { onConfirm(value) } label: { Text("auth.signOut") }
                .accessibilityIdentifier(confirmIdentifier)
            Button(role: .cancel) {} label: { Text("action.cancel") }
                .accessibilityIdentifier(confirmIdentifier.replacingOccurrences(of: ".confirm", with: ".cancel"))
        } message: { _ in
            Text(message)
        }
    }
}

extension View {
    /// Presents the system sign-out confirmation while `isPresented` is true and `expected` is non-nil.
    func memberSignOutConfirmation<Expected>(isPresented: Binding<Bool>, presenting expected: Expected?,
                                             message: LocalizedStringKey = "memberPopup.signOut.message",
                                             confirmIdentifier: String,
                                             onConfirm: @escaping (Expected) -> Void) -> some View {
        modifier(MemberSignOutConfirmation(isPresented: isPresented, expected: expected, message: message,
                                           confirmIdentifier: confirmIdentifier, onConfirm: onConfirm))
    }
}

/// Cancel account deregistration confirmation (`account.deregister.cancel`, `utils/danger-actions.js:1191`).
struct MemberDeregistrationCancelConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: MemberPopupCopy.table("compliance.cancelReview", table: "AccountCompliance", locale: locale),
            message: appLocalized("memberPopup.deregistrationCancelConfirmSheet.1", locale: locale),
            confirmTitle: MemberPopupCopy.table("compliance.cancelApplication", table: "AccountCompliance", locale: locale),
            isDestructive: true,
            confirmIdentifier: "compliance.cancel.confirm",
            consequences: [
                CYConfirmConsequence(
                    systemImage: "checkmark.circle",
                    text: appLocalized("memberPopup.deregistrationCancelConfirmSheet.2", locale: locale)),
                CYConfirmConsequence(
                    systemImage: "arrow.uturn.left",
                    text: appLocalized("memberPopup.deregistrationCancelConfirmSheet.3", locale: locale))
            ],
            onConfirm: onConfirm
        )
    }
}

/// Submit account deregistration confirmation (`account.deregister.submit`, `utils/deregister-flow.js`).
struct MemberDeregistrationSubmitConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("compliance.confirmSheet.title", locale: locale),
            message: appLocalized("compliance.confirmSheet.message", locale: locale),
            confirmTitle: appLocalized("compliance.confirmSheet.action", locale: locale),
            isDestructive: true,
            confirmIdentifier: "compliance.submit.confirm",
            consequences: [
                CYConfirmConsequence(
                    systemImage: "hourglass",
                    text: appLocalized("memberPopup.deregistrationSubmitConfirmSheet.1", locale: locale)),
                CYConfirmConsequence(
                    systemImage: "exclamationmark.triangle",
                    text: appLocalized("memberPopup.deregistrationSubmitConfirmSheet.2", locale: locale))
            ],
            onConfirm: onConfirm
        )
    }
}

/// Marketing channel opt-in/out confirmation (`pages/shezhi/marketing/index.wxml`).
struct MemberMarketingConsentConfirmSheet: View {
    @Environment(\.locale) private var locale
    let merchantName: String?
    let channelKey: String.LocalizationValue
    let optedIn: Bool
    let onConfirm: () -> Void

    var body: some View {
        let name = merchantName ?? appLocalized("compliance.merchant", locale: locale)
        let channel = appLocalized(channelKey, locale: locale)
        MemberConfirmSheet(
            title: MemberPopupCopy.table("compliance.marketing.review", table: "MarketingConsentOriginalPresentation", locale: locale),
            message: "\(name) · \(channel)",
            confirmTitle: MemberPopupCopy.table(
                optedIn ? "compliance.marketing.confirmOptIn" : "compliance.marketing.confirmOptOut",
                table: "MarketingConsentOriginalPresentation",
                locale: locale),
            isDestructive: !optedIn,
            confirmIdentifier: "compliance.marketing.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Favorites & recommendations explanation sheet (`member.favorites.recommendNote`).
struct MemberFavoritesRecommendNoteSheet: View {
    @Environment(\.locale) private var locale
    let onDismiss: () -> Void

    /// Liquid Dark compact explainer (std-refs §8, 1711): centred bold title, body in text2, one white "Got it" pinned
    /// above the safe area. The host's `.cySheet()` owns detents and the grabber (no ✕ on a detented sheet).
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text(verbatim: MemberPopupCopy.table("member.favorites.recommendNote.title", table: "MemberProfile", locale: locale))
                    .cyText(.sheetTitle)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("member.favorites.recommendNote.body", tableName: "MemberProfile")
                    .cyText(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, 32)
        }
        .cyLiquidCanvas()
        .cyBottomCTA {
            Button { onDismiss() } label: {
                Text("member.favorites.recommendNote.dismiss", tableName: "MemberProfile")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("member.favorites.recommendNote.dismiss")
        }
    }
}

/// Confirm unlike in liked topics (`subpackageMember/components/cy/scene-route-content/index.js:350`).
struct MemberTopicUnlikeConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: MemberPopupCopy.table("member.unlike.confirmTitle", table: "MemberProfile", locale: locale),
            message: MemberPopupCopy.table("member.unlike.confirmMessage", table: "MemberProfile", locale: locale),
            confirmTitle: MemberPopupCopy.table("member.unlike.confirm", table: "MemberProfile", locale: locale),
            isDestructive: true,
            confirmIdentifier: "member.unlike.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Abandon unsubmitted bank withdrawal details (`subpackageA/pages/assetcenter/earnings/index.js:294`).
struct MemberBankWithdrawalDiscardConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("memberPopup.bankWithdrawalDiscardConfirmSheet.1", locale: locale),
            message: appLocalized("memberPopup.bankWithdrawalDiscardConfirmSheet.2", locale: locale),
            confirmTitle: appLocalized("bank.withdrawal.discard", locale: locale),
            isDestructive: true,
            confirmIdentifier: "bank.withdrawal.discard.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Confirm merchant swap on free-explore bundle (`subpackageMember/free-explore/index.js:265`).
struct MemberBundleSwapConfirmSheet: View {
    @Environment(\.locale) private var locale
    let merchantName: String
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("memberPopup.bundleSwapConfirmSheet.1", locale: locale),
            message: String(format: appLocalized("memberPopup.bundleSwapConfirmSheet.2", locale: locale), locale: locale, merchantName),
            confirmTitle: appLocalized("memberPopup.bundleSwapConfirmSheet.confirm", locale: locale),
            isDestructive: false,
            confirmIdentifier: "freeExplore.swap.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Confirm submitting report appeal (`subpackageMember/report-detail/index.wxml:55`).
struct MemberReportAppealConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("memberPopup.reportAppealConfirmSheet.1", locale: locale),
            message: appLocalized("memberPopup.reportAppealConfirmSheet.2", locale: locale),
            confirmTitle: appLocalized("memberPopup.reportAppealConfirmSheet.3", locale: locale),
            isDestructive: false,
            confirmIdentifier: "report.appeal.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Confirm showing short-lived dynamic coupon code (`CouponCodeView`).
struct MemberCouponShowConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("couponCode.review", locale: locale),
            message: appLocalized("couponCode.review.detail", locale: locale),
            confirmTitle: appLocalized("couponCode.show", locale: locale),
            isDestructive: false,
            confirmIdentifier: "couponCode.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Discard coupon draft edit confirmation (`subpackageMember/couponInfo/couponInfo.js:208`).
struct MemberCouponDiscardConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("couponManagement.discardTitle", locale: locale),
            message: appLocalized("memberPopup.couponDiscardConfirmSheet.1", locale: locale),
            confirmTitle: appLocalized("couponManagement.discard", locale: locale),
            isDestructive: true,
            confirmIdentifier: "couponManagement.discard.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Stop issuing merchant coupon modal (`merchant.coupon.stop`, `subpackageMember/coupon/coupon.js:232`).
struct MemberCouponStopConfirmModal: View {
    @Environment(\.locale) private var locale
    let couponName: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        MemberConfirmAlert(
            title: String(format: appLocalized("memberPopup.couponStopConfirmModal.1", locale: locale), locale: locale, couponName),
            message: appLocalized("memberPopup.couponStopConfirmModal.2", locale: locale),
            consequences: [
                CYConfirmConsequence(
                    systemImage: "ticket",
                    text: appLocalized("memberPopup.couponStopConfirmModal.3", locale: locale)),
                CYConfirmConsequence(
                    systemImage: "exclamationmark.triangle",
                    text: appLocalized("memberPopup.couponStopConfirmModal.4", locale: locale))
            ],
            cancelTitle: appLocalized("action.cancel", locale: locale),
            confirmTitle: appLocalized("memberPopup.couponStopConfirmModal.5", locale: locale),
            isDestructive: true,
            confirmIdentifier: "couponManagement.stopModal.confirm",
            cancelIdentifier: "couponManagement" + ".stopModal.cancel",
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// Withdraw invoice application confirmation (`subpackageMember/invoice/base.js:162`).
struct MemberInvoiceWithdrawConfirmSheet: View {
    @Environment(\.locale) private var locale
    let confirmIdentifier: String
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: MemberPopupCopy.table("withdrawConfirm", table: "InvoiceLaunchUI", locale: locale),
            message: appLocalized("memberPopup.invoiceWithdrawConfirmSheet.1", locale: locale),
            confirmTitle: MemberPopupCopy.table("withdraw", table: "InvoiceLaunchUI", locale: locale),
            isDestructive: true,
            confirmIdentifier: confirmIdentifier,
            onConfirm: onConfirm
        )
    }
}

/// Delete invoice title confirmation (`subpackageMember/invoice-titles/index.js:49`).
struct MemberInvoiceTitleDeleteConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: MemberPopupCopy.table("deleteConfirm", table: "InvoiceLaunchUI", locale: locale),
            message: appLocalized("memberPopup.invoiceTitleDeleteConfirmSheet.1", locale: locale),
            confirmTitle: MemberPopupCopy.table("delete", table: "InvoiceLaunchUI", locale: locale),
            isDestructive: true,
            confirmIdentifier: "invoice.title.delete.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Delete all NPC chat logs confirmation (`ai.npc.chatData.delete`, `utils/danger-actions.js:789`).
struct MemberNPCLogDeleteConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: MemberPopupCopy.table("npcLogDelete.confirmTitle", table: "NPCChatLogDeletion", locale: locale),
            message: MemberPopupCopy.table("npcLogDelete.confirmMessage", table: "NPCChatLogDeletion", locale: locale),
            confirmTitle: MemberPopupCopy.table("npcLogDelete.confirm", table: "NPCChatLogDeletion", locale: locale),
            isDestructive: true,
            confirmIdentifier: "npcLogDelete.confirm",
            consequences: [
                CYConfirmConsequence(
                    systemImage: "trash",
                    text: appLocalized("memberPopup.nPCLogDeleteConfirmSheet.1", locale: locale)),
                CYConfirmConsequence(
                    systemImage: "info.circle",
                    text: appLocalized("memberPopup.nPCLogDeleteConfirmSheet.2", locale: locale)),
                CYConfirmConsequence(
                    systemImage: "exclamationmark.triangle",
                    text: appLocalized("memberPopup.nPCLogDeleteConfirmSheet.3", locale: locale))
            ],
            onConfirm: onConfirm
        )
    }
}

/// Orient-score action confirmation (`subpackageMember/orient-score/index.js:186,217,284`).
struct MemberOrientScoreConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("orientScore.review.confirmTitle", locale: locale),
            message: appLocalized("memberPopup.orientScoreConfirmSheet.1", locale: locale),
            confirmTitle: appLocalized("orientScore.review.send", locale: locale),
            isDestructive: false,
            confirmIdentifier: "orientScore.review.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Profile editor & draft discard confirmations (`ProfileEditView`, `ProfileDraftReviewSection`, `ProfileAvatarDraftSection`).
struct MemberProfileDiscardConfirmSheet: View {
    enum Kind { case exitDiscard, reloadDiscard, reviewRestore, avatarDiscard }

    @Environment(\.locale) private var locale
    let kind: Kind
    let onCancel: (() -> Void)?
    let onConfirm: () -> Void

    init(kind: Kind, onCancel: (() -> Void)? = nil, onConfirm: @escaping () -> Void) {
        self.kind = kind
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    var body: some View {
        switch kind {
        case .exitDiscard:
            MemberConfirmSheet(
                title: appLocalized("profile.exitDiscard.title", locale: locale),
                message: appLocalized("profile.exitDiscard.message", locale: locale),
                confirmTitle: appLocalized("profile.exitDiscard.confirm", locale: locale),
                isDestructive: true,
                confirmIdentifier: "profile.exitDiscard.confirm",
                onCancel: onCancel,
                onConfirm: onConfirm
            )
        case .reloadDiscard:
            MemberConfirmSheet(
                title: appLocalized("profile.reloadDiscard.title", locale: locale),
                message: appLocalized("profile.reloadDiscard.message", locale: locale),
                confirmTitle: appLocalized("profile.reloadDiscard.confirm", locale: locale),
                isDestructive: true,
                confirmIdentifier: "profile.reloadDiscard.confirm",
                onCancel: onCancel,
                onConfirm: onConfirm
            )
        case .reviewRestore:
            MemberConfirmSheet(
                title: appLocalized("profile.reviewRestore.title", locale: locale),
                message: appLocalized("profile.reviewRestore.message", locale: locale),
                confirmTitle: appLocalized("profile.reviewRestore.confirm", locale: locale),
                isDestructive: true,
                confirmIdentifier: "profile.reviewRestore.confirm",
                cancelIdentifier: "profile" + ".reviewRestore.cancel",
                onCancel: onCancel,
                onConfirm: onConfirm
            )
        case .avatarDiscard:
            MemberConfirmSheet(
                title: appLocalized("profile.avatar.discardTitle", locale: locale),
                message: appLocalized("memberPopup.profileDiscardConfirmSheet.1", locale: locale),
                confirmTitle: appLocalized("profile.avatar.discard", locale: locale),
                isDestructive: true,
                confirmIdentifier: "profile.avatar.discard.confirm",
                onCancel: onCancel,
                onConfirm: onConfirm
            )
        }
    }
}

/// Delete participant confirmation (`address.delete`, `utils/danger-actions.js:913`).
struct MemberParticipantDeleteConfirmSheet: View {
    @Environment(\.locale) private var locale
    let summary: String
    let onCancel: (() -> Void)?
    let onConfirm: () -> Void

    init(summary: String, onCancel: (() -> Void)? = nil, onConfirm: @escaping () -> Void) {
        self.summary = summary
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    var body: some View {
        let bodyText = summary.isEmpty
            ? appLocalized("participant.list.deleteBody", locale: locale)
            : summary + "\n\n" + appLocalized("participant.list.deleteBody", locale: locale)
        MemberConfirmSheet(
            title: appLocalized("participant.list.deleteTitle", locale: locale),
            message: bodyText,
            confirmTitle: appLocalized("participant.list.deleteConfirm", locale: locale),
            isDestructive: true,
            confirmIdentifier: "participant.list.delete.confirm",
            consequences: [
                CYConfirmConsequence(
                    systemImage: "exclamationmark.triangle",
                    text: appLocalized("participant.list.deleteIrreversible", locale: locale)),
                CYConfirmConsequence(
                    systemImage: "calendar",
                    text: appLocalized("participant.list.deleteKeepsRegistration", locale: locale))
            ],
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// Submit complaint confirmation (`subpackageMember/complaint/index.js:304`).
struct MemberComplaintSubmitConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("profile.complaint.submit.confirmTitle", locale: locale),
            message: appLocalized("profile.complaint.submit.confirmBody", locale: locale),
            confirmTitle: appLocalized("profile.complaint.submit.action", locale: locale),
            isDestructive: false,
            confirmIdentifier: "profile.complaint.submit.confirm",
            onConfirm: onConfirm
        )
    }
}

/// Discard confirmation when leaving a dirty settings screen (`pages/shezhi/shezhi.wxml:91`).
struct MemberSettingsSceneDiscardModal: View {
    @Environment(\.locale) private var locale
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmAlert(
            title: appLocalized("memberPopup.settingsSceneDiscardModal.1", locale: locale),
            message: appLocalized("memberPopup.settingsSceneDiscardModal.2", locale: locale),
            cancelTitle: appLocalized("memberPopup.settingsSceneDiscardModal.3", locale: locale),
            confirmTitle: appLocalized("memberPopup.settingsSceneDiscardModal.4", locale: locale),
            isDestructive: true,
            confirmIdentifier: "memberPopup.sceneDiscard.confirm",
            cancelIdentifier: "memberPopup.sceneDiscard.cancel",
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// Option sheet choosing among multiple owned clubs from Settings (`pages/shezhi/shezhi.js:123`).
struct MemberSettingsClubPickerSheet: View {
    @Environment(\.locale) private var locale
    let clubs: [ClubRecord]
    let onSelect: (ClubRecord) -> Void
    let onClose: () -> Void

    var body: some View {
        MemberOptionSheet(
            title: appLocalized("memberPopup.settingsClubPickerSheet.1", locale: locale),
            items: clubs.map { club in
                CYOptionSheetItem(
                    id: club.id,
                    title: club.name,
                    subtitle: club.city,
                    systemImage: "flag"
                )
            },
            onSelect: { selectedID in
                if let match = clubs.first(where: { $0.id == selectedID }) {
                    onSelect(match)
                }
            },
            onClose: onClose
        )
    }
}

/// Option sheet for AI chat records (`subpackageMember/components/cy/ai-chat-records/index.wxml:1`).
struct MemberAIChatRecordsOptionSheet: View {
    @Environment(\.locale) private var locale
    let onSelect: (NPCChatRecordsOption) -> Void
    let onClose: () -> Void

    var body: some View {
        MemberOptionSheet(
            title: appLocalized("memberPopup.aIChatRecordsOptionSheet.1", locale: locale),
            items: [
                CYOptionSheetItem(
                    id: .view,
                    title: appLocalized("memberPopup.aIChatRecordsOptionSheet.2", locale: locale),
                    systemImage: "doc.text.magnifyingglass"
                ),
                CYOptionSheetItem(
                    id: .export,
                    title: appLocalized("memberPopup.aIChatRecordsOptionSheet.3", locale: locale),
                    systemImage: "square.and.arrow.up"
                ),
                CYOptionSheetItem(
                    id: .clear,
                    title: appLocalized("memberPopup.aIChatRecordsOptionSheet.4", locale: locale),
                    systemImage: "trash",
                    isDanger: true
                ),
            ],
            onSelect: onSelect,
            onClose: onClose
        )
    }
}

/// Full-screen / large detent DS sheet hosting merchant NPC chat plus export and clear controls
/// (`subpackageMember/components/cy/npc-chat/index.wxml:9`).
struct MemberMerchantNPCChatSheet<Content: View>: View {
    @Environment(\.locale) private var locale
    let title: String
    let onExport: (() async -> Void)?
    let onClear: (() async -> Void)?
    let onClose: () -> Void
    let content: Content

    @State private var confirmsClear = false

    init(
        title: String,
        onExport: (() async -> Void)? = nil,
        onClear: (() async -> Void)? = nil,
        onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.onExport = onExport
        self.onClear = onClear
        self.onClose = onClose
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 12) {
            // Full-height sheet header (no NavigationStack: the hosted chat may own one). Liquid Dark: the title, then the
            // 48 pt glass circle ✕ (std-refs §1: the only chrome button; ✕ only on full-height sheets).
            HStack(spacing: 12) {
                Text(verbatim: title)
                    .cyText(.sheetTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                CYCircleButton.close(action: onClose)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            if onExport != nil || onClear != nil {
                HStack(spacing: 8) {
                    if let onExport {
                        Button {
                            Task { await onExport() }
                        } label: {
                            Text(verbatim: appLocalized("memberPopup.merchantNPCChatSheet.1", locale: locale))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("merchant.npcChat.export")
                    }
                    if onClear != nil {
                        Button(role: .destructive) {
                            confirmsClear = true
                        } label: {
                            Text(verbatim: appLocalized("memberPopup.merchantNPCChatSheet.2", locale: locale))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.destructive))
                        .accessibilityIdentifier("merchant.npcChat.clear")
                    }
                }
                .padding(.horizontal, 16)
            }
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .modifier(MemberLiquidSurface())
        .presentationDragIndicator(.visible)
        .cySheet(isPresented: $confirmsClear) {
            MemberNPCLogDeleteConfirmSheet {
                confirmsClear = false
                if let onClear {
                    Task { await onClear() }
                }
            }
        }
    }
}

/// Discard confirmation when leaving cooperation invite editor with unsaved text.
struct MemberCoopInviteDiscardConfirmSheet: View {
    @Environment(\.locale) private var locale
    let onConfirm: () -> Void

    var body: some View {
        MemberConfirmSheet(
            title: appLocalized("coopflow.invite.discardPrompt", locale: locale),
            message: appLocalized("memberPopup.coopInviteDiscardConfirmSheet.1", locale: locale),
            confirmTitle: appLocalized("coopflow.invite.discard", locale: locale),
            isDestructive: true,
            confirmIdentifier: "coopflow.invite.discard.confirm",
            onConfirm: onConfirm
        )
    }
}

/// DS invitation sheet (`subpackageMember/components/cy/coop-invite-sheet/index.wxml:2`)
/// listing owned topics & invite chapters on member/merchant public home.
struct MemberCoopInviteSheet: View {
    @Environment(\.locale) private var locale
    let targetName: String
    let merchantMemberID: Int?
    let loadTopics: @MainActor () async -> [(id: Int, title: String)]
    let loadChapters: @MainActor (Int) async -> [TopicInviteChapter]
    let onOpenFullCoopFlow: (() -> Void)?
    let onClose: () -> Void

    @State private var topics: [(id: Int, title: String)] = []
    @State private var selectedTopicID: Int?
    @State private var chapters: [TopicInviteChapter] = []
    @State private var draft = MemberCoopInviteDraft()
    @State private var loading = false
    @State private var showsDiscard = false
    @State private var toastMessage: LocalizedStringKey?

    private var dirty: Bool { draft.selectedChapterID != nil || draft.normalizedNote != nil }

    /// Liquid Dark (std-refs): grouped dark cards for topic / chapter choice, the note as a `CYField` capsule, and the
    /// one white 发送 pinned above the safe area. 关闭 stays in the toolbar (detented sheet: grabber, no ✕).
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if !targetName.isEmpty {
                        Text(verbatim: targetName)
                            .cyText(.sectionTitle)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if loading {
                        CYSkeleton(variant: .row, label: "cy.state.loading")
                    } else if topics.isEmpty {
                        CYEmptyState(systemImage: "doc.text",
                                     verbatimTitle: appLocalized("memberPopup.coopInviteSheet.1", locale: locale))
                    } else {
                        choiceGroup(header: appLocalized("memberPopup.coopInviteSheet.2", locale: locale)) {
                            ForEach(topics, id: \.id) { topic in
                                Button {
                                    selectedTopicID = topic.id
                                    draft.selectedChapterID = nil
                                    Task { chapters = await loadChapters(topic.id) }
                                } label: {
                                    choiceRow(topic.title, selected: selectedTopicID == topic.id)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("member.coopInvite.topic.\(topic.id)")
                                .accessibilityAddTraits(selectedTopicID == topic.id ? .isSelected : [])
                            }
                        }

                        if !chapters.isEmpty {
                            choiceGroup(header: appLocalized("memberPopup.coopInviteSheet.3", locale: locale)) {
                                ForEach(chapters, id: \.id) { chapter in
                                    let numericID = Int(chapter.id) ?? 0
                                    Button {
                                        draft.selectedChapterID = numericID
                                    } label: {
                                        choiceRow(chapter.name.isEmpty ? "#\(chapter.id)" : chapter.name,
                                                  selected: draft.selectedChapterID == numericID)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("member.coopInvite.chapter.\(chapter.id)")
                                    .accessibilityAddTraits(draft.selectedChapterID == numericID ? .isSelected : [])
                                }
                            }
                        }

                        CYField(
                            label: appLocalized("memberPopup.coopInviteSheet.5", locale: locale),
                            placeholder: appLocalized("memberPopup.coopInviteSheet.4", locale: locale),
                            text: $draft.note,
                            multiline: true
                        )
                        .accessibilityIdentifier("member.coopInvite.note")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, 16)
            }
            .modifier(MemberLiquidSurface())
            .navigationTitle(Text(verbatim: appLocalized("memberPopup.coopInviteSheet.6", locale: locale)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if dirty { showsDiscard = true } else { onClose() }
                    } label: {
                        Text(verbatim: appLocalized("memberPopup.coopInviteSheet.7", locale: locale))
                    }
                    .accessibilityIdentifier("member.coopInvite.close")
                }
            }
            .cyBottomCTA {
                if !loading && !topics.isEmpty {
                    Button {
                        if let onOpenFullCoopFlow {
                            onClose()
                            onOpenFullCoopFlow()
                        } else {
                            toastMessage = LocalizedStringKey(
                                appLocalized("memberPopup.coopInviteSheet.8", locale: locale)
                            )
                        }
                    } label: {
                        Text(verbatim: appLocalized("memberPopup.coopInviteSheet.9", locale: locale))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary))
                    .disabled(!draft.isReadyToSend || merchantMemberID == nil)
                    .accessibilityIdentifier("member.coopInvite.send")
                }
            }
        }
        .cyToast(message: $toastMessage, tone: .info)
        .cySheet(isPresented: $showsDiscard) {
            MemberCoopInviteDiscardConfirmSheet {
                showsDiscard = false
                onClose()
            }
        }
        .task {
            loading = true
            topics = await loadTopics()
            if let first = topics.first {
                selectedTopicID = first.id
                chapters = await loadChapters(first.id)
            }
            loading = false
        }
    }

    /// One dark grouped card of single-choice rows under a 13 pt text2 header (std-refs §6: no dividers inside cards).
    private func choiceGroup<Rows: View>(header: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: header)
                .cyText(.label)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            CYGroupedCard {
                VStack(spacing: 4) {
                    rows()
                }
            }
        }
    }

    private func choiceRow(_ title: String, selected: Bool) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: title)
                .cyText(.body)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if selected {
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Discard confirmation when closing a deep-linked scene with unsaved changes (`scene-deep-link/index.wxml:78`).
struct MemberDeepLinkDiscardModal: View {
    @Environment(\.locale) private var locale
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        let prompt = DeepLinkSceneDiscardPrompt()
        MemberConfirmAlert(
            title: MemberPopupCopy.text(prompt.title, "Discard current changes?", locale: locale),
            message: MemberPopupCopy.text(prompt.message, "Unsaved edits will be lost if you close.", locale: locale),
            cancelTitle: MemberPopupCopy.text(prompt.cancelTitle, "Keep editing", locale: locale),
            confirmTitle: MemberPopupCopy.text(prompt.confirmTitle, "Discard & close", locale: locale),
            isDestructive: true,
            confirmIdentifier: "deepLink.discard.confirm",
            cancelIdentifier: "deepLink.discard.cancel",
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

// MARK: - Native confirmation chrome (native r2)

private struct MemberConfirmAlertBindingKey: EnvironmentKey {
    static let defaultValue: Binding<Bool>? = nil
}

extension EnvironmentValues {
    /// Set by `memberConfirmAlert`: a `MemberConfirmSheet` below draws as the system alert bound to it.
    var memberConfirmAlertBinding: Binding<Bool>? {
        get { self[MemberConfirmAlertBindingKey.self] }
        set { self[MemberConfirmAlertBindingKey.self] = newValue }
    }
}

extension View {
    /// A–F rule: a confirm is the system centred alert. Drop-in for `.cySheet(isPresented:onDismiss:)` around a
    /// `Member…ConfirmSheet`: the content stays in the hierarchy (so it reads the locale), and its `MemberConfirmSheet`
    /// renders as `.alert` instead of the sheet layout.
    func memberConfirmAlert<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        let binding = Binding(get: { isPresented.wrappedValue }, set: { shown in
            isPresented.wrappedValue = shown
            if !shown { onDismiss?() }
        })
        return background {
            if isPresented.wrappedValue {
                content().environment(\.memberConfirmAlertBinding, binding)
            }
        }
    }
}

/// Native replacement for `CYConfirmSheet` (same arguments): a system sheet with the title and message in an inset
/// grouped list, consequences as SF Symbol labels, and the confirm / cancel pair as system buttons in the bottom bar.
struct MemberConfirmSheet: View {
    private let title: String
    private let message: String
    private let confirmTitle: String
    private let cancelTitle: String?
    private let isDestructive: Bool
    private let confirmDisabled: Bool
    private let confirmIdentifier: String?
    private let cancelIdentifier: String?
    private let titleIdentifier: String?
    private let consequences: [CYConfirmConsequence]
    private let onCancel: (() -> Void)?
    private let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    init(title: String, message: String, confirmTitle: String,
         cancelTitle: String? = nil,
         isDestructive: Bool = false, confirmDisabled: Bool = false,
         confirmIdentifier: String? = nil,
         cancelIdentifier: String? = nil, titleIdentifier: String? = nil,
         consequences: [CYConfirmConsequence] = [],
         onCancel: (() -> Void)? = nil,
         onConfirm: @escaping () -> Void) {
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.cancelTitle = cancelTitle
        self.isDestructive = isDestructive
        self.confirmDisabled = confirmDisabled
        self.confirmIdentifier = confirmIdentifier
        self.cancelIdentifier = cancelIdentifier
        self.titleIdentifier = titleIdentifier
        self.consequences = consequences
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    @Environment(\.memberConfirmAlertBinding) private var alertBinding

    var body: some View {
        if let alertBinding {
            Color.clear.frame(width: 0, height: 0)
                .alert(title, isPresented: alertBinding) {
                    Button(confirmTitle, role: isDestructive ? .destructive : nil, action: onConfirm)
                        .disabled(confirmDisabled)
                        .memberOptionalIdentifier(confirmIdentifier)
                    Button(role: .cancel) { onCancel?() } label: {
                        if let cancelTitle { Text(verbatim: cancelTitle) } else { Text("action.cancel") }
                    }
                    .memberOptionalIdentifier(cancelIdentifier)
                } message: {
                    let lines = ([message] + consequences.map(\.text)).filter { !$0.isEmpty }
                    if !lines.isEmpty { Text(verbatim: lines.joined(separator: "\n")) }
                }
        } else {
            sheetBody
        }
    }

    /// Liquid Dark layered sheet (§7 tier 2, std-refs): left title + text2 message on the canvas, consequences in one
    /// dark grouped card (no dividers), and the confirm / cancel capsules pinned above the safe area. The canvas follows
    /// the domain, so the merchant/editor hosts keep their light sheet. Design fixtures still present this layout.
    private var sheetBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: title)
                        .cyText(.sheetTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .memberOptionalIdentifier(titleIdentifier)
                    if !message.isEmpty {
                        Text(verbatim: message)
                            .cyText(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel(PageTemplateVoiceOver.spoken(message, locale: locale))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !consequences.isEmpty {
                    CYGroupedCard {
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(consequences) { item in
                                Label {
                                    Text(verbatim: item.text).fixedSize(horizontal: false, vertical: true)
                                } icon: {
                                    Image(systemName: item.systemImage).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("confirm.consequences")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, 24)
        }
        .modifier(MemberLiquidSurface())
        .cyBottomCTA {
            VStack(spacing: 8) {
                Button(role: isDestructive ? .destructive : nil) {
                    onConfirm()
                } label: {
                    Text(verbatim: confirmTitle).frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(isDestructive ? .destructive : .primary))
                .disabled(confirmDisabled)
                .memberOptionalIdentifier(confirmIdentifier)
                Button {
                    onCancel?()
                    dismiss()
                } label: {
                    Group {
                        if let cancelTitle { Text(verbatim: cancelTitle) } else { Text("action.cancel") }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary))
                .memberOptionalIdentifier(cancelIdentifier)
            }
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// Native replacement for the centred `CYModal` dialog (same arguments): a system `.alert`. The host shows this view
/// only while its flag is on and clears the flag in `onCancel` / `onConfirm`. Consequences join the alert message.
struct MemberConfirmAlert: View {
    @Environment(\.locale) private var locale
    private let title: String
    private let message: String
    private let consequences: [CYConfirmConsequence]
    private let cancelTitle: String?
    private let confirmTitle: String
    private let isDestructive: Bool
    private let confirmIdentifier: String?
    private let cancelIdentifier: String?
    private let onCancel: () -> Void
    private let onConfirm: () -> Void

    init(title: String, message: String, consequences: [CYConfirmConsequence] = [],
         cancelTitle: String? = nil, confirmTitle: String, isDestructive: Bool = false,
         confirmIdentifier: String? = nil, cancelIdentifier: String? = nil,
         onCancel: @escaping () -> Void, onConfirm: @escaping () -> Void) {
        self.title = title
        self.message = message
        self.consequences = consequences
        self.cancelTitle = cancelTitle
        self.confirmTitle = confirmTitle
        self.isDestructive = isDestructive
        self.confirmIdentifier = confirmIdentifier
        self.cancelIdentifier = cancelIdentifier
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    private var fullMessage: String {
        ([message] + consequences.map { "• " + $0.text }).filter { !$0.isEmpty }.joined(separator: "\n")
    }

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { true }, set: { if !$0 { onCancel() } }),
                title: title,
                message: fullMessage.isEmpty ? nil : fullMessage,
                primaryTitle: confirmTitle,
                secondaryTitle: cancelTitle ?? appLocalized("action.cancel", locale: locale),
                onPrimary: onConfirm,
                onSecondary: onCancel
            )
    }
}

/// Native replacement for `CYOptionSheet` (same arguments): an inset grouped list of system rows in a sheet,
/// with the title inline and 关闭 in the toolbar. A danger item is a destructive button.
struct MemberOptionSheet<ID: Hashable>: View {
    let title: String
    let items: [CYOptionSheetItem<ID>]
    var selectedID: ID? = nil
    var closeIdentifier: String? = nil
    let onSelect: (ID) -> Void
    let onClose: () -> Void
    @Environment(\.cyOptionDialogBinding) private var dialogBinding

    /// Under `cyOptionSheetDialog` the system action sheet (A–F: a list of choices is B); otherwise the sheet below.
    var body: some View {
        if let dialogBinding {
            CYOptionDialogAnchor(title: title, items: items, isPresented: dialogBinding, onSelect: onSelect, onClose: onClose)
        } else {
            sheetBody
        }
    }

    /// Liquid Dark option list: one dark grouped card, each row a 44 pt symbol circle + title (+ subtitle), the selected
    /// row checked, a danger row in the destructive colour. No dividers; 关闭 stays in the toolbar (detented sheet).
    @ViewBuilder private var sheetBody: some View {
        NavigationStack {
            ScrollView {
                CYGroupedCard {
                    VStack(spacing: 4) {
                        ForEach(items) { item in
                            Button(role: item.isDanger ? .destructive : nil) {
                                onSelect(item.id)
                            } label: {
                                HStack(spacing: 12) {
                                    if let systemImage = item.systemImage {
                                        Image(systemName: systemImage)
                                            .fontWeight(.medium)
                                            .frame(width: 44, height: 44)
                                            .background(CYDS.Tone.raised, in: Circle())
                                            .accessibilityHidden(true)
                                    }
                                    optionText(item)
                                    Spacer(minLength: 8)
                                    if item.id == selectedID {
                                        Image(systemName: "checkmark")
                                            .fontWeight(.semibold)
                                            .foregroundStyle(.tint)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(item.isDanger ? CYColor.dangerText : Color.primary)
                            .accessibilityAddTraits(item.id == selectedID ? .isSelected : [])
                            .memberOptionalIdentifier(item.identifier)
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, 16)
            }
            .modifier(MemberLiquidSurface())
            .navigationTitle(Text(verbatim: title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.close", action: onClose)
                        .memberOptionalIdentifier(closeIdentifier)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private func optionText(_ item: CYOptionSheetItem<ID>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: item.title)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle = item.subtitle {
                Text(verbatim: subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private extension View {
    @ViewBuilder func memberOptionalIdentifier(_ identifier: String?) -> some View {
        if let identifier { accessibilityIdentifier(identifier) } else { self }
    }
}

/// Liquid Dark canvas for the player-side member pop-ups (std-refs: black + one ambient glow). Merchant and editor hosts
/// (`CouponManagementView`, `MerchantOnboardingView`, the merchant fixtures) keep their light system sheet background.
private struct MemberLiquidSurface: ViewModifier {
    @Environment(\.themeDomain) private var domain

    @ViewBuilder func body(content: Content) -> some View {
        switch domain {
        case .merchant, .topicEditor:
            content
        case .player, .dark, .game:
            content.cyLiquidCanvas()
        }
    }
}
