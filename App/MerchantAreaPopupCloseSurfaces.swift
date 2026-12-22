import SwiftUI

/// Verbatim 3-consequence danger modals (`utils/danger-actions.js`), prompt modals, and
/// `CYSheetContainer` + `.cyDomainSheet` wrappers closing all remaining `popups-merchant.csv` rows.
enum MerchantCloseCopy {
    static func text(_ zh: String, _ en: String, _ locale: Locale) -> String {
        locale.language.languageCode?.identifier == "zh" ? zh : en
    }

    static func isReviewedMoneyOpen(host: String? = nil) -> Bool {
        if let host { return ReviewedAreaSwitch.moneyPayments(host: host) }
        return ReviewedAreaSwitch.moneyPayments
    }
}

/// Reusable native sheet wrapper for merchant sheets (no `✕` close icon; native Done pill + light merchant chrome).
struct MerchantCloseSheetHost<Content: View>: View {
    let title: String
    var detents: [CYSheetDetent] = [.half, .full]
    var closeIdentifier: String? = nil
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.md) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYSpacing.lg)
            }
            .navigationTitle(Text(verbatim: title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CYTextPill("action.done", action: onClose)
                        .accessibilityIdentifier(closeIdentifier ?? "merchantClose.sheetHost.done")
                }
            }
            .cyDomainScreen(.merchant)
        }
        .cyDomainSheet(detents: detents)
        .cyDomainScreen(.merchant)
    }
}

/// `topic.chapter.finish` 3-consequence modal + `"改为关闭开放报名"` lighter alternative (`utils/danger-actions.js:313`).
struct MerchantChapterFinishModal: View {
    @Environment(\.locale) private var locale
    let chapterName: String
    var busy = false
    let onCancel: () -> Void
    let onCloseOpenSignupInstead: (() -> Void)?
    let onConfirm: () -> Void

