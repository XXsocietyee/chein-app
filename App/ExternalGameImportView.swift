import SwiftUI
import UniformTypeIdentifiers
#if canImport(QuestifyCore)
import QuestifyCore
#endif
#if canImport(WebKit)
import WebKit
#endif

// MARK: - DESIGNED: External Game Import UI & Sandboxed WKWebView Runner (Inside Play Theme Backpack .game Tab)

@available(macOS 14.0, *)
@MainActor struct ExternalGameLibrarySection: View {
    @Environment(\.locale) private var locale
    @Environment(\.externalGameSession) private var environmentSession
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Bindable var store: ExternalGameStore
    private let injectedSession: ExternalGameSessionBridge?
    @State private var review: ExternalGameReviewModel
    @State private var showingImportSheet = false
    @State private var showingFileImporter = false
    @State private var submitForReview = false
    @State private var showSubmissions = false
    @State private var ageTarget: InstalledExternalGame?
    @State private var reportGame: InstalledExternalGame?
    @State private var importError: String?
    // Screens r4 · Figma 247:17370 (CF-62): delete is immediate with C2's undo toast; the files go when the toast does.
    @State private var importMode = "url"
    @State private var pendingRemoval: [String: UUID] = [:]
    @StateObject private var undoCenter = ProjectEditUndoCenter()
    @Environment(\.undoManager) private var undoManager
    @Environment(\.cyPalette) private var palette
    @QuestifyReduceMotion private var reduceMotion

    init(store: ExternalGameStore, session: ExternalGameSessionBridge? = nil) {
        _store = Bindable(wrappedValue: store)
        self.injectedSession = session
        _review = State(initialValue: ExternalGameReviewModel(store: store))
    }

    private var session: ExternalGameSessionBridge? { injectedSession ?? environmentSession }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            // Screens r4 · Figma 247:17370 (CF-62): title 小游戏库, one "＋" pull-down (链接 / 扫码 / 文件) and "⋯"
            // (提交审核 / 我的提交) as 44 pt circles in the app's own neutral tint; no blue text actions.
            HStack(alignment: .center, spacing: CYSpacing.sm) {
                ConfigR4Text.text("config.games.title")
                    .cyText(.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CYSpacing.sm)
                Menu {
                    Button { importMode = "url"; showingImportSheet = true } label: {
                        Label { ConfigR4Text.text("config.games.importLink") } icon: { Image(systemName: "link") }
                    }
                    Button { importMode = "qr"; showingImportSheet = true } label: {
                        Label { ConfigR4Text.text("config.games.importScan") } icon: { Image(systemName: "qrcode.viewfinder") }
                    }
                    Button { showingFileImporter = true } label: {
                        Label(String(localized: LocalizedStringResource("playx.externalGame.importFile", defaultValue: "Import from file (.json)", locale: locale)), systemImage: "folder")
                    }
                } label: {
                    headerCircle("plus")
                }
                .accessibilityLabel(String(localized: LocalizedStringResource("playx.externalGame.importAction", defaultValue: "Import game", locale: locale)))
                .accessibilityHint(String(localized: LocalizedStringResource("playx.externalGame.importUrlOrQr", defaultValue: "Import from a link or QR code", locale: locale)))
                .accessibilityIdentifier("externalGameImportButton")
                Menu {
                    Button { submitForReview = true } label: {
                        Label { ConfigR4Text.text("config.games.submit") } icon: { Image(systemName: "paperplane") }
                    }
                    .accessibilityIdentifier("externalGame.submitReview")
                    Button { showSubmissions = true } label: {
                        Label { ConfigR4Text.text("config.games.mySubmissions") } icon: { Image(systemName: "tray.full") }
                    }
                } label: {
                    headerCircle("ellipsis")
                }
                .accessibilityLabel(ConfigR4Text.text("config.games.more"))
                .accessibilityIdentifier("externalGame.more")
            }
            ExternalGameCatalogSection(model: review, session: session) { showSubmissions = true }
            CYScreenOfflineWriteBanner(
                routes: ["/api/external-game/submissions"],
                session: offlineWriteSession.session
            )
            if !review.notice.isEmpty {
                Text(review.notice).cyText(.bodyCompact).foregroundStyle(CYColor.dangerText)
                    .accessibilityIdentifier("externalGame.notice")
            }
            if let requestID = review.unconfirmedRequestID {
                Text(W8Text.t("结果未知，仍保留请求 \(requestID)。", "The result is unknown. Request \(requestID) is still saved."))
                    .cyText(.bodyCompact)
                    .accessibilityIdentifier("externalGame.unconfirmed")
            }

