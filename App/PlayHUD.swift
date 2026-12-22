import CoreLocation
import SwiftUI

// Play HUD (hand-off frame 401:4731 `PlayHUDView`, skill-r2 SR2-04): one distance, one arrow, one primary; the helpers
// recede. Over the play map: the 下一站 card (place name, a 44 pt heading arrow that turns to the stop in 15° steps,
// the distance once, one caption line 用时 · 线索), then one row: 提示 as a Secondary pill that fills the row and two
// 44 pt glass circles, 队伍 (the team channel, with its unread badge) and 背包.
//
// Motion (xrefs-1, PAT row 3): the timer and the distance are live counters, so they are plain tabular digits that
// never roll. The arrow turns on `CYMotion.smooth` only when its 15° step changes; Reduce Motion snaps it.

// MARK: - Geometry

/// Pure geometry for the HUD; both points in the same datum (the server's GCJ-02).
enum PlayHUDGeometry {
    /// Great-circle distance in metres.
    static func distanceMeters(fromLatitude lat1: Double, longitude lng1: Double, toLatitude lat2: Double, longitude lng2: Double) -> Double {
        let radius = 6_371_000.0
        let p1 = lat1 * .pi / 180, p2 = lat2 * .pi / 180
        let dp = (lat2 - lat1) * .pi / 180, dl = (lng2 - lng1) * .pi / 180
        let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return radius * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    /// Initial bearing from the first point to the second, degrees clockwise from north, 0..<360.
    static func bearingDegrees(fromLatitude lat1: Double, longitude lng1: Double, toLatitude lat2: Double, longitude lng2: Double) -> Double {
        let p1 = lat1 * .pi / 180, p2 = lat2 * .pi / 180, dl = (lng2 - lng1) * .pi / 180
        let y = sin(dl) * cos(p2)
        let x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)
        return normalized(atan2(y, x) * 180 / .pi)
    }

    /// The arrow's rotation: the stop's bearing relative to where the phone points, in `step`° steps (SR2-04: 15°),
    /// so a walking hand does not make the arrow shiver. 0..<360.
    static func steppedRotation(bearing: Double, heading: Double, step: Double = 15) -> Double {
        let relative = normalized(bearing - heading)
        return normalized((relative / step).rounded() * step)
    }

    /// The shortest turn from `old` to `new` expressed as an unwrapped angle, so 345° → 0° turns 15°, not −345°.
    static func unwrapped(from old: Double, to new: Double) -> Double {
        var delta = normalized(new) - normalized(old)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return old + delta
    }

    /// `180 m` under a kilometre (rounded to 10 m), `1.2 km` above. PLAY-4: Chinese uses the MP units
    /// (utils/geo.js `distanceText`: 米 / 公里), so the HUD reads 「180 米」「1.2 公里」.
    static func distanceText(_ meters: Double, chinese: Bool = false) -> String {
        guard meters.isFinite, meters >= 0 else { return "—" }
        let units = Locale(identifier: chinese ? "zh-Hans" : "en")
        let kilometres = { (value: String) in appLocalized("playHUD.distance.km \(value)", locale: units) }
        if meters < 1000 {
            let rounded = max(10, Int((meters / 10).rounded()) * 10)
            return rounded >= 1000 ? kilometres("1.0") : appLocalized("playHUD.distance.m \(rounded)", locale: units)
        }
        return kilometres(String(format: "%.1f", meters / 1000))
    }

    static func normalized(_ degrees: Double) -> Double {
        let value = degrees.truncatingRemainder(dividingBy: 360)
        return value < 0 ? value + 360 : value
    }
}

// MARK: - Heading

/// The phone's compass heading while the HUD is on screen. Only starts when location is already authorized for
/// When In Use (the HUD never asks; the arrival action's primer owns the first prompt). nil: no compass (simulator,
/// no permission), and the arrow is not drawn.
@MainActor @Observable final class PlayHUDHeadingSource: NSObject, @preconcurrency CLLocationManagerDelegate {
    private(set) var heading: Double?
    @ObservationIgnored private var manager: CLLocationManager?

    func start() {
        guard manager == nil, CLLocationManager.headingAvailable(), SessionBackgroundLocationTracker.locationAlreadyAuthorized else { return }
        let manager = CLLocationManager()
        manager.delegate = self
        manager.headingFilter = 5
        manager.headingOrientation = .portrait
        manager.startUpdatingHeading()
        self.manager = manager
    }

    func stop() {
        manager?.stopUpdatingHeading()
        manager?.delegate = nil
        manager = nil
        heading = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard manager === self.manager, newHeading.headingAccuracy >= 0 else { return }
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        guard value.isFinite else { return }
        heading = value
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { false }
}

// MARK: - 下一站 card

/// What the 下一站 card shows. Every unknown is nil and its piece is left out (never 0).
struct PlayHUDNextStop: Equatable {
    var name: String
    /// `180 m`; nil hides the distance (no fix yet, or the stop has no coordinates).
    var distanceText: String?
    /// Raw distance in metres for smooth `.cyNumericRoll`; nil when unknown.
    var distanceMeters: Double? = nil
    /// Arrow rotation in degrees (already stepped); nil hides the arrow (no compass or no distance).
    var arrowDegrees: Double?
    /// `用时 23:10`; nil leaves it out.
    var elapsedText: String?
    /// Stops done / total (`线索 3 / 6`); nil leaves it out.
    var clues: (done: Int, total: Int)?

