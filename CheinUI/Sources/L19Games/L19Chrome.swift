import CheinAssets
import CheinRoute
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct L19Text: View {
    let text: String
    var style: CheinTextStyle = .body
    var weight: Font.Weight? = nil
    var color: Color = CheinColor.textPrimary
    var align: TextAlignment = .leading
    var lines: Int? = nil

    var body: some View {
        Text(text)
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: align == .center ? .center : (align == .trailing ? .trailing : .leading))
    }
}

struct L19SectionTitle: View {
    let text: String

    var body: some View {
        // `.group-title`: 15 pt semibold ink2, section-top above
        L19Text(text: text, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.top, CheinSpace.sectionTop)
    }
}

struct L19Card<Content: View>: View {
    var ink: Color = CheinColor.textPrimary
    var fill: Color = CheinColor.surface
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            content()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(ink)
        .background(fill, in: CheinRadius.continuous(CheinRadius.card))
    }
}

/// proto.css `.banner`: 12 pt radius, 12/14 padding, the tone at 14 % behind tone-coloured 13 pt text, 16 pt leading icon,
/// an optional trailing link pushed right (`margin-left:auto`). Default tone is the amber warning banner.
struct L19Banner: View {
    let text: String
    var tone: Color = CheinColor.warning
    var icon: String? = nil
    var actionTitle: String?
    var action: (() -> Void)?

    init(text: String, tone: Color = CheinColor.warning, icon: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.text = text
        self.tone = tone
        self.icon = icon
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side / 2) {
            if let icon {
                Image(systemName: icon)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(tone)
                    .accessibilityHidden(true)
            }
            L19Text(text: text, style: .footnote, color: tone)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(tone)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L19Press())
            }
        }
        .padding(.horizontal, CheinRadius.s + 2)
        .padding(.vertical, actionTitle == nil ? CheinRadius.s : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tone.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
    }
}

/// proto.js `stateBox` on the c7 kit (core/c7-kit-1219e.js `.state-box`): no card — a 64 pt rounded tile (radius 20,
/// raised gradient, hairline) inside two faint rings (104 / 148 pt), a 20 pt title, the detail line (≤ 26ch) and a
/// primary pill (44 pt, hugging its label) unless `primary` is false. Used for every empty / error / missing state here.
struct L19Empty: View {
    let title: String
    let detail: String
    var actionTitle: String?
    var icon: String = "tray"
    var primary: Bool = true
    var busy: Bool = false
    var action: (() -> Void)?

    init(
        title: String,
        detail: String,
        actionTitle: String? = nil,
        icon: String = "tray",
        primary: Bool = true,
        busy: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.icon = icon
        self.primary = primary
        self.busy = busy
        self.action = action
    }

    var body: some View {
        VStack(spacing: L19StateMetric.gap) {
            L19StateGlyph(icon: icon)
                .padding(.bottom, L19StateMetric.glyphBottom)
            L19Text(text: title, style: .title3, weight: .bold, align: .center)
            if !detail.isEmpty {
                L19Text(text: detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: L19StateMetric.detailWidth)
            }
            if let actionTitle, let action {
                L19StateBoxButton(title: actionTitle, primary: primary, busy: busy, action: action)
                    .padding(.top, L19StateMetric.actionTop)
            }
        }
        .padding(.horizontal, L19StateMetric.side)
        .padding(.top, L19StateMetric.top)
        .padding(.bottom, L19StateMetric.bottom)
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .contain)
    }
}

/// c7 `.state-box` measures (CSS px = pt).
enum L19StateMetric {
    static let tile: CGFloat = 64
    static let tileRadius: CGFloat = 20
    static let innerRing: CGFloat = 104
    static let outerRing: CGFloat = 148
    static let gap: CGFloat = 8
    static let glyphBottom: CGFloat = 10
    static let actionTop: CGFloat = 14
    static let detailWidth: CGFloat = 26 * 15 * 0.66
    static let side: CGFloat = 20
    static let top: CGFloat = 56
    static let bottom: CGFloat = 28
}

/// `.state-box .ico` with its `::before` / `::after` rings; the rings are decoration and never take layout space.
struct L19StateGlyph: View {
    let icon: String