            if let importError, !importError.isEmpty {
                Label(importError, systemImage: "exclamationmark.triangle.fill")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYColor.dangerText)
                    .accessibilityIdentifier("externalGameImportError")
            }

            if store.installedGames.isEmpty {
                CYEmptyStateView(
                    systemImage: "puzzlepiece.extension",
                    title: LocalizedStringKey(W8Text.t("还没有导入的游戏", "No imported games yet")),
                    description: LocalizedStringKey("playx.externalGame.emptyHint"))
            } else {
                ForEach(store.installedGames.filter { pendingRemoval[$0.manifest.id] == nil }) { game in
                    installedRow(game)
                        .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
                }
            }
        }
        .animation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion), value: pendingRemoval)
        .animation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion), value: store.installedGames.map(\.manifest.id))
        .editorToast($undoCenter.toast)
        // CF-62: a confirmed install lands as a new row (slides in on `CYMotion.smooth`) with one success tap.
        .sensoryFeedback(.success, trigger: store.installedGames.count, condition: CYHapticTransition.increased)
        .onAppear { undoCenter.attach(undoManager) }
        .onDisappear { for id in Array(pendingRemoval.keys) { commitRemoval(id, token: pendingRemoval[id]) } }
        .cyCardSheet(isPresented: $showingImportSheet) {
            ExternalGameImportInputSheet(store: store, initialMode: importMode, onError: { importError = $0 })
        }
        .cySheet(item: $store.pendingConfirmation) { confirmation in
            ExternalGamePermissionConfirmationSheet(
                confirmation: confirmation,
                onConfirm: {
                    do {
                        _ = try store.confirmInstall()
                        importError = nil
                    } catch {
                        importError = error.localizedDescription
                    }
                },
                onCancel: {
                    store.cancelPendingImport()
                }
            )
        }
        .cyFullScreenCover(item: $store.activeLaunchingGame) { game in Group {
            ExternalGameRunnerSheet(
                store: store,
                game: game,
                session: session,
                review: review,
                onReport: { reportGame = game }
            )
            }
        }
        .navigationDestination(isPresented: $showSubmissions) {
            ExternalGameSubmissionsScreen(model: review, session: session)
        }
        .alert(Text(verbatim: W8Text.t("年龄分级", "Age rating")),
               isPresented: Binding(get: { ageTarget != nil }, set: { if !$0 { ageTarget = nil } }),
               presenting: ageTarget) { game in
            Button(W8Text.t("符合分级", "I meet this rating")) {
                store.acceptAgeGate(game.manifest)
                ageTarget = nil
                store.activeLaunchingGame = game
            }
            .accessibilityIdentifier("externalGame.ageGate.confirm")
            Button(W8Text.t("取消", "Cancel"), role: .cancel) { ageTarget = nil }
        } message: { game in
            Text(verbatim: game.manifest.name + "\n" + W8Text.t("这个游戏的分级是 \(game.manifest.contentRating)。确认你的年龄符合这个分级后再开始。", "This game is rated \(game.manifest.contentRating). Confirm you meet that rating before you play."))
        }
        .cySheet(item: $reportGame) { game in Group {
            ExternalGameReportSheet(manifest: game.manifest, onSend: { draft in
                if draft.blocked { store.block(game.manifest) }
                Task { await review.report(draft, session: session) }
                reportGame = nil
            }, onCancel: { reportGame = nil })
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .task(id: session?.token) { await review.reload(session: session) }
        .fileImporter(isPresented: $submitForReview, allowedContentTypes: [.json, .data], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { return }
            Task {
                await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineWriteSession.session,
                    routes: ["/api/external-game/submissions"]
                ) {
                    await review.submit(archive: data, session: session)
                }
            }
        }
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: [.json, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    _ = try store.prepareImport(archiveData: data, source: .file(url))
                    importError = nil
                } catch {
                    importError = error.localizedDescription
                }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
    }

    private func headerCircle(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .accessibilityHidden(true)
            .cyText(.bodyMedium)
            .foregroundStyle(palette.textPrimary)
            .frame(width: EditorKitMetric.closeVisual, height: EditorKitMetric.closeVisual)
            .background(Circle().fill(palette.brandSoft))
            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
    }

    /// One row: glyph tile, name, `v1.2 · 分级 12+` (no package id or source code), 运行 as the secondary pill, and
    /// "⋯" (举报, 删除游戏 in red, last). The same actions are on the row's context menu.
    private func installedRow(_ game: InstalledExternalGame) -> some View {
        HStack(alignment: .center, spacing: CYSpacing.md) {
            Image(systemName: "puzzlepiece.extension")
                .cyText(.bodyMedium)
                .foregroundStyle(palette.textSecondary)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).fill(palette.bgRaised))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                Text(verbatim: game.manifest.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("config.games.meta \(game.manifest.version) \(game.manifest.contentRating)", tableName: ConfigR4Text.table)
                    .cyText(.meta)
                    .foregroundStyle(palette.textTertiary)
            }
            Spacer(minLength: CYSpacing.sm)
            Button(String(localized: LocalizedStringResource("playx.externalGame.launch", defaultValue: "Run", locale: locale))) {
                if store.ageGateNeedsConfirmation(game.manifest) {
                    ageTarget = game
                } else {
                    store.activeLaunchingGame = game
                }
            }
            .buttonStyle(.cy(.secondary, fullWidth: false))
            .accessibilityIdentifier("externalGame.run.\(game.manifest.id)")
            Menu { rowActions(game) } label: {
                Image(systemName: "ellipsis")
                    .cyText(.bodyMedium)
                    .foregroundStyle(palette.textSecondary)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(ConfigR4Text.text("config.games.more"))
            .accessibilityIdentifier("externalGame.rowMenu.\(game.manifest.id)")
        }
        .padding(CYSpacing.md)
        .background(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(palette.bgElevated))
        .contentShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
        .contextMenu { rowActions(game) }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func rowActions(_ game: InstalledExternalGame) -> some View {
        Button { reportGame = game } label: {
            Label { ConfigR4Text.text("config.games.report") } icon: { Image(systemName: "exclamationmark.bubble") }
        }
        Divider()
        Button(role: .destructive) { remove(game) } label: {
            Label { ConfigR4Text.text("config.games.delete") } icon: { Image(systemName: "trash") }
        }
        .accessibilityLabel(String(localized: LocalizedStringResource("playx.externalGame.remove", defaultValue: "Remove game", locale: locale)))
    }

    /// C2's one delete rule: the row goes at once with 已删除「X」 撤销 (5 s, shake / ⌘Z). The package and its save
    /// are removed only when the undo window closes (or the library goes away), so 撤销 really brings it back.
    private func remove(_ game: InstalledExternalGame) {
        let id = game.manifest.id, token = UUID()
        pendingRemoval[id] = token
        undoCenter.recordDelete(
            message: String(format: OpsR3Text.string("editor.deleted.item", locale: locale), game.manifest.name),
            actionName: ConfigR4Text.string("config.games.delete", locale: locale)
        ) {
            guard pendingRemoval[id] == token else { return false }
            pendingRemoval[id] = nil
            return true
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64((EditorMotionSpec.toastSeconds * 2.5 + 0.4) * 1_000_000_000))
            commitRemoval(id, token: token)
        }
    }

    private func commitRemoval(_ id: String, token: UUID?) {
        guard let token, pendingRemoval[id] == token else { return }
        pendingRemoval[id] = nil
        do {
            try store.remove(id: id)
            importError = nil
        } catch {
            importError = error.localizedDescription
        }
    }
}