    static func == (lhs: PlayHUDNextStop, rhs: PlayHUDNextStop) -> Bool {
        lhs.name == rhs.name && lhs.distanceText == rhs.distanceText && lhs.distanceMeters == rhs.distanceMeters
            && lhs.arrowDegrees == rhs.arrowDegrees && lhs.elapsedText == rhs.elapsedText
            && lhs.clues?.done == rhs.clues?.done && lhs.clues?.total == rhs.clues?.total
    }
}

struct PlayHUDNextStopCard: View {
    let stop: PlayHUDNextStop
    @Environment(\.locale) private var locale
    @Environment(\.cyThemeLook) private var look
    /// G11: scheme tokens, or the route look inside theme play.
    private var surface: CYDSSurface { CYDSSurface(look: look) }
    @QuestifyReduceMotion private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var arrowSide: CGFloat = 44
    /// Unwrapped so the arrow always takes the short way round.
    @State private var shownDegrees: Double = 0

    var body: some View {
        HStack(alignment: .center, spacing: CYSpacing.md) {
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                Text("playHUD.next")
                    .cyText(.meta)
                    .foregroundStyle(surface.text2)
                    .cyShimmer(active: stop.distanceText == nil)
                Text(verbatim: stop.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(surface.text)
                    .cyLookTitle()
                    .lineLimit(2)
                    .cyTextSwap(value: stop.name)
                    .accessibilityAddTraits(.isHeader)
                if let caption {
                    Text(verbatim: caption)
                        .cyText(.meta, monospacedDigit: true)
                        .foregroundStyle(surface.text2)
                        .cyNumericRoll(Double(stop.clues?.done ?? 0))
                        .accessibilityIdentifier("playHUD.caption")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if stop.distanceText != nil || stop.arrowDegrees != nil {
                VStack(alignment: .trailing, spacing: CYSpacing.xxs) {
                    if stop.arrowDegrees != nil {
                        Image(systemName: "location.north.fill")
                            .cyText(.sheetTitle)
                            .foregroundStyle(look != nil ? surface.link : surface.accent)
                            .rotationEffect(.degrees(shownDegrees))
                            .frame(width: arrowSide, height: arrowSide)
                            .background(surface.raised, in: Circle())
                            .accessibilityHidden(true)
                    }
                    if let distance = stop.distanceText {
                        Text(verbatim: distance)
                            .cyText(.sheetTitle, monospacedDigit: true)
                            .fontDesign(look?.titleDesign ?? .default)
                            .foregroundStyle(surface.text)
                            .cyNumericRoll(stop.distanceMeters ?? 0)
                            .accessibilityIdentifier("playHUD.distance")
                    }
                }
            }
        }
        .cyCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityIdentifier("playHUD.nextStop")
        .onAppear { if let degrees = stop.arrowDegrees { shownDegrees = degrees } }
        .onChange(of: stop.arrowDegrees) { _, degrees in
            guard let degrees else { return }
            let target = PlayHUDGeometry.unwrapped(from: shownDegrees, to: degrees)
            if reduceMotion { shownDegrees = target } else { withAnimation(CYMotion.smooth) { shownDegrees = target } }
        }
    }

    // PLAY-4: HUD copy lives in the string catalog (no in-code language ternaries).
    private func text(_ value: String.LocalizationValue) -> String {
        appLocalized(value, locale: locale)
    }

    private var caption: String? {
        var parts: [String] = []
        if let elapsed = stop.elapsedText { parts.append(text("playHUD.caption.time \(elapsed)")) }
        if let clues = stop.clues { parts.append(text("playHUD.caption.clues \(clues.done) \(clues.total)")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var spoken: String {
        var parts = [text("playHUD.a11y.next \(stop.name)")]
        if let distance = stop.distanceText { parts.append(distance) }
        if let degrees = stop.arrowDegrees { parts.append(text("playHUD.a11y.clock \(Self.clockPosition(degrees))")) }
        // Spoken caption: "Clues 3 / 6" read "slash", so the clue pair uses its own "3 of 6" phrase.
        if let elapsed = stop.elapsedText { parts.append(text("playHUD.caption.time \(elapsed)")) }
        if let clues = stop.clues { parts.append(text("playHUD.a11y.clues \(clues.done) \(clues.total)")) }
        return parts.joined(separator: ", ")
    }

    /// The arrow as a clock position for VoiceOver (unambiguous in both languages).
    static func clockPosition(_ degrees: Double) -> Int {
        let hour = Int((PlayHUDGeometry.normalized(degrees) / 30).rounded()) % 12
        return hour == 0 ? 12 : hour
    }
}

// MARK: - Helper row

/// Compact floating capsule control for map-overlay HUD actions (pause / resume / hint) so controls
/// never stretch as full-width bars cutting across the center of the map.
struct PlayHUDCompactAction: View {
    let titleKey: LocalizedStringKey
    let systemImage: String
    var prominent: Bool = false
    let action: () -> Void
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }

    init(_ titleKey: LocalizedStringKey, systemImage: String, prominent: Bool = false, action: @escaping () -> Void) {
        self.titleKey = titleKey
        self.systemImage = systemImage
        self.prominent = prominent
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label(titleKey, systemImage: systemImage)
                .cyText(.label)
                .fontDesign(look?.buttonDesign ?? .default)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(prominent ? surface.onAccent : surface.text)
                .padding(.horizontal, CYDS.Space.x4)
                .frame(minHeight: CYDS.Size.touch)
                .background {
                    if prominent {
                        Capsule().fill(surface.accent)
                    }
                }
        }
        .buttonStyle(.plain)
        .modifier(PlayHUDCompactGlass(active: !prominent))
    }
}

private struct PlayHUDCompactGlass: ViewModifier {
    let active: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if active { content.cyGlass(in: Capsule()) } else { content }
    }
}

/// 提示 (compact glass capsule) + 队伍 + 背包 + 新生活 OS. A circle whose destination does not exist in this run is left out;
/// 提示 is always there while a stop is current.
struct PlayHUDBar<Team: View>: View {
    let onHint: () -> Void
    let onBackpack: (() -> Void)?
    var onOperatingSystem: (() -> Void)? = nil
    @ViewBuilder var team: () -> Team
    @State private var barTapTick = 0

    /// G11: sleek compact floating control cluster. 提示 is a compact glass capsule; 队伍, 背包 and OS are round glass icon buttons.
    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            PlayHUDCompactAction("playHUD.hint", systemImage: "lightbulb") {
                barTapTick += 1
                onHint()
            }
            .accessibilityIdentifier("playHUD.hint")
            team()
                .buttonStyle(.cyGlassIcon)
            if let onBackpack {
                CYGlassIconButton(systemImage: "bag", label: "playHUD.backpack") {
                    barTapTick += 1
                    onBackpack()
                }
                .accessibilityIdentifier("playHUD.backpack")
            }
            if let onOperatingSystem {
                CYGlassIconButton(systemImage: "square.grid.2x2", label: "playx.title") {
                    barTapTick += 1
                    onOperatingSystem()
                }
                .accessibilityIdentifier("playHUD.os")
            }
        }
        .cyHaptic(.selection, trigger: barTapTick)
    }
}

// MARK: - Live wiring

/// Turns the run and the device into a `PlayHUDNextStop`. The fix comes from the play session's own foreground hold
/// (`SessionBackgroundLocationTracker`), read every two seconds; nothing new is requested.
@MainActor enum PlayHUDReading {
    static func nextStop(node: PlayNode, snapshot: PlaySnapshot, elapsedSeconds: Int, heading: Double?,
                         fix: CLLocation?, chinese: Bool = false, unnamed: String = "—") -> PlayHUDNextStop {
        var distance: Double?
        var bearing: Double?
        if let lat = node.latitude, let lng = node.longitude, lat.isFinite, lng.isFinite, let here = gcj02(fix) {
            distance = PlayHUDGeometry.distanceMeters(fromLatitude: here.latitude, longitude: here.longitude, toLatitude: lat, longitude: lng)
            bearing = PlayHUDGeometry.bearingDegrees(fromLatitude: here.latitude, longitude: here.longitude, toLatitude: lat, longitude: lng)
        }
        let summary = PlayTaskSummaryPresentation(snapshot: snapshot)
        let clues: (done: Int, total: Int)? = summary.completed.flatMap { done in summary.total.map { (done, $0) } }
        let name = node.playerName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return PlayHUDNextStop(
            name: (name?.isEmpty == false ? name : nil) ?? unnamed,
            distanceText: distance.map { PlayHUDGeometry.distanceText($0, chinese: chinese) },
            distanceMeters: distance,
            arrowDegrees: zip2(bearing, heading).map { pair in PlayHUDGeometry.steppedRotation(bearing: pair.0, heading: pair.1) },
            // PLAY-5: the run header already shows the dataXL clock; one timer on screen.
            elapsedText: nil,
            clues: clues)
    }

