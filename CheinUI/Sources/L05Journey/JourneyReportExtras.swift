import Foundation
import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// 本局战报 · two small modules under 节点 (ui-1 play-modules, design/ui1-1222 section C).
// C1 你走过的路: the server's decision log (`PlayBranchHistoryLog`), the player's own choices only, with time.
//    No log (or no row with a known stop) → no module.
// C2 附近还有一条: one route that can still be joined, nearest to the last stop (older native
//    `App/PlayFinishRouteCardView.swift` + `Core/PlayFinishRouteRecommendation.swift`). Only when the server
//    feature `finishNearbyRoute` is on. Nothing found → no module.
// Every value comes from live data; nothing here is invented. Sample data only in DEBUG.

/// One branch the player chose: the stop the choice led to, and when (as the server sent it).
struct JourneyReportChoice: Equatable, Identifiable {
    let id: Int
    let name: CheinCopy
    /// "14:02"; nil shows the row without a time.
    var time: String? = nil

    /// Rows from the decision log, in server order. The caller passes only the signed-in player's own route-state log
    /// (`PlayRouteState.decisionLog` of their own run), never a teammate's. A row whose target stop has no name is
    /// dropped rather than shown as a bare id. Every row's time is shown in `zone`: the phone's (a choice is something
    /// that happened to the player, `CheinZone` rule 1); samples pass their pinned Shanghai.
    static func rows(_ entries: [(fromNodeID: Int, toNodeID: Int, at: String?)], names: [Int: CheinCopy],
                     zone: TimeZone = CheinZone.player) -> [JourneyReportChoice] {
        entries.enumerated().compactMap { index, entry in
            guard let name = names[entry.toNodeID], !name.zh.isEmpty || !name.en.isEmpty else { return nil }
            return JourneyReportChoice(id: index, name: name, time: entry.at.flatMap { clock($0, timeZone: zone) })
        }
    }

