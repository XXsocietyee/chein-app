import SwiftUI

/// Native stamp album (集邮册), in the live `subpackageP3/pages/stamp-album` order: a large count
/// only after a non-zero total, then a four-column collage. There is no 收到的 tab. The hosted
/// `roam.receivedMetadata.open` probe still opens the received list for the original entry.
/// Reads, paging, scopes and capture rules stay `RoamStampAlbumView`'s.
@MainActor struct NativeStampAlbumView: View {
    let album: RoamStampAlbumView
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.roamReceivedStampReader) private var receivedReader
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @StateObject private var presentation: RoamAlbumReadPresentation
    @Namespace private var hero
    /// Hidden received-list state. The visible 收到的 tab is gone; the hosted probe still sets this.
    @State private var tab: AlbumTab = .mine

    private enum AlbumTab: Hashable { case mine, received }

    init(album: RoamStampAlbumView) {
        self.album = album
        _presentation = StateObject(wrappedValue: .init(reader: album.reader, scope: album.readOnlyScope))
    }

    private var reader: any RoamExperienceReading { album.reader }
    private var pager: RoamAlbumPager { presentation.pager }
    private var offline: Bool { reader.isOfflineExample }
    private var stamps: [RoamAlbumStamp] { pager.stamps }
    /// The signed-out 去登录: the sign-in sheet over the album (nil = no dead button).
    private var signInAction: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }

    /// The received list can open only on the player's own album with a received reader in the environment.
    private var canOpenReceived: Bool {
        album.canShowAlbum && !(reader is RoamReceivedStampReader) && receivedReader != nil
    }

    var body: some View {
        let read = presentation.readAction(), refresh = presentation.refreshAction()
        VStack(spacing: 0) {
            if tab == .received, canOpenReceived, let receivedReader {
                // Same received reader, scope lifetime and privacy rules as the old pushed page; it only mounts
                // (and reads) once the hosted probe opens it. It is not a visible tab.
                RoamReceivedStampMetadataDestination(reader: receivedReader,
                                                     owner: RoamAlbumReadOwner(reader: receivedReader, scope: nil),
                                                     inline: true)
                    .id(RoamAlbumReadOwner(reader: receivedReader, scope: nil))
                    .frame(maxHeight: .infinity)
            } else {
                mineScroll(read: read, refresh: refresh)
            }
        }
        // std-refs Liquid Dark: black canvas + one warm ambient glow.
        .cyLiquidCanvas()
        .cyPlainPlayer()
        .cyAlbumChildTitle("roam.experience.album")
        // vf 12-11: MP .al-fab — the camera is a floating 104rpx white "+" disc, right 40rpx, bottom 80rpx above the
        // safe area (aria 打开集邮相机), shown once the album has stamps; not a toolbar button.
        .overlay(alignment: .bottomTrailing) {
            if tab == .mine, album.allowsCapture, album.canShowAlbum, pager.loaded, let total = pager.total, total > 0 {
                NavigationLink { album.captureDestination } label: {
                    Image(systemName: "plus")
                        .cyText(.sectionTitle, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .frame(width: StampAlbumMP.fab, height: StampAlbumMP.fab)
                        .background(CYDS.Tone.accent, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("stampAlbum.openCamera"))
                .accessibilityIdentifier("roam.experience.album.fab")
                .padding(.trailing, StampAlbumMP.fabRight)
                .padding(.bottom, StampAlbumMP.fabBottom)
            }
        }
        .onAppear { presentation.appear(foreground: scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in presentation.setForeground(phase == .active) }
        .onChange(of: receivedReader.map { RoamAlbumReadOwner(reader: $0, scope: nil) }) { _, _ in tab = .mine }
        .onDisappear { presentation.disappear() }
        .background { receivedEntryProbe }
        // The container identifier below is not surfaced on iOS 27.2, so hosted lookups could not tell whether the album
        // was still mounted. This probe lives exactly as long as the album page.
        .background { RoamHostedAccessibilityGroup(items: [RoamHostedAccessibilityItem(identifier: "roam.experience.album")]) }
        .accessibilityIdentifier("roam.experience.album")
    }

    /// Hosted album entry for 收到的. Disabled until the reader can read, so a nil host stays visible and sends nothing.
    @ViewBuilder private var receivedEntryProbe: some View {
        if let receivedReader, !(reader is RoamReceivedStampReader) {
            let canOpen = receivedReader.identity != nil && receivedReader.isConfigured
            RoamHostedAccessibilityGroup(items: [
                RoamHostedAccessibilityItem(
                    identifier: "roam.receivedMetadata.open",
                    isEnabled: canOpen,
                    action: { if canOpen { tab = .received } }
                )
            ])
        }
    }

    private func mineScroll(read: @escaping () -> Void, refresh: @escaping () async -> Void) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if album.canShowAlbum {
                    header
                    content(read: read)
                } else {
                    CYEmptyState(systemImage: "clock.arrow.circlepath", "nativeR2.freeExplore.album.scopeExpired")
                        .accessibilityIdentifier("roam.experience.album.scopeExpired")
                        .background {
                            RoamHostedAccessibilityGroup(items: [
                                RoamHostedAccessibilityItem(identifier: "roam.experience.album.scopeExpired")
                            ])
                        }
                }
            }
            // stamp-album `onLoad`: usable width is the window minus 24.
            .padding(.horizontal, 12)
            .padding(.top, CYSpacing.md)
            // vf 12-11: room under the last row for the floating + (MP .al-fab sits over the page).
            .padding(.bottom, StampAlbumMP.fab + StampAlbumMP.fabBottom)
        }
        .cyRefreshable { await refresh() }
    }

    /// Design fixtures (`e2-stamp-album`) render the real page: the 示例内容 note is hidden there (same rule as Search /
    /// Square), while `offline` still keeps the album local and shows the bundled stamp art.
    private var showsOfflineNote: Bool {
        #if DEBUG
        offline && !ProcessInfo.processInfo.arguments.contains("--design-fixture")
        #else
        offline
        #endif
    }

    @ViewBuilder private var header: some View {
        if showsOfflineNote {
            Label("roam.experience.offline", systemImage: "testtube.2")
                .cyText(.meta)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("roam.experience.notice")
        }
        // Live `al-hd`: the large count and 枚 appear only once a non-zero total is known. Zero stays hidden.
        if pager.loaded, let total = pager.total, total > 0 {
            StampAlbumTotalHeader(total: total)
        }
    }

    @ViewBuilder private func content(read: @escaping () -> Void) -> some View {
        let page = StampAlbumIndexPageModel.project(pager)
        if let error = pager.error {
            switch StampAlbumErrorPresentation.resolve(error: error, hasStamps: !pager.stamps.isEmpty) {
            case .denied:
                CYEmptyState(systemImage: "lock", "stampAlbum.denied")
                    .accessibilityIdentifier("roam.experience.album.denied")
            case .signIn:
                // Liquid Dark empty state (std-refs 1685): outlined card, one capsule action.
                CYEmptyState(systemImage: "person.crop.circle", "objectCards.signIn",
                             actionTitle: signInAction == nil ? nil : "action.goSignIn",
                             actionIdentifier: "roam.experience.album.signIn",
                             action: signInAction)
                .accessibilityIdentifier("roam.experience.error")
            case .retryWholePage:
                ContentUnavailableView {
                    Label("stampAlbum.openFailed", systemImage: "exclamationmark.circle")
                } actions: { CYStateActions {
                    Button("stampAlbum.reload", action: read).buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("roam.experience.retry")
                } }
                .accessibilityIdentifier("roam.experience.error")
            case .retryContinuation:
                EmptyView()
            }
        }
        if page.phase == .unknown && pager.stamps.isEmpty && pager.error == nil {
            Label("stampAlbum.unknownDetail", systemImage: "questionmark.circle")
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("roam.experience.album.unknown")
        } else if pager.loaded && pager.stamps.isEmpty && pager.error == nil {
            ContentUnavailableView {
                Label("roam.experience.albumEmpty", systemImage: "photo.on.rectangle")
            } actions: { CYStateActions {
                if album.allowsCapture {
                    // Empty-state CTA = the capsule secondary (std-refs 1685).
                    NavigationLink { album.captureDestination } label: { Label("stampAlbum.openCamera", systemImage: "camera") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("roam.experience.album.openCamera")
                }
            } }
            .accessibilityIdentifier("roam.experience.album.empty")
        }
        if !stamps.isEmpty {
            StampAlbumCollage(stamps: stamps, offline: offline, allowsRemoteImages: album.allowsRemoteImages,
                              hero: hero, readOnlyScope: album.readOnlyScope) { stamp, index in
                requestNextPageIfLast(stamp, index: index)
            }
        }
        if let error = pager.error, StampAlbumErrorPresentation.resolve(error: error, hasStamps: !pager.stamps.isEmpty) == .retryContinuation {
            StampAlbumContinuationRetry(retry: read).frame(maxWidth: .infinity)
        }
        if presentation.loading {
            if pager.stamps.isEmpty {
                CYSkeleton(variant: .card, label: "roam.stamps.loading")
            } else {
                // vf 12-11: MP .al-more — the words alone (正在读取下一页), centred, 12px tertiary, padding 32rpx.
                Text(LocalizedStringKey("stampAlbum.loadingNext"))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .padding(StampAlbumMP.rpx(32))
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        if pager.hasMore && !presentation.loading && pager.loaded && pager.error == nil {
            CYLoadMoreRow("roam.experience.loadMore", action: read)
                .accessibilityIdentifier("roam.experience.album.more")
        }
    }

    /// The last tile on screen asks the same pager for the next page; a failed page keeps the stamps in place.
    private func requestNextPageIfLast(_ stamp: RoamAlbumStamp, index: Int) {
        guard album.canShowAlbum, index == stamps.count - 1 else { return }
        guard pager.loaded, pager.hasMore, pager.error == nil, !presentation.loading else { return }
        presentation.readAction()()
    }
}

/// Four-column collage from stamp-album `layout.js`: cell is 1.25× wide, the photo is 0.86 of the cell,
/// and each stamp's offset and tilt come from `sin(index * 12.9898 + salt * 78.233)`.
private struct StampAlbumCollage: View {
    let stamps: [RoamAlbumStamp]
    let offline: Bool
    let allowsRemoteImages: Bool
    let hero: Namespace.ID
    let readOnlyScope: RoamStampAlbumReadOnlyScope?
    let onAppearStamp: (RoamAlbumStamp, Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = 0

    var body: some View {
        let metrics = StampAlbumCollageMetrics(width: width, count: stamps.count, columns: 4)
        ZStack(alignment: .topLeading) {
            ForEach(Array(stamps.enumerated()), id: \.element.id) { index, stamp in
                NavigationLink {
                    RoamStampDetailView(stamp: stamp, offline: offline, readOnlyScope: readOnlyScope,
                                        allowsRemoteImages: allowsRemoteImages)
                        .cyHeroDestination(stamp.id, in: hero)
                } label: {
                    NativeStampAlbumTile(stamp: stamp, offline: offline, allowsRemoteImages: allowsRemoteImages)
                        .cyHeroSource(stamp.id, in: hero)
                }
                .buttonStyle(.plain)
                .frame(width: metrics.imageWidth, height: metrics.imageHeight)
                .rotationEffect(.degrees(metrics.rotation(index: index, reduced: reduceMotion)))
                .offset(x: metrics.origin(index: index).x, y: metrics.origin(index: index).y)
                .zIndex(Double(index))
                .accessibilityLabel(Self.spokenLabel(stamp, index: index))
                .accessibilityIdentifier("roam.experience.album.stamp")
                .onAppear { onAppearStamp(stamp, index) }
            }
        }
        .frame(width: max(width, 0), height: metrics.stageHeight, alignment: .topLeading)
        .frame(maxWidth: .infinity, minHeight: metrics.stageHeight, alignment: .topLeading)
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: StampAlbumStageWidthKey.self, value: geo.size.width)
            }
        }
        .onPreferenceChange(StampAlbumStageWidthKey.self) { width = $0 }
    }
}

