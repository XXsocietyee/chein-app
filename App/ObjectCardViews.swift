import SwiftUI
import ImageIO

private struct ObjectCardMediaEnvironmentKey: EnvironmentKey {
    static let defaultValue: (any ObjectCardImageLoading)? = nil
}
extension EnvironmentValues {
    var objectCardMedia: (any ObjectCardImageLoading)? {
        get { self[ObjectCardMediaEnvironmentKey.self] }
        set { self[ObjectCardMediaEnvironmentKey.self] = newValue }
    }
}

/// Host must observe the session revision and mount this destination with .id(reader.scope).
/// Reads the injected media loader or falls back to the environment `objectCardMedia` loader.
@MainActor struct ObjectCardsView: View {
    let reader: any ObjectCardReading
    var media: (any ObjectCardImageLoading)? = nil
    @State private var model = ObjectCardCollectionModel()
    @Environment(\.objectCardMedia) private var envMedia
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    /// OCARDS-2: card opened from the pile or the grid (offset into the loaded collection, with the scope it was tapped in).
    /// Grid cells are plain buttons, not `NavigationLink`s: inside a List row the system draws a disclosure chevron next to
    /// every link, which put stray chevrons between the grid's cards.
    @State private var pileSelection: PileSelection?
    private struct PileSelection: Hashable, Identifiable { let id = UUID(); let offset: Int; let scope: UUID; var fromGrid = false }
    /// pp11 (MP wxml:45-52 cy-sheet 分类): the 筛选 chip opens the three-column category sheet.
    @State private var categoriesOpen = false
    private var scope: UUID { reader.scope }
    private var effectiveMedia: (any ObjectCardImageLoading)? { media ?? envMedia }
    /// pp11: MP cy-sheet `show="{{!!active}}"` — the card opens as a sheet over the pile, not a pushed page.
    private var detailPresented: Binding<Bool> {
        Binding(get: { pileSelection != nil }, set: { if !$0 { pileSelection = nil } })
    }
    /// OCARDS-3b / pp11: the 筛选 chip (MP subpackageP3/object-cards/index/index.wxml:14-16) shows the current category's
    /// MP icon and name and opens the 分类 sheet (wxml:45-52; `CAT_ICON` index.js:18-22).
    @ToolbarContentBuilder private var categoryToolbar: some ToolbarContent {
        if reader.isAuthenticated && reader.isConfigured {
            ToolbarItem(placement: .topBarTrailing) {
                Button { categoriesOpen = true } label: {
                    Label {
                        Text(LocalizedStringKey(model.category.localizationKey))
                    } icon: {
                        model.category.mpIcon.resizable().scaledToFit().frame(width: 24, height: 24)
                    }
                    .labelStyle(.titleAndIcon)
                }
                .disabled(model.loading)
                .accessibilityLabel(Text("objects.category"))
                .accessibilityValue(Text(LocalizedStringKey(model.category.localizationKey)))
                .accessibilityIdentifier("objects.filter")
            }
        }
    }
    var body: some View {
        List {
            // OCARDS-4 (signed-out part): 去登录 like the MP access gate (mp-states r3: the sign-in sheet over this page).
            if !reader.isAuthenticated {
                let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch)
                CYEmptyState(systemImage: "person.crop.circle", "objectCards.signIn",  // MP 登录后查看自己的册子
                             // G8-C: MP object-cards wxml:27 cta 去登录.
                             actionTitle: signIn == nil ? nil : "action.goSignIn", actionIdentifier: "objects.signIn",
                             action: signIn)
            }
            else if !reader.isConfigured { CYEmptyState(systemImage: "rectangle.stack", "objects.disabled") }
            else {
                Section {
                    // pp11 (MP object-cards wxml:27-33): one state at a time — 当前身份不能查看, then 藏品册无法打开 (a
                    // load-failure cy-error with no retry button; pull to refresh still reads again), then the card
                    // skeleton only while nothing is on screen (`loading && !cardCount`), then the empty copy below.
                    if model.failed, model.access == .denied {
                        CYEmptyState(systemImage: "lock", "objectCards.denied", messageIdentifier: "objects.denied")
                    } else if model.failed, model.collection == nil {
                        CYEmptyState(systemImage: "exclamationmark.triangle", "objectCards.openFailed", messageIdentifier: "objects.failed")
                    } else if model.loading, model.collection?.cards.isEmpty ?? true {
                        // k60 #44 (P42): the page's own card skeleton; the words are the VoiceOver label.
                        CYSkeleton(variant: .card, label: "objectCards.loading")
                            .accessibilityIdentifier("objectCards.loading").listRowBackground(Color.clear)
                    } else if model.failed {
                        // G1-collect: MP `_failed` — a failed category switch keeps the pile and the old category and
                        // says 这一类没读到，再点一次试试 (MP toast); no page-level error.
                        Text("objects.filterFailed")
                            .cyText(.label, weight: .regular)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("objects.failed")
                            .listRowBackground(Color.clear)
                    }
                }
                if model.loadedScope == scope, let collection = model.collection {
                    Section {
                        // OCARDS-6: the MP shows no total row; the count is implicit in the pile.
                        if collection.cards.isEmpty, !model.loading {
                            ObjectCardsEmptyTitle(isAllCategories: model.category == .all)
                                .accessibilityIdentifier("objects.empty")
                        }
                    }
                    if !collection.cards.isEmpty, !reduceMotion, !voiceOverEnabled {
                        // OCARDS-2: the MP heap of the latest 40; the grid below stays for VoiceOver and Reduce Motion.
                        Section {
                            ObjectCardPileView(cards: collection.cards) { offset in
                                let picked = PileSelection(offset: offset, scope: model.loadedScope ?? scope)
                                // The flown card's glass cover is still leaving; present the detail sheet once it is gone
                                // (a card with no image opens at once, nothing is leaving then).
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(400))
                                    if picked.scope == reader.scope { pileSelection = picked }
                                }
                            }
                            .environment(\.objectCardMedia, effectiveMedia)
                            .listRowBackground(Color.clear).listRowSeparator(.hidden)
                        }
                    } else if !collection.cards.isEmpty {
                        Section {
                            // Collection grid (one grid for every collection). Duplicate source rows keep their offset identity.
                            LazyVGrid(columns: CYCollectionGrid.columns(accessibility: dynamicTypeSize.isAccessibilitySize), alignment: .leading, spacing: CYCollectionGrid.spacing) {
                                ForEach(Array(collection.cards.enumerated()), id: \.offset) { offset, card in
                                    let capturedScope = model.loadedScope ?? scope
                                    Button {
                                        pileSelection = .init(offset: offset, scope: capturedScope, fromGrid: true)
                                    } label: {
                                        ObjectCardTile(card: card, media: effectiveMedia, expectedScope: capturedScope, currentScope: { reader.scope })
                                    }.buttonStyle(.cyPressable)
                                        .accessibilityIdentifier("objects.card.\(card.id)")
                                }
                            }
                            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
                        }
                    }
                }
            }
        }.cyGroupedSurface()
        .cyAlbumChildTitle("objects.title")
        .toolbar { categoryToolbar }
        .themeDomain(.player).cyPlainPlayer().privacySensitive()
        .task(id: scope) {
            if model.loadedScope != scope { model.invalidate() }
            if model.collection == nil && reader.isAuthenticated && reader.isConfigured {
                await model.load(category: model.category, reader: reader)
            }
        }
        .cyRefreshable { await model.load(category: model.category, reader: reader) }
        // pp11 (MP wxml:45-52): 分类 — 全部 + 8 categories in three columns, each with its icon; picking one closes the
        // sheet and reloads (the same category again does nothing, MP `onFilter`).
        .cyLayeredSheet(isPresented: $categoriesOpen, detents: [.medium, .large]) {
            PP11ObjectCardCategoryGrid(selected: model.category) { category in
                categoriesOpen = false
                guard category != model.category, !model.loading else { return }
                Task { await model.load(category: category, reader: reader) }
            }
        }
        // pp11 (MP wxml:55-87): the opened card is a sheet over the pile (title = the card's name), not a pushed page.
        .cyLayeredSheet(isPresented: detailPresented, detents: [.large]) {
            NavigationStack {
                if let selected = pileSelection, selected.scope == reader.scope, model.loadedScope == selected.scope,
                   let cards = model.collection?.cards, cards.indices.contains(selected.offset) {
                    ObjectCardDetailView(card: cards[selected.offset], reader: reader, expectedScope: selected.scope, media: effectiveMedia)
                } else { ObjectSessionChangedState() }
            }
        }
        .onChange(of: scope) { _, _ in pileSelection = nil; categoriesOpen = false }
        .onDisappear { model.cancel() }
        .accessibilityIdentifier("objects.collection")
    }
}

