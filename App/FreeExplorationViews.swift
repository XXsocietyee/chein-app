import CoreLocation
import SwiftUI
import UIKit

/// Mode-2 pass/card-pack/store choice. Only these two free-exploration hosts reuse
/// this surface; city orientation retains its own route/task interface.
@MainActor struct FreeExplorationCardBrowser: View {
    let snapshot: PlaySnapshot
    @Binding var packOpen: Bool
    /// 切换章节 (mini-program mode 2): nil shows every chapter's stores.
    var chapterFilter: Int? = nil
    /// `productType` other than 2 skips the pack (mini-program `skipPack`).
    var skipsPack = false
    let onSelect: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tearing = false
    @State private var dealt = 0
    @State private var dealing = false
    @State private var packStartedAt: Date?
    @State private var packTask: Task<Void, Never>?
    var body: some View {
        if let presentation = FreeExplorationPresentation(snapshot: snapshot) {
            let stores = presentation.stores.filter { chapterFilter == nil || $0.chapterID == chapterFilter }
            VStack(alignment: .leading, spacing: 20) {
                // mp-journey r3 (MP pages/play/index.wxml `fx`, mode 2): before the pack opens the screen holds only the
                // pack; the pass head (claim · sub · ring or 已解锁 · meta) and 探索节点 arrive with the first card.
                if packOpen || skipsPack || presentation.stores.isEmpty || snapshot.availability == .registrationRequired {
                    passHead(presentation)
                }
                if snapshot.availability == .registrationRequired { Text("playFree.registrationRequired") }
                else if !packOpen && !skipsPack && !presentation.stores.isEmpty {
                    FreeExplorationFoilPack(
                        topicName: snapshot.result.topicName ?? "",
                        storeCount: presentation.stores.count,
                        tearing: tearing,
                        onOpen: { openPack(count: presentation.stores.count) }
                    )
                    .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                } else {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        // MP `fx-lhd__t` 探索节点 (hidden for a perk-only topic).
                        if !FreeExplorationStoryFacts(snapshot: snapshot).isPerkOnly { CYSectionHeader("playFree.nodes.header") }
                        if stores.isEmpty { CYEmptyState(systemImage: "storefront", "playFree.stores.empty") }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYDS.Space.x3), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: CYDS.Space.x3) {
                            ForEach(Array(stores.enumerated()), id: \.element.id) { index, node in
                                let revealed = !dealing || index < dealt
                                storeCard(node: node)
                                    .opacity(revealed ? 1 : 0)
                                    .scaleEffect(revealed || reduceMotion ? 1 : 0.92)
                                    .offset(y: revealed || reduceMotion ? 0 : 28)
                                    .rotationEffect(.degrees(revealed || reduceMotion ? 0 : (index.isMultiple(of: 2) ? -5 : 5)))
                                    .cyMotion(.enter, delay: CYMotion.Stagger.itemDelay(index), value: revealed)
                            }
                        }
                    }
                    .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                }
            }
            .cyMotion(.morph, value: packOpen)
            .onDisappear { packTask?.cancel(); packTask = nil; packStartedAt = nil }
        }
    }

    private func storeCard(node: PlayNode) -> some View {
        Button { onSelect(node.id) } label: {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                // Progressive-blur photo card (G11 §6.6): station artwork + chapter & store title over blur.
                CYPhotoCard(aspectRatio: 4.0 / 3.0) {
                    PlayStationArtwork(
                        image: PlayStationImageResolver.station(for: node, in: snapshot.result),
                        title: node.name ?? "",
                        aspectRatio: 4.0 / 3.0,
                        cornerRadius: 0
                    )
                    .overlay { if node.locked == true { FreeExplorationTileLock() } }
                } caption: {
                    if let label = Self.chapterLabel(for: node, in: snapshot) {
                        label.cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    }
                    FreeExplorationStoreName(name: node.name).cyText(.cardTitle)
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    if let title = node.gameTitle, !title.isEmpty {
                        Text(verbatim: title).cyText(.meta).foregroundStyle(CYDS.Tone.text2).lineLimit(2)
                    }
                    if let open = node.openStatus, !open.isEmpty {
                        Text(verbatim: open).cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                    }
                    CYStatusChip(LocalizedStringKey(FreeExplorationPresentation.state(of: node, in: snapshot).titleKey), tone: .neutral)
                    Group {
                        if snapshot.isStoryLocked(node) {
                            CYStatusChip("playFree.story.locked", tone: .neutral, systemImage: "lock.fill")
                                .accessibilityLabel(Text("playFree.story.locked.a11y"))
                                .accessibilityIdentifier("playFree.story.locked.\(node.id)")
                        } else if node.visitedByTeam == true {
                            CYStatusChip("playFree.story.visitedByTeam", tone: .info, systemImage: "person.2")
                        }
                    }
                    .cyMotion(.smooth, value: snapshot.isStoryLocked(node))
                }
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x2)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .cyDomainCard(radius: CYDS.Radius.card, padding: CYDS.Space.x1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("playFree.store.\(node.id)")
    }
}

/// Interactive holographic foil booster pack: drag to tilt and catch specular shimmer, pull across the tear line
/// or tap to tear open with medium impact haptic and morph into the staggered store card grid.
@MainActor private struct FreeExplorationFoilPack: View {
    let topicName: String
    let storeCount: Int
    let tearing: Bool
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging = false

    private var tiltX: Double {
        guard !reduceMotion else { return 0 }
        return Double(max(-10, min(10, -dragOffset.height / 8)))
    }

    private var tiltY: Double {
        guard !reduceMotion else { return 0 }
        return Double(max(-10, min(10, dragOffset.width / 8)))
    }