extension StampAlbumCollage {
    /// The tile is image-only (32aa2f59f), so the cell speaks the stamp's number and, when it has one, its caption.
    /// Without the caption VoiceOver could not tell one stamp from another.
    static func spokenLabel(_ stamp: RoamAlbumStamp, index: Int) -> Text {
        let caption = stamp.caption?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return caption.isEmpty ? Text("stampAlbum.openStamp \(index + 1)") : Text("stampAlbum.openStamp \(index + 1) \(caption)")
    }
}

private struct StampAlbumStageWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct StampAlbumCollageMetrics {
    var width: CGFloat
    var count: Int
    var columns: Int
    static let jitter: CGFloat = 16
    static let maxRotation: Double = 12

    var cellWidth: CGFloat { columns > 0 && width > 0 ? width / CGFloat(columns) : 0 }
    var cellHeight: CGFloat { cellWidth * 1.25 }
    var imageWidth: CGFloat { (cellWidth * 0.86).rounded() }
    var imageHeight: CGFloat { (cellHeight * 0.86).rounded() }
    var stageHeight: CGFloat {
        guard columns > 0, count > 0, width > 0 else { return 0 }
        let rows = (count + columns - 1) / columns
        return CGFloat(rows) * cellHeight + 60
    }

    func origin(index: Int) -> CGPoint {
        guard columns > 0 else { return .zero }
        let column = index % columns
        let row = index / columns
        let jx = (Self.unit(index, salt: 1) - 0.5) * Self.jitter
        let jy = (Self.unit(index, salt: 2) - 0.5) * Self.jitter
        return CGPoint(x: CGFloat(column) * cellWidth + jx, y: CGFloat(row) * cellHeight + jy)
    }

