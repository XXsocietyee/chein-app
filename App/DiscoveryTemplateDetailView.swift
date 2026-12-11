import SwiftUI

@MainActor
struct DiscoveryTemplateDetailView: View {
    let id: Int
    let reader: any DiscoveryReading
    let authoringFactory: ((DiscoveryPlayTemplate) -> TemplateAuthoringCoordinator)?
    let authoringRevision: UInt64
    let authoringCompletion: TemplateAuthoringCompletionContext?
    let imageReader: any RetainedPublicImageReading
    @StateObject private var detail = DiscoveryLoader<DiscoveryPlayTemplateRead>()
    @Environment(\.locale) private var locale
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @QuestifyReduceMotion private var reduceMotion
    @State private var galleryScope = UUID()
    @State private var loadedKey: RequestKey?
    @State private var readerChange: UInt64 = 0
    @State private var adoption: Adoption?
    @State private var pendingAdoption: Adoption?
    @State private var showsAdoptLogin = false
    @State private var tab: TemplateDetailTab = .details
    @State private var capabilityPreview: TemplateNodePreviewState?
    @State private var toastMessage: String?
    @State private var rulesExpanded = false
    @State private var reportPresented: UGCReportPresentationTarget?
    /// Caller override. Nil uses `PublicContentShareLink.discoveryTemplate` when that path is already parsed.
    var shareURL: URL? = nil
    /// R8-PC-A6-1, MP templatedetail.js:202,465: a `readonly=1` link keeps 应用 visible but answers 当前身份不能编辑模板.
    private(set) var readonly = false
    func readonlyLink(_ value: Bool) -> DiscoveryTemplateDetailView { var copy = self; copy.readonly = value; return copy }
    /// MP templatedetail.js:210: a `tab=capabilities` link opens on the 能力 tab.
    func initialTabLink(_ value: String?) -> DiscoveryTemplateDetailView {
        var copy = self
        if value == "capabilities" { copy._tab = State(initialValue: .capabilities) }
        return copy
    }
    private struct Adoption: Identifiable, Hashable {
        nonisolated let id = UUID()
        let source: DiscoveryPlayTemplate
        let key: RequestKey
        nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }
    private func resumePendingAdoption() {
        guard let pending = pendingAdoption, loadedKey == requestKey, pending.source.id == id,
              (reader as? AppSession)?.isSignedIn == true else { return }
        pendingAdoption = nil
        adoption = Adoption(source: pending.source, key: requestKey)
    }
    private struct RequestKey: Hashable {
        let id: Int
        let reader: ObjectIdentifier
        let scope: String
        let authoringRevision: UInt64
    }
    private var requestKey: RequestKey {
        _ = readerChange // Read-only ObservableObject dependencies must invalidate this view too.
        return .init(id: id, reader: ObjectIdentifier(reader), scope: reader.discoveryPresentationIdentity,
                     authoringRevision: authoringRevision)
    }

    init(id: Int, reader: any DiscoveryReading, authoringFactory: ((DiscoveryPlayTemplate) -> TemplateAuthoringCoordinator)? = nil, authoringRevision: UInt64 = 0, imageReader: (any RetainedPublicImageReading)? = nil, authoringCompletion: TemplateAuthoringCompletionContext? = nil) {
        self.id = id; self.reader = reader; self.authoringFactory = authoringFactory; self.authoringRevision = authoringRevision
        self.imageReader = imageReader ?? RetainedPublicImageReader()
        self.authoringCompletion = authoringCompletion
    }

