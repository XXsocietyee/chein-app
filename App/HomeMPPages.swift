import SwiftUI

// vf-home-search 12-11 (owner: ≥ 98 % like the mini-program): the building blocks of the MP 首页 redesign of 12-08
// (pages/index/index.wxml + index.wxss, "每块一屏"): every block is one full-screen black page (`hx-page`) with the
// section head at 15.2 % of the page height, a label at 29.1 %, the body between 33.4 % and 84.1 %, and a chevron at
// 87.4 %. Sizes are the MP rpx values converted on the page width (750 rpx = page width). Colours on photos are the
// MP's literal white / black inks (`ds-ok` in the wxss); everything else reads the CYDS tokens.

/// MP `pages/index` literal inks (index.wxss, all marked `ds-ok` there: white type on photos, black pages).
enum HomeMPInk {
    /// `.hx-page` / page background: --cy-color-bg-page #000 (the player side is dark-only).
    static let page = CYDS.Tone.bg
    static let onPhoto = CYDS.Tone.onMedia
    /// `.hx-label`, `.hx-city .v3-hero-mem-loc`: rgba(255,255,255,.85).
    static let label = Color.white.opacity(0.85)
    /// `.hx-copy-body`: rgba(255,255,255,.82).
    static let copy = Color.white.opacity(0.82)
    /// `.v2-feyebrow`: rgba(255,255,255,.78).
    static let eyebrow = Color.white.opacity(0.78)
    /// `.hx-chev` stroke: rgba(255,255,255,.45).
    static let chevron = Color.white.opacity(0.45)
    /// `.hx-bar` track: rgba(255,255,255,.25).
    static let barTrack = Color.white.opacity(0.25)
    /// `.v2-ftag` fill: rgba(255,255,255,.2).
    static let tagFill = Color.white.opacity(0.2)
    /// `.hx-ev-dist` fill: rgba(0,0,0,.5).
    static let distanceFill = Color.black.opacity(0.5)
    /// `.hx-btn` / `.hx-ev-date`: #fff fill, #000 ink.
    static let buttonFill = CYDS.Tone.onMedia
    static let buttonInk = CYDS.Tone.bg
    /// `.hx-shade` (hero): linear-gradient(90deg, rgba(0,0,0,.6), rgba(0,0,0,.15)).
    static let heroShadeLeading = Color.black.opacity(0.6)
    static let heroShadeTrailing = Color.black.opacity(0.15)
    /// `.hx-shade--photo`: rgba(0,0,0,.55) 0 %, 0 30 %, .35 55 %, .85 100 %.
    static let photoShadeTop = Color.black.opacity(0.55)
    static let photoShadeMiddle = Color.black.opacity(0.35)
    static let photoShadeBottom = Color.black.opacity(0.85)
    /// `.v3-reco-hero-mask`: rgba(0,0,0,.15) 35 % → rgba(2,1,5,.94) 100 %.
    static let recoMaskTop = Color.black.opacity(0.15)
    static let recoMaskBottom = Color.black.opacity(0.94)
    /// `.v2-fcard::after`: bottom 70 %, transparent → rgba(0,0,0,.72).
    static let feedScrim = Color.black.opacity(0.72)
    static let clear = Color.black.opacity(0)
    /// `.v3-reco-tag--beta` fill: --cy-color-status-info-soft rgba(76,134,255,.14).
    static let betaAlpha: Double = 0.14
    /// `.v3-avatar` ring: 4rpx --cy-color-border-strong rgba(255,255,255,.16).
    static let avatarRing = Color.white.opacity(0.16)
}

/// MP `/images/home-hero-<key>.jpg` posters (`buildHomeActionBanners` order: fog, club, friends, shop).
enum HomeMPAsset {
    static var heroFog: Image { Image("images_home_hero_fog") }
    static var heroClub: Image { Image("images_home_hero_club") }
    static var heroFriends: Image { Image("images_home_hero_friends") }
    static var heroShop: Image { Image("images_home_hero_shop") }
    static var heroPosters: [Image] { [heroFog, heroClub, heroFriends, heroShop] }
}

/// The 首页 scroll offset, for MP `_navUp` (`scrollTop > 120`).
struct HomeMPScrollOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Zero-height probe at the top of the 首页 stack that reports how far the page has scrolled.
struct HomeMPScrollProbe: View {
    static let space = "home.mp.scroll"

    var body: some View {
        GeometryReader { geometry in
            Color.clear.preference(key: HomeMPScrollOffsetKey.self, value: -geometry.frame(in: .named(Self.space)).minY)
        }
        .frame(height: 0)
        .accessibilityHidden(true)
    }
}

