import SwiftUI

/// `cy/post-compose` and `cy/post-drafts` on one sheet. Drafts and activity lists are pushes, not a second sheet.
@MainActor struct SquareCloudComposerView: View {
    let coordinator: SocialActionCoordinator
    var offline = false
    var prefill = ""
    var nickname: String?
    var clubID: String? = nil
    var canAnnounce = false
    var allowsImages = false
    var allowsLocation = false
    var joinedHosted: () async -> SquareCloudRead<SquareComposeActivityOption> = { .permission }
    var completed: () async -> SquareCloudRead<SquareCompletedActivity> = { .permission }
    var editingPost: SquarePost? = nil
    var onClose: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.squareViewerAvatar) private var viewerAvatar
    /// vf 12-11 (MP post-compose wxss): 80 rpx rail avatar, 56 rpx footer avatar, 44 rpx tool icons.
    @ScaledMetric(relativeTo: .body) private var railAvatar: CGFloat = SquarePostsMP.rpx(80)
    @ScaledMetric(relativeTo: .body) private var footAvatar: CGFloat = SquarePostsMP.rpx(56)
    @ScaledMetric(relativeTo: .body) private var toolIcon: CGFloat = SquarePostsMP.rpx(44)
    @State private var path: [SquareCloudComposerRoute] = []
    @State private var contents = ""
    @State private var address = ""
    @State private var selectedActivity: SquareComposeActivityOption?
    @State private var asAnnouncement = false
    @State private var notice: String?
    @State private var lock = SquareComposeLock()
    @State private var review: SocialActionReview?
    @State private var preparing = false
    @State private var openedMember: String?
    @State private var drafts: [SquareCloudDraftRow] = []
    @State private var draftsLoading = false
    @State private var undo: SquareCloudDraftUndo?

    private var editing: Bool { editingPost != nil }
    private var memberID: String? {
        guard let id = coordinator.identity.accountID, id > 0 else { return nil }
        return String(id)
    }
    private var screenTitle: String {
        switch path.last {
        case .drafts: return appLocalized("square.compose.draftsTitle", locale: locale)
        case .activities: return appLocalized("square.cloud.chooseAnActivity", locale: locale)
        case .completed: return appLocalized("square.cloud.chooseAClearedActivity", locale: locale)
        case .review: return appLocalized("square.compose.confirmPublish", locale: locale)
        case nil: return editing ? appLocalized("square.compose.editPost", locale: locale) : appLocalized("square.compose.newPost", locale: locale)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            root
                .socialLiquidCanvas()
                .navigationTitle(Text(verbatim: screenTitle))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.visible, for: .navigationBar)
                .toolbar { toolbar }
                .navigationDestination(for: SquareCloudComposerRoute.self) { route in
                    destination(route)
                        .socialLiquidCanvas()
                        .navigationTitle(Text(verbatim: screenTitle))
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar(.visible, for: .navigationBar)
                }
        }
        .onAppear(perform: open)
        .onChange(of: coordinator.identity) { _, _ in identityChanged() }
        .onDisappear {
            persist()
            if lock.phase != .sending && lock.phase != .unknown { releaseReview() }
        }
        .cyHaptic(.success, trigger: lock.phase, where: Self.becameReceipt)
        .cyHaptic(.warning, trigger: lock.phase, where: Self.becameRejected)
        .accessibilityIdentifier("square.cloud.composer")
        .cyDomainScreen(.player)
    }

    /// Haptics follow the server-confirmed send result only (sending / unknown → receipt or rejected), never a restore.
    private static func becameReceipt(_ old: SquareComposeLock.Phase, _ new: SquareComposeLock.Phase) -> Bool {
        new == .receipt && (old == .sending || old == .unknown)
    }
    private static func becameRejected(_ old: SquareComposeLock.Phase, _ new: SquareComposeLock.Phase) -> Bool {
        new == .rejected && (old == .sending || old == .unknown)
    }

    private var showsEditor: Bool {
        memberID != nil && !(offline || coordinator.availability == .syntheticOnly) && coordinator.availability == .approved
    }

    @ViewBuilder private var root: some View {
        if memberID == nil {
            signedOut.accessibilityIdentifier("square.cloud.permission")
        } else if offline || coordinator.availability == .syntheticOnly {
            status(appLocalized("square.cloud.offline", locale: locale), appLocalized("square.compose.theOfflineExampleDoesNot", locale: locale), symbol: "wifi.slash").accessibilityIdentifier("square.cloud.offline")
        } else if coordinator.availability != .approved {
            status(appLocalized("square.compose.squarePublishingIsNotOpen", locale: locale), appLocalized("square.compose.noPublishChannelIsAvailable", locale: locale), symbol: "lock").accessibilityIdentifier("square.cloud.permission")
        } else {
            editor
        }
    }

    /// vf 12-11 (MP square/components/cy/post-compose): a full-width 2 rpx line under the bar, then the Threads-style
    /// editor — 80 rpx avatar on a 2 rpx thread rail, 24 rpx gap, the name (28 rpx medium), the text (28 rpx at 1.5),
    /// chips, the 44 rpx tool icons 40 rpx apart — and a footer with the small avatar, 「n/8000」 and the 发布 pill.
    private var editor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SquareThreadsHairline()
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    VStack(spacing: SquarePostsMP.rpx(12)) {
                        SquareAuthorAvatar(source: viewerAvatarSource, size: railAvatar)
                        Rectangle()
                            .fill(CYDS.Tone.hairline)
                            .frame(width: SquarePostsMP.rpx(2))
                            .frame(maxHeight: .infinity)
                            .accessibilityHidden(true)
                    }
                    .frame(width: railAvatar, height: max(railAvatar, SquarePostsMP.rpx(204)))
                    VStack(alignment: .leading, spacing: SquarePostsMP.rpx(12)) {
                        Text(verbatim: displayName)
                            .cyText(.bodyCompact, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                            .accessibilityIdentifier("square.cloud.author")
                        TextField(text: $contents, prompt: Text("square.compose.shareSomethingNew").foregroundStyle(CYDS.Tone.text3), axis: .vertical) {
                            Text("square.compose.postText")
                        }
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                        .textFieldStyle(.plain)
                        .lineLimit(3...)
                        .frame(minHeight: SquarePostsMP.rpx(88), alignment: .topLeading)
                        .disabled(lock.locksComposer)
                        .accessibilityIdentifier("square.cloud.text")
                        if let text = notice {
                            Label { Text(verbatim: text) } icon: { Image(systemName: "info.circle") }
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .accessibilityIdentifier("square.cloud.notice")
                        }
                        previews
                        tools
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, SquarePostsMP.rpx(28))
                .padding(.horizontal, CYDS.Space.x3)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .onChange(of: contents) { _, value in
            if value.count > SquareComposeRules.maxLength { contents = SquareComposeRules.clip(value) }
        }
    }

    private var viewerAvatarSource: String? {
        guard let viewerAvatar, viewerAvatar.memberID == coordinator.identity.accountID, !viewerAvatar.avatar.isEmpty else { return nil }
        return viewerAvatar.avatar
    }

    /// MP `.cmp-foot`: 20 / 24 rpx padding, 24 rpx gaps; 56 rpx avatar, the 24 rpx tertiary counter, then 发布 on the right.
    private var footer: some View {
        HStack(spacing: CYDS.Space.x3) {
            SquareAuthorAvatar(source: viewerAvatarSource, size: footAvatar)
                .accessibilityHidden(true)
            Text(verbatim: "\(contents.count)/\(SquareComposeRules.maxLength)")
                .cyText(.meta)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityLabel(Text("a11y.value.characters \(Int(contents.count)) \(Int(SquareComposeRules.maxLength))"))
                .accessibilityIdentifier("square.cloud.count")
            Spacer(minLength: 0)
            submitAction
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, SquarePostsMP.rpx(20))
        .background(CYDS.Tone.bg)
    }

    /// MP `.cmp-preview`: chips 16 rpx apart, 16 rpx under the text.
    @ViewBuilder private var previews: some View {
        if !address.isEmpty || selectedActivity != nil {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if !address.isEmpty {
                    chip(address, "mappin") { address = "" }.accessibilityIdentifier("square.cloud.address")
                }
                if let activity = selectedActivity {
                    chip(activity.name, "flag") { selectedActivity = nil }.accessibilityIdentifier("square.cloud.activityChip")
                }
            }
            .padding(.top, CYDS.Space.x2)
        }
    }

    /// MP `.cmp-chip`: a `--cy-color-bg-surface-subtle` pill, 12 / 16 rpx padding, 24 rpx text, a tertiary ✕ glyph.
    private func chip(_ title: String, _ symbol: String, clear: @escaping () -> Void) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: symbol).accessibilityHidden(true)
            Text(verbatim: title).lineLimit(1)
            Spacer(minLength: 0)
            Button(action: clear) {
                Image(systemName: "xmark").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget).contentShape(Rectangle())
            }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("square.compose.clear \(title)"))
        }
        .cyText(.label, weight: .regular)
        .foregroundStyle(CYDS.Tone.text)
        .padding(.leading, CYDS.Space.x2)
        .frame(minHeight: SquarePostsMP.rpx(56))
        .background(CYDS.Tone.card, in: Capsule())
    }

    /// MP `.cmp-tools` / `.cmp-announce`: icon-only tools 40 rpx apart, 24 rpx under the text; the club announcement row.
    private var tools: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(spacing: SquarePostsMP.rpx(40)) {
                if !editing && allowsImages {
                    tool("photo", appLocalized("square.compose.addPhoto", locale: locale)) {
                        notice = appLocalized("square.compose.photosAreNotSentWith", locale: locale)
                    }
                    .accessibilityIdentifier("square.cloud.tool.photo")
                }
                if !editing && allowsLocation && clubID == nil {
                    tool("mappin", appLocalized("square.compose.addPlace", locale: locale)) {
                        notice = appLocalized("square.compose.aPlaceCannotBeSubmitted", locale: locale)
                    }
                    .accessibilityIdentifier("square.cloud.tool.place")
                }
                if !editing && clubID == nil {
                    tool("flag", appLocalized("square.compose.chooseActivity", locale: locale)) { path.append(.activities) }.accessibilityIdentifier("square.cloud.tool.activity")
                }
                if !editing && clubID != nil {
                    tool("point.topleft.down.to.point.bottomright.curvepath", appLocalized("square.compose.attachAPlayRecord", locale: locale)) {
                        notice = appLocalized("square.compose.theClubPagePicksThe", locale: locale)
                    }
                    .accessibilityIdentifier("square.cloud.tool.play")
                }
            }
            if canAnnounce && clubID != nil && !editing {
                // MP post-compose wxml:96-99: the switch speaks 作为公告发布. The row paints
                // 作为公告发布 / 普通动态, and 已开启 / 设为公告 beside it.
                Toggle(isOn: $asAnnouncement) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: asAnnouncement
                             ? appLocalized("square.compose.postAsAnAnnouncement", locale: locale)
                             : appLocalized("square.cloud.announce.regular", locale: locale))
                            .cyText(.label, weight: .regular)
                            .foregroundStyle(CYDS.Tone.text2)
                        Text(verbatim: asAnnouncement
                             ? appLocalized("square.cloud.announce.on", locale: locale)
                             : appLocalized("square.cloud.announce.set", locale: locale))
                            .cyText(.label, weight: .semibold)
                            .foregroundStyle(asAnnouncement ? CYDS.Tone.warning : CYDS.Tone.text)
                    }
                }
                .frame(minHeight: SquarePostsMP.rpx(88))
                .accessibilityLabel(Text("square.compose.postAsAnAnnouncement"))
                .accessibilityIdentifier("square.cloud.announce")
            }
        }
        .padding(.top, CYDS.Space.x3)
    }

    private func tool(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .frame(width: toolIcon, height: toolIcon)
                .foregroundStyle(CYDS.Tone.text)
                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityLabel(Text(verbatim: label))
    }

    /// MP `.cmp-send` in the footer: the primary action sits bottom right, next to the counter (vf 12-11).
    @ViewBuilder private var submitAction: some View {
        if lock.phase == .unknown {
            Button(action: confirmResult) { Text("square.compose.checkResult") }
                .accessibilityIdentifier("square.cloud.confirmResult")
        } else if lock.phase == .receipt {
            Button(action: onClose) { Text("action.close") }
                .accessibilityIdentifier("square.cloud.receiptClose")
        } else {
            let off = !canSubmit || lock.phase == .sending || preparing
            Button(action: beginPublish) {
                Text(verbatim: editing ? appLocalized("square.compose.save", locale: locale) : appLocalized("square.compose.publish", locale: locale))
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .padding(.horizontal, CYDS.Space.x4)
                    .frame(minWidth: SquarePostsMP.rpx(132), minHeight: SquarePostsMP.rpx(68))
                    .background(CYDS.Tone.accent, in: Capsule())
                    .opacity(off ? 0.4 : 1)
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cyPressable)
            .disabled(off)
            .accessibilityIdentifier("square.cloud.publish")
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(action: cancel) {
                Text(verbatim: path.isEmpty ? appLocalized("action.cancel", locale: locale) : appLocalized("action.close", locale: locale))
            }
            .accessibilityLabel(Text(verbatim: path.isEmpty ? appLocalized("square.compose.cancelAndClose", locale: locale) : appLocalized("action.close", locale: locale)))
            .accessibilityIdentifier("square.cloud.cancel")
        }
        if !editing && path.isEmpty && memberID != nil {
            ToolbarItem(placement: .topBarTrailing) {
                Button { openDrafts() } label: { Image(systemName: "doc.text") }
                    .accessibilityLabel(Text("square.compose.drafts"))
                    .accessibilityIdentifier("square.cloud.drafts")
            }
        }
    }

    @ViewBuilder private func destination(_ route: SquareCloudComposerRoute) -> some View {
        switch route {
        case .drafts: draftsPage
        case .activities:
            SquareCloudJoinedActivityList(load: joinedHosted, onSelect: { item in
                selectedActivity = item
                path.removeAll()
            }, onCompleted: { path.append(.completed) }, onClose: { if !path.isEmpty { path.removeLast() } })
        case .completed:
            SquareCloudCompletedActivityPicker(load: completed, onSelect: { item, _ in
                selectedActivity = SquareComposeActivityOption(activityID: item.activityID, name: item.name, sourceLabel: appLocalized("square.xcx.play.completed", locale: locale))
                notice = appLocalized("square.compose.noRoutePreviewWasMade", locale: locale)
                path.removeAll()
            }, onClose: { if !path.isEmpty { path.removeLast() } })
        case .review: reviewPage
        }
    }

    private var draftsPage: some View {
        List {
            if draftsLoading {
                CYSkeleton(variant: .row, label: "square.compose.loadingDrafts")
                    .accessibilityIdentifier("square.cloud.drafts.loading").listRowBackground(Color.clear)
            } else if drafts.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text("square.compose.noDraftsYet").accessibilityIdentifier("square.cloud.drafts.empty")
                    } icon: {
                        Image(systemName: "doc.text")
                    }
                } description: {
                    Text("square.compose.leavingMidWriteKeepsA")
                }.listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(drafts) { row in
                        Button { pick(row) } label: {
                            VStack(alignment: .leading) {
                                ViewThatFits(in: .horizontal) {
                                    HStack(alignment: .firstTextBaseline) {
                                        Text(verbatim: row.nickname).font(.headline).foregroundStyle(.primary)
                                        Spacer(minLength: 0)
                                        Text(verbatim: row.date).font(.caption).foregroundStyle(.secondary)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(verbatim: row.nickname).font(.headline).foregroundStyle(.primary)
                                        Text(verbatim: row.date).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Text(verbatim: row.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                        .accessibilityHint(Text("square.compose.continueThisDraft"))
                        .accessibilityIdentifier("square.cloud.draft.row")
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { delete(row) } label: {
                                Label { Text("square.compose.deleteThisDraft") } icon: { Image(systemName: "trash") }
                            }
                            .accessibilityIdentifier("square.cloud.draft.delete")
                        }
                        .contextMenu {
                            Button(role: .destructive) { delete(row) } label: {
                                Label { Text("square.compose.deleteThisDraft") } icon: { Image(systemName: "trash") }
                            }
                        }
                    }
                } footer: {
                    Text("square.compose.onlyDrafts \(drafts.count)")
                        .accessibilityIdentifier("square.cloud.drafts.count")
                }
            }
            if let pending = undo {
                Section {
                    HStack {
                        Text("square.workspace.draftDeleted.toast")
                        Spacer(minLength: 0)
                        Button { restore(pending) } label: { Text("square.compose.undo") }
                            .buttonStyle(.cy(.text, fullWidth: false))
                            .accessibilityIdentifier("square.cloud.draft.undo")
                    }
                    .accessibilityIdentifier("square.cloud.draft.undoBar")
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("square.cloud.drafts.page")
    }

    private var reviewPage: some View {
        Form {
            Section {
                Text(verbatim: contents).textSelection(.enabled)
            } footer: {
                if let activity = selectedActivity {
                    Text("square.compose.activityNotSubmitted \(activity.name)")
                }
            }
            Section {
                if lock.phase == .unknown {
                    Text("square.compose.resultUnchecked \(lock.requestID ?? SquareCountDisplay.unknownMark)")
                        .accessibilityIdentifier("square.cloud.unknown")
                    Button(action: confirmResult) { Text("square.compose.checkResult") }
                        .accessibilityIdentifier("square.cloud.confirmResult")
                } else if lock.phase == .receipt {
                    Text("square.compose.aSubmitReceiptArrivedRefresh")
                        .accessibilityIdentifier("square.cloud.receipt")
                    Button(action: onClose) { Text("action.close") }
                        .accessibilityIdentifier("square.cloud.receiptClose")
                } else if lock.phase == .rejected {
                    Label { Text("square.compose.itWasNotSent") } icon: { Image(systemName: "exclamationmark.triangle") }
                        .accessibilityIdentifier("square.cloud.rejected")
                } else if preparing || lock.phase == .sending {
                    ProgressView { Text("square.compose.submitting") }
                        .accessibilityIdentifier("square.cloud.submitting")
                } else {
                    Button { Task { await submit() } } label: {
                        Text(verbatim: editing ? appLocalized("square.compose.save", locale: locale) : appLocalized("square.compose.publish", locale: locale))
                    }
                    .disabled(review == nil)
                    .accessibilityIdentifier("square.cloud.reviewPublish")
                }
            } footer: {
                if let text = notice { Text(verbatim: text) }
            }
        }
        .scrollContentBackground(.hidden)
        .task { await prepareReview() }
        .accessibilityIdentifier("square.cloud.review")
    }

    private var displayName: String {
        let trimmed = nickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? appLocalized("square.xcx.defaultName", locale: locale) : trimmed
    }

    private var canSubmit: Bool {
        SquareComposeRules.submittable(text: contents, pictureCount: 0, club: clubID != nil, editing: editing)
    }

    /// mp-states r3: MP `post-compose` publish runs `ensureLoginFor('post')`, so signed out offers 登录, never a dead end.
    private var signedOut: some View {
        ContentUnavailableView {
            Label { Text("square.compose.signInToPublish") } icon: { Image(systemName: "lock") }
        } description: {
            Text("square.compose.onceYouSignInYour")
        } actions: { CYStateActions {
            if rootSignIn.isAvailable {
                Button { signInFromSheet() } label: { Text("mp.common.signIn") }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("square.cloud.signIn")
            }
        } }
    }

    /// Closes the composer sheet, then opens the root sign-in sheet once the dismissal finished (as `TicketPassSheet`).
    private func signInFromSheet() {
        let signIn = rootSignIn
        onClose()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            signIn()
        }
    }

    private func status(_ title: String, _ detail: String, symbol: String) -> some View {
        ContentUnavailableView {
            Label { Text(verbatim: title) } icon: { Image(systemName: symbol) }
        } description: {
            Text(verbatim: detail)
        }
    }

    private func open() {
        openedMember = memberID
        if let editingPost { contents = editingPost.contents ?? ""; return }
        if let memberID, let pending = SquareCloudDraftDisk.pending(memberID: memberID), pending.phase == .unknown || pending.phase == .sending {
            lock = SquareComposeLock(requestID: pending.requestID, phase: .unknown)
        }
        guard lock.phase != .unknown else { restoreDraft(); return }
        if !prefill.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { contents = SquareComposeRules.clip(prefill); return }
        restoreDraft()
    }

    private func restoreDraft() {
        guard let memberID, let topic = SquareComposeRules.topicID(memberID: memberID, clubID: clubID) else { return }
        if case .ready(let text) = SquareComposeDraftRules.load(SquareCloudDraftDisk.load(topicID: topic), memberID: memberID) {
            contents = SquareComposeRules.clip(text)
        }
    }

    private func identityChanged() {
        guard openedMember != memberID else { return }
        if lock.phase != .sending && lock.phase != .unknown { releaseReview() }
        persist()
        notice = appLocalized("square.compose.theSignedInAccountChanged", locale: locale)
        onClose()
    }

    private func cancel() {
        if path.isEmpty { releaseReview(); persist(); onClose() } else { path.removeLast() }
    }

    private func releaseReview() {
        if let review { coordinator.cancel(review) }
    }

    private func beginPublish() {
        notice = nil
        let text = contents.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SquareComposeRules.submittable(text: text, pictureCount: 0, club: clubID != nil, editing: editing) else {
            notice = clubID == nil ? appLocalized("square.compose.writeSomethingFirst", locale: locale) : appLocalized("square.compose.writeSomethingOrAddA", locale: locale)
            return
        }
        if clubID != nil {
            notice = appLocalized("square.compose.clubPostsUseTheClub", locale: locale)
            return
        }
        if selectedActivity != nil {
            notice = appLocalized("square.compose.thisVersionCannotAttachAn", locale: locale)
            return
        }
        if lock.phase == .unknown || coordinator.state(target: editingTarget).locksForm {
            lock.phase = .unknown
            notice = appLocalized("square.compose.theLastResultIsStill", locale: locale)
            return
        }
        path.append(.review)
    }

    private var editingTarget: SocialActionTarget {
        if let editingPost { return .post(editingPost.id) }
        return .newPost
    }

    private func prepareReview() async {
        guard review == nil, !preparing, lock.phase != .unknown, lock.phase != .receipt else { return }
        let identity = coordinator.identity
        preparing = true
        defer { preparing = false }
        let command: SocialActionCommand
        if editing { command = .editPost(text: contents) }
        else {
            requestIfNeeded()
            command = .createPost(text: contents, requestID: lock.requestID ?? UUID().uuidString)
        }
        do {
            let value = try await coordinator.prepare(command, target: editingTarget, ownerID: UUID(), expectedIdentity: identity)
            guard coordinator.identity == identity else { coordinator.cancel(value); return }
            review = value
        } catch {
            notice = appLocalized("square.compose.itCannotBeSubmittedYet", locale: locale)
            review = nil
        }
    }

    private func requestIfNeeded() {
        if lock.requestID == nil { lock = SquareComposeLock(requestID: UUID().uuidString, phase: .idle) }
    }

    private func submit() async {
        guard let review, !lock.locksComposer else { return }
        let identity = coordinator.identity
        if !editing { requestIfNeeded() }
        lock.phase = .sending
        if let memberID, let id = lock.requestID { SquareCloudDraftDisk.savePending(memberID: memberID, requestID: id, phase: .sending) }
        await coordinator.confirm(review)
        guard coordinator.identity == identity else { lock.phase = .unknown; storePending(); return }
        switch coordinator.state(target: editingTarget) {
        case .acknowledged:
            lock.phase = .receipt
            if let memberID { SquareCloudDraftDisk.clearPending(memberID: memberID) }
            clearDraft()
        case .rejected, .notSent:
            lock = SquareComposeLock(requestID: UUID().uuidString, phase: .rejected)
            self.review = nil
            if let memberID { SquareCloudDraftDisk.clearPending(memberID: memberID) }
            notice = appLocalized("square.compose.itWasNotSent", locale: locale)
        default:
            lock.phase = .unknown
            storePending()
            notice = appLocalized("square.compose.theResultIsUnknownCheck", locale: locale)
        }
    }

    private func confirmResult() {
        let observed: SquareComposeLock.Phase
        switch coordinator.state(target: editingTarget) {
        case .acknowledged: observed = .receipt
        case .rejected, .notSent: observed = .rejected
        case .outcomeUnknown, .submitting: observed = .unknown
        default: observed = .idle
        }
        let saved = lock.requestID ?? SquareCloudDraftDisk.pending(memberID: memberID ?? "")?.requestID
        lock = SquareComposeLock(requestID: saved, phase: .unknown).confirmResult(currentRequestID: saved, observed: observed)
        if lock.phase == .receipt {
            if let memberID { SquareCloudDraftDisk.clearPending(memberID: memberID) }
            clearDraft()
        } else if lock.phase == .unknown {
            notice = appLocalized("square.compose.stillUnknown \(saved ?? SquareCountDisplay.unknownMark)", locale: locale)
        }
    }

    private func storePending() {
        guard let memberID, let id = lock.requestID else { return }
        SquareCloudDraftDisk.savePending(memberID: memberID, requestID: id, phase: .unknown)
    }

    private func openDrafts() {
        // MP wave2 2c53b2cc: an unreadable draft store is not "no drafts"; say so and keep the box closed.
        guard let rows = readDraftsOrFailure() else {
            notice = appLocalized("square.compose.draftReadFailed", locale: locale)
            return
        }
        draftsLoading = true
        path.append(.drafts)
        drafts = rows
        draftsLoading = false
    }

    /// nil = the draft file exists but cannot be read or decoded (MP `readDrafts` returning null on throw).
    private func readDraftsOrFailure() -> [SquareCloudDraftRow]? {
        if let memberID, let topic = SquareComposeRules.topicID(memberID: memberID, clubID: clubID),
           SquareCloudDraftDisk.isUnreadable(topicID: topic) { return nil }
        return readDrafts()
    }

    private func readDrafts() -> [SquareCloudDraftRow] {
        guard let memberID, let topic = SquareComposeRules.topicID(memberID: memberID, clubID: clubID),
              case .ready(let text) = SquareComposeDraftRules.load(SquareCloudDraftDisk.load(topicID: topic), memberID: memberID) else { return [] }
        let saved = SquareCloudDraftDisk.load(topicID: topic)?.savedAt ?? Date()
        return [SquareCloudDraftRow(key: topic, nickname: displayName, date: SquareComposeRules.chinaMonthDay(saved), summary: text)]
    }

    private func pick(_ row: SquareCloudDraftRow) {
        guard let memberID, case .ready(let text) = SquareComposeDraftRules.load(SquareCloudDraftDisk.load(topicID: row.key), memberID: memberID) else {
            notice = appLocalized("square.compose.thisDraftCannotBeOpened", locale: locale)
            drafts = readDrafts()
            return
        }
        contents = SquareComposeRules.clip(text)
        path.removeAll()
    }

    private func delete(_ row: SquareCloudDraftRow) {
        drafts.removeAll { $0.key == row.key }
        undo?.task.cancel()
        let task = Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            commitDelete(row)
        }
        undo = SquareCloudDraftUndo(row: row, task: task)
    }

    private func restore(_ pending: SquareCloudDraftUndo) {
        pending.task.cancel()
        undo = nil
        if let rows = readDraftsOrFailure() { drafts = rows }
        else { notice = appLocalized("square.compose.draftReadFailed", locale: locale) }
    }

    private func commitDelete(_ row: SquareCloudDraftRow) {
        guard let memberID else { return }
        let removed = SquareCloudDraftDisk.remove(topicID: row.key, memberID: memberID)
        let left = readDrafts()
        if !removed || left.contains(where: { $0.key == row.key }) {
            drafts = left
            notice = appLocalized("square.compose.theDeleteDidNotStick", locale: locale)
        } else {
            drafts = left
        }
        undo = nil
    }

    private func persist() {
        guard lock.phase != .receipt, !editing, let memberID, let topic = SquareComposeRules.topicID(memberID: memberID, clubID: clubID) else { return }
        let text = contents.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return }
        SquareCloudDraftDisk.save(topicID: topic, memberID: memberID, contents: contents)
    }

    private func clearDraft() {
        guard let memberID, let topic = SquareComposeRules.topicID(memberID: memberID, clubID: clubID) else { return }
        _ = SquareCloudDraftDisk.remove(topicID: topic, memberID: memberID)
    }

}

