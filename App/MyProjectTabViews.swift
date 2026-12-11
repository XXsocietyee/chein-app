import SwiftUI

/// Host-provided own-shelf for the "模板" tab of mini-program subpackageA/pages/myproject.
/// Absent hosts show an explicit unavailable state instead of reusing `api/project/my` rows.
struct MyProjectTemplateShelfHost {
    /// The argument leads the shelf list when it is shown inline (R7-PC-D1-4); nil for the standalone page.
    let make: @MainActor (AnyView?) -> AnyView
}

private struct MyProjectTemplateShelfKey: EnvironmentKey {
    static let defaultValue: MyProjectTemplateShelfHost? = nil
}

extension EnvironmentValues {
    var myProjectTemplateShelf: MyProjectTemplateShelfHost? {
        get { self[MyProjectTemplateShelfKey.self] }
        set { self[MyProjectTemplateShelfKey.self] = newValue }
    }
}

/// Host-provided publishing entry for the empty-state CTA and the activity create row.
/// `canPublishActivity` mirrors the mini's local `roleGuard.role() === 'club'` gate; the publishing
/// hub re-checks `api/publish/home` before any activity review, so this only decides visibility.
struct MyProjectPublishEntry {
    let canPublishActivity: Bool
    let make: @MainActor () -> AnyView
}

private struct MyProjectPublishEntryKey: EnvironmentKey {
    static let defaultValue: MyProjectPublishEntry? = nil
}

extension EnvironmentValues {
    var myProjectPublishEntry: MyProjectPublishEntry? {
        get { self[MyProjectPublishEntryKey.self] }
        set { self[MyProjectPublishEntryKey.self] = newValue }
    }
}

/// R7-PC-D1-5 (MP myproject ops sheet 收到的申请 → `/pages/coop/list/index?tab=received`). The host owns the push.
private struct MyProjectReceivedAppliesKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var myProjectReceivedApplies: (() -> Void)? {
        get { self[MyProjectReceivedAppliesKey.self] }
        set { self[MyProjectReceivedAppliesKey.self] = newValue }
    }
}

/// pq-publish (MP myproject `opsSheet`, index.wxml:122-136): 审核记录 and 另存为模板 are rows of the card's ··· ops
/// menu, not rows inside the card. `MyProjectCardOpsHost` owns the sheet and the confirm; the menu only asks for them.
struct MyProjectCardOps {
    var openAudit: (() -> Void)?
    var saveAsTemplate: (() -> Void)?
    var isEmpty: Bool { openAudit == nil && saveAsTemplate == nil }
}

private struct MyProjectCardOpsKey: EnvironmentKey {
    static var defaultValue: MyProjectCardOps { MyProjectCardOps() }
}

extension EnvironmentValues {
    var myProjectCardOps: MyProjectCardOps {
        get { self[MyProjectCardOpsKey.self] }
        set { self[MyProjectCardOpsKey.self] = newValue }
    }
}

/// One project card's ops: 审核记录 opens `CreatorAuditSheet` (MP `auditSheet`); 另存为模板 asks first in a floating
/// dialog (MP `wx.showModal` 另存为模板), then posts BL-120 `topic-template/save-as` exactly as the old in-card row did.
@MainActor struct MyProjectCardOpsHost: ViewModifier {
    let project: CreatorContentProject
    var reload: () -> Void = {}
    @Environment(\.socialRoamCapabilities) private var capabilities
    @Environment(\.myProjectMerchantScopeAccess) private var access
    @Environment(\.locale) private var locale
    @State private var auditOpen = false
    @State private var confirmingSave = false
    @State private var saving = false
    @State private var toast: String?

    private var auditTarget: CreatorAuditTarget? {
        CreatorAuditTarget.project(id: project.sourceID, bizType: project.bizType, state: project.state)
    }
    /// Browse-only merchant lists offer nothing; only topic rows can be saved as a template.
    private var canSaveAsTemplate: Bool {
        capabilities != nil && !access.isBrowseOnly && project.bizType == MyProjectBiz.topic.rawValue && project.sourceID > 0
    }

