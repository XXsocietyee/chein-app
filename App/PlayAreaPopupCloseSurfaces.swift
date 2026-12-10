import SwiftUI

/// Shared DesignSystem modals, option sheets, and result containers closing all remaining
/// `popups-play.csv` rows with verbatim mini-program `zh-Hans` copy and natural English.
enum PlayCloseCopy {
    static func text(_ zh: String, _ en: String, _ locale: Locale) -> String {
        locale.language.languageCode?.identifier == "zh" ? zh : en
    }

    static func cancel(_ locale: Locale) -> String { text("取消", "Cancel", locale) }
    static func confirm(_ locale: Locale) -> String { text("确认", "Confirm", locale) }
    static func close(_ locale: Locale) -> String { text("关闭", "Close", locale) }
}

/// Optional captain-note prompt for nearby team applications (`subpackageRoam/nearby/index.js:636`).
struct PlayNearbyApplyNoteModal: View {
    @Environment(\.locale) private var locale
    let teamName: String
    @Binding var note: String
    var busy = false
    let onCancel: () -> Void
    let onConfirm: () -> Void

    private var trimmedLength: Int {
        note.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    private var validation: String? {
        guard trimmedLength > NearbyTeamRequest.maxApplyMessageLength else { return nil }
        return PlayCloseCopy.text(
            "留言最多 \(NearbyTeamRequest.maxApplyMessageLength) 字（当前 \(trimmedLength)）",
            "Note can be at most \(NearbyTeamRequest.maxApplyMessageLength) characters (\(trimmedLength))",
            locale
        )
    }

    var body: some View {
        CYPromptModal(
            title: PlayCloseCopy.text("申请加入这支队伍", "Apply to join this team", locale),
            message: teamName.isEmpty ? nil : teamName,
            text: $note,
            placeholder: PlayCloseCopy.text("想跟队长说一句（可选）：同场打算、几个人…", "Optional note for captain: plan, party size…", locale),
            validationMessage: validation,
            cancelTitle: PlayCloseCopy.cancel(locale),
            confirmTitle: PlayCloseCopy.text("提交申请", "Submit application", locale),
            isConfirmLoading: busy,
            cancelIdentifier: cyAccessibilityID(id: "nearby.apply.cancel"),
            confirmIdentifier: "nearby.apply.confirm",
            onCancel: onCancel,
            onConfirm: {
                guard trimmedLength <= NearbyTeamRequest.maxApplyMessageLength else { return }
                onConfirm()
            }
        )
    }
}

/// Map visual styles for Nearby Teams (`subpackageRoam/nearby/index.wxml:311`).
enum PlayNearbyMapStyle: String, CaseIterable, Hashable, Identifiable {
    case paper, standard, dark, cyber2077
    var id: String { rawValue }

    func title(locale: Locale) -> String {
        switch self {
        case .standard: return PlayCloseCopy.text("白（标准浅色）", "Light (Standard)", locale)
        case .dark: return PlayCloseCopy.text("黑（暗夜视图）", "Dark (Night)", locale)
        case .paper: return PlayCloseCopy.text("纸本", "Paper", locale)
        case .cyber2077: return PlayCloseCopy.text("2077", "2077", locale)
        }
    }

    func subtitle(locale: Locale) -> String {
        switch self {
        case .standard: return PlayCloseCopy.text("清晰道路与门店标注", "Clear streets and venue pins", locale)
        case .dark: return PlayCloseCopy.text("适合夜间漫游与户外队旗识别", "Low-glare night map view", locale)
        case .paper: return PlayCloseCopy.text("温润羊皮纸质感城市底图", "Warm parchment city tone", locale)
        case .cyber2077: return PlayCloseCopy.text("霓虹高对比夜行标尺", "High-contrast night tactical grid", locale)
        }
    }
}

/// `地图样式` `CYOptionSheet` (`subpackageRoam/nearby/index.wxml:311`).
struct PlayAreaNearbyMapStyleSheet: View {
    @Environment(\.locale) private var locale
    let selected: PlayNearbyMapStyle
    let onSelect: (PlayNearbyMapStyle) -> Void
    let onClose: () -> Void

    var body: some View {
        CYOptionSheet(
            title: PlayCloseCopy.text("地图样式", "Map style", locale),
            items: PlayNearbyMapStyle.allCases.map {
                CYOptionSheetItem(id: $0, title: $0.title(locale: locale), subtitle: $0.subtitle(locale: locale))
            },
            selectedID: selected,
            onSelect: onSelect,
            onClose: onClose
        )
        .cyDomainSheet(detents: [.half])
        .accessibilityIdentifier("nearby.mapStyleSheet")
    }
}

/// Photo library permission prompt (`subpackageRoam/session/index.js:451`).
struct PlayPhotoAlbumPermissionModal: View {
    @Environment(\.locale) private var locale
    let onOpenSettings: () -> Void
    let onBack: () -> Void