enum SquareCloudComposerRoute: Hashable { case drafts, activities, completed, review }

struct SquareCloudDraftRow: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let nickname: String
    let date: String
    let summary: String
}

struct SquareCloudDraftUndo {
    let row: SquareCloudDraftRow
    let task: Task<Void, Never>
}

enum SquareCloudDraftDisk {
    private struct Envelope: Codable {
        var memberID: String
        var savedAt: Date
        var contents: String
    }
    private struct Pending: Codable {
        var requestID: String
        var phase: String
    }

    private static func storageDirectory() -> URL? {
        guard let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return root.appendingPathComponent("SquareCloudDrafts-v1", isDirectory: true)
    }

    private static func fileURL(for key: String) -> URL? {
        guard let dir = storageDirectory() else { return nil }
        let hex = key.utf8.map { String(format: "%02x", $0) }.joined()
        return dir.appendingPathComponent(hex + ".json", isDirectory: false)
    }

    private static func writeProtected(_ data: Data, key: String) {
        guard let url = fileURL(for: key), let dir = storageDirectory() else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        var protectedDir = dir
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? protectedDir.setResourceValues(values)
        #if os(iOS)
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try? data.write(to: url, options: .atomic)
        #endif
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        UserDefaults.standard.removeObject(forKey: key)
    }