    var body: some View {
        Image(systemName: icon)
            .font(.chein(.title3, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: L19StateMetric.tile, height: L19StateMetric.tile)
            .background(
                LinearGradient(colors: [CheinColor.raised, CheinColor.surface], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(L19StateMetric.tileRadius)
            )
            .overlay(
                CheinRadius.continuous(L19StateMetric.tileRadius)
                    .strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
            )
            .shadow(color: CheinColor.ground.opacity(0.4), radius: 12, y: 8)
            .background {
                Circle()
                    .strokeBorder(CheinColor.textPrimary.opacity(0.07), lineWidth: 1)
                    .frame(width: L19StateMetric.innerRing, height: L19StateMetric.innerRing)
                    .overlay {
                        Circle()
                            .strokeBorder(CheinColor.textPrimary.opacity(0.035), lineWidth: 1)
                            .frame(width: L19StateMetric.outerRing, height: L19StateMetric.outerRing)
                    }
                    .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }
}

/// `.state-box .btn`: width auto, 0 22 padding, 44 pt tall; primary is the white pill.
fileprivate struct L19StateBoxButton: View {
    let title: String
    let primary: Bool
    let busy: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side + 6)
            .frame(minHeight: CheinHit.minimum)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L19PressStyle())
        .cheinHaptic(.medium, trigger: taps)
        .accessibilityLabel(Text(title))
    }
}

struct L19BlockSkeleton: View {
    var height: CGFloat = CheinSpace.rowHeight

    var body: some View {
        CheinRadius.continuous(CheinRadius.card)
            .fill(CheinColor.surface)
            .frame(height: height)
    }
}

struct L19TopBar: View {
    var title: String?
    var trailing: String?
    var trailingAction: (() -> Void)?
    /// 游玩菜单。只有真的一局给。
    var menu: (() -> Void)?
    var back: () -> Void

    var body: some View {
        CheinPageRow(title: title ?? "", showsTrailing: trailing != nil && trailingAction != nil) {
            if let trailing, let trailingAction {
                Button(trailing, action: trailingAction)
                    .foregroundStyle(CheinColor.textPrimary)
            }
        } row: {
            drawn
        }
    }

    private var drawn: some View {
        ZStack {
            if let title {
                L19Text(text: title, style: .body, weight: .semibold, align: .center)
                    .padding(.horizontal, CheinSpace.rowHeight * (menu == nil ? 1 : 1.6))
            }
            HStack(spacing: CheinSpace.side) {
                CheinBackButton(action: back)
                Spacer(minLength: CheinSpace.side)
                if let trailing, let trailingAction {
                    Button(action: trailingAction) {
                        Text(trailing)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L19Press())
                }
                if let menu { L19MenuButton(action: menu) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

private struct L19MenuButton: View {
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Image(systemName: "ellipsis")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(L19StoryMenuCopy.tools.text(lang)))
        .accessibilityIdentifier("play.live.menu")
    }
}

struct L19Stat: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: value, style: .title3, weight: .bold)
            L19Text(text: label, style: .caption, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum L19Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }
}

struct L19Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L19GlassIn: ViewModifier {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .scaleEffect(on ? 1 : 0.92)
            .onAppear {
                if reduceMotion { on = true }
                else { withAnimation(CheinMotion.glass) { on = true } }
            }
    }
}

struct L19Hold<Label: View>: View {
    var milliseconds: UInt64 = 450
    let hold: () -> Void
    let tap: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var down = false
    @State private var opened = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        label()
            .scaleEffect(!reduceMotion && down ? 0.97 : 1)
            .animation(CheinMotion.press, value: down)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !down else { return }
                        down = true
                        opened = false
                        let wait = milliseconds
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: wait * 1_000_000)
                            guard down else { return }
                            opened = true
                            hold()
                        }
                    }
                    .onEnded { _ in
                        let menu = opened
                        down = false
                        if !menu { tap() }
                    }
            )
    }
}

struct L19IconButton: View {
    let system: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .modifier(L19GlassIn())
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(label))
    }
}