@available(macOS 14.0, *)
@MainActor private struct ExternalGameImportInputSheet: View {
    @Environment(\.locale) private var locale
    let store: ExternalGameStore
    let onError: (String) -> Void
    @State private var mode: String

    init(store: ExternalGameStore, initialMode: String = "url", onError: @escaping (String) -> Void) {
        self.store = store
        self.onError = onError
        _mode = State(initialValue: initialMode == "qr" ? "qr" : "url")
    }
    @State private var linkInput: String = ""
    @State private var check: ExternalGameLinkCheck?

    var body: some View {
        // v3 §10.1 / std-refs: the link ↔ QR switch lives in a floating card (`cyCardSheet`); the card follows
        // its content height and 验证 stays pinned at the bottom. Close by dragging down or tapping the backdrop.
        // Title drawn like CYFloatingCard's own, from the app-language resource (the card title takes a key only).
        CYFloatingCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                Text(verbatim: String(localized: LocalizedStringResource("playx.externalGame.importTitle", defaultValue: "Import external game", locale: locale)))
                    .cyText(CYDS.TypeRole.sheetTitle)
                    .cyLookTitle()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                CYSegmented([
                    CYSegment("url", verbatim: String(localized: LocalizedStringResource("playx.externalGame.byUrl", defaultValue: "HTTPS link", locale: locale))),
                    CYSegment("qr", verbatim: String(localized: LocalizedStringResource("playx.externalGame.byQr", defaultValue: "QR code content", locale: locale)))
                ], selection: $mode)
                .accessibilityLabel(Text(verbatim: String(localized: LocalizedStringResource("playx.externalGame.importMethod", defaultValue: "Import method", locale: locale))))

                CYField(
                    label: mode == "url"
                        ? String(localized: LocalizedStringResource("playx.externalGame.urlSection", defaultValue: "Package HTTPS address", locale: locale))
                        : String(localized: LocalizedStringResource("playx.externalGame.qrSection", defaultValue: "Secure link found in QR code", locale: locale)),
                    placeholder: "https://example.com/game.json",
                    text: $linkInput
                )
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                if let check {
                    Label(ExternalGameLibraryPresentation.message(for: check),
                          systemImage: check == .validButNotDownloadable ? "info.circle" : "exclamationmark.triangle.fill")
                        .cyText(.bodyCompact)
                        .foregroundStyle(check == .validButNotDownloadable ? CYColor.infoText : CYColor.dangerText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("externalGameLinkResult")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        } footer: {
            Button {
                // Honest: a link is only checked for shape. No package is fetched or staged from it.
                check = ExternalGameLibraryPresentation.checkLink(linkInput)
                if let check, check != .validButNotDownloadable {
                    onError(ExternalGameLibraryPresentation.message(for: check))
                }
            } label: {
                Text(verbatim: String(localized: LocalizedStringResource("playx.externalGame.verifyManifest", defaultValue: "Verify signed manifest and preview permissions", locale: locale)))
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("externalGameLinkCheck")
        }
        .scrollDismissesKeyboard(.interactively)
        .themeDomain(.player)
    }
}

@available(macOS 14.0, *)
@MainActor struct ExternalGamePermissionConfirmationSheet: View {
    @Environment(\.locale) private var locale
    @Environment(\.cyPalette) private var palette
    let confirmation: ExternalGamePendingConfirmation
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section(String(localized: LocalizedStringResource("playx.externalGame.confirmPackage", defaultValue: "Package source and signature check", locale: locale))) {
                    LabeledContent(String(localized: LocalizedStringResource("playx.externalGame.name", defaultValue: "Name", locale: locale)), value: confirmation.archive.manifest.name)
                    LabeledContent("ID", value: confirmation.archive.manifest.id)
                    LabeledContent(String(localized: LocalizedStringResource("playx.externalGame.version", defaultValue: "Version", locale: locale))) {
                        if confirmation.isUpdate, let prev = confirmation.previousVersion {
                            Text("\(prev) → \(confirmation.archive.manifest.version)")
                        } else {
                            Text(confirmation.archive.manifest.version)
                        }
                    }
                    LabeledContent(String(localized: LocalizedStringResource("playx.externalGame.rating", defaultValue: "Content rating", locale: locale)), value: confirmation.archive.manifest.contentRating)
                    LabeledContent(String(localized: LocalizedStringResource("playx.externalGame.source", defaultValue: "Import source", locale: locale)), value: confirmation.source.displayOrigin)
                    LabeledContent("SHA-256", value: confirmation.sha256Fingerprint + "…")
                }

                Section(String(localized: LocalizedStringResource("playx.externalGame.permissionsSection", defaultValue: "Requested sandbox permissions", locale: locale))) {
                    if confirmation.permissionsList.isEmpty {
                        Text(String(localized: LocalizedStringResource("playx.externalGame.noPermissions", defaultValue: "No extra permissions (offline static content only)", locale: locale)))
                            .foregroundStyle(CYColor.textSecondary)
                    } else {
                        // CF-62: permissions as icon rows (存档 / 触感 / 声音) with a check, not sentences in brackets.
                        ForEach(confirmation.permissionsList, id: \.rawValue) { perm in
                            HStack(spacing: CYSpacing.md) {
                                Image(systemName: Self.symbol(perm))
                                    .foregroundStyle(palette.textSecondary)
                                    .frame(width: 24)
                                    .accessibilityHidden(true)
                                Text(verbatim: perm.displayName)
                                    .cyText(.body)
                                    .foregroundStyle(palette.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: CYSpacing.sm)
                                Image(systemName: "checkmark")
                                    .cyText(.label)
                                    .foregroundStyle(palette.textPrimary)
                                    .accessibilityHidden(true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                Section(String(localized: LocalizedStringResource("playx.externalGame.domainsSection", defaultValue: "Allowed HTTPS domains", locale: locale))) {
                    if confirmation.archive.manifest.allowedDomains.isEmpty {
                        Text(String(localized: LocalizedStringResource("playx.externalGame.noExternalNetwork", defaultValue: "Fully offline (no external network requests allowed)", locale: locale)))
                            .foregroundStyle(CYColor.textSecondary)
                    } else {
                        ForEach(confirmation.archive.manifest.allowedDomains, id: \.self) { domain in
                            Label("https://\(domain)", systemImage: "lock.shield")
                        }
                    }
                }

                Section {
                    Text(String(localized: LocalizedStringResource("playx.externalGame.securityNotice", defaultValue: "Security commitment: this content runs only inside an isolated WKWebView sandbox, shares no sign-in credentials, allows no in-app purchases or external payments, and exposes only versioned read-only and save bridge interfaces.", locale: locale)))
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textTertiary)
                }
            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(confirmation.isUpdate
                ? String(localized: LocalizedStringResource("playx.externalGame.confirmUpdateTitle", defaultValue: "Update this external game?", locale: locale))
                : String(localized: LocalizedStringResource("playx.externalGame.confirmInstallTitle", defaultValue: "Import this external game?", locale: locale))).navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("externalGame.permissions")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: LocalizedStringResource("common.cancel", defaultValue: "Cancel", locale: locale)), action: onCancel)
                }
            }
            // CF-62 / std-refs: the confirm is the one white capsule, pinned above the safe area; 取消 stays in the bar.
            .cyBottomCTA {
                Button(action: onConfirm) {
                    Text(verbatim: confirmation.isUpdate
                        ? String(localized: LocalizedStringResource("playx.externalGame.confirmUpdate", defaultValue: "Confirm update", locale: locale))
                        : String(localized: LocalizedStringResource("playx.externalGame.confirmInstall", defaultValue: "Confirm install", locale: locale)))
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("externalGame.confirmInstall")
            }
        }
        .tint(palette.textPrimary)
        .cySheet(detents: [.large])
    }

    static func symbol(_ permission: ExternalGamePermission) -> String {
        switch permission {
        case .storage: return "externaldrive"
        case .haptics: return "iphone.radiowaves.left.and.right"
        case .audio: return "speaker.wave.2"
        }
    }
}

struct ExternalGameNodePlayContext: Equatable, Sendable {
    let nodeID: Int
    let topicID: Int?
    let activityID: Int?

