import AVFoundation
import SwiftUI

@MainActor final class StoreCharacterModel: ObservableObject {
    let coordinator: StoreCharacterCoordinator
    let reform: StoreCharacterReformContext?
    /// Knowledge review for this merchant. Publish stays on the waiting-source capability.
    let authorFlow: MerchantNPCKnowledgeAuthorFlow?
    @Published private(set) var revision = 0
    init(_ coordinator: StoreCharacterCoordinator, reform: StoreCharacterReformContext?, authorFlow: MerchantNPCKnowledgeAuthorFlow? = nil) {
        self.coordinator = coordinator; self.reform = reform; self.authorFlow = authorFlow
        coordinator.onChange = { [weak self] in self?.revision += 1 }
    }
}

/// W04/W05 inputs for the dormant scope section. Supplied only by the offline fixture.
struct StoreCharacterReformContext {
    let projection: StoreCharacterSceneProjection
    let draft: StoreCharacterAIDraftStatus
}

private func t(_ key: LocalizedStringKey) -> Text { Text(key, tableName: "StoreCharacter") }

/// Native `pages/merchant/decor/ai-npc` (AI 店铺角色): home view, avatar view and their sheets.
@MainActor struct MerchantStoreCharacterView: View {
    @StateObject private var model: StoreCharacterModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var toastMessage: String?
    /// MP `cy_ai_npc_intro_seen`: the four-step intro shows once; ✕ / 跳过 / 知道了 all count as seen.
    @AppStorage(StoreCharacterIntroSheet.seenKey) private var introSeen = false
    @State private var introPresented = false
    /// MP M-28 (ai-npc index.wxml `editing`): the home rows are read-only until the bottom 编辑 toggle is on;
    /// 完成编辑 turns them read-only again. The coordinator's write gates are unchanged.
    @State private var editing = false
    init(coordinator: StoreCharacterCoordinator, reform: StoreCharacterReformContext? = nil, authorFlow: MerchantNPCKnowledgeAuthorFlow? = nil) {
        _model = StateObject(wrappedValue: .init(coordinator, reform: reform, authorFlow: authorFlow))
    }
    private var c: StoreCharacterCoordinator { model.coordinator }