    private static func readProtected(key: String) -> Data? {
        UserDefaults.standard.removeObject(forKey: key)
        guard let url = fileURL(for: key), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try? Data(contentsOf: url)
    }

    private static func removeProtected(key: String) {
        UserDefaults.standard.removeObject(forKey: key)
        guard let url = fileURL(for: key), FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// The draft file exists but its bytes cannot be read or decoded. A missing file is not a failure.
    static func isUnreadable(topicID: String) -> Bool {
        guard let url = fileURL(for: draftKey(topicID)), FileManager.default.fileExists(atPath: url.path) else { return false }
        guard let data = try? Data(contentsOf: url) else { return true }
        return (try? JSONDecoder().decode(Envelope.self, from: data)) == nil
    }

    static func load(topicID: String) -> SquareComposeDraftEnvelope? {
        guard let data = readProtected(key: draftKey(topicID)),
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else { return nil }
        return SquareComposeDraftEnvelope(memberID: envelope.memberID, savedAt: envelope.savedAt, contents: envelope.contents)
    }

    static func save(topicID: String, memberID: String, contents: String) {
        let envelope = Envelope(memberID: memberID, savedAt: Date(), contents: contents)
        guard let data = try? JSONEncoder().encode(envelope) else { return }
        writeProtected(data, key: draftKey(topicID))
    }

    /// True only when a following read no longer returns this member's draft.
    static func remove(topicID: String, memberID: String) -> Bool {
        removeProtected(key: draftKey(topicID))
        guard let left = load(topicID: topicID) else { return true }
        return left.memberID != memberID
    }

    static func savePending(memberID: String, requestID: String, phase: SquareComposeLock.Phase) {
        let name: String
        switch phase {
        case .unknown: name = "unknown"
        case .sending: name = "sending"
        case .receipt: name = "receipt"
        case .rejected: name = "rejected"
        case .idle: name = "idle"
        }
        guard let data = try? JSONEncoder().encode(Pending(requestID: requestID, phase: name)) else { return }
        writeProtected(data, key: pendingKey(memberID))
    }

    static func pending(memberID: String) -> (requestID: String, phase: SquareComposeLock.Phase)? {
        guard let data = readProtected(key: pendingKey(memberID)),
              let pending = try? JSONDecoder().decode(Pending.self, from: data) else { return nil }
        let phase: SquareComposeLock.Phase
        switch pending.phase {
        case "unknown": phase = .unknown
        case "sending": phase = .sending
        case "receipt": phase = .receipt
        case "rejected": phase = .rejected
        default: phase = .idle
        }
        return (pending.requestID, phase)
    }

    static func clearPending(memberID: String) {
        removeProtected(key: pendingKey(memberID))
    }

    private static func draftKey(_ topicID: String) -> String { "pro_editor_draft_topic_" + topicID }
    private static func pendingKey(_ memberID: String) -> String { "square_compose_lock_" + memberID }
}
