#if DEBUG
import SwiftUI

/// `e5b-stamp` (mp-roam r3, ADA 11-28): the real roam "stamp collected" moment, not the generic `CYCelebrationMoment`.
/// MP `subpackageRoam/citystamp` ③ 换票: the slip left by the last visitor, torn and scratched open, with
/// 保存到相册 and 收下，出发. Same stamp (id 902) and art as the `e2-stamp-album` tile, so the two shots agree.
/// Synthetic data only; no session, network, camera or write path.
@MainActor struct RoamStampCollectedFixture: View {
    private static func tt(_ en: String, _ zh: String) -> String {
        Locale.preferredLanguages.first?.hasPrefix("zh") == true ? zh : en
    }
    @Environment(\.locale) private var locale
    private let openedAt = Date()
    private var place: String { Self.tt("Old street", "老街") }
    private var receipt: RoamStampExchangeReceipt? {
        let caption = Self.tt("Old street neon", "老街霓虹")
        // Sweep 11-29 00:55 (mp-roam P3): the slip was left before it was opened, so 留于 is two days before the header date.
        let leftAt = Self.leftAtStamp(openedAt)
        let json = #"{"exchanged":true,"stamp":{"id":902,"picUrl":"","caption":"\#(caption)","checkState":1,"createTime":"\#(leftAt)"}}"#
        return try? JSONDecoder().decode(RoamStampExchangeReceipt.self, from: Data(json.utf8))
    }
    private static func leftAtStamp(_ openedAt: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let earlier = openedAt.addingTimeInterval(-2 * 24 * 3600 - 3 * 3600)
        return formatter.string(from: earlier)
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 4) { Text(verbatim: RoamStampSlip.dateLabel(openedAt, locale: locale) + " ·"); Text(verbatim: place) }
                        .cyText(.meta).foregroundStyle(.secondary)
                        .accessibilityElement(children: .combine)
                    if let receipt {
                        RoamStampSlipView(slip: RoamStampSlip(receipt), place: Text(verbatim: place), openedAt: openedAt,
                                          revealedAtStart: true, sampleArt: MPAsset.BannerCover.cityCamera)
                    }
                }
                .padding()
            }
            .cyGroupedBackground()
            .navigationTitle(Text(LocalizedStringKey(RoamStampSlip.titleKey(kind: "sticker"))))
            .navigationBarTitleDisplayMode(.inline)
        }
        .cyDomainScreen(.player)
    }
}
#endif