    var body: some View {
        CYModal(
            title: PlayCloseCopy.text("需要相册权限", "Photo library access required", locale),
            message: PlayCloseCopy.text("在设置里允许保存到相册，返回后点“重试保存”。", "Allow saving to Photos in Settings, then return and tap Retry Save.", locale),
            cancelTitle: PlayCloseCopy.text("返回", "Back", locale),
            confirmTitle: PlayCloseCopy.text("去设置", "Settings", locale),
            confirmIdentifier: "play.albumPermission.settings",
            cancelIdentifier: cyAccessibilityID(id: "play.albumPermission.back"),
            onCancel: onBack,
            onConfirm: onOpenSettings
        )
    }
}

/// Payment confirmation still pending (`pages/activity/baoming/baoming.js:1973, 1988`).
/// Must remain behind `PlayAreaPopupCopy.paymentsOpen` (`ReviewedAreaSwitch.moneyPayments`).
struct PlayPaymentPendingModal: View {
    @Environment(\.locale) private var locale
    let detailed: Bool
    let onGoOrders: () -> Void
    let onClose: () -> Void

    var body: some View {
        CYModal(
            title: PlayCloseCopy.text("支付结果待确认", "Payment status pending", locale),
            message: detailed
                ? PlayCloseCopy.text("这笔付款还在确认中，请勿重复支付。稍后可到「我的-订单」查看最终状态。",
                                     "This payment is still being confirmed. Please do not pay again; check Me > Orders shortly.", locale)
                : PlayCloseCopy.text("请勿重复支付，稍后到订单中查看结果",
                                     "Please do not pay again; check the final result in your orders shortly.", locale),
            cancelTitle: PlayCloseCopy.text("稍后再看", "Later", locale),
            confirmTitle: PlayCloseCopy.text("查看订单", "View orders", locale),
            confirmIdentifier: "registration.paymentPending.orders",
            cancelIdentifier: cyAccessibilityID(id: "registration.paymentPending.close"),
            onCancel: onClose,
            onConfirm: onGoOrders
        )
    }
}

/// Rotate attendance code confirm modal (`pages/activity/components/event-attendance/index.js:136`).
struct PlayAttendanceRotateModal: View {
    @Environment(\.locale) private var locale
    var busy = false
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        CYModal(
            title: PlayCloseCopy.text("更换签到码？", "Rotate check-in code?", locale),
            message: PlayCloseCopy.text("旧码会失效，签到记录保留。", "The previous code will stop working, while existing check-in records remain.", locale),
            cancelTitle: PlayCloseCopy.cancel(locale),
            confirmTitle: PlayCloseCopy.text("更换", "Rotate", locale),
            isDestructive: true,
            isConfirmLoading: busy,
            confirmIdentifier: "attendance.rotate.confirm",
            cancelIdentifier: "attendance.rotate.cancel",
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// Dial organizer phone confirm (`pages/activity/components/event-attendance/index.js:165`).
struct PlayAttendanceDialModal: View {
    @Environment(\.locale) private var locale
    let hostName: String
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        CYModal(
            // event-attendance/index.js contact(): title is empty; the question is the body. Confirm is 拨打.
            title: "",
            message: PlayCloseCopy.text("拨打「\(hostName)」的电话？", "Call \(hostName)?", locale),
            cancelTitle: PlayCloseCopy.cancel(locale),
            confirmTitle: PlayCloseCopy.text("拨打", "Call", locale),
            confirmIdentifier: "attendance.dial.confirm",
            cancelIdentifier: "attendance.dial.cancel",
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// Plan-fallback default ending confirmation (`pages/club/topic-detail/plan-fallback.js:46`).
struct PlayDirectorPlanFallbackConfirmModal: View {
    @Environment(\.locale) private var locale
    let reason: String
    var busy = false
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        CYModal(
            title: PlayCloseCopy.text("确认默认结局收尾", "Confirm default ending wrap-up", locale),
            message: PlayCloseCopy.text(
                "将以默认结局收尾，未完成的交易会释放，不消耗物资。原因：\(reason)",
                "End this run with the default ending. Unfinished trades will be released without consuming items. Reason: \(reason)",
                locale
            ),
            cancelTitle: PlayCloseCopy.cancel(locale),
            confirmTitle: PlayCloseCopy.text("确认收尾", "Confirm wrap-up", locale),
            isDestructive: true,
            isConfirmLoading: busy,
            confirmIdentifier: "director.planFallback.confirm",
            cancelIdentifier: "director.planFallback.cancel",
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// PlayKit album retry review modal (`pages/play/components/playkit-album/index.js:34`).
struct PlayKitAlbumRetryModal: View {
    @Environment(\.locale) private var locale
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        CYModal(
            title: PlayCloseCopy.text("查看/重试审核", "View / retry review", locale),
            message: PlayCloseCopy.text(
                "照片尚未提交相册。将查看原照片的审核结果；若已被拒绝或暂不可用，可能重新提交审核。审核批准后才会提交相册。",
                "Photo not yet submitted to album. Check the original review status or resubmit if needed.",
                locale
            ),
            cancelTitle: PlayCloseCopy.cancel(locale),
            confirmTitle: PlayCloseCopy.text("查看重试", "Check and retry", locale),
            confirmIdentifier: "playkit.album.retry.confirm",
            cancelIdentifier: "playkit.album.retry.cancel",
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }
}

/// Unsaved edit guard for Roam & Play composer/editor flows (`pages/roam/index.wxml:992`, `pages/play/index.wxml:1761`).
struct PlayUnsavedEditModal: View {
    @Environment(\.locale) private var locale
    let onKeepEditing: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        CYModal(
            title: PlayCloseCopy.text("放弃未保存修改？", "Discard unsaved changes?", locale),
            message: PlayCloseCopy.text("关闭后，本次修改不会保留。", "Changes will not be kept if you close now.", locale),
            cancelTitle: PlayCloseCopy.text("继续编辑", "Keep editing", locale),
            confirmTitle: PlayCloseCopy.text("放弃修改", "Discard changes", locale),
            isDestructive: true,
            confirmIdentifier: "play.unsaved.discard",
            cancelIdentifier: cyAccessibilityID(id: "play.unsaved.keep"),
            onCancel: onKeepEditing,
            onConfirm: onDiscard
        )
    }
}

/// Reusable `CYSheetContainer` + `.cyDomainSheet` host wrapper for play-area sheets & result sheets.
/// v3 §7 tier 2: title + system grabber, no ✕ (closes by drag; `onClose` runs from the sheet's `onDismiss`).
struct PlayCloseSheetHost<Content: View>: View {
    let title: String
    var detents: [CYSheetDetent] = [.half, .full]
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        CYSheetContainer(title: title) {
            content()
        }
        .cyDomainSheet(detents: detents)
    }
}

/// Shared `cy-result-sheet` presentation inside `CYSheetContainer` for play & topic flows.
struct PlayCloseResultSheet: View {
    @Environment(\.locale) private var locale
    let title: String
    let message: String
    var detail: String? = nil
    var primaryTitle: String? = nil
    var onPrimary: (() -> Void)? = nil
    var closeIdentifier: String? = nil
    let onClose: () -> Void

    var body: some View {
        // v3 §7: no header ✕ — the full-width secondary Close button below is the one close control.
        CYSheetContainer(title: title) {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text(verbatim: message)
                    .cyText(.body)
                    .foregroundStyle(CYColor.textSecondary)
                if let detail, !detail.isEmpty {
                    Text(verbatim: detail)
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                }
                CurA11yActions {
                    if let primaryTitle, let onPrimary {
                        Button(action: onPrimary) {
                            Text(verbatim: primaryTitle)
                        }
                        .buttonStyle(CYPrimaryButtonStyle(isFullWidth: true))
                    }
                    Button(action: onClose) {
                        Text(verbatim: PlayCloseCopy.close(locale))
                    }
                    .buttonStyle(CYSecondaryButtonStyle(isFullWidth: true))
                    .modifier(CYOptionalAccessibilityIdentifier(identifier: closeIdentifier))
                }
            }
            .padding(CYSpacing.pageHorizontal)
            .padding(.bottom, CYSpacing.lg)
        }
        .cyDomainSheet(detents: [.half])
    }
}

/// Official attendance & contact surface (`pages/activity/components/event-attendance/index.wxml`).
/// Player (MP `wx:else`): 集合与联系 (meeting row → 导航, host row → 拨打; 集合信息加载失败 + 重试) → 到场签到 with
/// its chip (已签到 · HH:mm / 出示我的签到码 / 签到码结果未确认 · 刷新) → sheet 我的签到码 (QR, 号码布, 更换签到码).
@MainActor struct OfficialAttendanceSectionView: View {
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.popupCloseActions) private var popupCloseActions

    let eventID: Int
    let activityID: Int
    let organizer: Bool

    @State private var snapshot: OfficialAttendanceSnapshot?
    @State private var contact: OfficialPlayContact?
    @State private var loaded = false
    @State private var showingMyCode = false
    @State private var showingScan = false
    @State private var scanFilled = false
    @State private var notice = ""
    @State private var form: [String: String] = [:]
    @State private var publicConfirmed = false
    @State private var formSeeded = false
    @State private var showingSaveConfirm = false
    @State private var showingVerifyConfirm = false
    @State private var showingRotateConfirm = false
    @State private var showingDialConfirm = false
    @State private var claimUnknown = false
    @State private var inputCredential = ""
    @State private var busy = false
    @State private var toastMessage: String?
    @State private var successTicks = 0
    @State private var warningTicks = 0

    private var player: OfficialAttendancePlayerView? {
        guard let snapshot else { return nil }
        return OfficialAttendancePlayerView(snapshot: snapshot, contact: contact)
    }
    private var loadFailed: Bool { loaded && snapshot == nil && popupCloseActions.loadAttendance != nil }

    var body: some View {
        Group {
            if organizer {
                organizerSection
            } else if !loaded {
                // Player wxml paints nothing until the read returns or fails. The task stays on this group.
                EmptyView()
            } else {
                meetSection
                checkinSection
            }
        }
        .task(id: eventID) {
            formSeeded = false
            await load()
        }
        .cyLayeredSheet(isPresented: $showingMyCode) { myCodeSheet }
        .cyLayeredSheet(isPresented: $showingScan, detents: [.large], onDismiss: {
            if !scanFilled {
                notice = PlayCloseCopy.text("未取得签到码，可手动输入后核验", "No code was read. Type it, then verify.", locale)
            }
        }) {
            NativeQRScanner { code in
                scanFilled = true
                inputCredential = code
                notice = PlayCloseCopy.text("请核对候选码后点击核验", "Check the code, then tap verify.", locale)
            }
        }
        .onChange(of: showingScan) { _, open in
            if open { scanFilled = false }
        }
        .cyModalOverlay(isPresented: showingSaveConfirm) {
            organizerConfirm(
                message: PlayCloseCopy.text("保存并公开本场值班电话、岗位、时段和集合点；不会发送通知。",
                                            "This saves and publishes the duty phone, role, window, and meeting point. It does not send a notice.", locale),
                onCancel: { showingSaveConfirm = false },
                onConfirm: { showingSaveConfirm = false; submitConfig() }
            )
        }
        .cyModalOverlay(isPresented: showingVerifyConfirm) {
            organizerConfirm(
                message: PlayCloseCopy.text("核验到场签到，不核销任何权益。", "This records attendance. It does not redeem anything.", locale),
                onCancel: { showingVerifyConfirm = false },
                onConfirm: { showingVerifyConfirm = false; submitVerify() }
            )
        }
        .cyModalOverlay(isPresented: showingRotateConfirm) {
            if organizer {
                organizerConfirm(
                    message: PlayCloseCopy.text("换码后旧码立即失效，已经签到的记录不会撤销。",
                                                "The old code stops working immediately. Check-ins already recorded stay.", locale),
                    onCancel: { showingRotateConfirm = false },
                    onConfirm: { showingRotateConfirm = false; rotateCode() }
                )
            } else {
                PlayAttendanceRotateModal(
                    busy: busy,
                    onCancel: { showingRotateConfirm = false },
                    onConfirm: { rotateCode() }
                )
            }
        }
        .cyModalOverlay(isPresented: showingDialConfirm) {
            PlayAttendanceDialModal(
                hostName: dialName,
                onCancel: { showingDialConfirm = false },
                onConfirm: {
                    showingDialConfirm = false
                    if let telURL = PhoneDialLink.url(contact?.phone) {
                        openURL(telURL)
                    } else {
                        toastMessage = PlayCloseCopy.text("拨号未完成，请重试", "The call did not start. Try again.", locale)
                    }
                }
            )
        }
        .cyToast(verbatimMessage: $toastMessage)
        .modifier(AttendanceResultHaptics(successTicks: successTicks, warningTicks: warningTicks, checkedIn: player?.checkin?.done))
    }

    private var dialName: String {
        let name = contact?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? PlayCloseCopy.text("主办", "the organizer", locale) : name
    }

    // MARK: Player — 集合与联系

    @ViewBuilder private var meetSection: some View {
        if loadFailed {
            Section {
                CYInlineError(verbatim: PlayCloseCopy.text("集合信息加载失败", "Couldn't load meeting info", locale),
                              retryTitle: "action.retry") { Task { await load() } }
                    .accessibilityIdentifier("attendance.player.error")
            } header: {
                Text(verbatim: PlayCloseCopy.text("集合与联系", "Meeting & contact", locale))
            }
        } else if let player, !player.meetName.isEmpty || !player.phone.isEmpty {
            Section {
                if !player.meetName.isEmpty {
                    Button { navigate() } label: {
                        LabeledContent {
                            if player.canNavigate { Text(verbatim: PlayCloseCopy.text("导航", "Directions", locale)) }
                        } label: {
                            Label {
                                Text(verbatim: meetLine(player))
                            } icon: {
                                Image(systemName: "mappin.and.ellipse")
                                    .frame(width: 20, alignment: .center)
                            }
                        }
                    }
                    .disabled(!player.canNavigate)
                    .accessibilityIdentifier("attendance.player.meet")
                }
                if !player.phone.isEmpty {
                    Button { showingDialConfirm = true } label: {
                        LabeledContent {
                            Text(verbatim: PlayCloseCopy.text("拨打", "Call", locale))
                        } label: {
                            Label {
                                Text(verbatim: hostLine(player))
                            } icon: {
                                Image(systemName: "phone")
                                    .frame(width: 20, alignment: .center)
                            }
                        }
                    }
                    .accessibilityIdentifier("attendance.contact.dial")
                }
            } header: {
                Text(verbatim: PlayCloseCopy.text("集合与联系", "Meeting & contact", locale))
            }
        }
    }

    private func meetLine(_ player: OfficialAttendancePlayerView) -> String {
        if let month = player.meetMonth, let day = player.meetDay {
            return PlayCloseCopy.text("\(month)月\(day)日 \(player.meetTime) · \(player.meetName)集合",
                                      "Meet at \(player.meetName) · \(month)/\(day) \(player.meetTime)", locale)
        }
        return PlayCloseCopy.text("\(player.meetName)集合", "Meet at \(player.meetName)", locale)
    }

    private func hostLine(_ player: OfficialAttendancePlayerView) -> String {
        if player.hostName.isEmpty { return PlayCloseCopy.text("联系主办", "Contact the organizer", locale) }
        return PlayCloseCopy.text("联系主办 · \(player.hostName)", "Contact the organizer · \(player.hostName)", locale)
    }

    private func navigate() {
        guard let snapshot, let url = OfficialAttendanceDirections.mapsURL(snapshot) else { return }
        openURL(url)
    }

    // MARK: Player — 到场签到

    @ViewBuilder private var checkinSection: some View {
        if let checkin = player?.checkin {
            Section {
                if checkin.done {
                    LabeledContent {
                        Text(verbatim: PlayCloseCopy.text("已记录", "Recorded", locale))
                    } label: {
                        Label {
                            Text(verbatim: PlayCloseCopy.text("已签到 · \(checkin.doneAt)", "Checked in · \(checkin.doneAt)", locale))
                        } icon: {
                            Image(systemName: "checkmark.circle.fill")
                                .frame(width: 20, alignment: .center)
                        }
                    }
                    .accessibilityIdentifier("attendance.player.done")
                } else if checkin.show {
                    Button { showMyCode() } label: {
                        LabeledContent {
                            Text(verbatim: PlayCloseCopy.text("出示", "Show", locale))
                        } label: {
                            Label {
                                Text(verbatim: PlayCloseCopy.text("出示我的签到码", "Show my check-in code", locale))
                            } icon: {
                                Image(systemName: "qrcode")
                                    .frame(width: 20, alignment: .center)
                            }
                        }
                    }
                    .accessibilityIdentifier("attendance.player.open")
                }
                if claimUnknown {
                    Button { Task { await load() } } label: {
                        Text(verbatim: PlayCloseCopy.text("签到码结果未确认 · 刷新", "Check-in code not confirmed · Refresh", locale))
                    }
                    .accessibilityIdentifier("attendance.player.unknown")
                }
            } header: {
                HStack {
                    Label {
                        Text(verbatim: PlayCloseCopy.text("到场签到", "Check-in", locale))
                    } icon: {
                        Image(systemName: "checkmark.circle")
                            .frame(width: 20, alignment: .center)
                    }
                    Spacer()
                    CYStatusChip(verbatim: chipText(checkin.chip), tone: checkin.ok ? .success : .neutral)
                }
            }
        }
    }

    private func chipText(_ chip: OfficialAttendancePlayerView.CheckinChip) -> String {
        switch chip {
        case .done: return PlayCloseCopy.text("已签到", "Checked in", locale)
        case .closed: return PlayCloseCopy.text("已截止", "Closed", locale)
        case .opensAt(let time): return PlayCloseCopy.text("\(time) 开放", "Opens \(time)", locale)
        case .open: return PlayCloseCopy.text("可签到", "Open", locale)
        }
    }

    private func showMyCode() {
        showingMyCode = true
        if snapshot?.credential.isEmpty != false, !busy { claimCode() }
    }

    /// MP `ev-code__state`: one tappable line, 正在加载… or 加载失败 · 轻点重试.
    private var myCodeFailure: some View {
        Button { claimCode() } label: {
            Text(verbatim: PlayCloseCopy.text("加载失败 · 轻点重试", "Couldn't load. Tap to retry.", locale))
                .multilineTextAlignment(.center)
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .accessibilityIdentifier("attendance.code.retry")
    }

    /// MP `cy-sheet` 我的签到码: QR (or 正在加载… / 加载失败 · 轻点重试), 号码布, 更换签到码 before check-in.
    private var myCodeSheet: some View {
        NavigationStack {
            VStack(spacing: CYSpacing.lg) {
                if let qr = snapshot?.qrImage, let url = URL(string: qr), qr.hasPrefix("https://") {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().interpolation(.none).scaledToFit()
                        } else if phase.error != nil {
                            myCodeFailure
                        } else {
                            ProgressView { Text(verbatim: PlayCloseCopy.text("正在加载…", "Loading…", locale)) }
                        }
                    }
                        .frame(maxWidth: 240, maxHeight: 240)
                        .accessibilityLabel(Text(verbatim: PlayCloseCopy.text("我的签到码", "My check-in code", locale)))
                } else if busy || !loaded {
                    ProgressView { Text(verbatim: PlayCloseCopy.text("正在加载…", "Loading…", locale)) }
                } else {
                    myCodeFailure
                }
                if let bib = snapshot?.bib, !bib.isEmpty {
                    Text(verbatim: PlayCloseCopy.text("号码布 \(bib)", "Bib \(bib)", locale))
                        .font(.title3.monospacedDigit())
                }
                if let snapshot, !snapshot.credential.isEmpty, snapshot.checkedAtText.isEmpty {
                    Button { showingMyCode = false; showingRotateConfirm = true } label: {
                        Text(verbatim: PlayCloseCopy.text("更换签到码", "Change check-in code", locale))
                    }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .disabled(busy)
                    .accessibilityIdentifier("attendance.rotate.trigger")
                }
            }
            .padding(CYSpacing.pageHorizontal)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(Text(verbatim: PlayCloseCopy.text("我的签到码", "My check-in code", locale)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { showingMyCode = false } label: { Text(verbatim: PlayCloseCopy.close(locale)) }
                        .accessibilityIdentifier("attendance.code.close")
                }
            }
        }
        .presentationDetents([.medium])
        .accessibilityIdentifier("attendance.code.sheet")
    }

    // MARK: Organizer — pages/activity/components/event-attendance (organizer=true)

    private static let organizerFields: [(key: String, zh: String, en: String)] = [
        ("phone", "公开值班电话", "Public duty phone"), ("role", "值班岗位", "Duty post"),
        ("backupPhone", "备用电话（选填）", "Backup phone (optional)"), ("backupRole", "备用岗位", "Backup post"),
        ("dutyStart", "值班开始（北京时间 YYYY-MM-DDTHH:mm）", "Duty starts (Beijing time, YYYY-MM-DDTHH:mm)"),
        ("dutyEnd", "值班结束（北京时间 YYYY-MM-DDTHH:mm）", "Duty ends (Beijing time, YYYY-MM-DDTHH:mm)"),
        ("meetingName", "集合点名称", "Meeting point name"), ("meetingAddress", "集合点地址", "Meeting point address"),
        ("latitude", "纬度", "Latitude"), ("longitude", "经度", "Longitude"),
        ("checkinOpenAt", "签到开始（北京时间 YYYY-MM-DDTHH:mm）", "Check-in opens (Beijing time, YYYY-MM-DDTHH:mm)"),
        ("checkinCloseAt", "签到结束（北京时间 YYYY-MM-DDTHH:mm）", "Check-in closes (Beijing time, YYYY-MM-DDTHH:mm)")
    ]
    private static let organizerTimes: Set<String> = ["dutyStart", "dutyEnd", "checkinOpenAt", "checkinCloseAt"]

    @ViewBuilder private var organizerSection: some View {
        Section {
            if !loaded {
                Text(verbatim: PlayCloseCopy.text("正在读取", "Loading", locale))
                    .accessibilityIdentifier("attendance.organizer.loading")
            } else if loadFailed {
                CYInlineError(
                    text: Text(verbatim: PlayCloseCopy.text("联系及签到信息读取失败，请重试", "Couldn't read contact and check-in info. Try again.", locale)),
                    retryTitle: nil,
                    retryText: Text(verbatim: PlayCloseCopy.text("重试读取", "Read again", locale)),
                    retryIdentifier: "attendance.organizer.retry",
                    onRetry: { _ = Task { await load() } }
                )
            } else if let snapshot {
                Text(verbatim: dutyLabel(snapshot.dutyState))
                Text(verbatim: dutyWindow(snapshot) + PlayCloseCopy.text("（北京时间）", " (Beijing time)", locale))
                if !snapshot.phone.isEmpty {
                    Text(verbatim: "\(snapshot.role) \(snapshot.phone)")
                    Button { callDuty(backup: false) } label: {
                        Text(verbatim: PlayCloseCopy.text("联系值班岗位", "Call the duty post", locale))
                    }
                    .disabled(busy)
                }
                if !snapshot.backupPhone.isEmpty {
                    Text(verbatim: "\(snapshot.backupRole) \(snapshot.backupPhone)")
                    Button { callDuty(backup: true) } label: {
                        Text(verbatim: PlayCloseCopy.text("联系备用岗位", "Call the backup post", locale))
                    }
                    .disabled(busy)
                }
                if !snapshot.meetingName.isEmpty || !snapshot.meetingAddress.isEmpty {
                    Text(verbatim: PlayCloseCopy.text("集合点：\(snapshot.meetingName) · \(snapshot.meetingAddress)",
                                                      "Meeting point: \(snapshot.meetingName) · \(snapshot.meetingAddress)", locale))
                }
                if let latitude = snapshot.latitude, let longitude = snapshot.longitude {
                    Text(verbatim: PlayCloseCopy.text("集合点坐标：\(latitude), \(longitude)",
                                                      "Meeting coordinates: \(latitude), \(longitude)", locale))
                }
                Text(verbatim: PlayCloseCopy.text("拨号不代表已接听或救援已受理；不上传你的位置。保险不是参与必要条件。",
                                                  "Dialing does not mean the call was answered or a rescue was accepted. Your location is not uploaded. Insurance is not required to take part.", locale))
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: PlayCloseCopy.text("签到窗口：\(checkinWindow(snapshot))（北京时间）",
                                                  "Check-in window: \(checkinWindow(snapshot)) (Beijing time)", locale))
                if snapshot.receiving != true, !snapshot.receivingReason.isEmpty {
                    Text(verbatim: snapshot.receivingReason)
                }
                ForEach(Self.organizerFields, id: \.key) { field in
                    CYField(label: PlayCloseCopy.text(field.zh, field.en, locale), text: formBinding(field.key), isDisabled: busy)
                }
                Toggle(isOn: $publicConfirmed) {
                    Text(verbatim: PlayCloseCopy.text("我已确认以上岗位电话可公开，并负责其有效性",
                                                      "I confirm these duty phones may be shown, and I am responsible for them.", locale))
                }
                .disabled(busy)
                .accessibilityLabel(Text(verbatim: PlayCloseCopy.text("确认岗位电话可公开", "Confirm the duty phones may be shown", locale)))
                Button { beginSave() } label: {
                    Text(verbatim: PlayCloseCopy.text("保存联系与签到配置", "Save contact and check-in settings", locale))
                }
                .disabled(busy)
                .accessibilityIdentifier("attendance.organizer.save")
                CYField(
                    label: PlayCloseCopy.text("签到码", "Check-in code", locale),
                    placeholder: PlayCloseCopy.text("完整签到码（不是号码布）", "Full check-in code (not the bib)", locale),
                    text: $inputCredential,
                    isDisabled: busy
                )
                Button { showingScan = true } label: {
                    Text(verbatim: PlayCloseCopy.text("扫描候选码", "Scan a candidate code", locale))
                }
                .disabled(busy)
                .accessibilityIdentifier("attendance.organizer.scan")
                Button { askVerify() } label: {
                    Text(verbatim: PlayCloseCopy.text("核验到场签到", "Verify check-in", locale))
                }
                .disabled(busy)
                .accessibilityIdentifier("attendance.organizer.verify")
                Button { showingRotateConfirm = true } label: {
                    Text(verbatim: PlayCloseCopy.text("更换签到码", "Change check-in code", locale))
                }
                .disabled(busy)
            }
            if !notice.isEmpty {
                Text(verbatim: notice)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("attendance.organizer.notice")
            }
        } header: {
            Text(verbatim: PlayCloseCopy.text("赛事联络与到场签到", "Event contact & check-in", locale))
        }
    }