    init(nodeID: Int, scope: PlaySessionScope) {
        self.nodeID = nodeID
        switch scope {
        case .topic(let id): topicID = id; activityID = nil
        case .activity(let id): activityID = id; topicID = nil
        }
    }
}

@available(macOS 14.0, *)
@MainActor struct ExternalGameRunnerSheet: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    let store: ExternalGameStore
    let game: InstalledExternalGame
    var session: ExternalGameSessionBridge? = nil
    var review: ExternalGameReviewModel? = nil
    var nodeContext: ExternalGameNodePlayContext? = nil
    var onResultSubmitted: ((ExternalGameResultOutcome) -> Void)? = nil
    var onReport: () -> Void = {}
    @State private var confirmsBlock = false
    @State private var sessionTicket: ExternalGameSessionTicket?
    @State private var startedAt = Date()
    @State private var resultOutcome: ExternalGameResultOutcome?
    @State private var isSubmittingResult = false
    @State private var launchFailed = false
    @State private var reported: ExternalGameBridgeResult?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Label("\(game.manifest.name) (v\(game.manifest.version))", systemImage: "lock.shield")
                        .cyText(.label)
                        .foregroundStyle(CYColor.textPrimary)
                    Spacer()
                    Text(W8Text.t("分级 \(game.manifest.contentRating) · 沙盒隔离", "Rated \(game.manifest.contentRating) · sandboxed"))
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textTertiary)
                }
                .padding(.horizontal, CYSpacing.md)
                .padding(.vertical, CYSpacing.sm)
                .background(CYColor.bgSurfaceSubtle)

                #if canImport(WebKit)
                if launchFailed {
                    ContentUnavailableView {
                        Label(W8Text.t("游戏已中断", "Game interrupted"), systemImage: "gamecontroller")
                    } actions: {
                        Button(W8Text.t("重新打开", "Reopen")) { launchFailed = false }
                            .accessibilityIdentifier("externalGame.reopen")
                    }
                } else if let entryURL = store.entryFileURL(for: game) {
                    ExternalGameSandboxedWebView(
                        entryURL: entryURL,
                        packageRoot: store.packageDirectory(for: game.manifest.id),
                        manifest: game.manifest,
                        onBridgeMessage: { data in
                            store.handleBridgeMessage(data, for: game.manifest.id) { result in
                                if reported == nil && !launchFailed { reported = result }
                            }
                        },
                        onFailure: { launchFailed = true }
                    )
                } else {
                    ContentUnavailableView(
                        String(localized: LocalizedStringResource("playx.externalGame.entryBlocked", defaultValue: "The entry file did not pass sandbox validation", locale: locale)),
                        systemImage: "exclamationmark.shield"
                    )
                }
                #else
                ContentUnavailableView(
                    String(localized: LocalizedStringResource("playx.externalGame.webKitUnavailable", defaultValue: "This environment does not support the WebKit sandbox view", locale: locale)),
                    systemImage: "safari"
                )
                #endif

                if session != nil {
                    HStack(spacing: CYSpacing.sm) {
                        if let outcome = resultOutcome {
                            let medalText = outcome.medalRank.map { W8Text.t(" · 勋章第\($0)名", " · Medal #\($0)") } ?? ""
                            let nodeText = outcome.nodeCompleted ? W8Text.t(" · 节点已通关", " · Stop cleared") : ""
                            Text(verbatim: W8Text.t("结果已签名上报：+\(outcome.xpAwarded) 探索值\(medalText)\(nodeText)", "Signed result: +\(outcome.xpAwarded) XP\(medalText)\(nodeText)"))
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textPrimary)
                                .accessibilityIdentifier("externalGame.signedResult")
                        } else if sessionTicket != nil, reported != nil {
                            Button(isSubmittingResult ? W8Text.t("正在提交…", "Submitting…") : W8Text.t("重新提交本局结果", "Retry this result")) {
                                Task { await reportSignedResult() }
                            }
                            .cyText(.label)
                            .disabled(isSubmittingResult)
                            .accessibilityIdentifier("externalGame.submitSignedResult")
                        }
                        Spacer()
                    }
                    .padding(.horizontal, CYSpacing.md)
                    .padding(.vertical, CYSpacing.xs)
                    .background(CYColor.bgSurfaceSubtle)
                }
            }
            .task {
                if let session, let review, sessionTicket == nil {
                    startedAt = Date()
                    sessionTicket = await review.startPlaySession(
                        gameID: game.manifest.id,
                        expectedSHA256: game.manifest.sha256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                        nodeID: nodeContext?.nodeID,
                        topicID: nodeContext?.topicID,
                        activityID: nodeContext?.activityID,
                        session: session
                    )
                }
            }
            .onChange(of: reported != nil && sessionTicket != nil) { _, ready in
                if ready { Task { await reportSignedResult() } }
            }
            .navigationTitle(game.manifest.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: LocalizedStringResource("common.close", defaultValue: "Close", locale: locale))) {
                        store.activeLaunchingGame = nil
                        dismiss()
                    }
                }
                // App Store 1.2 / 4.7: report and block the package and its creator from the runner itself.
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        ShareLink(item: store.reportSummary(for: game.manifest)) {
                            Label(W8Text.t("举报此游戏包", "Report this game"), systemImage: "exclamationmark.bubble")
                        }
                        .accessibilityIdentifier("externalGame.report")
                        Button(action: onReport) {
                            Label(W8Text.t("向服务器举报", "Report to the server"), systemImage: "flag")
                        }
                        .accessibilityIdentifier("externalGame.reportServer")
                        Button(role: .destructive, action: { confirmsBlock = true }) {
                            Label(W8Text.t("屏蔽此游戏及创作者", "Block this game and its creator"), systemImage: "hand.raised")
                        }
                        .accessibilityIdentifier("externalGame.block")
                    } label: {
                        Label(W8Text.t("举报或屏蔽", "Report or block"), systemImage: "ellipsis.circle")
                    }
                    .accessibilityIdentifier("externalGame.safetyMenu")
                }
            }
            .alert(W8Text.t("屏蔽后将关闭并无法再导入或运行此游戏及其创作者的其他游戏包。", "Blocking closes this game and stops you importing or running it or other packages from its creator."),
                                isPresented: $confirmsBlock) {
                Button(W8Text.t("屏蔽", "Block"), role: .destructive) { store.block(game.manifest) }
                Button(W8Text.t("取消", "Cancel"), role: .cancel) {}
            }
        }
    }

    private func reportSignedResult() async {
        guard let session, let review, let ticket = sessionTicket, let reported,
              ticket.gameID == game.manifest.id, reported.gameID == ticket.gameID,
              ticket.nodeID == nodeContext?.nodeID, resultOutcome == nil, !isSubmittingResult else { return }
        isSubmittingResult = true
        defer { isSubmittingResult = false }
        let elapsed = max(0, Int64(reported.reportedAt.timeIntervalSince(startedAt) * 1000))
        if let outcome = await review.submitSignedResult(
            ticket: ticket,
            passed: reported.passed,
            score: reported.score,
            durationMs: elapsed,
            digest: reported.digest,
            session: session
        ) {
            resultOutcome = outcome
            onResultSubmitted?(outcome)
        }
    }
}

