import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// What the share image shows: one plain 3:4 card (`BP.card` r34). Owner 12-19: no 9:16 story, no recap video.
struct L04SeasonShareCard: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var subtitle: CheinCopy = L04SeasonCopy.shareTitleSuffix
    let pin: L04Pin

    static func book(_ book: L04SeasonBook) -> L04SeasonShareCard {
        L04SeasonShareCard(title: book.name, pin: L04Pin(setID: book.id, kind: .set(started: true), size: 96))
    }
}

/// The 3:4 card itself: paper ground, the pin, small spaced subtitle, serif title, brand footer.
struct L04SeasonCardArt: View {
    let card: L04SeasonShareCard
    let lang: CheinLang
    var width: CGFloat = 158

    var body: some View {
        let scale = width / 158
        ZStack {
            L04SeasonTone.paper
            VStack(spacing: 10 * scale) {
                L04Pin(number: card.pin.number, setID: card.pin.setID, hasMerchant: card.pin.hasMerchant, kind: card.pin.kind, size: 76 * scale)
                VStack(spacing: 3 * scale) {
                    Text(card.subtitle.text(lang))
                        .font(.system(size: 9 * scale, weight: .bold))
                        .tracking(1.3 * scale)
                        .foregroundStyle(L04SeasonTone.paperMuted)
                    Text(card.title.text(lang))
                        .font(.system(size: 15 * scale, weight: .heavy, design: .serif))
                        .foregroundStyle(L04SeasonTone.paperInk)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .padding(.horizontal, 8 * scale)
            }
            VStack(spacing: 1 * scale) {
                Spacer(minLength: 0)
                Text(L04SeasonCopy.brand.text(lang))
                    .font(.system(size: 9 * scale))
                    .foregroundStyle(L04SeasonTone.paperMuted)
            }
            .padding(.bottom, 7 * scale)
        }
        .frame(width: width, height: width * 4 / 3)
        .clipShape(RoundedRectangle(cornerRadius: 18 * scale, style: .continuous))
    }
}

/// 分享图片 — C sheet (`bp-share`): the 3:4 preview, the system share sheet (WeChat / Moments / RED / Messages … are
/// the system's own targets; 存储图像 is the system's Save Image), and the 150 m note.
struct L04SeasonShareSheet: View {
    let card: L04SeasonShareCard
    @Environment(\.cheinLang) private var lang
    @State private var rendered: Image?
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                Text(L04SeasonCopy.shareImage.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.top, CheinSpace.side + 4)
                    .accessibilityAddTraits(.isHeader)
                L04SeasonCardArt(card: card, lang: lang)
                    .shadow(color: CheinColor.settingsGround.opacity(0.45), radius: 18, y: 14)
                    .scaleEffect(shown ? 1 : 0.92)
                    .opacity(shown ? 1 : 0)
                    .accessibilityElement(children: .combine)
                if let rendered {
                    ShareLink(
                        item: rendered,
                        preview: SharePreview(card.title.text(lang), image: rendered)
                    ) {
                        Text(L04SeasonCopy.shareImage.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .padding(.horizontal, CheinSpace.side + 4)
                }
                Text(L04SeasonCopy.shareHide.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap(.center)
                    .padding(.horizontal, CheinSpace.side + 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, CheinSpace.side)
        }
        .onAppear {
            render()
            if reduceMotion { shown = true } else { withAnimation(CheinMotion.pop) { shown = true } }
        }
    }

    /// 3:4 at 1080 × 1440.
    @MainActor private func render() {
        let renderer = ImageRenderer(content: L04SeasonCardArt(card: card, lang: lang, width: 360))
        renderer.scale = 3
        #if canImport(UIKit)
        if let image = renderer.uiImage { rendered = Image(uiImage: image) }
        #else
        if let image = renderer.cgImage { rendered = Image(decorative: image, scale: 3) }
        #endif
    }
}