/// One MP `hx-page` with a head, the optional `hx-label` (主题 THEMES), a body between 33.4 % and 84.1 %, the optional
/// `hx-bar` and the chevron.
struct HomeMPPageFrame<Content: View>: View {
    let page: CGSize
    let head: LocalizedStringKey
    let english: String
    var showsLabel: Bool = true
    var barCount: Int? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        let inset = MPMetrics.rpx(HomeMPLayout.inset, width: page.width)
        ZStack(alignment: .topLeading) {
            HomeMPInk.page
            HomeMPHead(title: head, english: english)
                .padding(.horizontal, inset)
                .padding(.top, page.height * HomeMPLayout.headTop)
            if showsLabel {
                Text("homeFeed.mp.themesLabel")
                    .cyText(.bodyCompact)
                    .foregroundStyle(HomeMPInk.label)
                    .padding(.horizontal, inset)
                    .padding(.top, page.height * HomeMPLayout.labelTop)
                    .accessibilityHidden(true)
            }
            content()
                .frame(width: page.width, height: page.height * (1 - HomeMPLayout.bodyTop - HomeMPLayout.bodyBottom),
                       alignment: .topLeading)
                .padding(.top, page.height * HomeMPLayout.bodyTop)
            if let barCount {
                HomeMPBar(width: page.width, count: barCount)
                    .padding(.leading, inset)
                    .padding(.top, page.height * HomeMPLayout.barTop)
            }
            HomeMPChevron(width: page.width)
                .position(x: page.width / 2, y: page.height * HomeMPLayout.chevronTop)
        }
        .frame(width: page.width, height: page.height)
        .clipped()
        .accessibilityElement(children: .contain)
    }
}

/// MP page geometry (index.wxss `hx-*`), as fractions of the page height and rpx values.
enum HomeMPLayout {
    static let headTop: CGFloat = 0.152
    static let labelTop: CGFloat = 0.291
    static let bodyTop: CGFloat = 0.334
    static let bodyBottom: CGFloat = 0.159
    static let barTop: CGFloat = 0.85
    static let chevronTop: CGFloat = 0.874
    static let ctasTop: CGFloat = 0.545
    static let cityTop: CGFloat = 0.817
    static let copyBottom: CGFloat = 0.152
    static let publishCopyTop: CGFloat = 0.67
    /// `left: 42rpx; right: 42rpx`.
    static let inset: CGFloat = 42
}

extension View {
    /// MP `.hx-en` / `.hx-brand` / `.hx-mi-en` / `.hx-cta-en`: "DIN Condensed" bold, upper case, set on the CY scale.
    func homeMPCondensed(_ style: CYTextStyle) -> some View {
        cyText(style, weight: .bold).fontWidth(.condensed)
    }
}

/// `.hx-head`: the zh title (46rpx / 800) over the upper-case English line (31rpx condensed), white.
struct HomeMPHead: View {
    let title: LocalizedStringKey
    let english: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .cyText(.sheetTitle, weight: .heavy)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: english)
                .homeMPCondensed(.bodyCompact)
                .accessibilityHidden(true)
        }
        .foregroundStyle(HomeMPInk.onPhoto)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// `.hx-chev`: a 22rpx square rotated 45° with 4rpx right / bottom strokes at 45 % white. Decorative.
struct HomeMPChevron: View {
    let width: CGFloat

