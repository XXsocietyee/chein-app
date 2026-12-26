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
    /// Player role label (`今晚身份 · roleName`) when assigned in cast/team state.
    var roleName: String? = nil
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
                // At accessibility text sizes the pack's printed name cannot grow, so the head stands above it in full.
                if packOpen || skipsPack || typeSize.isAccessibilitySize || presentation.stores.isEmpty || snapshot.availability == .registrationRequired {
                    passHead(presentation)
                }
                if snapshot.availability == .registrationRequired { Text("playFree.registrationRequired") }
                else if !packOpen && !skipsPack && !presentation.stores.isEmpty {
                    FreeExplorationFoilPack(
                        topicName: snapshot.result.topicName ?? "",
                        chapterCount: snapshot.result.chapters.count,
                        storeCount: presentation.stores.count,
                        tearing: tearing,
                        onOpen: { openPack(count: presentation.stores.count) }
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x6)
                    .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                } else {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        // MP `fx-lhd__t` 探索节点 (hidden for a perk-only topic).
                        if !FreeExplorationStoryFacts(snapshot: snapshot).isPerkOnly { CYSectionHeader("playFree.nodes.header") }
                        if stores.isEmpty { CYEmptyState(systemImage: "storefront", "playFree.stores.empty") }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYDS.Space.x3), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: CYDS.Space.x3) {
                            ForEach(Array(stores.enumerated()), id: \.element.id) { index, node in
                                let revealed = !dealing || index < dealt
                                storeCard(node: node, index: index)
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

    private func storeCard(node: PlayNode, index: Int) -> some View {
        // At accessibility sizes the words stand under the photo in full; on the photo they would be cut.
        let wordsBelow = typeSize.isAccessibilitySize
        let isDone = snapshot.isDone(node)
        return Button { onSelect(node.id) } label: {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                storePhoto(node: node, index: index, wordsBelow: wordsBelow)
                if wordsBelow {
                    if let label = Self.chapterLabel(for: node, in: snapshot) { label.cyText(.micro).foregroundStyle(CYDS.Tone.text2) }
                    storeWords(node, isDone: isDone, onPhoto: false)
                    if !isDone, let open = node.openStatus, !open.isEmpty {
                        Text(verbatim: open).cyText(.micro).foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("playFree.store.\(node.id)")
    }

    private func storePhoto(node: PlayNode, index: Int, wordsBelow: Bool) -> some View {
        let isDone = snapshot.isDone(node)
        let resolved = PlayStationImageResolver.station(for: node, in: snapshot.result)
        let imageURL = resolved.source.flatMap { QuestifyCardArtwork.safeURL(PlayStationImageResolver.secured($0)) }
        let fallback = Self.fallbackArtwork(at: index)
        let openDotColor: Color = Self.isStoreOpen(node.openStatus) ? CYDS.Tone.success : CYDS.Tone.text3
        return Color.clear
                .aspectRatio(0.78, contentMode: .fit)
                .overlay {
                    ZStack {
                        fallback.resizable().scaledToFill()
                        if let imageURL {
                            CYAsyncImage(url: imageURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: { Color.clear }
                        }
                    }
                    .saturation(isDone ? 0 : 1)
                    .brightness(isDone ? -0.18 : 0)
                }
                .overlay {
                    LinearGradient(
                        colors: [Color.black.opacity(0.08), Color.black.opacity(0.28), Color.black.opacity(0.88)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .overlay { if node.locked == true { FreeExplorationTileLock() } }
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 6) {
                        if !wordsBelow, let label = Self.chapterLabel(for: node, in: snapshot) {
                            label
                                .cyText(.micro, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.onMedia)
                                .lineLimit(1)
                                .padding(.horizontal, CYDS.Space.x2)
                                .padding(.vertical, CYDS.Space.x1)
                                .background(Color.black.opacity(0.52), in: Capsule())
                        }
                        if !wordsBelow, !isDone, let open = node.openStatus, !open.isEmpty {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(openDotColor)
                                    .frame(width: 6, height: 6)
                                    .accessibilityHidden(true)
                                Text(verbatim: open)
                                    .cyText(.micro)
                                    .foregroundStyle(CYDS.Tone.onMedia.opacity(0.92))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(Color.black.opacity(0.46), in: Capsule())
                        }
                        if snapshot.isStoryLocked(node) {
                            Label("playFree.story.locked", systemImage: "lock.fill")
                                .cyText(.micro, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.onMedia)
                                .padding(.horizontal, CYDS.Space.x2)
                                .padding(.vertical, CYDS.Space.x1)
                                .background(Color.black.opacity(0.56), in: Capsule())
                                .accessibilityLabel(Text("playFree.story.locked.a11y"))
                                .accessibilityIdentifier("playFree.story.locked.\(node.id)")
                        } else if node.visitedByTeam == true {
                            Label("playFree.story.visitedByTeam", systemImage: "person.2")
                                .cyText(.micro, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.onMedia)
                                .padding(.horizontal, CYDS.Space.x2)
                                .padding(.vertical, CYDS.Space.x1)
                                .background(Color.black.opacity(0.56), in: Capsule())
                        }
                    }
                    .padding(CYDS.Space.x3)
                }
                .overlay(alignment: .topTrailing) {
                    if isDone {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark")
                                .cyText(.micro, weight: .bold)
                                .accessibilityHidden(true)
                            Text(verbatim: W8Text.t("已完成", "Done"))
                                .cyText(.micro, weight: .bold)
                        }
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .background(Color.white.opacity(0.92), in: Capsule())
                        .padding(CYDS.Space.x3)
                    } else if node.crowded == true {
                        Text(verbatim: Self.crowdBadgeText(for: node))
                            .cyText(.micro, weight: .bold)
                            .foregroundStyle(Color.black)
                            .lineLimit(1)
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(Color.white.opacity(0.92), in: Capsule())
                            .padding(CYDS.Space.x3)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if !wordsBelow {
                        storeWords(node, isDone: isDone, onPhoto: true).lineLimit(2).padding(CYDS.Space.x3)
                    }
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    /// White only on the photo; below it the words stand on the page and follow light and dark.
    private func storeWords(_ node: PlayNode, isDone: Bool, onPhoto: Bool) -> some View {
        let ink = onPhoto ? CYDS.Tone.onMedia : CYDS.Tone.text
        return VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            FreeExplorationStoreName(name: node.playerName)
                .cyText(.cardTitle)
                .foregroundStyle(isDone ? CYDS.Tone.text2 : ink)
            if let title = node.gameTitle, !title.isEmpty {
                Text(verbatim: title)
                    .cyText(.caption)
                    .foregroundStyle(onPhoto ? ink.opacity(0.72) : CYDS.Tone.text2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func fallbackArtwork(at index: Int) -> Image {
        switch abs(index) % 3 {
        case 1: return MPAsset.BannerCover.feCoffee
        case 2: return MPAsset.BannerCover.feCraft
        default: return MPAsset.BannerCover.feNight
        }
    }

    private static func isStoreOpen(_ status: String?) -> Bool {
        guard let status else { return false }
        let lower = status.lowercased()
        // Server status token 营业中 ("open"), spelled as escapes: it is matched, never shown.
        return status.contains("\u{8425}\u{4E1A}\u{4E2D}") || lower.contains("open")
    }

    private static func crowdBadgeText(for node: PlayNode) -> String {
        if let mins = node.expectedWaitMinutes, mins > 0 {
            return W8Text.t("约 \(mins) 分钟", "~\(mins)m wait")
        }
        return W8Text.t("排队中", "Busy")
    }
}

/// Interactive vertical metallic foil booster pack (MP `.fx-pack` + `PackOpeningIntro` cues):
/// diagonal laser-foil shimmer sweep, tactile metallic crimps, graduated
/// ratchet tear haptics, and clean top crimp-strip detachment.
@MainActor private struct FreeExplorationFoilPack: View {
    let topicName: String
    let chapterCount: Int
    let storeCount: Int
    let tearing: Bool
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tearPct: CGFloat = 0
    @State private var isDragging = false
    @State private var stripDetached = false
    @State private var lastHapticStep = 0

    private let packWidth: CGFloat = 250
    private let packHeight: CGFloat = 430
    private var topStripHeight: CGFloat { packHeight * 0.12 }
    private var bottomStripHeight: CGFloat { packHeight * 0.05 }
    private var effectiveTear: CGFloat { (tearing || stripDetached) ? 1 : tearPct }
    private var showBurst: Bool { effectiveTear > 0.55 }

    var body: some View {
        ZStack {
            if showBurst && !reduceMotion {
                burstRays
            }
            Button {
                CYHaptics.impactHeavy.play()
                if !reduceMotion {
                    withAnimation(CYMotion.morph) { stripDetached = true }
                } else {
                    stripDetached = true
                }
                onOpen()
            } label: {
                ZStack(alignment: .top) {
                    packBody
                    if effectiveTear > 0.01 {
                        tearMouth
                        tearEnergySeam
                    }
                    topCrimpStrip
                }
                .frame(width: packWidth, height: packHeight)
                .rotation3DEffect(
                    .degrees(reduceMotion ? 0 : Double(effectiveTear) * 8.5),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.45
                )
                .rotationEffect(.degrees(packRotation))
                .scaleEffect(tearing && !reduceMotion ? 1.06 : (isDragging && !reduceMotion ? 1.02 : 1))
                .opacity(tearing ? 0 : 1)
                .cyMotion(.morph, value: tearing)
                .cyMotion(.morph, value: isDragging)
            }
            .buttonStyle(CYPackSquashButtonStyle(enabled: !reduceMotion))
            .simultaneousGesture(tearDragGesture)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityLabel(Text("playFree.pack.open"))
            .accessibilityValue(Text(verbatim: topicName))
            .accessibilityIdentifier("playFree.pack.open")
        }
    }

    private var packRotation: Double {
        guard !reduceMotion else { return 0 }
        if tearing || stripDetached { return -1.5 }
        if isDragging { return -1.0 + Double(tearPct) * 2.5 }
        return -3.2
    }

    private var packBody: some View {
        ZStack(alignment: .topLeading) {
            foilSurface
            foilFoldLines
            laserFoilShimmer
            metallicSheen
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                Text(verbatim: topicName)
                    .cyText(.display)
                    .foregroundStyle(Color.black)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                    .multilineTextAlignment(.leading)
                if chapterCount > 0 {
                    Text("playFree.meta.chaptersStores \(chapterCount) \(storeCount)")
                        .cyText(.label)
                        .foregroundStyle(Color.black.opacity(0.82))
                } else {
                    Text("playFree.meta.stores \(storeCount)")
                        .cyText(.label)
                        .foregroundStyle(Color.black.opacity(0.82))
                }
                Spacer(minLength: 0)
                HStack {
                    Spacer(minLength: 0)
                    ctaHintCapsule
                    Spacer(minLength: 0)
                }
            }
            .padding(.top, packHeight * 0.24)
            .padding(.bottom, bottomStripHeight + CYDS.Space.x5)
            .padding(.horizontal, CYDS.Space.x5)

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                bottomCrimpStrip
            }
        }
        .frame(width: packWidth, height: packHeight)
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.62),
                            CYNight.foilC.opacity(0.42),
                            CYNight.lanternHot.opacity(0.46),
                            Color.white.opacity(0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        }
        .modifier(CYPackLiveDetail(active: !reduceMotion && !tearing && !isDragging))
    }

    private var topCrimpStrip: some View {
        let detached = tearing || stripDetached
        return ZStack(alignment: .bottom) {
            foilSurface
                .frame(width: packWidth, height: packHeight, alignment: .top)
                .frame(width: packWidth, height: topStripHeight, alignment: .top)
                .clipped()
            LinearGradient(
                colors: [Color.white.opacity(0.32), Color.clear, Color.black.opacity(0.18)],
                startPoint: .top,
                endPoint: .bottom
            )
            crimpSeamLines(height: topStripHeight)
            tearPerforationLine
        }
        .frame(width: packWidth, height: topStripHeight)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: CYDS.Radius.inner, topTrailingRadius: CYDS.Radius.inner, style: .continuous))
        .offset(
            x: detached ? 290 : effectiveTear * 225,
            y: detached ? -42 : -effectiveTear * 16
        )
        .rotationEffect(.degrees(detached ? 18 : Double(effectiveTear) * 9), anchor: .bottomTrailing)
        .opacity(detached ? 0 : Double(max(0, 1 - effectiveTear * 0.72)))
        .cyMotion(.exit, value: detached)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var bottomCrimpStrip: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.08)
            crimpSeamLines(height: bottomStripHeight)
            Divider()
        }
        .frame(width: packWidth, height: bottomStripHeight)
        .accessibilityHidden(true)
    }

    private func crimpSeamLines(height: CGFloat) -> some View {
        Canvas { context, size in
            var y: CGFloat = 5
            while y < size.height - 3 {
                var line = Path()
                line.move(to: CGPoint(x: 4, y: y))
                line.addLine(to: CGPoint(x: size.width - 4, y: y))
                context.stroke(line, with: .color(Color.white.opacity(0.42)), lineWidth: 1)
                y += 6
            }
        }
        .frame(width: packWidth, height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var foilFoldLines: some View {
        Canvas { context, size in
            var leftFold = Path()
            leftFold.move(to: CGPoint(x: 8, y: topStripHeight))
            leftFold.addLine(to: CGPoint(x: 22, y: size.height - bottomStripHeight))
            var rightFold = Path()
            rightFold.move(to: CGPoint(x: size.width - 8, y: topStripHeight))
            rightFold.addLine(to: CGPoint(x: size.width - 22, y: size.height - bottomStripHeight))
            let style = StrokeStyle(lineWidth: 4, lineCap: .round)
            context.stroke(leftFold, with: .color(Color.black.opacity(0.10)), style: style)
            context.stroke(rightFold, with: .color(Color.black.opacity(0.10)), style: style)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var tearPerforationLine: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 0.5))
            path.addLine(to: CGPoint(x: packWidth, y: 0.5))
        }
        .stroke(Color.black.opacity(0.38), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
        .frame(width: packWidth, height: 1)
        .accessibilityHidden(true)
    }

    private var tearMouth: some View {
        FoilTearTeethShape()
            .fill(Color.black.opacity(0.88))
            .frame(width: packWidth, height: 26)
            .frame(width: max(0, packWidth * effectiveTear), height: 26, alignment: .leading)
            .clipped()
            .offset(y: topStripHeight - 6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var tearEnergySeam: some View {
        let glowStrength = min(1.0, Double(effectiveTear) * 1.4)
        return Capsule()
            .fill(
                LinearGradient(
                    colors: [
                        CYNight.lanternHot.opacity(0.85 * glowStrength),
                        Color.white.opacity(0.95 * glowStrength),
                        CYNight.foilC.opacity(0.75 * glowStrength)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: max(8, packWidth * effectiveTear), height: showBurst ? 4 : 2)
            .blur(radius: showBurst ? 3.5 : 1.5)
            .frame(width: packWidth, alignment: .leading)
            .offset(y: topStripHeight - 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var ctaHintCapsule: some View {
        HStack(spacing: CYDS.Space.x2) {
            Text(verbatim: W8Text.t("向右滑动撕开卡包", "Swipe right to tear open"))
                .cyText(.label)
            Image(systemName: "chevron.right.2")
                .cyText(.micro, weight: .bold)
                .accessibilityHidden(true)
        }
        .foregroundStyle(CYDS.Tone.onMedia)
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x2)
        .background(Color.black.opacity(0.74), in: Capsule())
    }

    private var foilSurface: some View {
        MPAsset.Other.packFoil
            .resizable()
            .scaledToFill()
            .accessibilityHidden(true)
    }

    /// Diagonal laser-foil shimmer sweep inspired by holographic booster packs.
    private var laserFoilShimmer: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || tearing)) { context in
            let elapsed = context.date.timeIntervalSinceReferenceDate
            let cycle = (elapsed.truncatingRemainder(dividingBy: 3.4)) / 3.4
            let sweep = reduceMotion ? 0.42 : (isDragging ? Double(tearPct) : cycle)
            let travel = -packWidth * 0.85 + CGFloat(sweep) * packWidth * 2.7
            LinearGradient(
                colors: [
                    Color.clear,
                    CYNight.foilC.opacity(isDragging ? 0.34 : 0.20),
                    Color.white.opacity(isDragging ? 0.56 : 0.36),
                    CYNight.lanternHot.opacity(isDragging ? 0.36 : 0.22),
                    CYNight.ember.opacity(isDragging ? 0.20 : 0.10),
                    Color.clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: packWidth * 0.58, height: packHeight * 1.45)
            .rotationEffect(.degrees(22))
            .offset(x: travel)
            .blendMode(.plusLighter)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var metallicSheen: some View {
        LinearGradient(
            colors: [
                Color.white.opacity(0),
                Color.white.opacity(isDragging ? 0.36 : 0.18),
                CYDS.Tone.accent.opacity(isDragging ? 0.20 : 0.08),
                Color.white.opacity(0)
            ],
            startPoint: UnitPoint(x: 0.1 + effectiveTear * 0.4, y: 0),
            endPoint: UnitPoint(x: 0.9 + effectiveTear * 0.4, y: 1)
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var burstRays: some View {
        ZStack {
            RadialGradient(
                colors: [
                    CYNight.lanternHot.opacity(0.42),
                    Color.white.opacity(0.28),
                    Color.clear
                ],
                center: .center,
                startRadius: 20,
                endRadius: 215
            )
            .frame(width: 360, height: 360)
            ForEach(0..<10, id: \.self) { index in
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.72), Color.white.opacity(0)],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 4, height: 150)
                    .offset(y: -100)
                    .rotationEffect(.degrees(Double(index) * 36))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.opacity)
    }

    private var tearDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    lastHapticStep = 0
                    CYHaptics.impactLight.play()
                }
                let progress = max(0, min(1, value.translation.width / 170))
                tearPct = progress
                let step = tearHapticStep(for: progress)
                if step > lastHapticStep {
                    lastHapticStep = step
                    if step >= 3 {
                        CYHaptics.impactMedium.play()
                    } else {
                        CYHaptics.impactRigid.play()
                    }
                }
            }
            .onEnded { value in
                let shouldTear = tearPct > 0.55 || abs(value.translation.width) > 96
                isDragging = false
                lastHapticStep = 0
                if shouldTear {
                    CYHaptics.impactHeavy.play()
                    withAnimation(reduceMotion ? nil : CYMotion.morph) {
                        tearPct = 1
                        stripDetached = true
                    }
                    onOpen()
                } else {
                    CYHaptics.impactLight.play()
                    withAnimation(reduceMotion ? nil : CYMotion.morph) { tearPct = 0 }
                }
            }
    }

    private func tearHapticStep(for progress: CGFloat) -> Int {
        if progress >= 0.78 { return 4 }
        if progress >= 0.55 { return 3 }
        if progress >= 0.36 { return 2 }
        if progress >= 0.18 { return 1 }
        return 0
    }
}

/// Irregular jagged tear mouth revealed as the top crimp strip peels away.
private struct FoilTearTeethShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        let teeth = 14
        let step = rect.width / CGFloat(teeth)
        for index in stride(from: teeth, through: 1, by: -1) {
            let xMid = (CGFloat(index) - 0.5) * step
            let xLeft = CGFloat(index - 1) * step
            let depth: CGFloat = index.isMultiple(of: 2) ? rect.height : rect.height * 0.68
            path.addLine(to: CGPoint(x: xMid, y: depth))
            path.addLine(to: CGPoint(x: xLeft, y: rect.height * 0.35))
        }
        path.closeSubpath()
        return path
    }
}

/// MP `.fx-ring`: segmented completion ring with 1 arc per store, 10° gaps, green completed arcs.
private struct FreeExplorationSegmentedRing: View {
    let done: Int
    let total: Int

    var body: some View {
        let count = max(1, total)
        let gapDegrees: Double = count > 1 ? 10 : 0
        let stepDegrees = 360.0 / Double(count)
        let arcFraction = max(0.02, (stepDegrees - gapDegrees) / 360.0)
        ZStack {
            ForEach(0..<count, id: \.self) { index in
                let startAngle = -90.0 + Double(index) * stepDegrees + gapDegrees / 2
                Circle()
                    .trim(from: 0, to: arcFraction)
                    .stroke(
                        index < done ? CYDS.Tone.success : CYDS.Tone.text.opacity(0.2),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .rotationEffect(.degrees(startAngle))
            }
            VStack(spacing: 1) {
                Text(verbatim: "\(done)/\(total)")
                    .cyText(.cardTitle, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .cyNumericRoll(Double(done))
                Text(verbatim: W8Text.t("已完成", "Done"))
                    .cyText(.micro)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .frame(width: 72, height: 72)
    }
}

/// Full-screen ambient blurred cover backdrop (MP `.fx-bg`) with animated dark veil.
private struct FreeExplorationAmbientBackdrop: View {
    let imageURL: URL?
    let opened: Bool

    var body: some View {
        ZStack {
            MPAsset.BannerCover.feNight
                .resizable()
                .scaledToFill()
            if let imageURL {
                CYAsyncImage(url: imageURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
        }
        .scaleEffect(1.18)
        .blur(radius: 36)
        .overlay {
            Color.black
                .opacity(opened ? 0.82 : 0.45)
                .cyMotion(.smooth, value: opened)
        }
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 3D perspective collector card box (ported from Flutter `card_box_3d.dart` + `card_box_geometry.dart`):
/// true 6 pt 3D spine edge bevel visible only when edge-on (8°..172°), drag-to-tilt specular foil sheen,
/// subtle idle hover & micro-sway, and tap-or-drag flip snapping cleanly to 0° / 180°.
/// Respects `@Environment(\.accessibilityReduceMotion)` (pauses idle motion and uses fade swap).
@MainActor struct CYFreeExplore3DCardBox<Front: View, Back: View>: View {
    let width: CGFloat
    let height: CGFloat
    var dimmed: Bool = false
    private let front: Front
    private let back: Back

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ry: Double = 0
    @State private var dragStartRy: Double?
    @State private var tiltX: Double = 0
    @State private var isDragging = false
    @State private var lastShownBack = false

    private let spineThickness: CGFloat = 6.0

    init(
        width: CGFloat = 240,
        height: CGFloat = 310,
        dimmed: Bool = false,
        @ViewBuilder front: () -> Front,
        @ViewBuilder back: () -> Back
    ) {
        self.width = width
        self.height = height
        self.dimmed = dimmed
        self.front = front()
        self.back = back()
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || isDragging)) { context in
            let t = (reduceMotion || isDragging) ? 0.0 : context.date.timeIntervalSinceReferenceDate
            let idleBobY: CGFloat = (reduceMotion || isDragging) ? 0 : CGFloat(sin(t * 1.45) * 3.5)
            let idleSwayY: Double = (reduceMotion || isDragging) ? 0 : sin(t * 0.95) * 2.4
            let idleTiltX: Double = (reduceMotion || isDragging) ? 0 : cos(t * 0.85) * 1.4
            let effectiveRy = reduceMotion ? ry : (ry + idleSwayY)
            let effectiveTiltX = reduceMotion ? 0 : (tiltX + idleTiltX)
            let showingBack = Self.showsBack(effectiveRy)
            let showingSpine = !reduceMotion && Self.edgeOn(effectiveRy)
            let sheenPhase = Self.sheenProgress(ry: effectiveRy, tiltX: effectiveTiltX, time: t, dragging: isDragging, reduceMotion: reduceMotion)

            cardStage(
                effectiveRy: effectiveRy,
                effectiveTiltX: effectiveTiltX,
                idleBobY: idleBobY,
                showingBack: showingBack,
                showingSpine: showingSpine,
                sheenPhase: sheenPhase
            )
        }
        .contentShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .onTapGesture { flipByTap() }
        .gesture(dragFlipGesture)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { flipByTap() }
    }

    private func cardStage(
        effectiveRy: Double,
        effectiveTiltX: Double,
        idleBobY: CGFloat,
        showingBack: Bool,
        showingSpine: Bool,
        sheenPhase: CGFloat
    ) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let rad = effectiveRy * .pi / 180.0
        let spineVisibleWidth = max(2.0, spineThickness * CGFloat(abs(sin(rad))))
        let spineOnLeading = sin(rad) >= 0

        return ZStack {
            if showingSpine {
                spineEdgeBar(width: spineVisibleWidth)
                    .frame(width: width + spineVisibleWidth, alignment: spineOnLeading ? .leading : .trailing)
            }
            ZStack {
                if showingBack {
                    back
                        .frame(width: width, height: height)
                        .scaleEffect(x: reduceMotion ? 1 : -1, y: 1)
                } else {
                    front
                        .frame(width: width, height: height)
                }
                specularSheenOverlay(phase: sheenPhase, active: isDragging)
            }
            .frame(width: width, height: height)
            .clipShape(cardShape)
            .overlay {
                cardShape.strokeBorder(
                    bevelRimGradient(ry: effectiveRy),
                    lineWidth: showingSpine ? 1.5 : 1.0
                )
            }
        }
        .shadow(
            color: Color.black.opacity(isDragging ? 0.56 : 0.42),
            radius: isDragging ? 22 : 16,
            x: reduceMotion ? 0 : CGFloat(sin(rad)) * -8,
            y: isDragging ? 14 : 10
        )
        .rotation3DEffect(
            .degrees(reduceMotion ? 0 : effectiveRy),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.42
        )
        .rotation3DEffect(
            .degrees(effectiveTiltX),
            axis: (x: 1, y: 0, z: 0),
            perspective: 0.42
        )
        .offset(y: idleBobY)
        .saturation(dimmed ? 0 : 1)
        .brightness(dimmed ? -0.18 : 0)
    }

    private func spineEdgeBar(width barWidth: CGFloat) -> some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.42),
                        CYDS.Tone.raised,
                        CYDS.Tone.card,
                        CYNight.lanternHot.opacity(0.32),
                        CYDS.Tone.bg
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: barWidth, height: max(0, height - CYDS.Radius.card * 1.4))
            .overlay {
                Capsule()
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.5)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func bevelRimGradient(ry: Double) -> LinearGradient {
        let shift = CGFloat(sin(ry * .pi / 180.0)) * 0.25
        return LinearGradient(
            colors: [
                Color.white.opacity(isDragging ? 0.42 : 0.26),
                CYNight.lanternHot.opacity(isDragging ? 0.34 : 0.16),
                Color.white.opacity(0.08),
                Color.white.opacity(0.20)
            ],
            startPoint: UnitPoint(x: 0.15 + shift, y: 0),
            endPoint: UnitPoint(x: 0.85 - shift, y: 1)
        )
    }

    private func specularSheenOverlay(phase: CGFloat, active: Bool) -> some View {
        let travel = -width * 0.95 + phase * width * 2.9
        return LinearGradient(
            colors: [
                Color.clear,
                CYNight.lanternHot.opacity(active ? 0.24 : 0.11),
                Color.white.opacity(active ? 0.40 : 0.20),
                CYNight.passGold3.opacity(active ? 0.18 : 0.08),
                Color.clear
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(width: width * 0.48, height: height * 1.45)
        .rotationEffect(.degrees(22))
        .offset(x: travel)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var dragFlipGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if dragStartRy == nil {
                    dragStartRy = ry
                    isDragging = true
                }
                let start = dragStartRy ?? ry
                let nextRy = Self.dragRy(startRy: start, dx: Double(value.translation.width))
                let nextBack = Self.showsBack(nextRy)
                if nextBack != lastShownBack {
                    lastShownBack = nextBack
                    CYHaptics.impactLight.play()
                }
                ry = nextRy
                if !reduceMotion {
                    tiltX = max(-10, min(10, Double(-value.translation.height) * 0.08))
                }
            }
            .onEnded { _ in
                let snapped = Self.snapRy(ry)
                dragStartRy = nil
                isDragging = false
                lastShownBack = Self.showsBack(snapped)
                CYHaptics.impactLight.play()
                withAnimation(reduceMotion ? CYMotion.fade : CYMotion.morph) {
                    ry = snapped
                    tiltX = 0
                }
            }
    }

    private func flipByTap() {
        let snapped = Self.snapRy(ry)
        let target = snapped + 180
        lastShownBack = Self.showsBack(target)
        CYHaptics.impactLight.play()
        withAnimation(reduceMotion ? CYMotion.fade : CYMotion.morph) {
            ry = target
            tiltX = 0
        }
    }

    private static func dragRy(startRy: Double, dx: Double) -> Double {
        startRy + dx * 0.8
    }

    private static func snapRy(_ ry: Double) -> Double {
        (ry / 180.0).rounded() * 180.0
    }

    private static func norm360(_ ry: Double) -> Double {
        let mod = ry.truncatingRemainder(dividingBy: 360.0)
        return (mod + 360.0).truncatingRemainder(dividingBy: 360.0)
    }

    private static func showsBack(_ ry: Double) -> Bool {
        let angle = norm360(ry)
        return angle > 90 && angle < 270
    }

    private static func edgeOn(_ ry: Double) -> Bool {
        let mod = ry.truncatingRemainder(dividingBy: 180.0)
        let angle = (mod + 180.0).truncatingRemainder(dividingBy: 180.0)
        return angle > 8 && angle < 172
    }

    private static func sheenProgress(
        ry: Double,
        tiltX: Double,
        time: Double,
        dragging: Bool,
        reduceMotion: Bool
    ) -> CGFloat {
        if reduceMotion { return 0.38 }
        if dragging {
            let norm = (sin(ry * .pi / 180.0) * 0.45 + (tiltX / 10.0) * 0.15)
            return CGFloat(max(0.05, min(0.95, 0.5 + norm)))
        }
        return CGFloat((time.truncatingRemainder(dividingBy: 5.5)) / 5.5)
    }
}

/// Lightweight ambient champagne/gold micro-dust particle field (ported from Flutter `story_dust.dart`).
/// Renders deterministic square/circle/triangle dust motes in a single `Canvas` driven by `TimelineView`,
/// paused to a still atmospheric field whenever `@Environment(\.accessibilityReduceMotion)` is enabled.
@MainActor struct CYStoryDustLayer: View {
    enum Preset: Int {
        case ambientBack = 1
        case ambientNear = 2
        case endingLetter = 3
    }

    private struct Particle {
        let x: Double
        let y: Double
        let size: Double
        let alpha: Double
        let shape: Int
        let vx: Double
        let vy: Double
        let toneIndex: Int
    }

    let preset: Preset
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let particles: [Particle]

    init(preset: Preset) {
        self.preset = preset
        self.particles = Self.seedParticles(for: preset)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let frames = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate * 60.0
            Canvas { context, size in
                drawParticles(in: &context, size: size, frames: frames)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawParticles(in context: inout GraphicsContext, size: CGSize, frames: Double) {
        let w = Double(size.width)
        let h = Double(size.height)
        guard w > 0, h > 0 else { return }

        for p in particles {
            let nx = Self.wrapX(p.x + (p.vx / w) * frames)
            let ny = Self.wrapY(p.y + (p.vy / h) * frames)
            let px = nx * w
            let py = ny * h
            let s = p.size
            let color = Self.toneColor(p.toneIndex).opacity(p.alpha)

            switch p.shape {
            case 0:
                let rect = CGRect(x: px, y: py, width: s, height: s)
                context.fill(Path(rect), with: .color(color))
            case 1:
                let rect = CGRect(x: px - s / 2, y: py - s / 2, width: s, height: s)
                context.fill(Path(ellipseIn: rect), with: .color(color))
            default:
                var tri = Path()
                tri.move(to: CGPoint(x: px, y: py - s / 2))
                tri.addLine(to: CGPoint(x: px + s / 2, y: py + s / 2))
                tri.addLine(to: CGPoint(x: px - s / 2, y: py + s / 2))
                tri.closeSubpath()
                context.fill(tri, with: .color(color))
            }
        }
    }

    private static func wrapX(_ x: Double) -> Double {
        let shifted = (x + 0.05).truncatingRemainder(dividingBy: 1.1)
        return ((shifted + 1.1).truncatingRemainder(dividingBy: 1.1)) - 0.05
    }

    private static func wrapY(_ y: Double) -> Double {
        let shifted = (y + 0.05).truncatingRemainder(dividingBy: 1.1)
        return ((shifted + 1.1).truncatingRemainder(dividingBy: 1.1)) - 0.05
    }

    private static func toneColor(_ index: Int) -> Color {
        switch index {
        case 0: return CYNight.passGold3
        case 1: return CYNight.lanternHot
        default: return Color.white
        }
    }

    private static func hashUnit(_ seed: Int) -> Double {
        var x = UInt64(bitPattern: Int64(seed &* 747_796_405 &+ 2_891_336_453))
        x = ((x >> ((x >> 28) &+ 4)) ^ x) &* 277_803_737
        x = (x >> 22) ^ x
        return Double(x % 10_000) / 10_000.0
    }

    private static func seedParticles(for preset: Preset) -> [Particle] {
        struct LayerSpec {
            let seedOffset: Int
            let count: Int
            let radius: Double
            let opacity: Double
            let driftBiasY: Double
        }

        let specs: [LayerSpec]
        switch preset {
        case .ambientBack:
            specs = [
                LayerSpec(seedOffset: 70, count: 96, radius: 0.85, opacity: 0.72, driftBiasY: -0.06)
            ]
        case .ambientNear:
            specs = [
                LayerSpec(seedOffset: 150, count: 16, radius: 1.45, opacity: 0.88, driftBiasY: -0.10),
                LayerSpec(seedOffset: 220, count: 10, radius: 2.05, opacity: 0.92, driftBiasY: -0.14)
            ]
        case .endingLetter:
            specs = [
                LayerSpec(seedOffset: 310, count: 32, radius: 1.05, opacity: 0.78, driftBiasY: -0.12),
                LayerSpec(seedOffset: 390, count: 14, radius: 1.65, opacity: 0.86, driftBiasY: -0.18)
            ]
        }

        var result: [Particle] = []
        for spec in specs {
            for i in 0..<spec.count {
                let base = preset.rawValue * 10_000 + spec.seedOffset * 31 + i * 17
                let x = hashUnit(base + 1)
                let y = hashUnit(base + 2)
                let size = (0.9 + hashUnit(base + 3) * 1.4) * spec.radius
                let alpha = (0.16 + hashUnit(base + 4) * 0.28) * spec.opacity
                let vx = (hashUnit(base + 5) - 0.5) * 0.42
                let vy = (hashUnit(base + 6) - 0.5) * 0.30 + spec.driftBiasY
                let tone = (i % 5 == 0) ? 2 : (i % 2)
                result.append(
                    Particle(
                        x: x,
                        y: y,
                        size: size,
                        alpha: alpha,
                        shape: i % 3,
                        vx: vx,
                        vy: vy,
                        toneIndex: tone
                    )
                )
            }
        }
        return result
    }
}
/// MP `fx-tile__lock`: lock glyph + 前路未知 centred on the tile photo of a shop the route has not opened yet.
struct FreeExplorationTileLock: View {
    var body: some View {
        VStack(spacing: CYSpacing.xs) {
            Image(systemName: "lock.fill").font(.title3).accessibilityHidden(true)
            Text("play.nr2.route.state.locked").font(CYTypography.caption)
        }
        .foregroundStyle(CYDS.Tone.onMedia)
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
        // 第…章 prefix in the server title (Chinese numerals spelled as escapes: matched, never shown).
        if title.range(of: "^\u{7B2C}\\s*[0-9\u{4E00}\u{4E8C}\u{4E09}\u{56DB}\u{4E94}\u{516D}\u{4E03}\u{516B}\u{4E5D}\u{5341}\u{767E}]+\\s*\u{7AE0}", options: .regularExpression) != nil {
            return Text(verbatim: title)
        }
        return Text("playFree.tile.chapter \(index + 1) \(title)")
    }

    @ViewBuilder fileprivate func passHead(_ presentation: FreeExplorationPresentation) -> some View {
        let facts = FreeExplorationStoryFacts(snapshot: snapshot)
        let claim = snapshot.result.topicName ?? snapshot.result.chapters.first?.name
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if let claim, !claim.isEmpty {
                Text(verbatim: claim).cyText(.pageTitle).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("playFree.pass")
            } else {
                Text("playFree.title").cyText(.pageTitle).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("playFree.pass")
            }
            if let description = snapshot.result.topicDescription ?? snapshot.result.chapters.first?.description, !description.isEmpty {
                Text(verbatim: description).cyText(.body).foregroundStyle(CYDS.Tone.text2)
            }
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x3)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x4))
            row {
                if !facts.isPerkOnly, let unlocked = facts.storyUnlocked, let total = facts.storyTotal {
                    Text("playFree.story.unlocked.count \(unlocked) \(total)")
                        .cyText(.bodyCompact, monospacedDigit: true)
                        .accessibilityIdentifier("playFree.story.unlocked.count")
                } else if !facts.isPerkOnly, let done = presentation.redeemed, let total = presentation.total {
                    // MP `.fx-ring`: segmented green completion ring (1 arc per store, 10° gaps).
                    Group {
                        if typeSize.isAccessibilitySize {
                            Text("playFree.redeemed.count \(done) \(total)").cyText(.bodyCompact, monospacedDigit: true)
                        } else {
                            FreeExplorationSegmentedRing(done: done, total: total)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("playFree.redeemed.count \(done) \(total)"))
                    .accessibilityIdentifier("playFree.redeemed.count")
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    if snapshot.result.selfPlay == true, let expiry = snapshot.result.expiresAt, !expiry.isEmpty {
                        Text("playFree.selfPlayBanner \(expiry)").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                    if let roleName, !roleName.isEmpty {
                        Text(verbatim: W8Text.t("今晚身份 · \(roleName)", "Tonight's Role · \(roleName)"))
                            .cyText(.meta, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    if facts.isPerkOnly {
                        Text("playFree.meta.stores \(presentation.stores.count)").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    } else {
                        Text("playFree.meta.chaptersStores \(snapshot.result.chapters.count) \(presentation.stores.count)")
                            .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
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
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.playThemePresentationReader) private var themeReader
    private var themeFacts: PlayThemePresentationFacts? {
        PlayThemePresentationFacts.resolve(result: model.snapshot?.result, reader: themeReader)
    }
    private var ambientCoverURL: URL? {
        let raw = model.snapshot?.result.topicCover ?? model.snapshot?.result.chapters.first?.images.first
        return raw.flatMap { QuestifyCardArtwork.safeURL(PlayStationImageResolver.secured($0)) }
    }
    private var resolvedRoleName: String? {
        if let direct = castEnding["myRole"]["roleName"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !direct.isEmpty {
            return direct
        }
        if let label = castEnding["myRoleLabel"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty {
            return label
        }
        if let profile = CastPlayerProfile.find(in: castEnding) {
            if let castConfig, let title = profile.resolvedIdentityTitle(in: castConfig) { return title }
            return profile.identityTitle
        }
        return nil
    }
    /// A live read, or the last good read kept while offline. The coordinator refuses every write on the latter.
    private var canBrowse: Bool { model.hasCurrentMediaSnapshot || model.showsLastGoodRead }
    /// Nothing of the run can be shown, so the page itself carries the reason and the retry.
    private var showsLoadFailure: Bool {
        guard model.available, model.snapshot == nil, model.storyArchive == nil else { return false }
        return model.phase == .failed || model.phase == .needsReadback || model.phase == .unknown
    }
    @ViewBuilder private var loadFailure: some View {
        if let pass = PlayEmptyKind.failure(model.issue) {
            PlayEmptyStateCard(kind: pass, topicID: { if case .topic(let id) = model.scope { return id }; return nil }())
        } else {
            CYEmptyState(systemImage: "exclamationmark.triangle", "playx.error.mp", actionTitle: "action.reload",
                         actionIdentifier: "playFree.load.retry", kind: .failure) {
                Task { await model.load() }
            }
            if let issue = model.issue, issue != .unknownResult, issue != .malformed { PlayExperienceIssueView(issue: issue) }
        }
    }
    private var storeReload: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                if model.phase == .loading || model.phase == .submitting { CYSkeleton(label: "playx.loading") } else { loadFailure }
            }
            .padding(CYSpacing.pageHorizontal)
        }
        .cyPageTitle("playFree.store.title")
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if model.phase == .loading { CYSkeleton(label: "playx.loading") }
                if showsLoadFailure { loadFailure }
                else if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                if model.snapshot == nil, model.storyArchive != nil { FreeExplorationArchiveCards(model: model) }
                if !model.available { CYEmptyState(systemImage: "nosign", "playx.disabled") }
                if canBrowse, let snapshot = model.snapshot {
                    FreeExplorationCardBrowser(snapshot: snapshot, packOpen: $packOpen, chapterFilter: chapterFilter,
                                               skipsPack: themeFacts?.skipsCardPack == true, roleName: resolvedRoleName) { id in
                        guard canBrowse, model.snapshot == snapshot, model.gameplayMode == .freeExploration else { return }
                        selectedStore = id
                    }
                    if snapshot.availability == .registrationRequired {
                        // Same way out as the other modes: back to the page that sells the pass.
                        Button("playx.empty.signup.action") { dismiss() }
                            .buttonStyle(.cy(.primary, .l))
                            .accessibilityIdentifier("playFree.registrationRequired.action")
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
                            Label { FreeExplorationStoreName(name: node.playerName) } icon: { Image(systemName: "checkmark.seal") }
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
                        } else if model.ending == nil, model.hasCurrentMediaSnapshot {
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
        .background {
            ZStack {
                FreeExplorationAmbientBackdrop(
                    imageURL: ambientCoverURL,
                    opened: packOpen || themeFacts?.skipsCardPack == true
                )
                CYStoryDustLayer(preset: .ambientBack)
            }
        }
        .overlay {
            if !packOpen && themeFacts?.skipsCardPack != true {
                CYStoryDustLayer(preset: .ambientNear)
            }
        }
        .cyTransparentEdgeNav()
        .cySheet(isPresented: $endingShown) {
            Group {
                if let ending = model.ending {
                    FreeExplorationEndingLetter(ending: ending)
                        .overlay {
                            CYStoryDustLayer(preset: .endingLetter)
                        }
                }
            }
            .cySheet(detents: [.large])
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
                PlayToolsMenu(showsChapters: model.snapshot.map { !FreeExplorationStoryFacts(snapshot: $0).isPerkOnly && $0.result.chapters.count > 1 } == true, showsEmergency: false /* MP D-38: 紧急求助 removed from 游玩工具 */,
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
        .cySheet(item: $fragment) { item in
            // A long fragment, or a large text size, scrolls instead of being cut by the half sheet.
            ScrollView { FreeExplorationFragmentCard(fragment: item) { fragment = nil } }
                .scrollBounceBehavior(.basedOnSize)
                .cySheet(detents: [.medium, .large])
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
                    let reduced = systemReduceMotion || playReducedMotion
                    withAnimation(reduced ? nil : CYMotion.smooth) { chapterFilter = picked; packOpen = true }
                }
            }
        }
        .cyThemeLook(themeFacts?.look)
        .accessibilityIdentifier("playFree.overview")
            .navigationDestination(item: $selectedStore) { id in
                // A reload clears the run first; the open store page waits here, or carries the retry when the read failed.
                if model.snapshot == nil { storeReload } else { storeDestination(id) }
            }
            .onChange(of: model.identity) { _, _ in selectedStore = nil; packOpen = false; chapterFilter = nil }
            .onChange(of: model.gameplayMode) { _, mode in if mode != nil && mode != .freeExploration { selectedStore = nil; packOpen = false } }
            .cyDarkOnlyScreen()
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
    @State private var openMerchant = false
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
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
    private var storePhotoURL: URL? {
        guard let node, let snapshot = model.snapshot else { return nil }
        let resolved = PlayStationImageResolver.station(for: node, in: snapshot.result)
        return resolved.source.flatMap { QuestifyCardArtwork.safeURL(PlayStationImageResolver.secured($0)) }
    }
    var body: some View {
        let context = model.interactionContext
        ScrollView {
            VStack(spacing: CYDS.Space.x5) {
                if let node, let snapshot = model.snapshot {
                    heroFlipCard(node: node, snapshot: snapshot)
                        .padding(.top, CYDS.Space.x2)
                    chapterAndHookCard(node: node, snapshot: snapshot)
                    if let dispatched = activeDispatchedTask {
                        dispatchedTaskCard(dispatched)
                    }
                    if snapshot.isStoryLocked(node) {
                        CYGroupedSectionCard {
                            FreeExplorationLockCard(node: node, snapshot: snapshot, arrival: arrival, context: context)
                        }
                    } else if !snapshot.isLocked(node) {
                        shopAndNavCard(node: node)
                        if let title = node.gameTitle, !title.isEmpty {
                            gameAndPrepCard(node: node, title: title)
                        }
                        visitStepsAndReferenceCard(node: node)
                        if let perkName = node.perk?.name, !perkName.isEmpty {
                            perkCard(name: perkName, rule: node.perk?.redeemRule)
                        }
                        if !model.showsLastGoodRead, arrival?.offer(for: node.id) == nil, node.done != true, node.selfReported != true,
                           let task = FreeExplorationPresentation.evidenceTask(for: node, in: snapshot), let device {
                            CYGroupedSectionCard {
                                PlayDeviceTaskSection(model: device, task: task, interaction: .init(context: context, current: { model.interactionContext }), onEvidence: { prepare($0, context: $1) })
                            }
                        }
                    }
                    if model.unresolved {
                        CYGroupedSectionCard {
                            Text(LocalizedStringKey(model.hasModeRecoveryBlock ? "playMode.recoveryBlocked" : "playFree.proof.pending"))
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    if let issue {
                        CYGroupedSectionCard {
                            PlayExperienceIssueView(issue: issue)
                        }
                    }
                } else if model.phase == .loading || model.phase == .submitting {
                    CYSkeleton(label: "playx.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                } else {
                    CYEmptyState(systemImage: "storefront", "playFree.store.unavailable", actionTitle: "action.reload",
                                 actionIdentifier: "playFree.store.retry") { reload() }
                        .padding(.horizontal, CYDS.Space.pageX)
                }
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .background {
            ZStack {
                FreeExplorationAmbientBackdrop(imageURL: storePhotoURL, opened: true)
                CYStoryDustLayer(preset: .ambientBack)
            }
        }
        .cyTransparentEdgeNav()
        .safeAreaInset(edge: .bottom) {
            if let node, let snapshot = model.snapshot, !snapshot.isStoryLocked(node), !snapshot.isLocked(node), storeDayModel != nil {
                stickyBottomCTA(node: node)
            }
        }
        .navigationDestination(isPresented: $openMerchant) {
            if let storeDayModel {
                // QA-093: the pushed 探店日 page scans and takes its proof photo; it hosts the sheets itself.
                PlayStoreDayMerchantDestination(nodeID: nodeID, make: storeDayModel, makeExternalMaps: makeExternalMaps, mediaScope: mediaScope)
                    .modifier(PlayNativeDeviceSheets(provider: device?.nativeDeviceHost))
            }
        }
        .refreshable { if model.phase != .loading && model.phase != .submitting { await model.load() } }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { reload() } label: { Label("playx.refresh", systemImage: "arrow.clockwise") }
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
                    Task {
                        await model.submit(review)
                        // A refusal used to end silently here; an unconfirmed result has its own line above.
                        issue = model.unresolved ? nil : model.issue
                    }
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
            .onDisappear { arrival?.cancel(); review = nil; model.cancelReview() }
            // QA-093: the store page is pushed, so it hosts its own camera sheet; the 探店日 page pushed from here
            // uses the same device and keeps a capture it started.
            .modifier(PlayNativeDeviceSheets(provider: device?.nativeDeviceHost, onLeave: { device?.cancel() }))
    }

    private func reload() {
        guard model.phase != .loading, model.phase != .submitting else { return }
        issue = nil
        Task { await model.load() }
    }

    private func heroFlipCard(node: PlayNode, snapshot: PlaySnapshot) -> some View {
        let introText = node.playerDescription ?? node.hookText ?? node.cardHookLong
        return CYFreeExplore3DCardBox(width: 240, height: 310, dimmed: node.done == true) {
            ZStack(alignment: .bottomLeading) {
                // v3 §8: the store name sits on the photo, so the photo melts into the progressive card blur.
                CYProgressiveCardBlur(start: 0.44, scrimOpacity: 0.64) {
                    ZStack {
                        MPAsset.BannerCover.feNight
                            .resizable()
                            .scaledToFill()
                        if let url = storePhotoURL {
                            CYAsyncImage(url: url) { image in
                                image.resizable().scaledToFill()
                            } placeholder: { Color.clear }
                        }
                    }
                    .frame(width: 240, height: 310)
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    FreeExplorationStoreName(name: node.playerName)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.onMedia)
                        .lineLimit(2)
                    Text("objects.flip")
                        .cyText(.micro)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.74))
                }
                .padding(CYDS.Space.x4)
            }
            .frame(width: 240, height: 310)
            .clipped()
        } back: {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if let label = FreeExplorationCardBrowser.chapterLabel(for: node, in: snapshot) {
                    label
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                if let introText, !introText.isEmpty {
                    Text(verbatim: introText)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(9)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    FreeExplorationStoreName(name: node.playerName)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                }
                Spacer(minLength: 0)
                Text("objects.flip")
                    .cyText(.micro)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            .padding(CYDS.Space.x5)
            .frame(width: 240, height: 310, alignment: .topLeading)
            .background(CYDS.Tone.card)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The card's intro when no other section of the page prints it: the card itself has room for nine lines only.
    private func uncutIntro(node: PlayNode, snapshot: PlaySnapshot) -> String? {
        let closed = snapshot.isLocked(node) || snapshot.isStoryLocked(node)
        if let description = node.playerDescription { return closed ? description : nil }
        return node.hookText == nil && !snapshot.isStoryLocked(node) ? node.cardHookLong : nil
    }

    private func chapterAndHookCard(node: PlayNode, snapshot: PlaySnapshot) -> some View {
        CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if let label = FreeExplorationCardBrowser.chapterLabel(for: node, in: snapshot) {
                    label
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                FreeExplorationStoreName(name: node.playerName)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text(LocalizedStringKey(FreeExplorationPresentation.state(of: node, in: snapshot).titleKey))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                // mp-journey r3 (MP fx-hero order): 小瘾说 hook right under the name.
                if let hook = node.hookText, !hook.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text("playFree.hero.hook")
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                        Text(verbatim: hook)
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let intro = uncutIntro(node: node, snapshot: snapshot), !intro.isEmpty {
                    Divider()
                    Text(verbatim: intro).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
                }
            }
        }
    }

    private func dispatchedTaskCard(_ dispatched: PlayRandomDispatchedTask) -> some View {
        CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                CYStatusChip(
                    verbatim: CoreLoopCopy(locale: locale).t("今日盲盒任务", "Today's Mystery Task"),
                    tone: .info,
                    systemImage: "shippingbox.fill"
                )
                Text(verbatim: dispatched.displayName)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                if let rule = dispatched.playerRuleInstructions {
                    Text(verbatim: rule)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
        }
        .accessibilityIdentifier("playFree.random.dispatchedTask")
    }

    private func shopAndNavCard(node: PlayNode) -> some View {
        CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                HStack(spacing: CYDS.Space.x3) {
                    ZStack {
                        MPAsset.BannerCover.feNight.resizable().scaledToFill()
                        if let url = storePhotoURL {
                            CYAsyncImage(url: url) { image in
                                image.resizable().scaledToFill()
                            } placeholder: { Color.clear }
                        }
                    }
                    .frame(width: 52, height: 52)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        FreeExplorationStoreName(name: node.playerName)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        if let hours = node.businessTime, !hours.isEmpty {
                            Text(verbatim: hours)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        } else if let open = node.openStatus, !open.isEmpty {
                            Text(verbatim: open)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                if let description = node.playerDescription, !description.isEmpty {
                    Text(verbatim: description)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                if model.hasCurrentMediaSnapshot, node.npc != nil, let shopNPC {
                    Divider()
                    ShopNPCNodeEntrance(
                        name: shopNPC.name,
                        makeCoordinator: shopNPC.makeCoordinator,
                        greeting: shopNPC.greeting,
                        makeScriptedGuide: { scope in ShopNPCScriptedGuideSource(runtime: model, nodeID: nodeID, conversation: scope) }
                    )
                    .id(shopNPC.identity)
                }
                if let story = storyDestination(node) {
                    Divider()
                    NavigationLink("playFree.story") { story }
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.link)
                }
                Divider()
                PlatformExternalMapHost(
                    destination: .init(name: node.playerName ?? "", address: node.address, latitude: node.latitude, longitude: node.longitude),
                    scope: mediaScope,
                    makeModel: makeExternalMaps
                )
            }
        }
    }

    private func gameAndPrepCard(node: PlayNode, title: String) -> some View {
        let headerKey: LocalizedStringKey = {
            switch node.validationMethod {
            case 2: return "playFree.hero.game.photo"
            case 1, 3: return "playFree.hero.game.quiz"
            case 4: return "playFree.hero.game.checkIn"
            default: return "playFree.hero.game"
            }
        }()
        let steps = FreeExplorationHeroPerkAndGame.steps(node.playerRuleInstructions)
        return CYGroupedSectionCard(headerKey) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text(verbatim: title)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                if node.durationMinutes != nil || (node.players?.isEmpty == false) {
                    HStack(spacing: CYDS.Space.x4) {
                        if let minutes = node.durationMinutes, minutes > 0 {
                            Label { Text("playFree.hero.minutes \(minutes)") } icon: { Image(systemName: "clock") }
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        if let players = node.players, !players.isEmpty {
                            Label { Text(verbatim: players) } icon: { Image(systemName: "person.2") }
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
                if !steps.isEmpty {
                    Divider()
                    Text("playFree.hero.howTo")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                            Text(verbatim: "\(index + 1).")
                                .cyText(.meta, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text3)
                            Text(verbatim: step)
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let materials = node.requiredMaterials, !materials.isEmpty {
                    Divider()
                    Text("playFree.hero.materials")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: materials)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
        }
    }

    private func visitStepsAndReferenceCard(node: PlayNode) -> some View {
        CYGroupedSectionCard("playx.merchant.steps") {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                visitStepRow(index: 1, done: node.arrived == true, titleKey: "playx.merchant.scan", detail: nil, detailKey: "playx.merchant.scan.detail")
                visitStepRow(
                    index: 2,
                    done: node.selfReported == true,
                    titleKey: "playx.merchant.photo",
                    detail: node.arrived == true ? node.photoRequirement : nil,
                    detailKey: node.arrived == true ? "playx.merchant.photo.default" : "playx.merchant.photo.locked"
                )
                visitStepRow(index: 3, done: node.done == true, titleKey: "playx.merchant.verify", detail: nil, detailKey: "playx.merchant.verify.detail")
                Divider()
                let stats = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYDS.Space.x3)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x3))
                stats {
                    referenceStat(value: PlayNode.formatQueueCount(node.inStoreLoad), labelKey: "playx.merchant.stat.load")
                    referenceStat(value: FreeExplorationVisitSteps.formatStat(node.servicePerHour), labelKey: "playx.merchant.stat.perHour")
                    referenceStat(value: PlayNode.formatQueueCount(node.expectedWaitMinutes), labelKey: "playx.merchant.stat.wait")
                }
                if node.quantityUnavailable == true {
                    Text("playx.merchant.degraded.quantity")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
            }
        }
    }

    private func visitStepRow(index: Int, done: Bool, titleKey: LocalizedStringKey, detail: String?, detailKey: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(index).circle")
                .cyText(.cardTitle)
                .foregroundStyle(done ? CYDS.Tone.success : CYDS.Tone.text3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(titleKey)
                    .cyText(.label)
                    .foregroundStyle(done ? CYDS.Tone.text : CYDS.Tone.text2)
                if let detail, !detail.isEmpty {
                    Text(verbatim: detail)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                } else {
                    Text(detailKey)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func referenceStat(value: String, labelKey: LocalizedStringKey) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: value)
                .cyText(.cardTitle, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
            Text(labelKey)
                .cyText(.micro)
                .foregroundStyle(CYDS.Tone.text3)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYDS.Space.x2)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func perkCard(name: String, rule: String?) -> some View {
        CYGroupedSectionCard("playFree.hero.perk") {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                Image(systemName: "gift.fill")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                    if let rule, !rule.isEmpty {
                        Text(verbatim: rule)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    } else {
                        Text("playFree.hero.perk.defaultRule")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func stickyBottomCTA(node: PlayNode) -> some View {
        let isDone = node.done == true
        return VStack(spacing: 0) {
            Divider()
            Button {
                openMerchant = true
            } label: {
                Text(verbatim: isDone ? W8Text.t("已核销", "Redeemed") : W8Text.t("开始互动", "Start"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cyPrimary(fullWidth: true))
            .disabled(isDone)
            .accessibilityIdentifier("storeDayPage.entry." + String(nodeID))
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .background(CYDS.Tone.bg)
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
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            CYStatusChip("playFree.story.locked", tone: .neutral, systemImage: "lock.fill")
                .accessibilityLabel(Text("playFree.story.locked.a11y"))
                .accessibilityIdentifier("playFree.story.locked.\(node.id)")
            Text("playFree.story.lockedCard").cyText(.bodyCompact)
            if let hook = node.cardHookLong, !hook.isEmpty { Text(verbatim: hook).cyText(.bodyCompact) }
            if node.addressHidden != true, let address = node.address, !address.isEmpty { Text(verbatim: address).cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
            if let hours = node.businessTime, !hours.isEmpty { LabeledContent("play.businessTime") { Text(verbatim: hours) } }
            if node.visitCheck == .scan {
                Text("playFree.story.scanUnlock").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            } else if node.visitCheck == .online {
                Text("playFree.story.unlock.scan").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            } else {
                Text("playFree.story.unlock.gps \(PlayArrivalPolicy.visitRadiusMeters(configured: node.visitRadius))").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
            if let arrival {
                PlayArrivalControl(arrival: arrival, nodeID: node.id, context: context, visitRadius: node.visitRadius)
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
    @Environment(\.locale) private var locale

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
                        Button { Task { await arrival.reread() } } label: { Text("playArrival.reread").frame(minHeight: 44).contentShape(Rectangle()) }
                    case .unavailable: Text("playFree.scan.retry").font(.subheadline)
                    case .rejected(let rejection):
                        if let message = FreeExploreServerReason.text(rejection.message, locale: locale) { Text(verbatim: message).font(.body) }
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
            .cyFullScreenCover(isPresented: $scanning) {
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

/// 到店目的 confirm (tier 2 sheet): its own screen, so its 确认 is that screen's one white primary (v3 §5).
private struct PlayArrivalPurposeSheet: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        CYSheet("playFree.visit.purposeTitle") {
            EmptyView()
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                Button("playFree.visit.purposeConfirm", action: onConfirm)
                    .buttonStyle(.cy(.primary, .l))
                Button("action.cancel", action: onCancel)
                    .buttonStyle(.cy(.secondary, .l))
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
                    FreeExplorationStoreName(name: PlayNode.isSeedLabel(place.name) ? nil : place.name).font(.headline)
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
                    FreeExplorationStoreName(name: PlayNode.isSeedLabel(place.name) ? nil : place.name).font(.headline)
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

/// r17-L21 (cloud-5 P1-6): a city-orientation route that could not load offline shows its read-only copy
/// (opened chapters, then reached and still-locked stops) instead of only the load error. Read only: pull to
/// refresh or the retry button reloads, and nothing here arrives, answers or starts a run.
@MainActor struct PlayOrientationOfflineArchiveList: View {
    let model: PlayExperienceCoordinator
    var body: some View {
        if let archive = model.storyArchive {
            List {
                Section {
                    Text("playFree.archive.readOnly").font(.subheadline).foregroundStyle(.secondary)
                    // r17 self-check 8: the old load-error retry stays reachable while the copy is shown
                    // (mini program: the same banner carries 「重试」), so one failed load never strands the player here.
                    if model.available {
                        Button("playx.refresh") { if model.phase != .submitting { Task { await model.load() } } }
                            .accessibilityIdentifier("playx.offlineArchive.retry")
                    }
                }
                ForEach(archive.chapters) { chapter in
                    Section {
                        ForEach(Array(chapter.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                            Text(verbatim: paragraph)
                        }
                    } header: {
                        if let name = chapter.name { Text(verbatim: name) } else { Text("playFree.archive.untitledChapter") }
                    }
                    .accessibilityIdentifier("playx.offlineArchive.chapter.\(chapter.id)")
                }
                NativeFreeExploreArchiveSections(model: model)
            }
            .cheinListSkin()
            .accessibilityIdentifier("playx.offlineArchive")
        }
    }
}

/// The server's reason as a player may read it: as sent on a Chinese page. On an English page a Chinese sentence or a
/// bare code gives nil and the caller shows its own line.
enum FreeExploreServerReason {
    static func text(_ message: String?, locale: Locale) -> String? {
        if LocaleDisplay.isChinese(locale) { return PlayerSafeMessage.display(message) }
        guard let message = message?.trimmingCharacters(in: .whitespacesAndNewlines), message.contains(" "),
              message.range(of: "\\p{Han}", options: .regularExpression) == nil else { return nil }
        return message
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
    /// The author's configured visit radius; shown clamped to 300–500 m (MP arrival-radius.js `visitRadius`).
    var visitRadius: Int? = nil
    /// MP 扫码到达 (`onScanArrive`, mode != 2): replaces the main button when location can't be read; nil hides it.
    var onScan: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    var body: some View {
        if let kind = arrival.offer(for: nodeID) {
            VStack(alignment: .leading, spacing: 8) {
                switch kind {
                case .start:
                    // MP pages/play/index.wxml sheet-note: 首站尚未到达：仅开局需在起点 300 米内核验定位，或扫码到达。
                    Text("playArrival.start.hint.mp \(Int(PlayArrivalPolicy.startRadiusMeters))").font(.subheadline)
                case .stationTap: Text("playArrival.station.hint").font(.subheadline)
                case .freeVisit:
                    Text("playArrival.visit.hint \(PlayArrivalPolicy.visitRadiusMeters(configured: visitRadius))").font(.subheadline)
                }
                switch arrival.phase {
                case .locating: ProgressView("playArrival.locating")
                case .submitting: ProgressView("playArrival.submitting")
                case .succeeded: Text("playArrival.succeeded").font(.body)
                case .rejected(let rejection):
                    if let message = FreeExploreServerReason.text(rejection.message, locale: locale) { Text(verbatim: message).font(.body) }
                    else { Text(LocalizedStringKey(rejection.reason.localizationKey)).font(.body) }
                    if let distance = rejection.distanceMeters { Text("playArrival.distance \(distance)").font(.subheadline) }
                case .unknown:
                    Text("playArrival.unknown").font(.subheadline)
                    Button { Task { await arrival.reread() } } label: { Text("playArrival.reread").frame(minHeight: 44).contentShape(Rectangle()) }
                case .unavailable: Text("playArrival.unavailable").font(.subheadline)
                case .locationUnavailable where FreeExplorationExperienceView.freeLocationAuthorized:
                    // Allowed, but no usable fix (weak signal or timeout): Settings would not help, trying again does.
                    Text("playArrival.rejected.ARRIVE_LOCATION_MISSING").font(.subheadline)
                case .locationUnavailable:
                    // MP play-location-once.js GUIDE (打开定位 · 去设置 / 扫站点码); native: the app's own Settings page.
                    Text("playArrival.location.unavailable").font(.subheadline)
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    } label: { Text("playArrival.location.settings").frame(minHeight: 44).contentShape(Rectangle()) }
                    .accessibilityIdentifier("playArrival.settings")
                case .idle: EmptyView()
                }
                // MP index.wxml: with location off the main button becomes 扫码到达 — one pill, one white primary (v3 §5).
                let scanInstead = arrival.phase == .locationUnavailable && onScan != nil
                CYPillButton(
                    LocalizedStringKey(scanInstead ? "play.tools.scanArrive" : "playArrival.action"),
                    systemImage: scanInstead ? "qrcode.viewfinder" : "location.fill"
                ) {
                    if scanInstead { onScan?(); return }
                    if kind == .freeVisit, !purposeShown { askingPurpose = true; return }
                    Task { await arrival.arrive(nodeID: nodeID, context: context) }
                }
                .cySheet(isPresented: $askingPurpose) {
                    PlayArrivalPurposeSheet(
                        onConfirm: {
                            askingPurpose = false
                            purposeShown = true
                            Task { await arrival.arrive(nodeID: nodeID, context: context) }
                        },
                        onCancel: { askingPurpose = false }
                    )
                }
                .disabled(!scanInstead && (arrival.isBusy || arrival.phase == .unknown || arrival.phase == .succeeded))
                .accessibilityIdentifier(scanInstead ? "playArrival.scan" : "playArrival.action")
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
                    FreeExplorationStoreName(name: node.playerName).cyText(.sheetTitle)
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
        return FreeExplorationFragment(id: nodeID, step: lead + " · " + (node.playerName ?? ""), text: text)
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
        .cyHaptic(.success, trigger: flipped)
    }
}