    private var shimmerShift: CGFloat {
        guard !reduceMotion else { return 0 }
        return max(-1, min(1, dragOffset.width / 90))
    }

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: CYDS.Space.x5) {
                tearSeam
                Spacer(minLength: CYDS.Space.x2)
                VStack(spacing: CYDS.Space.x2) {
                    Text(verbatim: topicName)
                        .cyText(.sectionTitle)
                        .cyLookTitle()
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text("playFree.meta.stores \(storeCount)")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.onAccent.opacity(0.72))
                }
                Spacer(minLength: CYDS.Space.x2)
                ctaPill
            }
            .frame(maxWidth: .infinity, minHeight: 260)
            .padding(CYDS.Space.x5)
            .background { foilSurface }
            .overlay { shimmerOverlay }
            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
            .modifier(CYPackLiveDetail(active: !reduceMotion && !tearing && !isDragging))
            .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .rotationEffect(.degrees(tearing && !reduceMotion ? -3 : 0))
            .scaleEffect(tearing && !reduceMotion ? 1.05 : (isDragging && !reduceMotion ? 1.02 : 1))
            .opacity(tearing ? 0 : 1)
            .cyMotion(.morph, value: dragOffset)
            .cyMotion(.morph, value: tearing)
        }
        .buttonStyle(CYPackSquashButtonStyle(enabled: !reduceMotion))
        .simultaneousGesture(tiltDragGesture)
        .accessibilityLabel(Text("playFree.pack.open"))
        .accessibilityIdentifier("playFree.pack.open")
        .sensoryFeedback(.impact(weight: .medium), trigger: tearing)
    }

    private var tearSeam: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "scissors")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.onAccent.opacity(0.55))
                .accessibilityHidden(true)
            Rectangle()
                .fill(CYDS.Tone.onAccent.opacity(0.28))
                .frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    private var ctaPill: some View {
        Label("playFree.pack.open", systemImage: "sparkles")
            .cyText(.label)
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.black.opacity(0.62), in: Capsule())
    }

    private var foilSurface: some View {
        MPAsset.Other.packFoil
            .resizable()
            .scaledToFill()
            .accessibilityHidden(true)
    }

    private var shimmerOverlay: some View {
        LinearGradient(
            colors: [
                CYDS.Tone.accent.opacity(0),
                CYDS.Tone.accent.opacity(isDragging ? 0.34 : 0.14),
                CYDS.Tone.accent.opacity(0)
            ],
            startPoint: UnitPoint(x: 0.15 + shimmerShift * 0.45, y: 0),
            endPoint: UnitPoint(x: 0.85 + shimmerShift * 0.45, y: 1)
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var tiltDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                isDragging = true
                dragOffset = value.translation
            }
            .onEnded { value in
                let shouldTear = abs(value.translation.width) > 56 || value.translation.height < -48
                isDragging = false
                dragOffset = .zero
                if shouldTear { onOpen() }
            }
    }
}
/// MP `fx-tile__lock`: lock glyph + 前路未知 centred on the tile photo of a shop the route has not opened yet.
struct FreeExplorationTileLock: View {
    var body: some View {
        VStack(spacing: CYSpacing.xs) {
            Image(systemName: "lock.fill").font(.title3).accessibilityHidden(true)
            Text("play.nr2.route.state.locked").font(CYTypography.caption)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

extension FreeExplorationExperienceView {
    /// `utils/motion-preference.js`: the same stored preference the city run's 游玩工具 writes.
    /// MP `gpsOk` (when-in-use or always) for the 自动记录足迹 row.
    fileprivate static var freeLocationAuthorized: Bool {
        let status = CLLocationManager().authorizationStatus
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }
    /// MP `onLocationRowTap` with location off: this app's location setting.
    fileprivate static func openFreeLocationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
    /// MP 我的权益: shops on this pass and how many are redeemed.
    fileprivate var freeRights: PlayToolsRights? {
        guard let snapshot = model.snapshot, let presentation = FreeExplorationPresentation(snapshot: snapshot) else { return nil }
        return PlayToolsRights(total: presentation.stores.count, redeemed: presentation.redeemed ?? 0)
    }
    fileprivate var freeReducedMotionBinding: Binding<Bool> {
        Binding(get: { _ = playReducedMotion; return PlayReducedMotionPreference.isEnabled(in: .standard) },
                set: { on in PlayReducedMotionPreference.set(on, in: .standard); playReducedMotion = on })
    }
}

extension FreeExplorationCardBrowser {
    /// MP `fx-pass`: the topic name as the claim, the description under it, then the ring (已完成 done/total) or, for a
    /// story-gated topic, 已解锁 x / y 章, and the meta lines (自由探索中 · 有效期至 …, N 章 · M 家商家).
    /// MP `chapterLabel`: 第 N 章 · title, or the title alone when it already starts with 第…章. Nil without a chapter.
    static func chapterLabel(for node: PlayNode, in snapshot: PlaySnapshot) -> Text? {
        guard let chapterID = node.chapterID,
              let index = snapshot.result.chapters.firstIndex(where: { $0.id == chapterID }) else { return nil }
        let title = (snapshot.result.chapters[index].name ?? "").trimmingCharacters(in: .whitespaces)
        if title.isEmpty { return Text("playFree.tile.chapterNo \(index + 1)") }
        if title.range(of: "^第\\s*[0-9一二三四五六七八九十百]+\\s*章", options: .regularExpression) != nil {
            return Text(verbatim: title)
        }
        return Text("playFree.tile.chapter \(index + 1) \(title)")
    }

    @ViewBuilder fileprivate func passHead(_ presentation: FreeExplorationPresentation) -> some View {
        let facts = FreeExplorationStoryFacts(snapshot: snapshot)
        let claim = snapshot.result.topicName ?? snapshot.result.chapters.first?.name
        VStack(alignment: .leading, spacing: 12) {
            if let claim, !claim.isEmpty {
                Text(verbatim: claim).cyText(.pageTitle).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("playFree.pass")
            } else {
                Text("playFree.title").cyText(.pageTitle).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("playFree.pass")
            }
            if let description = snapshot.result.topicDescription ?? snapshot.result.chapters.first?.description, !description.isEmpty {
                Text(verbatim: description).cyText(.body).foregroundStyle(CYColor.textSecondary)
            }
            HStack(spacing: 14) {
                if !facts.isPerkOnly, let unlocked = facts.storyUnlocked, let total = facts.storyTotal {
                    Text("playFree.story.unlocked.count \(unlocked) \(total)")
                        .font(.subheadline)
                        .monospacedDigit()
                        .accessibilityIdentifier("playFree.story.unlocked.count")
                } else if !facts.isPerkOnly, let done = presentation.redeemed, let total = presentation.total {
                    // Mini-program 已核销环: one ring that fills as stores are redeemed.
                    CYRing(progress: CYRingMath.fraction(done, of: total), tint: CYColor.textPrimary, diameter: 52, lineWidth: 5) {
                        Text(verbatim: "\(done)/\(total)").accessibilityLabel(Text("a11y.value.ofTotal \(Int(done)) \(Int(total))"))
                            .cyText(.micro, monospacedDigit: true)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .cyNumericRoll(Double(done))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("playFree.redeemed.count \(done) \(total)"))
                    .accessibilityIdentifier("playFree.redeemed.count")
                }
                VStack(alignment: .leading, spacing: 4) {
                    if snapshot.result.selfPlay == true, let expiry = snapshot.result.expiresAt, !expiry.isEmpty {
                        Text("playFree.selfPlayBanner \(expiry)").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                    if facts.isPerkOnly {
                        Text("playFree.meta.stores \(presentation.stores.count)").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    } else {
                        Text("playFree.meta.chaptersStores \(snapshot.result.chapters.count) \(presentation.stores.count)")
                            .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                }
            }
        }
    }

    private func openPack(count: Int) {
        if tearing || dealing {
            // D-26: tapping during opening/dealing after 300ms skips straight to settled open state.
            guard PlayPackSkipPolicy.canSkip(isPlaying: true, isOpen: packOpen, startedAt: packStartedAt) else { return }
            packTask?.cancel(); packTask = nil; packStartedAt = nil
            tearing = false; dealing = false; dealt = count; packOpen = true
            return
        }
        if reduceMotion { dealt = count; packOpen = true; return }
        packStartedAt = Date()
        withAnimation(CYMotion.morph) { tearing = true }
        packTask = Task { @MainActor in
            defer { packTask = nil; packStartedAt = nil }
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled else { return }
            dealt = 0; dealing = true
            withAnimation(CYMotion.morph) { packOpen = true }
            for index in 0..<count {
                try? await Task.sleep(for: .seconds(CYMotion.Stagger.item))
                guard !Task.isCancelled else { return }
                withAnimation(CYMotion.enter) { dealt = index + 1 }
            }
            tearing = false; dealing = false
        }
    }
}

struct FreeExplorationStoreName: View {
    let name: String?
    var body: some View {
        Group {
            if let name, !name.isEmpty { Text(verbatim: name) }
            else { Text("playFree.store.untitled") }
        }.fixedSize(horizontal: false, vertical: true)
    }
}

@MainActor struct FreeExplorationExperienceView: View {
    @Bindable var model: PlayExperienceCoordinator
    let storeDestination: (Int) -> AnyView
    var rewardCollectionDestination: ((PlayRewardBadgeTarget) -> AnyView)? = nil
    /// Cast ending for this run. Nil config draws nothing. The read gate is not this view's.
    var castConfig: CastConfig? = nil
    var castEnding: PlayWireValue = .null
    /// G8 tools_popups #17: the host's 联系主办 / 联系商家 (`PlayContactReader` on the play page) and 入场码 registration.
    var contact: PlayContact? = nil
    var entryCodeRegistrationID: Int? = nil
    @State private var toolsLeadIntent: PlayToolsLeadIntent?
    @State private var selectedStore: Int?
    @State private var packOpen = false
    @State private var chapterFilter: Int?
    @State private var showChapterPicker = false
    @State private var showEmergencyHelp = false
    /// mp-journey r3 (MP P-28): free exploration opens the same 游玩工具 sheet as city orientation (旅程手记, preferences).
    @State private var showPlayTools = false
    /// mp-journey r3: MP 终章结局信 (`.ending`) opens as its own page once the ending is read.
    @State private var endingShown = false
    /// MP index.js:9413: the letter opens by itself once a read ending has visible words; once per ending on this page.
    @State private var endingAutoShown: PlayEndingDocument?
    /// MP index.js:7574-7580 (mode 2 碎片翻卡): the finished place's story fragment, flipped open once after completion.
    @State private var fragment: FreeExplorationFragment?
    @AppStorage(PlatformBGMPreference.storageKey) private var playBGMOn = PlatformBGMPreference.defaultValue
    @AppStorage(PlatformNarrationAutoplayPreference.storageKey) private var playNarrationOn = PlatformNarrationAutoplayPreference.defaultValue
    @AppStorage(PlayReducedMotionPreference.storageKey) private var playReducedMotion = false
    @Environment(\.locale) private var locale
    @Environment(\.playThemePresentationReader) private var themeReader
    private var themeFacts: PlayThemePresentationFacts? {
        PlayThemePresentationFacts.resolve(result: model.snapshot?.result, reader: themeReader)
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if model.phase == .loading { CYSkeleton(label: "playx.loading") }
                if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                if model.snapshot == nil, model.storyArchive != nil { FreeExplorationArchiveCards(model: model) }
                if !model.available { CYEmptyState(systemImage: "nosign", "playx.disabled") }
                if model.hasCurrentMediaSnapshot, let snapshot = model.snapshot {
                    FreeExplorationCardBrowser(snapshot: snapshot, packOpen: $packOpen, chapterFilter: chapterFilter,
                                               skipsPack: themeFacts?.skipsCardPack == true) { id in
                        guard model.hasCurrentMediaSnapshot, model.snapshot == snapshot, model.gameplayMode == .freeExploration else { return }
                        selectedStore = id
                    }
                    if let reward = model.reward {
                        if let drop = PlayRewardDrop.fromReward(reward) {
                            Label(drop.toastMessage(locale: locale), systemImage: "sparkles")
                                .cyText(.meta)
                                .foregroundStyle(CYColor.successText)
                                .accessibilityIdentifier("playFree.reward.drop")
                        }
                        if let dispatched = PlayRandomDispatchedTask.fromResponse(reward) {
                            Label(dispatched.revealTitle(locale: locale), systemImage: "shippingbox.fill")
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textPrimary)
                                .accessibilityIdentifier("playFree.reward.dispatchedTask")
                        }
                        PlayRewardBadgeRows(targets: PlayRewardBadgeTarget.targets(in: reward), destination: rewardCollectionDestination)
                            .id(PlayRewardBadgeTarget.targets(in: reward))
                    }
                    if model.unresolved { Text(LocalizedStringKey(model.hasModeRecoveryBlock ? "playMode.recoveryBlocked" : "playFree.proof.pending")).font(.footnote) }
                    if model.storyArchive != nil { FreeExplorationArchiveCards(model: model) }
                    let perkOnly = FreeExplorationStoryFacts(snapshot: snapshot).isPerkOnly
                    if !perkOnly, FreeExplorationPresentation(snapshot: snapshot)?.isFullyRedeemed == true {
                        CYSectionHeader("playFree.redeemed.title")
                        ForEach(snapshot.visibleNodes.filter(snapshot.isDone)) { node in
                            Label { FreeExplorationStoreName(name: node.name) } icon: { Image(systemName: "checkmark.seal") }
                        }
                        // mp-journey-b r3: MP `openFinish` → `loadEnding()` reads the ending by itself once every store
                        // is redeemed; a failed read is one soft line with 重新加载 (`endingError`), never a page error.
                        if model.freeEndingUnavailable {
                            CYSectionFailure {
                                Text("playx.freeEnding.failed")
                            } actions: {
                                Button("action.reload") { Task { await model.loadFreeExplorationEnding() } }
                                    .accessibilityIdentifier("playFree.ending.retry")
                            }
                        } else if model.ending == nil {
                            CYSkeleton(variant: .row, label: "playx.freeEnding.loading").accessibilityIdentifier("playFree.ending.loading")
                                .task { await model.loadFreeExplorationEnding() }
                        }
                        if let ending = model.ending {
                            if FreeExplorationEndingLetter.hasVisibleContent(ending) {
                                Button { endingShown = true } label: {
                                    Label("playFree.ending.title", systemImage: "envelope.open")
                                }
                                .accessibilityIdentifier("playFree.ending.open")
                            }
                            if let castConfig {
                                CastEndingSection(config: castConfig, result: CastEndingResult(raw: castEnding))
                            }
                        }
                    }
                }
            }.padding(CYSpacing.pageHorizontal)
        }
        .background(CYColor.bgPage.ignoresSafeArea())
        .sheet(isPresented: $endingShown) {
            if let ending = model.ending { FreeExplorationEndingLetter(ending: ending) }
        }
        .onChange(of: model.ending) { _, ending in
            guard let ending, ending != endingAutoShown, FreeExplorationEndingLetter.hasVisibleContent(ending) else { return }
            endingAutoShown = ending
            endingShown = true
        }
        .refreshable { if model.available && model.phase != .submitting { await model.load() } }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { Task { await model.load() } } label: { Label("playx.refresh", systemImage: "arrow.clockwise") }
                    .disabled(!model.available || model.phase == .submitting || model.phase == .loading)
                    .accessibilityIdentifier("playFree.refresh")
            }
            ToolbarItem(placement: .topBarTrailing) {
                // Mini-program mode 2 keeps 切换章节 in the tools layer (the old bottom-bar left key).
                PlayToolsMenu(showsChapters: model.snapshot.map { !FreeExplorationStoryFacts(snapshot: $0).isPerkOnly && $0.result.chapters.count > 1 } == true, showsEmergency: model.snapshot != nil,
                              openChapters: { showChapterPicker = true }, openEmergency: { showEmergencyHelp = true },
                              openPreferences: model.snapshot == nil ? nil : { showPlayTools = true })
            }
        }
        .cySheet(isPresented: $showEmergencyHelp) { PlayEmergencyHelpSheet() }
        .onChange(of: model.reward) { _, receipt in
            guard let id = receipt?["nodeId"].tolerantInteger, let snapshot = model.snapshot,
                  let next = FreeExplorationFragment.make(nodeID: id, snapshot: snapshot) else { return }
            fragment = next
        }
        .sheet(item: $fragment) { item in
            FreeExplorationFragmentCard(fragment: item) { fragment = nil }
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showPlayTools) {
            // G8 tools_popups #1, #8, #17: the same data-guarded rows as city orientation (MP mode 2 shares them).
            PlayToolsAndLeadSheetView(
                lead: PlayToolsFacts.leadTools(model.lead, snapshot: model.snapshot),
                thoughts: PlayToolsFacts.thoughts(model.storyThoughts),
                bgmEnabled: PlaySoundSettings.shared.musicBinding,
                narrationAutoplay: PlaySoundSettings.shared.voiceBinding,
                reduceMotionOverride: freeReducedMotionBinding,
                onUnlockNextChapter: { showPlayTools = false; toolsLeadIntent = .unlock },
                onReleaseStation: { request in
                    showPlayTools = false
                    if let skip = model.lead?.skipRequests.first(where: { $0.memberID == request.memberID && $0.nodeID == request.nodeID }) {
                        toolsLeadIntent = .release(skip)
                    }
                },
                onLeadSettle: { showPlayTools = false; toolsLeadIntent = .settle },
                onClose: { showPlayTools = false },
                showsContentRows: false,
                evidenceCards: model.snapshot.map(PlayRunKeepsakes.passTextEvidence(in:)) ?? [],
                locationOn: Self.freeLocationAuthorized,
                onLocationRow: Self.openFreeLocationSettings,
                teamLead: model.lead,
                journalRows: model.snapshot.map(PlayJournal.rows(in:)),
                rights: freeRights,
                onRights: {
                    // MP openRightsFromTools (mode 2): the perks are the cards, so the sheet closes onto the grid.
                    showPlayTools = false
                    packOpen = true
                },
                freeTrackPerkOnly: model.snapshot.map { FreeExplorationStoryFacts(snapshot: $0).isPerkOnly } ?? false,
                entryCodeRegistrationID: entryCodeRegistrationID,
                contact: contact
            )
            .configured { sheet in
                sheet.showsMusic = PlayToolsFacts.musicAvailable(model.snapshot)
                sheet.showsNarration = PlayToolsFacts.narrationAvailable(extras: model.extras, stories: model.chapterStories)
                sheet.leadBusy = model.leadToolBusy || !model.canWrite || model.leaderOutcomeUnknown
                sheet.leadUnlockReady = model.lead?.allArrived == true
            }
            .cyPlayerSheetGlass()
        }
        .modifier(PlayToolsLeadConfirm(model: model, intent: $toolsLeadIntent))
        .cySheet(isPresented: $showChapterPicker) {
            if let snapshot = model.snapshot {
                PlayChapterPickerSheet(rows: PlayChapterPickRow.rows(snapshot), current: chapterFilter) { picked in
                    withAnimation(CYMotion.smooth) { chapterFilter = picked; packOpen = true }
                }
            }
        }
        .cyThemeLook(themeFacts?.look)
        .accessibilityIdentifier("playFree.overview")
            .navigationDestination(item: $selectedStore) { id in storeDestination(id) }
            .onChange(of: model.identity) { _, _ in selectedStore = nil; packOpen = false; chapterFilter = nil }
            .onChange(of: model.gameplayMode) { _, mode in if mode != nil && mode != .freeExploration { selectedStore = nil; packOpen = false } }
    }
}