@MainActor struct ObjectCardDetailView: View {
    let card: ObjectCard
    let reader: any ObjectCardReading
    let expectedScope: UUID
    var media: (any ObjectCardImageLoading)? = nil
    @State private var frame = 0
    @State private var drag: CGFloat = 0
    @State private var flipped = false
    @State private var renamedTitle: String?
    @State private var renameToast: LocalizedStringKey?
    /// MP cy-spin-card hint stays 加载中 until this card's frames have settled, then 拖动转一圈.
    @State private var spinReady = false
    /// pp11 BL-79 (MP wxml:66-71, 91-100): the 名称 row itself opens the 改名 sheet over the card.
    @State private var renaming = false
    @State private var renameError: String?
    @State private var renameBusy = false
    @Environment(\.playerGapService) private var renameService
    @Environment(\.locale) private var locale
    private var isFoil: Bool { card.cardStyle != "plain" }
    private var shownTitle: String { renamedTitle ?? ObjectCardTitleOverrides.shared.title(for: card) }
    /// Rename stays gated exactly as before: no player write service or no numeric id = no rename.
    private var renameAction: (() -> Void)? {
        guard renameService != nil, (Int(card.id) ?? 0) > 0 else { return nil }
        return { renameError = nil; renaming = true }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                if reader.scope != expectedScope || !reader.isAuthenticated { ObjectSessionChangedState() }
                else {
                    // MP oc-big__stage: the card alone (drag still turns the frames); no flip, foil, style or source rows.
                    VStack(spacing: CYDS.Space.x3) {
                        artwork
                        if card.hasRotationFrames {
                            // MP cy-spin-card sc__hint: 加载中 until the frames settle, then 拖动转一圈.
                            Group {
                                if spinReady { Text("playCard.dragHint") }
                                else { Text("playx.phase.loading") }
                            }
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .accessibilityIdentifier("objects.dragHint")
                            HStack {
                                Button("objects.previous") { move(-1) }.accessibilityIdentifier("objects.frame.previous")
                                Spacer()
                                Text("\(frame + 1) / \(card.frames.count)").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotal \(Int(frame + 1)) \(Int(card.frames.count))"))
                                Spacer()
                                Button("objects.next") { move(1) }.accessibilityIdentifier("objects.frame.next")
                            }.buttonStyle(.cy(.secondary)).frame(minHeight: 44)
                        }
                        if !card.caption.isEmpty {
                            Text(verbatim: card.caption).cyText(.body).foregroundStyle(CYDS.Tone.text2)
                                .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    // MP oc-group: 名称 (tap = 改名) and 分类.
                    // vf 12-11 (MP `.oc-group` / `.oc-row` / `.oc-dot`): one elevated card (radius-lg), 100rpx rows with a
                    // 50rpx coloured dot and a white glyph, value right-aligned; rows split by a 1rpx subtle line.
                    VStack(spacing: 0) {
                        ObjectCardInfoRow(systemImage: "pencil", dot: ObjectCardMP.nameDot, title: "objects.name", action: renameAction) {
                            Text(verbatim: shownTitle).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
                                .multilineTextAlignment(.trailing)
                        }
                        .accessibilityIdentifier("objectCards.detail.name")
                        if !card.category.isEmpty {
                            Divider().overlay(CYDS.Tone.hairline)
                            ObjectCardInfoRow(systemImage: "list.bullet", dot: ObjectCardMP.categoryDot, title: "objects.category") {
                                Group {
                                    if let category = ObjectCardCategory(rawValue: card.category) { Text(LocalizedStringKey(category.localizationKey)) }
                                    else { Text(verbatim: card.category) }
                                }
                                .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text3)
                            }
                        }
                    }
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: ObjectCardMP.groupRadius, style: .continuous))
                    // MP oc-sec 物品信息 + 地点, only when the card has a place.
                    if !card.place.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            // vf 12-11 (MP `.oc-sec`): label size, text-tertiary, 42rpx / 31rpx / 15rpx padding.
                            Text("objects.information").cyText(.label, weight: .regular).foregroundStyle(CYDS.Tone.text3)
                                .padding(.horizontal, ObjectCardMP.rowX)
                                .padding(.bottom, ObjectCardMP.sectionBottom)
                                .accessibilityAddTraits(.isHeader)
                            ObjectCardInfoRow(systemImage: "location", dot: ObjectCardMP.placeDot, title: "objects.place") {
                                Text(verbatim: card.place).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text3)
                                    .multilineTextAlignment(.trailing)
                            }
                            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: ObjectCardMP.groupRadius, style: .continuous))
                        }
                    }
                    // OCARDS-7 (MP wxml:87 oc-big__note): 3D 生成中.
                    // vf 12-11 (MP `.oc-big__note`): a plain caption line in text-tertiary, no icon.
                    if card.generating {
                        Text("objects.generating").cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
            // MP cy-sheet title="{{active.title || '藏品'}}": the card's own name heads the detail.
            .cyPageTitle(verbatim: shownTitle.isEmpty ? appLocalized("objects.item", locale: locale) : shownTitle)
            .privacySensitive()
            .cyHaptic(.selection, trigger: frame)
            .cyToast(message: $renameToast)
            // BL-79 改名 sheet (cy-field 卡名, 64 chars with count, inline server error, 保存).
            .cyLayeredSheet(isPresented: $renaming) {
                ObjectCardRenameSheetView(initialName: shownTitle, errorMessage: renameError, isSaving: renameBusy,
                                          onSave: { rename($0) }, onClose: { if !renameBusy { renaming = false } })
            }
            .accessibilityIdentifier("objects.detail")
    }
    /// Same request and outcomes as `ObjectCardRenameButton`: the server's saved title replaces the shown one, updates the
    /// grid / pile, and says 已改名 (MP object-cards/index/index.js:450-458); a refusal shows the server sentence inline.
    private func rename(_ text: String) {
        guard let service = renameService, let id = Int(card.id), id > 0, !renameBusy else { return }
        renameError = nil
        renameBusy = true
        Task {
            defer { renameBusy = false }
            switch await service.renameObjectCard(id: id, title: text) {
            case .renamed(let saved):
                renamedTitle = saved
                ObjectCardTitleOverrides.shared.set(saved, for: card.id)
                renaming = false
                renameToast = "objects.renamed"
            case .dropped:
                renameError = appLocalized("playerGap.card.renameNetwork", locale: locale)
            case .failed(let message):
                let sentence = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                renameError = sentence.isEmpty ? appLocalized("playerGap.card.renameFailed", locale: locale) : sentence
            }
        }
    }
    private var artwork: some View {
        // MP cy-spin-card broken photo: title, or 这张卡, then 照片没读出来. An empty card name is 藏品.
        ObjectCardArtwork(url: card.frame(at: frame),
            label: shownTitle.isEmpty ? appLocalized("objects.item", locale: locale) : shownTitle,
            media: media, expectedScope: expectedScope, currentScope: { reader.scope },
            brokenTitle: shownTitle,
            hidesLoadingWords: card.hasRotationFrames,
            onVisualSettled: { spinReady = true })
            // vf 12-11 (MP `.oc-big__stage` max-width 460rpx, centred).
            .frame(maxWidth: ObjectCardMP.stageMaxWidth, minHeight: 200)
            .frame(maxWidth: .infinity)
            .accessibilityValue(card.hasRotationFrames ? Text("carousel.position \(frame + 1) \(card.frames.count)") : Text(verbatim: ""))
            .accessibilityHint(card.hasRotationFrames ? Text("objects.framesHint") : Text(verbatim: ""))
            .accessibilityAdjustableAction { direction in
                guard card.hasRotationFrames else { return }
                switch direction { case .increment: move(1); case .decrement: move(-1); @unknown default: break }
            }
            .gesture(DragGesture().onChanged { value in
                guard card.hasRotationFrames else { return }
                let delta = value.translation.width - drag
                let steps = Int(delta / 8)
                if steps != 0 { drag += CGFloat(steps * 8); move(steps) }
            }.onEnded { _ in drag = 0 })
    }
    private var facts: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            HStack {
                Text(card.cardStyle == "plain" ? "objects.plain" : "objects.foil").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                Spacer(minLength: CYSpacing.sm)
                Image(systemName: isFoil ? "sparkles" : "rectangle.portrait").foregroundStyle(isFoil ? CYAlbumMotion.gold : CYColor.textTertiary).accessibilityHidden(true)
            }
            Divider()
            Text(verbatim: card.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            if !card.category.isEmpty {
                CYFactRow(label: Text("objects.category"), value: card.category)
            }
            if !card.place.isEmpty { CYFactRow(label: Text("objects.place"), value: card.place) }
            if let origin = ObjectCardMediaPolicy.origin(card.sourceURL) { CYFactRow(label: Text("objects.source"), value: origin) }
            if !card.caption.isEmpty {
                Text(verbatim: card.caption).cyText(.body).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Text("objects.tapToTurnBack")  // OCARDS-5: catalog key
                .cyText(.caption).foregroundStyle(CYColor.textTertiary)
        }
        .frame(maxWidth: .infinity, minHeight: 240, alignment: .topLeading)
        .cyAlbumCard(padding: CYSpacing.lg)
    }
    private func move(_ step: Int) {
        guard card.hasRotationFrames else { return }
        frame = ((frame + step) % card.frames.count + card.frames.count) % card.frames.count
    }
}

