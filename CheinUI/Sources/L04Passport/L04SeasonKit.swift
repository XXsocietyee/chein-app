import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Lane-private pieces for the season-stamp pages (kit requests in the PR: L04SeasonBadge enamel-pin view, L04SeasonSeals
// progress row, L04MetaChip, L04BigStats, L04SeasonPoster share card).

extension View {
    func l04SeasonWrap() -> some View { fixedSize(horizontal: false, vertical: true) }
}

enum L04BadgeImages {
    #if canImport(UIKit)
    private static let cache = NSCache<NSString, UIImage>()

    static func image(_ name: String) -> UIImage? {
        if let hit = cache.object(forKey: name as NSString) { return hit }
        guard let url = Bundle.module.url(forResource: name, withExtension: "webp", subdirectory: "Badges")
            ?? Bundle.module.url(forResource: name, withExtension: "webp"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        // O6: keep the decoded bitmap, so the picture is decoded once here instead of at every render commit
        // that shows it in a new layer (same pixels).
        let decoded = image.preparingForDisplay() ?? image
        cache.setObject(decoded, forKey: name as NSString)
        return decoded
    }
    #endif
}

/// `BP.seal`: the enamel-pin badge (lit) or its line-art silhouette (dim); falls back to the ink seal when a glyph has
/// no badge art.
struct L04SeasonBadge: View {
    let glyph: String
    let kind: L04BadgeArt.Kind
    var index: Int? = nil
    var hasMerchant = false
    let size: CGFloat

    var body: some View {
        art
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var art: some View {
        #if canImport(UIKit)
        if let file = L04BadgeArt.file(glyph: glyph, kind: kind, index: index, hasMerchant: hasMerchant),
           let image = L04BadgeImages.image(file) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .opacity(L04BadgeArt.lit(kind) ? 1 : 0.85)
                .shadow(color: L04BadgeArt.lit(kind) ? .black.opacity(0.35) : .clear, radius: size * 0.06, y: size * 0.04)
        } else {
            CheinSeal(kind == .hidden ? "?" : glyph, size: size * 0.8, off: !L04BadgeArt.lit(kind), grid: true)
        }
        #else
        CheinSeal(kind == .hidden ? "?" : glyph, size: size * 0.8, off: !L04BadgeArt.lit(kind), grid: true)
        #endif
    }
}

extension L04SeasonBadge {
    /// One stop of the book: merchant colour version when unlocked, base when stamped, silhouette otherwise.
    init(stamp: L04SeasonStamp, got: Bool, size: CGFloat, preferMerchant: Bool = true) {
        let merchant = got && preferMerchant && stamp.merchant?.got != nil
        self.init(glyph: stamp.glyph, kind: merchant ? .merchant : (got ? .base : .empty), index: stamp.index,
                  hasMerchant: stamp.merchant != nil, size: size)
    }
}

/// `P.r5.seals`: the stops as small 朱砂 seals, the first `got` stamped.
struct L04SeasonSeals: View {
    let glyphs: [String]
    let got: Int
    var size: CGFloat = 24
    var spacing: CGFloat = 5

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(glyphs.indices, id: \.self) { index in
                CheinSeal(glyphs[index], size: size, off: index >= got, grid: true)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("\(got) / \(glyphs.count)"))
    }
}

/// `.bp-chip-t`: clock + time left.
struct L04MetaChip: View {
    let text: String
    var symbol = "clock"

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
    }
}

