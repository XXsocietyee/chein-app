import SwiftUI

/// The player's stamp album (`scene-roam-stamp-album` at the live mini-program): tabs 我的 / 收到的,
/// 共 N 枚 only when the count is a real number above zero, and a received stamp as a square photo
/// with its caption. Sign-in stays 登录. The owned collage album and the passport stay in their own files.
/// mp-states r3: signed out uses the album's 登录后查看自己的册子 with 登录 (nil host = no dead button).
@MainActor struct RoamReceivedStampSignedOutState: View {
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    var subtitle: String? = nil
    var body: some View {
        let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch)
        return ContentUnavailableView {
            Label("objectCards.signIn", systemImage: "person.crop.circle")
        } description: {
            if let subtitle {
                Text(verbatim: subtitle)
            }
        } actions: { CYStateActions {
            if let signIn {
                Button("mp.common.signIn", action: signIn)
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.receivedStamp.signIn")
            }
        } }
        .accessibilityIdentifier("roam.receivedStamp.signInRequired")
    }
}

@MainActor struct RoamReceivedStampSectionView: View {
    @Environment(\.locale) private var locale
    @State private var model: RoamReceivedStampPresentation
    @State private var selectedReceived: RoamAlbumStamp?

    init(model: RoamReceivedStampPresentation) {
        _model = State(initialValue: model)
    }

