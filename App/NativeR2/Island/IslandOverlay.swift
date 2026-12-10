import SwiftUI
import UIKit

/// The island itself: a black capsule anchored on the safe-area top. On Dynamic Island iPhones it grows out of the
/// hardware island; elsewhere it drops from under the status bar. Compact (icon + one line) morphs into the expanded
/// card (title, subtitle, up to two actions) with one spring. Reduce Motion: fade only.
@MainActor struct IslandOverlay: View {
    let center: IslandCenter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var dragOffset: CGFloat = 0

    /// Spec M4 morph spring.
    static let spring = CYMotion.morph

    /// The hardware Dynamic Island cut-out a `compactStyle` pill wraps (Apple's compact leading / trailing regions).
    static let hardwareIsland = CGSize(width: 126, height: 37)
    static let hardwareIslandTop: CGFloat = 11
    /// Width of each compact side, so the pill stays clear of the clock and the status icons (about 37 pt of room on the
    /// right of the cut-out on a 402 pt iPhone).
    static let compactSide: CGFloat = 28
    /// Clear touch strip under a compact live island: from the pill (ends at 48 pt) to just below the status bar.
    static let compactHitExtension: CGFloat = 22

    var body: some View {
        GeometryReader { proxy in
            let hasIsland = proxy.safeAreaInsets.top >= 51
            // A live island (Maps / Timer style) sits around the hardware island while compact, so the screen's own
            // title and HUD below stay visible.
            let hugs = hasIsland && !center.isExpanded && center.current?.compactStyle != nil
            ZStack(alignment: .top) {
                if let item = center.current {
                    IslandCard(item: item, expanded: center.isExpanded, hugsHardware: hugs, reduceMotion: reduceMotion,
                               center: center)
                        .frame(maxWidth: center.isExpanded ? 420 : 360)
                        .padding(.horizontal, center.isExpanded ? 8 : 12)
                        .padding(.top, hugs ? Self.hardwareIslandTop : max(proxy.safeAreaInsets.top, 20) + 4)
                        .offset(y: dragOffset)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { center.interactiveFrame = $0 }
                        .gesture(drag)
                        .transition(entrance(hasIsland: hasIsland))
                        .id(item.id)
                }
            }
            .frame(maxWidth: .infinity)
            // Always clear the status bar / Dynamic Island safe area so the capsule never collides with 9:41 or battery
            // (the card pads itself; a compact live island wraps the hardware island between the clock and battery).
            .ignoresSafeArea(edges: .top)
        }
        .animation(CYMotion.token(.morph, reduceMotion: reduceMotion), value: center.current?.id)
        .animation(CYMotion.token(.morph, reduceMotion: reduceMotion), value: center.isExpanded)
        .sensoryFeedback(.impact(weight: .light), trigger: center.presentationCount)
        .sensoryFeedback(.impact(weight: .light), trigger: center.expansionCount)
        .onChange(of: center.presentationCount) { _, _ in announce() }
    }

    private func entrance(hasIsland: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        if hasIsland {
            // Grows out of the hardware island: starts at its size at the top centre and springs open.
            return .scale(scale: 0.35, anchor: .top).combined(with: .opacity)
        }
        return .move(edge: .top).combined(with: .opacity)
    }

    /// Swipe up dismisses (the island follows the finger); a pull down rubber-bands and expands.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                center.setInteracting(true)
                let y = value.translation.height
                dragOffset = y < 0 ? y : 18 * log1p(y / 18)
            }
            .onEnded { value in
                let y = value.translation.height
                let predicted = value.predictedEndTranslation.height
                withAnimation(CYMotion.token(.morph, reduceMotion: reduceMotion)) {
                    if y < -28 || predicted < -90 {
                        center.dismiss()
                    } else if y > 20 {
                        center.expand()
                    }
                    dragOffset = 0
                }
                center.setInteracting(false)
            }
    }

    private func announce() {
        guard let item = center.current else { return }
        let kind = appLocalized(String.LocalizationValue(stringLiteral: item.kind.accessibilityKindKey), locale: locale)
        let parts = [kind, item.title.resolved(locale: locale), item.subtitle?.resolved(locale: locale)].compactMap { $0 }
        AccessibilityNotification.Announcement(parts.joined(separator: ", ")).post()
    }
}

/// Compact capsule and expanded card share one container so the shape and size morph together.
@MainActor private struct IslandCard: View {
    let item: IslandItem
    let expanded: Bool
    /// Compact live island wrapped around the hardware island (`compactStyle` on a Dynamic Island iPhone).
    let hugsHardware: Bool
    let reduceMotion: Bool
    let center: IslandCenter

    private var content: AnyTransition { reduceMotion ? .opacity : AnyTransition(.blurReplace) }

