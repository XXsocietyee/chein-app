import SwiftUI

@MainActor struct ClubBadgeManagementView: View {
    @StateObject private var model: ClubBadgeHostModel
    @State private var visible = false
    @State private var creating = false
    /// CLB-r8-badges-02 (fix-r8-club): the last mutation was 创建勋章, so a failed outcome reads 勋章没有创建成功.
    @State private var lastWasCreate = false
    /// pq-club (MP badges wxml:45-58, js:236-305): 创建 keeps the sheet open while the write runs; its outcome
    /// (勋章没有创建 / 创建结果未确认) shows inside the sheet, and only a confirmed create closes it.
    @State private var createSubmitted = false
    @State private var pendingReview: ClubBadgeGrantReview?
    @State private var draft = ClubBadgeCreateDraft()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    init(host: ClubBadgeHost) { _model = StateObject(wrappedValue: ClubBadgeHostModel(host: host)) }
    var body: some View {
        let _ = model.revision
        // pp1 (pages/club/badges/index.wxml top to bottom): cy-page-title 俱乐部勋章 with the club name as its subtitle
        // (the Liquid large title, collapsing into the bar), the states, the owner's 创建勋章 primary, then
        // 全部勋章 · N 枚 over one card of badge rows with 颁发. Pull to refresh = MP enablePullDownRefresh.
        CYLargeTitleScroll(title: Text("title", tableName: "ClubBadge"), subtitle: clubSubtitle) {
            if let flow = model.flow, flow.isCurrent {
                badgeContent(flow)
            } else if model.working {
                CYSkeleton(variant: .row, label: "club.badges.loading")
            } else {
                // MP cy-state-shell 勋章列表没加载成功 + 重新加载.
                CYLiquidEmptyState(systemImage: "exclamationmark.triangle", title: "pp1.clubBadges.listError",
                                   actionTitle: "action.reload", showsOr: false) {
                    model.perform { await $0.refresh() }
                }
            }
        }
        .disabled(model.working)
        .privacySensitive()
        .socialLiquidCanvas()
        .navigationTitle(Text("title", tableName: "ClubBadge"))
        .navigationBarTitleDisplayMode(.inline)
        // CLB-badges-06: pull to refresh (MP enablePullDownRefresh) instead of a toolbar 刷新.
        .refreshable { model.perform { await $0.refresh() } }
        .onAppear { visible = true; if scenePhase == .active { model.start() } }
        .onDisappear { visible = false; creating = false; pendingReview = nil; draft = .init(); model.retire() }
        .onChange(of: scenePhase) { _, phase in
            guard visible else { return }
            creating = false; pendingReview = nil; draft = .init()
            if phase == .active { model.start() } else { model.retire() }
        }
        .onChange(of: model.flow?.isCurrent) { _, current in
            if current == false { creating = false; pendingReview = nil; draft = .init(); model.retire() }
        }
        // MP cy-sheet 创建勋章 (fields + footer primary 创建): the tier-2 layered sheet, grabber, no ✕.
        .cyLayeredSheet(isPresented: $creating, detents: [.large], onDismiss: { createSubmitted = false }) { createForm }
        .onChange(of: model.revision) { _, _ in
            guard creating, createSubmitted, !model.working, let flow = model.flow, !flow.busy else { return }
            if case .confirmed = flow.resultPresentation { creating = false; createSubmitted = false; draft = .init() }
        }
        // CLB-badges-04 (fix-r3-club-b): the member picker is the MP 颁给谁？ sheet; the grant confirm is presented from it.
        .cyLayeredSheet(isPresented: Binding(
            get: { model.flow?.pickerOpen == true },
            set: { open in
                guard !open, let flow = model.flow else { return }
                flow.closePicker(); pendingReview = nil; model.changed()
            }
        )) {
            Group { if let flow = model.flow { memberPickerSheet(flow) } }
        }
    }

    /// CLB-badges-01 (fix-r3-club-b): MP cy-page-title subtitle = the club name.
    private var clubSubtitle: Text? {
        guard let flow = model.flow, flow.isCurrent,
              let name = flow.club?.name.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return Text(verbatim: name)
    }

