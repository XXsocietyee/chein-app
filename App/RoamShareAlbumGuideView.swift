import CheinRoute
import SwiftUI

/// Shown only after Photos has saved this exact card.
/// Live guide is `pages/roam/index.js` `_shareToAlbumGuide`: one modal, no clipboard write.
struct RoamShareAlbumGuideView: View {
    let guide: RoamShareAlbumGuideState.Guide
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        CYSheet(verbatim: titleText) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text(verbatim: leadText)
                    .cyText(.body)
                    .foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("roam.albumGuide.saved")
                Text(verbatim: RoamShareAlbumGuideCopy.text(guide.copy, locale: locale))
                    .cyText(.body)
                    .foregroundStyle(CYColor.textPrimary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("roam.albumGuide.copy")
            }
        } footer: {
            Button { dismiss() } label: {
                Text(verbatim: ChannelCopy.text("知道了", "Got it", locale: locale))
            }
            .buttonStyle(.cy(.primary, .l))
            .accessibilityIdentifier("roam.albumGuide.done")
        }
        .cyDomainScreen(.player)
    }

    private var channel: (zh: String, en: String) {
        guide.destination == .moments ? ("朋友圈", "Moments") : ("小红书", "Xiaohongshu")
    }

    /// `去` + channel + `发布`.
    private var titleText: String {
        ChannelCopy.text("去\(channel.zh)发布", "Post to \(channel.en)", locale: locale)
    }

    /// Modal body before the suggested line. The line itself stays selectable and is not copied to the clipboard.
    private var leadText: String {
        ChannelCopy.text(
            "足迹卡已存到相册，打开\(channel.zh)选它就行。文案参考（可长按复制）：",
            "The footprint card is in Photos. Open \(channel.en) and choose it. Suggested text (touch and hold to copy):",
            locale: locale)
    }
}

enum RoamShareAlbumGuideCopy {
    /// MP `_shareCopy`: date or 今天, shops, km, explore percent, `#城瘾CityFog`. A missing metric reads 0.
    /// Zone, photos and medal names never enter the line.
    static func text(_ copy: RoamShareAlbumGuideState.Copy, locale: Locale, now: Date = Date(),
                     zone: TimeZone = CheinZone.player) -> String {
        String(
            format: appLocalized("roam.share.square.copy", locale: locale),
            dateWord(copy.recordedAt, locale: locale, now: now, zone: zone),
            max(0, copy.shops ?? 0),
            kilometerArgument(copy.kilometers),
            max(0, copy.explorationPercent ?? 0))
    }

    /// Current-session walks say 今天. An earlier day is `M月D日`, as the history card prints it.
    /// The word follows `locale`, as the rest of the line does (`appLocalized`): `ChannelCopy` follows the app-wide
    /// language instead, and the two gave "Today点亮了 …" when they differed.
    private static func dateWord(_ date: Date?, locale: Locale, now: Date, zone: TimeZone) -> String {
        let chinese = LocaleDisplay.isChinese(locale)
        let today = chinese ? "今天" : "Today"
        guard let date else { return today }
        // CheinZone rule 1 (replaces QA-261): one phone-day rule for 今天 and the date, in both languages.
        let zone = CheinZone.fixed(zone)
        if CheinZone.calendar(zone).isDate(date, inSameDayAs: now) { return today }
        if chinese {
            return LocaleDisplay.monthDay(date, locale: locale, timeZone: zone)
        }
        return CheinZone.formatted(date, .dateTime.month(.abbreviated).day().locale(locale), zone: zone)
    }

    /// `formatDistance` prints one decimal. A missing distance is the metric fallback 0, not `0.0`.
    private static func kilometerArgument(_ kilometers: Double?) -> String {
        guard let kilometers, kilometers.isFinite, kilometers >= 0 else { return "0" }
        return String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), kilometers)
    }
}