    func body(content: Content) -> some View {
        content
            .environment(\.myProjectCardOps, MyProjectCardOps(
                openAudit: auditTarget == nil ? nil : { auditOpen = true },
                saveAsTemplate: canSaveAsTemplate ? { confirmingSave = true } : nil))
            .cySheet(isPresented: $auditOpen) { Group {
                if let target = auditTarget { CreatorAuditSheet(target: target, title: project.title) }
            }.cySheet(detents: [.large]) }
            .cyRevolutConfirmModal(
                isPresented: $confirmingSave,
                title: appLocalized("pqPublish.myProject.saveAs", locale: locale),
                message: saveMessage,
                primaryTitle: appLocalized("pqPublish.myProject.saveAs", locale: locale),
                secondaryTitle: appLocalized("pqPublish.myProject.saveAs.cancel", locale: locale),
                isBusy: saving,
                onPrimary: { Task { await saveAsTemplate() } })
            .cyToast(verbatimMessage: $toast)
    }

    private var saveMessage: String {
        project.title.isEmpty
            ? appLocalized("templateAdoption.shelfNotice.untitled", locale: locale)
            : appLocalized("templateAdoption.shelfNotice \(appQuoted(project.title, locale: locale))", locale: locale)
    }

    private func saveAsTemplate() async {
        guard let capabilities, !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await TemplateAdoptionService(client: capabilities.client)
                .saveAsTemplate(topicID: project.sourceID, scope: access.isMerchantScope ? "MERCHANT" : "")
            confirmingSave = false
            toast = appLocalized("pqPublish.myProject.saveAs.done", locale: locale)
            reload()
        } catch {
            confirmingSave = false
            toast = PlayerCapabilityCopy.failure(error, fallback: appLocalized("pqPublish.myProject.saveAs.failed", locale: locale))
        }
    }
}

enum MyProjectReceivedAppliesRule {
    /// MP `canViewApplies`: a topic whose pool is open (clubOpen / merchantOpen) or already accepted.
    static func applies(_ project: CreatorContentProject) -> Bool {
        project.bizType == "topic" && ["clubOpen", "merchantOpen", "clubAccepted", "merchantAccepted"].contains(project.acceptStatus ?? "")
    }
}

/// MP `open-address.js`. Address-only search stays a query. Both coordinates also set `ll` so Maps drops a pin.
enum MyProjectAddressLink {
    @MainActor static func open(address: String, name: String?, latitude: Double? = nil, longitude: Double? = nil, openURL: OpenURLAction) {
        var items = [URLQueryItem]()
        if let latitude, let longitude, latitude.isFinite, longitude.isFinite {
            items.append(URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"))
        }
        items.append(URLQueryItem(name: "q", value: address))
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = items
        if let url = components?.url { openURL(url) }
    }
}

@MainActor struct MyProjectTemplateTabSection: View {
    let shelf: MyProjectTemplateShelfHost?
    var body: some View {
        // pp8: a Liquid grouped card row into the own-shelf, or the Liquid empty card when no host provides it.
        if let shelf {
            CYGroupedCard {
                NavigationLink { shelf.make(nil) } label: {
                    CYCardRow(systemImage: "square.stack.3d.up", title: "myProject.template.open", trailing: {
                        Image(systemName: "chevron.right")
                            .cyText(.meta, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    })
                }
                .buttonStyle(CYGroupedRowPressStyle())
                .accessibilityIdentifier("myProject.template.open")
            }
        } else {
            CYLiquidEmptyState(systemImage: "square.stack.3d.up.slash", title: "myProject.template.unavailable",
                               titleIdentifier: "myProject.template.unavailable")
        }
    }
}

@MainActor struct MyProjectEmptyView: View {
    let type: String
    @Environment(\.myProjectPublishEntry) private var entry
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    @State private var showsPublishEntry = false
    var body: some View {
        if let tab = MyProjectTab(rawValue: type) {
            let canPublishActivity = entry?.canPublishActivity == true && !merchantScopeAccess.isBrowseOnly
            let keys = MyProjectListPresentation.emptyKeys(for: tab, canPublishActivity: canPublishActivity)
            // R10-PC-D-N3 / pp8: MP `cy-empty kind="empty"` (subpackageA/pages/myproject/index.wxml:59) as the Liquid empty
            // card. MP TYPE_EMPTY (myproject/index.js:50-54) has `sub: ''` on every tab, so no description.
            // cta: 去发布 on 主题, 发布单场活动 on 活动 for a publisher; none otherwise.
            let cta: String? = merchantScopeAccess.isBrowseOnly || entry == nil
                ? nil : MyProjectListPresentation.emptyCTAKey(for: tab, canPublishActivity: canPublishActivity)
            let openEntry: (() -> Void)? = cta == nil ? nil : { showsPublishEntry = true }
            CYLiquidEmptyState(systemImage: "tray", title: LocalizedStringKey(keys.title),
                               actionTitle: cta.map { LocalizedStringKey($0) }, showsOr: false,
                               actionIdentifier: "myProject.emptyCTA." + type,
                               action: openEntry)
                .accessibilityIdentifier("myProject.empty." + type)
                .navigationDestination(isPresented: $showsPublishEntry) {
                    if let entry { entry.make() }
                }
        } else {
            CYEmptyState(systemImage: "tray", "creatorContent.empty")
        }
    }
}

private struct MyProjectMerchantScopeAccessKey: EnvironmentKey {
    static let defaultValue = MyProjectMerchantScopeAccess()
}

extension EnvironmentValues {
    var myProjectMerchantScopeAccess: MyProjectMerchantScopeAccess {
        get { self[MyProjectMerchantScopeAccessKey.self] }
        set { self[MyProjectMerchantScopeAccessKey.self] = newValue }
    }
}

@MainActor struct MyProjectMerchantBrowseOnlyBanner: View {
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    var body: some View {
        if let notice = merchantScopeAccess.browseOnlyNotice {
            Text(verbatim: notice)
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("myProject.merchant.browseOnlyNotice")
        }
    }
}

/// Card lines the mini-program derives locally: role tag, pending dot, schedule text, and resolved card route.
@MainActor struct MyProjectCardMeta: View {
    let project: CreatorContentProject
    let chinese: Bool
    var canEditActivity: Bool = true
    /// pp8: false when the card draws the pending dot and 档期 itself in its head row (`MyProjectCardHeadLine`).
    var includesHead: Bool = true
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    @Environment(\.openURL) private var openURL