    var body: some View {
        content
            .navigationTitle(c.screen == .home ? t("storeCharacter.title.home") : t("storeCharacter.title.avatar")).navigationBarTitleDisplayMode(.inline)
            // type-and-chrome §3: the coordinator decides (avatar sub-screen, unsaved text, saving); the system back
            // and swipe return as soon as nothing needs guarding.
            .cyGuardedBack(when: c.screen != .home || c.saving || !c.home.sameText(c.saved)) {
                if c.back() == .leave { dismiss() }
            }
            .task { await c.load() }
            .task(id: c.shouldPoll) { await poll() }
            .task(id: deniedKey) { await autoExit() }
            .onAppear { c.setPageVisible(scenePhase == .active) }
            .onDisappear { c.setPageVisible(false) }
            .onChange(of: scenePhase) { _, phase in
                c.setPageVisible(phase == .active)
                if phase == .active, c.homeVoiceStatus == .pending { Task { await c.refreshVoice() } }
            }
            .cySheet(isPresented: fieldPresented) {
                StoreCharacterFieldSheet(model: model)
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.merchant)
            }
            .cySheet(isPresented: presetsPresented) {
                StoreCharacterPresetSheet(model: model)
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.merchant)
            }
            .onChange(of: isReady, initial: true) { _, ready in
                if ready, !introSeen { introPresented = true }
            }
            .cyCardSheet(isPresented: $introPresented, onDismiss: { introSeen = true }) {
                StoreCharacterIntroSheet { introSeen = true; introPresented = false }
                    .themeDomain(.merchant)
            }
            .cySheet(isPresented: voicePresented) {
                StoreCharacterVoiceSheet(model: model)
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.merchant)
            }
            .onChange(of: c.notice) { _, notice in
                guard let notice else { return }
                toastMessage = storeCharacterNoticeText(notice, locale: locale)
            }
            .cyToast(verbatimMessage: $toastMessage)
            .cyModalConfirm(
                isPresented: discardPresented.wrappedValue,
                title: String(localized: LocalizedStringResource("storeCharacter.discard.title", table: "StoreCharacter", locale: locale)),
                message: String(localized: LocalizedStringResource("storeCharacter.discard.body", table: "StoreCharacter", locale: locale)),
                cancelTitle: String(localized: LocalizedStringResource("storeCharacter.discard.keep", table: "StoreCharacter", locale: locale)),
                confirmTitle: String(localized: LocalizedStringResource("storeCharacter.discard.discard", table: "StoreCharacter", locale: locale)),
                isDestructive: true,
                onCancel: { c.keepEditing() },
                onConfirm: { if c.discardChanges() == .leave { dismiss() } }
            )
            .cyModalConfirm(
                isPresented: mapPointPresented.wrappedValue,
                title: String(localized: LocalizedStringResource("storeCharacter.mapPoint.confirmTitle", table: "StoreCharacter", locale: locale)),
                message: String(localized: LocalizedStringResource("storeCharacter.mapPoint.confirmBody", table: "StoreCharacter", locale: locale)),
                cancelTitle: String(localized: LocalizedStringResource("storeCharacter.action.cancel", table: "StoreCharacter", locale: locale)),
                confirmTitle: String(localized: LocalizedStringResource("storeCharacter.action.confirmSave", table: "StoreCharacter", locale: locale)),
                onCancel: { c.cancelMapPoint() },
                onConfirm: {
                    if let value = c.mapPointConfirmation {
                        Task { await c.confirmMapPoint(value.id) }
                    }
                }
            )
            .cyDomainScreen(.merchant)
    }

    private var isReady: Bool { if case .ready = c.phase { return true }; return false }
    private var deniedKey: Bool { if case .denied = c.phase { return true }; return false }
    /// Source gate: a zero-button fail sheet that leaves after two seconds.
    private func autoExit() async {
        guard deniedKey else { return }
        try? await Task.sleep(for: .seconds(2))
        if !Task.isCancelled, deniedKey { dismiss() }
    }
    private func poll() async {
        while c.shouldPoll {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, c.shouldPoll else { return }
            await c.refreshVoice()
        }
    }
    private var fieldPresented: Binding<Bool> {
        Binding(get: { c.field != nil && c.discard == nil }, set: { if !$0 { c.closeField() } })
    }
    private var presetsPresented: Binding<Bool> {
        Binding(get: { c.presetPick != nil }, set: { if !$0 { c.closePresets() } })
    }
    private var voicePresented: Binding<Bool> {
        Binding(get: { c.voiceVisible }, set: { if !$0 { c.closeVoice() } })
    }
    private var discardPresented: Binding<Bool> {
        Binding(get: { c.discard != nil }, set: { if !$0, c.discard != nil { c.keepEditing() } })
    }
    private var mapPointPresented: Binding<Bool> {
        // Dismissal goes through the dialog's own buttons; confirm must still find its prepared value.
        Binding(get: { c.mapPointConfirmation != nil }, set: { _ in })
    }

    @ViewBuilder private var content: some View {
        switch c.phase {
        case .checking, .loading:
            CYSkeleton(variant: .detail)
                .padding(CYSpacing.pageHorizontal)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .accessibilityIdentifier("aiNPC.loading")
        case .login:
            CYEmptyState(
                systemImage: "person.crop.circle.badge.exclamationmark",
                "storeCharacter.gate.loginTitle",
                tableName: "StoreCharacter",
                detail: "storeCharacter.gate.loginReason"
            )
            .accessibilityIdentifier("aiNPC.gate.login")
        case .denied(let reason):
            VStack(spacing: CYSpacing.sm) {
                Image(systemName: "lock")
                    .cyText(.display)
                    .foregroundStyle(VFM2.palette.textTertiary)
                    .accessibilityHidden(true)
                t("storeCharacter.gate.deniedTitle")
                    .cyText(.cardTitle)
                    .foregroundStyle(VFM2.palette.textPrimary)
                denyText(reason)
                    .cyText(.meta)
                    .foregroundStyle(VFM2.palette.textTertiary)
                    .multilineTextAlignment(.center)
            }
            .padding(CYSpacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("aiNPC.gate.denied")
        case .currentReadDenied(let reason):
            // A current read refusal is not a network failure or a new initial-admission exit.
            VStack(spacing: CYSpacing.md) {
                Image(systemName: "lock")
                    .cyText(.display)
                    .foregroundStyle(VFM2.palette.textTertiary)
                    .accessibilityHidden(true)
                t("storeCharacter.gate.deniedTitle")
                    .cyText(.cardTitle)
                    .foregroundStyle(VFM2.palette.textPrimary)
                denyText(reason)
                    .cyText(.meta)
                    .foregroundStyle(VFM2.palette.textTertiary)
                    .multilineTextAlignment(.center)
                CYPillButton("storeCharacter.action.retry", style: .primary, tableName: "StoreCharacter") {
                    Task { await c.load() }
                }
                .accessibilityIdentifier("aiNPC.currentReadDenied.retry")
            }
            .padding(CYSpacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("aiNPC.currentReadDenied")
        case .failed(let message):
            VStack(spacing: CYSpacing.md) {
                Image(systemName: "exclamationmark.triangle")
                    .cyText(.display)
                    .foregroundStyle(VFM2.palette.textTertiary)
                    .accessibilityHidden(true)
                t("storeCharacter.load.failedTitle")
                    .cyText(.cardTitle)
                    .foregroundStyle(VFM2.palette.textPrimary)
                Group {
                    if let message { Text(verbatim: message) } else { t("storeCharacter.error.network") }
                }
                .cyText(.meta)
                .foregroundStyle(VFM2.palette.textTertiary)
                .multilineTextAlignment(.center)
                CYPillButton("storeCharacter.action.retry", style: .primary, tableName: "StoreCharacter") {
                    Task { await c.load() }
                }
                .accessibilityIdentifier("aiNPC.retry")
            }
            .padding(CYSpacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("aiNPC.load.failed")
        case .ready:
            // vf 12-11: MP `.dc-content` — one scroll column on the page grey, 38.5rpx side / 31rpx top padding,
            // 38.5rpx between blocks; white 38.5rpx-radius `cy-cell` cards; the 编辑 button sits in the column.
            ScrollView {
                VStack(alignment: .leading, spacing: VFM2.rpx(38.5)) {
                    if let notice = c.notice { StoreCharacterNoticeText(notice: notice).frame(maxWidth: .infinity, alignment: .leading) }
                    // MC7-23-1 (until the npc/save review): say up front that saving is closed, instead of only on a tap.
                    else if !c.canSave {
                        VStack { StoreCharacterNoticeText(notice: .writesDisabled) }.frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .contain).accessibilityIdentifier("aiNPC.writesClosed")
                    }
                    hero
                    if c.screen == .home { homeRows } else { avatarRows }
                    if c.showsReformScopes, let reform = model.reform {
                        VStack(alignment: .leading, spacing: VFM2.rpx(16)) { StoreCharacterReformSection(context: reform) }
                            .padding(VFM2.rpx(31)).frame(maxWidth: .infinity, alignment: .leading)
                            .background(VFM2.palette.bgSurface, in: RoundedRectangle(cornerRadius: VFM2.rpx(38.5), style: .continuous))
                    }
                }
                .padding(.horizontal, VFM2.rpx(38.5)).padding(.top, VFM2.rpx(31)).padding(.bottom, VFM2.rpx(46))
            }
            .scrollIndicators(.hidden)
            .cyDomainScreen(.merchant)
            .accessibilityIdentifier("aiNPC.list")
        }
    }

    private func denyText(_ reason: StoreCharacterDenyReason) -> Text {
        switch reason {
        case .notMember: return t("storeCharacter.gate.notMember")
        case .missingPermission: return t("storeCharacter.gate.missingPermission")
        case .noViewPermission: return t("storeCharacter.gate.noViewPermission")
        }
    }

    /// MP `.npc-hero` (home: 277rpx preview, 42rpx bold name, status badge, muted lines; 23rpx gaps) and
    /// `.npc-stage` (avatar: surface-subtle 46rpx-radius panel, 338rpx preview, caption and the two source pills).
    @ViewBuilder private var hero: some View {
        if c.screen == .home {
            VStack(spacing: VFM2.rpx(23)) {
                StoreCharacterPreview(avatar: c.selection, side: VFM2.rpx(277))
                Group {
                    if c.home.name.isEmpty {
                        t("storeCharacter.hero.namePlaceholder")
                    } else {
                        Text(verbatim: c.home.name).accessibilityIdentifier("aiNPC.hero.name")
                    }
                }
                .cyText(.sheetTitle).foregroundStyle(VFM2.palette.textPrimary).multilineTextAlignment(.center)
                if let badge = c.saved.badge {
                    VStack(spacing: VFM2.rpx(8)) {
                        StoreCharacterBadgeView(key: badgeKey(badge), tone: badge)
                            .accessibilityIdentifier("aiNPC.hero.badge")
                        if let reason = c.saved.rejectionReason {
                            (t("storeCharacter.hero.rejectReason") + Text(verbatim: reason))
                                .cyText(.caption)
                                .foregroundStyle(VFM2.palette.textTertiary)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("aiNPC.hero.rejectReason")
                        }
                    }
                }
                if !c.reviewText.isEmpty {
                    Text(verbatim: c.reviewText)
                        .cyText(.caption)
                        .foregroundStyle(VFM2.palette.textTertiary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("aiNPC.hero.review")
                }
            }
            .frame(maxWidth: .infinity).padding(.bottom, VFM2.rpx(8))
        } else {
            VStack(spacing: VFM2.rpx(23)) {
                StoreCharacterPreview(avatar: c.selection, side: VFM2.rpx(338))
                t("storeCharacter.avatar.previewCaption")
                    .cyText(.caption)
                    .foregroundStyle(VFM2.palette.textTertiary)
                avatarButtonsLayout {
                    sourceButton(t("storeCharacter.avatar.uploadPhoto"), id: "aiNPC.avatar.photo") { c.choosePhoto() }
                    sourceButton(t("storeCharacter.avatar.presets"), id: "aiNPC.avatar.presets") { c.openPresets() }
                }
            }
            .padding(VFM2.rpx(46))
            .frame(maxWidth: .infinity)
            .background(VFM2.palette.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2.rpx(46), style: .continuous))
        }
    }
    /// MP `.npc-sources > view` (`cy-spr`): white 85rpx pill, 25rpx label.
    private func sourceButton(_ title: Text, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title.cyText(.meta).foregroundStyle(VFM2.palette.textPrimary)
                .frame(maxWidth: .infinity, minHeight: VFM2.rpx(85))
                .background(VFM2.palette.bgSurface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(c.saving)
        .accessibilityIdentifier(id)
    }
    private func badgeKey(_ badge: StoreCharacterBadge) -> String {
        switch badge {
        case .online: return "storeCharacter.badge.online"
        case .rejected: return "storeCharacter.badge.rejected"
        case .reviewing: return "storeCharacter.badge.reviewing"
        }
    }

    @ViewBuilder private var homeRows: some View {
        StoreCharacterCard {
            StoreCharacterRow(title: t("storeCharacter.row.avatar"), value: avatarValue, id: "aiNPC.row.avatar", editing: editing) { c.openAvatar() }
            StoreCharacterRow(title: t("storeCharacter.row.voice"), value: voiceValue, id: "aiNPC.row.voice", editing: editing, hairline: false) { Task { await c.openVoice() } }
        }
        StoreCharacterCard {
            StoreCharacterRow(title: t("storeCharacter.row.name"), required: true, value: fieldValue(.name), id: "aiNPC.row.name", editing: editing) { c.editField(.name) }
            StoreCharacterRow(title: t("storeCharacter.row.greeting"), value: fieldValue(.greeting), id: "aiNPC.row.greeting", editing: editing) { c.editField(.greeting) }
            StoreCharacterRow(title: t("storeCharacter.row.persona"), value: fieldValue(.persona), id: "aiNPC.row.persona", editing: editing) { c.editField(.persona) }
            StoreCharacterRow(title: t("storeCharacter.row.knowledge"), value: fieldValue(.knowledge), id: "aiNPC.row.knowledge", editing: editing) { c.editField(.knowledge) }
            StoreCharacterRow(title: t("storeCharacter.row.mapPoint"), value: mapPointValue, id: "aiNPC.row.mapPoint", editing: editing, hairline: false) { c.chooseStorePoint() }
        }
        editBar
    }
    /// MP `toggleEditing`: the default (primary, black) `cy-btn` under the cards, 编辑 / 完成编辑; off while saving.
    private var editBar: some View {
        CYPillButton(editing ? "pqm.aiNpc.doneEditing" : "pqm.aiNpc.edit", style: .primary) {
            guard !c.saving else { return }
            editing.toggle()
        }
        .disabled(c.saving)
        .accessibilityIdentifier("aiNPC.edit")
    }
    /// MP: 已设置 / 未设置 while read-only, 上传 / 更换 while editing.
    private var avatarValue: Text {
        if editing { return t("storeCharacter.row.avatarValue") }
        return Text(LocalizedStringKey(c.saved.hasProfile ? "pqm.aiNpc.avatarSet" : "pqm.aiNpc.avatarUnset"))
    }
    private var voiceValue: Text {
        switch c.homeVoiceStatus {
        case .pending?: return t("storeCharacter.voiceValue.pending")
        case .ready?: return t("storeCharacter.voiceValue.ready")
        case .failed?: return t("storeCharacter.voiceValue.failed")
        case .none?: return t("storeCharacter.voiceValue.none")
        case nil: return t("storeCharacter.voiceValue.unknown")
        }
    }
    private func fieldValue(_ field: StoreCharacterField) -> Text {
        let value = c.home[field]
        if !value.isEmpty { return Text(verbatim: value) }
        // MP home row fallbacks: 未填写 / 选择性格 / 菜单与招牌.
        switch field {
        case .name, .greeting: return Text("merchant.npcField.empty")
        case .persona: return Text("pqm.aiNpc.personaEmpty")
        case .knowledge: return Text("pqm.aiNpc.knowledgeEmpty")
        }
    }
    private var mapPointValue: Text {
        if let address = c.mapPoint.displayAddress { return Text(verbatim: address) }
        return c.mapPoint.hasPoint ? t("storeCharacter.mapPoint.selected") : t("storeCharacter.mapPoint.unset")
    }

    /// Upload / presets side by side; stacked at accessibility text sizes so neither title truncates.
    private var avatarButtonsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: VFM2.rpx(19))) : AnyLayout(HStackLayout(spacing: VFM2.rpx(19)))
    }
    /// MP avatar view after the stage: `cy-inline-error kind="error"` 暂未完成, then the primary 保存形象 / 重试保存.
    @ViewBuilder private var avatarRows: some View {
        if let issue = c.saveIssue { StoreCharacterSaveIssueView(model: model, issue: issue) }
        if let confirmation = c.saveConfirmation, confirmation.origin == .avatar {
            StoreCharacterSaveConfirmationSection(model: model, confirmation: confirmation)
        } else {
            Button { c.saveAvatar() } label: {
                HStack {
                    Spacer()
                    if c.saving { ProgressView() }
                    (c.saveIssue == nil ? t("storeCharacter.avatar.save") : t("storeCharacter.avatar.retrySave")).bold()
                    Spacer()
                }
            }
            .buttonStyle(.cy(.primary, .l)).disabled(c.saving || c.saveLocked).accessibilityIdentifier("aiNPC.avatar.save")
        }
    }
}