    private func organizerConfirm(message: String, onCancel: @escaping () -> Void, onConfirm: @escaping () -> Void) -> some View {
        CYModal(
            title: PlayCloseCopy.text("确认操作", "Confirm this action", locale),
            message: message,
            cancelTitle: PlayCloseCopy.cancel(locale),
            confirmTitle: PlayCloseCopy.text("确定", "OK", locale),
            isConfirmLoading: busy,
            onCancel: onCancel,
            onConfirm: onConfirm
        )
    }

    private func formBinding(_ key: String) -> Binding<String> {
        Binding(get: { form[key] ?? "" }, set: { form[key] = $0 })
    }

    private func dutyLabel(_ state: String) -> String {
        switch state {
        case "UNCONFIGURED": return PlayCloseCopy.text("未配置值班联络", "Duty contact is not set", locale)
        case "NOT_STARTED": return PlayCloseCopy.text("值班尚未开始", "Duty has not started", locale)
        case "ON_DUTY": return PlayCloseCopy.text("配置的值班时段内", "Inside the configured duty window", locale)
        case "ENDED": return PlayCloseCopy.text("值班已结束", "Duty has ended", locale)
        default: return PlayCloseCopy.text("值班状态未知", "Duty status is unknown", locale)
        }
    }

    private func dutyWindow(_ snapshot: OfficialAttendanceSnapshot) -> String {
        guard let start = snapshot.dutyStartMs, let end = snapshot.dutyEndMs else { return "" }
        return PlayCloseCopy.text("\(beijingStamp(start)) 至 \(beijingStamp(end))", "\(beijingStamp(start)) to \(beijingStamp(end))", locale)
    }