/// Collection tile: artwork on a raised plate, title, and place. An empty title is 藏品.
/// A generating card says 3D 生成中. The live pile does not paint 闪卡 or 普通.
@MainActor struct ObjectCardTile: View {
    let card: ObjectCard
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    var media: (any ObjectCardImageLoading)? = nil
    let expectedScope: UUID
    let currentScope: () -> UUID
    /// MP fly name and sheet title: a card with no title is 藏品.
    private var paintedTitle: String {
        let title = ObjectCardTitleOverrides.shared.title(for: card)
        return title.isEmpty ? appLocalized("objects.item", locale: locale) : title
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(CYColor.bgRaised)
                ObjectCardArtwork(url: card.thumbnail, label: paintedTitle, media: media, expectedScope: expectedScope, currentScope: currentScope)
                    .padding(CYSpacing.sm)
            }
            .frame(height: 132)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            Text(verbatim: paintedTitle)
                .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                .lineLimit(2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            // The pile never paints 闪卡 / 普通. 3D 生成中 is the live generating line.
            if card.generating { CYStatusChip("objects.generating", tone: .info, systemImage: "hourglass") }
            if !card.place.isEmpty {
                Text(verbatim: card.place).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyAlbumCard()
        .accessibilityElement(children: .combine)
    }
}

/// No AsyncImage bypass: optional loader enforces exact origin, stream size and redirect limits.
/// Retained pixels are never shown after a scope or URL change, including same-account relogin.
@MainActor struct ObjectCardArtwork: View {
    let url: String
    let label: String
    let media: (any ObjectCardImageLoading)?
    let expectedScope: UUID
    let currentScope: () -> UUID
    /// MP `cy-spin-card` broken photo: when set, a failed image shows this title (or 这张卡) + 照片没读出来.
    var brokenTitle: String? = nil
    /// When the spin-card hint owns the loading sentence, the spinner stays wordless.
    var hidesLoadingWords: Bool = false
    /// Fired when this attempt finishes or will not load. A cancelled attempt does not fire.
    var onVisualSettled: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    @State private var image: UIImage?
    @State private var loadedKey: Key?
    @State private var failed = false
    @State private var loading = false
    @State private var generation = UUID()
    private struct Key: Hashable { let url: String; let scope: UUID }
    private var key: Key { Key(url: url, scope: expectedScope) }
    var body: some View {
        VStack(spacing: 8) {
            if currentScope() != expectedScope { Text("objects.sessionChanged") }
            else if let image, loadedKey == key { Image(uiImage: image).resizable().scaledToFit() }
            else {
                Image(systemName: "photo").cyText(.display).accessibilityHidden(true)
                if loading { if hidesLoadingWords { ProgressView() } else { ProgressView("objects.loading") } }
                else if failed, let brokenTitle {
                    Text(verbatim: brokenTitle.isEmpty ? appLocalized("playCard.thisCard", locale: locale) : brokenTitle).font(.headline)
                    Text("playCard.photoUnreadable").cyText(.meta)
                }
                else { Text(media == nil ? "objects.mediaDisabled" : failed ? "objects.mediaFailed" : "objects.noImage").cyText(.meta) }
            }
        }.accessibilityElement(children: .combine).accessibilityLabel(Text(verbatim: label))
            .accessibilityValue(Text(loading ? "objects.loading" : media == nil ? "objects.mediaDisabled" : failed ? "objects.mediaFailed" : image == nil ? "objects.noImage" : ""))
            .task(id: key) { await load() }
            .onDisappear { generation = UUID(); image = nil; loadedKey = nil; loading = false }
    }
    private func load() async {
        generation = UUID(); let run = generation
        image = nil; loadedKey = nil; failed = false; loading = false
        guard let media, !url.isEmpty, currentScope() == expectedScope else { onVisualSettled?(); return }
        let captured = key; loading = true
        defer { if run == generation { loading = false } }
        do {
            let data = try await media.image(url: url)
            try Task.checkCancellation()
            guard data.count <= ObjectCardMediaPolicy.maximumBytes,
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? NSNumber,
                  let height = properties[kCGImagePropertyPixelHeight] as? NSNumber,
                  width.doubleValue > 0, height.doubleValue > 0,
                  width.doubleValue * height.doubleValue <= 32_000_000 else { throw ObjectCardMediaFailure.unsupportedImage }
            // G6-perf: downsample off the main actor (tiles and the detail card are at most a phone width) instead of
            // `UIImage(data:)`, which kept the full bitmap and decoded it on the main thread at first draw.
            let downsampled = await Task.detached(priority: .userInitiated) { CYImageDownsampler.downsample(data, maxPixel: 1200) }.value
            guard let decoded = downsampled else { throw ObjectCardMediaFailure.unsupportedImage }
            guard !Task.isCancelled, run == generation, captured == key, currentScope() == expectedScope else { return }
            loadedKey = captured; image = decoded
            onVisualSettled?()
        } catch is CancellationError { }
        catch {
            if run == generation, captured == key, currentScope() == expectedScope {
                failed = true
                onVisualSettled?()
            }
        }
    }
}

extension AppSession {
    func makeObjectCardImageLoader() -> ObjectCardBoundedImageLoader? {
        var origins = Set<String>()
        if let baseURL = regionalConfiguration?.apiConfiguration?.baseURL {
            origins.formUnion(RetainedImageOrigin.configured(
                apiBase: baseURL,
                extra: Bundle.main.object(forInfoDictionaryKey: "CYStampImageOrigins") as? String
            ))
        }
        for host in playKitArtworkHosts where !host.isEmpty {
            if let origin = ObjectCardMediaPolicy.origin("https://" + host) {
                origins.insert(origin)
            }
        }
        guard !origins.isEmpty else { return nil }
        return ObjectCardBoundedImageLoader(policy: .init(approvedOrigins: origins))
    }
}



/// MP object-cards `CAT_ICON` (index.js:18-22): one Fluent 3D icon per category, shipped as MP assets.
extension ObjectCardCategory {
    var mpIcon: Image {
        switch self {
        case .all: MPAsset.FeatureIcon.all
        case .electronics: MPAsset.FeatureIcon.electronics
        case .clothing: MPAsset.FeatureIcon.clothing
        case .bags: MPAsset.FeatureIcon.bags
        case .food: MPAsset.FeatureIcon.subpackageP3ImagesCatFood
        case .books: MPAsset.FeatureIcon.books
        case .toys: MPAsset.FeatureIcon.toys
        case .household: MPAsset.FeatureIcon.daily
        case .other: MPAsset.FeatureIcon.subpackageP3ImagesCatOther
        }
    }
}

/// OCARDS-r11-1: titles saved by rename in this app session, keyed by card id, so the grid and pile show the new
/// name without a re-read (MP subpackageP3/pages/object-cards/index/index.js:450-458 updates the cached card).
@MainActor @Observable final class ObjectCardTitleOverrides {
    static let shared = ObjectCardTitleOverrides()
    private var titles: [String: String] = [:]
    func title(for card: ObjectCard) -> String { titles[card.id] ?? card.title }
    func set(_ title: String, for id: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        titles[id] = trimmed
    }
}

/// mp-states r3: the account-changed state of a card / badge detail. "请重新登录后打开此物件" was a bare line with
/// no way forward; it now offers 登录 (the root sign-in sheet over the page, or the 我的 tab), as every other
/// signed-out state does. No button when the host has neither, so there is never a dead control.
@MainActor struct ObjectSessionChangedState: View {
    var systemImage: String = "person.crop.circle.badge.exclamationmark"
    var identifier: String = "objects.sessionChanged"
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    private var signIn: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }
    var body: some View {
        CYEmptyState(systemImage: systemImage, "objects.sessionChanged",
                     actionTitle: signIn == nil ? nil : "auth.signIn", actionIdentifier: identifier + ".signIn",
                     actionStyle: .primary, action: signIn)
            .accessibilityIdentifier(identifier)
    }
}