/// Store visit commands remain check-in/photo evidence, not route completion.
/// In-store games and scoped consent/redemption stay unavailable until migrated.
@MainActor struct FreeExplorationStoreView: View {
    let nodeID: Int
    @Bindable var model: PlayExperienceCoordinator
    let device: PlayDeviceCaptureCoordinator?
    let shopNPC: ShopNPCNodeHost?
    let mediaScope: UUID
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    let storyDestination: (PlayNode) -> AnyView?
    var storeDayModel: ((Int) -> PlayStoreDayCoordinator?)? = nil
    /// One-shot when-in-use location. The play host passes `RuntimeNativeLocationProvider`.
    var arrivalLocation: (any RoamDeviceLocationProviding)? = nil
    @State private var arrival: PlayArrivalService?
    @State private var review: PlayCompletionReview?
    @State private var showingReview = false
    @State private var issue: PlayExperienceError?
    @State private var storeToastMessage: String?
    @Environment(\.locale) private var locale
    private var node: PlayNode? {
        guard model.gameplayMode == .freeExploration else { return nil }
        return model.snapshot?.visibleNodes.first { $0.id == nodeID }
    }
    private var activeDispatchedTask: PlayRandomDispatchedTask? {
        if let reward = model.reward, reward["nodeId"].tolerantInteger == nodeID,
           let dispatched = PlayRandomDispatchedTask.fromResponse(reward) {
            return dispatched
        }
        return model.extras[nodeID]?.dispatchedTask
    }
    var body: some View {
        let context = model.interactionContext
        List {
            if let node, let snapshot = model.snapshot {
                Section {
                    FreeExplorationStoreName(name: node.name).cyText(.sheetTitle)
                    Text(LocalizedStringKey(FreeExplorationPresentation.state(of: node, in: snapshot).titleKey))
                    // mp-journey r3 (MP fx-hero order): 小瘾说 hook right under the name.
                    if let hook = node.hookText, !hook.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("playFree.hero.hook").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text(verbatim: hook)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let dispatched = activeDispatchedTask {
                    Section {
                        CYStatusChip(
                            verbatim: CoreLoopCopy(locale: locale).t("今日盲盒任务", "Today's Mystery Task"),
                            tone: .info,
                            systemImage: "shippingbox.fill"
                        )
                        Text(verbatim: dispatched.displayName)
                            .cyText(.cardTitle)
                        if let rule = dispatched.playerRuleInstructions {
                            Text(verbatim: rule)
                                .cyText(.bodyCompact)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("playFree.random.dispatchedTask")
                }
                if snapshot.isStoryLocked(node) {
                    FreeExplorationLockCard(node: node, snapshot: snapshot, arrival: arrival, context: context)
                } else if !snapshot.isLocked(node) {
                    if let description = node.description { Section { Text(verbatim: description) } }
                    if let hours = node.businessTime { LabeledContent("play.businessTime") { Text(verbatim: hours) } }
                    if model.hasCurrentMediaSnapshot, node.npc != nil, let shopNPC {
                        Section {
                            ShopNPCNodeEntrance(name: shopNPC.name, makeCoordinator: shopNPC.makeCoordinator, greeting: shopNPC.greeting,
                                makeScriptedGuide: { scope in ShopNPCScriptedGuideSource(runtime: model, nodeID: nodeID, conversation: scope) }).id(shopNPC.identity)
                        }
                    }
                    if let story = storyDestination(node) { NavigationLink("playFree.story") { story } }
                    PlatformExternalMapHost(destination: .init(name: node.name ?? "", address: node.address,
                        latitude: node.latitude, longitude: node.longitude), scope: mediaScope, makeModel: makeExternalMaps)
                    FreeExplorationHeroPerkAndGame(node: node)
                    FreeExplorationVisitSteps(node: node)
                    if let storeDayModel { PlayStoreDayMerchantEntry(nodeID: nodeID, make: storeDayModel, makeExternalMaps: makeExternalMaps, mediaScope: mediaScope) }
                    // In-store games, redemption codes and missing evidence steps have no native flow yet;
                    // their placeholder notices are not shown.
                    if arrival?.offer(for: node.id) == nil, node.done != true, node.selfReported != true,
                       let task = FreeExplorationPresentation.evidenceTask(for: node, in: snapshot), let device {
                        PlayDeviceTaskSection(model: device, task: task, interaction: .init(context: context, current: { model.interactionContext }), onEvidence: { prepare($0, context: $1) })
                    }
                }
                if model.unresolved { Text(LocalizedStringKey(model.hasModeRecoveryBlock ? "playMode.recoveryBlocked" : "playFree.proof.pending")) }
                if let issue { PlayExperienceIssueView(issue: issue) }
            } else if model.phase == .loading || model.phase == .submitting { ProgressView("playx.loading") }
            else { CYEmptyState(systemImage: "storefront", "playFree.store.unavailable") }
        }.cyGroupedSurface()
        .refreshable { if model.phase != .loading && model.phase != .submitting { await model.load() } }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { Task { await model.load() } } label: { Label("playx.refresh", systemImage: "arrow.clockwise") }
                    .disabled(model.phase == .loading || model.phase == .submitting)
            }
        }
        .privacySensitive().cyPageTitle("playFree.store.title").accessibilityIdentifier("playFree.store.detail")
            .cyModalConfirm(
                isPresented: showingReview,
                title: appLocalized("playx.review", locale: .current),
                message: appLocalized("playFree.evidence.notice", locale: .current),
                cancelTitle: appLocalized("playx.cancel", locale: .current),
                confirmTitle: appLocalized("playFree.evidence.submit", locale: .current),
                onCancel: { showingReview = false; review = nil; model.cancelReview() },
                onConfirm: {
                    showingReview = false
                    guard let review else { return }
                    self.review = nil
                    Task { await model.submit(review) }
                }
            )
            .onChange(of: model.reward) { _, reward in
                guard let reward, reward["nodeId"].tolerantInteger == nodeID else { return }
                if let drop = PlayRewardDrop.fromReward(reward) {
                    storeToastMessage = drop.toastMessage(locale: locale)
                } else if let dispatched = PlayRandomDispatchedTask.fromResponse(reward) {
                    storeToastMessage = dispatched.revealTitle(locale: locale)
                }
            }
            .cyToast(verbatimMessage: $storeToastMessage)
            .onAppear { if arrival == nil { arrival = PlayArrivalService(runtime: model, location: arrivalLocation) } }
            .onDisappear { device?.cancel(); arrival?.cancel(); review = nil; model.cancelReview() }
    }
    private func prepare(_ evidence: PlayCompletionEvidence, context: PlayInteractionContext?) {
        guard let node, let snapshot = model.snapshot, FreeExplorationPresentation.evidenceTask(for: node, in: snapshot) != nil else { return }
        do { review = try model.review(nodeID: nodeID, evidence: evidence, context: context); showingReview = true; issue = nil }
        catch { issue = error as? PlayExperienceError ?? .invalidAction }
    }
}
/// Lock card for a story the player has not visited. The grid above stays the store browser.
@MainActor struct FreeExplorationLockCard: View {
    let node: PlayNode
    let snapshot: PlaySnapshot
    let arrival: PlayArrivalService?
    let context: PlayInteractionContext?
    var body: some View {
        Section {
            CYStatusChip("playFree.story.locked", tone: .neutral, systemImage: "lock.fill")
                .accessibilityLabel(Text("playFree.story.locked.a11y"))
                .accessibilityIdentifier("playFree.story.locked.\(node.id)")
            Text("playFree.story.lockedCard").font(.subheadline)
            if let hook = node.cardHookLong, !hook.isEmpty { Text(verbatim: hook) }
            if node.addressHidden != true, let address = node.address, !address.isEmpty { Text(verbatim: address) }
            if let hours = node.businessTime, !hours.isEmpty { LabeledContent("play.businessTime") { Text(verbatim: hours) } }
            if node.visitCheck == .scan {
                Text("playFree.story.scanUnlock")
            } else if node.visitCheck == .online {
                Text("playFree.story.unlock.scan")
            } else {
                Text("playFree.story.unlock.gps \(node.visitRadius ?? PlayArrivalPolicy.visitDefaultRadiusMeters)")
            }
            if let arrival {
                PlayArrivalControl(arrival: arrival, nodeID: node.id, context: context)
                FreeExplorationScanUnlock(arrival: arrival, node: node, context: context)
            }
        }
    }
}

/// MP fe-story-gate.js:34, :62-86: 扫码解锁 on a SCAN place; 改用扫码 on a GPS place once location failed or the
/// server asked for a scan. The camera returns one code; an empty read says 没有识别到码 and sends nothing.
@MainActor struct FreeExplorationScanUnlock: View {
    @Bindable var arrival: PlayArrivalService
    let node: PlayNode
    let context: PlayInteractionContext?
    @State private var scanning = false
    @State private var noCode = false