struct L19OutcomeBanner: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    /// The last outcome read out: VoiceOver hears each one once.
    @State private var spokenTick: Int?

    var body: some View {
        if let outcome = model.outcome {
            L19Text(text: outcome.text(lang), style: .footnote, weight: .semibold)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(CheinSpace.side)
                .task(id: model.outcomeTick) {
                    if spokenTick != model.outcomeTick {
                        spokenTick = model.outcomeTick
                        #if os(iOS)
                        AccessibilityNotification.Announcement(outcome.text(lang)).post()
                        #endif
                    }
                    try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
                    model.outcome = nil
                }
        }
    }
}

struct L19DialogCard: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    /// Drawn inside a sheet: a dialog raised from an open sheet presents from that sheet, never from the page under it
    /// (two system presentations at once dismiss the sheet).
    var inSheet = false

    private var fromSheet: Bool { model.dialog?.kind == .call && model.sheet != nil }

    var body: some View {
        if let dialog = model.dialog, fromSheet == inSheet {
            let hasCancel = !dialog.cancel.zh.isEmpty || !dialog.cancel.en.isEmpty
            CheinAlertHost(
                dialog.title.text(lang),
                message: dialog.message.text(lang),
                actions: [CheinPopupAction(dialog.confirm.text(lang)) { model.confirmDialog() }],
                cancel: hasCancel ? dialog.cancel.text(lang) : nil,
                showsCancel: hasCancel,
                onClose: { if hasCancel { model.cancelDialog() } else { model.dismissDialog() } }
            )
            .id(dialog.id)
        }
    }
}

struct L19Mask: View {
    let message: String
    var primary: String?
    var primaryAction: (() -> Void)?
    var secondary: String?
    var secondaryAction: (() -> Void)?
    var back: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.settingsGround.ignoresSafeArea()
            L19FitPage(clear: CheinHit.minimum + CheinSpace.side * 2) {
                L19Card {
                    L19Text(text: message, style: .body, align: .center)
                        .accessibilityAddTraits(.isHeader)
                    if let primary, let primaryAction {
                        CheinButton(primary, action: primaryAction)
                    }
                    if let secondary, let secondaryAction {
                        CheinButton(secondary, kind: .secondary, action: secondaryAction)
                    }
                }
                .padding(CheinSpace.side)
            }
            CheinBackButton(action: back)
                .padding(CheinSpace.side)
        }
    }
}

/// L19Mask and L19PlayRecoveryView: the card centred in the full space exactly as before while it fits, the same card
/// in a scroll view when it does not (the accessibility text sizes). Nothing is measured. `clear`: a clear strip above
/// and below the card (L19Mask: as high as its back button, which stays fixed above both), so a tall card never comes
/// near the button; being the same above and below, it leaves the centre where it was.
struct L19FitPage<Content: View>: View {
    var clear: CGFloat = 0
    @ViewBuilder var content: () -> Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView {
                card
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var card: some View {
        content()
            .padding(.vertical, clear)
    }
}

/// A running game or story (NATIVE-RULES §0 class C): the system Close at `.cancellationAction` asks before leaving
/// (sheet kit A), and the back, with its swipe, is off until the run ends.
struct L19RunClose: ViewModifier {
    var running = true
    var message: CheinCopy?
    /// G3: false for a city game that pauses on close (L19GameKeep.asksBeforeClose): nothing is lost, so no question.
    var asks = true
    /// The city games: a round back button over the game, where the approved page has it (zz-games.js, `.gm-back`), and no
    /// bar, which would take the taps of the game's own first row. Everywhere else the bar's close button.
    var floats = false
    /// The game shows its own back arrow in that place (L19GameBack).
    var gameHasBack = false
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var asking = false

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(running)
            .toolbar {
                if running, !floats {
                    ToolbarItem(placement: .cancellationAction) { close }
                }
            }
            .overlay { floatingBack.animation(.easeOut(duration: 0.15), value: gameHasBack) }
            .alert(L19Copy.leaveRunTitle.text(lang), isPresented: $asking) {
                Button(L19Copy.leaveRun.text(lang), role: .destructive) { model.leaveGame() }
                Button(L19Copy.cancel.text(lang), role: .cancel) {}
            } message: {
                if let message { Text(message.text(lang)) }
            }
    }