#if canImport(WebKit)
@MainActor
final class ExternalGameWebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    let packageRoot: URL
    let manifest: ExternalGameManifest
    let onBridgeMessage: (Data) -> ExternalGameBridgeResponse
    let onFailure: () -> Void

    init(packageRoot: URL, manifest: ExternalGameManifest, onBridgeMessage: @escaping (Data) -> ExternalGameBridgeResponse, onFailure: @escaping () -> Void) {
        self.packageRoot = packageRoot
        self.manifest = manifest
        self.onBridgeMessage = onBridgeMessage
        self.onFailure = onFailure
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { onFailure() }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if (error as? URLError)?.code != .cancelled { onFailure() }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as? URLError)?.code != .cancelled { onFailure() }
    }

    func makeConfiguration() -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.setValue(false, forKey: "allowFileAccessFromFileURLs")
        config.setValue(false, forKey: "allowUniversalAccessFromFileURLs")
        let controller = WKUserContentController()
        controller.add(self, name: ExternalGameSandboxPolicy.bridgeName)
        config.userContentController = controller
        return config
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // Never allow window.open() or target="_blank" to spawn un-sandboxed windows.
        nil
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard navigationAction.targetFrame != nil,
              let url = navigationAction.request.url,
              ExternalGameSandboxPolicy.allowsNavigation(to: url, packageRoot: packageRoot, manifest: manifest) else {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == ExternalGameSandboxPolicy.bridgeName,
              message.frameInfo.isMainFrame else { return }
        if let frameURL = message.frameInfo.request.url,
           !ExternalGameSandboxPolicy.allowsNavigation(to: frameURL, packageRoot: packageRoot, manifest: manifest) {
            return
        }
        let rawData: Data
        if let str = message.body as? String {
            rawData = Data(str.utf8)
        } else if let dict = message.body as? [String: Any],
                  let serialized = try? JSONSerialization.data(withJSONObject: dict) {
            rawData = serialized
        } else {
            return
        }
        _ = onBridgeMessage(rawData)
    }
}