    func rotation(index: Int, reduced: Bool) -> Double {
        guard !reduced else { return 0 }
        return (Double(Self.unit(index, salt: 3)) - 0.5) * 2 * Self.maxRotation
    }

    /// `layout.js` `rnd`: fractional part of `sin(i * 12.9898 + salt * 78.233) * 43758.5453`.
    static func unit(_ index: Int, salt: Double) -> CGFloat {
        let x = sin(Double(index) * 12.9898 + salt * 78.233) * 43758.5453
        return CGFloat(x - floor(x))
    }
}

/// One collage stamp: the photo only, with a perforated edge. A missing or failed `picUrl` shows the image placeholder.
struct NativeStampAlbumTile: View {
    let stamp: RoamAlbumStamp
    let offline: Bool
    let allowsRemoteImages: Bool
    /// vf 12-11: the enlarged MP `.al-fly__stamp` (padding 22rpx, 10rpx holes every 34rpx) instead of the collage
    /// `.al-item` (padding 12rpx, 6rpx holes every 20rpx).
    var fly = false

    var body: some View {
        image
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .padding(StampAlbumMP.rpx(fly ? 22 : 12))
            .background {
                RoamStampPerforation(radius: StampAlbumMP.rpx(fly ? 10 : 6), step: StampAlbumMP.rpx(fly ? 34 : 20))
                    .fill(CYDrawCardArt.paper, style: FillStyle(eoFill: true))
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder private var image: some View {
        if !offline, allowsRemoteImages, let url = StampAlbumPicURL.resolve(stamp.picUrl) {
            CYAsyncImage(url: url) { phase in
                if let loaded = phase.image {
                    loaded.resizable().scaledToFill()
                } else if phase.error != nil {
                    missingImage
                } else {
                    missingImage.redacted(reason: .placeholder)
                }
            }
        } else if offline {
            Self.offlineArt(for: stamp.id, fill: true)
        } else {
            missingImage
        }
    }

    /// Live `cy-icon name="image"` when `picUrl` is empty or the image fails.
    private var missingImage: some View {
        CYDS.Tone.raised.overlay {
            Image(systemName: "photo")
                .font(.title2)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
        }
    }

    /// Bundled MP photos for the offline example, chosen by stamp id so neighbouring tiles differ.
    /// Callers label it: the tile hides it (the collage cell speaks), the detail says 示例插图.
    @ViewBuilder static func offlineArt(for id: Int, fill: Bool) -> some View {
        let art = id.isMultiple(of: 2) ? MPAsset.BannerCover.cityCamera : MPAsset.BannerCover.event
        art.resizable().aspectRatio(contentMode: fill ? .fill : .fit)
    }

    /// Same rule as the old tile: https with a host and no credentials. Capture still calls this.
    static func safeURL(_ source: String) -> URL? {
        guard let url = URL(string: source), url.scheme == "https", url.host != nil, url.user == nil, url.password == nil else { return nil }
        return url
    }
}

/// Live `app.getImgUrl` for a stamp `picUrl`. A storage key is prefixed; a raw https URL is not required.
enum StampAlbumPicURL {
    private static let trustedHosts: Set<String> = [
        "www.chengyinhub.com",
        "chengyin-oss.oss-cn-shanghai.aliyuncs.com",
        "xianghuioss.oss-cn-shanghai.aliyuncs.com",
    ]

    static func resolve(_ raw: String) -> URL? {
        let src = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !src.isEmpty, !src.hasPrefix("/") else { return nil }
        if src.range(of: #"^https?://"#, options: [.regularExpression, .caseInsensitive]) != nil {
            let secure = src.replacingOccurrences(
                of: #"^http://"#,
                with: "https://",
                options: [.regularExpression, .caseInsensitive]
            )
            return trusted(secure)
        }
        return trusted(ReviewedMarketLaunch.chinaProductionBaseURL + "profile/" + src)
    }

    private static func trusted(_ source: String) -> URL? {
        guard let parts = URLComponents(string: source),
              parts.scheme?.lowercased() == "https",
              let host = parts.host?.lowercased(),
              parts.port == nil,
              parts.user == nil,
              parts.password == nil,
              trustedHosts.contains(host),
              let url = parts.url else { return nil }
        return url
    }
}

/// vf 12-11: MP subpackageP3/pages/stamp-album/index/index.wxss literals (rpx → pt at the 390 pt design width).
enum StampAlbumMP {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    /// .al-fab 104rpx disc.
    static var fab: CGFloat { rpx(104) }
    /// .al-fab right 40rpx.
    static var fabRight: CGFloat { rpx(40) }
    /// .al-fab bottom var(--cy-space-7) 80rpx above the safe area.
    static var fabBottom: CGFloat { rpx(80) }
}