    /// `.gm-back`: 44 pt, 12 from the left, 56 from the top, in the kit's `.glass-btn`. Not the system's back button: its
    /// swipe would close the game when a map is dragged.
    @ViewBuilder private var floatingBack: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            if running, floats, !gameHasBack {
                // native-ok: the approved game frame has no bar; the system back swipe would close the game when a map is dragged
                Button { ask() } label: { Image(systemName: "chevron.backward") }
                    .buttonStyle(CheinPaperGlassStyle())
                    .accessibilityLabel(Text(L19Copy.back.text(lang)))
                    #if os(iOS)
                    .accessibilityShowsLargeContentViewer()
                    #endif
                    .padding(.leading, 12)
                    .padding(.top, 56)
                    .transition(.opacity)
            }
        }
        .ignoresSafeArea()
    }

    /// The reference's glass back circle is ink, not the accent: the system Close keeps its glass, tinted ink.
    @ViewBuilder private var close: some View {
        Group {
            if #available(iOS 26.0, macOS 26.0, *) {
                Button(role: .close) { ask() }
            } else {
                Button(L19Copy.close.text(lang)) { ask() }
            }
        }
        .tint(CheinColor.textPrimary)
    }

    private func ask() {
        guard asks else {
            model.back(quietly: true)
            return
        }
        asking = true
        model.pulse(.warning)
    }
}

struct L19Handoff: View {
    let pageID: String
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinRoutedPage(id: pageID, state: model.state, params: model.routeParams) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        VStack(alignment: .leading, spacing: 0) {
            L19TopBar(title: L19Games.title(for: pageID), back: { model.back() })
            L19Card {
                L19Text(text: L19Copy.handoffNote.text(lang))
            }
            .padding(CheinSpace.side)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
    }
}