    var body: some View {
        Group {
            if !reader.isConfigured {
                CYEmptyState(systemImage: "network.slash", "discovery.unavailable", detail: "auth.notConfigured")
            } else if detail.isLoading || loadedKey != requestKey {
                CYSkeleton(variant: .detail, label: "discovery.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else if let error = detail.error {
                DiscoveryErrorView(error: error, failureTitle: "discovery.play.openFailed", showsBackOnRefusal: true) { Task { await reload() } }
            } else if let read = detail.value {
                let item = read.template
                let parity = read.extras != nil ? DiscoveryPlayTemplateDetailPresentation(read, ownScope: false) : nil
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        TemplateDetailFullBleedHeader(
                            tab: $tab,
                            cover: { templateCoverArtwork(item: item, parity: parity) },
                            head: {
                                TemplateXbHead(
                                    title: item.title.isEmpty ? Text("discovery.templateDetail.untitled") : Text(verbatim: item.title),
                                    publisher: publisherText(parity, item: item),
                                    official: isOfficial(parity)
                                ) {
                                    templateCoverArtwork(item: item, parity: parity)
                                }
                            },
                            actions: {
                                playPrimaryActionRow(item: item, parity: parity)
                                TemplateAdoptEntry(sourceTemplateID: id)
                            }
                        )
                        // vf 12-11: MP `.xb-block`s carry their own 32rpx sides and 88rpx bottom, so the stack adds none.
                        VStack(alignment: .leading, spacing: 0) {
                            if tab == .details {
                                playDetailsSections(item: item, parity: parity)
                                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                            } else {
                                playCapabilitiesSections(item: item, parity: parity)
                                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                            }
                            // MP templatedetail.wxml:262-271 (CU-M-130): the 不能直接开团 notice and the 举报 link sit
                            // after both tabs, so they show on 详情 and 能力 alike.
                            playNoticeCard
                            playReportLink(item: item)
                        }
                        .padding(.bottom, VFTP.rpx(80))
                    }
                }
                .ignoresSafeArea(edges: .top)
                .cyLiquidCanvas()
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: tab)
                .refreshable { await reload() }
                .accessibilityIdentifier("discovery.detail.content")
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: detail.isLoading)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyToast(verbatimMessage: $toastMessage)
        .cySheet(isPresented: $showsAdoptLogin, onDismiss: {
            // Resume once signed in. Signing in changes the read scope, so wait for the re-read of this template if needed.
            guard (reader as? AppSession)?.isSignedIn == true else { pendingAdoption = nil; return }
            resumePendingAdoption()
        }) {
            if let session = reader as? AppSession {
                Group { LoginView(intent: .player).environmentObject(session) }
                    .cySheet(detents: [.large])
            }
        }
        .cySheet(item: $reportPresented) { item in
            UGCReportSheet(presentation: item)
                .cySheet(detents: [.large])
        }
        .cyPushedChrome(domain: .player)
        .task(id: requestKey) { if reader.isConfigured { await reload() } }
        .onReceive(reader.discoveryPresentationChanges) { readerChange &+= 1 }
        .onChange(of: requestKey) { _, _ in adoption = nil; tab = .details }
        .onChange(of: loadedKey) { _, _ in if !showsAdoptLogin { resumePendingAdoption() } }
        .cySheet(item: $capabilityPreview) { state in
            TemplateNodePreviewSheet(state: state) { capabilityPreview = nil }
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.player)
        }
        .navigationDestination(item: $adoption) { selected in
            if let authoringFactory {
                DiscoveryTemplateAdoptionDestination(factory: { authoringFactory(selected.source) },
                    sessionRevision: selected.key.authoringRevision, metadataReader: reader, completion: authoringCompletion,
                    isCurrent: { adoption?.id == selected.id && loadedKey == selected.key &&
                        requestKey == selected.key && reader.isConfigured })
                    .id(selected.id)
                    .cyPushedChrome(domain: .topicEditor)
            }
        }
    }
    @ViewBuilder private func templateCoverArtwork(item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation?) -> some View {
        // MP `detailCover` (templatedetail.js:507): a shelf play's bundled cover first, then the template's own
        // cover (PC-A-6-1), generated art while loading or without one.
        if let art = TemplateShelfArt.gameCover(item.title) {
            art.resizable().scaledToFill().accessibilityHidden(true)
        } else if let url = TemplateBrowserPort.coverURL(item.imgUrl) {
            PlayerFeedRemoteImage(url: url, maxPixel: 512, placeholder: {
                DiscoveryArtPlaceholder(systemImage: "sparkles")
            }, failure: {
                DiscoveryArtPlaceholder(systemImage: "sparkles")
            })
            .accessibilityHidden(true)
        } else {
            // Round 4 image parity (MP templatedetail.wxml:41): no cover → the first scene's 3D icon, else other.png.
            TemplateSceneArt.icon(parity?.sceneChips.first).resizable().scaledToFit()
                .accessibilityHidden(true)
                .padding(CYSpacing.sm)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.quaternary)
        }
    }
    private func publisherText(_ parity: DiscoveryPlayTemplateDetailPresentation?, item: DiscoveryPlayTemplate) -> Text? {
        guard let parity else {
            if let name = item.publisher?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return Text(verbatim: name) }
            return nil
        }
        switch parity.publisher {
        case .named(let name, _): return Text(verbatim: name)
        case .mine: return Text("discovery.templateDetail.publisher.mine")
        case .creator: return Text("discovery.templateDetail.publisher.creator")
        case .platform: return Text("discovery.templateDetail.publisher.platform")
        }
    }
    private func isOfficial(_ parity: DiscoveryPlayTemplateDetailPresentation?) -> Bool {
        switch parity?.publisher {
        case .named(_, let official)?: return official
        case .platform?: return true
        default: return false
        }
    }
    /// MP `publisherText` as a plain string for the 创作者说 author line.
    private func publisherName(_ parity: DiscoveryPlayTemplateDetailPresentation, item: DiscoveryPlayTemplate) -> String? {
        switch parity.publisher {
        case .named(let name, _): return name
        case .mine: return appLocalized("discovery.templateDetail.publisher.mine", locale: locale)
        case .creator: return appLocalized("discovery.templateDetail.publisher.creator", locale: locale)
        case .platform: return appLocalized("discovery.templateDetail.publisher.platform", locale: locale)
        }
    }
    /// 能力 rows in the mini-program order (templatedetail.js:141-150): 方式 (with 节点预览) and 来源. Scenes appear once,
    /// in 详情 (分类与适用场景), so there is no 场景 row.
    private func capabilityRows(_ parity: DiscoveryPlayTemplateDetailPresentation?, item: DiscoveryPlayTemplate) -> [TemplateCapabilityRow] {
        var rows: [TemplateCapabilityRow] = []
        var way = parity?.verificationMethodText.map(Self.splitChips) ?? []
        if parity?.nodePreview != nil {
            way.append(.init(text: appLocalized("u10.template.cap.preview", locale: locale), action: "preview"))
        }
        if !way.isEmpty { rows.append(.init(key: "way", label: "u10.template.cap.way", chips: way)) }
        if let name = item.publisher?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            rows.append(.init(key: "from", label: "u10.template.cap.from", chips: [.init(text: name)]))
        }
        return rows
    }
    private static func splitChips(_ value: String) -> [TemplateCapabilityRow.Chip] {
        value.components(separatedBy: CharacterSet(charactersIn: ",，、;；/|\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { TemplateCapabilityRow.Chip(text: $0) }
    }
    /// MP `xb-cta` (templatedetail.wxml:50-56): the wide 应用 pill + the round share key. V-24: 应用 takes the share key's
    /// soft fill and white text (no solid primary) on a library template.
    @ViewBuilder private func playPrimaryActionRow(item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation?) -> some View {
        let resolvedShareURL = shareURL ?? PublicContentShareLink.discoveryTemplate(id: id)
        HStack(spacing: CYDS.Space.x3) {
            if authoringFactory != nil {
                Button {
                    guard loadedKey == requestKey, reader.isConfigured,
                          authoringCompletion?.isCurrent() != false else { return }
                    if readonly {
                        toastMessage = appLocalized("discovery.templateDetail.readonly", locale: locale)
                        return
                    }
                    // R7-PC-A6-2 (r1 PC-A-6-3): MP `ensureLogin` before 应用 — a guest goes to sign-in.
                    // R7-PC-A6-2 (r8, MP `ensureLoginFor` callback): sign in over this page, then resume 应用.
                    if (reader as? AppSession)?.isSignedIn == false {
                        toastMessage = appLocalized("discovery.adopt.signIn", locale: locale)
                        pendingAdoption = Adoption(source: item, key: requestKey)
                        showsAdoptLogin = true
                        return
                    }
                    adoption = Adoption(source: item, key: requestKey)
                } label: {
                    Text("templateAuthor.adopt")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("templateAuthor.adopt")
            } else {
                Spacer(minLength: 0)
            }
            // MP P-42 (templatedetail.wxml:53-55): the round key beside 应用 shares directly (no ⋯ menu);
            // 节点预览 opens only from the 能力 tab's chip.
            TemplateXbShareButton(url: resolvedShareURL, label: "u10.template.share")
        }
    }

    @ViewBuilder private func playDetailsSections(item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation?) -> some View {
        // MP templatedetail.wxml 详情 order — 简介, 数据指标, 规则, 怎么验证, 难度·人数 chips, 分类与适用场景, 所需物料, 包含内容, 创作者说, 评价, notice.
        textSection(parity?.isTopicTemplate == true ? "u10.template.story" : "discovery.introduction", text: item.description,
                    art: MPAsset.FeatureIcon.book, lead: true)
        if let parity {
            playLeadStatsCard(parity)
            playRulesCard(item: item, parity: parity)
            playVerificationCard(parity)
            DiscoveryTemplateDifficultyChips(item: item, xbRow: true)
            playScenesCard(parity.sceneChips)
            playMaterialsCard(item: item, chips: parity.materialChips)
            playContentsCard(item: item, parity: parity)
            playCreatorCard(item: item, parity: parity)
            playReviewsCard(parity)
        } else {
            textSection("discovery.rules", text: item.ruleInstructions, art: MPAsset.FeatureIcon.interaction)
            if let verification = item.verification {
                TemplateXbBlock("discovery.verification", icon: MPAsset.FeatureIcon.magnifier) {
                    Text(verification.label)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            TemplateXbBlock(nil, icon: nil) {
                DiscoveryPlayMetadata(item: item)
                    .templateXbCard()
            }
            textSection("discovery.location", text: item.usageLocation, art: MPAsset.FeatureIcon.city)
            textSection("discovery.materials", text: item.requiredMaterials, art: MPAsset.FeatureIcon.flashlight)
            playStoryFallbackCard(item: item)
        }
    }

    /// MP `.xb-caps` (能力 tab): one card (radius 32rpx, padding 8rpx 24rpx) with 40rpx sides, 16rpx above, 88rpx below.
    @ViewBuilder private func playCapabilitiesSections(item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation?) -> some View {
        TemplateCapabilityRows(rows: capabilityRows(parity, item: item)) { action in
            if action == "preview", let node = parity?.nodePreview {
                capabilityPreview = TemplateNodePreviewState(preview: node)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, VFTP.rpx(8))
        .padding(.horizontal, VFTP.rpx(24))
        .background(TemplateXbFill.surface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .padding(.horizontal, VFTP.rpx(40))
        .padding(.top, VFTP.rpx(16))
        .padding(.bottom, VFTP.rpx(88))
    }

    /// MP `.xb-stat-grid` (16rpx gap, padding 0 32rpx 64rpx): stat cards (padding 20rpx, radius 24rpx, subtle fill),
    /// value 32rpx 700, label 22rpx secondary 8rpx below. The publisher line (UI-test contract) and the review feedback
    /// (`审核反馈：…`) sit above the cards.
    @ViewBuilder private func playLeadStatsCard(_ parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        let showsPublisher: Bool = {
            if case .named(_, let official) = parity.publisher { return official }
            return true
        }()
        if showsPublisher || parity.reviewFeedback != nil || !parity.stats.isEmpty {
            VStack(alignment: .leading, spacing: VFTP.rpx(24)) {
                if showsPublisher {
                    HStack(spacing: CYDS.Space.x2) {
                        switch parity.publisher {
                        case .named(_, let official):
                            if official { officialSeal }
                        case .mine:
                            Text("discovery.templateDetail.publisher.mine").cyText(.bodyCompact)
                        case .creator:
                            Text("discovery.templateDetail.publisher.creator").cyText(.bodyCompact)
                        case .platform:
                            Text("discovery.templateDetail.publisher.platform").cyText(.bodyCompact)
                            officialSeal
                        }
                    }
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("discovery.templateDetail.publisher")
                }
                if let feedback = parity.reviewFeedback {
                    Text("discovery.templateDetail.reviewFeedback \(feedback)")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("discovery.templateDetail.reviewFeedback")
                }
                if !parity.stats.isEmpty {
                    HStack(alignment: .top, spacing: VFTP.rpx(16)) {
                        ForEach(parity.stats, id: \.kind) { stat in
                            VStack(alignment: .leading, spacing: VFTP.rpx(8)) {
                                statValueText(stat)
                                    .cyText(.cardTitle, weight: .bold, monospacedDigit: true)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .lineLimit(1)
                                Text(statLabelKey(stat.kind))
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(VFTP.rpx(20))
                            .background(TemplateXbFill.subtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("discovery.templateDetail.stat.\(stat.kind.rawValue)")
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, VFTP.rpx(64))
        }
    }

    private var officialSeal: some View {
        Label("discovery.templateDetail.publisher.official", systemImage: "checkmark.seal.fill")
            .cyText(.meta, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text)
    }

    @ViewBuilder private func statValueText(_ stat: DiscoveryPlayTemplateDetailPresentation.Stat) -> some View {
        if (stat.kind == .duration || stat.kind == .totalTime), Int(stat.value) != nil {
            Text("discovery.templateDetail.minutes \(stat.value)")
        } else {
            Text(verbatim: stat.value)
        }
    }

    private func statLabelKey(_ kind: DiscoveryPlayTemplateDetailPresentation.StatKind) -> LocalizedStringKey {
        switch kind {
        case .uses: return "discovery.templateDetail.stat.uses"
        case .rating: return "discovery.templateDetail.stat.rating"
        case .duration: return "discovery.templateDetail.stat.duration"
        case .chapters: return "discovery.templateDetail.stat.chapters"
        case .nodes: return "discovery.templateDetail.stat.nodes"
        case .totalTime: return "discovery.templateDetail.stat.totalTime"
        }
    }

    /// MP 规则 (`.xb-rule-card`): one subtle card (padding 24rpx, radius 24rpx), steps 16rpx apart, each a 44rpx numbered
    /// disc + the step in 28rpx secondary text; 更多 / 收起 under the card.
    @ViewBuilder private func playRulesCard(item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        if !parity.ruleSteps.isEmpty {
            let clampsRules = parity.ruleSteps.count > 3
            TemplateXbBlock("discovery.rules", icon: MPAsset.FeatureIcon.interaction) {
                VStack(alignment: .leading, spacing: VFTP.rpx(16)) {
                    ForEach(Array(parity.ruleSteps.enumerated().prefix(clampsRules && !rulesExpanded ? 3 : parity.ruleSteps.count)), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: VFTP.rpx(24)) {
                            Text(verbatim: "\(index + 1)")
                                .cyText(.caption, weight: .bold, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(width: VFTP.rpx(44), height: VFTP.rpx(44))
                                .background(CYDS.Tone.card, in: Circle())
                                .accessibilityHidden(true)
                            Text(verbatim: step)
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("discovery.templateDetail.rule.\(index)")
                    }
                }
                .templateXbCard()
                if clampsRules {
                    Button(rulesExpanded ? "discovery.text.less" : "discovery.text.more") { rulesExpanded.toggle() }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityIdentifier("discovery.templateDetail.rules.more")
                }
            }
        } else {
            textSection("discovery.rules", text: item.ruleInstructions, art: MPAsset.FeatureIcon.interaction)
        }
    }

    /// MP 怎么验证 (`.xb-kv-card`, padding 8rpx 24rpx): key 24rpx secondary left, value 24rpx 600 right, rows 20rpx tall
    /// padding with a hairline between them.
    @ViewBuilder private func playVerificationCard(_ parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        if parity.verificationMethodText != nil || parity.questionText != nil {
            TemplateXbBlock("discovery.templateDetail.howVerified", icon: MPAsset.FeatureIcon.magnifier) {
                VStack(spacing: 0) {
                    if let method = parity.verificationMethodText {
                        verificationRow("discovery.templateDetail.verificationMethod", value: method)
                    }
                    if parity.verificationMethodText != nil, parity.questionText != nil {
                        Divider()
                    }
                    if let question = parity.questionText {
                        verificationRow("discovery.templateDetail.nodeQuestion", value: question)
                    }
                }
                .padding(.vertical, VFTP.rpx(8))
                .padding(.horizontal, VFTP.rpx(24))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(TemplateXbFill.subtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
        }
    }

    private func verificationRow(_ key: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: VFTP.rpx(24)) {
            Text(key)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            Spacer(minLength: 0)
            Text(verbatim: value)
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, VFTP.rpx(20))
        .accessibilityElement(children: .combine)
    }

    /// MP 分类与适用场景 (`.xb-type-item`): 108rpx columns 20rpx apart, a 60rpx 3D icon in an 88rpx subtle disc, the
    /// scene in 22rpx primary text 8rpx below.
    @ViewBuilder private func playScenesCard(_ chips: [String]) -> some View {
        if !chips.isEmpty {
            TemplateXbBlock("discovery.templateDetail.scenes", icon: MPAsset.FeatureIcon.city) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: VFTP.rpx(20)) {
                        ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                            VStack(spacing: VFTP.rpx(8)) {
                                TemplateSceneArt.icon(chip).resizable().scaledToFit()
                                    .frame(width: VFTP.rpx(60), height: VFTP.rpx(60))
                                    .frame(width: VFTP.rpx(88), height: VFTP.rpx(88))
                                    .background(TemplateXbFill.subtle, in: Circle())
                                    .accessibilityHidden(true)
                                Text(verbatim: chip)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(minWidth: VFTP.rpx(108))
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .accessibilityIdentifier("discovery.templateDetail.scenes")
            }
        }
    }

    @ViewBuilder private func playMaterialsCard(item: DiscoveryPlayTemplate, chips: [String]) -> some View {
        if !chips.isEmpty {
            // MP templatedetail.wxml:165-167 `xb-chiprow--inblock`: one `.xb-chip` per material.
            TemplateXbBlock("discovery.templateDetail.materials", icon: MPAsset.FeatureIcon.flashlight) {
                TemplateChipFlow(spacing: VFTP.rpx(16)) {
                    ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                        TemplateXbChip(label: Text(verbatim: chip))
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("discovery.templateDetail.materials")
            }
        } else {
            textSection("discovery.materials", text: item.requiredMaterials, art: MPAsset.FeatureIcon.flashlight)
        }
    }

    /// MP 包含内容 / 节点: the gallery (more than one image) with its caption, else the `.xb-edition-card` (card fill,
    /// radius 24rpx, the cover then the name 28rpx 600 in a 28rpx-padded foot). 「N 个预览」 sits right of the title.
    @ViewBuilder private func playContentsCard(item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        let presentation = DiscoveryPlayTemplatePresentation(item)
        let titleKey: LocalizedStringKey = parity.isTopicTemplate ? "discovery.template.nodes" : "discovery.template.contents"
        let contentsTitle = item.title.isEmpty ? appLocalized("discovery.templateDetail.untitled", locale: locale) : item.title
        let contentsCaption = parity.verificationMethodText ?? item.publisher
        let previewCount: Text? = parity.isTopicTemplate && !presentation.gallerySources.isEmpty
            ? Text("discovery.template.previewCount \(presentation.gallerySources.count)") : nil
        TemplateXbBlock(titleKey, icon: MPAsset.FeatureIcon.explore, note: previewCount, noteIdentifier: "discovery.template.previewCount") {
            if presentation.gallerySources.count > 1 {
                NativeMediaGalleryEntry(sources: presentation.gallerySources, scope: galleryScope,
                                        titleKey: "discovery.template.contents", reader: imageReader)
                if let caption = contentsCaption?.trimmingCharacters(in: .whitespacesAndNewlines), !caption.isEmpty {
                    Text(verbatim: caption)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("discovery.template.contentsCaption")
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    if let cover = presentation.gallerySources.first {
                        NativeMediaGalleryEntry(sources: [cover], scope: galleryScope,
                                                titleKey: "discovery.template.contents", reader: imageReader)
                    }
                    Text(verbatim: contentsTitle)
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, VFTP.rpx(28))
                        .padding(.top, VFTP.rpx(28))
                        .padding(.bottom, VFTP.rpx(32))
                        .accessibilityIdentifier("discovery.template.edition")
                }
                .background(CYDS.Tone.card)
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
        }
    }

    /// MP 创作者说 (`.xb-quote-card`): padding 24rpx, 24rpx gap, a 128rpx image (radius 16rpx) left, the author 24rpx 700
    /// and the story 22rpx secondary right.
    @ViewBuilder private func playCreatorCard(item: DiscoveryPlayTemplate, parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        let presentation = DiscoveryPlayTemplatePresentation(item)
        if presentation.hasStory {
            let creatorName = publisherName(parity, item: item)
            TemplateXbBlock("discovery.template.story", icon: MPAsset.FeatureIcon.bulb) {
                HStack(alignment: .top, spacing: VFTP.rpx(24)) {
                    if let image = presentation.storyImage {
                        NativeMediaImage(raw: image, reader: imageReader, zoomable: false)
                            .frame(width: VFTP.rpx(128), height: VFTP.rpx(128))
                            .background(CYDS.Tone.card)
                            .clipShape(RoundedRectangle(cornerRadius: VFTP.rpx(16), style: .continuous))
                            .accessibilityIdentifier("discovery.template.storyImage")
                    }
                    VStack(alignment: .leading, spacing: VFTP.rpx(8)) {
                        if let creatorName {
                            Text(verbatim: creatorName)
                                .cyText(.meta, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        if let text = presentation.storyText ?? creatorName {
                            Text(verbatim: text)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("discovery.template.storyText")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
                .templateXbCard()
            }
        }
    }

    @ViewBuilder private func playStoryFallbackCard(item: DiscoveryPlayTemplate) -> some View {
        let presentation = DiscoveryPlayTemplatePresentation(item)
        if presentation.hasStory {
            TemplateXbBlock("discovery.template.story", icon: MPAsset.FeatureIcon.bulb) {
                VStack(alignment: .leading, spacing: VFTP.rpx(8)) {
                    if let text = presentation.storyText {
                        Text(verbatim: text)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("discovery.template.storyText")
                    }
                    if presentation.storyImage != nil {
                        Text("discovery.template.storyImageInGallery")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("discovery.template.storyImage")
                    }
                }
                .templateXbCard()
            }
        }
    }

    /// MP 评价 (`.xb-rating-card`): padding 24rpx, 24rpx gap, the score 52rpx 700, five 24rpx stars and the source line
    /// 22rpx secondary.
    @ViewBuilder private func playReviewsCard(_ parity: DiscoveryPlayTemplateDetailPresentation) -> some View {
        if let rating = parity.rating {
            TemplateXbBlock("discovery.templateDetail.reviews", icon: MPAsset.FeatureIcon.star) {
                HStack(spacing: VFTP.rpx(24)) {
                    Text(verbatim: rating)
                        .cyText(.sheetTitle, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                    VStack(alignment: .leading, spacing: VFTP.rpx(8)) {
                        let score = Double(rating.trimmingCharacters(in: .whitespaces)) ?? 0
                        HStack(spacing: VFTP.rpx(8)) {
                            ForEach(1...5, id: \.self) { n in
                                Image(systemName: score >= Double(n) ? "star.fill" : "star")
                                    .cyText(.caption)
                                    .foregroundStyle(CYColor.ratingStar)
                            }
                        }
                        .accessibilityHidden(true)
                        if let count = parity.commentCount, count > 0 {
                            Text("discovery.templateDetail.reviewCount \(count)")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        } else {
                            Text("discovery.templateDetail.reviewSource")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .templateXbCard()
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("discovery.templateDetail.reviews")
            }
        }
    }

    /// MP `.xb-notice-card` (in an `.xb-block`): padding 20rpx 24rpx, radius 24rpx, surface fill; the title 24rpx primary,
    /// the body 22rpx secondary 8rpx below. No icon.
    private var playNoticeCard: some View {
        TemplateXbBlock(nil, icon: nil) {
            VStack(alignment: .leading, spacing: VFTP.rpx(8)) {
                Text("discovery.templateDetail.notice.title")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text)
                Text("discovery.templateDetail.notice.body.mp")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, VFTP.rpx(20))
            .padding(.horizontal, VFTP.rpx(24))
            .background(TemplateXbFill.surface, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("discovery.templateDetail.notice")
        }
    }

    /// MP `ugc-report--block` (templatedetail.wxml:269): a right-aligned 举报 text link (22rpx secondary, 24rpx 32rpx margin)
    /// at the foot of a library template; it opens the shared report sheet (`/api/template/report`).
    private func playReportLink(item: DiscoveryPlayTemplate) -> some View {
        Button {
            reportPresented = UGCReportPresentationTarget(target: .template(id: id, personal: false), subjectTitle: item.title)
        } label: {
            Text("pp7.templateDetail.report")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, VFTP.rpx(24))
        .accessibilityIdentifier("discovery.template.report")
    }

    /// MP 简介 / 剧情 (`.xb-block--lead`, 48rpx below) and the other text blocks: 28rpx secondary text clamped to 5 lines
    /// with 更多 / 收起.
    @ViewBuilder private func textSection(_ title: LocalizedStringKey, text: String?, art: Image? = nil, lead: Bool = false) -> some View {
        if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            TemplateXbBlock(title, icon: art, bottom: lead ? VFTP.rpx(48) : VFTP.rpx(88)) {
                DiscoveryClampedText(text: text, lineLimit: 5)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
    private func reload() async {
        let requested = requestKey
        galleryScope = UUID(); loadedKey = nil
        await detail.load {
            let read = try await reader.discoveryPlayTemplateRead(id: requested.id)
            guard !Task.isCancelled, requested.scope == reader.discoveryPresentationIdentity else { throw CancellationError() }
            let value = read.template
            guard value.id == requested.id else { throw APIError.malformedResponse }
            return read
        }
        guard !Task.isCancelled, requested == requestKey else { return }
        loadedKey = requested
    }
}

/// StateObject's deferred factory creates exactly one coordinator for this pushed visit.
/// Re-rendering a detail must not reopen the adopted draft or replace a pending request.
@MainActor final class DiscoveryTemplateAdoptionOwner: ObservableObject {
    let coordinator: TemplateAuthoringCoordinator
    init(factory: () -> TemplateAuthoringCoordinator) { coordinator = factory() }
}

@MainActor struct DiscoveryTemplateAdoptionDestination: View {
    let sessionRevision: UInt64
    let metadataReader: any DiscoveryReading
    let completion: TemplateAuthoringCompletionContext?
    let isCurrent: () -> Bool
    @StateObject private var owner: DiscoveryTemplateAdoptionOwner
    init(factory: @escaping () -> TemplateAuthoringCoordinator, sessionRevision: UInt64,
         metadataReader: any DiscoveryReading, completion: TemplateAuthoringCompletionContext?,
         isCurrent: @escaping () -> Bool) {
        self.sessionRevision = sessionRevision; self.metadataReader = metadataReader
        self.completion = completion; self.isCurrent = isCurrent
        _owner = StateObject(wrappedValue: DiscoveryTemplateAdoptionOwner(factory: factory))
    }
    var body: some View {
        Group {
            if isCurrent(), completion?.isCurrent() != false {
                if let completion {
                    TemplateAuthoringSaveFlow(coordinator: owner.coordinator, sessionRevision: sessionRevision,
                        metadataReader: metadataReader, imageSelectionApproved: { false }, library: completion.library)
                        .modifier(TemplateAuthoringPublishCompletion(coordinator: owner.coordinator, library: completion.library))
                } else {
                    // A standalone read/fixture caller has no authority to construct an owned shelf.
                    TemplateAuthoringView(coordinator: owner.coordinator, sessionRevision: sessionRevision, metadataReader: metadataReader)
                }
            } else { Text("discovery.templateSessionChanged") }
        }.accessibilityIdentifier("templateAuthor.adoptionFlow")
    }
}

/// Uses only the server's public template projection. Included games are inert previews.
@MainActor
struct DiscoveryTopicTemplatePreview: View {
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.topicTemplateCopiedDestination) private var copiedDestination
    /// Round 4 flow (MP topic-use-flow.js `openDraft`): with no host override the copied draft pushes the topic
    /// editor (`pages/publish/fabu/index?id=&scope=`) through the shared editor destination.
    @Environment(\.topicEditorDestination) private var editorDestination
    /// Summary cards stay on the system text styles. Accessibility sizes stack them instead of squeezing the row.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// a11y-dt r3: node rail column; 150 pt broke node names letter by letter at AX sizes, so it widens (the rail scrolls).
    private var nodeColumnWidth: CGFloat { dynamicTypeSize.isAccessibilitySize ? 260 : 150 }
    @State private var copiedDraft: CopiedTopicDraft?
    @State private var detail: PublicTopicTemplateCoordinator
    @State private var tab: TemplateDetailTab = .details
    @State private var openingExpanded = false
    /// Stop-pill prop art follows Dynamic Type with the caption beside it (MP `cap-card__pill-img`).
    @ScaledMetric(relativeTo: .caption) private var stopMark: CGFloat = 16
    /// The stop index grows with body text. `.label` is a catalog role, not a system text style.
    @ScaledMetric(relativeTo: .body) private var stopIndex: CGFloat = 32
    /// 通关勋章 art grows with the medal name.
    @ScaledMetric(relativeTo: .headline) private var medalArt: CGFloat = 56
    /// R7-PC-A8-2 (MP topic-detail js:281 `previewNode`): a node image opens the full-screen gallery over all node images.
    @State private var nodeGallery: NodeGallerySelection?
    private struct NodeGallerySelection: Identifiable { let id = UUID(); let snapshot: MediaGallerySnapshot }
    /// Caller override. Nil asks the existing parsers: the MP topic-detail path parses back, so the share is its https link.
    var shareURL: URL? = nil
    var scope: String? = nil
    /// MP topic-detail `readonly=1`: 用这个模板 stays visible and answers 当前身份不能编辑模板.
    var readonly = false
    init(coordinator: PublicTopicTemplateCoordinator) { _detail = State(initialValue: coordinator) }
    func readonlyLink(_ value: Bool) -> DiscoveryTopicTemplatePreview { var copy = self; copy.readonly = value; return copy }
    /// MP topic-detail `tab=capabilities` opens on 能力.
    func initialTabLink(_ value: String?) -> DiscoveryTopicTemplatePreview {
        var copy = self
        if value == "capabilities" { copy._tab = State(initialValue: .capabilities) }
        return copy
    }
    /// The parsed topic-detail path is a universal link (MP index.js:317); the copy text is only the fallback for a bad id.
    private func topicShareOffer(_ id: Int) -> (url: URL?, copyText: String?) {
        if let shareURL { return (shareURL, nil) }
        if let url = PublicContentShareLink.topicTemplate(id: id) { return (url, nil) }
        return (nil, PublicContentShareLink.topicTemplateCopyText(id: id))
    }
    var body: some View {
        Group {
            if detail.isInvalidated {
                ContentUnavailableView("discovery.templateSessionChanged", systemImage: "person.crop.circle.badge.exclamationmark",
                                       description: Text("discovery.templateReopen"))
            } else if detail.isLoading {
                // R7-PC-A7-2 (r1 PC-A-7-4): MP skeleton, not a centred spinner.
                CYSkeleton(variant: .detail, label: "discovery.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else if let error = detail.error {
                DiscoveryErrorView(error: error, failureTitle: "discovery.topicTemplate.openFailed", showsBackOnRefusal: true) { Task { await detail.load() } }
            } else if let item = detail.value {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        TemplateDetailFullBleedHeader(
                            tab: $tab,
                            cover: { topicTemplateCoverArtwork(item) },
                            head: {
                                // G8-journey T (MP topic-detail/index.wxml:35-37): name, else 主题模板; author; 官方.
                                TemplateXbHead(
                                    title: (item.name ?? "").isEmpty ? Text("discovery.topicPreview") : Text(verbatim: item.name ?? ""),
                                    publisher: topicAuthor(item),
                                    official: item.isOfficial
                                ) {
                                    topicTemplateCoverArtwork(item)
                                }
                            },
                            actions: {
                                topicPrimaryActionRow(item)
                            }
                        )
                        VStack(alignment: .leading, spacing: CYDS.Space.section) {
                            if tab == .details {
                                topicDetails(item)
                                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                            } else {
                                topicCapabilities(item)
                                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                            }
                        }
                        .padding(.top, CYDS.Space.x2)
                        .padding(.bottom, CYDS.Space.x8)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .cyLiquidCanvas()
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: tab)
                .refreshable { await detail.load() }
                .accessibilityIdentifier("discovery.topicPreview.content")
            } else {
                // P10: the loading words are visible (MP cy-skeleton loading label).
                CYSkeleton(variant: .detail, label: "discovery.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .toolbar {
            if let item = detail.value {
                ToolbarItem(placement: .topBarTrailing) {
                    UGCSafetyMenuButton(
                        presentation: UGCReportPresentationTarget(
                            target: .template(id: item.id, personal: true),
                            subjectTitle: item.name
                        )
                    )
                    .accessibilityIdentifier("discovery.topicTemplate.safetyMenu")
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // Tier 3 (§7): the node photo viewer is a full-screen glass cover (drag down or Close to dismiss).
        .cyFullScreenGlassCover(isPresented: Binding(get: { nodeGallery != nil }, set: { if !$0 { nodeGallery = nil } })) {
            if let selected = nodeGallery {
                NativeMediaGallery(snapshot: selected.snapshot, titleKey: "u10.template.nodes", reader: RetainedPublicImageReader())
                    .id(selected.id)
            }
        }
        .navigationDestination(item: $copiedDraft) { draft in
            if let editorDestination { editorDestination(draft.id, scope) }
        }
        .task { await detail.load() }
        .onDisappear { detail.clear() }
    }
    @ViewBuilder private func topicTemplateCoverArtwork(_ item: PublicTopicTemplateDetail, fallbackIndex: Int = 0) -> some View {
        // MP topic-detail js:169 `art.topicArt(info.name)`: a known topic name shows its bundled cover.
        if let art = TemplateShelfArt.topicCover(item.name) {
            art.resizable().scaledToFill().frame(maxWidth: .infinity, maxHeight: .infinity).clipped().accessibilityHidden(true)
        } else if QuestifyCardArtwork.safeURL(item.imgUrl) != nil {
            DiscoveryArtwork(source: item.imgUrl)
        } else {
            // Crisp bundled photography fallback instead of stretching a low-res category icon.
            let fallbacks: [Image] = [
                MPAsset.BannerCover.routeCityCover,
                MPAsset.BannerCover.feNight,
                MPAsset.BannerCover.feCoffee,
                MPAsset.BannerCover.feCraft
            ]
            Color.clear
                .overlay {
                    fallbacks[abs(fallbackIndex) % fallbacks.count]
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .accessibilityHidden(true)
        }
    }
    @ViewBuilder private func optionalText(_ value: String?) -> some View {
        if let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text(value).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled) }
    }
    /// R8-PC-A8-1, MP topic-detail index.js:182 `author || '创作者'` (PG-012: a missing author never poses as official).
    private func topicAuthor(_ item: PublicTopicTemplateDetail) -> Text {
        if let author = item.author?.trimmingCharacters(in: .whitespacesAndNewlines), !author.isEmpty { return Text(verbatim: author) }
        return Text("discovery.templateDetail.publisher.creator")
    }
    private func nonempty(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
    @ViewBuilder private func topicPrimaryActionRow(_ item: PublicTopicTemplateDetail) -> some View {
        let topicShare = topicShareOffer(item.id)
        let hasShare = topicShare.url != nil || topicShare.copyText != nil
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            TopicTemplateUseSection(
                templateID: item.id,
                scope: scope,
                readOnly: readonly,
                plan: TopicTemplateAdoptionPlan(delivery: item.contentDelivery),
                compact: true
            ) { topicID in
                if let copiedDestination { copiedDestination(topicID) } else { copiedDraft = CopiedTopicDraft(id: topicID) }
            }
            if hasShare {
                TemplateXbShareButton(url: topicShare.url, copyText: topicShare.copyText, label: "u10.template.shareTopic")
            }
        }
    }

    /// 详情: 剧情 (horizontal 3D flip preview cards + expandable chapter cards), stats, 节点 cards, medal, cover credit.
    @ViewBuilder private func topicDetails(_ item: PublicTopicTemplateDetail) -> some View {
        let opening = nonempty(item.description)
        if opening != nil || !item.chapters.isEmpty {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("u10.template.story")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.pageX + CYDS.Space.x1)
                topicStoryFlipRail(item, opening: opening)
                if !item.chapters.isEmpty {
                    VStack(spacing: CYDS.Space.x3) {
                        ForEach(Array(item.chapters.enumerated()), id: \.element.id) { index, chapter in
                            topicChapterExpandableCard(chapter, index: index, item: item)
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
            }
        }
        let free = item.mode == "FREE_EXPLORE"
        let stopCount = item.chapters.reduce(0) { $0 + $1.nodes.count }
        if !free && (!item.chapters.isEmpty || stopCount > 0 || Self.fmtSecMinutes(item.totalTime) > 0) {
            CYGroupedSectionCard {
                statRowLayout {
                    if !item.chapters.isEmpty {
                        topicStat(Text(verbatim: String(item.chapters.count)), label: "discovery.templateDetail.stat.chapters")
                    }
                    if stopCount > 0 {
                        topicStat(Text(verbatim: String(stopCount)), label: "discovery.templateDetail.stat.nodes")
                    }
                    if Self.fmtSecMinutes(item.totalTime) > 0 {
                        topicStat(Text(verbatim: fmtSecText(item.totalTime)), label: "discovery.templateDetail.stat.totalTime")
                    }
                }
            }
        }
        let nodes = item.chapters.flatMap(\.nodes).filter { nonempty($0.imgUrl) != nil }
        if !nodes.isEmpty {
            CYGroupedSectionCard("u10.template.nodes") {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: CYDS.Space.x3) {
                        let gallery = nodes.compactMap { nonempty($0.imgUrl) }.filter { QuestifyCardArtwork.safeURL($0) != nil }
                        ForEach(Array(nodes.enumerated()), id: \.offset) { index, node in
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                let baseCover = DiscoveryArtwork(source: node.imgUrl, height: 150)
                                    .frame(width: nodeColumnWidth, height: 150)
                                let cover = baseCover
                                    .overlay { CYProgressiveBlur(start: 0.55) { baseCover } }
                                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                                if let raw = nonempty(node.imgUrl), let galleryIndex = gallery.firstIndex(of: raw) {
                                    Button { nodeGallery = NodeGallerySelection(snapshot: .init(sources: gallery, selectedIndex: galleryIndex)) } label: { cover }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel(Text("media.destination.openImage"))
                                        .accessibilityValue(Text("carousel.position \(galleryIndex + 1) \(gallery.count)"))
                                        .accessibilityIdentifier("discovery.topicDetail.nodeImage.\(index)")
                                } else {
                                    cover.accessibilityHidden(true)
                                }
                                (nonempty(node.name).map { Text(verbatim: $0) } ?? Text("u10.template.nodeNo \(index + 1)"))
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .cyWrapText()
                                if let teaser = nonempty(node.hookTeaser) {
                                    Text(verbatim: teaser)
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text2)
                                        .cyWrapText()
                                }
                                if index < 8, let reference = nonempty(node.imgUrl), TopicTemplateAdoptionFactory.attributionIsLive {
                                    TopicTemplateNodeCredit(reference: reference)
                                }
                            }
                            .frame(width: nodeColumnWidth, alignment: .leading)
                            .accessibilityElement(children: .contain)
                        }
                    }
                }
            }
            .accessibilityIdentifier("discovery.topicDetail.nodes")
        }
        if let medal = item.finishMedalName {
            CYGroupedSectionCard("u10.template.medal") {
                HStack(spacing: CYDS.Space.x3) {
                    if let medalImage = item.finishMedalImg, QuestifyCardArtwork.safeURL(medalImage) != nil {
                        DiscoveryArtwork(source: medalImage, height: medalArt)
                            .frame(width: medalArt, height: medalArt)
                            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text(verbatim: medal).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                        Text("u10.template.medalHint").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            .accessibilityIdentifier("discovery.topicDetail.medal")
        }
        if TemplateShelfArt.topicCover(item.name) == nil, let coverRef = nonempty(item.imgUrl), TopicTemplateAdoptionFactory.attributionIsLive {
            CYGroupedSectionCard {
                TopicTemplateNodeCredit(reference: coverRef, isCover: true)
            }
            .accessibilityIdentifier("discovery.topicDetail.coverCredit")
        }
    }

    @ViewBuilder private func topicStoryFlipRail(_ item: PublicTopicTemplateDetail, opening: String?) -> some View {
        let stopCount = item.chapters.reduce(0) { $0 + max($1.nodeCount ?? 0, $1.nodes.count) }
        let overviewTitle = nonempty(item.name) ?? appLocalized("discovery.topicPreview", locale: locale)
        let overviewMeta = Self.fmtSecMinutes(item.totalTime) > 0 ? fmtSecText(item.totalTime) : nil
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x3) {
                if let opening {
                    topicStoryFlipCard(
                        title: overviewTitle,
                        subtitle: overviewMeta,
                        backBody: opening,
                        foot: stopCount > 0 ? "\(item.chapters.count) · \(stopCount)" : nil,
                        artwork: { topicTemplateCoverArtwork(item) }
                    )
                    .accessibilityIdentifier("discovery.topicDetail.opening")
                }
                ForEach(Array(item.chapters.enumerated()), id: \.element.id) { index, chapter in
                    let title = nonempty(chapter.name) ?? appLocalized("u10.template.nodeNo \(index + 1)", locale: locale)
                    let teaser = nonempty(chapter.description)
                        ?? chapter.nodes.compactMap { nonempty($0.hookTeaser) }.first
                        ?? opening
                        ?? title
                    let nodeImg = chapter.nodes.compactMap { nonempty($0.imgUrl) }.first
                    let count = max(chapter.nodeCount ?? 0, chapter.nodes.count)
                    topicStoryFlipCard(
                        title: title,
                        subtitle: count > 0 ? appLocalized("\(count) 站", locale: locale) : nil,
                        backBody: teaser,
                        foot: chapter.nodes.compactMap { nonempty($0.name) }.first,
                        artwork: {
                            if let nodeImg, QuestifyCardArtwork.safeURL(nodeImg) != nil {
                                DiscoveryArtwork(source: nodeImg)
                            } else {
                                topicTemplateCoverArtwork(item, fallbackIndex: index + 1)
                            }
                        }
                    )
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .scrollClipDisabled()
    }

    private func topicStoryFlipCard<Art: View>(
        title: String,
        subtitle: String?,
        backBody: String,
        foot: String?,
        @ViewBuilder artwork: @escaping () -> Art
    ) -> some View {
        CY3DFlipCard(width: 236, height: 280) {
            ZStack(alignment: .bottomLeading) {
                artwork()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                CYProgressiveBlur(start: 0.42) { artwork() }
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                    if let subtitle, !subtitle.isEmpty {
                        Text(verbatim: subtitle)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text.opacity(0.82))
                            .lineLimit(1)
                    }
                }
                .padding(CYDS.Space.x4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(CYDS.Space.x2)
                    .cyGlass(in: Circle())
                    .padding(CYDS.Space.x3)
                    .accessibilityHidden(true)
            }
        } back: {
            ZStack(alignment: .topTrailing) {
                CYDS.Tone.card
                CYAmbientGlow(color: CYDS.Tone.link, radius: 140, opacity: 0.18)
                    .frame(width: 180, height: 180)
                    .offset(x: 40, y: -40)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text(verbatim: title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                    Text(verbatim: backBody)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if let foot, !foot.isEmpty {
                        Text(verbatim: foot)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .lineLimit(1)
                    }
                }
                .padding(CYDS.Space.x4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    private func topicChapterExpandableCard(
        _ chapter: PublicTemplateChapter,
        index: Int,
        item: PublicTopicTemplateDetail
    ) -> some View {
        let title = nonempty(chapter.name) ?? appLocalized("u10.template.nodeNo \(index + 1)", locale: locale)
        let firstTeaser = nonempty(chapter.description) ?? chapter.nodes.compactMap { nonempty($0.hookTeaser) }.first
        let nodeCount = max(chapter.nodeCount ?? 0, chapter.nodes.count)
        let badge = nodeCount > 0 ? appLocalized("\(nodeCount) 站", locale: locale) : nil
        let nodeImg = chapter.nodes.compactMap { nonempty($0.imgUrl) }.first
        return CYExpandableNodeCard(
            index: index + 1,
            title: title,
            subtitle: firstTeaser,
            badge: badge,
            initiallyExpanded: index == 0 && item.chapters.count == 1
        ) {
            if let nodeImg, QuestifyCardArtwork.safeURL(nodeImg) != nil {
                DiscoveryArtwork(source: nodeImg, height: 72)
            } else {
                topicTemplateCoverArtwork(item, fallbackIndex: index + 1)
            }
        } expandedContent: {
            if let text = nonempty(chapter.description) {
                Text(verbatim: text)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(chapter.nodes.enumerated()), id: \.offset) { nIdx, node in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: nonempty(node.name) ?? appLocalized("u10.template.nodeNo \(nIdx + 1)", locale: locale))
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                    if let teaser = nonempty(node.hookTeaser) {
                        Text(verbatim: teaser)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .accessibilityIdentifier("discovery.topicDetail.chapter.\(index)")
    }
    /// G8-journey T: MP topic-detail `fmtSec` (index.js:17-24) text — 「N 分钟」, 「N 小时M 分」 or 「N 小时」 from rounded
    /// minutes (the topic page's 「N时M分」 rule is a different page). Empty under half a minute.
    private func fmtSecText(_ seconds: Int?) -> String {
        let copy = TopicTemplatePreviewData.durationCopy(seconds ?? 0)
        guard !copy.key.isEmpty else { return "" }
        let format = appLocalized(String.LocalizationValue(copy.key), locale: locale)
        return String(format: format, locale: locale, arguments: copy.arguments.map { $0 as CVarArg })
    }
    /// MP `fmtSec`: `Math.round(seconds / 60)`. `0` is `''` and is not drawn.
    private static func fmtSecMinutes(_ seconds: Int?) -> Int {
        Int((Double(max(0, seconds ?? 0)) / 60).rounded())
    }
    /// Stat cards side by side; stacked at accessibility sizes so numbers and labels never squeeze (same as 能力).
    private var statRowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .top))
    }
    private func topicStat<V: View>(_ value: V, label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            value.font(.headline).monospacedDigit().foregroundStyle(.primary)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
    /// `buildSummary` facts, in source order. A missing list or a 0-minute duration stays out.
    @ViewBuilder private func summaryFacts(
        _ item: PublicTopicTemplateDetail, free: Bool, showChapters: Bool, chapters: Int, stops: [NumberedStop]
    ) -> some View {
        if free {
            topicStat(Text("u10.template.summary.free"), label: "projectEdit.mode")
                .accessibilityIdentifier("discovery.topicDetail.summary.mode")
        } else {
            topicStat(Text("u10.template.summary.city"), label: "projectEdit.mode")
                .accessibilityIdentifier("discovery.topicDetail.summary.mode")
        }
        if free {
            topicStat(Text("u10.template.summary.multiDay"), label: "activityPublishing.review.time")
                .accessibilityIdentifier("discovery.topicDetail.summary.time")
        }
        if showChapters {
            topicStat(Text(verbatim: String(chapters)), label: "discovery.templateDetail.stat.chapters")
                .accessibilityIdentifier("discovery.topicDetail.summary.chapters")
        }
        if !stops.isEmpty {
            topicStat(Text(verbatim: String(stops.count)), label: "discovery.publicStations")
                .accessibilityIdentifier("discovery.topicDetail.summary.stops")
        }
        if item.games.count > 0 {
            topicStat(Text(verbatim: String(item.games.count)), label: "discovery.templateDetail.stat.games")
                .accessibilityIdentifier("discovery.topicDetail.summary.games")
        }
        if Self.fmtSecMinutes(item.totalTime) > 0 {
            topicStat(Text(verbatim: fmtSecText(item.totalTime)), label: "discovery.templateDetail.stat.totalTime")
                .accessibilityIdentifier("discovery.topicDetail.summary.totalTime")
        }
    }
    /// 能力: MP `buildSummary` (topic-detail index.js) — 模式 / 时间 / 章节 / 站点 / 玩法 / 总时长, then each stop.
    /// A missing fact is left off the row. 时间 is only 可以跨天 on free exploration. Chapter count is
    /// omitted when free exploration already counts one stop per chapter. 总时长 follows `fmtSec`: a rounded
    /// minute count of 0 is not a card, and a positive count keeps the existing duration text. No 里程 card.
    @ViewBuilder private func topicCapabilities(_ item: PublicTopicTemplateDetail) -> some View {
        let free = item.mode == "FREE_EXPLORE"
        let stops = Self.numberedStops(item.chapters, freeExplore: free)
        let chapters = item.chapters.count
        let showChapters = chapters > 0 && !(free && chapters == stops.count)
        CYGroupedSectionCard {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        summaryFacts(item, free: free, showChapters: showChapters, chapters: chapters, stops: stops)
                    }
                } else {
                    HStack(alignment: .top, spacing: CYDS.Space.x2) {
                        summaryFacts(item, free: free, showChapters: showChapters, chapters: chapters, stops: stops)
                    }
                }
            }
            .accessibilityIdentifier("discovery.topicDetail.stats")
            if stops.isEmpty {
                ContentUnavailableView {
                    Label("template.cap.emptyState", systemImage: "map")
                        .accessibilityIdentifier("template.cap.empty")
                }
            }
            let flatFree = free && item.chapters.allSatisfy { $0.nodes.isEmpty }
            let singleUnnamed = item.chapters.count == 1 && nonempty(item.chapters[0].name) == nil
            if !stops.isEmpty && !flatFree && !singleUnnamed {
                ForEach(Array(item.chapters.enumerated()), id: \.element.id) { index, chapter in
                    let groupStops = stops.filter { $0.chapterID == chapter.id }
                    if !groupStops.isEmpty {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                                if !(chapter.name ?? "").hasPrefix(TemplateShelfCardCopy.selfOrdinalPrefix) {
                                    Text(verbatim: String(index + 1)).monospacedDigit()
                                }
                                Text(verbatim: chapter.name ?? "")
                            }
                            .cyText(.label, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isHeader)
                            ForEach(groupStops, id: \.number) { stopRow($0) }
                        }
                    }
                }
            } else {
                ForEach(stops, id: \.number) { stopRow($0) }
            }
        }
        // R7-PC-A8-4 (r1 PC-A-8-4): MP 采用条件 sits under 能力, after the stops.
        let conditionRows = TopicTemplateAdoptionConditions.rows(
            item.contentDelivery,
            canViewEvidence: item.viewerIsPublisher || (scope == "MERCHANT" && item.viewerIsMerchant)
        )
        if !conditionRows.isEmpty {
            CYGroupedSectionCard("u02.template.adoptionConditions") {
                ForEach(conditionRows) { row in
                    LabeledContent {
                        Text(row.value)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    } label: {
                        Text(row.label)
                    }
                    .cyText(.bodyCompact)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("topicTemplate.condition.\(row.key)")
                }
            }
            .accessibilityIdentifier("topicTemplate.adoptionConditions")
        }
    }
    /// R7-PC-A8-1b: MP `cap-card` (topic-detail index.wxml:131-140, index.js `buildStopGroups`).
    /// The play pill is shelf art or the play symbol plus `gameTitle` (else `game`). Minutes are `约 N 分钟`.
    private func stopRow(_ stop: NumberedStop) -> some View {
        HStack(alignment: .top, spacing: CYSpacing.md) {
            Image(systemName: stop.number <= 50 ? "\(stop.number).circle.fill" : "circle.fill")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: stopIndex)
                .accessibilityLabel(Text(verbatim: String(stop.number)))
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                // MP `n.name || '第 ' + no + ' 站'`: a blank stop still names its place in the route.
                (stop.name.map { Text(verbatim: $0) } ?? Text("u10.template.stopNo \(stop.number)"))
                    .font(.body)
                    .cyWrapText()
                if let game = stop.game {
                    HStack(spacing: CYSpacing.xxs) {
                        if let art = TemplateShelfArt.gameProp(game) {
                            art.resizable().scaledToFit()
                                .frame(width: stopMark, height: stopMark)
                                .accessibilityHidden(true)
                        } else {
                            Image(systemName: "play")
                                .imageScale(.small)
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        Text(verbatim: game).font(.caption).foregroundStyle(.secondary).cyWrapText()
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("discovery.topicDetail.stop.\(stop.number).game")
                }
                // G8-journey T (MP topic-detail/index.wxml:134-138): the pill is `gameTitle` only; no interaction-type line.
                if let teaser = stop.hookTeaser {
                    Text(verbatim: teaser).font(.subheadline).foregroundStyle(.secondary)
                }
                if let minutes = stop.duration {
                    HStack(spacing: CYSpacing.xxs) {
                        Image(systemName: "clock")
                            .imageScale(.small)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text("topic.chapterCard.minutes \(minutes)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .accessibilityIdentifier("discovery.topicDetail.stop.\(stop.number).duration")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("discovery.topicDetail.stop.\(stop.number)")
    }
    private struct NumberedStop {
        let number: Int
        let chapterID: Int
        let name: String?
        let interactionType: String?
        let hookTeaser: String?
        let game: String?
        let duration: Int?
    }
    private static func numberedStops(_ chapters: [PublicTemplateChapter], freeExplore: Bool = false) -> [NumberedStop] {
        func clean(_ value: String?) -> String? {
            guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
            return trimmed
        }
        var out: [NumberedStop] = []
        for chapter in chapters {
            if chapter.nodes.isEmpty, freeExplore {
                out.append(.init(number: out.count + 1, chapterID: chapter.id, name: clean(chapter.name),
                                 interactionType: nil, hookTeaser: clean(chapter.description), game: nil, duration: nil))
                continue
            }
            for node in chapter.nodes {
                out.append(.init(number: out.count + 1, chapterID: chapter.id, name: clean(node.name),
                                 interactionType: clean(node.interactionType), hookTeaser: clean(node.hookTeaser),
                                 game: clean(node.game), duration: node.duration))
            }
        }
        return out
    }
}

/// Long template text: 4 lines with 更多, full text with 收起. Short text shows no control.
struct DiscoveryClampedText: View {
    let text: String
    var lineLimit = 4
    var moreKey: LocalizedStringKey = "discovery.text.more"
    var lessKey: LocalizedStringKey = "discovery.text.less"
    @State private var expanded = false
    @State private var fullHeight: CGFloat = 0
    @State private var clampedHeight: CGFloat = 0
    /// MP `checkTextOverflow` / `_measureOpening`: the toggle shows only when the text really runs past the clamp
    /// (measured at the current width and text size), never from a character count.
    private var isLong: Bool { fullHeight > clampedHeight + 1 }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text(text).font(.body).textSelection(.enabled)
                .lineLimit(expanded ? nil : lineLimit)
                .fixedSize(horizontal: false, vertical: true)
                .background(alignment: .topLeading) { measurement }
            if isLong {
                Button(expanded ? lessKey : moreKey) { expanded.toggle() }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("discovery.clampedText.toggle")
            }
        }
    }
    /// Two hidden copies at the same width: clamped and full. Background content never changes the layout.
    private var measurement: some View {
        ZStack(alignment: .topLeading) {
            Text(text).font(.body).lineLimit(lineLimit).fixedSize(horizontal: false, vertical: true)
                .background(GeometryReader { proxy in
                    Color.clear
                        .onAppear { clampedHeight = proxy.size.height }
                        .onChange(of: proxy.size.height) { _, height in clampedHeight = height }
                })
            Text(text).font(.body).fixedSize(horizontal: false, vertical: true)
                .background(GeometryReader { proxy in
                    Color.clear
                        .onAppear { fullHeight = proxy.size.height }
                        .onChange(of: proxy.size.height) { _, height in fullHeight = height }
                })
        }
        .hidden()
        .accessibilityHidden(true)
    }
}

/// Flow gap PC-A-7-2 (MP `pages/templatedetail/topic-preview/index`): the card deck over the same public read.
/// 查看详情 pushes the topic-template detail. 用这个模板 stays visible: readonly answers 当前身份不能编辑模板,
/// and a gated writer answers 暂未开放. It does not turn the write on.
@MainActor
struct DiscoveryTopicTemplateDeckHost: View {
    @State private var detail: PublicTopicTemplateCoordinator
    @State private var showsDetail = false
    /// Round 4 flow (MP topic-preview js:216 `useTemplate` → topic-use-flow `adopt`): 用这个模板 copies the template
    /// here and pushes the copied draft into the topic editor; it no longer detours through the detail page.
    @StateObject private var useModel: TopicTemplateUseModel
    @State private var copiedDraft: CopiedTopicDraft?
    @Environment(\.topicTemplateCopiedDestination) private var copiedDestination
    @Environment(\.topicEditorDestination) private var editorDestination
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.rootSignIn) private var rootSignIn
    @QuestifyReduceMotion private var reduceMotion
    let readonly: Bool
    let scope: String?
    let makeDetail: () -> PublicTopicTemplateCoordinator
    init(coordinator: PublicTopicTemplateCoordinator, readonly: Bool, scope: String? = nil,
         makeDetail: @escaping () -> PublicTopicTemplateCoordinator) {
        _detail = State(initialValue: coordinator)
        _useModel = StateObject(wrappedValue: TopicTemplateUseModel(writer: TopicTemplateUseFactory.makeUser(), readOnly: readonly))
        self.readonly = readonly
        self.scope = scope
        self.makeDetail = makeDetail
    }
    private func adopt(_ item: PublicTopicTemplateDetail) {
        let copy: @MainActor () -> Void = {
            _ = Task {
                await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineWriteSession.session,
                    routes: ["/api/template/topic-template/use"]
                ) {
                    await useModel.use(id: item.id, scope: scope, plan: TopicTemplateAdoptionPlan(delivery: item.contentDelivery))
                }
            }
        }
        if rootSignIn.isAvailable { rootSignIn(then: copy) } else { copy() }
    }
    /// Toast-equivalent line for a refused / unconfirmed copy (MP toasts 使用模板失败 / 网络错误，请重试).
    private var useFailureMessage: String? {
        switch useModel.state {
        case .failed, .unknown, .unavailable, .readOnly: return TopicTemplateUseModel.message(for: useModel.state)
        default: return nil
        }
    }
    /// The MP deck reads the raw template JSON; the app re-projects the allowlisted public fields it already decoded.
    static func previewData(_ item: PublicTopicTemplateDetail, readonly: Bool) -> TopicTemplatePreviewData {
        var object: [String: PlayWireValue] = [:]
        if let name = item.name { object["name"] = .string(name) }
        if let cover = item.imgUrl { object["imgUrl"] = .string(cover) }
        if let description = item.description { object["description"] = .string(description) }
        if let total = item.totalTime { object["totalTime"] = .integer(Int64(total)) }
        if let medal = item.finishMedalName { object["finishMedalName"] = .string(medal) }
        if let productType = item.productType { object["productType"] = .integer(Int64(productType)) }
        object["games"] = .array(item.games.map { game in
            var g: [String: PlayWireValue] = ["title": .string(game.title ?? "")]
            if let duration = game.duration { g["duration"] = .integer(Int64(duration)) }
            return .object(g)
        })
        object["chapters"] = .array(item.chapters.map { chapter in
            var c: [String: PlayWireValue] = ["nodeCount": .integer(Int64(chapter.nodeCount ?? chapter.nodes.count))]
            if let name = chapter.name { c["name"] = .string(name) }
            return .object(c)
        })
        return TopicTemplatePreviewData.fromWire(.object(object), templateID: item.id,
                                                 // MP topic-use-flow.js:81: readonly keeps 用这个模板 and answers 当前身份不能编辑模板.
                                                 // The write gate is a separate answer (暂未开放) and must not hide the button.
                                                 isReadonly: readonly)
    }
    /// MP topic-preview/intro.js `buildIntro`: only chapters with a name, in order, each with its guide.
    static func introChapters(_ item: PublicTopicTemplateDetail) -> [TopicTemplateIntroChapter] {
        item.chapters.compactMap { chapter in
            let name = (chapter.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            // MP intro.js `guide`: the description first; when it has nothing after the puzzle cut, the first text block.
            var guide = TopicTemplateIntroChapter.guide(chapter.description)
            if guide.isEmpty {
                guide = chapter.textBlocks.lazy.map { TopicTemplateIntroChapter.guide($0) }.first { !$0.isEmpty } ?? ""
            }
            return TopicTemplateIntroChapter(id: String(chapter.id), name: name, guide: guide)
        }
    }
    var body: some View {
        Group {
            if detail.isInvalidated {
                ContentUnavailableView("discovery.templateSessionChanged", systemImage: "person.crop.circle.badge.exclamationmark",
                                       description: Text("discovery.templateReopen"))
            } else if let error = detail.error, detail.value == nil {
                // G8-journey T (MP topic-preview/index.js:116,138): the preview's own failure line is 主题模板加载失败.
                DiscoveryErrorView(error: error, failureTitle: "discovery.topicsFailed", showsBackOnRefusal: true) { Task { await detail.load() } }
            } else if let item = detail.value {
                TopicTemplateDeckPreviewView(preview: Self.previewData(item, readonly: readonly),
                                             onViewDetail: { showsDetail = true },
                                             onUseTemplate: { adopt(item) },
                                             introChapters: Self.introChapters(item))
                    .accessibilityIdentifier("discovery.topicPreview.deck")
                    .disabled(useModel.state == .using)
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    .safeAreaInset(edge: .bottom) {
                        if let message = useFailureMessage {
                            Label(message, systemImage: "exclamationmark.circle")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.bar)
                                .accessibilityIdentifier("discovery.topicPreview.useMessage")
                        }
                    }
            } else {
                // MP skeleton, not a centred spinner (R7-PC-A7-2); MP status 正在加载主题模板 (topic-preview/index.wxml:7).
                // P10: the words are visible, not only spoken.
                CYSkeleton(variant: .detail, label: "discovery.topicPreview.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: detail.value == nil)
        .navigationDestination(isPresented: $showsDetail) {
            DiscoveryTopicTemplatePreview(coordinator: makeDetail()).readonlyLink(readonly).scopedForAdoption(scope)
        }
        .navigationDestination(item: $copiedDraft) { draft in
            if let editorDestination { editorDestination(draft.id, scope) }
        }
        .onChange(of: useModel.openRequest) { _, request in
            guard let request else { return }
            if let copiedDestination { copiedDestination(request.topicId) } else { copiedDraft = CopiedTopicDraft(id: request.topicId) }
        }
        .task { if detail.value == nil { await detail.load() } }
    }
}

/// A server-confirmed topic draft copied from a template; pushes the topic editor (MP `pages/publish/fabu/index?id=`).
struct CopiedTopicDraft: Identifiable, Hashable { let id: Int }

extension DiscoveryTopicTemplatePreview {
    /// Carries the MP `scope` query into the adoption write and the editor push.
    func scopedForAdoption(_ scope: String?) -> DiscoveryTopicTemplatePreview {
        var copy = self
        copy.scope = scope
        return copy
    }
}

/// MP templatedetail.wxml:135-138 `xb-chiprow`: 「难度 {x}」 and the players text as chips; the duration is only in the
/// stat cards (L06-158).
struct DiscoveryTemplateDifficultyChips: View {
    let item: DiscoveryPlayTemplate
    /// vf 12-11: the play detail draws the MP `.xb-chiprow` itself (no card: 40rpx sides, 88rpx below, 16rpx gap,
    /// `.xb-chip` pills without icons). Other hosts keep the grouped card.
    var xbRow = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Two chips in a row; a column at accessibility sizes so a long players text is not pushed off screen.
    private var chipLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(spacing: CYDS.Space.x2))
    }
    var body: some View {
        let difficulty = item.difficulty?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let players = item.playersText ?? ""
        if xbRow, !difficulty.isEmpty || !players.isEmpty {
            TemplateChipFlow(spacing: VFTP.rpx(16)) {
                if !difficulty.isEmpty {
                    TemplateXbChip(label: Text("discovery.templateDetail.difficultyChip \(difficulty)"))
                }
                if !players.isEmpty {
                    TemplateXbChip(label: Text(verbatim: players))
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("discovery.templateDetail.chips")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VFTP.rpx(40))
            .padding(.bottom, VFTP.rpx(88))
        } else if !difficulty.isEmpty || !players.isEmpty {
            CYGroupedSectionCard {
                chipLayout {
                    if !difficulty.isEmpty {
                        Label {
                            Text("discovery.templateDetail.difficultyChip \(difficulty)")
                        } icon: {
                            Image(systemName: "gauge.with.needle")
                        }
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x2)
                        .background(CYDS.Tone.raised, in: Capsule())
                    }
                    if !players.isEmpty {
                        Label {
                            Text(verbatim: players)
                        } icon: {
                            Image(systemName: "person.2")
                        }
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x2)
                        .background(CYDS.Tone.raised, in: Capsule())
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("discovery.templateDetail.chips")
            }
        }
    }
}

/// MP `.xb-bg` + `.xb-bg-mask`: the cover full bleed behind the head, blurred 72rpx and saturated 1.35, melting into
/// the flat page colour by 44% of the screen (no extra glow). Over it: `.xb-head` (32rpx top, 48rpx bottom), the `.xb-cta`
/// row (64rpx below) and the left-aligned 详情 / 能力 tabs (`.xb-tabs-wrap`, 56rpx below).
private struct TemplateDetailFullBleedHeader<Cover: View, Head: View, Actions: View>: View {
    @Binding var tab: TemplateDetailTab
    @ViewBuilder let cover: () -> Cover
    @ViewBuilder let head: () -> Head
    @ViewBuilder let actions: () -> Actions
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CYFullBleedHero(height: 360, blurStart: 0.18) {
                cover()
                    .blur(radius: reduceTransparency ? 0 : VFTP.rpx(72))
                    .saturation(1.35)
                    .scaleEffect(1.24)
            } caption: {
                EmptyView()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()

            VStack(alignment: .leading, spacing: 0) {
                head()
                    .padding(.top, VFTP.rpx(32))
                    .padding(.bottom, VFTP.rpx(48))
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    actions()
                }
                .padding(.bottom, VFTP.rpx(64))
                CYTextTabBar(
                    TemplateDetailTab.allCases.map { CYTabBarItem($0, $0.title) },
                    selection: $tab
                )
                .accessibilityIdentifier("template.xb.tabs")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, 92)
            .padding(.bottom, VFTP.rpx(56))
        }
    }
}

/// MP templatedetail surfaces: `--cy-color-bg-surface` (notice, 能力 card) and `--cy-color-bg-surface-subtle` (stat /
/// rule / kv / quote / rating cards, chips, scene discs) — white at .04 / .08 over the black page gives the same greys.
private enum TemplateXbFill {
    static var surface: Color { CYDS.Tone.text.opacity(0.04) }
    static var subtle: Color { CYDS.Tone.text.opacity(0.08) }
}

/// MP `.xb-block` (padding 0 32rpx 88rpx) with its `.xb-section-title`: a 40rpx 3D icon, 12rpx gap, 32rpx 700 title,
/// 24rpx above the content; `note` is the right-aligned `.xb-section-note` (22rpx 500 secondary).
private struct TemplateXbBlock<Content: View>: View {
    private let title: LocalizedStringKey?
    private let icon: Image?
    private let bottom: CGFloat
    private let note: Text?
    private let noteIdentifier: String?
    private let content: Content

    init(_ title: LocalizedStringKey?, icon: Image?, bottom: CGFloat = VFTP.rpx(88), note: Text? = nil,
         noteIdentifier: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.bottom = bottom
        self.note = note
        self.noteIdentifier = noteIdentifier
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                HStack(alignment: .center, spacing: VFTP.rpx(12)) {
                    if let icon {
                        icon.resizable().scaledToFit()
                            .frame(width: VFTP.rpx(40), height: VFTP.rpx(40))
                            .accessibilityHidden(true)
                    }
                    Text(title)
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if let note {
                        note
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier(noteIdentifier ?? "")
                    }
                }
                .padding(.bottom, VFTP.rpx(24))
            }
            VStack(alignment: .leading, spacing: VFTP.rpx(20)) {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.bottom, bottom)
    }
}

/// MP `.xb-chip`: 56rpx tall pill, padding 8rpx 20rpx, subtle fill, 22rpx primary text.
private struct TemplateXbChip: View {
    let label: Text
    var body: some View {
        label
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, VFTP.rpx(20))
            .padding(.vertical, VFTP.rpx(8))
            .frame(minHeight: VFTP.rpx(56))
            .background(TemplateXbFill.subtle, in: Capsule())
    }
}

private extension View {
    /// MP `.xb-rule-card` / `.xb-quote-card` / `.xb-rating-card`: padding 24rpx, radius 24rpx, subtle fill.
    func templateXbCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(VFTP.rpx(24))
            .background(TemplateXbFill.subtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }
}