    var resolvedRoute: MyProjectCardRoute? {
        MyProjectListPresentation.resolveRoute(
            project,
            canEditActivity: canEditActivity,
            merchantScopeAccess: merchantScopeAccess
        )
    }

    var body: some View {
        let card = MyProjectListPresentation.card(
            project,
            canEditActivity: canEditActivity,
            merchantScopeAccess: merchantScopeAccess
        )
        // myproject/index.wxml (de13d8e3) paints the date, state, and ···. It does not paint 主办 / 承办.
        if includesHead {
            if card.pending {
                Circle().fill(CYColor.dangerText).frame(width: 6, height: 6).accessibilityHidden(true)
            }
            if let when = MyProjectListPresentation.whenText(start: project.startTime, end: project.endTime, chinese: chinese) {
                Text(verbatim: when).cyText(.meta)
            }
        }
        if let address = project.addressName {
            // R7-PC-D1-6 (MP myproject/index.wxml:47 `onAddressTap`): the address opens Maps.
            // vf 12-11: MP `.mp-addr` — caption in `--cy-text-secondary` (tertiary grey), one line, 8 rpx under the
            // title, no pin glyph. The hit area reaches past the line so it stays tappable without growing the card.
            Button {
                MyProjectAddressLink.open(address: address, name: project.title,
                                          latitude: project.latitude, longitude: project.longitude, openURL: openURL)
            } label: {
                Text(verbatim: address)
                    .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    .lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle().inset(by: -VFTP.rpx(16)))
            }
            .padding(.top, VFTP.rpx(8))
            .buttonStyle(.plain)
            .accessibilityLabel(Text("myProject.address.open \(address)"))
            .accessibilityIdentifier("myProject.address.\(project.id)")
        }
        MyProjectTopicFactLine(project: project)
    }
}

/// pp8: MP `mp-head` leading part: the pending red dot (rejected / draft / pending) and the 档期 line, on one row.
@MainActor struct MyProjectCardHeadLine: View {
    let project: CreatorContentProject
    let chinese: Bool
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    var body: some View {
        let card = MyProjectListPresentation.card(project, merchantScopeAccess: merchantScopeAccess)
        // vf 12-11 (myproject/index.wxss `.mp-head`): gap 16 rpx; `.mp-dot` 14 rpx `--cy-danger`; `.mp-when` caption in
        // `--cy-text-tertiary`, one line (`ep1`).
        HStack(alignment: .center, spacing: VFTP.rpx(16)) {
            if card.pending {
                Circle().fill(CYColor.dangerText).frame(width: VFTP.rpx(14), height: VFTP.rpx(14)).accessibilityHidden(true)
            }
            if let when = MyProjectListPresentation.whenText(start: project.startTime, end: project.endTime, chinese: chinese) {
                Text(verbatim: when).cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    .lineLimit(1).truncationMode(.tail)
            }
        }
    }
}

/// Long-press list management. Every mutation stays disabled: toggle/cancel/delete have no reviewed
/// endpoint allowlist entry yet, so the menu only explains which actions the mini-program offers here.
/// PC-D-1-4: the row's operations are also on a visible 「···」 (MP PG-084); a context menu must not be the only
/// entry. Shown only when the sheet would offer something.
/// vf 12-11: the ··· opens the MP ops sheet (`cy-sheet inset` + Threads `tm` groups, myproject/index.wxml:122-136)
/// instead of an anchored menu: rows in MP order 编辑 · 收到的申请 · 上下架 · 取消 · 审核记录 · 另存为模板, then 删除 alone
/// in a red group. A picked row closes the sheet first and runs when it has gone, so the audit sheet / confirm it
/// opens never stacks on it. The glyph is MP `···`: body 28 rpx bold in `--cy-text-secondary`, 88 rpx hit box.
@MainActor struct MyProjectRowMoreButton: View {
    let project: CreatorContentProject
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    @Environment(\.myProjectMutation) private var mutation
    @Environment(\.myProjectTopicCancel) private var topicCancel
    @Environment(\.myProjectReceivedApplies) private var receivedApplies
    @Environment(\.myProjectActivityEdit) private var activityEdit
    @Environment(\.myProjectCardOps) private var cardOps
    @State private var showsOps = false
    @State private var pendingAction: (() -> Void)?