    init(
        receivedReader: (any RoamExperienceReading)? = nil,
        collectedReader: (any RoamExperienceReading)? = nil,
        initialTab: RoamReceivedStampTab = .collected
    ) {
        _model = State(
            initialValue: RoamReceivedStampPresentation(
                receivedReader: receivedReader,
                collectedReader: collectedReader,
                initialTab: initialTab
            )
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                Picker("roam.album.tabs", selection: Binding(
                    get: { model.selectedTab },
                    set: { tab in
                        model.selectTab(tab)
                        selectedReceived = nil
                        Task { await model.loadNextIfNeeded() }
                    }
                )) {
                    ForEach(model.tabs) { tab in
                        Text(tabLabel(tab))
                            .tag(tab)
                            .accessibilityIdentifier(tab.accessibilityID)
                    }
                }
                .cyAdaptiveSegmented()
                .accessibilityIdentifier("roam.receivedStamp.tabPicker")

                if let activeReader = model.activeReader {
                    RoamExperienceNotice(offline: activeReader.isOfflineExample)
                }

                switch model.activeAvailability {
                case .signInRequired:
                    RoamReceivedStampSignedOutState()

                case .notConfigured:
                    VStack(alignment: .leading, spacing: 8) {
                        RoamExperienceIssue(error: APIError.notConfigured)
                        if let subtitle = model.activeAvailability.statusSubtitle {
                            Text(verbatim: subtitle)
                                .cyText(.bodyCompact)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("roam.receivedStamp.notConfigured")

                case .ready:
                    readyContent
                }
            }
            .padding()
        }
        .navigationTitle(Text("roam.experience.album"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: model.selectedTab) {
            await model.loadNextIfNeeded()
        }
        .refreshable {
            await model.refresh()
        }
        .onDisappear {
            model.cancelPending()
        }
        .onChange(of: model.visibleStamps.map(\.id)) { _, ids in
            if let selectedReceived, !ids.contains(selectedReceived.id) { self.selectedReceived = nil }
        }
        .cySheet(item: $selectedReceived) { stamp in
            receivedDetail(stamp)
        }
        .accessibilityIdentifier("roam.receivedStamp.section")
        .cyDomainScreen(.player)
    }

    @ViewBuilder private var readyContent: some View {
        // Live album-sub: 共 N 枚 only while loaded and the total is truthy. A blank or 0 stays blank.
        if let total = model.totalCount, total > 0 {
            Text("roam.album.sub \(total)")
                .cyText(.bodyMedium)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("roam.receivedStamp.total")
        }

        if let error = model.error, model.visibleStamps.isEmpty {
            // Received: 收到的邮票无法打开 · 重试. Mine: 集邮册无法打开 · 重试.
            RoamExperienceIssue(
                error: error,
                retry: { Task { await model.loadNextIfNeeded() } },
                failureTitle: model.selectedTab == .received
                    ? LocalizedStringKey("roam.receivedStamp.openFailed")
                    : LocalizedStringKey("stampAlbum.openFailed")
            )
        }

        if model.isEmptyStateVisible {
            emptyState
        }

        if !model.visibleStamps.isEmpty {
            stampGrid
            if model.selectedTab == .collected {
                Text("roam.album.mini")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("roam.receivedStamp.mini")
            }
        }

        if model.error != nil, !model.visibleStamps.isEmpty {
            Button {
                Task { await model.loadNextIfNeeded() }
            } label: {
                Text("stampAlbum.continuationRetry")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("roam.receivedStamp.pageRetry")
        }

        if model.isLoading {
            if model.visibleStamps.isEmpty {
                CYSkeleton(variant: .card, label: "roam.stamps.loading")
                    .accessibilityIdentifier("roam.receivedStamp.loading")
            } else {
                ProgressView { Text("stampAlbum.loadingNext") }
                    .accessibilityIdentifier("roam.receivedStamp.loadMoreProgress")
            }
        }

        if model.hasMore && !model.isLoading && model.error == nil && !model.visibleStamps.isEmpty {
            Button {
                Task { await model.loadNextIfNeeded() }
            } label: {
                Text(verbatim: locale.pick("继续展开下一页", "Show the next page"))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .onAppear { Task { await model.loadNextIfNeeded() } }
            .accessibilityIdentifier("roam.receivedStamp.loadMore")
        }

        if model.selectedTab == .received, !model.hasMore, !model.isLoading, model.error == nil, !model.visibleStamps.isEmpty {
            Text("roam.receivedMetadata.end")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("roam.receivedStamp.end")
        }
    }

    @ViewBuilder private var emptyState: some View {
        if model.selectedTab == .received {
            ContentUnavailableView {
                Label {
                    Text("roam.receivedMetadata.empty", tableName: "RoamReceivedStamp")
                } icon: {
                    Image(systemName: "rectangle.stack")
                }
            }
            .accessibilityIdentifier("roam.receivedStamp.empty")
        } else {
            ContentUnavailableView {
                Label("roam.experience.albumEmpty", systemImage: "rectangle.stack")
            }
            .accessibilityIdentifier("roam.receivedStamp.empty")
        }
    }

    private var stampGrid: some View {
        let offline = model.activeReader?.isOfflineExample ?? false
        let received = model.selectedTab == .received
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYSpacing.sm), count: 3), spacing: CYSpacing.sm) {
            ForEach(model.visibleStamps) { stamp in
                if received {
                    Button {
                        selectedReceived = stamp
                    } label: {
                        RoamReceivedStampCell(stamp: stamp, offline: offline)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: locale.pick("查看这枚收到的邮票", "View this received stamp")))
                    .accessibilityIdentifier("roam.receivedStamp.row")
                } else {
                    RoamReceivedStampCell(stamp: stamp, offline: offline)
                        .accessibilityIdentifier("roam.receivedStamp.row")
                }
            }
            if model.selectedTab == .collected, !model.hasMore, model.error == nil, !model.isLoading {
                RoamReceivedStampLockCell()
            }
        }
    }