/// vf 12-11: mini-program rpx → pt on the 390 pt design width (MP 750 rpx); merchant pages are the light domain.
private enum VFM2 {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    static var palette: CYDomainPalette { CYDomainPalette(.merchant) }
}

/// MP `.dc-card.dc-fields`: white card, 38.5rpx radius, rows stacked with their own hairlines.
private struct StoreCharacterCard<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(VFM2.palette.bgSurface, in: RoundedRectangle(cornerRadius: VFM2.rpx(38.5), style: .continuous))
    }
}

/// MP `cy-badge type="status"`: soft capsule, variant icon (success check / warning clock), 24rpx medium label.
private struct StoreCharacterBadgeView: View {
    let key: String
    let tone: StoreCharacterBadge
    var body: some View {
        let palette = VFM2.palette
        let fg: Color = tone == .online ? palette.success : tone == .rejected ? palette.warning : palette.textTertiary
        let bg: Color = tone == .online ? palette.successSoft : tone == .rejected ? palette.warningSoft : palette.bgSurfaceSubtle
        return HStack(spacing: VFM2.rpx(8)) {
            if tone != .reviewing { Image(systemName: tone == .online ? "checkmark" : "clock").accessibilityHidden(true) }
            Text(LocalizedStringKey(key), tableName: "StoreCharacter")
        }
        .cyText(.caption, weight: .medium)
        .foregroundStyle(fg)
        .padding(.horizontal, VFM2.rpx(18))
        .frame(minHeight: VFM2.rpx(40))
        .background(bg, in: Capsule())
    }
}