    /// `PlayBranchHistoryTime.displayText` → "HH:mm", always in `timeZone` (by default the phone's), so one list never
    /// mixes two zones. Zone-less server text ("yyyy-MM-dd HH:mm:ss") is Beijing time, as the server writes it
    /// (`CheinZone` rule 4). Text that names its zone (ISO with Z / an offset, or the form "… UTC") is read as such.
    static func clock(_ text: String, timeZone: TimeZone = CheinZone.player) -> String? {
        let chars = Array(text)
        guard chars.count >= 16 else { return nil }
        let out = DateFormatter()
        out.calendar = Calendar(identifier: .gregorian)
        out.locale = Locale(identifier: "en_US_POSIX")
        out.timeZone = CheinZone.fixed(timeZone)
        out.dateFormat = "HH:mm"
        if text.hasSuffix(" UTC") {
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "yyyy-MM-dd HH:mm:ss 'UTC'"
            return formatter.date(from: text).map { out.string(from: $0) }
        }
        if chars[10] == "T" {
            let iso = ISO8601DateFormatter()
            iso.formatOptions = text.contains(".") ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
            // Newer systems read a broken zone ("+0x:00") as some zone, so its form is checked first.
            let namesZone = text.range(of: #"(Z|[+-]\d{2}:?\d{2})$"#, options: .regularExpression) != nil
            if namesZone, let date = iso.date(from: text) { return out.string(from: date) }
            // Only a text without any zone is the server's wall clock (below); an unreadable zone shows no time.
            if text.dropFirst(16).contains(where: { $0 == "Z" || $0 == "+" || $0 == "-" }) { return nil }
        }
        let hhmm = String(chars[11..<16])
        guard hhmm.range(of: #"^\d{2}:\d{2}$"#, options: .regularExpression) != nil else { return nil }
        // Zone-less: the server's Beijing wall clock, re-read as an instant and written in the shown zone.
        var wall = Array(chars[0..<16])
        wall[10] = " "
        let wallText = String(wall).replacingOccurrences(of: "/", with: "-")
        let read = DateFormatter()
        read.calendar = Calendar(identifier: .gregorian)
        read.locale = Locale(identifier: "en_US_POSIX")
        read.timeZone = CheinZone.beijing
        read.dateFormat = "yyyy-MM-dd HH:mm"
        guard let date = read.date(from: wallText) else { return nil }
        return out.string(from: date)
    }
}

/// The one route C2 recommends. Fields follow `PlayFinishRouteCard`; absent values stay nil.
struct JourneyReportNearby: Equatable {
    enum Origin: Equatable {
        /// The phone's position was known.
        case you
        /// No position: measured from the last completed stop (what the App does today).
        case lastStop
    }

    let activityID: Int
    /// nil → 附近路线 (the older card's untitled copy).
    var title: String? = nil
    /// https cover (live) or an asset path (previews).
    var cover: String? = nil
    var distanceMeters: Double? = nil
    var origin: Origin = .lastStop

    /// The feature gate and the empty case in one place: off, or nothing picked → no module.
    static func shown(featureOn: Bool, card: JourneyReportNearby?) -> JourneyReportNearby? {
        guard featureOn, let card, card.activityID > 0 else { return nil }
        return card
    }

    /// "离你 600 米" / "离最后一站 600 米". Whole metres, as the brief asks; nil when the server sent no distance.
    var distanceLine: CheinCopy? {
        guard let distanceMeters, distanceMeters.isFinite, distanceMeters >= 0 else { return nil }
        let metres = Int(distanceMeters.rounded())
        switch origin {
        case .you:
            return CheinCopy(zh: "离你 \(metres) 米", en: "\(metres) m from you")
        case .lastStop:
            return CheinCopy(zh: "离最后一站 \(metres) 米", en: "\(metres) m from your last stop")
        }
    }
}

/// What the two modules need. Live data fills it; `nil` / empty hides each module.
struct JourneyReportExtras: Equatable {
    var choices: [JourneyReportChoice] = []
    var nearby: JourneyReportNearby? = nil

    /// What `JourneyReportPage` shows when no live value is passed: the sample in DEBUG builds, nothing in release.
    static var fixture: JourneyReportExtras? {
        #if DEBUG
        return .sample
        #else
        return nil
        #endif
    }
}

/// Both modules, in page order. Draws nothing when neither has data. C2 waits for the run to finish.
struct JourneyReportExtrasView: View {
    let extras: JourneyReportExtras?
    var finished: Bool = true

    var body: some View {
        if let choices = extras?.choices, !choices.isEmpty {
            JourneyReportPathTaken(choices: choices)
        }
        if finished, let nearby = extras?.nearby {
            JourneyReportNearbyCard(nearby: nearby)
        }
    }
}

/// `.gh` module heading: 19 px bold, 16 px side.
private struct JourneyReportModuleHeading: View {
    let copy: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(JourneyReportPalette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// C1 `.wy`: dark card, white dot per choice joined by a grey line, name, time trailing.
struct JourneyReportPathTaken: View {
    let choices: [JourneyReportChoice]
    @ScaledMetric(relativeTo: .body) private var dot: CGFloat = 10
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            JourneyReportModuleHeading(copy: CheinCopy(zh: "你走过的路", en: "The way you went"))
            VStack(spacing: 0) {
                ForEach(Array(choices.enumerated()), id: \.element.id) { index, choice in
                    row(choice, first: index == 0, last: index == choices.count - 1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(JourneyReportPalette.card, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
        }
    }

    private func row(_ choice: JourneyReportChoice, first: Bool, last: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            Circle()
                .fill(JourneyReportPalette.ink)
                .frame(width: dot, height: dot)
                .frame(maxHeight: .infinity)
                .background {
                    // The 2 px `#48484a` thread between dots; it runs to the row edges so rows of any height join up.
                    VStack(spacing: 0) {
                        Rectangle().fill(first ? JourneyReportPalette.fadeClear : JourneyReportPalette.thread)
                        Color.clear.frame(height: dot)
                        Rectangle().fill(last ? JourneyReportPalette.fadeClear : JourneyReportPalette.thread)
                    }
                    .frame(width: 2)
                }
                .accessibilityHidden(true)
            Text(choice.name.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(JourneyReportPalette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 11)
            if let time = choice.time {
                Text(time)
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(JourneyReportPalette.ink2)
            }
        }
        .frame(minHeight: CheinSpace.hit)
        .accessibilityElement(children: .combine)
    }
}

/// C2 `.nx`: cover with a bottom fade, title and distance over it; a text card when there is no cover.
/// Tapping opens the route's detail page (it is not a sign-up).
struct JourneyReportNearbyCard: View {
    let nearby: JourneyReportNearby
    @ScaledMetric(relativeTo: .body) private var coverHeight: CGFloat = 150
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            JourneyReportModuleHeading(copy: CheinCopy(zh: "附近还有一条", en: "Another route nearby"))
            Button {
                l05.open(CheinLink.to("activity-detail") + "?id=\(nearby.activityID)")
            } label: {
                card
            }
            .buttonStyle(JourneyReportNearbyStyle())
            .accessibilityHint(Text(CheinCopy(zh: "打开路线详情", en: "Opens the route").text(lang)))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
        }
    }

    private var title: String {
        nearby.title ?? CheinCopy(zh: "附近路线", en: "Nearby route").text(lang)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(JourneyReportPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let line = nearby.distanceLine {
                Text(line.text(lang))
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(JourneyReportPalette.ink2OnCover)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: nearby.cover == nil ? CheinSpace.hit : coverHeight, alignment: .bottomLeading)
        .background {
            if let cover = nearby.cover {
                ZStack {
                    JourneyReportPalette.line
                    if cover.hasPrefix("https://"), let url = URL(string: cover) {
                        AsyncImage(url: url) { image in
                            image.resizable().aspectRatio(contentMode: .fill)
                        } placeholder: {
                            JourneyReportPalette.line
                        }
                    } else {
                        CheinPicture(cover)
                    }
                    LinearGradient(
                        stops: [
                            .init(color: JourneyReportPalette.fadeClear, location: 0.3),
                            .init(color: JourneyReportPalette.coverFade, location: 1)
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                }
                .accessibilityHidden(true)
            } else {
                JourneyReportPalette.card
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct JourneyReportNearbyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

private extension JourneyReportPalette {
    /// `.wy` connector (`#48484a` in the design; the page's minor tick `#4A4A4E` is used, no new literal).
    static var thread: Color { tickMinor }
    /// `.nx small` over the cover fade (`#d1d1d6`; the page's on-map subline `#B8B8BD` is used).
    static var ink2OnCover: Color { ink2OnMap }
    /// `.nx:after` bottom of the fade, 85 % black.
    static var coverFade: Color { ground.opacity(0.85) }
}

#if DEBUG
/// Preview / CheinHost sample only (never in a release build).
extension JourneyReportExtras {
    static var sample: JourneyReportExtras {
        let names = Dictionary(uniqueKeysWithValues: L05ReportData.nodes.enumerated().map { ($0.offset + 1, $0.element.name) })
        let choices = JourneyReportChoice.rows(
            [(fromNodeID: 1, toNodeID: 2, at: "2026-12-10 14:02:10"),
             (fromNodeID: 2, toNodeID: 4, at: "2026-12-10T14:26:00+08:00"),
             (fromNodeID: 4, toNodeID: 5, at: nil)],
            names: names,
            zone: CheinZone.beijing // samples keep their pinned Shanghai zone, so their pictures do not change
        )
        let nearby = JourneyReportNearby(
            activityID: 9_914_612, title: "外滩夜行", cover: "fe-night.jpg",
            distanceMeters: 600, origin: .lastStop
        )
        return JourneyReportExtras(choices: choices, nearby: nearby)
    }
}

#Preview("C1 + C2") {
    ScrollView {
        JourneyReportExtrasView(extras: .sample)
    }
    .background(JourneyReportPalette.ground)
}

#Preview("C2 without cover") {
    ScrollView {
        JourneyReportExtrasView(extras: JourneyReportExtras(nearby: JourneyReportNearby(activityID: 7, distanceMeters: 1_240)))
    }
    .background(JourneyReportPalette.ground)
}
#endif