    @ViewBuilder private func badgeContent(_ flow: ClubBadgeManagementFlow) -> some View {
        switch flow.screenState {
        case .loading:
            CYSkeleton(variant: .row, label: "club.badges.loading")
        case .notAvailable:
            CYLiquidEmptyState(systemImage: "medal", title: "pp1.clubBadges.notAvailable")
        case .error:
            // MP cy-state-shell title 勋章列表没加载成功, primary 重新加载.
            CYLiquidEmptyState(systemImage: "exclamationmark.triangle", title: "pp1.clubBadges.listError",
                               actionTitle: "action.reload", showsOr: false) {
                model.perform { await $0.refresh() }
            }
        case .empty, .ready:
            if model.working {
                // MP badges wxml:14: a refresh over the list says 正在确认勋章列表…
                HStack(spacing: CYDS.Space.x2) {
                    ProgressView()
                    Text("club.badges.confirming")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
            if flow.error != nil || flow.refreshError != nil || flow.memberError != nil {
                // CLB-badges-07: MP cy-inline-error 列表没刷新成功 for a failed refresh, 勋章列表没加载成功 otherwise,
                // with its 重新加载 action.
                inlineIssue(Text(flow.refreshError != nil ? "refreshError" : "listError", tableName: "ClubBadge")) {
                    model.perform { await $0.refresh() }
                }
            }
            resultStatus(flow.resultPresentation, createIsPrimary: flow.canCreate)
            // MP badges wxml: 创建勋章 (cy-btn primary, owner only) sits above the list — the page's one white primary.
            if flow.isOwner {
                Button {
                    draft = .init(); creating = true
                } label: {
                    Text("create", tableName: "ClubBadge")
                }
                .buttonStyle(.cyLiquid(.primary))
                .disabled(model.working || !flow.canCreate)
                .accessibilityIdentifier("club.badges.create")
            }
            if flow.screenState == .empty {
                // MP cy-state-shell kind="empty" 还没有俱乐部勋章.
                CYLiquidEmptyState(systemImage: "medal", title: "pp1.clubBadges.empty")
            }
            if !flow.badges.isEmpty {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    // CLB-badges-06: MP 全部勋章 · N 枚 section title over one ds-card.
                    Text("allBadges \(flow.badges.count)", tableName: "ClubBadge")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text2)
                        .monospacedDigit()
                        .padding(.horizontal, CYDS.Space.x1)
                        .accessibilityAddTraits(.isHeader)
                    CYGroupedCard {
                        ForEach(flow.badges) { badge in badgeRow(badge, flow: flow) }
                    }
                }
            }
            if flow.showsOwnerOnlyNotice {
                Text("ownerOnly", tableName: "ClubBadge")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// MP cy-inline-error: a red title and the 重新加载 text action, on a card.
    private func inlineIssue(_ title: Text, retry: @escaping () -> Void) -> some View {
        CYGroupedCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Label {
                    title
                        .cyText(.bodyCompact, weight: .semibold)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                }
                .foregroundStyle(CYDS.Liquid.errorInk)
                Button(action: retry) { Text("retry", tableName: "ClubBadge") }
                    .buttonStyle(CYDSButtonStyle(kind: .text, size: .l, fullWidth: false))
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x2)
        }
    }

    /// G6-a11y: at accessibility sizes the art, name and 颁发 stack so the badge name is not squeezed.
    private var badgeRowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYSpacing.md))
    }

    /// MP badge-row: art, name + description, and 颁发 for the owner. Rows are separated by spacing, no dividers.
    private func badgeRow(_ badge: ClubBadgeRecord, flow: ClubBadgeManagementFlow) -> some View {
        badgeRowLayout {
            if let url = httpsURL(badge.iconUrl) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { Color(uiColor: .tertiarySystemFill) }
                }
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                .accessibilityHidden(true)
            } else {
                // HANDOFF-R1 MC-30: a club badge without uploaded art gets the club crest family art.
                ClubBadgeArt(name: shownName(badge) ?? "", seed: badge.badgeCode, category: .club, size: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                badgeName(badge)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let desc = shownDescription(badge) {
                    Text(verbatim: desc)
                        .cyText(.label, weight: .regular)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: CYSpacing.sm)
            if flow.canGrant {
                Button {
                    model.perform { await $0.openGrant(badge) }
                } label: {
                    Text("pp1.clubBadges.grantShort")
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                // CLB-badges-10: MP aria-label 把 X 颁给成员.
                .accessibilityLabel(Text("clubR3b.badges.grantA11y \(shownName(badge) ?? badge.badgeCode)"))
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x2)
        .frame(maxWidth: .infinity, minHeight: CYDS.Liquid.rowHeight, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    /// CLB-badges-04 (fix-r3-club-b): MP cy-sheet 颁给谁？ with the caption 勋章：X and one avatar row per member.
    private func memberPickerSheet(_ flow: ClubBadgeManagementFlow) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                VStack(spacing: CYDS.Space.x1) {
                    Text("clubR3b.badges.pickerTitle")
                        .cyText(.sheetTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    if let badgeName = flow.selectedBadgeName {
                        Text("clubR3b.badges.pickerCaption \(badgeName)")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                switch flow.memberPickerState {
                case .loading:
                    CYSkeleton(variant: .row, label: "club.badges.membersLoading")
                case .error:
                    // MP cy-inline-error 成员名单没加载成功 + 重新加载.
                    inlineIssue(Text("membersError", tableName: "ClubBadge")) {
                        model.perform { await $0.retryMembers() }
                    }
                case .empty:
                    // MP cy-state-shell kind="empty" 暂无成员.
                    CYLiquidEmptyState(systemImage: "person.2", title: "pp1.clubBadges.membersEmpty")
                case .ready, .closed:
                    CYGroupedCard {
                        ForEach(flow.members) { member in memberRow(member, flow: flow) }
                    }
                }
            }
            .padding(.horizontal, CYDS.Liquid.margin)
            .padding(.top, CYDS.Space.x6)
            .padding(.bottom, CYDS.Liquid.groupGap)
        }
        .interactiveDismissDisabled(flow.busy)
        // MP cy-danger-confirm club.badge.grant (把「X」颁给 Y？, content + consequences, 颁发勋章 / 取消): the tier-1
        // floating dialog over the picker sheet.
        .cyFloatingDialog(isPresented: Binding(get: { pendingReview != nil }, set: { if !$0 { pendingReview = nil } }),
                          dismissible: !flow.busy) {
            CYFloatingDialog(
                systemImage: "medal",
                verbatimTitle: confirmTitle,
                verbatimMessage: confirmMessage,
                verbatimPrimary: String(localized: LocalizedStringResource("grant", table: "ClubBadge", locale: locale)),
                verbatimSecondary: String(localized: LocalizedStringResource("cancel", table: "ClubBadge", locale: locale)),
                onPrimary: {
                    guard let review = pendingReview else { return }
                    pendingReview = nil
                    lastWasCreate = false
                    model.perform { await $0.confirmGrant(review) }
                },
                onSecondary: {
                    pendingReview = nil
                    model.flow?.cancelReview()
                    model.changed()
                }
            )
        }
    }

    /// MP picker-row: avatar, nickname, 主理人 mark; a tap opens the grant confirm.
    private func memberRow(_ member: ClubMember, flow: ClubBadgeManagementFlow) -> some View {
        let name = member.trimmedNickname ?? "—"
        return Button {
            flow.selectMember(member); pendingReview = flow.review; model.changed()
        } label: {
            HStack(spacing: CYDS.Space.x4) {
                // MP badges `item.avatar || '/images/d_profile.png'` (round 2 MP asset).
                ClubMPAvatar(url: member.avatar.flatMap(URL.init(string:)), name: name, size: .md)
                    .accessibilityHidden(true)
                Text(verbatim: name)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if member.isOwner {
                    Text("ownerMark", tableName: "ClubBadge")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                Spacer(minLength: CYSpacing.sm)
            }
            .padding(.horizontal, CYDS.Space.x4)
            .frame(maxWidth: .infinity, minHeight: CYDS.Liquid.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CYGroupedRowPressStyle())
        .disabled(flow.busy)
        // MP aria-label 颁给 {nickname}.
        .accessibilityLabel(Text("clubR3b.badges.pickA11y \(name)"))
    }

    /// CLB-badges-05: the title names the badge and the person (MP 把「X」颁给 Y？).
    private var confirmTitle: String {
        guard let review = pendingReview else {
            return String(localized: LocalizedStringResource("grant", table: "ClubBadge", locale: locale))
        }
        let memberName = review.member.trimmedNickname ?? "—"
        let badgeName = review.badge.badgeName ?? review.badge.badgeCode
        return String(localized: LocalizedStringResource("confirmGrantNamed \(badgeName) \(memberName)", table: "ClubBadge", locale: locale))
    }
    /// MP danger-confirm content first, then the three consequences, one per line.
    private var confirmMessage: String {
        [
            String(localized: LocalizedStringResource("confirmGrantDetail", table: "ClubBadge", locale: locale)),
            String(localized: LocalizedStringResource("confirmGrantConsequence1", table: "ClubBadge", locale: locale)),
            String(localized: LocalizedStringResource("confirmGrantConsequence2", table: "ClubBadge", locale: locale)),
            String(localized: LocalizedStringResource("confirmGrantConsequence3", table: "ClubBadge", locale: locale)),
        ].joined(separator: "\n")
    }

    @ViewBuilder private func resultStatus(_ result: ClubBadgeResultPresentation, createIsPrimary: Bool) -> some View {
        switch result {
        case .none:
            EmptyView()
        case .storageUnavailable:
            Text("storageUnavailable", tableName: "ClubBadge")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        case .unknown:
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                // mp-club K50 (MP badges wxml:54): an unconfirmed create is titled 创建结果未确认.
                if lastWasCreate {
                    Text("clubR8b.badges.createUnknownTitle")
                        .font(.headline)
                }
                Text("unknown", tableName: "ClubBadge")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            Button { model.perform { await $0.refresh() } } label: { Text("recover", tableName: "ClubBadge") }
                .buttonStyle(CYDSButtonStyle(kind: .text, size: .l, fullWidth: false))
        case .needsReview where lastWasCreate:
            // MP badges js:264,282: 勋章没有创建成功, or the server's own sentence when it gave one.
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                // CLB-r8-badges-02 (MP badges wxml:56): title 勋章没有创建; the line under it is the server's sentence,
                // else 勋章没有创建成功.
                Text("clubR8b.badges.createFailedTitle")
                    .font(.headline)
                if let message = model.flow?.operationMessage, !message.isEmpty {
                    Text(verbatim: message).font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Text("clubR8b.badges.createFailed").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("club.badges.createFailed")
        case .needsReview:
            Text("actionNeedsReview", tableName: "ClubBadge")
                .fixedSize(horizontal: false, vertical: true)
        case .notSent:
            Text("notSent", tableName: "ClubBadge")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        case .confirmed(let receipt):
            receiptLine(receipt)
        case .historical(let receipt):
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text("historicalResult", tableName: "ClubBadge")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                receiptLine(receipt)
            }
        }
    }

    /// Known receipt states stay on the ClubBadge table. Anything else uses the existing unknown sentence, never a raw key.
    private func receiptLine(_ receipt: ClubBadgeOriginalReceipt) -> some View {
        let known = ["CREATED", "GRANTED", "ALREADY_GRANTED"].contains(receipt.state)
        return Label {
            if known {
                Text(LocalizedStringKey("receipt." + receipt.state), tableName: "ClubBadge")
            } else {
                Text("unknown", tableName: "ClubBadge")
            }
        } icon: {
            Image(systemName: known ? "checkmark.seal" : "questionmark.circle")
                .accessibilityHidden(true)
        }
        .foregroundStyle(known ? CYColor.successText : Color.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    /// MP cy-sheet 创建勋章: 勋章名 (required, counter) and 说明（选填） (textarea, counter) as Liquid pill fields with
    /// their inline errors, and the footer primary 创建 pinned above the keyboard.
    private var createForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Liquid.fieldGap) {
                Text("create", tableName: "ClubBadge")
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, CYDS.Space.x2)
                // CLB-badges-02 (fix-r3-club-b): MP cy-field placeholders, 说明（选填）, inline errors.
                CYField(
                    label: String(localized: LocalizedStringResource("name", table: "ClubBadge", locale: locale)),
                    placeholder: appLocalized("clubR3b.badges.namePrompt", locale: locale),
                    text: $draft.name,
                    isRequired: true,
                    maxLength: 120,
                    errorText: draft.name.isEmpty ? nil : nameIssue.map { ClubBadgeValidationCopy.localized($0, locale: locale) }
                )
                CYField(
                    label: appLocalized("clubR3b.badges.descriptionOptional", locale: locale),
                    placeholder: appLocalized("clubR3b.badges.descriptionPrompt", locale: locale),
                    text: $draft.description,
                    maxLength: 255,
                    multiline: true,
                    errorText: descriptionIssue.map { ClubBadgeValidationCopy.localized($0, locale: locale) }
                )
            }
            .padding(.horizontal, CYDS.Liquid.margin)
            .padding(.top, CYDS.Space.x6)
            // pq-club (MP badges wxml:54-56 cy-inline-error under the fields): the create outcome stays in the sheet.
            if createSubmitted, !model.working, let flow = model.flow {
                switch flow.resultPresentation {
                case .unknown, .needsReview, .notSent, .storageUnavailable:
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        resultStatus(flow.resultPresentation, createIsPrimary: false)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .padding(.horizontal, CYDS.Liquid.margin)
                    .padding(.top, CYDS.Space.x4)
                    .accessibilityIdentifier("club.badges.createSheetResult")
                default:
                    EmptyView()
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .cyBottomCTA {
            Button {
                let submitted = draft; lastWasCreate = true; createSubmitted = true
                model.perform { await $0.create(submitted) }
            } label: {
                Text("pp1.clubBadges.createSubmit")
            }
            .buttonStyle(.cyLiquid(.primary, isLoading: createSubmitted && model.working))
            .disabled(draft.validation != nil || model.flow?.canCreate != true)
        }
    }

    @ViewBuilder private func badgeName(_ badge: ClubBadgeRecord) -> some View {
        if let name = shownName(badge) { Text(verbatim: name) }
        else { Text("unnamed", tableName: "ClubBadge") }
    }
    private func shownName(_ badge: ClubBadgeRecord) -> String? {
        let name = badge.badgeName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? nil : name
    }
    private func shownDescription(_ badge: ClubBadgeRecord) -> String? {
        let desc = badge.badgeDesc?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return desc.isEmpty ? nil : desc
    }
    /// The Core draft returns one sentence; it belongs to the field it describes.
    private var nameIssue: String? {
        let name = draft.normalizedName
        return name.isEmpty || name.utf16.count > 120 ? draft.validation : nil
    }
    private var descriptionIssue: String? {
        nameIssue == nil ? draft.validation : nil
    }
    private func httpsURL(_ raw: String?) -> URL? {
        guard let raw, let url = URL(string: raw), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }
}

/// G2 pages-ops: the Core draft returns the MP sentence (pages/club/utils/club-badge.js:59-61); show it in the reader's
/// language through the catalog. An unknown sentence is shown as given.
enum ClubBadgeValidationCopy {
    /// Core sentence → catalog key (i18n r2 lookup table: the sentence is matched, never shown as is).
    private static let keys: [String: String] = [
        "请填写勋章名": "clubBadge.validation.nameRequired",
        "勋章名最多 120 个字": "clubBadge.validation.nameTooLong",
        "说明最多 255 个字": "clubBadge.validation.descTooLong",
    ]

    static func localized(_ message: String, locale: Locale) -> String {
        guard let key = keys[message] else { return message }
        return appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
    }
}
