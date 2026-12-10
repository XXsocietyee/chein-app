import SwiftUI

@MainActor struct SessionMemberTemplateDetailView: View {
    let id: MemberPlayTemplateID
    @EnvironmentObject private var session: AppSession
    var body: some View {
        MemberTemplateDetailView(id: id, reader: session.playerJourneyReader)
            .id(session.playerJourneyReader.scope)
    }
}
/// Owned-shelf-only reader. Participation keeps its existing broader member-detail service.
@MainActor struct SessionOwnedMemberTemplateDetailView: View {
    let id: MemberPlayTemplateID
    @EnvironmentObject private var session: AppSession
    var body: some View {
        MemberTemplateDetailView(id: id, reader: session.makeOwnedMemberTemplateReader())
            .id(session.templateShelfViewIdentity)
    }
}
/// A navigation destination rather than an editing sheet: back never commits a draft.
/// Player read of `pages/templatedetail/templatedetail?scope=my` (de13d8e3). The member
/// projection has no `canEdit`, so the header action is 去模板广场选用 (`goPrimary`
/// switches to `pages/template/index`) and this screen does not open the editor.
@MainActor struct MemberTemplateDetailView: View {
    let id: MemberPlayTemplateID
    let reader: any MemberTemplateReading
    var imageReader: (any RetainedPublicImageReading)? = nil
    @State private var detail: MemberTemplateDetail?
    @State private var issue: PageIssue?
    @State private var loading = false
    @State private var generation = UUID()
    @State private var tab: TemplateDetailTab = .details
    @State private var rulesExpanded = false
    @State private var preview: TemplateNodePreviewState?
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch

    private enum PageIssue: Equatable {
        case signIn
        case unavailable
        case refused(String)
        case failed(String)
    }