    private static func zip2(_ a: Double?, _ b: Double?) -> (Double, Double)? {
        guard let a, let b else { return nil }
        return (a, b)
    }

    /// The device fix (WGS-84) in the server's datum. A coarse or stale fix gives no distance rather than a wrong one.
    static func gcj02(_ fix: CLLocation?) -> RoamCoordinate? {
        guard let fix, let coordinate = RoamCoordinate(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude),
              let device = try? RoamDeviceFix(coordinate: coordinate, accuracyMeters: fix.horizontalAccuracy, measuredAt: fix.timestamp, datum: .wgs84),
              let projected = try? RuntimeLocationProjection.gcj02(device) else { return nil }
        return projected.coordinate
    }
}

/// The HUD over the play map: the 下一站 card, the run's one primary (start / pause / resume), then the bar.
/// Shown while a single stop is current and the run is live.
@MainActor struct PlayHUDView<Primary: View, Team: View>: View {
    let node: PlayNode
    let snapshot: PlaySnapshot
    let elapsedSeconds: Int
    let onOpenStop: () -> Void
    let onHint: () -> Void
    let onBackpack: (() -> Void)?
    var onTeam: (() -> Void)? = nil
    var onTools: (() -> Void)? = nil
    var onSafetyHelp: (() -> Void)? = nil
    @ViewBuilder var primary: () -> Primary
    @ViewBuilder var team: () -> Team
    @State private var heading = PlayHUDHeadingSource()
    @State private var showOperatingSystem = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale

    private var currentStop: PlayHUDNextStop {
        PlayHUDReading.nextStop(node: node, snapshot: snapshot, elapsedSeconds: elapsedSeconds,
                                heading: heading.heading,
                                fix: SessionBackgroundLocationTracker.shared.freshFix(maxAge: 10),
                                chinese: locale.language.languageCode?.identifier == "zh",
                                unnamed: appLocalized("playRoute.unnamedStop", locale: locale))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { _ in
            let stop = currentStop
            VStack(spacing: CYDS.Space.x2) {
                Button(action: onOpenStop) { PlayHUDNextStopCard(stop: stop) }
                    .buttonStyle(.cyPressable)
                    .accessibilityHint(Text("referenceTask.open"))
                    .accessibilityIdentifier("playHUD.open")
                HStack(spacing: CYDS.Space.x2) {
                    primary()
                    Spacer(minLength: 0)
                    PlayHUDBar(onHint: onHint, onBackpack: onBackpack, onOperatingSystem: {
                        showOperatingSystem = true
                    }, team: team)
                }
            }
        }
        .padding(.horizontal, CYSpacing.lg)
        .sheet(isPresented: $showOperatingSystem) {
            CYPlayOperatingSystemSheet(
                stop: currentStop,
                elapsedSeconds: elapsedSeconds,
                topicName: snapshot.result.topicName,
                onHint: onHint,
                onOpenClues: onOpenStop,
                onBackpack: onBackpack,
                onTeam: onTeam,
                onTools: onTools,
                onSafetyHelp: onSafetyHelp
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .cyNativeSheetSurface()
        }
        .onAppear { if scenePhase == .active { heading.start() } }
        .onDisappear { heading.stop() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { heading.start() } else { heading.stop() } }
    }
}

// MARK: - Reader top stack

/// What the play screen hands the chapter reader for its top stack. Nil (the default) keeps the reader as it was, so
/// readers opened outside the city run (free exploration, previews) are unchanged.
/// Second line of `theme-story-hud` (`pages/play/index.wxml` hud2-line). Nil hides it.
enum PlayAttributeHUDDisplay: Equatable {
    case loading
    case failed
    case ready(initial: String, rows: [PlayAttributeHUDRow])
}

struct PlayAttributeHUDRow: Equatable, Identifiable {
    let id: String
    let label: String
    let numberText: String?
    let barPercent: Int?
    let stars: Int
    let starsFilled: Int

    /// MP `hudAttrs`: the first three attributes. Stars only when `displayType == stars`, min is 0, and max is 1...10.
    static func make(from attributes: [CharacterCardAttribute]) -> [PlayAttributeHUDRow] {
        attributes.prefix(3).map { attr in
            let stars = attr.displayType == "stars" && attr.min == 0 && attr.max > 0 && attr.max <= 10
            let bar = attr.displayType == "bar"
            let number = attr.displayType == "number" || (attr.displayType == "stars" && !stars)
            let percent: Int? = {
                guard bar else { return nil }
                if attr.max == attr.min { return 100 }
                return Int(((Double(attr.value - attr.min) * 100) / Double(attr.max - attr.min)).rounded())
            }()
            return PlayAttributeHUDRow(
                id: attr.stateKey,
                label: attr.label,
                numberText: number ? String(attr.value) : nil,
                barPercent: percent,
                stars: stars ? attr.max : 0,
                starsFilled: stars ? min(attr.max, max(0, attr.value)) : 0
            )
        }
    }
}

struct PlayReaderHUDContext {
    /// The theme backpack the play screen already read (never read again here).
    var backpack: PlayThemeBackpackCoordinator?
    /// The play screen's own backpack page (theme or team); nil hides the 背包 entry.
    var backpackDestination: (() -> AnyView)?
    /// The play screen's 游玩工具 menu (MP `wxml:229` `more`); nil hides it.
    var tools: (() -> AnyView)?
    /// d20 attribute line. Nil leaves the existing HP / bag / progress row unchanged.
    var attributeHUD: PlayAttributeHUDDisplay? = nil
    var onAttributeHUD: (() -> Void)? = nil
}

private struct PlayReaderHUDContextKey: EnvironmentKey { static let defaultValue: PlayReaderHUDContext? = nil }
extension EnvironmentValues {
    var playReaderHUD: PlayReaderHUDContext? {
        get { self[PlayReaderHUDContextKey.self] }
        set { self[PlayReaderHUDContextKey.self] = newValue }
    }
}

/// MP `pages/play/index.wxml` top stack over the story flow: the lead bar (`:135-157`, outside `.chfull`), then the
/// `theme-story-hud` row (`:202`): heart + 「{{names.hp}} {{hp}}/{{hpMax}}」, 「归零挑战」 while HP is at zero, the bag
/// with 「used/capacity」, and the 「d/t」 progress pill with its fill bar; the 游玩工具 menu sits at the top right
/// (`:229`). Reads only what the play screen already holds; it sends nothing.
@MainActor struct PlayReaderHUD: View {
    @Bindable var model: PlayExperienceCoordinator
    @Environment(\.playReaderHUD) private var context

    var body: some View {
        if let context {
            VStack(spacing: 0) {
                PlayLeadBar(model: model)
                row(context)
            }
            .toolbar {
                if let tools = context.tools {
                    ToolbarItem(placement: .topBarTrailing) { tools() }
                }
            }
        }
    }

    private var progress: (done: Int, total: Int)? {
        guard model.hasCurrentMediaSnapshot, let snapshot = model.snapshot, let total = snapshot.result.total, total > 0 else { return nil }
        return (min(max(snapshot.displayedDoneCount ?? 0, 0), total), total)
    }

    @ViewBuilder private func row(_ context: PlayReaderHUDContext) -> some View {
        let bag = context.backpack?.displayedBackpack
        let hp = bag?.values.first { $0.key == "hp" }
        let showsPrimary = hp != nil || context.backpackDestination != nil || progress != nil
        if showsPrimary || context.attributeHUD != nil {
            VStack(alignment: .leading, spacing: context.attributeHUD == nil ? 0 : CYSpacing.xs) {
                if showsPrimary { primaryRow(context, bag: bag, hp: hp) }
                if let attributes = context.attributeHUD {
                    PlayAttributeHUDLine(display: attributes, onTap: context.onAttributeHUD)
                }
            }
            .font(.footnote.weight(.semibold))
            .buttonStyle(.plain)
            .padding(.horizontal, CYSpacing.lg)
            .frame(maxWidth: .infinity, alignment: context.attributeHUD == nil ? .center : .leading)
            .cyGlass(in: Rectangle())
        }
    }

