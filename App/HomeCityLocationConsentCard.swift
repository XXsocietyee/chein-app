import SwiftUI

/// Mini-program `v3-locprompt` (pages/index): a non-blocking card at the top of the feed asking consent for the one-time
/// home-city location read. Layout only: the host owns recording consent and the location request; with no handlers the
/// card is not shown (capability absent => hidden). Live copy is the title, one sentence, a quiet 暂不定位, and a primary 同意定位.
struct HomeCityLocationConsentCard: View {
    @Environment(\.locale) private var locale
    let onAgree: () -> Void
    let onDecline: () -> Void

    var body: some View {
        // System GroupBox: the platform's own grouped container for a short in-feed prompt.
        GroupBox {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text(verbatim: ChannelCopy.text(
                    "精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。",
                    "Your precise location is sent to Chein to set your home city, then location is automatic, and it is not used to rank nearby results.",
                    locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CYSpacing.md) { buttons }
                    VStack(spacing: CYSpacing.sm) { buttons }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("homeCityConsent.title", systemImage: "location.circle")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeCityConsent")
    }

    @ViewBuilder private var buttons: some View {
        Button(action: onDecline) {
            Text("homeCityConsent.decline").frame(maxWidth: .infinity)
        }
            .buttonStyle(.cy(.text))
            .accessibilityIdentifier("homeCityConsent.decline")
        Button(action: onAgree) {
            Text("homeCityConsent.agree").frame(maxWidth: .infinity)
        }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("homeCityConsent.agree")
    }
}