    /// The same rows `MyProjectRowOperationsMenu` offers, in the MP ops-sheet order.
    private var items: [MyProjectOpsSheetItem] {
        var rows: [MyProjectOpsSheetItem] = []
        let card = MyProjectListPresentation.card(project, merchantScopeAccess: merchantScopeAccess)
        let biz = MyProjectBiz(rawValue: project.bizType)
        if let activityEdit, MyProjectActivityEditRule.applies(project, merchantScopeAccess: merchantScopeAccess) {
            rows.append(.init(id: "myProject.op.editActivity.\(project.id)", label: Text("myProject.op.edit"),
                              systemImage: "square.and.pencil", action: { activityEdit(project) }))
        }
        if let receivedApplies, MyProjectReceivedAppliesRule.applies(project) {
            rows.append(.init(id: "myProject.op.received.\(project.id)", label: Text("myProject.op.viewApplies"),
                              systemImage: "list.bullet", action: receivedApplies))
        }
        if let mutation, let biz, card.operations.contains(.toggle) {
            let online = card.online
            let sourceID = project.sourceID
            rows.append(.init(id: "myProject.op.toggle.\(project.id)", label: Text(LocalizedStringKey(card.toggleKey)),
                              systemImage: "flag", action: {
                                  _ = Task { await mutation.begin(.toggleOnline(biz: biz, id: sourceID, currentlyOnline: online)) }
                              }))
        }
        if card.operations.contains(.cancel) {
            // MP: 取消主题并退款 for a topic (publisher cancel flow, reads cancel_preview first), 取消活动 for an activity.
            if let topicCancel, biz == .topic {
                let sourceID = project.sourceID
                rows.append(.init(id: "myProject.op.cancelTopic.\(project.id)", label: Text("vfTP.myProject.op.cancelTopic"),
                                  systemImage: "xmark", action: { topicCancel(sourceID) }))
            } else if let mutation, biz == .activity {
                let sourceID = project.sourceID
                let title = project.title
                rows.append(.init(id: "myProject.op.cancel.\(project.id)", label: Text("vfTP.myProject.op.cancelActivity"),
                                  systemImage: "xmark", action: {
                                      _ = Task { await mutation.beginActivityCancel(id: sourceID, title: title) }
                                  }))
            }
        }
        if let openAudit = cardOps.openAudit {
            rows.append(.init(id: "myProject.audit.\(project.id)", label: Text("audit.entry", tableName: "PlayCreatorTail"),
                              systemImage: "info.circle", action: openAudit))
        }
        if let saveAsTemplate = cardOps.saveAsTemplate {
            rows.append(.init(id: "template.saveAs.\(project.sourceID)", label: Text("pqPublish.myProject.saveAs"),
                              systemImage: "doc.on.doc", action: saveAsTemplate))
        }
        if let mutation, let biz, card.operations.contains(.delete) {
            let sourceID = project.sourceID
            rows.append(.init(id: "myProject.op.delete.\(project.id)", label: Text("myProject.op.delete"),
                              systemImage: "trash", isDanger: true, action: {
                                  _ = Task { await mutation.begin(.delete(biz: biz, id: sourceID)) }
                              }))
        }
        return rows
    }