    @ViewBuilder private func primaryRow(_ context: PlayReaderHUDContext, bag: PlayThemeBackpack?, hp: PlayThemeBackpack.Value?) -> some View {
        let zero = hp?.zero == true || bag?.zeroHP != nil
        HStack(spacing: CYSpacing.sm) {
            if model.gameplayMode == .cityOrientation { PlayReaderCompass(model: model) }
            if let hp {
                Label {
                    Text(verbatim: "") + valueName(hp.name) + Text(verbatim: " \(hp.value)")
                        + Text(verbatim: hp.max.map { "/\($0)" } ?? "").foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "heart.fill").foregroundStyle(CYColor.dangerText)
                }
                .cyNumericRoll(Double(hp.value) ?? 0)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("playReaderHUD.hp")
            }
            if let destination = context.backpackDestination {
                if zero {
                    NavigationLink { destination() } label: {
                        Text(LocalizedStringKey("playx.backpack.zeroPolicy." + zeroPolicyKey(bag?.zeroHP?.policy)))
                            .foregroundStyle(CYColor.dangerText)
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("playReaderHUD.zeroHP")
                }
                NavigationLink { destination() } label: {
                    Label {
                        if let bag, bag.capacity > 0, bag.used > 0 || !bag.items.isEmpty || !bag.clues.isEmpty {
                            Text(verbatim: "\(bag.used)/\(bag.capacity)")
                                .cyNumericRoll(Double(bag.used))
                        }
                    } icon: { Image(systemName: "bag") }
                    .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel(Text("playx.backpack.title"))
                .accessibilityIdentifier("playReaderHUD.backpack")
            }
            Spacer(minLength: 0)
            if let progress {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: "\(progress.done)/\(progress.total)")
                        .cyNumericRoll(Double(progress.done))
                    ProgressView(value: Double(progress.done), total: Double(progress.total))
                        .frame(width: 48)
                        .cyMotion(.smooth, value: progress.done)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("a11y.value.ofTotal \(progress.done) \(progress.total)"))
                .accessibilityIdentifier("playReaderHUD.progress")
            }
        }
    }

    /// `zeroHpView.title || '归零挑战'`: the policy's own title, else CHALLENGE (归零挑战).
    private func zeroPolicyKey(_ policy: String?) -> String {
        guard let policy, ["WAIT", "CHALLENGE", "STEPS", "BLOCK_HP_COST", "BLOCK_PAID", "THEME_FAIL"].contains(policy) else { return "CHALLENGE" }
        return policy
    }

    private func valueName(_ value: PlayThemeBackpack.ValueName) -> Text {
        switch value {
        case .server(let text): return Text(verbatim: text)
        case .hp: return Text("playx.themeRecords.hp")
        case .luck: return Text("playx.themeRecords.luck")
        case .actions: return Text("playx.themeRecords.actions")
        case .genericNumber: return Text("playx.backpack.genericNumber")
        case .genericSupply: return Text("playx.backpack.genericSupply")
        }
    }
}

/// MP hud2-line (`pages/play/index.wxml:204-215`). Loading and the missed read are the only non-ready states.
private struct PlayAttributeHUDLine: View {
    let display: PlayAttributeHUDDisplay
    var onTap: (() -> Void)?

