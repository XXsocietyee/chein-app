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
                title: String(localized: "pqPublish.myProject.saveAs", defaultValue: "Save as template", comment: "My projects ops menu row and confirm title (MP myproject saveAsTemplate)"),
                message: saveMessage,
                primaryTitle: String(localized: "pqPublish.myProject.saveAs", defaultValue: "Save as template", comment: "My projects ops menu row and confirm title (MP myproject saveAsTemplate)"),
                secondaryTitle: String(localized: "pqPublish.myProject.saveAs.cancel", defaultValue: "Cancel", comment: "My projects save-as-template confirm: secondary button"),
                isBusy: saving,
                onPrimary: { Task { await saveAsTemplate() } })
            .cyToast(verbatimMessage: $toast)
    }

    private var saveMessage: String {
        project.title.isEmpty
            ? String(localized: "templateAdoption.shelfNotice.untitled")
            : String(localized: "templateAdoption.shelfNotice \(appQuoted(project.title, locale: locale))")
    }

    private func saveAsTemplate() async {
        guard let capabilities, !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await TemplateAdoptionService(client: capabilities.client)
                .saveAsTemplate(topicID: project.sourceID, scope: access.isMerchantScope ? "MERCHANT" : "")
            confirmingSave = false
            toast = String(localized: "pqPublish.myProject.saveAs.done", defaultValue: "Saved as a topic template", comment: "Toast after save-as-template succeeds (MP myproject _postSaveAsTemplate)")
            reload()
        } catch {
            confirmingSave = false
            toast = PlayerCapabilityCopy.failure(error, fallback: String(localized: "pqPublish.myProject.saveAs.failed", defaultValue: "Couldn't save as a template", comment: "Toast when save-as-template fails (MP myproject _postSaveAsTemplate)"))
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
            Button {
                MyProjectAddressLink.open(address: address, name: project.title,
                                          latitude: project.latitude, longitude: project.longitude, openURL: openURL)
            } label: {
                Label { Text(verbatim: address) } icon: { Image(systemName: "mappin.and.ellipse") }
                    .cyText(.meta).foregroundStyle(.secondary)
                    .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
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
        HStack(alignment: .center, spacing: CYSpacing.xs) {
            if card.pending {
                Circle().fill(CYColor.dangerText).frame(width: 6, height: 6).accessibilityHidden(true)
            }
            if let when = MyProjectListPresentation.whenText(start: project.startTime, end: project.endTime, chinese: chinese) {
                Text(verbatim: when).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
}

/// Long-press list management. Every mutation stays disabled: toggle/cancel/delete have no reviewed
/// endpoint allowlist entry yet, so the menu only explains which actions the mini-program offers here.
/// PC-D-1-4: the row's operations are also on a visible 「···」 (MP PG-084); a context menu must not be the only
/// entry. Shown only when the menu would offer something.
@MainActor struct MyProjectRowMoreButton: View {
    let project: CreatorContentProject
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    @Environment(\.myProjectMutation) private var mutation
    @Environment(\.myProjectTopicCancel) private var topicCancel
    @Environment(\.myProjectReceivedApplies) private var receivedApplies
    @Environment(\.myProjectActivityEdit) private var activityEdit
    @Environment(\.myProjectCardOps) private var cardOps
    private var hasItems: Bool {
        if !cardOps.isEmpty { return true }
        if activityEdit != nil, MyProjectActivityEditRule.applies(project, merchantScopeAccess: merchantScopeAccess) { return true }
        if receivedApplies != nil, MyProjectReceivedAppliesRule.applies(project) { return true }
        let card = MyProjectListPresentation.card(project, merchantScopeAccess: merchantScopeAccess)
        if topicCancel != nil, MyProjectBiz(rawValue: project.bizType) == .topic, card.operations.contains(.cancel) { return true }
        return mutation != nil && MyProjectBiz(rawValue: project.bizType) != nil && !card.operations.isEmpty
    }
    var body: some View {
        if hasItems {
            Menu { MyProjectRowOperationsMenu(project: project) } label: {
                Image(systemName: "ellipsis")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYColor.textSecondary)
                    .frame(width: CYSpacing.minTouchTarget, height: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("更多"))
            .accessibilityIdentifier("myProject.more.\(project.id)")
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
            Button("myProject.op.cancel", role: .destructive) { topicCancel(project.sourceID) }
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
                    Button("myProject.op.cancel", role: .destructive) {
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