/// MP `cy-cell` inside `.dc-fields`: 104rpx row, 31rpx side padding, 192rpx label column (25rpx primary, red `*`),
/// right-aligned one-line 23rpx tertiary value, chevron only while editing, 1px hairline inset 31rpx both sides.
private struct StoreCharacterRow: View {
    let title: Text
    var required = false
    let value: Text
    let id: String
    /// MP M-28: read-only rows show no chevron and ignore taps until 编辑 is on.
    var editing = true
    var hairline = true
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        Button { if editing { action() } } label: {
            HStack(spacing: VFM2.rpx(8)) {
                if dynamicTypeSize.isAccessibilitySize {
                    // Accessibility sizes: the value goes under the title instead of being cut to one line beside it.
                    VStack(alignment: .leading, spacing: 4) {
                        titleLine
                        value.cyText(.caption).foregroundStyle(VFM2.palette.textTertiary).lineLimit(3)
                    }
                    Spacer(minLength: 0)
                } else {
                    titleLine.frame(minWidth: VFM2.rpx(192), alignment: .leading)
                    value.cyText(.caption).foregroundStyle(VFM2.palette.textTertiary).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                if editing {
                    Image(systemName: "chevron.right").cyText(.meta).foregroundStyle(VFM2.palette.textTertiary).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, VFM2.rpx(31))
            .frame(minHeight: VFM2.rpx(104)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
        .overlay(alignment: .bottom) {
            if hairline {
                Rectangle().fill(VFM2.palette.borderSubtle).frame(height: 1).padding(.horizontal, VFM2.rpx(31)).accessibilityHidden(true)
            }
        }
    }
    private var titleLine: some View {
        HStack(spacing: 0) {
            title.cyText(.meta).foregroundStyle(VFM2.palette.textPrimary)
            // The red asterisk is spoken as "Required".
            if required { Text(verbatim: " *").cyText(.meta).foregroundStyle(VFM2.palette.danger).accessibilityLabel(Text("creator.field.required")) }
        }
    }
}

struct StoreCharacterPreview: View {
    let avatar: StoreCharacterAvatar
    let side: CGFloat
    var body: some View {
        Group {
            if let preset = avatar.preset { MerchantNPCPresetArtwork(avatar: preset) }
            else if let url = photoURL {
                // MC7-23-3: render the saved photo avatar (MP ai-npc/index.wxml:26) instead of a grey placeholder.
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { photoPlaceholder }
                }
            } else { photoPlaceholder }
        }
        .frame(width: side, height: side)
        // MP `.npc-preview`: 46rpx radius at both sizes.
        .clipShape(RoundedRectangle(cornerRadius: VFM2.rpx(46), style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("aiNPC.preview")
    }
    /// Absolute https photo references only; a site-relative path keeps the placeholder (no base URL here).
    private var photoURL: URL? {
        guard case .photo(let source) = avatar, source.hasPrefix("https://"), let url = URL(string: source) else { return nil }
        return url
    }
    private var photoPlaceholder: some View {
        ZStack {
            VFM2.palette.bgSurfaceSubtle
            VStack(spacing: 6) {
                Image(systemName: "person.crop.square").font(.largeTitle).accessibilityHidden(true)
                t("storeCharacter.hero.photoSaved").cyText(.meta)
            }.foregroundStyle(.secondary)
        }
    }
}

private func storeCharacterNoticeText(_ notice: StoreCharacterCoordinator.Notice, locale: Locale) -> String {
    let key: String.LocalizationValue
    switch notice {
    case .saved: key = "storeCharacter.notice.saved"
    case .nameRequired: key = "storeCharacter.notice.nameRequired"
    case .nameFirst: key = "storeCharacter.notice.nameFirst"
    case .saveProfileFirst: key = "storeCharacter.notice.saveProfileFirst"
    case .photoUnavailable: key = "storeCharacter.notice.photoUnavailable"
    case .writesDisabled: key = "storeCharacter.notice.writesDisabled"
    case .mapPointUnavailable: key = "storeCharacter.notice.mapPointUnavailable"
    case .mapPointFailed(let message):
        if let message { return message }
        key = "storeCharacter.error.request"
    case .mapPointUnknown: key = "storeCharacter.notice.mapPointUnknown"
    case .readbackConfirmed: key = "storeCharacter.notice.readbackConfirmed"
    case .readbackMismatch: key = "storeCharacter.notice.readbackMismatch"
    case .voiceCleared: key = "storeCharacter.notice.voiceCleared"
    }
    return String(localized: LocalizedStringResource(key, table: "StoreCharacter", locale: locale))
}

struct StoreCharacterNoticeText: View {
    @Environment(\.locale) private var locale
    let notice: StoreCharacterCoordinator.Notice
    var body: some View {
        Text(verbatim: storeCharacterNoticeText(notice, locale: locale))
            .font(.subheadline)
            .accessibilityIdentifier("aiNPC.notice")
    }
}

struct StoreCharacterSaveIssueView: View {
    @ObservedObject var model: StoreCharacterModel
    let issue: StoreCharacterCoordinator.SaveIssue
    private var readbackFailed: Bool {
        switch issue {
        case .readbackFailed: return true
        default: return false
        }
    }
    var body: some View {
        // MP `cy-inline-error kind="error"` 暂未完成: soft red panel, ⚠ glyph, 28rpx semibold title, 22rpx sub.
        HStack(alignment: .top, spacing: VFM2.rpx(24)) {
            Image(systemName: "exclamationmark.triangle").font(.body).foregroundStyle(VFM2.palette.danger)
                .frame(width: VFM2.rpx(48), height: VFM2.rpx(48)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
                t("storeCharacter.issue.title").cyText(.bodyCompact, weight: .semibold).foregroundStyle(VFM2.palette.textPrimary)
                Group {
                    switch issue {
                    case .rejected(let message):
                        if let message { Text(verbatim: message) } else { t("storeCharacter.error.request") }
                    case .unknown: t("storeCharacter.issue.unknown")
                    case .readbackFailed: t("storeCharacter.issue.readbackFailed")
                    }
                }
                .cyText(.caption).foregroundStyle(VFM2.palette.textSecondary).fixedSize(horizontal: false, vertical: true)
                if readbackFailed {
                    Button { Task { await model.coordinator.readbackSave() } } label: {
                        t("storeCharacter.action.readback").cyText(.caption, weight: .semibold).foregroundStyle(VFM2.palette.textPrimary)
                            .frame(minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("aiNPC.save.readback")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, VFM2.rpx(16)).padding(.horizontal, VFM2.rpx(24))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VFM2.palette.dangerSoft, in: RoundedRectangle(cornerRadius: VFM2.rpx(24), style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aiNPC.save.issue")
    }
}

struct StoreCharacterSaveConfirmationSection: View {
    @ObservedObject var model: StoreCharacterModel
    let confirmation: StoreCharacterCoordinator.SaveConfirmation
    /// Native-only confirm step (no MP counterpart), drawn in the page's card language: white card, 25rpx bold heading,
    /// label / value lines, then the MP `.dc-sheet-actions` pair (退路 left, 确认 right).
    var body: some View {
        VStack(alignment: .leading, spacing: VFM2.rpx(16)) {
            t("storeCharacter.confirm.title").cyText(.meta, weight: .bold).foregroundStyle(VFM2.palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            line(t("storeCharacter.row.name"), confirmation.payload.name)
            line(t("storeCharacter.row.greeting"), confirmation.payload.greeting)
            line(t("storeCharacter.row.persona"), confirmation.payload.persona)
            line(t("storeCharacter.row.knowledge"), confirmation.payload.knowledge)
            HStack {
                t("storeCharacter.row.avatar").cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
                Spacer()
                Group {
                    if let avatar = StoreCharacterAvatar(code: confirmation.payload.avatar), let preset = avatar.preset {
                        Text(LocalizedStringKey(preset.titleKey))
                    } else { t("storeCharacter.hero.photoSaved") }
                }.cyText(.meta).foregroundStyle(VFM2.palette.textPrimary)
            }
            t("storeCharacter.confirm.reviewHint").cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
            HStack(spacing: VFM2.rpx(16)) {
                Button(role: .cancel) { model.coordinator.cancelSave() } label: { t("storeCharacter.action.cancel") }
                    .buttonStyle(.cy(.secondary, .l))
                    .accessibilityIdentifier("aiNPC.save.cancel")
                Button { Task { await model.coordinator.confirmSave(confirmation.id) } } label: { t("storeCharacter.action.confirmSave") }
                    .buttonStyle(.cy(.primary, .l))
                    .accessibilityIdentifier("aiNPC.save.confirm")
            }
        }
        .padding(VFM2.rpx(31))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VFM2.palette.bgSurface, in: RoundedRectangle(cornerRadius: VFM2.rpx(38.5), style: .continuous))
    }
    private func line(_ title: Text, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            title.cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
            Group {
                if value.isEmpty { t("storeCharacter.confirm.empty").foregroundStyle(VFM2.palette.textTertiary) } else { Text(verbatim: value) }
            }.cyText(.meta).foregroundStyle(VFM2.palette.textPrimary)
        }
    }
}

private struct StoreCharacterFieldSheet: View {
    @ObservedObject var model: StoreCharacterModel
    private var c: StoreCharacterCoordinator { model.coordinator }
    var body: some View {
        NavigationStack {
            // vf 12-11: MP `cy-sheet` > `.dc-sheet-content` (16rpx gaps) — persona is the Threads-style `.tm-group`
            // menu (tap = pick and save); text fields are the surface-subtle `.dc-input` / `.dc-textarea`, counter, 保存.
            ScrollView {
                VStack(alignment: .leading, spacing: VFM2.rpx(16)) {
                    if let edit = c.field, edit.field == .persona {
                        // MC7-23-4: MP M-28 性格三选一 (温柔 / 可爱 / 毒舌), no free text. The Chinese label is the saved
                        // value (MP writes the label into `persona`; the `personality` enum is a Core follow-up).
                        VStack(spacing: 0) {
                            ForEach(Self.personas.indices, id: \.self) { index in
                                let option = Self.personas[index]
                                let picked = edit.value == option.value
                                Button {
                                    c.updateField(option.value)
                                    c.saveField()
                                } label: {
                                    HStack(spacing: VFM2.rpx(24)) {
                                        Text(option.title).cyText(.meta, weight: picked ? Font.Weight.bold : Font.Weight.medium).foregroundStyle(VFM2.palette.textPrimary)
                                        Spacer()
                                        if picked {
                                            Image(systemName: c.saving ? "clock" : "checkmark").cyText(.cardTitle).foregroundStyle(VFM2.palette.textPrimary).accessibilityHidden(true)
                                        }
                                    }
                                    .padding(.horizontal, VFM2.rpx(32))
                                    .frame(minHeight: VFM2.rpx(112))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(c.saving || c.saveLocked)
                                .accessibilityAddTraits(picked ? [.isSelected] : [])
                                .accessibilityIdentifier("aiNPC.persona." + option.id)
                                if index < Self.personas.count - 1 {
                                    Rectangle().fill(VFM2.palette.borderSubtle).frame(height: 0.5).accessibilityHidden(true)
                                }
                            }
                        }
                        .background(VFM2.palette.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2.rpx(40), style: .continuous))
                        if let notice = c.notice { StoreCharacterNoticeText(notice: notice) }
                        if let issue = c.saveIssue { StoreCharacterSaveIssueView(model: model, issue: issue) }
                        if let confirmation = c.saveConfirmation, case .field = confirmation.origin {
                            StoreCharacterSaveConfirmationSection(model: model, confirmation: confirmation)
                        }
                    } else if let edit = c.field {
                        TextField(text: Binding(get: { c.field?.value ?? "" }, set: { c.updateField($0) }),
                                  prompt: prompt(edit.field),
                                  axis: edit.field.multiline ? .vertical : .horizontal) { label(edit.field) }
                            .lineLimit(edit.field.multiline ? 6...14 : 1...1)
                            .textFieldStyle(.plain)
                            .cyText(.meta)
                            .foregroundStyle(VFM2.palette.textPrimary)
                            .padding(.horizontal, VFM2.rpx(23))
                            .padding(.vertical, edit.field.multiline ? VFM2.rpx(23) : 0)
                            .frame(minHeight: edit.field.multiline ? VFM2.rpx(338) : VFM2.rpx(88), alignment: edit.field.multiline ? .topLeading : .leading)
                            .background(VFM2.palette.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2.rpx(23), style: .continuous))
                            .disabled(c.saving).accessibilityIdentifier("aiNPC.field.input")
                        Text(verbatim: edit.counter).cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .accessibilityIdentifier("aiNPC.field.counter")
                        if let notice = c.notice { StoreCharacterNoticeText(notice: notice) }
                        if let issue = c.saveIssue { StoreCharacterSaveIssueView(model: model, issue: issue) }
                        if let confirmation = c.saveConfirmation, case .field = confirmation.origin {
                            StoreCharacterSaveConfirmationSection(model: model, confirmation: confirmation)
                        } else {
                            Button { c.saveField() } label: {
                                HStack { Spacer(); if c.saving { ProgressView() }; t("storeCharacter.action.save").bold(); Spacer() }
                            }
                            .buttonStyle(.cy(.primary, .l))
                            .disabled(c.saving || c.saveLocked).accessibilityIdentifier("aiNPC.field.save")
                        }
                    }
                }
                .padding(.horizontal, VFM2.rpx(32)).padding(.top, VFM2.rpx(8)).padding(.bottom, VFM2.rpx(48))
            }
            .scrollIndicators(.hidden)
            .background(VFM2.palette.bgSurface.ignoresSafeArea())
            .navigationTitle(c.field.map { label($0.field) } ?? Text(verbatim: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { c.closeField() } label: { t("storeCharacter.action.close") }.disabled(c.saving).accessibilityIdentifier("aiNPC.field.close")
                }
            }
        }
        .interactiveDismissDisabled(c.saving || c.field.map { $0.value != $0.initial } == true)
        .cyDomainSheet(detents: c.field?.field.multiline == true && c.field?.field != .persona ? [.full] : [.half])
        .themeDomain(.merchant)
    }
    /// MP `PERSONALITIES` (ai-npc/index.js:30): key, saved Chinese label, display title.
    static var personas: [(id: String, value: String, title: LocalizedStringKey)] {
        [("gentle", "温柔", "merchantCoop.npc.persona.gentle"),
         ("cute", "可爱", "merchantCoop.npc.persona.cute"),
         ("savage", "毒舌", "merchantCoop.npc.persona.savage")]
    }
    /// Input prompt (the home rows now carry the MP fallbacks 未填写 / 选择性格 / 菜单与招牌).
    private func prompt(_ field: StoreCharacterField) -> Text {
        switch field {
        case .name: return t("storeCharacter.placeholder.name")
        case .greeting: return t("storeCharacter.placeholder.greeting")
        case .persona: return t("storeCharacter.placeholder.persona")
        case .knowledge: return t("storeCharacter.placeholder.knowledge")
        }
    }
    private func label(_ field: StoreCharacterField) -> Text {
        switch field {
        case .name: return t("storeCharacter.field.name")
        case .greeting: return t("storeCharacter.field.greeting")
        case .persona: return t("storeCharacter.field.persona")
        case .knowledge: return t("storeCharacter.field.knowledge")
        }
    }
}

private struct StoreCharacterPresetSheet: View {
    @ObservedObject var model: StoreCharacterModel
    private var c: StoreCharacterCoordinator { model.coordinator }
    var body: some View {
        NavigationStack {
            // vf 12-11: MP `.npc-grid` — four columns, 15rpx gaps, 156rpx tiles with a 23rpx radius and a 4rpx black
            // ring on the pick, 21rpx tertiary names; then the primary 使用这个形象 (`.dc-sheet-content`, 16rpx gaps).
            ScrollView {
                VStack(spacing: VFM2.rpx(16)) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: VFM2.rpx(15)), count: 4), spacing: VFM2.rpx(15)) {
                        ForEach(MerchantNPCPresetAvatar.all) { preset in
                            Button { c.pickPreset(preset.id) } label: {
                                VStack(spacing: VFM2.rpx(6)) {
                                    MerchantNPCPresetArtwork(avatar: preset)
                                        .frame(maxWidth: .infinity).frame(height: VFM2.rpx(156))
                                        .clipShape(RoundedRectangle(cornerRadius: VFM2.rpx(23), style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: VFM2.rpx(23), style: .continuous)
                                            .strokeBorder(c.presetPick == preset.id ? VFM2.palette.actionPrimaryBg : .clear, lineWidth: VFM2.rpx(4)))
                                    Text(LocalizedStringKey(preset.titleKey)).cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
                                        .multilineTextAlignment(.center)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(c.presetPick == preset.id ? [.isSelected] : [])
                            .accessibilityIdentifier("aiNPC.preset." + preset.id)
                        }
                    }
                    Button { c.confirmPreset() } label: { t("storeCharacter.preset.use").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.primary, .l)).accessibilityIdentifier("aiNPC.preset.use")
                }
                .padding(.horizontal, VFM2.rpx(32)).padding(.top, VFM2.rpx(8)).padding(.bottom, VFM2.rpx(48))
            }
            .scrollIndicators(.hidden)
            .background(VFM2.palette.bgSurface.ignoresSafeArea())
            .navigationTitle(t("storeCharacter.preset.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button { c.closePresets() } label: { t("storeCharacter.action.close") } }
            }
        }
    }
}

private struct StoreCharacterVoiceSheet: View {
    @ObservedObject var model: StoreCharacterModel
    private var c: StoreCharacterCoordinator { model.coordinator }
    private var status: StoreCharacterVoiceState.Status { c.voice?.status ?? .none }
    /// MC7-23-5: 试听原录音 / 暂停试听 of the enrolled sample (MP `playVoice`).
    @State private var samplePlayer: AVPlayer?
    @State private var samplePlaying = false
    private var sampleURL: URL? {
        guard let sample = c.voice?.sample, sample.hasPrefix("https://") else { return nil }
        return URL(string: sample)
    }
    private func toggleSample() {
        if samplePlaying { samplePlayer?.pause(); samplePlaying = false; return }
        guard let url = sampleURL else { return }
        let player = samplePlayer ?? AVPlayer(url: url)
        samplePlayer = player
        player.seek(to: .zero)
        player.play()
        samplePlaying = true
    }
    var body: some View {
        NavigationStack {
            // vf 12-11: MP `cy-sheet` > `.dc-sheet-content.npc-voice` — one white column with 16rpx gaps: 25rpx bold
            // heading, consent, then the state block; paired actions sit side by side (`.dc-sheet-actions`).
            ScrollView {
                VStack(alignment: .leading, spacing: VFM2.rpx(16)) {
                    t("storeCharacter.voice.heading").cyText(.meta, weight: .bold).foregroundStyle(VFM2.palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if status != .pending {
                        Toggle(isOn: Binding(get: { c.voiceConsent }, set: { c.setVoiceConsent($0) })) {
                            t("storeCharacter.voice.consent").cyText(.caption).foregroundStyle(VFM2.palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minHeight: VFM2.rpx(88))
                        .accessibilityIdentifier("aiNPC.voice.consent")
                    }
                    switch status {
                    case .pending:
                        ProgressView().frame(maxWidth: .infinity)
                        t("storeCharacter.voice.pendingBody").cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
                        Button { Task { await c.refreshVoice() } } label: { t("storeCharacter.voice.refresh") }
                            .buttonStyle(.cy(.secondary, .l)).accessibilityIdentifier("aiNPC.voice.refresh")
                    case .ready:
                        t("storeCharacter.voice.readyBody").cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
                            .accessibilityIdentifier("aiNPC.voice.ready")
                        HStack(spacing: VFM2.rpx(16)) {
                            if sampleURL != nil {
                                Button { toggleSample() } label: {
                                    Text(LocalizedStringKey(samplePlaying ? "merchantCoop.npc.voice.pauseSample" : "merchantCoop.npc.voice.playSample"))
                                }
                                .buttonStyle(.cy(.secondary, .l))
                                .accessibilityIdentifier("aiNPC.voice.playSample")
                            }
                            Button { samplePlayer?.pause(); samplePlaying = false; c.resetRecording() } label: { t("storeCharacter.voice.rerecord") }
                                .buttonStyle(.cy(.primary, .l)).accessibilityIdentifier("aiNPC.voice.rerecord")
                        }
                        if canClearVoice { clearVoiceButton }
                    case .none, .failed:
                        if status == .failed {
                            t("storeCharacter.voice.failedBody").cyText(.caption).foregroundStyle(VFM2.palette.danger)
                            if canClearVoice, c.recording == nil { clearVoiceButton }
                        }
                        if let recording = c.recording { recorded(recording) } else { voiceMode }
                    }
                    if let confirmation = c.voiceConfirmation { consentDialog(confirmation) }
                    if let confirmation = c.voiceClear { clearDialog(confirmation) }
                    if let issue = c.voiceIssue {
                        // MP `cy-inline-error kind="error"` 暂未完成 (+ 查询原请求 when the result is unknown).
                        HStack(alignment: .top, spacing: VFM2.rpx(24)) {
                            Image(systemName: "exclamationmark.triangle").font(.body).foregroundStyle(VFM2.palette.danger)
                                .frame(width: VFM2.rpx(48), height: VFM2.rpx(48)).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
                                t("storeCharacter.issue.title").cyText(.bodyCompact, weight: .semibold).foregroundStyle(VFM2.palette.textPrimary)
                                issueText(issue).cyText(.caption).foregroundStyle(VFM2.palette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, VFM2.rpx(16)).padding(.horizontal, VFM2.rpx(24))
                        .background(VFM2.palette.dangerSoft, in: RoundedRectangle(cornerRadius: VFM2.rpx(24), style: .continuous))
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("aiNPC.voice.issue")
                    }
                    if c.voiceUnknown {
                        Button { Task { await c.refreshVoice() } } label: { t("storeCharacter.voice.queryStatus") }
                            .buttonStyle(.cy(.secondary, .l)).accessibilityIdentifier("aiNPC.voice.query")
                    }
                }
                .padding(.horizontal, VFM2.rpx(32)).padding(.top, VFM2.rpx(8)).padding(.bottom, VFM2.rpx(48))
            }
            .scrollIndicators(.hidden)
            .background(VFM2.palette.bgSurface.ignoresSafeArea())
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { c.closeVoice() } label: { t("storeCharacter.action.close") }.disabled(c.voiceBusy).accessibilityIdentifier("aiNPC.voice.close")
                }
            }
        }
        .interactiveDismissDisabled(c.voiceBusy)
        .onDisappear { samplePlayer?.pause(); samplePlaying = false }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
            if let item = note.object as? AVPlayerItem, item === samplePlayer?.currentItem { samplePlaying = false }
        }
    }
    private var title: Text {
        if c.recording != nil { return t("storeCharacter.voice.titleConfirm") }
        switch status {
        case .pending: return t("storeCharacter.voiceValue.pending")
        case .ready: return t("storeCharacter.voiceValue.ready")
        default: return t("storeCharacter.voice.titleRecord")
        }
    }
    /// MP `.npc-voice-mode`: surface-subtle 28rpx-radius card — 32rpx bold title, 6rpx progress segments (current info),
    /// a white 520rpx stage with the 34rpx bold sentence over the two rings and the waveform orb, and the 104rpx
    /// dark hold button.
    @ViewBuilder private var voiceMode: some View {
        VStack(alignment: .leading, spacing: 0) {
            t("storeCharacter.voice.mode").cyText(.cardTitle, weight: .bold).foregroundStyle(VFM2.palette.textPrimary).accessibilityAddTraits(.isHeader)
            HStack(spacing: VFM2.rpx(8)) {
                ForEach(0..<StoreCharacterVoiceScript.sentenceCount, id: \.self) { index in
                    Capsule().fill(index == 0 ? VFM2.palette.info : VFM2.palette.borderSubtle).frame(height: VFM2.rpx(6))
                }
            }
            .padding(.vertical, VFM2.rpx(16))
            .accessibilityElement().accessibilityLabel(t("storeCharacter.voice.progress"))
            .accessibilityValue(Text("merchant.onboarding.progress \(1) \(StoreCharacterVoiceScript.sentenceCount)"))
            ZStack {
                GeometryReader { proxy in
                    let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height * 0.7)
                    ZStack {
                        Circle().stroke(VFM2.palette.borderStrong, lineWidth: VFM2.rpx(2)).opacity(0.2)
                            .frame(width: VFM2.rpx(430), height: VFM2.rpx(430)).position(center)
                        Circle().stroke(VFM2.palette.borderStrong, lineWidth: VFM2.rpx(2)).opacity(0.45)
                            .frame(width: VFM2.rpx(300), height: VFM2.rpx(300)).position(center)
                        Circle().fill(VFM2.palette.bgSurface)
                            .overlay(Circle().stroke(VFM2.palette.textTertiary, lineWidth: VFM2.rpx(2)))
                            .overlay(StoreCharacterWaveform().foregroundStyle(VFM2.palette.textPrimary))
                            .frame(width: VFM2.rpx(196), height: VFM2.rpx(196)).position(center)
                    }
                }
                .accessibilityHidden(true)
                VStack {
                    t("storeCharacter.voice.sentence1").cyText(.sectionTitle, weight: .bold).foregroundStyle(VFM2.palette.textPrimary)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                }
                .padding(VFM2.rpx(24))
            }
            .frame(height: VFM2.rpx(520))
            .background(VFM2.palette.bgSurface, in: RoundedRectangle(cornerRadius: VFM2.rpx(32), style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: VFM2.rpx(32), style: .continuous))
            Button {} label: {
                t("storeCharacter.voice.hold").cyText(.bodyCompact, weight: .bold).foregroundStyle(VFM2.palette.textInverse)
                    .frame(maxWidth: .infinity, minHeight: VFM2.rpx(104))
                    .background(VFM2.palette.textPrimary, in: RoundedRectangle(cornerRadius: VFM2.rpx(32), style: .continuous))
            }
            .buttonStyle(.plain).disabled(true).opacity(0.58).padding(.top, VFM2.rpx(16))
            .accessibilityIdentifier("aiNPC.voice.hold")
        }
        .padding(VFM2.rpx(24))
        .background(VFM2.palette.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2.rpx(28), style: .continuous))
        Group {
            t("storeCharacter.voice.recordingUnavailable").cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
            // MC8-23-8 (ai-npc index.wxml:303): a denied microphone grant offers 去设置开启麦克风.
            if AVAudioApplication.shared.recordPermission == .denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    Text("merchantCoop.npc.voice.openMicSettings")
                }
                .buttonStyle(.cy(.secondary, .l))
                .accessibilityIdentifier("aiNPC.voice.openMicSettings")
            }
            if c.canRecord {
                Button { c.useSyntheticRecording() } label: { t("storeCharacter.voice.useSample") }
                    .buttonStyle(.cy(.secondary, .l))
                    .disabled(c.voiceBusy || c.voiceUnknown).accessibilityIdentifier("aiNPC.voice.useSample")
            }
        }
    }
    /// MP L09: the same voice card, progress full, `.npc-voice-complete` (32rpx bold title + muted line, centred),
    /// then `.dc-sheet-actions` 重新录音 (secondary) · 确认并生成声音 (primary).
    @ViewBuilder private func recorded(_ recording: StoreCharacterRecordedSample) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            t("storeCharacter.voice.mode").cyText(.cardTitle, weight: .bold).foregroundStyle(VFM2.palette.textPrimary)
            HStack(spacing: VFM2.rpx(8)) {
                ForEach(0..<StoreCharacterVoiceScript.sentenceCount, id: \.self) { _ in
                    Capsule().fill(VFM2.palette.success).frame(height: VFM2.rpx(6))
                }
            }
            .padding(.vertical, VFM2.rpx(16)).accessibilityHidden(true)
            VStack(spacing: VFM2.rpx(8)) {
                t("storeCharacter.voice.recordedTitle").cyText(.cardTitle, weight: .bold).foregroundStyle(VFM2.palette.textPrimary)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("aiNPC.voice.recorded")
                (Text(verbatim: String(recording.durationSeconds)) + t("storeCharacter.voice.recordedHint")).cyText(.caption).foregroundStyle(VFM2.palette.textTertiary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(.vertical, VFM2.rpx(32))
        }
        .padding(VFM2.rpx(24))
        .background(VFM2.palette.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2.rpx(28), style: .continuous))
        HStack(spacing: VFM2.rpx(16)) {
            Button { c.resetRecording() } label: { t("storeCharacter.voice.rerecord") }
                .buttonStyle(.cy(.secondary, .l))
                .disabled(c.voiceBusy || c.voiceUnknown).accessibilityIdentifier("aiNPC.voice.reset")
            Button { c.prepareEnroll() } label: { t("storeCharacter.voice.enroll") }
                .buttonStyle(.cy(.primary, .l, isLoading: c.voiceBusy))
                .disabled(c.voiceBusy || c.voiceUnknown || !c.voiceConsent).accessibilityIdentifier("aiNPC.voice.enroll")
        }
        if canClearVoice { clearVoiceButton }
    }
    private var canClearVoice: Bool { c.canEnroll && (status == .ready || status == .failed) }
    private var clearVoiceButton: some View {
        Button { c.prepareClearVoice() } label: { t("storeCharacter.voice.clear") }
            .buttonStyle(.cy(.secondary, .l))
            .accessibilityIdentifier("aiNPC.voice.clear")
    }
    /// In-sheet confirm blocks (native-only steps): surface-subtle panel, 25rpx bold title, 22rpx body, then the
    /// `.dc-sheet-actions` pair — 退路 left (secondary), 确认 right.
    private func confirmPanel<Actions: View>(_ title: Text, _ message: Text, @ViewBuilder actions: () -> Actions) -> some View {
        VStack(alignment: .leading, spacing: VFM2.rpx(16)) {
            title.cyText(.meta, weight: .bold).foregroundStyle(VFM2.palette.textPrimary).accessibilityAddTraits(.isHeader)
            message.cyText(.caption).foregroundStyle(VFM2.palette.textSecondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: VFM2.rpx(16)) { actions() }
        }
        .padding(VFM2.rpx(24))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VFM2.palette.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2.rpx(28), style: .continuous))
    }
    @ViewBuilder private func clearDialog(_ confirmation: StoreCharacterCoordinator.VoiceClearConfirmation) -> some View {
        confirmPanel(t("storeCharacter.voice.clearTitle"), t("storeCharacter.voice.clearBody")) {
            Button(role: .cancel) { c.cancelClearVoice() } label: { t("storeCharacter.voice.clearCancel") }
                .buttonStyle(.cy(.secondary, .l))
                .accessibilityIdentifier("aiNPC.voice.clearCancel")
            Button(role: .destructive) { Task { await c.confirmClearVoice(confirmation.id) } } label: { t("storeCharacter.voice.clearConfirm") }
                .buttonStyle(.cy(.destructive, .l))
                .accessibilityIdentifier("aiNPC.voice.clearConfirm")
        }
    }
    @ViewBuilder private func consentDialog(_ confirmation: StoreCharacterCoordinator.VoiceConfirmation) -> some View {
        confirmPanel(t("storeCharacter.consent.title"), t("storeCharacter.consent.body")) {
            Button(role: .cancel) { c.declineVoiceConsent() } label: { t("storeCharacter.consent.decline") }
                .buttonStyle(.cy(.secondary, .l))
                .accessibilityIdentifier("aiNPC.consent.decline")
            Button { Task { await c.agreeAndEnroll(confirmation.id) } } label: { t("storeCharacter.consent.agree") }
                .buttonStyle(.cy(.primary, .l))
                .accessibilityIdentifier("aiNPC.consent.agree")
        }
    }
    private func issueText(_ issue: StoreCharacterCoordinator.VoiceIssue) -> Text {
        switch issue {
        case .server(let message): return message.map { Text(verbatim: $0) } ?? t("storeCharacter.error.request")
        case .statusUnconfirmed: return t("storeCharacter.voiceIssue.statusUnconfirmed")
        case .consentRequired: return t("storeCharacter.voiceIssue.consentRequired")
        case .consentDeclined: return t("storeCharacter.voiceIssue.consentDeclined")
        case .consentFailed: return t("storeCharacter.voiceIssue.consentFailed")
        case .enrollUnknown: return t("storeCharacter.voiceIssue.enrollUnknown")
        case .writesDisabled: return t("storeCharacter.voiceIssue.writesDisabled")
        }
    }
}