    var body: some View {
        Button { onTap?() } label: {
            switch display {
            case .loading:
                Text("play.hud.attributes.loading").foregroundStyle(.secondary)
            case .failed:
                Text("play.hud.attributes.unavailable").foregroundStyle(.secondary)
            case .ready(let initial, let rows):
                HStack(spacing: CYSpacing.sm) {
                    if !initial.isEmpty {
                        Text(verbatim: initial)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.secondary.opacity(0.2)))
                            .accessibilityHidden(true)
                    }
                    ForEach(rows) { row in
                        HStack(spacing: 2) {
                            Text(verbatim: row.label + (row.numberText.map { " \($0)" } ?? ""))
                            if row.stars > 0 {
                                HStack(spacing: 1) {
                                    ForEach(0..<row.stars, id: \.self) { index in
                                        Image(systemName: "star.fill")
                                            .imageScale(.small)
                                            .foregroundStyle(index < row.starsFilled ? Color.primary : Color.secondary.opacity(0.35))
                                            .accessibilityHidden(true)
                                    }
                                }
                            }
                            if let percent = row.barPercent {
                                attributeBar(percent)
                            }
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil || display == .loading)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("playReaderHUD.attributes")
    }

    private var accessibilityLabel: Text {
        switch display {
        case .loading: return Text("play.hud.attributes.loading")
        case .failed: return Text("play.hud.attributes.retryA11y")
        case .ready: return Text("play.hud.attributes.openA11y")
        }
    }

    private func attributeBar(_ percent: Int) -> some View {
        GeometryReader { geo in
            Capsule().fill(CYColor.borderSubtle)
            Capsule().fill(Color.primary).frame(width: geo.size.width * CGFloat(min(100, max(0, percent))) / 100)
        }
        .frame(width: 48, height: 4)
        .accessibilityHidden(true)
    }
}

/// MP compass mini-map (`index.wxml:184-198`, `utils/play-topbar.js`): at the top left of the story, an arrow that
/// turns toward the next stop with the heading, and the distance under it (`storyDistText`). Reads the session's fresh
/// fix and the compass only when location is already allowed; it never asks. Reduce Motion snaps the arrow. The radar
/// mode (a heading-rotated mini map) is not ported.
@MainActor struct PlayReaderCompass: View {
    @Bindable var model: PlayExperienceCoordinator
    @State private var heading = PlayHUDHeadingSource()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var node: PlayNode? {
        guard model.hasCurrentMediaSnapshot, !model.unresolved, let snapshot = model.snapshot,
              let id = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID else { return nil }
        return snapshot.visibleNodes.first { $0.id == id }
    }

    var body: some View {
        if let node, let snapshot = model.snapshot {
            TimelineView(.periodic(from: .now, by: 2)) { _ in
                let stop = PlayHUDReading.nextStop(node: node, snapshot: snapshot, elapsedSeconds: 0, heading: heading.heading,
                                                   fix: SessionBackgroundLocationTracker.shared.freshFix(maxAge: 10),
                                                   chinese: locale.language.languageCode?.identifier == "zh",
                                                   unnamed: appLocalized("playRoute.unnamedStop", locale: locale))
                if let distance = stop.distanceText {
                    HStack(spacing: 4) {
                        Image(systemName: stop.arrowDegrees == nil ? "location.north.circle" : "location.north.fill")
                            .cyIconSwap(value: stop.arrowDegrees != nil)
                            .rotationEffect(.degrees(stop.arrowDegrees ?? 0))
                            .animation(reduceMotion ? nil : CYMotion.smooth, value: stop.arrowDegrees)
                            .accessibilityHidden(true)
                        Text(verbatim: distance)
                            .cyNumericRoll(stop.distanceMeters ?? 0)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("playReaderHUD.compass")
                }
            }
            .onAppear { if scenePhase == .active { heading.start() } }
            .onDisappear { heading.stop() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { heading.start() } else { heading.stop() } }
        }
    }
}

// MARK: - Corridor cue

/// MP `.corridor-cue` (`index.wxml:2061-2064`, `wxss:2269-2271`, `index.js:4103-4130`): a walking-sync beat fires on a
/// location fix and its line shows as a capsule, speaker (caption, bold, secondary) over the text; a tap closes it and
/// it hides itself after a time that follows its length. The beats come with the nodes read; nothing is sent. The beat's
/// narration clip is not played here (the reader's mini player owns narration).
struct PlayCorridorCueOverlay: ViewModifier {
    let beats: [PlayCorridorBeat]
    let latitude: Double?
    let longitude: Double?
    /// MP `doneCount / total`.
    let progress: Double?
    var accuracy: Double? = nil
    /// r17 L10: a beat may belong to the stop the player is heading for, or to one they have finished.
    var targetNodeID: Int? = nil
    var doneNodeIDs: Set<Int> = []
    /// Names for a beat's `castId`.
    var cast: [CastMember] = []
    /// Keeps what was already said across visits to the same run; nil forgets it with the page.
    var memory: PlayWalkMemory? = nil
    /// A character's line for this moment, shown only when no walking line is up.
    var spoken: PlayWalkCue? = nil
    var topInset: CGFloat = 150
    @State private var sync = PlayWalkingSync(beats: [])
    @State private var cue: PlayWalkCue?
    @State private var cueToken = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let cue {
                    Button { withAnimation(reduceMotion ? nil : CYMotion.exit) { self.cue = nil } } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            if !cue.speaker.isEmpty {
                                Text(verbatim: cue.speaker).font(.caption.bold()).foregroundStyle(.secondary)
                            }
                            Text(verbatim: cue.text).font(.body).multilineTextAlignment(.leading)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .frame(maxWidth: 360, alignment: .leading)
                        // G11: an in-play pop-up; the look's pop-up surface, no outline (§6.7).
                        .cyPopSurface()
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                    .padding(.top, topInset)
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("play.corridorCue")
                }
            }
            .onChange(of: beats, initial: true) { _, next in sync = PlayWalkingSync(beats: next, fired: memory?.said() ?? []); cue = nil }
            .onChange(of: PlayCorridorCueFix(latitude: latitude, longitude: longitude)) { _, fix in
                let before = sync.fired
                let hit = sync.update(latitude: fix.latitude, longitude: fix.longitude, accuracy: accuracy, progress: progress,
                                      targetNodeID: targetNodeID, doneNodeIDs: doneNodeIDs, now: Date().timeIntervalSince1970)
                if sync.fired != before { memory?.remember(sync.fired) }
                guard let hit, !hit.text.isEmpty else { return }
                show(PlayWalkCue(id: hit.id, speaker: cast.first { $0.id == hit.castID }?.name ?? hit.speaker, text: hit.text))
            }
            .onChange(of: spoken) { _, line in
                if let line, cue == nil { show(line) }
            }
    }

    private func show(_ next: PlayWalkCue) {
        withAnimation(reduceMotion ? nil : CYMotion.enter) { cue = next }
        AccessibilityNotification.Announcement(next.speaker.isEmpty ? next.text : next.speaker + ", " + next.text).post()
        cueToken += 1
        let token = cueToken
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(PlayWalkingSync.cueSeconds(next.text)))
            if cueToken == token { withAnimation(reduceMotion ? nil : CYMotion.exit) { cue = nil } }
        }
    }
}

/// One line on the walk: an authored corridor beat or a character's reaction.
struct PlayWalkCue: Equatable {
    let id: String
    let speaker: String
    let text: String
}

/// Which corridor beats this run has already said, on this phone only (MP `story-resume.js` `firedBeats`). Beat ids, no
/// places and no time; a new run of the same route starts empty.
struct PlayWalkMemory: Equatable {
    static let key = "play-walk-lines:v1"
    static let limit = 20
    let owner: String
    let runID: Int
    var defaults: UserDefaults = .standard