    var body: some View {
        let rows = items
        if !rows.isEmpty {
            Button { showsOps = true } label: {
                Image(systemName: "ellipsis")
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(CYColor.textTertiary)
                    .frame(width: VFTP.rpx(88), height: VFTP.rpx(88))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("更多"))
            .accessibilityIdentifier("myProject.more.\(project.id)")
            .cyLayeredSheet(isPresented: $showsOps, detents: [.height(MyProjectOpsSheet.height(for: rows))],
                            onDismiss: { runPendingAction() }) {
                MyProjectOpsSheet(items: rows) { item in
                    pendingAction = item.action
                    showsOps = false
                }
            }
        }
    }

    private func runPendingAction() {
        let action = pendingAction
        pendingAction = nil
        action?()
    }
}

/// One `.tm-row` of the MP ops sheet: label left, icon right, no description.
struct MyProjectOpsSheetItem: Identifiable {
    /// Also the row's accessibility identifier (the same ids the long-press menu uses).
    let id: String
    let label: Text
    let systemImage: String
    var isDanger = false
    let action: () -> Void
}

/// MP `style/threads-menu.wxss` inside `cy-sheet inset`: `.tm` padding 8 / 16 rpx, groups 24 rpx apart on
/// `--cy-color-bg-surface-subtle` with radius `--cy-radius-xl` (40 rpx); rows 112 rpx, padding 0 32 rpx, 1 rpx
/// `--cy-color-border-subtle` between rows, label body 28 rpx 500 in `--cy-color-text-primary`, 40 rpx icon on the right;
/// the destructive row sits alone in the last group in `--cy-color-status-danger`. Panel side padding 32 rpx.
@MainActor struct MyProjectOpsSheet: View {
    let items: [MyProjectOpsSheetItem]
    let pick: (MyProjectOpsSheetItem) -> Void

    /// Sheet height for these rows: grabber area, `.tm` padding, rows, group gap, panel bottom pad and home indicator.
    static func height(for items: [MyProjectOpsSheetItem]) -> CGFloat {
        let plain = CGFloat(items.filter { !$0.isDanger }.count)
        let danger = CGFloat(items.filter(\.isDanger).count)
        let groupGap = plain > 0 && danger > 0 ? VFTP.rpx(24) : 0
        return VFTP.rpx(56) + VFTP.rpx(8) + (plain + danger) * VFTP.rpx(112) + groupGap + VFTP.rpx(16) + VFTP.rpx(32) + VFTP.rpx(68)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: VFTP.rpx(24)) {
                group(items.filter { !$0.isDanger })
                group(items.filter(\.isDanger))
            }
            .padding(.top, VFTP.rpx(8))
            .padding(.bottom, VFTP.rpx(16))
            .padding(.horizontal, VFTP.rpx(32))
            .padding(.top, VFTP.rpx(56)) // clear of the sheet's grabber (MP `.sh__grip` area)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder private func group(_ rows: [MyProjectOpsSheetItem]) -> some View {
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                    Button { pick(item) } label: {
                        HStack(spacing: VFTP.rpx(24)) {
                            item.label
                                .cyText(.body, weight: .medium)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: item.systemImage)
                                .resizable()
                                .scaledToFit()
                                .frame(width: VFTP.rpx(40), height: VFTP.rpx(40))
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(item.isDanger ? CYColor.dangerText : CYColor.textPrimary)
                        .padding(.horizontal, VFTP.rpx(32))
                        .frame(maxWidth: .infinity, minHeight: VFTP.rpx(112), alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CYListRowButtonStyle())
                    .accessibilityIdentifier(item.id)
                }
            }
            .background(CYColor.bgSurfaceSubtle)
            .clipShape(RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
        }
    }
}