#if os(iOS)
@available(iOS 17.0, *)
struct ExternalGameSandboxedWebView: UIViewRepresentable {
    let entryURL: URL
    let packageRoot: URL
    let manifest: ExternalGameManifest
    let onBridgeMessage: (Data) -> ExternalGameBridgeResponse
    let onFailure: () -> Void

    func makeCoordinator() -> ExternalGameWebViewCoordinator {
        ExternalGameWebViewCoordinator(packageRoot: packageRoot, manifest: manifest, onBridgeMessage: onBridgeMessage, onFailure: onFailure)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = context.coordinator.makeConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.loadFileURL(entryURL, allowingReadAccessTo: packageRoot)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: ExternalGameWebViewCoordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: ExternalGameSandboxPolicy.bridgeName)
        uiView.navigationDelegate = nil; uiView.uiDelegate = nil
        uiView.stopLoading()
    }
}
#elseif os(macOS)
@available(macOS 14.0, *)
struct ExternalGameSandboxedWebView: NSViewRepresentable {
    let entryURL: URL
    let packageRoot: URL
    let manifest: ExternalGameManifest
    let onBridgeMessage: (Data) -> ExternalGameBridgeResponse
    let onFailure: () -> Void

    func makeCoordinator() -> ExternalGameWebViewCoordinator {
        ExternalGameWebViewCoordinator(packageRoot: packageRoot, manifest: manifest, onBridgeMessage: onBridgeMessage, onFailure: onFailure)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = context.coordinator.makeConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.loadFileURL(entryURL, allowingReadAccessTo: packageRoot)
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    static func dismantleNSView(_ nsView: WKWebView, coordinator: ExternalGameWebViewCoordinator) {
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: ExternalGameSandboxPolicy.bridgeName)
        nsView.navigationDelegate = nil; nsView.uiDelegate = nil
        nsView.stopLoading()
    }
}
#endif
#endif
