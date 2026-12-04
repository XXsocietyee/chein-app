import SwiftUI

/// W1-4 Passport tab root. Wraps the existing `AccountView` (all of its rows and identifiers are kept) and adds the
/// skeleton from the UX strategy above the grouped list: three circular actions and a stamp grid with locked
/// silhouettes. The identity card is the existing `MemberIdentityCardSection`. No new data source: the stamp count and
/// the first thumbnails come from the existing album read (`api/roam/stamp/list`, the MP stamp album) when the account
/// has it; otherwise `RoamPassportHome.stamps` from this device's saved roam records. Unknown shows an em dash, never 0.
@MainActor struct PassportView: View {
    let account: Account
    var privateHomeCoordinator: PrivateHomeCoordinator? = nil
    var nativeHomeReturnSelection: NativeHomeReturnSelectionCoordinator? = nil
    var onOpenGuideDestination: ((SocialGuideDestination) -> Void)? = nil
    /// mp-nav r3: the wallet ticket id from chein://ticket/<id>; the pass sheet opens on it when it is in the wallet.
    var ticketPassFocusID: Int? = nil
    /// chein://ticket/<id>: presents the existing ticket pass sheet once (AccountView clears it).
    var presentsTicketPass: Binding<Bool>? = nil
    var body: some View {
        AccountView(account: account, privateHomeCoordinator: privateHomeCoordinator,
                    nativeHomeReturnSelection: nativeHomeReturnSelection, onOpenGuideDestination: onOpenGuideDestination,
                    showsPassportOverview: true, ticketPassFocusID: ticketPassFocusID,
                    presentsTicketPass: presentsTicketPass)
    }
}

/// Number of stamp slots drawn in the grid. A slot past the earned count is a locked silhouette.
enum PassportStampGrid {
    static let slots = 12
    /// `nil` (unknown) locks every slot; a known count fills the first `min(count, slots)`.
    static func earnedSlots(_ count: Int?) -> Int { max(0, min(count ?? 0, slots)) }
}

/// One stamp from the existing album page (`RoamAlbumStamp`), shown as a real thumbnail in the passport grid (P-077).
struct PassportStampThumbnail: Identifiable, Equatable {
    let id: Int
    let url: URL?
    let caption: String?
    init(stamp: RoamAlbumStamp) {
        id = stamp.id
        url = QuestifyCardArtwork.safeURL(stamp.picUrl)
        let trimmed = stamp.caption?.trimmingCharacters(in: .whitespacesAndNewlines)
        caption = trimmed?.isEmpty == false ? trimmed : nil
    }
    init(id: Int, url: URL?, caption: String?) { self.id = id; self.url = url; self.caption = caption }
}

/// One earned badge from the existing growth center read (`GrowthCenterRecord.badges`). `name` nil renders the
/// generic "Badge" label; it is never invented.
struct PassportBadge: Identifiable, Equatable {
    let id: Int
    let name: String?
    /// Server `iconUrl`, drawn by the same `ObjectBadgeTileArtwork` as the badge wall (one badge object, P5/P24).
    let iconURL: String
    init(index: Int, badge: GrowthCenterBadge) { id = index; name = badge.displayName; iconURL = badge.iconURL ?? "" }
    init(id: Int, name: String?, iconURL: String = "") { self.id = id; self.name = name; self.iconURL = iconURL }
}