/// `P.r5.stats`: NRC three-up big numbers.
struct L04BigStats: View {
    let items: [(String, String)]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 2) {
                    Text(items[index].0)
                        .font(.cheinSealNumber(size: 30))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(items[index].1)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// The 公平规则 row (one inset row behind which the policy lives) and the sheet it opens.
struct L04FairRow: View {
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark")
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: 30, height: 30)
                    .background(CheinColor.success.opacity(0.8), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(CheinCopy(zh: "公平规则", en: "Fair rules").text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                    Text(CheinCopy(zh: "基础印章永远免费", en: "Base stamps are always free").text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .buttonStyle(.cheinCard)
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `bp-rules`: three rules with their badges.
struct L04RulesSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(t("公平规则", "Fair rules"))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 6)
                rule(L04SeasonBadge(glyph: "园", kind: .base, index: 1, size: 40), t("基础印章永远免费", "Base stamps are always free"), t("到站定位 + 扫站牌码，不用消费", "Be at the stop and scan its code — no purchase needed"))
                rule(L04SeasonBadge(glyph: "园", kind: .merchant, index: 1, hasMerchant: true, size: 40), t("商家彩色版只是纪念", "Merchant color versions are keepsakes"), t("到店核销解锁 · 不计入集齐", "Unlocked in the shop · not counted for the set"))
                rule(Image(systemName: "gift").font(.chein(.title3)).foregroundStyle(CheinColor.textPrimary).frame(width: 40, height: 40), t("集齐只看基础印章", "Completing counts base stamps only"), t("免费 · 每人 1 份 · 可转赠，不能交易", "Free · one each · can be gifted, never traded"))
                CheinCapsuleButton(t("知道了", "Got it"), haptic: .light) { dismiss() }
                    .padding(.top, 8)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(CheinColor.sheet.ignoresSafeArea())
    }

    private func rule<Lead: View>(_ lead: Lead, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            lead
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).l04SeasonWrap()
                Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).l04SeasonWrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(CheinColor.raised, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// `BP.card`: the plain 3:4 share image (no 9:16 story export since 12-19). Rendered with `ImageRenderer` and handed
/// to the system share sheet (`ShareLink`); nothing rewards sharing.
struct L04SeasonPoster: View {
    let title: String
    let subtitle: String
    let badge: L04SeasonBadge

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            badge.frame(maxWidth: .infinity).padding(.top, 34)
            Spacer(minLength: 0)
            Text(subtitle).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            Text(title).font(.cheinSerif(24, relativeTo: .title2)).foregroundStyle(CheinColor.textPrimary).padding(.top, 2)
            Text(verbatim: "城瘾 Chein").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).padding(.top, 14)
        }
        .padding(20)
        .frame(width: 270, height: 360)
        .background(CheinColor.surface)
        .environment(\.colorScheme, .dark)
    }

    @MainActor
    func image() -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        guard let cg = renderer.cgImage else { return nil }
        return Image(decorative: cg, scale: 3)
    }
}

/// The trailing share button: the system share sheet with the poster.
struct L04PosterShare: View {
    let poster: L04SeasonPoster
    @State var image: Image?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(poster.title, image: image)) {
                    Image(systemName: "square.and.arrow.up").foregroundStyle(CheinColor.textPrimary)
                }
            } else {
                Image(systemName: "square.and.arrow.up").foregroundStyle(CheinColor.textTertiary)
            }
        }
        .accessibilityLabel(Text(CheinCopy(zh: "分享图片", en: "Share image").text(lang)))
        .onAppear { if image == nil { image = poster.image() } }
    }
}

/// A full-width "分享图片" capsule that opens the system share sheet with the poster.
struct L04PosterShareButton: View {
    let poster: L04SeasonPoster
    @State var image: Image?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(poster.title, image: image)) {
                    Label(CheinCopy(zh: "分享图片", en: "Share image").text(lang), systemImage: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.buttonHeight)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(.cheinPill)
            } else {
                CheinCapsuleButton(CheinCopy(zh: "分享图片", en: "Share image").text(lang), action: {}).disabled(true)
            }
        }
        .onAppear { if image == nil { image = poster.image() } }
    }
}

/// Skeleton while a book loads.
struct L04SeasonSkeleton: View {
    @Environment(\.cheinLang) var lang
    var cells = 4

    var body: some View {
        // Reference passport-sets@loading / stamp-set@loading: the seal circle, then a three-up grid of seal circles.
        VStack(spacing: 22) {
            Circle().fill(CheinColor.surface).frame(width: 168, height: 168)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) {
                ForEach(0..<max(cells, 6), id: \.self) { _ in
                    Circle().fill(CheinColor.surface).frame(width: 104, height: 104)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.top, 20)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

/// The page under a cover reached as a route: plain ground; the cover is presented once and closing it leaves.
struct L04CoverLauncher<Cover: View>: View {
    let close: () -> Void
    @ViewBuilder let cover: Cover
    @State var presented = false
    @State var launched = false

    var body: some View {
        CheinColor.ground
            .ignoresSafeArea()
            .onAppear {
                guard !launched else { return }
                launched = true
                presented = true
            }
            .cheinCover(isPresented: $presented, onDismiss: close) { cover }
    }
}

/// 月度回顾 › 更多回顾 (proto recaps.js entry points): the weekly city diary and the latest game recap.
struct L04MoreRecaps: View {
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinLang) private var lang
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CheinSealSectionHeader(t("更多回顾", "More recaps"))
            VStack(spacing: 0) {
                row("person.2.fill", t("本周城市日记", "This week's city diary"), t("俱乐部和好友小队的这一周", "Your club's and crew's week")) { session.open("crew-diary") }
                Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 58)
                row("point.topleft.down.to.point.bottomright.curvepath", t("最近一局回顾", "Latest game recap"), t("外滩夜行计划 · 12月18日", "Bund Night Walk · Dec 18")) { session.open("game-recap") }
            }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func row(_ symbol: String, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: 30, height: 30)
                    .background(CheinColor.strong, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                    Text(subtitle).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinRow)
    }
}