    private func receivedDetail(_ stamp: RoamAlbumStamp) -> some View {
        let offline = model.activeReader?.isOfflineExample ?? false
        return CYSheet(verbatim: receivedCatalog("roam.receivedMetadata.detail")) {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                RoamReceivedStampPhoto(stamp: stamp, offline: offline, fills: false)
                    .frame(maxWidth: .infinity)
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                    .accessibilityLabel(Text("roam.experience.stampImage"))
                if let caption = trimmedCaption(stamp) {
                    Text(verbatim: caption)
                        .cyText(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                detailRow(
                    locale.pick("来源", "Source"),
                    locale.pick("投一张自己的票换回 · 对方匿名", "Posted one of yours and got this one back. The other person stays anonymous.")
                )
                if let kind = receivedKindTitle(stamp.kind) {
                    detailRow(receivedCatalog("roam.receivedMetadata.kind"), kind)
                }
                if let time = receivedStampMinuteDots(stamp.createTime) {
                    detailRow(locale.pick("拍下时间", "Taken at"), time)
                }
            }
            .accessibilityIdentifier("roam.receivedStamp.detail")
        }
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.md) {
            Text(verbatim: label)
                .foregroundStyle(.secondary)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: value)
                .multilineTextAlignment(.trailing)
        }
        .cyText(.caption)
    }

    private func tabLabel(_ tab: RoamReceivedStampTab) -> LocalizedStringKey {
        switch tab {
        case .collected: "roam.album.tab.mine"
        case .received: "roam.album.tab.received"
        }
    }

    private func receivedCatalog(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), table: "RoamReceivedStamp", locale: locale))
    }

    private func receivedKindTitle(_ kind: Int?) -> String? {
        switch kind {
        case 0: receivedCatalog("roam.receivedMetadata.freePhoto")
        case 1: receivedCatalog("roam.receivedMetadata.cancelledStamp")
        default: nil
        }
    }
}

/// Square stamp cell: the photo fills the tile, and a caption sits on the bottom edge when the server sent one.
@MainActor private struct RoamReceivedStampCell: View {
    @Environment(\.cyPalette) private var palette
    let stamp: RoamAlbumStamp
    let offline: Bool

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .background(palette.bgElevated)
            .overlay {
                RoamReceivedStampPhoto(stamp: stamp, offline: offline, fills: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }
            .overlay(alignment: .bottom) {
                if let caption = trimmedCaption(stamp) {
                    Text(verbatim: caption)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CYSpacing.sm)
                        .padding(.top, CYSpacing.md)
                        .padding(.bottom, CYSpacing.xs)
                        .background {
                            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                        }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            .accessibilityElement(children: .combine)
    }
}

/// Dashed last cell on 我的 once the album is read to the end.
@MainActor private struct RoamReceivedStampLockCell: View {
    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.tertiary)
            }
            .overlay {
                Text("roam.album.lockCell")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.receivedStamp.lock")
    }
}

@MainActor private struct RoamReceivedStampPhoto: View {
    let stamp: RoamAlbumStamp
    let offline: Bool
    var fills: Bool

    var body: some View {
        if offline {
            NativeStampAlbumTile.offlineArt(for: stamp.id, fill: fills)
        } else if let url = NativeStampAlbumTile.safeURL(stamp.picUrl) {
            CYAsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: fills ? .fill : .fit)
                } else if phase.error != nil {
                    missing
                } else {
                    Color.clear
                }
            }
        } else {
            missing
        }
    }

    private var missing: some View {
        Image(systemName: "photo")
            .font(.title2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel(Text("roam.experience.imageUnavailable"))
    }
}

private func trimmedCaption(_ stamp: RoamAlbumStamp) -> String? {
    let caption = stamp.caption?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return caption.isEmpty ? nil : caption
}

/// Live `formatMinuteDots`: China wall time as `yyyy.MM.dd HH:mm`. Unreadable times stay blank.
private func receivedStampMinuteDots(_ raw: String?) -> String? {
    guard let raw else { return nil }
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let date = ReceivedStampChinaTime.instant(text) else { return nil }
    return ReceivedStampChinaTime.minuteDots(date)
}

private enum ReceivedStampChinaTime {
    static let zone = TimeZone(secondsFromGMT: 8 * 3600) ?? .current

    static func instant(_ text: String) -> Date? {
        guard !text.isEmpty else { return nil }
        if text.range(of: #"[zZ]$|[+-]\d\d:?\d\d$"#, options: .regularExpression) != nil {
            let normalized = text.replacingOccurrences(of: " ", with: "T")
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = iso.date(from: normalized) { return date }
            iso.formatOptions = [.withInternetDateTime]
            return iso.date(from: normalized)
        }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.isLenient = false
        for pattern in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm", "yyyy/MM/dd HH:mm:ss", "yyyy-MM-dd"] {
            formatter.dateFormat = pattern
            if let date = formatter.date(from: text), formatter.string(from: date) == text { return date }
        }
        return nil
    }

    static func minuteDots(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy.MM.dd HH:mm"
        return formatter.string(from: date)
    }
}