    var body: some View {
        Group {
            if loading && detail == nil {
                CYSkeleton(variant: .detail, label: "memberTemplate.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else if issue == .signIn {
                signInState
            } else if issue == .unavailable {
                CYEmptyState(systemImage: "exclamationmark.triangle", "memberTemplate.notConfigured",
                             messageIdentifier: "memberTemplate.failed", kind: .failure)
            } else if case .refused(let sentence) = issue {
                // The server sentence is the empty title (refusalOf). It is not a catalog key.
                ContentUnavailableView {
                    Label { Text(verbatim: sentence) } icon: { Image(systemName: "info.circle") }
                } actions: { CYStateActions {
                    Button("action.back") { dismiss() }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("memberTemplate.back")
                } }
                .accessibilityIdentifier("memberTemplate.refused")
            } else if case .failed(let sentence) = issue {
                CYEmptyState(systemImage: "exclamationmark.triangle", "discovery.play.openFailed",
                             detailVerbatim: sentence, messageIdentifier: "memberTemplate.failed",
                             actionTitle: "action.retry", actionIdentifier: "memberTemplate.retry",
                             kind: .failure) { Task { await load() } }
            } else if let detail {
                loaded(detail)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .accessibilityIdentifier("memberTemplate.detail")
        .task(id: reader.scope) { detail = nil; await load() }
        .refreshable { await load() }
        .onDisappear { generation = UUID(); detail = nil }
        .cySheet(item: $preview) { state in
            TemplateNodePreviewSheet(state: state) { preview = nil }
                .themeDomain(.player)
        }
        .themeDomain(.player)
    }

    private var signInState: some View {
        ContentUnavailableView {
            Label("memberTemplate.login", systemImage: "lock")
        } actions: { CYStateActions {
            if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                Button(action: signIn) { Text("mp.common.signIn") }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("memberTemplate.signIn")
            }
        } }
        .accessibilityIdentifier("memberTemplate.signedOut")
    }

    private func loaded(_ detail: MemberTemplateDetail) -> some View {
        let item = detail.overview
        let parity = DiscoveryPlayTemplateDetailPresentation(
            DiscoveryPlayTemplateRead(template: item, extras: DiscoveryPlayTemplateExtras(
                reason: detail.reviewFeedback, imageURLs: detail.gallery, memberID: detail.memberID)),
            ownScope: true)
        let title = trimmed(item.title)
        return ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                TemplateXbHead(
                    title: title.map { Text(verbatim: $0) } ?? Text("discovery.templateDetail.untitled"),
                    publisher: publisherText(parity),
                    official: isOfficial(parity)
                ) { coverArt(item, gallery: parity.gallery, scenes: parity.sceneChips) }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x4)
                // scope=my and canEdit is not true: 去模板广场选用 → pages/template/index (the 发布 tab).
                Button {
                    guard rootTabSwitch.isAvailable else { return }
                    rootTabSwitch(.publish)
                } label: {
                    EditorKitText.text("editorKit.state.noPermission.action")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("memberTemplate.templateSquare")
                TemplateXbTabs(selection: $tab)
                    .padding(.horizontal, CYDS.Space.pageX)
                if tab == .details {
                    details(detail, item: item, parity: parity)
                } else {
                    capabilities(item, parity: parity)
                }
                notice
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .cyPageBackground()
    }

    @ViewBuilder private func details(_ detail: MemberTemplateDetail, item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        textCard(parity.isTopicTemplate ? "u10.template.story" : "discovery.introduction", text: item.description)
        if let feedback = parity.reviewFeedback {
            CYGroupedSectionCard {
                Text("discovery.templateDetail.reviewFeedback \(feedback)")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYColor.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("memberTemplate.reviewFeedback")
            }
        }
        if !parity.stats.isEmpty { statsCard(parity) }
        rulesCard(item, parity: parity)
        verificationCard(parity)
        DiscoveryTemplateDifficultyChips(item: item)
        scenesCard(parity.sceneChips)
        materialsCard(item, chips: parity.materialChips)
        contentsCard(item, parity: parity)
        creatorCard(item, parity: parity)
        storyParts(detail)
    }

    @ViewBuilder private func capabilities(_ item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        CYGroupedSectionCard {
            TemplateCapabilityRows(rows: capabilityRows(item, parity: parity)) { action in
                if action == "preview", let node = parity.nodePreview {
                    preview = TemplateNodePreviewState(preview: node)
                }
            }
        }
    }

    private var notice: some View {
        CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("discovery.templateDetail.notice.title")
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Text(verbatim: locale.pick(
                    "此个人模板仅供查看，请到模板广场的“游戏”中选用玩法；保存为自己的副本后可查看完整配置。",
                    "This personal template is view only. Choose a play under Games in the template square. Save your own copy to see the full setup."
                ))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("memberTemplate.notice")
        }
    }

    @ViewBuilder private func coverArt(_ item: DiscoveryPlayTemplate, gallery: [String], scenes: [String]) -> some View {
        // scope=my: the author's cover wins. Bundled shelf art only fills a missing cover (templatedetail.js detailCover).
        if let raw = gallery.first, let cover = TemplateBrowserPort.coverURL(raw), cover.scheme?.lowercased() == "https" {
            CYAsyncImage(url: cover) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else if phase.error != nil {
                    coverFallback(item.title, scenes: scenes)
                } else {
                    ProgressView()
                }
            }
        } else {
            coverFallback(item.title, scenes: scenes)
        }
    }

    @ViewBuilder private func coverFallback(_ title: String, scenes: [String]) -> some View {
        if let art = TemplateShelfArt.gameCover(title) {
            art.resizable().scaledToFill()
        } else {
            TemplateSceneArt.icon(scenes.first)
                .resizable().scaledToFit()
                .padding(CYDS.Space.x2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CYColor.bgSurfaceSubtle)
        }
    }

    private func publisherText(_ parity: DiscoveryPlayTemplateDetailPresentation) -> Text {
        switch parity.publisher {
        case .named(let name, _): return Text(verbatim: name)
        case .mine: return Text("discovery.templateDetail.publisher.mine")
        case .creator: return Text("discovery.templateDetail.publisher.creator")
        case .platform: return Text("discovery.templateDetail.publisher.platform")
        }
    }

    private func isOfficial(_ parity: DiscoveryPlayTemplateDetailPresentation) -> Bool {
        switch parity.publisher {
        case .named(_, let official): return official
        case .platform: return true
        case .mine, .creator: return false
        }
    }

    @ViewBuilder private func textCard(_ title: LocalizedStringKey, text: String?) -> some View {
        if let text = trimmed(text) {
            CYGroupedSectionCard(title) { DiscoveryClampedText(text: text) }
        }
    }