@MainActor struct MyProjectRowOperationsMenu: View {
    let project: CreatorContentProject
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    static func hasOperations(_ rows: [CreatorContentProject], merchantScopeAccess: MyProjectMerchantScopeAccess = .init()) -> Bool {
        rows.contains { !MyProjectListPresentation.card($0, merchantScopeAccess: merchantScopeAccess).operations.isEmpty }
    }
    @Environment(\.myProjectMutation) private var mutation
    @Environment(\.myProjectTopicCancel) private var topicCancel
    @Environment(\.myProjectReceivedApplies) private var receivedApplies
    @Environment(\.myProjectCardOps) private var cardOps
    var body: some View {
        // fix-1128b-social #27: MP ops sheet 编辑 first (activity rows with live edit grants).
        MyProjectActivityEditButton(project: project)
        // R7-PC-D1-5: 收到的申请 sits after 编辑 in the MP ops sheet.
        if let receivedApplies, MyProjectReceivedAppliesRule.applies(project) {
            Button { receivedApplies() } label: { Label("myProject.op.viewApplies", systemImage: "list.bullet") }
                .accessibilityIdentifier("myProject.op.received.\(project.id)")
        }
        // While 上下架 / 取消 / 删除 are gated the long-press menu offers nothing rather than a column of
        // disabled rows. Once composition supplies a live mutator the list injects its model here.
        let card = MyProjectListPresentation.card(project, merchantScopeAccess: merchantScopeAccess)
        // PC-D-1-2: MP 取消主题并退款 (myproject index.js:610-638) opens the publisher cancel flow, which reads
        // `cancel_preview` (refund count) before the confirm. The refund write itself stays behind its grant.
        if let topicCancel, MyProjectBiz(rawValue: project.bizType) == .topic, card.operations.contains(.cancel) {
            Button("vfTP.myProject.op.cancelTopic", role: .destructive) { topicCancel(project.sourceID) }
                .accessibilityIdentifier("myProject.op.cancelTopic.\(project.id)")
        }
        let biz = MyProjectBiz(rawValue: project.bizType)
        if let mutation, let biz {
            ForEach(card.operations.filter { $0 != .delete }, id: \.self) { operation in
                switch operation {
                case .toggle:
                    Button(LocalizedStringKey(card.toggleKey)) {
                        Task { await mutation.begin(.toggleOnline(biz: biz, id: project.sourceID, currentlyOnline: card.online)) }
                    }
                    .accessibilityIdentifier("myProject.op.toggle.\(project.id)")
                case .cancel where biz == .activity:
                    // R7-PC-D1-2 (MP myproject/index.js:589-607): read cancel_preview first; the confirm names the paid players.
                    Button("vfTP.myProject.op.cancelActivity", role: .destructive) {
                        Task { await mutation.beginActivityCancel(id: project.sourceID, title: project.title) }
                    }
                    .accessibilityIdentifier("myProject.op.cancel.\(project.id)")
                default:
                    EmptyView()
                }
            }
        }
        // pq-publish: MP ops sheet order — … 审核记录 → 另存为模板 → 删除 (last, destructive).
        if let openAudit = cardOps.openAudit {
            Button(action: openAudit) {
                Label { Text("audit.entry", tableName: "PlayCreatorTail") } icon: { Image(systemName: "doc.text.magnifyingglass") }
            }
            .accessibilityIdentifier("myProject.audit.\(project.id)")
        }
        if let saveAsTemplate = cardOps.saveAsTemplate {
            Button(action: saveAsTemplate) {
                Label("pqPublish.myProject.saveAs", systemImage: "square.on.square")
            }
            .accessibilityIdentifier("template.saveAs.\(project.sourceID)")
        }
        if let mutation, let biz, card.operations.contains(.delete) {
            Button("myProject.op.delete", role: .destructive) {
                Task { await mutation.begin(.delete(biz: biz, id: project.sourceID)) }
            }
            .accessibilityIdentifier("myProject.op.delete.\(project.id)")
        }
    }
}

extension AppSession {
    /// Ordinary publishing hub; activity visibility follows the local session role like the mini.
    @MainActor func myProjectPublishEntry() -> MyProjectPublishEntry {
        .init(canPublishActivity: publishingSession?.role == "club",
              make: { AnyView(SessionPublishingModesView().environmentObject(self).id(self.publishingSession?.epoch)) })
    }

    /// Same own-shelf the template launch page opens; reads `/api/template/my-list` through the session coordinator.
    @MainActor func myProjectTemplateShelf(header: AnyView? = nil) -> AnyView {
        AnyView(TemplateAuthoringMineView(coordinator: templateShelfCoordinator(), sessionRevision: sessionRevision,
            memberDetail: { AnyView(SessionOwnedMemberTemplateDetailView(id: $0)) },
            ownerConfiguration: { AnyView(SessionOwnedTemplateConfigurationView(id: $0)) },
            creatorConsent: { AnyView(SessionWorkshopCreatorConsentView(selection: $0)) },
            embeddedHeader: header,
            createTemplate: { sessionTemplateAuthoringEntry(self, scope: $0) })
            .id(templateShelfViewIdentity))
    }
}