/// MP `.npc-wave`: eleven 5rpx bars, 22–62rpx tall, symmetric, 5rpx apart (static; no idle animation).
private struct StoreCharacterWaveform: View {
    private static let heights: [CGFloat] = [22, 32, 42, 54, 46, 62, 46, 54, 42, 32, 22]
    var body: some View {
        HStack(spacing: VFM2.rpx(5)) {
            ForEach(Self.heights.indices, id: \.self) { index in
                Capsule().frame(width: VFM2.rpx(5), height: VFM2.rpx(Self.heights[index]))
            }
        }
        .frame(height: VFM2.rpx(64))
    }
}

/// Reform plan v9 W04/W05, dormant: rendered only when a gate is on (offline fixture only).
private struct StoreCharacterReformSection: View {
    let context: StoreCharacterReformContext
    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                t("storeCharacter.reform.storePublic").bold()
                if let key = context.projection.storePublicKey { Text(verbatim: key).font(.caption.monospaced()).textSelection(.enabled) }
                modeText(context.projection.storeMode).cyText(.bodyCompact).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine).accessibilityIdentifier("aiNPC.reform.storePublic")
            VStack(alignment: .leading, spacing: 4) {
                t("storeCharacter.reform.themeBinding").bold()
                switch context.projection.themeBinding {
                case .notBound: t("storeCharacter.reform.themeNotBound")
                case .bound(let key): Text(verbatim: key).font(.caption.monospaced()).textSelection(.enabled)
                case .hintMismatch: t("storeCharacter.reform.themeMismatch")
                }
            }
            .accessibilityElement(children: .combine).accessibilityIdentifier("aiNPC.reform.theme")
            if !context.projection.sharesIsolation { t("storeCharacter.reform.separate").cyText(.bodyCompact) }
            if !context.projection.knowledgeReachesTheme {
                t("storeCharacter.reform.knowledgeIsolation").cyText(.bodyCompact).accessibilityIdentifier("aiNPC.reform.knowledge")
            }
        } header: { t("storeCharacter.reform.scopesHeader") }
        Section {
            LabeledContent { Text(verbatim: context.draft.stage.rawValue) } label: { t("storeCharacter.reform.draftStage") }
            ForEach(context.draft.blockers, id: \.self) { blocker in
                blockerText(blocker).cyText(.bodyCompact).accessibilityIdentifier("aiNPC.reform.blocker." + blocker.rawValue)
            }
            t("storeCharacter.reform.noGeneration").cyText(.bodyCompact).foregroundStyle(.secondary)
        } header: { t("storeCharacter.reform.draftHeader") }
    }
    private func modeText(_ mode: SceneAIAvailability.Mode) -> Text {
        switch mode {
        case .generative: return t("storeCharacter.reform.generative")
        case .nonGenerative: return t("storeCharacter.reform.nonGenerative")
        }
    }
    private func blockerText(_ blocker: MerchantPublishBlocker) -> Text {
        switch blocker {
        case .notApproved: return t("storeCharacter.blocker.notApproved")
        case .missingMerchantFacts: return t("storeCharacter.blocker.missingMerchantFacts")
        case .missingThemeApproval: return t("storeCharacter.blocker.missingThemeApproval")
        case .wrongAuthority: return t("storeCharacter.blocker.wrongAuthority")
        case .selfApproval: return t("storeCharacter.blocker.selfApproval")
        case .editedAfterReview: return t("storeCharacter.blocker.editedAfterReview")
        case .capabilityDisabled: return t("storeCharacter.blocker.capabilityDisabled")
        }
    }
}