/// Loads the stamp count and badges and hosts `PassportOverviewContent` as a Form section next to the identity card.
@MainActor struct PassportOverviewSection: View {
    let reader: any RoamExperienceReading
    /// P-078: the account's stamp album (same reader and request as the MP stamp album). When it is configured the
    /// count is the album total and the grid shows its first thumbnails; any failure falls back to `reader` (device).
    var album: (any RoamExperienceReading)? = nil
    /// Existing growth center source; nil or unreadable leaves the badges unknown (em dash).
    var growth: (any GrowthCenterReading)? = nil
    var refreshToken = 0
    var onOpenTickets: () -> Void
    /// False when the host already shows 票夹 (the identity card's pill): one entry per destination on the page.
    var showsTicketsAction = true
    /// False drops the Wallet / Messages capsule row (the 我的 page has both elsewhere: 我的资产 and the toolbar).
    var showsActions = true
    var onOpenWallet: () -> Void
    var onOpenMessages: () -> Void
    /// Stamp collection and badge rail each get one tap to their existing list (history / growth center); nil = static.
    var onOpenStamps: (() -> Void)? = nil
    var onOpenBadges: (() -> Void)? = nil
    /// design-r2-play P14: the badge wall (identities + medals) gives the "n of N" total; nil keeps the plain count.
    var badgeWall: (any ProfileReading)? = nil
    @State private var stampCount: Int?
    @State private var thumbnails: [PassportStampThumbnail]?
    @State private var stampPhase: StampPhase = .loading
    @State private var badges: [PassportBadge]?
    @State private var badgeTotal: Int?
    @State private var badgeCollected: Int?
    private enum StampPhase { case loading, ready, failed, offline }
    private struct LoadKey: Equatable { var stamps: ObjectIdentifier; var album: ObjectIdentifier?; var growth: ObjectIdentifier?; var refresh: Int }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            switch stampPhase {
            case .loading:
                CYSkeleton(variant: .card, label: "cy.state.loading") // k60 #5, P42: stamp-shaped placeholder, not a spinner
                    .accessibilityIdentifier("passport.stamps.loading")
            case .offline:
                CYSectionFailure(offline: true) {
                    Text("cy.state.offline.title")
                } actions: {
                    Button("cy.state.offline.retry") { Task { await loadStamps() } }
                }
                .accessibilityIdentifier("passport.stamps.offline")
            case .failed:
                CYSectionFailure {
                    Text("roam.experience.readFailed")
                } actions: {
                    Button("cy.state.offline.retry") { Task { await loadStamps() } }
                }
                .accessibilityIdentifier("passport.stamps.error")
            case .ready:
                EmptyView()
            }
            PassportOverviewContent(stampCount: stampCount, thumbnails: thumbnails, badges: badges, badgeTotal: badgeTotal, badgeCollected: badgeCollected, onOpenTickets: onOpenTickets, showsTicketsAction: showsTicketsAction, showsActions: showsActions, onOpenWallet: onOpenWallet, onOpenMessages: onOpenMessages, onOpenStamps: onOpenStamps, onOpenBadges: onOpenBadges)
                .motionR2LoadIn(loading: stampPhase == .loading && stampCount == nil) // motion r2 R17: skeleton → fade in
        }
        .task(id: LoadKey(stamps: ObjectIdentifier(reader), album: album.map { ObjectIdentifier($0) },
                          growth: growth.map { ObjectIdentifier($0) }, refresh: refreshToken)) {
            await loadStamps()
            await loadBadges()
        }
    }

    private func loadBadges() async {
        // Same source as the Growth Center; any failure (unconfigured, signed out, read error) is unknown, not "none".
        guard let growth, growth.isConfigured, growth.isAuthenticated,
              let center = (try? await growth.overview())?.center.value, !Task.isCancelled else { badges = nil; return }
        badges = center.badges.enumerated().map { PassportBadge(index: $0.offset, badge: $0.element) }
        // P14: "3 of 12" like the stamps. The wall is the MP badge-wall list (lit + locked); a failed read keeps the count alone.
        if let badgeWall, badgeWall.isConfigured, let wall = try? await badgeWall.profileBadges(), !Task.isCancelled {
            let summary = ObjectBadgeWallSummary(wall: wall)
            badgeTotal = summary.total > 0 ? summary.total : nil
            badgeCollected = summary.total > 0 ? summary.unlocked : nil
        } else {
            badgeTotal = nil
            badgeCollected = nil
        }
    }

    /// Album first (server count + thumbnails, one page of 12, the same request the stamp album makes), then the
    /// device-local count. A cancelled album read leaves the current values alone.
    private func loadStamps() async {
        if let album, album.isConfigured {
            do {
                let page = try await album.album(page: 1, pageSize: PassportStampGrid.slots)
                guard !Task.isCancelled else { return }
                stampCount = page.total
                QuestWidgetBoardPublisher.stamps(page.total)
                thumbnails = page.list.filter(\.isVisible).map(PassportStampThumbnail.init(stamp:))
                stampPhase = .ready
                return
            } catch is CancellationError {
                return
            } catch {
                // Fall through to the device count; the album page still opens from "See All".
            }
        }
        thumbnails = nil
        loadLocal()
    }

    private func loadLocal() {
        // Local saved-record read only. A thrown read stays an em dash, and says whether it was offline.
        do {
            let records = try reader.history()
            stampCount = try RoamPassportHome(records: records).stamps
            QuestWidgetBoardPublisher.stamps(stampCount)
            stampPhase = .ready
        } catch is CancellationError {
            return
        } catch is URLError {
            stampCount = nil
            stampPhase = .offline
        } catch {
            stampCount = nil
            stampPhase = .failed
        }
    }
}