    var body: some View {
        Group {
            if expanded { expandedBody.transition(content) } else { compactBody.transition(content) }
        }
        .foregroundStyle(CYDS.Tone.onMedia)
        .frame(maxWidth: expanded ? .infinity : nil)
        .background(Color.black, in: RoundedRectangle(cornerRadius: expanded ? 32 : 22, style: .continuous))
        // A pill around the hardware island sits in the status-bar band, where touches don't reach the app; a clear
        // strip below it (same width, nothing drawn) takes the tap and long press. Other islands keep their own shape.
        .padding(.bottom, hugsHardware ? IslandOverlay.compactHitExtension : 0)
        .contentShape(hugsHardware ? AnyShape(Rectangle()) : AnyShape(RoundedRectangle(cornerRadius: expanded ? 32 : 22, style: .continuous)))
        .onTapGesture { center.tap() }
        .modifier(IslandLongPress(enabled: item.autoCollapse != nil) { center.longPress() })
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: expanded ? .contain : .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text(expanded ? "island.a11y.hint.expanded" : "island.a11y.hint.compact"))
        .accessibilityAction { center.tap() }
        .accessibilityAction(named: Text("island.dismiss")) { center.dismiss() }
        .accessibilityAction(.escape) { center.dismiss() }
        .accessibilityActions {
            ForEach(item.actions.prefix(2)) { action in
                Button { center.perform(action) } label: { action.title.text }
            }
        }
        .accessibilityIdentifier("island.card")
    }

    private var accessibilityLabel: Text {
        var label = Text(LocalizedStringKey(item.kind.accessibilityKindKey)) + Text(verbatim: ", ") + item.title.text
        if let subtitle = item.subtitle { label = label + Text(verbatim: ", ") + subtitle.text }
        return label
    }

    // MARK: Compact: icon + one line, 37 pt tall at rest.

    @ViewBuilder private var compactBody: some View {
        if let style = item.compactStyle {
            liveCompact(style)
        } else {
            plainCompact
        }
    }

    /// Live island: leading mark, the hardware island (or the title on phones without one), trailing value.
    private func liveCompact(_ style: IslandCompactStyle) -> some View {
        HStack(spacing: 0) {
            compactLeading(style)
                .frame(width: IslandOverlay.compactSide, alignment: hugsHardware ? .leading : .center)
            if hugsHardware {
                Color.clear.frame(width: IslandOverlay.hardwareIsland.width)
            } else {
                item.title.text.font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 4)
            }
            Text(verbatim: style.trailing ?? "")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(style.leadingColor ?? CYDS.Tone.onMedia)
                .lineLimit(1).minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .frame(width: IslandOverlay.compactSide, alignment: hugsHardware ? .trailing : .center)
        }
        .padding(.horizontal, hugsHardware ? 4 : 10)
        .frame(height: IslandOverlay.hardwareIsland.height)
    }

    @ViewBuilder private func compactLeading(_ style: IslandCompactStyle) -> some View {
        if let symbol = style.leadingSymbol {
            Image(systemName: symbol).font(.subheadline.weight(.bold))
                .foregroundStyle(style.leadingColor ?? item.kind.tint)
                .accessibilityHidden(true)
        } else {
            Circle().fill(style.leadingColor ?? item.kind.tint).frame(width: 12, height: 12)
                .accessibilityHidden(true)
        }
    }

    private var plainCompact: some View {
        HStack(spacing: 8) {
            icon(size: 22)
            item.title.text
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            if let media = item.media { mediaTrailing(media) }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 37)
        .padding(.vertical, 3)
    }

    // MARK: Expanded: artwork, title, subtitle, up to two actions.

    private var expandedBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                icon(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    item.title.text
                        .font(.headline)
                        .lineLimit(2)
                    if let subtitle = item.subtitle {
                        subtitle.text
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(item.kind == .hint ? 6 : 3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let media = item.media { mediaTrailing(media) }
            }
            if !rowActions.isEmpty {
                HStack(spacing: 8) {
                    ForEach(rowActions) { action in actionButton(action) }
                }
            }
        }
        .padding(16)
    }

    /// Media keeps play / pause next to the artwork; the row shows the rest (at most two).
    private var rowActions: [IslandAction] {
        Array(item.actions.filter { item.media == nil || !$0.keepsIsland }.prefix(2))
    }

    @ViewBuilder private func actionButton(_ action: IslandAction) -> some View {
        let label = Group {
            if let symbol = action.systemImage {
                Label { action.title.text } icon: { Image(systemName: symbol) }
            } else {
                action.title.text
            }
        }
        .frame(maxWidth: .infinity)
        if action.prominent {
            // The island is always black and its body sets a white foreground, so the prominent pill pins its own
            // pair: a white fill with black ink (the brand tint is near-white in dark mode and near-black in light).
            Button(role: action.role) { center.perform(action) } label: { label.foregroundStyle(Color.black) }
                .buttonStyle(.borderedProminent)
                .tint(CYDS.Tone.onMedia)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .accessibilityIdentifier("island.action.prominent")
        } else {
            Button(role: action.role) { center.perform(action) } label: { label }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .accessibilityIdentifier("island.action.secondary")
        }
    }

    @ViewBuilder private func icon(size: CGFloat) -> some View {
        let playing = item.media?.isPlaying == true
        ZStack {
            if size > 30 {
                Circle().fill(item.kind.tint.opacity(0.22))
            }
            Image(systemName: item.symbol)
                .font(size > 30 ? .title3 : .subheadline)
                .foregroundStyle(item.kind.tint)
                .symbolEffect(.variableColor.iterative, isActive: playing && !reduceMotion)
                .symbolEffect(.bounce, value: reduceMotion ? 0 : center.presentationCount)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Media: elapsed time while playing, and the play / pause action as a round button.
    @ViewBuilder private func mediaTrailing(_ media: IslandMedia) -> some View {
        if media.isPlaying, let since = media.playingSince {
            Text(timerInterval: since...since.addingTimeInterval(24 * 60 * 60), countsDown: false)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(maxWidth: 52)
        }
        if let toggle = item.actions.first(where: { $0.keepsIsland }) {
            Button { center.perform(toggle) } label: {
                Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                    .font(.body)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(toggle.title.text)
            .accessibilityIdentifier("island.media.toggle")
        }
    }
}

/// Long press reopens a live island; other islands keep no long-press at all.
private struct IslandLongPress: ViewModifier {
    let enabled: Bool
    let action: () -> Void

    func body(content: Content) -> some View {
        if enabled {
            content.onLongPressGesture(minimumDuration: 0.4) { action() }
        } else {
            content
        }
    }
}
