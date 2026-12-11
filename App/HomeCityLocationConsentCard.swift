import SwiftUI

/// Mini-program `v3-locprompt` (pages/index): a non-blocking card at the top of the feed asking consent for the one-time
/// home-city location read. Layout only: the host owns recording consent and the location request; with no handlers the
/// card is not shown (capability absent => hidden). Live copy is the title, one sentence, a quiet 暂不定位, and a primary 同意定位.
struct HomeCityLocationConsentCard: View {
    @Environment(\.locale) private var locale
    let onAgree: () -> Void
    let onDecline: () -> Void

    var body: some View {
        // vf-home-search 12-11, MP `.v3-locprompt`: a rounded (40rpx) card, 32rpx padding, 16rpx gaps — the 36rpx / 700
        // title, the 28rpx sentence in text-secondary, then 暂不定位 / 同意定位 side by side (24rpx apart, 16rpx above).
        VStack(alignment: .leading, spacing: MPMetrics.rpx(16)) {
            Label("homeCityConsent.title", systemImage: "location.circle")
                .labelStyle(.titleOnly)
                .cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: ChannelCopy.text(
                "精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。",
                "Your precise location is sent to Chein to set your home city, then location is automatic, and it is not used to rank nearby results.",
                locale: locale))
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: MPMetrics.rpx(24)) { buttons }
                VStack(spacing: CYSpacing.sm) { buttons }
            }
            .padding(.top, MPMetrics.rpx(16))
        }
        .padding(MPMetrics.rpx(32))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: MPMetrics.rpx(40), style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeCityConsent")
    }

    @ViewBuilder private var buttons: some View {
        Button(action: onDecline) {
            Text("homeCityConsent.decline").frame(maxWidth: .infinity)
        }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier("homeCityConsent.decline")
        Button(action: onAgree) {
            Text("homeCityConsent.agree").frame(maxWidth: .infinity)
        }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("homeCityConsent.agree")
    }
}