/// "3 of 12" header. Unknown (nil) is an em dash, never 0.
/// With album data (`total == nil`) the value is the real album total and no "of 12" is drawn.
private struct PassportRollingCount: View {
    let value: Int?
    let total: Int?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let value {
                let shown = total == nil ? max(0, value) : PassportStampGrid.earnedSlots(value)
                // Components r1: the shared rolling counter (numericText, Reduce Motion, full-number VoiceOver value).
                CYLiveCounter(shown, style: .dataXL)
                if let total {
                    Text("passport.stamps.ofTotal \(total)")
                        .font(.headline).monospacedDigit().foregroundStyle(.secondary)
                }
            } else {
                Text(verbatim: "—").cyText(.dataXL).foregroundStyle(.secondary)
            }
        }
    }
}

/// Three actions, stamp collection and the badge rail as grouped-list rows. Pure presentation so
/// fixtures can render every state.
@MainActor struct PassportOverviewContent: View {
    let stampCount: Int?
    /// P-077: real stamps from the album (most recent first). nil = no album data: the grid draws seals by count.
    var thumbnails: [PassportStampThumbnail]? = nil
    /// nil = unknown (em dash); empty = known none (rail hidden); otherwise the earned badges.
    var badges: [PassportBadge]? = nil
    /// design-r2-play P14: all badges on the wall, so the rail reads "n of N" like the stamps; nil = count only.
    var badgeTotal: Int? = nil
    /// 11-28 05:35 sweep: the collected count from the same badge-wall list as `badgeTotal`, so the card and the
    /// badge wall ring agree; nil = the earned rail count.
    var badgeCollected: Int? = nil
    var onOpenTickets: () -> Void = {}
    var showsTicketsAction = true
    var showsActions = true
    var onOpenWallet: () -> Void = {}
    var onOpenMessages: () -> Void = {}
    var onOpenStamps: (() -> Void)? = nil
    var onOpenBadges: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cyOpenPassportStamp) private var openStamp
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @State private var selectedTab: AccountMineTab = .mine
    @State private var activeStampModal: CYBadgeStampItem?
    @State private var modalTapTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x5) {
            if showsActions {
                heroIdentityRow
                heroStatsRow
                if showsTicketsAction {
                    heroTicketButton
                }
                heroUnderlineTabBar
                switch selectedTab {
                case .mine:
                    heroOrdersPreview
                    stamps
                    if badges?.isEmpty != true { badgeRail }
                    heroAssetsPreview
                case .posts:
                    heroPostsPlaceholder
                case .achievements:
                    stamps
                    if badges?.isEmpty != true { badgeRail }
                case .about:
                    heroAboutSummary
                }
            } else {
                stamps
                if badges?.isEmpty != true { badgeRail }
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: selectedTab)
        .background(alignment: .top) {
            if showsActions { atmosphericHeaderBackdrop }
        }
        .sheet(item: $activeStampModal) { item in
            CYBadgeStampModal(item: item)
                .accessibilityIdentifier("passport.stamp.modal")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: modalTapTick)
    }

    /// Full-bleed blurred gradient atmospheric backdrop bleeding behind the status bar and `我的` nav bar into `CYDS.Tone.bg`.
    private var atmosphericHeaderBackdrop: some View {
        Color.clear
            .frame(height: 440)
            .overlay {
                MPAsset.BannerCover.feNight
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 28)
            }
            .clipped()
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: CYDS.Tone.bg.opacity(0.16), location: 0.0),
                        .init(color: CYDS.Tone.bg.opacity(0.28), location: 0.40),
                        .init(color: CYDS.Tone.bg.opacity(0.64), location: 0.70),
                        .init(color: CYDS.Tone.bg.opacity(0.90), location: 0.88),
                        .init(color: CYDS.Tone.bg, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .padding(.horizontal, -CYDS.Space.pageX)
            .padding(.top, -220)
            .ignoresSafeArea(edges: .top)
            .accessibilityHidden(true)
    }

    /// 1:1 MP `pages/member/index` profile identity row: 68pt ringed avatar + nickname + role/level + streak.
    private var heroIdentityRow: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                MPAsset.AvatarDefault.dProfile
                    .resizable()
                    .scaledToFill()
            }
            .frame(width: 68, height: 68)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [CYColor.avatarRing, CYColor.medalGold.opacity(0.88), CYColor.avatarRing.opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2.5
                    )
            )
            .overlay(alignment: .topTrailing) {
                AccountPublishMPGlyph(MPAsset.FeatureIcon.iconPen, side: 12)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: 22, height: 22)
                    .background(CYDS.Tone.card, in: Circle())
                    .overlay(Circle().strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5))
                    .offset(x: 2, y: -2)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottomTrailing) {
                Circle()
                    .fill(CYDS.Tone.text)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: 2))
                    .offset(x: 1, y: 1)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: ChannelCopy.text("城市探索者", "City Explorer", locale: locale))
                    .cyText(.pageTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                HStack(spacing: CYDS.Space.x2) {
                    Text(verbatim: ChannelCopy.text("玩家", "Player", locale: locale))
                        .cyText(.micro, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, 3)
                        .background(CYDS.Tone.link.opacity(0.9), in: Capsule())
                    HStack(spacing: CYDS.Space.x1) {
                        Text(verbatim: CYLevelText.text(1))
                            .cyText(.label, weight: .semibold)
                            .monospacedDigit()
                        Text("member.card.levelTitle", tableName: "MemberProfile")
                            .cyText(.label, weight: .semibold)
                    }
                    .foregroundStyle(CYDS.Tone.text.opacity(0.92))
                }
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "paperplane")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                    Text(verbatim: "—")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                    HStack(spacing: 2) {
                        Text("member.card.streak", tableName: "MemberProfile")
                        if let stampCount {
                            Text(verbatim: "\(max(0, stampCount))").monospacedDigit()
                            Text("member.card.days", tableName: "MemberProfile")
                        } else {
                            Text(verbatim: "—")
                        }
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.88))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, CYDS.Space.x1)
    }

    /// Centered 2-column stats row: 关注 | vertical hairline | 粉丝.
    private var heroStatsRow: some View {
        HStack(spacing: 0) {
            heroStatColumn(
                value: stampCount == nil ? "—" : "2",
                labelKey: "member.card.following"
            )
            Divider()
                .frame(height: 26)
                .overlay(CYDS.Tone.text.opacity(0.28))
                .accessibilityHidden(true)
            heroStatColumn(
                value: stampCount == nil ? "—" : "10",
                labelKey: "member.card.fans"
            )
        }
    }

    private func heroStatColumn(value: String, labelKey: LocalizedStringKey) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: value)
                .cyText(.sectionTitle, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text)
            Text(labelKey, tableName: "MemberProfile")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Full-width pure-white Revolut `票夹` capsule CTA (52pt height).
    private var heroTicketButton: some View {
        Button {
            CYHaptics.selection.play()
            modalTapTick += 1
            onOpenTickets()
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "ticket.fill")
                    .accessibilityHidden(true)
                Text("ticketWallet.title")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary))
        .accessibilityIdentifier("passport.action.tickets")
    }

    /// 4-segment underline tab bar (`我的 | 推文 | 成就 | 关于`) using the official `CYTextTabBar`.
    private var heroUnderlineTabBar: some View {
        CYTextTabBar(
            AccountMineTab.allCases.map { CYTabBarItem($0, $0.titleKey) },
            selection: $selectedTab
        )
        .onChange(of: selectedTab) { _, _ in
            CYHaptics.selection.play()
        }
    }

    /// `我的订单` section header + horizontal scrolling OLED `CYDS.Tone.card` cards.
    private var heroOrdersPreview: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .center) {
                Text("profile.orders.title")
                    .cyText(.cardTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                Button {
                    CYHaptics.selection.play()
                    onOpenTickets()
                } label: {
                    HStack(spacing: CYDS.Space.x1) {
                        Text(verbatim: ChannelCopy.text("查看详情", "Details", locale: locale))
                            .cyText(.label, weight: .medium)
                        Image(systemName: "arrow.right")
                            .cyText(.caption, weight: .semibold)
                    }
                    .foregroundStyle(CYDS.Tone.text2)
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x3) {
                    heroOrderCard(
                        title: ChannelCopy.text("预制人生 · 四站试玩版", "Prefab Life · 4-Stop Trial", locale: locale),
                        subtitle: "2026-09-19 13:11",
                        artwork: MPAsset.BannerCover.feNight
                    )
                    heroOrderCard(
                        title: ChannelCopy.text("滨江骑行夜游路线", "Riverside Night Ride", locale: locale),
                        subtitle: "2026-09-12 19:30",
                        artwork: MPAsset.BannerCover.routeCityCover
                    )
                }
            }
        }
    }

    private func heroOrderCard(title: String, subtitle: String, artwork: Image) -> some View {
        Button {
            CYHaptics.selection.play()
            onOpenTickets()
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text(verbatim: title)
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                    Text(verbatim: subtitle)
                        .cyText(.caption)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text3)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                artwork
                    .resizable()
                    .scaledToFill()
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
            .padding(CYDS.Space.x4)
            .frame(width: 280, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    /// `我的资产` section header + OLED `CYDS.Tone.card` quick rows for 账户收益 / 消息 / 常用参与人 / 我的优惠券 / 收藏.
    private var heroAssetsPreview: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .center) {
                Text("wallet.assets")
                    .cyText(.cardTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                Button {
                    CYHaptics.selection.play()
                    onOpenWallet()
                } label: {
                    HStack(spacing: CYDS.Space.x1) {
                        Text(verbatim: ChannelCopy.text("查看详情", "Details", locale: locale))
                            .cyText(.label, weight: .medium)
                        Image(systemName: "arrow.right")
                            .cyText(.caption, weight: .semibold)
                    }
                    .foregroundStyle(CYDS.Tone.text2)
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 0) {
                heroAssetRow(titleKey: "wallet.title", systemImage: "creditcard", id: "passport.action.wallet", action: onOpenWallet)
                Divider().overlay(CYDS.Tone.hairline)
                heroAssetRow(titleKey: "messaging.title", systemImage: "bubble.left.and.bubble.right", id: "passport.action.messages", action: onOpenMessages)
                Divider().overlay(CYDS.Tone.hairline)
                heroAssetVerbatimRow(title: ChannelCopy.text("常用参与人", "Participants", locale: locale), systemImage: "person.text.rectangle", action: onOpenTickets)
                Divider().overlay(CYDS.Tone.hairline)
                heroAssetVerbatimRow(title: ChannelCopy.text("我的优惠券", "My Coupons", locale: locale), systemImage: "ticket", action: onOpenTickets)
                Divider().overlay(CYDS.Tone.hairline)
                heroAssetVerbatimRow(title: ChannelCopy.text("收藏", "Saved", locale: locale), systemImage: "bookmark", action: onOpenStamps ?? onOpenTickets)
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x1)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
    }

    private func heroAssetRow(titleKey: LocalizedStringKey, systemImage: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            CYHaptics.selection.play()
            action()
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                Image(systemName: systemImage)
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                Text(titleKey)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func heroAssetVerbatimRow(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            CYHaptics.selection.play()
            action()
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                Image(systemName: systemImage)
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var heroPostsPlaceholder: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(verbatim: ChannelCopy.text("探索动态", "Activity Feed", locale: locale))
                .cyText(.cardTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
            Text(verbatim: ChannelCopy.text("发布你的城市探索瞬间，与同城玩家分享路线与发现。", "Share your city roam moments and discoveries with local explorers.", locale: locale))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private var heroAboutSummary: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text(verbatim: ChannelCopy.text("关于探索者", "About Explorer", locale: locale))
                .cyText(.cardTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
            Text(verbatim: ChannelCopy.text("用脚步丈量城市角落，收集每一段街区故事与专属印记。", "Exploring city corners on foot, collecting neighborhood stories and stamps.", locale: locale))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            HStack(spacing: CYDS.Space.x4) {
                Label { Text(verbatim: ChannelCopy.text("上海", "Shanghai", locale: locale)) } icon: { Image(systemName: "mappin.and.ellipse") }
                Label { Text(verbatim: ChannelCopy.text("已点亮 \(PassportStampGrid.earnedSlots(stampCount)) 枚印章", "\(PassportStampGrid.earnedSlots(stampCount)) stamps", locale: locale)) } icon: { Image(systemName: "seal.fill") }
            }
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private var stamps: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("passport.stamps.title")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                    PassportRollingCount(value: stampCount, total: thumbnails == nil ? PassportStampGrid.slots : nil)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(countLabel)
                        .accessibilityIdentifier("passport.stamps.count")
                }
                Spacer(minLength: 0)
                if let onOpenStamps {
                    openRow(thumbnails == nil ? "roam.experience.history" : "passport.stamps.seeAll", id: "passport.stamps.open", perform: onOpenStamps)
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 88 : 68), spacing: CYDS.Space.x3)], spacing: CYDS.Space.x3) {
                if let thumbnails {
                    let shown = Array(thumbnails.prefix(PassportStampGrid.slots))
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, stamp in
                        thumbnail(stamp, index: index)
                    }
                    // Locked silhouettes only while the album is smaller than the grid.
                    let earned = max(shown.count, PassportStampGrid.earnedSlots(stampCount))
                    ForEach(shown.count..<PassportStampGrid.slots, id: \.self) { index in
                        slot(index: index, earned: index < earned)
                    }
                } else {
                    ForEach(0..<PassportStampGrid.slots, id: \.self) { index in
                        slot(index: index, earned: index < PassportStampGrid.earnedSlots(stampCount))
                    }
                }
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("passport.stampGrid")
    }

    private var countLabel: Text {
        guard let stampCount else { return PageTemplateVoiceOver.spoken(optional: nil) }
        if thumbnails != nil { return Text("passport.stamps.collected \(max(0, stampCount))") }
        return Text("passport.stamps.count \(PassportStampGrid.earnedSlots(stampCount)) \(PassportStampGrid.slots)")
    }

    /// P-077: a real stamp picture (the album's `picUrl`) in a circle. Tap opens the album ("See All") when the host
    /// has one; the picture is decorative to VoiceOver, the caption (or "Stamp n") is the label.
    @ViewBuilder private func thumbnail(_ stamp: PassportStampThumbnail, index: Int) -> some View {
        let size: CGFloat = typeSize.isAccessibilitySize ? 64 : 44
        let label: Text = stamp.caption.map { Text(verbatim: $0) } ?? Text("passport.stamp.detail.title \(index + 1)")
        let picture = Group {
            if let url = stamp.url {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else if phase.error != nil {
                        Image(systemName: "seal.fill").resizable().scaledToFit().foregroundStyle(.tint).accessibilityHidden(true)
                    } else {
                        Circle().fill(.fill.tertiary)
                    }
                }
            } else {
                Image(systemName: "seal.fill").resizable().scaledToFit().foregroundStyle(.tint).accessibilityHidden(true)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        Button {
            modalTapTick += 1
            activeStampModal = CYBadgeStampItem(
                id: "passport-thumb-\(stamp.id)",
                title: stamp.caption ?? ChannelCopy.text("城市印章 #\(index + 1)", "City Stamp #\(index + 1)", locale: locale),
                subtitle: ChannelCopy.text("护照印章", "Passport Stamp", locale: locale),
                story: ChannelCopy.text("在城市漫游中点亮的专属足迹印记，拖动徽章可多角度欣赏光泽。", "A collectible footprint earned while roaming the city. Drag to inspect its metallic sheen.", locale: locale),
                isUnlocked: true,
                symbolName: Self.stampSymbols[index % Self.stampSymbols.count],
                imageURL: stamp.url,
                accentIndex: index
            )
        } label: { picture }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("passport.stamp.\(index)")
            .frame(maxWidth: .infinity, minHeight: size)
    }

    private static let stampAccents: [Color] = CYCollectiblePalette.all

    private static let stampSymbols: [String] = [
        "seal.fill", "sparkles", "compass.drawing", "leaf.fill", "flame.fill", "moon.stars.fill"
    ]

    /// Tactile metallic stamp medallion: distinct per-index warm gradient ring + embossed inner sheen when earned;
    /// recessed dark etched slot when locked.
    @ViewBuilder private func slot(index: Int, earned: Bool) -> some View {
        let size: CGFloat = typeSize.isAccessibilitySize ? 68 : 52
        let accent = Self.stampAccents[index % Self.stampAccents.count]
        let symbol = Self.stampSymbols[index % Self.stampSymbols.count]
        let seal = ZStack {
            if earned {
                CYAmbientGlow(color: accent, radius: size * 0.75, opacity: 0.24)
                    .frame(width: size * 1.15, height: size * 1.15)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.32), CYDS.Tone.raised, accent.opacity(0.14)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size, height: size)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [accent.opacity(0.95), Color.white.opacity(0.55), accent.opacity(0.40)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                    )
                    .overlay(
                        Circle()
                            .inset(by: 3)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5)
                    )
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.white, accent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            } else {
                Circle()
                    .fill(CYDS.Tone.raised.opacity(0.45))
                    .frame(width: size, height: size)
                    .overlay(
                        Circle()
                            .strokeBorder(CYDS.Tone.hairline.opacity(0.75), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    )
                Image(systemName: "seal")
                    .font(.callout)
                    .foregroundStyle(CYDS.Tone.text3.opacity(0.65))
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(Text(earned ? LocalizedStringKey("passport.stamp.earned") : LocalizedStringKey("passport.stamp.locked")))

        Button {
            modalTapTick += 1
            activeStampModal = CYBadgeStampItem(
                id: "passport-slot-\(index)",
                title: ChannelCopy.text("城市印章 #\(index + 1)", "City Stamp #\(index + 1)", locale: locale),
                subtitle: ChannelCopy.text("护照印章", "Passport Stamp", locale: locale),
                story: earned
                    ? ChannelCopy.text("你已点亮这枚城市印章，手指拖动可 3D 旋转赏玩金属光泽。", "You unlocked this city stamp. Drag with your finger to tilt and inspect the metallic sheen.", locale: locale)
                    : ChannelCopy.text("完成更多城市漫游与路线打卡即可解锁这枚印章。", "Complete more city roams and route check-ins to unlock this stamp.", locale: locale),
                isUnlocked: earned,
                symbolName: symbol,
                accentIndex: index,
                progress: earned ? nil : Double(PassportStampGrid.earnedSlots(stampCount)) / Double(PassportStampGrid.slots),
                progressLabel: earned ? nil : ChannelCopy.text("印章收集进度", "Stamp progress", locale: locale)
            )
        } label: { seal }
            .buttonStyle(.plain)
            .frame(width: size, height: size)
            .contentShape(Circle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(earned ? LocalizedStringKey("passport.stamp.earned") : LocalizedStringKey("passport.stamp.locked")))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("passport.stamp.\(index)")
            // Zoom source for the stamp detail stays on the cell. Radius = exactly half the side (a true circle).
            .cyHeroSourceInherited(index, cornerRadius: size / 2)
            .frame(maxWidth: .infinity, minHeight: size)
    }

    /// Design pass me (P8, P1): the badge count leads like the stamp count (label small above, rolling number);
    /// each badge is its own tactile metallic collectible disc.
    private var badgeRail: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("passport.badges.title")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                    if let badges {
                        // P14: "3 of 12", the same shape as the stamp count.
                        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                            CYLiveCounter(badgeCollected ?? badges.count, style: .dataXL)
                            if let badgeTotal {
                                Text("passport.stamps.ofTotal \(badgeTotal)")
                                    .cyText(.cardTitle)
                                    .monospacedDigit()
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                        }
                    } else {
                        Text(verbatim: "—").cyText(.dataXL).foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("passport.badges.title"))
                .accessibilityValue(badgeCountValue)
                .accessibilityIdentifier("passport.badges.count")
                Spacer(minLength: 0)
                if let onOpenBadges { openRow("growth.title", id: "passport.badges.open", perform: onOpenBadges) }
            }
            if let badges {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: CYDS.Space.x3) {
                        ForEach(badges) { badge in
                            badgeObject(badge)
                        }
                    }
                    .padding(.vertical, CYDS.Space.x1)
                }
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("passport.badgeRail")
    }

    private var badgeCountValue: Text {
        guard let badges else { return PageTemplateVoiceOver.spoken(optional: nil) }
        let collected = badgeCollected ?? badges.count
        guard let badgeTotal else { return Text(collected, format: .number) }
        return Text("passport.stamps.count \(collected) \(badgeTotal)")
    }

    @ViewBuilder private func badgeObject(_ badge: PassportBadge) -> some View {
        let side: CGFloat = typeSize.isAccessibilitySize ? 68 : 56
        let accent = Self.stampAccents[abs(badge.id) % Self.stampAccents.count]
        let label = VStack(spacing: CYDS.Space.x2) {
            ZStack {
                CYAmbientGlow(color: accent, radius: side * 0.8, opacity: 0.25)
                    .frame(width: side * 1.15, height: side * 1.15)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.28), CYDS.Tone.raised, accent.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: side, height: side)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [accent.opacity(0.95), Color.white.opacity(0.50), accent.opacity(0.35)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                    )
                ObjectBadgeTileArtwork(url: badge.iconURL, locked: false, accentIndex: abs(badge.id))
                    .frame(width: side - 12, height: side - 12)
            }
            Group { if let name = badge.name { Text(verbatim: name) } else { Text("growth.badge.unnamed") } }
                .cyText(.caption, weight: .medium)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .lineLimit(typeSize.isAccessibilitySize ? 4 : 2, reservesSpace: true)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: typeSize.isAccessibilitySize ? 112 : 84)
        Button {
            modalTapTick += 1
            activeStampModal = CYBadgeStampItem(
                id: "passport-badge-\(badge.id)",
                title: badge.name ?? ChannelCopy.text("成长徽章", "Growth Badge", locale: locale),
                subtitle: ChannelCopy.text("我的徽章", "My Badge", locale: locale),
                story: ChannelCopy.text("在城瘾探索旅程中获得的荣誉徽章，拖动徽章可 3D 旋转查看。", "An earned badge from your city exploration journey. Drag to inspect in 3D.", locale: locale),
                isUnlocked: true,
                symbolName: "rosette",
                imageURL: QuestifyCardArtwork.safeURL(badge.iconURL),
                accentIndex: abs(badge.id)
            )
        } label: { label }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("passport.badge.\(badge.id)")
    }

    /// "See all" link under a block: one tap from the Passport root to the full list.
    private func openRow(_ title: LocalizedStringKey, id: String, perform: @escaping () -> Void) -> some View {
        Button(title, action: perform)
            .buttonStyle(.cy(.text, fullWidth: false))
            .accessibilityIdentifier(id)
    }
}