    private func statsCard(_ parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        CYGroupedSectionCard {
            HStack(alignment: .top, spacing: CYDS.Space.x2) {
                ForEach(parity.stats, id: \.kind) { stat in
                    VStack(spacing: CYDS.Space.x1) {
                        statValue(stat)
                            .cyText(.cardTitle, weight: .bold, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(statLabel(stat.kind))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder private func statValue(_ stat: DiscoveryPlayTemplateDetailPresentation.Stat) -> some View {
        if (stat.kind == .duration || stat.kind == .totalTime), Int(stat.value) != nil {
            Text("discovery.templateDetail.minutes \(stat.value)")
        } else {
            Text(verbatim: stat.value)
        }
    }

    private func statLabel(_ kind: DiscoveryPlayTemplateDetailPresentation.StatKind) -> LocalizedStringKey {
        switch kind {
        case .uses: return "discovery.templateDetail.stat.uses"
        case .rating: return "discovery.templateDetail.stat.rating"
        case .duration: return "discovery.templateDetail.stat.duration"
        case .chapters: return "discovery.templateDetail.stat.chapters"
        case .nodes: return "discovery.templateDetail.stat.nodes"
        case .totalTime: return "discovery.templateDetail.stat.totalTime"
        }
    }

    @ViewBuilder private func rulesCard(_ item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        if !parity.ruleSteps.isEmpty {
            let clamps = parity.ruleSteps.count > 3
            let shown = clamps && !rulesExpanded ? Array(parity.ruleSteps.prefix(3)) : parity.ruleSteps
            CYGroupedSectionCard("discovery.rules") {
                ForEach(Array(shown.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
                        Text(verbatim: "\(index + 1)")
                            .cyText(.caption, weight: .bold, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(width: 24, height: 24)
                            .background(CYDS.Tone.raised, in: Circle())
                            .accessibilityHidden(true)
                        Text(verbatim: step)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                if clamps {
                    Button(rulesExpanded ? "discovery.text.less" : "discovery.text.more") { rulesExpanded.toggle() }
                        .buttonStyle(.cy(.text, fullWidth: false))
                }
            }
        } else {
            textCard("discovery.rules", text: item.ruleInstructions)
        }
    }

    /// Live 怎么验证 shows only when the server sent 核验方式 or 节点题面.
    @ViewBuilder private func verificationCard(_ parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        if parity.verificationMethodText != nil || parity.questionText != nil {
            CYGroupedSectionCard("discovery.templateDetail.howVerified") {
                if let method = parity.verificationMethodText {
                    LabeledContent("discovery.templateDetail.verificationMethod", value: method)
                        .cyText(.bodyCompact)
                }
                if let question = parity.questionText {
                    if parity.verificationMethodText != nil { Divider() }
                    LabeledContent("discovery.templateDetail.nodeQuestion", value: question)
                        .cyText(.bodyCompact)
                }
            }
        }
    }

    @ViewBuilder private func scenesCard(_ chips: [String]) -> some View {
        if !chips.isEmpty {
            CYGroupedSectionCard("discovery.templateDetail.scenes") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CYDS.Space.x3) {
                        ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                            VStack(spacing: CYDS.Space.x1) {
                                TemplateSceneArt.icon(chip).resizable().scaledToFit()
                                    .frame(width: 44, height: 44)
                                    .accessibilityHidden(true)
                                Text(verbatim: chip)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .lineLimit(1)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func materialsCard(_ item: DiscoveryPlayTemplate, chips: [String]) -> some View {
        if !chips.isEmpty {
            CYGroupedSectionCard("discovery.templateDetail.materials") {
                Text(verbatim: chips.joined(separator: " · "))
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            textCard("discovery.templateDetail.materials", text: item.requiredMaterials)
        }
    }

    /// Live 包含内容 / 节点. A mosaic uses 核验方式, then the publisher, as the caption.
    @ViewBuilder private func contentsCard(_ item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        let images = parity.gallery
        let titleKey: LocalizedStringKey = parity.isTopicTemplate ? "discovery.template.nodes" : "discovery.template.contents"
        let title = trimmed(item.title) ?? appLocalized("discovery.templateDetail.untitled", locale: locale)
        let caption = trimmed(parity.verificationMethodText ?? item.publisher)
        CYGroupedSectionCard(titleKey) {
            if parity.isTopicTemplate, !images.isEmpty {
                Text("discovery.template.previewCount \(images.count)")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if images.count > 1 {
                NativeMediaGalleryEntry(sources: images, scope: reader.scope,
                    titleKey: "discovery.template.contents", reader: imageReader)
                if let caption {
                    Text(verbatim: caption)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                if let cover = images.first {
                    NativeMediaGalleryEntry(sources: [cover], scope: reader.scope,
                        titleKey: "discovery.template.contents", reader: imageReader)
                }
                Text(verbatim: title)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
            }
        }
    }

    @ViewBuilder private func creatorCard(_ item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        let presentation = DiscoveryPlayTemplatePresentation(item)
        if presentation.hasStory {
            let name = publisherName(parity)
            CYGroupedSectionCard("discovery.template.story") {
                if let image = presentation.storyImage {
                    NativeMediaGalleryEntry(sources: [image], scope: reader.scope,
                        titleKey: "discovery.template.story", reader: imageReader)
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: name)
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                    Text(verbatim: trimmed(presentation.storyText) ?? name)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// storyJson parts stay on this read. The gallery call is the member media boundary.
    @ViewBuilder private func storyParts(_ detail: MemberTemplateDetail) -> some View {
        if !detail.story.isEmpty {
            CYGroupedSectionCard("memberTemplate.story") {
                ForEach(detail.story) { part in
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        if let tag = trimmed(part.tag) {
                            Text(verbatim: tag)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        if let text = trimmed(part.text) {
                            Text(verbatim: text)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                        if !part.images.isEmpty {
                            NativeMediaGalleryEntry(sources: part.images, scope: reader.scope,
                                titleKey: "memberTemplate.story", reader: imageReader)
                        }
                    }
                }
            }
        }
    }

    private func capabilityRows(_ item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> [TemplateCapabilityRow] {
        var rows: [TemplateCapabilityRow] = []
        var way: [TemplateCapabilityRow.Chip] = []
        if let method = parity.verificationMethodText {
            way.append(contentsOf: DiscoveryPlayTemplateDetailPresentation.splitValues(method).map { .init(text: $0) })
        }
        if parity.nodePreview != nil {
            way.append(.init(text: appLocalized("u10.template.cap.preview", locale: locale), action: "preview"))
        }
        if !way.isEmpty { rows.append(.init(key: "way", label: "u10.template.cap.way", chips: way)) }
        if let name = trimmed(item.publisher) {
            rows.append(.init(key: "from", label: "u10.template.cap.from", chips: [.init(text: name)]))
        }
        return rows
    }

    private func publisherName(_ parity: DiscoveryPlayTemplateDetailPresentation) -> String {
        switch parity.publisher {
        case .named(let name, _): return name
        case .mine: return appLocalized("discovery.templateDetail.publisher.mine", locale: locale)
        case .creator: return appLocalized("discovery.templateDetail.publisher.creator", locale: locale)
        case .platform: return appLocalized("discovery.templateDetail.publisher.platform", locale: locale)
        }
    }

    /// Live `decodeDisplayFields` before the member read is shown. A second pass is a no-op.
    private func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = TemplateDisplayText.decode(value).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func load() async {
        let request = UUID(); generation = request; let scope = reader.scope
        loading = true; issue = nil; detail = nil
        defer { if generation == request { loading = false } }
        do {
            let value = try await reader.memberTemplate(id: id)
            guard !Task.isCancelled, generation == request, reader.scope == scope, value.id == id else { return }
            rulesExpanded = false
            detail = value
        } catch {
            guard !Task.isCancelled, generation == request, reader.scope == scope else { return }
            issue = classify(error)
        }
    }

    /// templatedetail.js refusalOf: a named refusal is the empty title with 返回.
    /// 401 stays the sign-in state (登录, not 微信登录). A busy or nameless failure is 玩法没能打开.
    private func classify(_ error: Error) -> PageIssue {
        if error as? APIError == .unauthorized { return .signIn }
        if error as? APIError == .notConfigured { return .unavailable }
        if let failure = error as? PlayerJourneyFailure {
            let message = failure.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let busy = ClubCustomerDetailRefusal.generic // MP refusalOf busy line
            if let code = failure.code, code != 200, code != 401, code != 2, !message.isEmpty, message != busy {
                return .refused(message)
            }
            if !message.isEmpty { return .failed(message) }
            return .failed(locale.pick("玩法详情加载失败，请重试。", "This play’s details didn’t load. Try again."))
        }
        return .failed(locale.pick("网络异常，玩法详情加载失败。", "The network failed, so this play’s details didn’t load."))
    }
}
