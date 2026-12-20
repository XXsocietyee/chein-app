import SwiftUI
import UIKit

/// Share card composer for catalog content (official routes, activities). The data is public catalog
/// content, yet the place name still sits behind an opt-in toggle (default off, unknown shows an em dash).
/// The carousel is the live preview; `ImageRenderer` runs only on prepare (`CYShareComposerMachine`), and the
/// rendered PNG leaves through the system `ShareLink`; nothing is uploaded or linked by the app.
@MainActor struct CatalogShareCardView: View {
    private let base: CYShareCardContent
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @State private var machine = CYShareComposerMachine()
    @State private var style: CYShareCardStyle
    @State private var caption = ""
    @State private var includePlace = false
    @State private var shareTick = 0
    @State private var linkShareTick = 0
    @State private var linkCopied = false
    @State private var linkCopyTick = 0

    private var copy: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    /// Function audit P2-2: the page's https universal link, shared beside the image so the receiver can open it.
    private let link: URL?

    init(content: CYShareCardContent, tint: CYShareCardTint = .ocean, link: URL? = nil) {
        base = content
        self.link = link
        _style = State(initialValue: CYShareCardStyle(template: .poster, ratio: .story, tint: tint))
    }

    /// What the exported image contains: the base content with the user's caption and place choice applied.
    private var content: CYShareCardContent {
        var copy = base
        copy.caption = caption
        if !includePlace {
            copy.place = nil
            // A single pin is a position; only a route shape (two or more points) stays without the place name.
            if copy.silhouette.count < 2 { copy.silhouette = [] }
        }
        // The page link becomes a camera-scannable QR on the bitmap. https opens in Safari until the
        // association file is hosted (`QUESTIFY_ASSOCIATED_DOMAINS` stays NO).
        if copy.scanURL == nil, let link, PlayerShareScanLink.accepts(link) {
            copy.scanURL = link
        }
        return copy
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.xl) {
                    CYHeroHeader("share.card.title", subtitle: "share.card.privacy")
                    CYShareComposer(content: content, style: $style, caption: $caption,
                                    captionPlaceholder: appLocalized("share.card.caption.placeholder", locale: locale),
                                    accessibilityPrefix: "share.card.composer") {
                        if base.place != nil || base.silhouette.count == 1 {
                            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                                Toggle("share.card.includePlace", isOn: $includePlace)
                                    .accessibilityIdentifier("share.card.includePlace")
                                    .accessibilityHint(Text("share.card.includePlaceHint"))
                                Text("share.card.includePlaceHint").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityHidden(true)
                            }
                            .padding(CYSpacing.lg)
                            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                        }
                    } actions: {
                        actionsSection
                            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: machine.state)
                    }
                }
                .padding(.horizontal, CYSpacing.lg).padding(.bottom, CYSpacing.xxxl)
            }
            .background(CYColor.bgPage.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CYTextPill("action.done") { dismiss() }.accessibilityIdentifier("share.card.done")
                }
            }
            .onChange(of: style) { _, _ in resetShareTicks(); machine.send(.styleChanged) }
            .onChange(of: caption) { _, _ in resetShareTicks(); machine.send(.captionChanged) }
            .onChange(of: includePlace) { _, _ in resetShareTicks(); machine.send(.invalidate) }
            .onChange(of: machine.readyTick) { _, _ in CYShareAnnouncer.announce(appLocalized("roam.share.ready", locale: locale)) }
            .cyHaptic(.impactLight, trigger: machine.readyTick)
            .cyFeedback(.success, trigger: shareTick)
            .cyFeedback(.success, trigger: linkShareTick)
            .cyFeedback(.success, trigger: linkCopyTick)
            .task(id: linkCopyTick) {
                guard linkCopyTick > 0 else { return }
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                CYMotion.animate(.snappy, reduceMotion: reduceMotion) { linkCopied = false }
            }
        }
        .cyPlayerSheetGlass()
        .cyDomainScreen(.player)
    }

    private enum ShareIcon {
        case idle, shared
        var systemName: String {
            switch self {
            case .idle: return "square.and.arrow.up"
            case .shared: return "checkmark"
            }
        }
    }

    @ViewBuilder private var actionsSection: some View {
        if let rendered = machine.image {
            CYShareReadyRow(image: rendered, title: "roam.share.ready", hint: "roam.share.readyHint",
                            previewLabel: "roam.share.previewLabel", identifier: "share.card.preview")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            // `ShareLink` has no completion callback, so this confirms the tap; the roam surfaces confirm the outcome.
            ShareLink(item: Image(uiImage: rendered),
                      preview: SharePreview(Text(verbatim: base.title), image: Image(uiImage: rendered))) {
                Label {
                    Group {
                        if shareTick > 0 {
                            Text(verbatim: copy.t("已呼出分享", "Shared"))
                        } else {
                            Text("share.card.share")
                        }
                    }
                    .cyTextSwap(value: shareTick > 0)
                } icon: {
                    Image(systemName: (shareTick > 0 ? ShareIcon.shared : .idle).systemName)
                        .cyIconSwap(value: shareTick > 0)
                        .cySuccessBounce(trigger: shareTick)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .simultaneousGesture(TapGesture().onEnded { shareTick += 1 })
            .accessibilityIdentifier("share.card.share")
            if let link {
                copyLinkButton(link)
                shareLinkButton(link)
            }
        } else {
            if machine.state.isRendering {
                Text(verbatim: copy.t("正在生成分享卡片…", "Preparing share card…"))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .cyShimmer(active: true)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
            if case .renderFailed = machine.state {
                Text("roam.share.renderFailed").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
            CYSharePrepareButton(title: "roam.share.prepare", state: machine.state, identifier: "share.card.prepare") { prepare() }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
    }

    /// The activity detail's https link (MP `pages/activity/detail/index?id=`), or nil when it would not parse back.
    static func activityURL(_ id: Int) -> URL? { PublicContentShareLink.activity(id: id) }

    /// In-place copy-link morph (`doc.on.doc` → `checkmark` + `.cyTextSwap` + `.cySuccessBounce` + `.success` haptic).
    private func copyLinkButton(_ link: URL) -> some View {
        Button {
            LocalPasteboard.copy(link.absoluteString)
            CYMotion.animate(.snappy, reduceMotion: reduceMotion) { linkCopied = true }
            linkCopyTick += 1
        } label: {
            Label {
                Text(verbatim: linkCopied ? copy.t("已复制链接", "Link copied") : copy.t("复制链接", "Copy link"))
                    .cyTextSwap(value: linkCopied)
            } icon: {
                Image(systemName: linkCopied ? "checkmark" : "doc.on.doc")
                    .cyIconSwap(value: linkCopied)
                    .cySuccessBounce(trigger: linkCopyTick)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.secondary))
        .accessibilityIdentifier("share.card.copyLink")
    }

    /// Secondary action: the page link alone (MP share path), for chats where an image has no way back.
    private func shareLinkButton(_ link: URL) -> some View {
        ShareLink(item: link, subject: Text(verbatim: base.title), message: Text(verbatim: base.title)) {
            Label {
                Group {
                    if linkShareTick > 0 {
                        Text(verbatim: copy.t("已呼出链接分享", "Link shared"))
                    } else {
                        Text("share.card.shareLink")
                    }
                }
                .cyTextSwap(value: linkShareTick > 0)
            } icon: {
                Image(systemName: linkShareTick > 0 ? "checkmark" : "link")
                    .cyIconSwap(value: linkShareTick > 0)
                    .cySuccessBounce(trigger: linkShareTick)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.secondary))
        .simultaneousGesture(TapGesture().onEnded { linkShareTick += 1 })
        .accessibilityIdentifier("share.card.shareLink")
    }

    private func resetShareTicks() {
        shareTick = 0
        linkShareTick = 0
        linkCopied = false
    }

    /// Render off the press frame: `.rendering` commits first, the bitmap lands in the next main-actor turn.
    private func prepare() {
        machine.send(.prepare)
        let renderContent = content, renderStyle = style
        Task { @MainActor in
            machine.send(.rendered(CYShareCardRenderer.render(renderContent, style: renderStyle)))
        }
    }
}

/// Image card plus save. The bitmap is `CYShareCard` (local QR when `scanURL` is a camera-scannable URL).
/// Mini-program share cards put a WeChat code in the footer; this sheet does not.
@MainActor struct PlayerShareCardSheet: View {
    let content: CYShareCardContent
    var style: CYShareCardStyle = CYShareCardStyle(template: .poster, ratio: .story, tint: .ink)
    /// https cover downloaded before the bitmap is drawn. Non-https strings are ignored.
    var coverHTTPS: String? = nil
    var titleKey: LocalizedStringKey = "roam.share.title"
    /// A title from another strings table (the key above reads `Localizable` only).
    var title: Text? = nil
    var saveKey: LocalizedStringKey = "playerShare.session.save"
    var backKey: LocalizedStringKey = "playerShare.session.back"
    var generatingKey: LocalizedStringKey = "playerShare.session.generating"
    var showsCopy = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @QuestifyReduceMotion private var reduceMotion
    @StateObject private var saver = JourneySettlePosterSaver()
    @State private var image: UIImage?
    @State private var rendering = true
    @State private var copied = false
    @State private var shareImage = false
    @State private var stamped = CYShareCardContent(kind: .activity, eyebrow: "", title: "", artSeed: "", artSymbol: "", brand: "")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CYSpacing.lg) {
                    if rendering && image == nil {
                        ProgressView { Text(generatingKey) }
                            .frame(maxWidth: .infinity, minHeight: 240)
                            .accessibilityIdentifier("playerShare.generating")
                    }
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 360)
                            .clipShape(RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous))
                            .accessibilityLabel(Text(verbatim: stamped.accessibilitySummary))
                            .transition(.opacity)
                    }
                    if let notice = saver.notice { noticeLine(notice) }
                    Button {
                        saver.save(image)
                    } label: {
                        Group {
                            if saver.notice == .saved { Label(saveKey, systemImage: "checkmark") }
                            else { Label(saveKey, systemImage: "square.and.arrow.down") }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .disabled(image == nil || saver.busy || saver.notice == .saved)
                    .accessibilityIdentifier("playerShare.save")
                    if image != nil {
                        Button { shareImage = true } label: {
                            Label("mp.common.share", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: true))
                        .accessibilityIdentifier("playerShare.shareImage")
                    }
                    if showsCopy, let text = copyText {
                        Button {
                            LocalPasteboard.copy(text)
                            copied = true
                        } label: {
                        Label {
                            Text(LocalizedStringKey(copied ? "playerShare.copied" : "playerShare.copy"))
                        } icon: {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        }
                        .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: true))
                        .accessibilityIdentifier("playerShare.copy")
                    }
                    Button(backKey) { dismiss() }
                        .buttonStyle(.cy(.secondary, fullWidth: true))
                        .accessibilityIdentifier("playerShare.back")
                }
                .padding(CYSpacing.pageHorizontal)
                .animation(CYMotion.token(.enter, reduceMotion: reduceMotion), value: image != nil)
            }
            .background(CYColor.bgPage.ignoresSafeArea())
            .navigationTitle(title ?? Text(titleKey))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(backKey) { dismiss() }
                }
            }
        }
        .task { await render() }
        .sheet(isPresented: $shareImage) {
            if let image {
                JourneyActivityShareSheet(items: [image])
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        .cyDialogSheet(Text("g5j.settle.photosTitle", tableName: G5J.table), isPresented: $saver.permissionPrompt) {
            Button { saver.openSettings() } label: { G5J.text("g5j.settle.openSettings") }
            Button(role: .cancel) { saver.dropPending() } label: { G5J.text("g5j.settle.notNow") }
        } message: {
            G5J.text("g5j.settle.photosBody")
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { saver.resumeAfterSettings() } }
    }

    private var copyText: String? {
        guard let url = stamped.scanURL, PlayerShareScanLink.accepts(url) else { return nil }
        return url.absoluteString
    }

    @ViewBuilder private func noticeLine(_ notice: JourneySettlePosterSaver.Notice) -> some View {
        switch notice {
        case .rendering: EmptyView()
        case .saved: Text("playerShare.saved").foregroundStyle(CYColor.textSecondary)
        case .failed: Text("playerShare.saveFailed").foregroundStyle(CYColor.dangerText)
        }
    }

    private func render() async {
        var next = content
        if next.coverImageData == nil, let raw = coverHTTPS, let url = URL(string: raw), url.scheme?.lowercased() == "https",
           let (data, _) = try? await URLSession.shared.data(from: url), UIImage(data: data) != nil {
            next.coverImageData = data
        }
        if let scan = next.scanURL, !PlayerShareScanLink.accepts(scan) { next.scanURL = nil }
        stamped = next
        image = CYShareCardRenderer.render(next, style: style)
        rendering = false
    }
}