    var body: some View {
        let side = MPMetrics.rpx(22, width: width)
        let stroke = MPMetrics.rpx(4, width: width)
        ZStack(alignment: .bottomTrailing) {
            Rectangle().fill(HomeMPInk.chevron).frame(width: stroke, height: side)
            Rectangle().fill(HomeMPInk.chevron).frame(width: side, height: stroke)
        }
        .frame(width: side, height: side)
        .rotationEffect(.degrees(45))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// `.hx-bar`: 238 × 6rpx track at 25 % white, the white fill 1 / N wide.
struct HomeMPBar: View {
    let width: CGFloat
    let count: Int

    var body: some View {
        let track = MPMetrics.rpx(238, width: width)
        ZStack(alignment: .leading) {
            Rectangle().fill(HomeMPInk.barTrack)
            Rectangle().fill(HomeMPInk.onPhoto).frame(width: track / CGFloat(max(count, 1)))
        }
        .frame(width: track, height: MPMetrics.rpx(6, width: width))
        .accessibilityHidden(true)
    }
}

/// `.hx-btn`: 92rpx white pill, 54rpx side padding, 31rpx / 700 black label. Press = 0.97 + light haptic.
struct HomeMPPillButton: View {
    let title: LocalizedStringKey
    let width: CGFloat
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button {
            CYHaptic.select()
            action()
        } label: {
            Text(title)
                .cyText(.bodyCompact, weight: .bold)
                .foregroundStyle(HomeMPInk.buttonInk)
                .padding(.horizontal, MPMetrics.rpx(54, width: width))
                .frame(minHeight: max(MPMetrics.rpx(92, width: width), CYDS.Size.touch))
                .background(HomeMPInk.buttonFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
        .accessibilityIdentifier(identifier)
    }
}

/// MP `sec-club` / `sec-shop` (`hx-page hx-photo`): full-bleed photo, the photo shade, the head, then the lead, body and
/// one white pill at 15.2 % from the bottom. MP `sec-pub` (no photo): the head, the body at 67 % and the pill.
struct HomeMPPhotoPage: View {
    let photo: Image?
    let title: LocalizedStringKey
    let english: String
    let lead: LocalizedStringKey?
    let bodyText: LocalizedStringKey
    let actionTitle: LocalizedStringKey
    let identifier: String
    let size: CGSize
    let action: () -> Void

    var body: some View {
        let inset = MPMetrics.rpx(HomeMPLayout.inset, width: size.width)
        ZStack(alignment: .topLeading) {
            HomeMPInk.page
            if let photo {
                photo
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .accessibilityHidden(true)
                LinearGradient(
                    stops: [
                        .init(color: HomeMPInk.photoShadeTop, location: 0),
                        .init(color: HomeMPInk.clear, location: 0.3),
                        .init(color: HomeMPInk.photoShadeMiddle, location: 0.55),
                        .init(color: HomeMPInk.photoShadeBottom, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .accessibilityHidden(true)
            }
            HomeMPHead(title: title, english: english)
                .padding(.horizontal, inset)
                .padding(.top, size.height * HomeMPLayout.headTop)
            if photo == nil {
                // `.hx-copy--pub { top: 67% }`.
                copy
                    .padding(.horizontal, inset)
                    .padding(.top, size.height * HomeMPLayout.publishCopyTop)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
            } else {
                // `.hx-copy { bottom: 15.2% }`.
                copy
                    .padding(.horizontal, inset)
                    .padding(.bottom, size.height * HomeMPLayout.copyBottom)
                    .frame(width: size.width, height: size.height, alignment: .bottomLeading)
            }
            if photo == nil {
                HomeMPChevron(width: size.width)
                    .position(x: size.width / 2, y: size.height * HomeMPLayout.chevronTop)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private var copy: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let lead {
                Text(lead)
                    .cyText(.pageTitle, weight: .heavy)
                    .foregroundStyle(HomeMPInk.onPhoto)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, MPMetrics.rpx(20, width: size.width))
            }
            Text(bodyText)
                .cyText(.bodyCompact)
                .foregroundStyle(HomeMPInk.copy)
                .fixedSize(horizontal: false, vertical: true)
            HomeMPPillButton(title: actionTitle, width: size.width, identifier: identifier + ".action", action: action)
                .padding(.top, MPMetrics.rpx(36, width: size.width))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// MP `.v3-reco-card.hx-reco-card` (推荐主题): 662rpx wide, the rail's full height, 20rpx corners, scaled .915 from its
/// leading edge; cover, the dark mask, then tags (Beta 试玩 / the type or first category), the 58rpx title and the meta.
struct HomeMPRecoCard: View {
    let item: HomeFeedItem
    let meta: String?
    let width: CGFloat
    let height: CGFloat

    @Environment(\.locale) private var locale

    var body: some View {
        let cardWidth = MPMetrics.rpx(662, width: width)
        let shape = RoundedRectangle(cornerRadius: MPMetrics.rpx(20, width: width), style: .continuous)
        ZStack(alignment: .bottomLeading) {
            CYDS.Tone.card
            cover
                .frame(width: cardWidth, height: height)
                .clipped()
            LinearGradient(
                stops: [
                    .init(color: HomeMPInk.recoMaskTop, location: 0.35),
                    .init(color: HomeMPInk.recoMaskBottom, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 0) {
                if item.isBeta || tag != nil {
                    HStack(spacing: MPMetrics.rpx(12, width: width)) {
                        if item.isBeta {
                            Text("topic.source.betaBadge")
                                .cyText(.micro, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                                .modifier(HomeMPRecoTag(fill: CYDS.Tone.info.opacity(HomeMPInk.betaAlpha), stroke: nil, width: width))
                        }
                        if let tag {
                            Text(verbatim: tag)
                                .cyText(.micro)
                                .foregroundStyle(CYDS.Tone.text2)
                                .modifier(HomeMPRecoTag(fill: CYDS.Tone.card, stroke: CYDS.Tone.text, width: width))
                        }
                    }
                    .padding(.bottom, MPMetrics.rpx(16, width: width))
                }
                Text(verbatim: item.name)
                    .cyText(.pageTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let meta, !meta.isEmpty {
                    Text(verbatim: meta)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                        .padding(.top, MPMetrics.rpx(16, width: width))
                }
            }
            .padding(.horizontal, MPMetrics.rpx(32, width: width))
            .padding(.bottom, MPMetrics.rpx(36, width: width))
        }
        .frame(width: cardWidth, height: height)
        .clipShape(shape)
        .contentShape(shape)
        .scaleEffect(0.915, anchor: .leading)
    }

    /// MP `_buildRecoHero` `tags[0]`: productType 1 → 城市定向, 2 → 自由探索, otherwise the first category.
    private var tag: String? {
        switch item.productType {
        case 1: return appLocalized("homeFeed.type.orienteering", locale: locale)
        case 2: return appLocalized("homeFeed.type.freeExplore", locale: locale)
        default: return item.featuredCategoryTags.first
        }
    }

    @ViewBuilder private var cover: some View {
        if let url = QuestifyCardArtwork.safeURL(item.imageURL) {
            PlayerFeedRemoteImage(url: url, maxPixel: 1200,
                                  placeholder: { fallback },
                                  failure: { fallback })
        } else {
            fallback
        }
    }

    private var fallback: some View {
        CYCarouselFallback.recoHero.image.resizable().scaledToFill()
    }
}

/// `.v3-reco-tag`: 8rpx × 18rpx padding pill, 22rpx / 500.
private struct HomeMPRecoTag: ViewModifier {
    let fill: Color
    let stroke: Color?
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.vertical, MPMetrics.rpx(8, width: width))
            .padding(.horizontal, MPMetrics.rpx(18, width: width))
            .background(fill, in: Capsule())
            .overlay {
                if let stroke {
                    Capsule().strokeBorder(stroke, lineWidth: CYDS.Size.hairline)
                }
            }
    }
}

/// MP `.hx-ev` (附近活动 / 即将上线): a 408 × 573rpx photo with 27rpx corners, the white type tag on its leading edge,
/// the distance pill on the trailing side, then the 32rpx / 700 title in one line.
struct HomeMPEventCard: View {
    let item: HomeFeedItem
    /// `城市定向` / `自由探索` for 附近活动; `remainingTime || 即将开始` for 即将上线.
    let tag: String
    let distance: String?
    let fallback: CYCarouselFallback
    let width: CGFloat

    var body: some View {
        let cardWidth = MPMetrics.rpx(408, width: width)
        let shape = RoundedRectangle(cornerRadius: MPMetrics.rpx(27, width: width), style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                CYDS.Tone.card
                cover
                    .frame(width: cardWidth, height: MPMetrics.rpx(573, width: width))
                    .clipped()
                Text(verbatim: tag)
                    .cyText(.caption, weight: .bold)
                    .foregroundStyle(HomeMPInk.buttonInk)
                    .lineLimit(1)
                    .padding(.vertical, MPMetrics.rpx(10, width: width))
                    .padding(.horizontal, MPMetrics.rpx(20, width: width))
                    .background(HomeMPInk.buttonFill,
                                in: UnevenRoundedRectangle(bottomTrailingRadius: MPMetrics.rpx(16, width: width),
                                                           topTrailingRadius: MPMetrics.rpx(16, width: width),
                                                           style: .continuous))
                    .padding(.top, MPMetrics.rpx(24, width: width))
                if let distance, !distance.isEmpty {
                    Text(verbatim: distance)
                        .cyText(.micro, weight: .semibold)
                        .foregroundStyle(HomeMPInk.onPhoto)
                        .lineLimit(1)
                        .padding(.vertical, MPMetrics.rpx(6, width: width))
                        .padding(.horizontal, MPMetrics.rpx(16, width: width))
                        .background(HomeMPInk.distanceFill, in: Capsule())
                        .padding(.top, MPMetrics.rpx(24, width: width))
                        .padding(.trailing, MPMetrics.rpx(16, width: width))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .frame(width: cardWidth, height: MPMetrics.rpx(573, width: width))
            .clipShape(shape)
            Text(verbatim: item.name)
                .cyText(.cardTitle, weight: .bold)
                .foregroundStyle(HomeMPInk.onPhoto)
                .lineLimit(1)
                .padding(.top, MPMetrics.rpx(24, width: width))
        }
        .frame(width: cardWidth, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var cover: some View {
        if let url = QuestifyCardArtwork.safeURL(item.imageURL) {
            PlayerFeedRemoteImage(url: url, maxPixel: 900,
                                  placeholder: { fallbackImage },
                                  failure: { fallbackImage })
        } else {
            fallbackImage
        }
    }

    private var fallbackImage: some View {
        fallback.image.resizable().scaledToFill()
    }
}