    func said() -> Set<String> {
        guard let row = all[owner], row["run"] as? Int == runID, let ids = row["ids"] as? [String] else { return [] }
        return Set(ids)
    }
    func remember(_ ids: Set<String>) {
        var next = all
        if next[owner] == nil, next.count >= Self.limit { next.removeAll() }
        next[owner] = ["run": runID, "ids": ids.sorted()]
        defaults.set(next, forKey: Self.key)
    }
    private var all: [String: [String: Any]] { defaults.dictionary(forKey: Self.key) as? [String: [String: Any]] ?? [:] }
}

private struct PlayCorridorCueFix: Equatable {
    let latitude: Double?
    let longitude: Double?
}

// MARK: - Play Operating System Sheet (CYPlayOperatingSystemSheet)

/// A revocable player trait tag surfaced in the Play Operating System sheet.
struct CYPlayOperatingSystemTag: Identifiable, Equatable {
    let id: Int
    let value: String
    var canRevoke: Bool = true
    var revoked: Bool = false
}

/// A node result card surfaced in the Play Operating System summary.
struct CYPlayOperatingSystemResultCard: Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
}

/// Optional rich summary payload matching Flutter `PlayOperatingSystemSheet`
/// (tags, node result cards, 7-day / 30-day actions, and 3km life-circle anchors).
struct CYPlayOperatingSystemSummary: Equatable {
    var tags: [CYPlayOperatingSystemTag] = []
    var resultCards: [CYPlayOperatingSystemResultCard] = []
    var actions7Days: [String] = []
    var actions30Days: [String] = []
    var mapAnchors: [String] = []

    var isEmpty: Bool {
        tags.allSatisfy(\.revoked) && resultCards.isEmpty && actions7Days.isEmpty && actions30Days.isEmpty && mapAnchors.isEmpty
    }
}