struct L19HUD: View {
    let title: String
    var confirmBack: Bool = true
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                if !confirmBack {
                    CheinBackButton { model.back() }
                }
                L19Text(text: title, style: .footnote, weight: .semibold)
                    .layoutPriority(1)
                // Decision #57: no background-music control in play chrome.
            }
            HStack(spacing: CheinSpace.side) {
                Spacer(minLength: 0)
                Button {
                    model.sheet = .record
                    model.pulse()
                } label: {
                    Text("\(model.doneStops.count)/\(model.theme.orderedStops.count)")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                        .modifier(L19GlassIn())
                }
                .buttonStyle(L19Press())
                L19IconButton(system: "bag", label: L19Copy.bag.text(lang)) {
                    model.sheet = .bag
                    model.pulse()
                }
                Button {
                    model.sheet = .guide
                    model.pulse()
                } label: {
                    Text(L19Copy.catMark.text(lang))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                        .modifier(L19GlassIn())
                }
                .buttonStyle(L19Press())
                .accessibilityLabel(Text(L19Copy.hearCat.text(lang)))
                L19IconButton(system: "ellipsis", label: L19Copy.tools.text(lang)) {
                    model.sheet = .tools
                    model.pulse()
                }
            }
        }
        .padding(CheinSpace.side)
        .background(
            LinearGradient(
                colors: [CheinColor.ground.opacity(0.92), CheinColor.ground.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .modifier(L19RunClose(running: confirmBack, message: L19Copy.leaveMessage))
    }
}

enum L19Media {
    static let stills = ["ch-9914611", "ch-9914612", "ch-9914613"]
    static let map = "map-9914601-dark"

    static func still(_ index: Int) -> String {
        stills[abs(index) % stills.count]
    }

    /// The prototype's path relative to `assets/` for a gameplay picture stem.
    static func path(_ name: String) -> String {
        if name.contains("/") || name.contains(".") { return name }
        return "gameplay/\(name).jpg"
    }

    static func locate(_ relative: String) -> URL? {
        let starts = [
            URL(fileURLWithPath: #filePath).deletingLastPathComponent(),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath),
        ]
        for start in starts {
            var directory = start
            for _ in 0..<8 {
                let candidate = directory.appendingPathComponent(relative)
                if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
                directory.deleteLastPathComponent()
            }
        }
        return nil
    }
}

/// A prototype picture from `proto/assets/gameplay/<name>.jpg`, bundled by CheinAssets.
/// `name` is the prototype's file stem (`cover-9913601`); a path with `/` or an extension is used as-is.
struct L19Photo: View {
    let name: String
    var mode: ContentMode = .fill

    var body: some View {
        ZStack {
            CheinColor.surface
            CheinPicture(L19Media.path(name), mode: mode)
        }
        .clipped()
        .contentShape(Rectangle())
    }
}

struct L19BottomFade: View {
    var body: some View {
        LinearGradient(
            colors: [CheinColor.settingsGround.opacity(0), CheinColor.settingsGround],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

extension L19Look {
    var previewFill: Color {
        switch background {
        case "plain": return CheinColor.settingsGround
        case "map": return CheinColor.ground
        case "cover": return CheinColor.surface
        default:
            return family == "paper" ? CheinColor.primaryFill : CheinColor.ground
        }
    }

    var previewInk: Color {
        family == "paper" && background == "auto" ? CheinColor.primaryText : CheinColor.textPrimary
    }
}

private struct L19KitVerdict {
    let title: CheinCopy
    let body: CheinCopy
    let points: Int
    let item: CheinCopy?
    let result: CheinCopy
    let grantItem: Bool
    let success: Bool
}

struct L19NodeKit: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    let stop: L19Stop

    @State private var picked: Int?
    @State private var tries = 0
    @State private var hintLevel = 0
    @State private var revealed = false
    @State private var shot = false
    @State private var stepID = ""
    @State private var verdict: L19KitVerdict?
    @State private var recorded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    Spacer(minLength: 0)
                    CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) {
                        model.sheet = nil
                        model.report(CheinCopy(zh: "先收起", en: "Put that away"))
                    }
                }
                L19Text(
                    text: "\(L19ChapterWords.stop(stop.number, lang: lang)) · \(stop.name.text(lang))",
                    style: .caption,
                    weight: .semibold,
                    color: CheinColor.textSecondary
                )
                if let kit = L19KitTable.kit(for: stop.id) {
                    switch kit {
                    case .qa(let quiz): quizView(quiz)
                    case .photo(let photo): photoView(photo)
                    case .branch(let branch): branchView(branch)
                    }
                } else {
                    L19Text(text: stop.story.text(lang))
                    CheinButton(L19Copy.continueWalk.text(lang), haptic: .light) {
                        model.recordKit(stopID: stop.id, result: L19Copy.solved, points: 30, grantItem: true)
                        model.continueKit()
                    }
                }
                if let verdict {
                    verdictView(verdict)
                }
            }
            .padding(CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
        .onAppear {
            if stepID.isEmpty, case .branch(let branch) = L19KitTable.kit(for: stop.id) {
                stepID = branch.start
            }
        }
        .onDisappear {
            if recorded, model.pendingPrize != nil, model.sheet == nil {
                model.continueKit()
            }
        }
    }

    private func quizView(_ quiz: L19QAKit) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: L19Copy.choiceQA.text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
            L19Text(text: quiz.title.text(lang), style: .title3, weight: .bold)
            if !quiz.lead.text(lang).isEmpty {
                L19Text(text: quiz.lead.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
            ForEach(Array(quiz.options.enumerated()), id: \.offset) { index, option in
                optionButton(index: index, title: option.text.text(lang), mark: ["A", "B", "C", "D"][min(index, 3)])
            }
            if hintLevel > 0, quiz.hints.indices.contains(hintLevel - 1) {
                L19Text(
                    text: hintLine(hintLevel, quiz.hints.count, quiz.hints[hintLevel - 1].text(lang)),
                    style: .footnote
                )
            }
            if !quiz.hints.isEmpty, verdict == nil {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Button {
                        if hintLevel >= quiz.hints.count {
                            revealed = true
                            show(
                                L19KitVerdict(
                                    title: L19Copy.sawAnswer,
                                    body: quiz.fail.text(lang).isEmpty ? L19Copy.sawAnswerNote : quiz.fail,
                                    points: 15,
                                    item: nil,
                                    result: L19Copy.sawAnswer,
                                    grantItem: false,
                                    success: true
                                )
                            )
                        } else {
                            hintLevel += 1
                        }
                    } label: {
                        Text((hintLevel >= quiz.hints.count ? L19Copy.revealAnswer : L19Copy.wantHint).text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    .buttonStyle(L19Press())
                    L19Text(text: L19Copy.topPuzzle.text(lang), style: .caption, color: CheinColor.textSecondary)
                }
            }
            if verdict == nil {
                CheinButton(L19Copy.confirmAnswer.text(lang)) {
                    guard let picked else {
                        model.report(L19Copy.pickFirst, haptic: .warning)
                        return
                    }
                    let option = quiz.options[picked]
                    tries += 1
                    let ok = option.ok
                    show(
                        L19KitVerdict(
                            title: ok ? L19Copy.correct : L19Copy.notQuite,
                            body: ok ? quiz.pass : (option.feedback.text(lang).isEmpty ? quiz.fail : option.feedback),
                            points: tries == 1 ? 90 : 60,
                            item: ok && tries == 1 ? L19Copy.oldPostcard : nil,
                            result: tries == 1 ? L19Copy.solved : CheinCopy(zh: "\(L19Copy.solvedTry.zh) \(tries) 次", en: "\(L19Copy.solvedTry.en) \(tries)"),
                            grantItem: ok && tries == 1,
                            success: ok
                        )
                    )
                }
            }
        }
    }

    private func photoView(_ photo: L19PhotoKit) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: L19Copy.photoCheck.text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
            L19Text(text: photo.title.text(lang), style: .title3, weight: .bold)
            L19Text(text: photo.note.text(lang), style: .footnote, color: CheinColor.textSecondary)
            ZStack {
                if shot {
                    L19Photo(name: L19Media.still(0))
                } else {
                    CheinColor.surface
                    L19Text(text: photo.requirement.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: CheinSpace.rowHeight * 4)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            HStack(spacing: CheinSpace.side) {
                CheinButton(shot ? L19Copy.retake.text(lang) : L19Copy.takeUpload.text(lang), kind: .secondary) {
                    shot = true
                }
                L19Hold(hold: { submitPhoto(photo, stamped: true) }, tap: { submitPhoto(photo, stamped: false) }) {
                    Text(L19Copy.submitPhoto.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .opacity(shot ? 1 : 0.5)
                }
            }
        }
    }

    private func submitPhoto(_ photo: L19PhotoKit, stamped: Bool) {
        guard shot else {
            model.report(photo.requirement, haptic: .warning)
            return
        }
        if stamped { model.showSeal() }
        show(
            L19KitVerdict(
                title: L19Copy.photoPassed,
                body: L19Copy.photoPassedBody,
                points: 30,
                item: L19Copy.cornerCard,
                result: L19Copy.solved,
                grantItem: true,
                success: true
            )
        )
    }

    private func branchView(_ branch: L19BranchKit) -> some View {
        let step = branch.steps[stepID.isEmpty ? branch.start : stepID] ?? branch.steps[branch.start]
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: L19Copy.branchStory.text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
            L19Text(text: step?.title.text(lang) ?? "", style: .title3, weight: .bold)
            L19Text(text: step?.body.text(lang) ?? "")
            if verdict == nil {
                ForEach(Array((step?.options ?? []).enumerated()), id: \.offset) { _, option in
                    Button {
                        choose(branch, option)
                    } label: {
                        Text(option.text.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L19Press())
                }
                L19Text(text: L19Copy.noRightWrong.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
        }
    }

    private func choose(_ branch: L19BranchKit, _ option: L19BranchOption) {
        guard let next = branch.steps[option.next] else { return }
        stepID = option.next
        if next.end || next.options.isEmpty {
            show(
                L19KitVerdict(
                    title: next.title,
                    body: next.body,
                    points: 30,
                    item: next.label.text(lang).isEmpty ? nil : next.label,
                    result: L19Copy.choseBranch,
                    grantItem: false,
                    success: true
                )
            )
        } else {
            stepID = option.next
        }
    }

    private func optionButton(index: Int, title: String, mark: String) -> some View {
        let on = picked == index
        return Button {
            guard verdict == nil else { return }
            picked = index
        } label: {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Text(mark)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .padding(.trailing, CheinSpace.side)
            .background(on ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L19Press())
    }

    private func verdictView(_ verdict: L19KitVerdict) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: verdict.title.text(lang), style: .title3, weight: .bold, align: .center)
            L19Text(text: verdict.body.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
            if verdict.success {
                HStack(spacing: CheinSpace.side) {
                    Text(puzzlePoints(verdict.points))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .lineLimit(nil)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                    if let item = verdict.item {
                        Text("\(L19Copy.gotItem.text(lang)) \(item.text(lang))")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.surface, in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                CheinButton(L19Copy.resume.text(lang), haptic: .light) { model.continueKit() }
            } else {
                CheinButton(L19Copy.tryAgain.text(lang), kind: .secondary) {
                    self.verdict = nil
                    picked = nil
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func show(_ next: L19KitVerdict) {
        verdict = next
        guard next.success, !recorded else { return }
        recorded = true
        model.recordKit(stopID: stop.id, result: next.result, points: next.points, grantItem: next.grantItem)
        model.pulse(next.success ? .success : .warning)
    }

    private func hintLine(_ level: Int, _ total: Int, _ text: String) -> String {
        lang == .en ? "Hint \(level)/\(total)  \(text)" : "提示 \(level)/\(total)　\(text)"
    }

    private func puzzlePoints(_ points: Int) -> String {
        lang == .en ? "+\(points) puzzle points" : "+\(points) 解谜分"
    }
}

struct L19AheadStop: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    Spacer(minLength: 0)
                    CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) {
                        model.sheet = nil
                        model.report(CheinCopy(zh: "先收起", en: "Put that away"))
                    }
                }
                if let stop = model.currentStop {
                    L19Text(text: "\(L19ChapterWords.stop(stop.number, lang: lang)) · \(L19Copy.ahead.text(lang))", style: .title3, weight: .bold)
                    L19Text(text: stop.name.text(lang), style: .title3, weight: .semibold)
                    L19Text(text: stop.address.text(lang), style: .footnote, color: CheinColor.textSecondary)
                    L19Text(text: stop.story.text(lang))
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        plain(L19Copy.lockWalk.text(lang)) { model.lockWalk() }
                        plain(L19Copy.arArrow.text(lang)) {
                            model.report(CheinCopy(zh: "\(L19Copy.arArrow.zh)：\(L19Copy.arHint.zh)", en: "\(L19Copy.arArrow.en): \(L19Copy.arHint.en)"))
                        }
                        plain(L19Copy.scanArrive.text(lang)) { model.scanArrive() }
                    }
                    HStack(spacing: CheinSpace.side) {
                        CheinButton(L19Copy.stillOnTheWay.text(lang), kind: .secondary) {
                            model.sheet = nil
                            model.report(CheinCopy(zh: "还没到这一站", en: "Not at this stop yet"))
                        }
                        L19Hold(
                            hold: {
                                model.showSeal()
                                model.markArrived()
                            },
                            tap: { model.markArrived() }
                        ) {
                            Text(L19Copy.iArrived.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                                .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .accessibilityLabel(Text(L19Copy.iArrived.text(lang)))
                    }
                } else {
                    L19Text(text: L19Copy.noStop.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                }
            }
            .padding(CheinSpace.side)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
    }

    private func plain(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L19Press())
    }
}

struct L19SealCard: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let seal = model.seal {
            VStack(spacing: CheinSpace.side) {
                Text(L19Copy.sealGlyph.text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                    .background(CheinPaper.seal, in: CheinRadius.continuous(CheinRadius.l))
                L19Text(text: L19Copy.sealTitle.text(lang), style: .title3, weight: .bold, color: CheinColor.textPrimary, align: .center)
                L19Text(text: seal.sub.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                L19Text(text: L19Copy.sealBrand.text(lang), style: .caption, weight: .semibold, color: CheinColor.textPrimary, align: .center)
            }
            .padding(CheinSpace.side)
            .scaleEffect(on ? 1 : 1.08)
            .opacity(on ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinColor.ground.ignoresSafeArea())
            .contentShape(Rectangle())
            .onTapGesture { model.hideSeal() }
            .onAppear {
                if reduceMotion { on = true }
                else { withAnimation(CheinMotion.pop) { on = true } }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(L19Copy.sealTitle.text(lang)))
        }
    }
}