/// MP `pages/merchant/decor/ai-npc` first-visit intro (`introSteps`): four pages, each with the two MP npc-intro
/// images (`MPAsset.FeatureIcon.*`), a title and a line. Paged floating card; 跳过 in the top bar, 下一步 / 知道了 below.
@MainActor struct StoreCharacterIntroSheet: View {
    static let seenKey = "cy_ai_npc_intro_seen"
    let onDone: () -> Void
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Step { let a: Image; let b: Image; let title: LocalizedStringKey; let line: LocalizedStringKey }
    private var steps: [Step] {
        [
            Step(a: MPAsset.FeatureIcon.convenienceStore, b: MPAsset.FeatureIcon.sparkles,
                 title: "merchantCoop.aiNpc.intro.avatar.title", line: "merchantCoop.aiNpc.intro.avatar.line"),
            Step(a: MPAsset.FeatureIcon.wavingHand, b: MPAsset.FeatureIcon.speechBalloon,
                 title: "merchantCoop.aiNpc.intro.greet.title", line: "merchantCoop.aiNpc.intro.greet.line"),
            Step(a: MPAsset.FeatureIcon.forkAndKnifeWithPlate, b: MPAsset.FeatureIcon.alarmClock,
                 title: "merchantCoop.aiNpc.intro.menu.title", line: "merchantCoop.aiNpc.intro.menu.line"),
            Step(a: MPAsset.FeatureIcon.nameBadge, b: MPAsset.FeatureIcon.performingArts,
                 title: "merchantCoop.aiNpc.intro.persona.title", line: "merchantCoop.aiNpc.intro.persona.line"),
        ]
    }
    private var isLast: Bool { step >= steps.count - 1 }

