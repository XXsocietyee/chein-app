import SwiftUI

// Components r1 · lane C6 nav: the city orientation run's next-stop ETA, paused tag, team progress and
// arrival confirmation. Apple components only (Text, ProgressView, Label, TimelineView); numbers roll with
// `.contentTransition(.numericText())`, which is a no-op without an animation (Reduce Motion safe).

/// MP pages/play/index.js:4510-4527 `_syncNavMeta`: the second line of the nav bar is an estimate from the
/// straight-line distance at walking pace 5 km/h, at least one minute, with the arrival clock in Beijing time
/// (L01-098). The MP labels it 预计; there is no turn-by-turn (index.wxml:587-591).
enum CityOrientationETA {
    static let walkingMetersPerMinute = 5000.0 / 60

    /// Walking minutes for a distance, or nil without one.
    static func minutes(forMeters meters: Double?) -> Int? {
        guard let meters, meters.isFinite, meters >= 0 else { return nil }
        return max(1, Int((meters / walkingMetersPerMinute).rounded()))
    }

    /// `HH:mm` in Asia/Shanghai, the same clock as the MP and the opening hours.
    static func clockText(minutes: Int, from now: Date) -> String {
        formatter.string(from: now.addingTimeInterval(Double(minutes) * 60))
    }
    /// i18n r1: Chinese keeps `HH:mm`; English reads the locale clock (`2:32 PM`). Same Beijing zone.
    static func clockText(minutes: Int, from now: Date, locale: Locale) -> String {
        LocaleDisplay.time(now.addingTimeInterval(Double(minutes) * 60), locale: locale, timeZone: formatter.timeZone)
    }

    /// MP `dur`: `N分钟`, or `H小时M分` from one hour.
    static func durationText(minutes: Int, locale: Locale) -> String {
        if minutes >= 60 {
            return appLocalized("nativeR2.city.eta.hoursMinutes \(minutes / 60) \(minutes % 60)", locale: locale)
        }
        return appLocalized("nativeR2.city.eta.minutes \(minutes)", locale: locale)
    }

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}

/// 预计 12分钟 · 14:32 到达. The arrival clock refreshes every minute; nothing shows without a distance.
struct CityOrientationETAText: View {
    let meters: Double?
    @Environment(\.locale) private var locale

    var body: some View {
        if let minutes = CityOrientationETA.minutes(forMeters: meters), let meters {
            TimelineView(.everyMinute) { context in
                // MP index.wxml:669-671 (`.navtop__meta`): 「{{km}} 公里」 then 预计 · 到达; km = (m/1000).toFixed(1) (index.js:4937).
                (Text("playx.finishRoute.km \(String(format: "%.1f", meters / 1000))")
                    + Text(verbatim: " · ")
                    + Text("nativeR2.city.eta \(CityOrientationETA.durationText(minutes: minutes, locale: locale)) \(CityOrientationETA.clockText(minutes: minutes, from: context.date, locale: locale))"))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(2)
            }
            .accessibilityIdentifier("nativeR2.city.eta")
        }
    }
}

/// The paused run (MP index.wxml:557-561, paused = 用时 / 已完成 / 路程 with 继续 · 结束): a tag on the next-stop
/// banner so the map says the clock is stopped, not only the peek. The pause tint is orange as in the MP.
struct CityOrientationPausedTag: View {
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }

    var body: some View {
        Label("nativeR2.city.paused.tag", systemImage: "pause.circle.fill")
            .cyText(.bodyCompact, weight: .semibold)
            .fontDesign(look?.buttonDesign ?? .default)
            .foregroundStyle(look != nil ? surface.link : CYColor.warningText)
            .accessibilityIdentifier("nativeR2.city.paused.tag")
    }
}

/// One team's progress on the shared route: name, 第 N 站 and a capacity bar of stops done over the route.
/// The bar uses the team's map colour so the row matches its trail. Without a total only the count shows.
struct CityOrientationTeamProgressRow: View {
    let team: TeamTrailTeam
    let total: Int
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }

    private var clampedDone: Int { min(max(team.done, 0), max(total, 0)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent {
                if total > 0 {
                    Text(verbatim: "\(clampedDone)/\(total)")
                        .cyText(.bodyCompact, monospacedDigit: true)
                        .foregroundStyle(surface.text2)
                        .accessibilityLabel(Text("a11y.value.ofTotalText \(String(describing: clampedDone)) \(String(describing: total))"))
                        .contentTransition(.numericText(value: Double(clampedDone)))
                } else if team.done > 0 {
                    Text("playerGap.trail.done \(team.done)")
                        .cyText(.bodyCompact)
                        .foregroundStyle(surface.text2)
                }
            } label: {
                Label {
                    Text(verbatim: team.name)
                        .cyText(.bodyCompact)
                        .foregroundStyle(surface.text)
                } icon: {
                    Image(systemName: "person.crop.circle.fill")
                        .foregroundStyle(NativeR2RoutePath.teamColor(team.colorIndex))
                }
            }
            if total > 0 {
                ProgressView(value: Double(clampedDone), total: Double(total))
                    .tint(NativeR2RoutePath.teamColor(team.colorIndex))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: team.name))
        .accessibilityValue(total > 0 ? Text("nativeR2.city.team.progress \(clampedDone) \(total)") : Text(verbatim: ""))
        .accessibilityIdentifier("nativeR2.city.team.\(team.id)")
    }
}

/// Arrival confirmation in the punch sheet (MP index.wxml:1104-1110: 这一关你已通关, then 前往下一站):
/// a seal, the route progress, and where the next leg goes.
struct CityOrientationArrivalCard: View {
    let doneCount: Int
    let total: Int
    let nextName: String?
    let nextMeters: Double?
    /// MP `post-row` (index.wxml:1171-1174): 「+N 分」 in the accent beside 这一关你已通关.
    var points: Int? = nil
    @Environment(\.locale) private var locale
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }
    private var themeAccent: Color { look != nil ? surface.link : surface.accent }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("nativeR2.city.arrival.cleared", systemImage: "checkmark.seal.fill")
                    .cyText(.cardTitle)
                    .cyLookTitle()
                    .foregroundStyle(CYColor.successText)
                    .nativeR2BounceOnAppear()
                Spacer(minLength: 8)
                if let points, points > 0 {
                    Text("nativeR2.city.arrival.points \(points)")
                        .cyText(.cardTitle, monospacedDigit: true)
                        .fontDesign(look?.titleDesign ?? .default)
                        .foregroundStyle(themeAccent)
                        .accessibilityIdentifier("nativeR2.city.arrival.points")
                }
            }
            if total > 0 {
                ProgressView(value: Double(min(doneCount, total)), total: Double(total)) {
                    Text("nativeR2.city.arrival.progress \(min(doneCount, total)) \(total)")
                        .cyText(.bodyCompact, monospacedDigit: true)
                        .foregroundStyle(surface.text)
                        .contentTransition(.numericText(value: Double(doneCount)))
                }
                .tint(look != nil ? themeAccent : CYDS.Tone.success)
            }
            if let nextName, !nextName.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("nativeR2.city.arrival.next \(nextName)")
                        .cyText(.bodyCompact)
                        .foregroundStyle(surface.text)
                        .lineLimit(2)
                    if let nextMeters {
                        HStack(spacing: 6) {
                            Text(verbatim: CityOrientationFormat.distance(nextMeters, locale: locale)).monospacedDigit()
                            CityOrientationETAText(meters: nextMeters)
                        }
                        .cyText(.meta)
                        .foregroundStyle(surface.text2)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("nativeR2.city.punch.done")
    }
}