    private var isScanPlace: Bool { node.visitCheck == .scan || node.visitCheck == .online }
    private var fallbackOffered: Bool {
        guard arrival.nodeID == node.id else { return false }
        switch arrival.phase {
        case .locationUnavailable: return true
        case .rejected(let rejection): return rejection.reason == .scanRequired
        default: return false
        }
    }

    var body: some View {
        if arrival.scanOffer(for: node.id), isScanPlace || fallbackOffered {
            VStack(alignment: .leading, spacing: 8) {
                // A SCAN place has no 我已到达 control, so its result shows here.
                if arrival.offer(for: node.id) == nil, arrival.nodeID == node.id {
                    switch arrival.phase {
                    case .submitting: ProgressView("playArrival.submitting")
                    case .succeeded: Text("playArrival.succeeded").font(.body)
                    case .unknown:
                        Text("playFree.scan.unknown").font(.subheadline)
                        Button("playArrival.reread") { Task { await arrival.reread() } }
                    case .unavailable: Text("playFree.scan.retry").font(.subheadline)
                    case .rejected(let rejection):
                        if let message = rejection.message, !message.isEmpty { Text(verbatim: message).font(.body) }
                        else { Text(LocalizedStringKey(rejection.reason.localizationKey)).font(.body) }
                    default: EmptyView()
                    }
                }
                if noCode { Text("playFree.scan.noCode").font(.subheadline).foregroundStyle(CYColor.dangerText) }
                CYPillButton(LocalizedStringKey(isScanPlace ? "playFree.story.scanUnlock" : "playFree.scan.useScan"), systemImage: "qrcode.viewfinder") {
                    noCode = false
                    scanning = true
                }
                .disabled(arrival.isBusy || arrival.phase == .unknown || arrival.phase == .succeeded)
                .accessibilityIdentifier("playFree.scanUnlock.\(node.id)")
            }
            .sheet(isPresented: $scanning) {
                NativeQRScanner { code in
                    scanning = false
                    let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { noCode = true; return }
                    Task { await arrival.scanVisit(nodeID: node.id, code: trimmed, context: context) }
                }
            }
        }
    }
}

/// Offline or expired chapters, in the same card surface as the store browser.
@MainActor struct FreeExplorationArchiveCards: View {
    let model: PlayExperienceCoordinator
    @Environment(\.locale) private var locale
    var body: some View {
        if let archive = model.storyArchive {
            CYSectionHeader(model.storyArchiveSource == .expired ? "playFree.archive.expired" : "playFree.archive.offline")
            if let unlocked = archive.storyUnlocked, let total = archive.storyTotal {
                Text("playFree.story.unlocked.count \(unlocked) \(total)").font(.subheadline).monospacedDigit()
            }
            ForEach(archive.places) { place in
                VStack(alignment: .leading, spacing: 8) {
                    FreeExplorationStoreName(name: place.name).font(.headline)
                    if let time = place.visitTimeText {
                        Text("playFree.story.visitedOn \(FreeExplorationVisitDate.dayText(time, chinese: locale.language.languageCode?.identifier == "zh") ?? LocaleDisplay.civil(time, locale: locale))").font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(Array(place.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                        Text(verbatim: paragraph).font(.body)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cyDomainCard(radius: CYRadius.md, padding: CYSpacing.lg)
                .accessibilityIdentifier("playFree.archive.place.\(place.id)")
            }
            ForEach(archive.lockedPlaces) { place in
                HStack {
                    FreeExplorationStoreName(name: place.name).font(.headline)
                    Spacer()
                    CYStatusChip("playFree.story.locked", tone: .neutral, systemImage: "lock.fill")
                        .accessibilityLabel(Text("playFree.story.locked.a11y"))
                }
                .cyDomainCard(radius: CYRadius.md, padding: CYSpacing.lg)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// 「我已到达」. One control. The device scan/arrive row is hidden while this offer is up.
@MainActor struct PlayArrivalControl: View {
    @Bindable var arrival: PlayArrivalService
    let nodeID: Int
    let context: PlayInteractionContext?
    /// MP fe-story-gate.js:15, :38-46: the first free-exploration visit on this page explains the one location read.
    @State private var askingPurpose = false
    @AppStorage("play.freeVisit.purposeShown") private var purposeShown = false
    var body: some View {
        if let kind = arrival.offer(for: nodeID) {
            VStack(alignment: .leading, spacing: 8) {
                switch kind {
                case .start: Text("playArrival.start.hint").font(.subheadline)
                case .stationTap: Text("playArrival.station.hint").font(.subheadline)
                case .freeVisit:
                    Text("playArrival.visit.hint \(PlayArrivalPolicy.visitDefaultRadiusMeters)").font(.subheadline)
                }
                switch arrival.phase {
                case .locating: ProgressView("playArrival.locating")
                case .submitting: ProgressView("playArrival.submitting")
                case .succeeded: Text("playArrival.succeeded").font(.body)
                case .rejected(let rejection):
                    if let message = rejection.message, !message.isEmpty { Text(verbatim: message).font(.body) }
                    else { Text(LocalizedStringKey(rejection.reason.localizationKey)).font(.body) }
                    if let distance = rejection.distanceMeters { Text("playArrival.distance \(distance)").font(.subheadline) }
                case .unknown:
                    Text("playArrival.unknown").font(.subheadline)
                    Button("playArrival.reread") { Task { await arrival.reread() } }
                case .unavailable: Text("playArrival.unavailable").font(.subheadline)
                case .locationUnavailable: Text("playArrival.location.unavailable").font(.subheadline)
                case .idle: EmptyView()
                }
                CYPillButton("playArrival.action", systemImage: "location.fill") {
                    if kind == .freeVisit, !purposeShown { askingPurpose = true; return }
                    Task { await arrival.arrive(nodeID: nodeID, context: context) }
                }
                .cySheet(isPresented: $askingPurpose) {
                    CYSheet("playFree.visit.purposeTitle") {
                        EmptyView()
                    } footer: {
                        VStack(spacing: CYDS.Space.x2) {
                            Button("playFree.visit.purposeConfirm") {
                                askingPurpose = false
                                purposeShown = true
                                Task { await arrival.arrive(nodeID: nodeID, context: context) }
                            }
                            .buttonStyle(.cy(.primary, .l))
                            Button("action.cancel") { askingPurpose = false }
                                .buttonStyle(.cy(.secondary, .l))
                        }
                    }
                }
                .disabled(arrival.isBusy || arrival.phase == .unknown || arrival.phase == .succeeded)
                .accessibilityIdentifier("playArrival.action")
            }
        }
    }
}

struct FreeExplorationVisitSteps: View {
    let node: PlayNode
    var body: some View {
        Section("playx.merchant.steps") {
            VStack(alignment: .leading, spacing: 2) {
                Label("playx.merchant.scan", systemImage: node.arrived == true ? "checkmark.circle" : "circle")
                Text("playx.merchant.scan.detail").font(.caption).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Label("playx.merchant.photo", systemImage: node.selfReported == true ? "checkmark.circle" : "circle")
                if node.arrived == true {
                    if let requirement = node.photoRequirement, !requirement.isEmpty { Text(verbatim: requirement).font(.caption).foregroundStyle(.secondary) }
                    else { Text("playx.merchant.photo.default").font(.caption).foregroundStyle(.secondary) }
                } else {
                    Text("playx.merchant.photo.locked").font(.caption).foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Label("playx.merchant.verify", systemImage: node.done == true ? "checkmark.circle" : "circle")
                Text("playx.merchant.verify.detail").font(.caption).foregroundStyle(.secondary)
            }
            Text("playx.merchant.notice").font(.footnote)
            if node.arrived == true, let rule = node.playerRuleInstructions { Text(verbatim: rule).font(.footnote) }
        }
        Section("playx.merchant.reference") {
            LabeledContent("playx.merchant.onsite") {
                Text(LocalizedStringKey(node.crowded == true ? "playx.merchant.crowd.queue" : (node.crowded == false ? "playx.merchant.crowd.go" : "playx.merchant.crowd.unknown")))
            }
            LabeledContent("playx.merchant.stat.load") { Text(verbatim: PlayNode.formatQueueCount(node.inStoreLoad)) }
            LabeledContent("playx.merchant.stat.perHour") { Text(verbatim: Self.formatStat(node.servicePerHour)) }
            LabeledContent("playx.merchant.stat.wait") { Text(verbatim: PlayNode.formatQueueCount(node.expectedWaitMinutes)) }
            if node.quantityUnavailable == true {
                Text("playx.merchant.degraded.quantity").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
    static func formatStat(_ value: Double?) -> String {
        PlayNode.formatQueueRate(value)
    }
}

/// Ordinary Activity → Play uses a read-only reader when no runtime factory is granted.
@MainActor struct FreeExplorationReadStoreView: View {
    let nodeID: Int
    let model: PlayViewModel
    var body: some View {
        List {
            if let snapshot = model.visibleSnapshot, snapshot.result.mode == 2, snapshot.availability != .registrationRequired,
               let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }) {
                Section {
                    FreeExplorationStoreName(name: node.name).cyText(.sheetTitle)
                    Text(LocalizedStringKey(FreeExplorationPresentation.state(of: node, in: snapshot).titleKey))
                }
                if snapshot.isStoryLocked(node) {
                    Section {
                        CYStatusChip("playFree.story.locked", tone: .neutral, systemImage: "lock.fill")
                            .accessibilityLabel(Text("playFree.story.locked.a11y"))
                        Text("playFree.story.lockedCard")
                    }
                } else if !snapshot.isLocked(node) {
                    if node.addressHidden != true, let address = node.address { Text(verbatim: address) }
                    if let hours = node.businessTime { LabeledContent("play.businessTime") { Text(verbatim: hours) } }
                    if let story = node.storyText { Section("playFree.story") { Text(verbatim: story) } }
                    FreeExplorationVisitSteps(node: node)
                }
                Button("play.refresh") { Task { await model.load(keepingReceipt: true) } }
            } else if model.isLoading { ProgressView("play.loading") }
            else { Text("playFree.store.unavailable") }
        }.cyGroupedSurface().privacySensitive().cyPageTitle("playFree.store.title").accessibilityIdentifier("playFree.read.store")
    }
}

/// mp-journey r3: MP `fx-hero` ⑤ 本店权益 and ③ 本站游戏 (kind, title, duration / players, 怎么玩 steps, 需要准备).
/// Only fields the server sent; a section with nothing to say is not drawn (MP `_heroView`).
struct FreeExplorationHeroPerkAndGame: View {
    let node: PlayNode

    var body: some View {
        if let perkName = node.perk?.name, !perkName.isEmpty {
            Section("playFree.hero.perk") {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: perkName).font(.headline)
                        if let rule = node.perk?.redeemRule, !rule.isEmpty {
                            Text(verbatim: rule).font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Text("playFree.hero.perk.defaultRule").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "gift")
                }
            }
        }
        if let title = node.gameTitle, !title.isEmpty {
            Section {
                Text(verbatim: title).font(.headline)
                if let minutes = node.durationMinutes, minutes > 0 {
                    Label { Text("playFree.hero.minutes \(minutes)") } icon: { Image(systemName: "clock") }
                        .font(.subheadline)
                }
                if let players = node.players, !players.isEmpty {
                    Label { Text(verbatim: players) } icon: { Image(systemName: "person.2") }
                        .font(.subheadline)
                }
                let steps = Self.steps(node.playerRuleInstructions)
                if !steps.isEmpty {
                    Text("playFree.hero.howTo").font(.subheadline.weight(.semibold))
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: "\(index + 1).").monospacedDigit().foregroundStyle(.secondary)
                            Text(verbatim: step)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let materials = node.requiredMaterials, !materials.isEmpty {
                    Text("playFree.hero.materials").font(.subheadline.weight(.semibold))
                    Text(verbatim: materials)
                }
            } header: {
                gameHeader
            }
        }
    }

    @ViewBuilder private var gameHeader: some View {
        switch node.validationMethod {
        case 2: Text("playFree.hero.game.photo")
        case 1, 3: Text("playFree.hero.game.quiz")
        case 4: Text("playFree.hero.game.checkIn")
        default: Text("playFree.hero.game")
        }
    }

    /// MP: the rule text split by line breaks, blank lines dropped.
    static func steps(_ text: String?) -> [String] {
        guard let text else { return [] }
        return text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

/// MP pages/play/components/fragment + fe-story-visit.js:48 `fragmentTitle`.
struct FreeExplorationFragment: Identifiable, Equatable {
    let id: Int
    let step: String
    let text: String
    /// 「第 N 个到访 · 店名」 with story locks (N = places visited), else 「我的第 N 步 · 店名」 (N = places done).
    static func make(nodeID: Int, snapshot: PlaySnapshot) -> FreeExplorationFragment? {
        guard snapshot.result.mode == PlayGameplayMode.freeExploration.rawValue,
              let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }),
              let text = node.fragmentText?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let nodes = snapshot.visibleNodes
        let storyGate = nodes.contains { $0.storyLocked != nil }
        let lead: String
        if storyGate {
            let visited = max(1, nodes.filter { snapshot.isVisited($0) || $0.id == nodeID }.count)
            lead = W8Text.t("第 \(visited) 个到访", "Visit no. \(visited)")
        } else {
            let done = max(1, nodes.filter { snapshot.isDone($0) || $0.gameDone == true || $0.id == nodeID }.count)
            lead = W8Text.t("我的第 \(done) 步", "My step \(done)")
        }
        return FreeExplorationFragment(id: nodeID, step: lead + " · " + (node.name ?? ""), text: text)
    }
}

/// 故事碎片 · {step}, the fragment text and 轻触收下. Flips in once; under Reduce Motion it simply appears.
struct FreeExplorationFragmentCard: View {
    let fragment: FreeExplorationFragment
    let onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flipped = false
    var body: some View {
        Button(action: onDone) {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text("playFree.fragment.step \(fragment.step)").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                Text(verbatim: fragment.text).cyText(.body).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("playFree.fragment.take").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(CYSpacing.xl)
            .background(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).fill(CYColor.bgRaised))
            .rotation3DEffect(.degrees(flipped || reduceMotion ? 0 : 90), axis: (x: 0, y: 1, z: 0))
            .opacity(flipped || reduceMotion ? 1 : 0)
        }
        .buttonStyle(.plain)
        .padding(CYSpacing.pageHorizontal)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("playFree.fragment.take"))
        .accessibilityIdentifier("playFree.fragment")
        .onAppear {
            guard !reduceMotion else { flipped = true; return }
            withAnimation(CYMotion.morph) { flipped = true }
        }
        .sensoryFeedback(.success, trigger: flipped)
    }
}
