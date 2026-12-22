import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Lane-private pieces for the collectible pages (kit requests in the PR: L21Sticker, L21Group/L21Row, L21Chip,
// L21GlassButton, L21StateBox). Colours are CheinPalette roles only; the sticker art is a bundled image.

extension View {
    func l21Wrap() -> some View { fixedSize(horizontal: false, vertical: true) }
}

/// `SC.sticker`: the object with a white die-cut outline (CapWords) and a soft drop shadow; `silhouette` is the
/// solid dark shape shown for a collectible not found yet.
struct L21Sticker: View {
    let art: String
    let size: CGFloat
    var silhouette = false
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        picture
            // The PNG is 120 × 120 around a 100 × 100 sticker; the outer 10 % only carries the outline.
            .frame(width: size * 1.2, height: size * 1.2)
            .padding(-size * 0.1)
            .shadow(color: silhouette ? .clear : .black.opacity(0.45), radius: 5, x: 0, y: 6)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var picture: some View {
        #if canImport(UIKit)
        if let image = L21Art.image(art) {
            if silhouette {
                Image(uiImage: image).renderingMode(.template).resizable().scaledToFit().foregroundStyle(palette.strong)
            } else {
                Image(uiImage: image).resizable().scaledToFit()
            }
        } else {
            Circle().fill(palette.raised).padding(size * 0.15)
        }
        #else
        Circle().fill(palette.raised).padding(size * 0.15)
        #endif
    }
}

enum L21Art {
    #if canImport(UIKit)
    private static let cache = NSCache<NSString, UIImage>()

    static func image(_ name: String) -> UIImage? {
        if let hit = cache.object(forKey: name as NSString) { return hit }
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Stickers")
            ?? Bundle.module.url(forResource: name, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        // O6: keep the decoded bitmap, so the picture is decoded once here instead of at every render commit
        // that shows it in a new layer (same pixels).
        let decoded = image.preparingForDisplay() ?? image
        cache.setObject(decoded, forKey: name as NSString)
        return decoded
    }
    #endif
}

/// `.sc-glow`: warm light behind a sticker (gold for the hidden variant).
struct L21Glow: View {
    var gold = false
    var diameter: CGFloat = 260

    var body: some View {
        Circle()
            .fill(RadialGradient(
                colors: [CheinColor.d20Light.opacity(gold ? 0.6 : 0.42), CheinColor.d20Light.opacity(gold ? 0.18 : 0.12), .clear],
                center: .center, startRadius: 0, endRadius: diameter / 2
            ))
            .frame(width: diameter, height: diameter)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// `.sc-rar` capsule: rarity (常驻 / 限时 / 隐藏款, with the window), or a state tag (已收下 / 待审核).
struct L21Chip: View {
    enum Tone { case neutral, orange, gold, green, red }
    let title: String
    var tone: Tone = .neutral
    var sparkle = false
    @Environment(\.cheinPalette) private var palette

    static func rarity(_ rarity: L21Rarity, window: CheinCopy? = nil, lang: CheinLang) -> L21Chip {
        let base = rarity.label.text(lang) + (window.map { " · " + $0.text(lang) } ?? "")
        switch rarity {
        case .common: return L21Chip(title: base)
        case .limited: return L21Chip(title: base, tone: .orange)
        case .hidden: return L21Chip(title: base, tone: .gold, sparkle: true)
        }
    }

    private var ink: Color {
        switch tone {
        case .neutral: palette.textSecondary
        case .orange: palette.warning
        case .gold: CheinColor.d20Light
        case .green: palette.success
        case .red: palette.destructive
        }
    }

    var body: some View {
        HStack(spacing: 3) {
            if sparkle { Image(systemName: "sparkles").font(.chein(.caption, weight: .semibold)) }
            Text(title).font(.chein(.caption, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(tone == .neutral ? palette.textPrimary.opacity(0.12) : ink.opacity(0.16), in: Capsule())
    }
}

/// `.sc-grp` + `.sc-row`: one rounded group of rows with hairlines between them.
struct L21Group<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        VStack(spacing: 0) { content }
            .background(palette.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }
}

struct L21Hairline: View {
    @Environment(\.cheinPalette) private var palette
    var inset: CGFloat = 16

    var body: some View {
        Rectangle().fill(palette.separator).frame(height: 0.5).padding(.leading, inset)
    }
}

/// The 32 pt rounded icon tile at the start of a row (`.sc-row .ic`).
struct L21RowIcon: View {
    let symbol: String
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Image(systemName: symbol)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(palette.textPrimary)
            .frame(width: 32, height: 32)
            .background(palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// One `.sc-row`: lead (icon or picture), title + optional subtitle, optional value, chevron when tappable.
struct L21Row<Lead: View>: View {
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var action: (() -> Void)? = nil
    @ViewBuilder let lead: Lead
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        if let action {
            Button(action: action) { line(chevron: true) }
                .buttonStyle(.cheinRow)
        } else {
            line(chevron: false).accessibilityElement(children: .combine)
        }
    }

    private func line(chevron: Bool) -> some View {
        HStack(spacing: 12) {
            lead
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.body, weight: .medium)).foregroundStyle(palette.textPrimary).l21Wrap()
                if let subtitle {
                    Text(subtitle).font(.chein(.footnote)).foregroundStyle(palette.textSecondary).l21Wrap()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                Text(value).font(.chein(.subhead)).foregroundStyle(palette.textSecondary).multilineTextAlignment(.trailing)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(palette.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

extension L21Row where Lead == EmptyView {
    init(title: String, subtitle: String? = nil, value: String? = nil, action: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, value: value, action: action) { EmptyView() }
    }
}

/// `.sc-lbl`: the small grey label above a group.
struct L21Label: View {
    let text: String
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(palette.textSecondary)
            .padding(.horizontal, 4)
            .padding(.top, 22)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.sc-foot`: grey footnote.
struct L21Foot: View {
    let text: String
    var centered = false
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(palette.textSecondary)
            .multilineTextAlignment(centered ? .center : .leading)
            .l21Wrap()
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            .padding(.horizontal, 6)
            .padding(.top, 8)
    }
}

/// `.sc-rb` / `.sc-chips button`: a round glass button over the camera picture.
struct L21GlassButton: View {
    let symbol: String
    let label: String
    var diameter: CGFloat = 44
    let action: () -> Void
    @State var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: diameter, height: diameter)
                .background(.ultraThinMaterial, in: Circle())
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Circle())
        }
        .buttonStyle(.cheinPill)
        .accessibilityLabel(Text(label))
        .cheinHaptic(.light, trigger: taps)
    }
}

/// `.sc-banner` warn / err / ok.
struct L21Banner: View {
    enum Tone { case warn, error, ok }
    let tone: Tone
    let title: String
    let lines: [String]
    @Environment(\.cheinPalette) private var palette

    private var ink: Color {
        switch tone {
        case .warn: palette.warning
        case .error: palette.destructive
        case .ok: palette.success
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: tone == .ok ? "checkmark.circle.fill" : tone == .warn ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill")
                .font(.chein(.body, weight: .semibold))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.subhead, weight: .semibold)).l21Wrap()
                ForEach(lines, id: \.self) { line in
                    Text(line).font(.chein(.footnote)).foregroundStyle(palette.textSecondary).l21Wrap()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(ink.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Loading / error / signed-out / empty block (`ui.error`, `ui.signedOut`).
struct L21StateBox: View {
    let symbol: String
    let title: String
    var detail: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinPalette) private var palette
    @State var taps = 0

    var body: some View {
        VStack(spacing: L21StateMetric.gap) {
            glyph
                .padding(.bottom, L21StateMetric.glyphBottom)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .l21Wrap()
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .l21Wrap()
            }
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                        .padding(.horizontal, L21StateMetric.actionSide)
                        .frame(minHeight: CheinHit.minimum)
                        .background(palette.primaryFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.cheinPill)
                .cheinHaptic(.light, trigger: taps)
                .padding(.top, L21StateMetric.actionTop)
            }
        }
        .padding(.horizontal, L21StateMetric.side)
        .padding(.top, L21StateMetric.top)
        .padding(.bottom, L21StateMetric.bottom)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    /// c7 `.state-box .ico`: 64 pt tile (radius 20, raised gradient, hairline) inside two faint rings (104 / 148 pt)
    /// that never take layout space.
    private var glyph: some View {
        Image(systemName: symbol)
            .font(.chein(.title3, weight: .semibold))
            .foregroundStyle(palette.textPrimary)
            .frame(width: L21StateMetric.tile, height: L21StateMetric.tile)
            .background(
                LinearGradient(colors: [palette.raised, palette.surface], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: L21StateMetric.tileRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: L21StateMetric.tileRadius, style: .continuous)
                    .strokeBorder(palette.textPrimary.opacity(0.14), lineWidth: 0.5)
            )
            .background {
                Circle()
                    .strokeBorder(palette.textPrimary.opacity(0.07), lineWidth: 1)
                    .frame(width: L21StateMetric.innerRing, height: L21StateMetric.innerRing)
                    .overlay {
                        Circle()
                            .strokeBorder(palette.textPrimary.opacity(0.035), lineWidth: 1)
                            .frame(width: L21StateMetric.outerRing, height: L21StateMetric.outerRing)
                    }
                    .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }
}

/// c7 `.state-box` measures (CSS px = pt): 28 / 20 padding, 8 gap, 10 under the tile, 14 above the action.
enum L21StateMetric {
    static let tile: CGFloat = 64
    static let tileRadius: CGFloat = 20
    static let innerRing: CGFloat = 104
    static let outerRing: CGFloat = 148
    static let gap: CGFloat = 8
    static let glyphBottom: CGFloat = 10
    static let actionTop: CGFloat = 14
    static let actionSide: CGFloat = 22
    static let side: CGFloat = 20
    static let top: CGFloat = 56
    static let bottom: CGFloat = 28
}

/// The camera picture under the AR pages (`.sc-cam.shop`) with its top and bottom scrims; `dim` darkens it for a card.
struct L21CameraGround: View {
    var dim = false
    var stage = false
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Group {
            if stage {
                RadialGradient(colors: [CheinPalette.player.raised, CheinPalette.player.ground], center: .init(x: 0.5, y: 0.4), startRadius: 0, endRadius: 520)
            } else {
                CheinPicture(L21Sample.cameraPicture)
                    .overlay {
                        LinearGradient(stops: [
                            .init(color: .black.opacity(0.45), location: 0), .init(color: .clear, location: 0.22),
                            .init(color: .clear, location: 0.6), .init(color: .black.opacity(0.6), location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    }
                    .overlay { if dim { Color.black.opacity(0.62) } }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// `.sc-card`: the light card over the dimmed camera (step cards, 要到店里才能收下).
struct L21CameraCard<Actions: View>: View {
    let kicker: String
    var kickerTone: Color? = nil
    let title: String
    var bullets: [String] = []
    var message: String? = nil
    @ViewBuilder let actions: Actions

    private var p: CheinPalette { .merchant }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(kicker).font(.chein(.footnote, weight: .semibold)).foregroundStyle(kickerTone ?? p.accent)
            Text(title).font(.chein(.title2, weight: .bold)).foregroundStyle(p.textPrimary).l21Wrap()
                .padding(.top, 4).padding(.bottom, 10)
            if !bullets.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(bullets, id: \.self) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: "•").accessibilityHidden(true)
                            Text(line).l21Wrap()
                        }
                        .font(.chein(.subhead))
                        .foregroundStyle(p.textSecondary)
                    }
                }
                .padding(.bottom, 18)
            }
            if let message {
                Text(message).font(.chein(.subhead)).foregroundStyle(p.textSecondary).l21Wrap().padding(.bottom, 16)
            }
            actions
        }
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .environment(\.cheinPalette, .merchant)
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
    }
}

/// Opens a shop in a maps app (`SC.mapsSheet`): Apple Maps everywhere, plus 高德 / 百度 in China.
enum L21Maps {
    static func options(_ query: String, lang: CheinLang) -> [(String, URL?)] {
        let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return [
            (CheinCopy(zh: "苹果地图", en: "Apple Maps").text(lang), URL(string: "maps://?q=\(q)")),
            (CheinCopy(zh: "高德地图", en: "Amap").text(lang), URL(string: "iosamap://poi?sourceApplication=chein&keywords=\(q)")),
            (CheinCopy(zh: "百度地图", en: "Baidu Maps").text(lang), URL(string: "baidumap://map/place/search?query=\(q)&src=chein"))
        ]
    }
}

extension View {
    /// The system action sheet with the maps apps for one shop.
    func l21MapsSheet(isPresented: Binding<Bool>, title: String, query: String, lang: CheinLang, open: @escaping (URL) -> Void) -> some View {
        cheinActions(title, isPresented: isPresented, actions: L21Maps.options(query, lang: lang).map { option in
            CheinPopupAction(option.0) { if let url = option.1 { open(url) } }
        })
    }
}

/// S2: `CheinUnavailable` in the page's palette. The kit view draws the player ink, which on the merchant paper is
/// light-on-light (about 1.1:1); this one reads `cheinPalette`, so sc-merchant-home and sc-make keep ≥ 4.5:1 text in
/// their light role. Same copy, layout and identifier as the kit view.
struct L21Unavailable: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "clock")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityHidden(true)
            Text(CheinUnavailable.notOpenTitle.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(CheinUnavailable.notOpenDetail.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.sectionTop)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chein.unavailable")
    }
}