    private func checkinWindow(_ snapshot: OfficialAttendanceSnapshot) -> String {
        guard let start = snapshot.checkinOpenAtMs, let end = snapshot.checkinCloseAtMs else {
            return PlayCloseCopy.text("尚未配置", "Not set yet", locale)
        }
        return PlayCloseCopy.text("\(beijingStamp(start)) 至 \(beijingStamp(end))", "\(beijingStamp(start)) to \(beijingStamp(end))", locale)
    }

    private func beijingStamp(_ ms: Double) -> String {
        OfficialAttendancePlayerView.beijingStamp(ms)
    }

    private func callDuty(backup: Bool) {
        guard let snapshot else { return }
        let phone = backup ? snapshot.backupPhone : snapshot.phone
        guard !phone.isEmpty else { return }
        notice = PlayCloseCopy.text(
            "正在打开拨号；平台无法判断接听或救援是否受理。无人接听可重拨或联系备用岗位；紧急情况请按现场情况拨打110/120。",
            "Opening the phone app. This app cannot tell whether anyone answered. If nobody answers, call again or use the backup post. In an emergency, call 110 or 120.",
            locale)
        guard let url = PhoneDialLink.url(phone) else {
            notice = PlayCloseCopy.text("拨号未完成。可重试或联系备用岗位；平台未受理救援请求。",
                                        "The call did not start. Try again or use the backup post. No rescue request was filed.", locale)
            return
        }
        openURL(url)
    }