/// pp11 (MP object-cards wxml:45-52, cy-sheet 分类): 全部 + the 8 categories in three columns, each tile its MP icon and
/// name; the selected tile is the inverted fill. Tiles keep the `objects.category.<key>` identifiers the UI tests use.
private struct PP11ObjectCardCategoryGrid: View {
    let selected: ObjectCardCategory
    let pick: (ObjectCardCategory) -> Void
    /// vf 12-11 (MP `.oc-cats` gap var(--cy-space-2) 16rpx).
    private let columns = Array(repeating: GridItem(.flexible(), spacing: CYDS.Space.x2), count: 3)
    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                Text("objects.category").cyText(.sheetTitle).foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: columns, spacing: CYDS.Space.x2) {
                    ForEach(ObjectCardCategory.allCases) { category in
                        tile(category, on: category == selected)
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x6)
            .padding(.bottom, CYDS.Space.x4)
        }
    }
    private func tile(_ category: ObjectCardCategory, on: Bool) -> some View {
        Button { pick(category) } label: {
            // vf 12-11 (MP `.oc-cat`): 72rpx icon over a 24rpx medium label, 12rpx apart; 24rpx / 8rpx / 20rpx padding,
            // radius-lg, surface-subtle fill; the picked tile is solid white with black text.
            VStack(spacing: ObjectCardMP.catGap) {
                category.mpIcon.resizable().scaledToFit().frame(width: ObjectCardMP.catIcon, height: ObjectCardMP.catIcon).accessibilityHidden(true)
                Text(LocalizedStringKey(category.localizationKey)).cyText(.label)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(on ? CYDS.Tone.onAccent : CYDS.Tone.text)
            .padding(.top, ObjectCardMP.catTop)
            .padding(.horizontal, CYDS.Space.x1)
            .padding(.bottom, ObjectCardMP.catBottom)
            .frame(maxWidth: .infinity)
            .background(on ? CYDS.Tone.accent : CYDS.Tone.card,
                        in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
        .buttonStyle(.cyPressable)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("objects.category.\(category.localizationKey)")
    }
}

/// vf 12-11 — MP object-cards (subpackageP3/pages/object-cards/index/index.wxss) metrics, rpx → pt at the 390 pt width
/// (× 0.52). The three row-dot colours (olive / slate / moss greens from the FullPack video) are approximated with
/// design-system tones so no raw colour enters the page.
enum ObjectCardMP {
    /// `.oc-group` radius var(--cy-radius-lg) 32rpx.
    static let groupRadius: CGFloat = 16.5
    /// `.oc-row` height 100rpx, padding 0 31rpx.
    static let rowHeight: CGFloat = 52
    static let rowX: CGFloat = 16
    /// `.oc-dot` 50rpx, margin-right 21rpx.
    static let dot: CGFloat = 26
    static let dotGap: CGFloat = 11
    /// `.oc-v` margin-left 24rpx.
    static let valueGap: CGFloat = 12.5
    /// `.oc-sec` padding 42rpx 31rpx 15rpx (the 42rpx top is the detail stack's section gap).
    static let sectionBottom: CGFloat = 8
    /// `.oc-big__stage` max-width 460rpx.
    static let stageMaxWidth: CGFloat = 239
    /// `.oc-cat` padding var(--cy-space-3) var(--cy-space-1) var(--cy-space-2-5); gap var(--cy-space-1-5); icon 72rpx.
    static let catTop: CGFloat = 12.5
    static let catBottom: CGFloat = 10.5
    static let catGap: CGFloat = 6
    static let catIcon: CGFloat = 37.5
    /// `.oc-dot--name` olive green, `--cat` slate green, `--place` moss.
    static let nameDot = CYDS.Tone.success.opacity(0.62)
    static let categoryDot = CYDS.Tone.neutral.opacity(0.55)
    static let placeDot = CYDS.Tone.success.opacity(0.45)
}

/// vf 12-11 — MP `.oc-row`: a coloured `.oc-dot` with a white glyph, the key (`.oc-k`, body, text-primary) and the value
/// right-aligned after a 24rpx gap. A row with an action is a pressable button (名称 → 改名).
private struct ObjectCardInfoRow<Value: View>: View {
    let systemImage: String
    let dot: Color
    let title: LocalizedStringKey
    var action: (() -> Void)? = nil
    @ViewBuilder let value: Value
    var body: some View {
        if let action {
            Button(action: action) { row }.buttonStyle(.cyPressable)
        } else {
            row
        }
    }
    private var row: some View {
        HStack(spacing: 0) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(CYDS.Tone.onMedia)
                .frame(width: ObjectCardMP.dot, height: ObjectCardMP.dot)
                .background(dot, in: Circle())
                .padding(.trailing, ObjectCardMP.dotGap)
                .accessibilityHidden(true)
            Text(title).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: ObjectCardMP.valueGap)
            value
        }
        .padding(.horizontal, ObjectCardMP.rowX)
        .frame(minHeight: ObjectCardMP.rowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
