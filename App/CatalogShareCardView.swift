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
                                Toggle("share.card.includePlace", isOn: $includePlace).tint(CYDS.Tone.success)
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