    private func beginSave() {
        guard snapshot != nil, !busy else { return }
        switch configJSON() {
        case .failure(let issue):
            notice = issue.message
        case .success:
            notice = ""
            showingSaveConfirm = true
        }
    }

    private struct ConfigIssue: Error { let message: String }

    private func configJSON() -> Result<String, ConfigIssue> {
        var object: [String: Any] = ["publicConfirmed": publicConfirmed]
        for field in Self.organizerFields {
            let value = (form[field.key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if Self.organizerTimes.contains(field.key) {
                guard value.range(of: #"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$"#, options: .regularExpression) != nil else {
                    return .failure(ConfigIssue(message: PlayCloseCopy.text("时段请填写完整北京时间", "Enter the full Beijing time.", locale)))
                }
                guard let date = OfficialAttendancePlayerView.beijingStampDate(value) else {
                    return .failure(ConfigIssue(message: PlayCloseCopy.text("时间无效", "That time is not valid.", locale)))
                }
                object[field.key] = date.timeIntervalSince1970 * 1000
            } else if field.key == "latitude" || field.key == "longitude" {
                guard !value.isEmpty else {
                    return .failure(ConfigIssue(message: PlayCloseCopy.text("请填写集合点坐标", "Enter the meeting-point coordinates.", locale)))
                }
                guard let number = Double(value), number.isFinite else {
                    return .failure(ConfigIssue(message: PlayCloseCopy.text("坐标无效", "Those coordinates are not valid.", locale)))
                }
                object[field.key] = number
            } else {
                object[field.key] = form[field.key] ?? ""
            }
        }
        guard publicConfirmed else {
            return .failure(ConfigIssue(message: PlayCloseCopy.text("请确认联系方式可公开", "Confirm the contact details may be shown.", locale)))
        }
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let json = String(data: data, encoding: .utf8) else {
            return .failure(ConfigIssue(message: PlayCloseCopy.text("时间无效", "That time is not valid.", locale)))
        }
        return .success(json)
    }

    // MARK: Reads and commands

    private func load() async {
        if let loadAttendance = popupCloseActions.loadAttendance {
            snapshot = await loadAttendance(eventID, organizer)
        }
        if !organizer, activityID > 0, let loadContact = popupCloseActions.loadOfficialContact {
            contact = await loadContact(activityID)
        }
        if let snapshot {
            claimUnknown = false
            seedForm(snapshot)
        }
        loaded = true
    }

    private func seedForm(_ snapshot: OfficialAttendanceSnapshot) {
        guard organizer, !formSeeded else { return }
        formSeeded = true
        func stamp(_ ms: Double?) -> String { ms.map { beijingStamp($0) } ?? "" }
        form = [
            "phone": snapshot.phone, "role": snapshot.role,
            "backupPhone": snapshot.backupPhone, "backupRole": snapshot.backupRole,
            "dutyStart": stamp(snapshot.dutyStartMs), "dutyEnd": stamp(snapshot.dutyEndMs),
            "meetingName": snapshot.meetingName, "meetingAddress": snapshot.meetingAddress,
            "latitude": snapshot.latitude.map { String($0) } ?? "",
            "longitude": snapshot.longitude.map { String($0) } ?? "",
            "checkinOpenAt": stamp(snapshot.checkinOpenAtMs), "checkinCloseAt": stamp(snapshot.checkinCloseAtMs)
        ]
        publicConfirmed = snapshot.publicConfirmed
    }

    /// MP `attendance-claim` with no fields: the server issues this player's code.
    private func claimCode() {
        guard let sendCommand = popupCloseActions.sendAttendanceCommand else { return }
        busy = true
        Task {
            let receipt = await sendCommand(eventID, .attendanceClaim, [:])
            if receipt == nil { claimUnknown = true }
            await load()
            busy = false
        }
    }

    private func rotateCode() {
        guard let sendCommand = popupCloseActions.sendAttendanceCommand else {
            showingRotateConfirm = false
            return
        }
        busy = true
        Task {
            defer { busy = false; showingRotateConfirm = false }
            let receipt = await sendCommand(eventID, .attendanceRotate, [:])
            if receipt?.state == .applied {
                successTicks += 1
                if let loadAttendance = popupCloseActions.loadAttendance {
                    snapshot = await loadAttendance(eventID, organizer)
                }
            } else if let message = receipt?.message, !message.isEmpty {
                if organizer { notice = message } else { toastMessage = message }
                warningTicks += 1
            }
        }
    }

    private func askVerify() {
        let code = inputCredential.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else {
            notice = PlayCloseCopy.text("请使用完整的本场签到码，不是号码布或核销码",
                                        "Use this event's full check-in code, not a bib or a redemption code.", locale)
            return
        }
        notice = ""
        showingVerifyConfirm = true
    }

    private func submitConfig() {
        guard case .success(let json) = configJSON(), let sendCommand = popupCloseActions.sendAttendanceCommand else { return }
        var fields = ["attendanceConfig": json]
        if let version = snapshot?.configVersion { fields["configVersion"] = String(version) }
        busy = true
        Task {
            defer { busy = false }
            let receipt = await sendCommand(eventID, .attendanceConfig, fields)
            if let message = receipt?.message, !message.isEmpty { notice = message }
            if receipt?.state == .applied { successTicks += 1; formSeeded = false; await load() }
            else if receipt != nil { warningTicks += 1 }
        }
    }

    private func submitVerify() {
        let code = inputCredential.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty, let sendCommand = popupCloseActions.sendAttendanceCommand else { return }
        busy = true
        Task {
            defer { busy = false }
            let receipt = await sendCommand(eventID, .attendanceVerify, ["credential": code])
            if receipt?.state == .applied {
                inputCredential = ""
                successTicks += 1
                await load()
            } else if let message = receipt?.message, !message.isEmpty {
                notice = message
                warningTicks += 1
            }
        }
    }
}

/// Success / warning haptics for the attendance section, split out of the body so it type-checks in time:
/// organizer rotate / verify results (counters), and the player's own check-in turning done on a refresh.
private struct AttendanceResultHaptics: ViewModifier {
    let successTicks: Int
    let warningTicks: Int
    let checkedIn: Bool?
    func body(content: Content) -> some View {
        content
            .cyHaptic(.success, trigger: successTicks)
            .cyHaptic(.warning, trigger: warningTicks)
            .cyHaptic(.success, trigger: checkedIn, where: Self.becameCheckedIn)
    }
    private static func becameCheckedIn(_ old: Bool?, _ new: Bool?) -> Bool {
        old == false && new == true
    }
}