/// Unified OLED-dark Liquid Glass in-play utility sheet (ported from Flutter `PlayOperatingSystemSheet`).
/// Presents mission progress summary, quick access to hints / clues / team / backpack / tools / safety help,
/// and optional exploration OS traits & action plans. Dismisses natively via drag indicator (no ✕ button).
@MainActor struct CYPlayOperatingSystemSheet: View {
    let stop: PlayHUDNextStop
    var elapsedSeconds: Int = 0
    var topicName: String? = nil
    var summary: CYPlayOperatingSystemSummary = .init()
    var onHint: (() -> Void)? = nil
    var onOpenClues: (() -> Void)? = nil
    var onBackpack: (() -> Void)? = nil
    var onTeam: (() -> Void)? = nil
    var onTools: (() -> Void)? = nil
    var onSafetyHelp: (() -> Void)? = nil
    var onRevokeTag: ((CYPlayOperatingSystemTag) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    @State private var revokedIDs: Set<Int> = []
    @State private var safetyExpanded = false
    @State private var tapTick = 0
    @State private var revokeTick = 0

    private var surface: CYDSSurface { CYDSSurface(look: look) }

    private var activeTags: [CYPlayOperatingSystemTag] {
        summary.tags.filter { !$0.revoked && !revokedIDs.contains($0.id) }
    }

    private var progressFraction: Double {
        guard let clues = stop.clues, clues.total > 0 else { return 0 }
        return min(1, max(0, Double(clues.done) / Double(clues.total)))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                headerBlock
                missionSummaryCard
                quickAccessSection
                if safetyExpanded {
                    inlineSafetyCard
                }
                if !activeTags.isEmpty {
                    tagsSection
                }
                if !summary.resultCards.isEmpty {
                    resultCardsSection
                }
                if !summary.actions7Days.isEmpty {
                    actionListSection(title: appLocalized("playHUD.os.next7Days", locale: locale), actions: summary.actions7Days)
                }
                if !summary.actions30Days.isEmpty {
                    actionListSection(title: appLocalized("playHUD.os.next30Days", locale: locale), actions: summary.actions30Days)
                }
                if !summary.mapAnchors.isEmpty {
                    anchorsSection
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x5)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .cyHaptic(.selection, trigger: tapTick)
        .cyHaptic(.warning, trigger: revokeTick)
        .accessibilityIdentifier("play.os.root")
    }

    // MARK: - Header

    private var headerBlock: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text("playHUD.os.privateBuild")
                .cyText(.micro)
                .foregroundStyle(CYDS.Tone.text3)
            Text("playHUD.os.title")
                .cyText(.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            if let topicName, !topicName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: topicName)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Mission progress summary

    private var missionSummaryCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("playHUD.os.currentStop")
                        .cyText(.micro)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: stop.name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let distance = stop.distanceText {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "location.north.fill")
                            .cyText(.caption)
                            .foregroundStyle(surface.accent)
                            .accessibilityHidden(true)
                        Text(verbatim: distance)
                            .cyText(.numericBody, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x1)
                    .cyGlass(in: Capsule())
                }
            }

            if let clues = stop.clues, clues.total > 0 {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack {
                        Text("playHUD.os.progress")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                        Spacer(minLength: 0)
                        Text(verbatim: "\(clues.done) / \(clues.total)")
                            .cyText(.numericBody, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text)
                            .cyNumericRoll(Double(clues.done))
                    }
                    ProgressView(value: progressFraction, total: 1)
                        .tint(surface.accent)
                        .cyMotion(.smooth, value: clues.done)
                }
            }

            HStack(spacing: CYDS.Space.x4) {
                if elapsedSeconds > 0 {
                    Label {
                        Text(verbatim: PlayRunElapsedText.format(elapsedSeconds))
                            .cyText(.meta, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text2)
                    } icon: {
                        Image(systemName: "clock")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                }
                Label {
                    Text("playHUD.os.exploring")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.success)
                } icon: {
                    Image(systemName: "circle.fill")
                        .cyText(.micro)
                        .foregroundStyle(CYDS.Tone.success)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("play.os.missionSummary")
    }

    // MARK: - Quick access grid

    private var quickAccessSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            sectionHeading(appLocalized("playHUD.os.quickControls", locale: locale))
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: CYDS.Space.x2),
                    GridItem(.flexible(), spacing: CYDS.Space.x2)
                ],
                spacing: CYDS.Space.x2
            ) {
                if let onHint {
                    quickTile(
                        title: appLocalized("playx.hints.request", locale: locale),
                        subtitle: appLocalized("playHUD.os.hint.subtitle", locale: locale),
                        systemImage: "lightbulb.fill",
                        tint: CYDS.Tone.accent,
                        id: "play.os.action.hint"
                    ) {
                        runAndDismiss(onHint)
                    }
                }
                if let onOpenClues {
                    quickTile(
                        title: appLocalized("playHUD.os.clues.title", locale: locale),
                        subtitle: stop.name,
                        systemImage: "mappin.and.ellipse",
                        tint: CYDS.Tone.link,
                        id: "play.os.action.clues"
                    ) {
                        runAndDismiss(onOpenClues)
                    }
                }
                if let onBackpack {
                    quickTile(
                        title: appLocalized("playHUD.os.backpack.title", locale: locale),
                        subtitle: appLocalized("playHUD.os.backpack.subtitle", locale: locale),
                        systemImage: "bag.fill",
                        tint: CYDS.Tone.accent,
                        id: "play.os.action.backpack"
                    ) {
                        runAndDismiss(onBackpack)
                    }
                }
                if let onTeam {
                    quickTile(
                        title: appLocalized("playHUD.os.team.title", locale: locale),
                        subtitle: appLocalized("playHUD.os.team.subtitle", locale: locale),
                        systemImage: "person.2.fill",
                        tint: CYDS.Tone.success,
                        id: "play.os.action.team"
                    ) {
                        runAndDismiss(onTeam)
                    }
                }
                if let onTools {
                    quickTile(
                        title: appLocalized("playTools.title", locale: locale),
                        subtitle: appLocalized("playHUD.os.tools.subtitle", locale: locale),
                        systemImage: "wrench.and.screwdriver.fill",
                        tint: CYDS.Tone.text2,
                        id: "play.os.action.tools"
                    ) {
                        runAndDismiss(onTools)
                    }
                }
                quickTile(
                    title: appLocalized("playHUD.os.safety.title", locale: locale),
                    subtitle: appLocalized("playHUD.os.safety.subtitle", locale: locale),
                    systemImage: "exclamationmark.shield.fill",
                    tint: CYDS.Tone.danger,
                    id: "play.os.action.safety"
                ) {
                    tapTick += 1
                    if let onSafetyHelp {
                        dismiss()
                        onSafetyHelp()
                    } else if reduceMotion {
                        safetyExpanded.toggle()
                    } else {
                        withAnimation(CYMotion.smooth) { safetyExpanded.toggle() }
                    }
                }
            }
        }
    }

    private func quickTile(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Image(systemName: systemImage)
                    .cyText(.sectionTitle)
                    .foregroundStyle(tint)
                    .frame(width: CYDS.Space.x8, height: CYDS.Space.x8)
                    .background(CYDS.Tone.raised, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: title)
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                    Text(verbatim: subtitle)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
            .padding(CYDS.Space.x3)
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
        .buttonStyle(.cyPressable)
        .accessibilityIdentifier(id)
    }

    private var inlineSafetyCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityHidden(true)
                Text("playHUD.os.safetyCard.title")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
            }
            Text("playHUD.os.safetyCard.body")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.danger.opacity(0.14), in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .transition(.opacity)
        .accessibilityIdentifier("play.os.safetyCard")
    }

    // MARK: - Optional OS Summary Sections (Flutter parity)

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            sectionHeading(appLocalized("playHUD.os.tags", locale: locale))
            ForEach(activeTags) { tag in
                HStack(spacing: CYDS.Space.x3) {
                    Text(verbatim: tag.value)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if tag.canRevoke {
                        Button {
                            revokeTick += 1
                            if reduceMotion {
                                revokedIDs.insert(tag.id)
                            } else {
                                withAnimation(CYMotion.snappy) { _ = revokedIDs.insert(tag.id) }
                            }
                            onRevokeTag?(tag)
                        } label: {
                            Text("playHUD.os.revoke")
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.link)
                                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("play.os.revoke.\(tag.id)")
                    }
                }
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.touch)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                )
            }
        }
    }

    private var resultCardsSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            sectionHeading(appLocalized("playHUD.os.results", locale: locale))
            ForEach(summary.resultCards) { card in
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    if !card.title.isEmpty {
                        Text(verbatim: card.title)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    if !card.body.isEmpty {
                        Text(verbatim: card.body)
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            }
        }
    }

    private func actionListSection(title: String, actions: [String]) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            sectionHeading(title)
            ForEach(Array(actions.enumerated()), id: \.offset) { index, item in
                Text(verbatim: "\(index + 1). \(item)")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var anchorsSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            sectionHeading(appLocalized("playHUD.os.anchors \(summary.mapAnchors.count)", locale: locale))
            ForEach(Array(summary.mapAnchors.enumerated()), id: \.offset) { _, name in
                Text(verbatim: name)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CYDS.Space.x3)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            }
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(verbatim: title)
            .cyText(.micro)
            .foregroundStyle(CYDS.Tone.text2)
            .padding(.top, CYDS.Space.x2)
    }

    private func runAndDismiss(_ action: @escaping () -> Void) {
        tapTick += 1
        dismiss()
        action()
    }
}