    var body: some View {
        CYModal(
            title: MerchantCloseCopy.text("结束「\(chapterName)」?", "Finish \"\(chapterName)\"?", locale),
            message: MerchantCloseCopy.text("结束后这一章不再接受商家承接申请。", "Once finished, this chapter stops accepting new merchant applications.", locale),
            consequences: [
                CYConfirmConsequence(systemImage: "ticket", text: MerchantCloseCopy.text("已售出的票不受影响,玩家照常到店、照常核销", "Sold tickets remain valid and redeemable at venues.", locale)),
                CYConfirmConsequence(systemImage: "lock", text: MerchantCloseCopy.text("「开放报名」这一行随之锁死,不能再开;在途的商家申请不会自动通过", "Open sign-up locks permanently and pending merchant applications won't auto-approve.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: MerchantCloseCopy.text("此操作不可撤销,结束后无法重新开放这一章", "This cannot be undone; the chapter cannot be reopened.", locale))
            ],
            cancelTitle: MerchantAreaCopy.cancel(locale),
            confirmTitle: MerchantCloseCopy.text("结束本章", "Finish chapter", locale),
            lighterAlternativeTitle: onCloseOpenSignupInstead == nil ? nil : MerchantCloseCopy.text("改为关闭开放报名", "Turn off open sign-up instead", locale),
            isDestructive: true,
            isConfirmLoading: busy,
            confirmIdentifier: "merchant.chapter.finish.confirm",
            cancelIdentifier: cyAccessibilityID(id: "merchant.chapter.finish.cancel"),
            lighterAlternativeIdentifier: cyAccessibilityID(id: "merchant.chapter.finish.lighter"),
            onCancel: onCancel,
            onLighterAlternative: onCloseOpenSignupInstead,
            onConfirm: onConfirm
        )
    }
}

/// `route.delete` / `activity.delete` / `template.delete` 3-consequence + lighter alternative (`utils/danger-actions.js:396-433`).
struct MerchantProjectDeleteModal: View {
    enum ResourceKind { case route, activity, template }
    @Environment(\.locale) private var locale
    let kind: ResourceKind
    let name: String
    var busy = false
    let onCancel: () -> Void
    let onUnpublishInstead: (() -> Void)?
    let onConfirm: () -> Void

    var body: some View {
        CYModal(
            title: titleText,
            message: messageText,
            consequences: consequenceItems,
            cancelTitle: MerchantAreaCopy.cancel(locale),
            confirmTitle: confirmButtonText,
            lighterAlternativeTitle: onUnpublishInstead == nil ? nil : lighterButtonText,
            isDestructive: true,
            isConfirmLoading: busy,
            confirmIdentifier: "merchant.project.delete.confirm",
            cancelIdentifier: cyAccessibilityID(id: "merchant.project.delete.cancel"),
            lighterAlternativeIdentifier: cyAccessibilityID(id: "merchant.project.delete.lighter"),
            onCancel: onCancel,
            onLighterAlternative: onUnpublishInstead,
            onConfirm: onConfirm
        )
    }

    private var titleText: String {
        switch kind {
        case .route: return MerchantCloseCopy.text("删除路线「\(name)」?", "Delete route \"\(name)\"?", locale)
        case .activity: return MerchantCloseCopy.text("删除场次「\(name)」?", "Delete session \"\(name)\"?", locale)
        case .template: return MerchantCloseCopy.text("删除节点玩法「\(name)」?", "Delete gameplay template \"\(name)\"?", locale)
        }
    }

    private var messageText: String {
        switch kind {
        case .route: return MerchantCloseCopy.text("只是想让它不再出现在列表里的话,下架就够了。", "To hide it from listings, unpublishing is enough.", locale)
        case .activity: return MerchantCloseCopy.text("只是想停止售卖的话,下架就够了。", "To stop ticket sales, unpublishing is enough.", locale)
        case .template: return MerchantCloseCopy.text("只是不想让别人再用的话,从玩法库下架就够了。", "To stop sharing it, removing it from the library is enough.", locale)
        }
    }

    private var consequenceItems: [CYConfirmConsequence] {
        switch kind {
        case .route:
            return [
                CYConfirmConsequence(systemImage: "map", text: MerchantCloseCopy.text("路线下的节点、玩法配置和已排的场次会一起删掉", "Stops, gameplay setup and scheduled sessions on this route will be deleted.", locale)),
                CYConfirmConsequence(systemImage: "person.2", text: MerchantCloseCopy.text("已经报名的玩家不会自动退款,需要你另行处理", "Registered players won't be refunded automatically; handle refunds separately.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: MerchantCloseCopy.text("此操作不可撤销,路线内容无法找回", "This cannot be undone; route content cannot be recovered.", locale))
            ]
        case .activity:
            return [
                CYConfirmConsequence(systemImage: "calendar", text: MerchantCloseCopy.text("这一场的时间、名额和报名记录会一起删掉", "Session dates, capacity and registration records will be deleted.", locale)),
                CYConfirmConsequence(systemImage: "person.2", text: MerchantCloseCopy.text("已经报名的玩家不会自动退款,需要你另行处理", "Registered players won't be refunded automatically.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: MerchantCloseCopy.text("此操作不可撤销,场次内容无法找回", "This cannot be undone; session data cannot be recovered.", locale))
            ]
        case .template:
            return [
                CYConfirmConsequence(systemImage: "puzzlepiece", text: MerchantCloseCopy.text("已经引用了这个玩法的节点不受影响,继续按原配置跑", "Nodes already using this template keep working with their existing setup.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: MerchantCloseCopy.text("此操作不可撤销,玩法配置无法找回", "This cannot be undone; the template configuration cannot be recovered.", locale))
            ]
        }
    }

    private var confirmButtonText: String {
        switch kind {
        case .route: return MerchantCloseCopy.text("删除路线", "Delete route", locale)
        case .activity: return MerchantCloseCopy.text("删除场次", "Delete session", locale)
        case .template: return MerchantCloseCopy.text("删除玩法", "Delete template", locale)
        }
    }

    private var lighterButtonText: String {
        switch kind {
        case .route: return MerchantCloseCopy.text("改为下架路线", "Unpublish route instead", locale)
        case .activity: return MerchantCloseCopy.text("改为下架场次", "Unpublish session instead", locale)
        case .template: return MerchantCloseCopy.text("改为从玩法库下架", "Remove from library instead", locale)
        }
    }
}

/// `activity.cancel-refund` & `topic.cancel-refund` 3-consequence modal (`utils/danger-actions.js:435-460`).
/// Money/refund actions stay strictly behind `ReviewedAreaSwitch.moneyPayments`.
struct MerchantCancelAndRefundModal: View {
    enum ResourceKind { case activity, topic }
    @Environment(\.locale) private var locale
    let kind: ResourceKind
    let name: String
    let paidCount: Int?
    var busy = false
    let onCancel: () -> Void
    let onConfirm: () -> Void

    private var countLabel: String {
        paidCount.map(String.init) ?? "—"
    }

    var body: some View {
        CYModal(
            title: kind == .activity
                ? MerchantCloseCopy.text("取消这场活动并退款?", "Cancel session and refund?", locale)
                : MerchantCloseCopy.text("取消「\(name)」并退款?", "Cancel \"\(name)\" and refund?", locale),
            message: kind == .activity
                ? MerchantCloseCopy.text("将给 \(countLabel) 位已付款玩家全额退款,不可撤销。活动同时下架。",
                                         "Full refund will be issued to \(countLabel) paid players. Cannot be undone; session is unpublished.", locale)
                : MerchantCloseCopy.text("将给 \(countLabel) 位已付款玩家全额退款,不可撤销。主题同时停售,名下场次一并取消。",
                                         "Full refund will be issued to \(countLabel) paid players. Sales stop and sessions are cancelled.", locale),
            consequences: [
                CYConfirmConsequence(systemImage: "banknote", text: kind == .activity
                    ? MerchantCloseCopy.text("已报名未核销的玩家全额退款,款项原路退回", "Paid unredeemed players receive a full original-method refund.", locale)
                    : MerchantCloseCopy.text("已付款未核销的玩家全额退款,款项原路退回", "Paid unredeemed players receive a full original-method refund.", locale)),
                CYConfirmConsequence(systemImage: "calendar", text: kind == .activity
                    ? MerchantCloseCopy.text("活动下架,玩家不能再报名或进入", "Session is removed; players can no longer register or enter.", locale)
                    : MerchantCloseCopy.text("主题停售,名下所有场次取消,玩家不能再报名或进入", "Topic stops selling and all sessions are cancelled.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: kind == .activity
                    ? MerchantCloseCopy.text("此操作不可撤销,取消后无法恢复这场活动", "This cannot be undone; the session cannot be restored.", locale)
                    : MerchantCloseCopy.text("已核销的票不退;此操作不可撤销", "Redeemed tickets are not refunded; this cannot be undone.", locale))
            ],
            cancelTitle: MerchantAreaCopy.cancel(locale),
            confirmTitle: MerchantCloseCopy.text("取消并退款", "Cancel and refund", locale),
            isDestructive: true,
            isConfirmLoading: busy,
            confirmIdentifier: "merchant.cancelRefund.confirm",
            cancelIdentifier: cyAccessibilityID(id: "merchant.cancelRefund.cancel"),
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// `merchant.chapterOffer.withdraw`, `merchant.chapterApplication.withdraw`, `merchant.chapterInvitation.revoke` (`utils/danger-actions.js:269-306`).
struct MerchantChapterActionDangerModal: View {
    enum Kind { case withdrawOffer(reason: String), withdrawApplication, revokeInvitation }
    @Environment(\.locale) private var locale
    let kind: Kind
    var busy = false
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        CYModal(
            title: titleText,
            message: messageText,
            consequences: consequences,
            cancelTitle: MerchantAreaCopy.cancel(locale),
            confirmTitle: confirmText,
            isDestructive: true,
            isConfirmLoading: busy,
            confirmIdentifier: "merchant.chapterDanger.confirm",
            cancelIdentifier: cyAccessibilityID(id: "merchant.chapterDanger.cancel"),
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }

    private var titleText: String {
        switch kind {
        case .withdrawOffer: return MerchantCloseCopy.text("确认退出供给？", "Withdraw supply offer?", locale)
        case .withdrawApplication: return MerchantCloseCopy.text("撤回这次申请?", "Withdraw this application?", locale)
        case .revokeInvitation: return MerchantCloseCopy.text("撤回这条章节邀请?", "Revoke chapter invitation?", locale)
        }
    }

    private var messageText: String {
        switch kind {
        case .withdrawOffer(let r): return MerchantCloseCopy.text("退出原因：\(r.isEmpty ? "—" : r)", "Reason: \(r.isEmpty ? "—" : r)", locale)
        case .withdrawApplication: return MerchantCloseCopy.text("撤回后回到未申请状态,需要重新提交。", "Returns to unapplied state; you can reapply later.", locale)
        case .revokeInvitation: return ""
        }
    }

    private var consequences: [CYConfirmConsequence] {
        switch kind {
        case .withdrawOffer:
            return [
                CYConfirmConsequence(systemImage: "lock", text: MerchantCloseCopy.text("必选章节退出后会暂停新增报名", "New registrations pause when a required chapter exits.", locale)),
                CYConfirmConsequence(systemImage: "checkmark.circle", text: MerchantCloseCopy.text("原订单和履约记录保留，由主办处理补位或取消退款", "Existing orders and fulfillment logs stay; organizer handles backfill or refunds.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: MerchantCloseCopy.text("此操作不可撤销，当前供给退出后无法恢复", "Cannot be undone; this offer cannot be restored.", locale))
            ]
        case .withdrawApplication:
            return [
                CYConfirmConsequence(systemImage: "checkmark.circle", text: MerchantCloseCopy.text("已填的点位内容会保留,重新提交时不用再填一遍", "Filled stop details remain saved if you reapply.", locale)),
                CYConfirmConsequence(systemImage: "clock", text: MerchantCloseCopy.text("当前这条申请作废,重新提交按新时间排队", "Current submission is voided; reapplying enters the queue anew.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: MerchantCloseCopy.text("此操作不可撤销,撤回后这条申请无法恢复", "Cannot be undone; this submission cannot be restored.", locale))
            ]
        case .revokeInvitation:
            return [
                CYConfirmConsequence(systemImage: "xmark.circle", text: MerchantCloseCopy.text("对方将不能再接受这条邀请", "The recipient can no longer accept this invitation.", locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: MerchantCloseCopy.text("此操作不可撤销，需要时请重新发起邀请", "Cannot be undone; send a new invitation if needed.", locale))
            ]
        }
    }

    private var confirmText: String {
        switch kind {
        case .withdrawOffer: return MerchantCloseCopy.text("确认退出", "Confirm withdrawal", locale)
        case .withdrawApplication: return MerchantCloseCopy.text("确认撤回", "Confirm withdraw", locale)
        case .revokeInvitation: return MerchantCloseCopy.text("撤回邀请", "Revoke invitation", locale)
        }
    }
}

/// Companion wrong-entry modal, result sheet, and toast for `SessionNativeVerificationView`.
struct MerchantVerificationPopupCompanionModifier: ViewModifier {
    @Environment(\.locale) private var locale
    let flow: NativeVerificationWorkflow
    @State private var wrongEntryModal = false
    @State private var resultSheetInfo: (title: String, message: String)?
    @State private var toastMessage: String?

    func body(content: Content) -> some View {
        content
            .cyModalOverlay(isPresented: wrongEntryModal) {
                CYModal(
                    title: MerchantCloseCopy.text("核销入口不对", "Wrong Verification Entry", locale),
                    message: MerchantCloseCopy.text("当前二维码属于其他门店或非本场次券码，请切换到对应活动或据点后再试。", "This code belongs to another store or session. Switch to the matching event or spot.", locale),
                    cancelTitle: MerchantCloseCopy.text("知道了", "Got It", locale),
                    confirmTitle: MerchantCloseCopy.text("查看核销记录", "View Records", locale),
                    onCancel: { wrongEntryModal = false },
                    onConfirm: { wrongEntryModal = false }
                )
            }
            .cySheet(isPresented: Binding(get: { resultSheetInfo != nil }, set: { if !$0 { resultSheetInfo = nil } })) {
                if let info = resultSheetInfo {
                    PlayCloseResultSheet(
                        title: info.title,
                        message: info.message,
                        detail: nil,
                        closeIdentifier: cyAccessibilityID(id: "popupClose.verification.resultSheet"),
                        onClose: { resultSheetInfo = nil }
                    )
                }
            }
            .onChange(of: flow.result?.outcome) { _, outcome in
                guard let outcome else { return }
                switch outcome {
                case .redeemed:
                    let msg = flow.result?.message ?? MerchantCloseCopy.text("核销成功", "Verified", locale)
                    toastMessage = msg
                    resultSheetInfo = (MerchantCloseCopy.text("核销成功", "Verification Succeeded", locale), msg)
                case .failed:
                    if let msg = flow.result?.message, msg.contains("入口") || msg.localizedCaseInsensitiveContains("entry") {
                        wrongEntryModal = true
                    } else {
                        toastMessage = flow.result?.message ?? MerchantCloseCopy.text("核销失败", "Verification failed", locale)
                    }
                case .needsChoice:
                    break
                }
            }
            .cyToast(verbatimMessage: $toastMessage)
    }
}