    var body: some View {
        // pp4 12-10: MP intro is a paged inset card (返回 · 分段进度 · 跳过 on top, 下一步 / 知道了 fixed in the footer);
        // v3 §10.1 switching pop-up = CYFloatingCard + CYCardPager inside `.cyCardSheet`.
        CYFloatingCard {
            VStack(spacing: CYSpacing.md) {
                header
                CYCardPager(Array(steps.indices), selection: $step) { index in
                    page(steps[index])
                }
                .layoutPriority(1)
            }
        } footer: {
            CYPillButton(isLast ? "merchantCoop.aiNpc.intro.done" : "merchantCoop.aiNpc.intro.next") {
                if isLast { onDone() } else if reduceMotion { step += 1 } else { withAnimation(CYMotion.smooth) { step += 1 } }
            }
            .accessibilityIdentifier("aiNPC.intro.next")
        }
        .accessibilityIdentifier("aiNPC.intro")
    }

    /// MP `ni-bar`: round back (hidden on the first page), one segment per step, 跳过 (hidden on the last page).
    private var header: some View {
        HStack(spacing: CYSpacing.sm) {
            CYGlassIconButton(systemImage: "arrow.left", label: "merchantCoop.aiNpc.intro.back") {
                guard step > 0 else { return }
                if reduceMotion { step -= 1 } else { withAnimation(CYMotion.smooth) { step -= 1 } }
            }
            .opacity(step > 0 ? 1 : 0)
            .disabled(step == 0)
            .accessibilityHidden(step == 0)
            .accessibilityIdentifier("aiNPC.intro.back")
            Spacer(minLength: 0)
            HStack(spacing: CYSpacing.xs) {
                ForEach(steps.indices, id: \.self) { index in
                    Capsule(style: .continuous)
                        // MP `.ni-dot`: 36×12rpx, idle scaled to 0.34 in `--cy-bg-card-2`, current in the title colour.
                        .fill(index == step ? VFM2.palette.textPrimary : VFM2.palette.bgSurfaceSubtle)
                        .frame(width: VFM2.rpx(index == step ? 36 : 12.24), height: VFM2.rpx(12))
                }
            }
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            Button("merchantCoop.aiNpc.intro.skip", action: onDone)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                .opacity(isLast ? 0 : 1)
                .disabled(isLast)
                .accessibilityHidden(isLast)
                .accessibilityIdentifier("aiNPC.intro.skip")
        }
        .padding(.horizontal, CYSpacing.pageHorizontal)
    }

    private func page(_ item: Step) -> some View {
        VStack(spacing: CYSpacing.md) {
            HStack(alignment: .bottom, spacing: CYSpacing.sm) {
                item.a.resizable().scaledToFit().frame(width: VFM2.rpx(240), height: VFM2.rpx(240))
                item.b.resizable().scaledToFit().frame(width: VFM2.rpx(128), height: VFM2.rpx(128))
            }
            .accessibilityHidden(true)
            Text(item.title)
                .cyText(.sheetTitle)
                .foregroundStyle(VFM2.palette.textPrimary)
                .multilineTextAlignment(.center)
            Text(item.line)
                .cyText(.caption)
                .foregroundStyle(VFM2.palette.textTertiary)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }
}
