import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// Shared pieces of the 收集册 pages (p3-badge-wall / p3-stamp-album / p3-object-cards / p3-badge-3d / p3-stamp-camera).
// Prototype: proto/pages/roam-journey/p3.js + the §ahbar / §mono / §perf / §medal3d / skeleton CSS in _base.js / proto.css.

/// RJ.albumHead: 勋章 / 邮票 / 藏品 as a segmented control (228 pt wide in the reference; pictures 27: the 34 pt
/// rounded segments of L15 / L16, `L05AlbSegments`) with the page's tools trailing. A segment swaps the page the way the prototype does
/// (pop, then push 60 ms later).
struct AlbumChips<Tools: View>: View {
    let active: String
    @ViewBuilder var tools: () -> Tools
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var picks = 0

    /// `.§ahseg` in the reference: three 76 pt segments.
    private var segmentWidth: CGFloat { CheinSpace.rowHeight * 3 + CheinSpace.titleToContent + CheinSpace.side + 2 }

    var body: some View {
        Group {
            // At the accessibility sizes the segments need the whole width: the tools always stand under them.
            if typeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 0) {
                        // The tools keep their ideal size (全部 never wraps to two lines); the segments take what is
                        // left, up to 228 pt, and only shrink on narrow phones.
                        segments.layoutPriority(1)
                        Spacer(minLength: CheinRadius.xs)
                        HStack(spacing: CheinRadius.xs) { tools() }
                            .fixedSize()
                    }
                    stacked
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        // Pictures 27: 26 pt from the large title (the bar ends about 10 pt above), as round 1 gave the L16 pages.
        .padding(.top, CheinSpace.cardGap)
        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
        .cheinHaptic(.selection, trigger: picks)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            segments
            HStack(spacing: CheinRadius.xs) { tools() }
        }
    }

    /// Pictures 27: `.§ahseg` is a 34 pt rounded rectangle with semibold titles, the look of the L15 / L16 segments
    /// (`AccountTabs`, `L16PillTabs`: `CheinColor.strong` thumb on an 8 % track), not the 48 pt system capsule.
    private var segments: some View {
        L05AlbSegments(
            title: CheinCopy(zh: "收集册", en: "Collection").text(lang),
            active: active,
            options: [
                ("medal", CheinCopy(zh: "勋章", en: "Badges").text(lang)),
                ("stamp", CheinCopy(zh: "邮票", en: "Stamps").text(lang)),
                ("object", CheinCopy(zh: "藏品", en: "Collectibles").text(lang))
            ],
            pick: pick
        )
        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : segmentWidth)
    }

    private func pick(_ key: String) {
        guard active != key else { return }
        let pages = ["medal": "p3-badge-wall", "stamp": "p3-stamp-album", "object": "p3-object-cards"]
        guard let page = pages[key] else { return }
        picks += 1
        go(page)
    }

    private func go(_ page: String) {
        let bridge = l05
        if bridge.isRoot {
            bridge.swap(CheinLink.to(page))
            return
        }
        bridge.back()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            bridge.open(CheinLink.to(page))
        }
    }
}

enum L05AlbRead {
    /// The state an album page draws. Before the first live answer `normal` has nothing to draw yet: that is loading,
    /// never an empty wall or 还没有邮票.
    static func shown(_ state: String, live: Bool, read: Bool) -> String {
        live && !read && state == "normal" ? "loading" : state
    }

    /// Back on a page that has shown its answer (from the 3D badge, or from another tab) it reads again behind what is
    /// shown, so the player keeps the place in the list. Every other state starts from the skeleton.
    static func keeps(_ state: String, read: Bool) -> Bool {
        read && ["normal", "empty", "filtered", "filtered-empty", "gathered"].contains(state)
    }
}

/// The album's three segments: a 34 pt track (2 pt inset, 10 pt corners), a 30 pt thumb in `CheinColor.strong`,
/// subhead semibold titles. Each segment still takes 44 pt of touch height (5 pt above and below the track).
struct L05AlbSegments: View {
    let title: String
    let active: String
    let options: [(String, String)]
    let pick: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var thumb

    private static let height: CGFloat = 34
    private static let inset: CGFloat = CheinRadius.xs / 4
    private static let reach: CGFloat = (CheinHit.minimum - height) / 2

    var body: some View {
        // A third of the width holds one character of the largest text: there the segments stand under each other.
        let tall = typeSize.isAccessibilitySize
        let row = tall ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        let reach = tall ? 0 : Self.reach + Self.inset
        return row {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let on = option.0 == active
                Button {
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { pick(option.0) }
                } label: {
                    Text(option.1)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: tall ? CheinHit.minimum : Self.height - Self.inset * 2)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                    .fill(CheinColor.strong)
                                    .shadow(color: CheinColor.ground.opacity(0.25), radius: 3, y: 2)
                                    .matchedGeometryEffect(id: "l05-album-thumb", in: thumb)
                            }
                        }
                        // 44 pt of touch height around the 30 pt segment, without making the track taller.
                        .padding(.vertical, reach)
                        .contentShape(Rectangle())
                        .padding(.vertical, -reach)
                }
                .buttonStyle(L05AlbPress(scale: 0.97))
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(Self.inset)
        .background(CheinColor.textPrimary.opacity(0.08), in: RoundedRectangle(cornerRadius: CheinRadius.xs + Self.inset, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
    }
}

/// Press feedback of the album controls: `:active { transform: scale(x) }` with the lane spring on release.
struct L05AlbPress: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(configuration.isPressed ? CheinMotion.press : CheinMotion.pop, value: configuration.isPressed)
    }
}

struct L05AlbTap<Label: View>: View {
    var scale: CGFloat = 0.94
    var haptic: CheinHaptic = .selection
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L05AlbPress(scale: scale))
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// §mono: the flat badge disc — tone fill, a darker bottom lip (inset 0 -6px 0), drop shadow, heavy glyph.
struct L05AlbMono: View {
    let glyph: String
    let tone: Int
    var locked: Bool = false
    var glyphScale: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(CheinColor.primaryText)
                L05AlbTone(tone: tone)
                    .opacity(0.75)
                    .clipShape(Circle())
                L05AlbTone(tone: tone)
                    .clipShape(Circle())
                    .offset(y: -side * 6 / 87)
                Text(glyph)
                    .font(.chein(.title1, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .scaleEffect(glyphScale)
                    .accessibilityHidden(true)
            }
            .frame(width: side, height: side)
            .clipShape(Circle())
            .shadow(color: CheinColor.primaryText.opacity(0.4), radius: CheinRadius.xs - 1, y: CheinRadius.xs * 0.75)
            .grayscale(locked ? 1 : 0)
            .overlay {
                if locked {
                    Circle().fill(CheinColor.primaryText.opacity(0.5))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// MONO palette (#C2554B #3F7D5C #4E6BB0 #B08A2E): the lane tones, muted.
struct L05AlbTone: View {
    let tone: Int

    var body: some View {
        ZStack {
            L05Tone.color(tone).saturation(0.62)
            CheinColor.primaryText.opacity(0.22)
        }
    }
}

/// The words on the back of a coin: the coin keeps its size, so at the largest text they get smaller instead of running
/// over its edge.
struct L05AlbCoinText: View {
    let text: String
    var lines: Int = 1

    var body: some View {
        Text(text)
            .font(.chein(.body, weight: .heavy))
            .foregroundStyle(CheinColor.primaryText.opacity(0.8))
            .multilineTextAlignment(.center)
            .lineLimit(lines)
            .minimumScaleFactor(0.3)
    }
}

enum L05AlbRarity {
    /// b.col: city #64A8FF (blue), achievement #FFD60A (yellow), shop #FF9F0A (orange).
    static func color(_ badge: L05Badge) -> Color {
        badge.group.zh == L05Badges.city.zh ? CheinColor.accent : CheinColor.warning
    }

    /// The achievement yellow is the warning orange turned towards yellow.
    static func hue(_ badge: L05Badge) -> Angle {
        badge.group.zh == L05Badges.feat.zh ? .degrees(14) : .zero
    }
}

/// `.sk` skeleton bone with the 1.4 s shimmer sweep.
struct L05AlbBone: View {
    var radius: CGFloat = CheinRadius.s
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var sweep = false

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(CheinColor.surface.opacity(0.72))
            .overlay {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [CheinColor.surface.opacity(0), CheinColor.surface, CheinColor.surface.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width)
                    .offset(x: sweep ? geo.size.width : -geo.size.width)
                }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            }
            .onAppear {
                guard !reduce else { return }
                withAnimation(CheinMotion.glass.speed(0.3).repeatForever(autoreverses: false)) { sweep = true }
            }
            .accessibilityHidden(true)
    }
}

/// ui.skeleton('list'): five rows of a 112 × 70 thumb and two lines.
struct L05AlbSkeletonList: View {
    private var thumb: CGFloat { CheinSpace.rowHeight + CheinRadius.xs }

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(spacing: CheinRadius.s) {
                    L05AlbBone()
                        .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.s, height: thumb)
                    GeometryReader { geo in
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L05AlbBone().frame(width: geo.size.width * 0.8, height: CheinSpace.side)
                            L05AlbBone().frame(width: geo.size.width * 0.55, height: CheinRadius.s)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                    .frame(height: thumb)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .accessibilityHidden(true)
    }
}

/// ui.skeleton('cards'): three 180 pt cards.
struct L05AlbSkeletonCards: View {
    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<3, id: \.self) { _ in
                L05AlbBone()
                    .frame(height: CheinSpace.rowHeight * 3 - CheinRadius.s / 2)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityHidden(true)
    }
}

/// `.sheet h4`: 17 pt semibold, centred.
struct L05AlbSheetTitle: View {
    let copy: CheinCopy

    var body: some View {
        L05Text(copy: copy, style: .body, weight: .semibold, align: .center)
            .frame(maxWidth: .infinity)
            .padding(.top, CheinRadius.xs + CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.group-title`: 15 pt semibold, secondary ink, section-top spacing.
struct L05AlbGroupTitle: View {
    let copy: CheinCopy

    var body: some View {
        L05Text(copy: copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }
}

/// White pill with the `.btn.busy` spinner (a busy button keeps its label and ignores taps).
struct L05AlbPillButton: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var busy: Bool = false
    var enabled: Bool = true
    var haptic: CheinHaptic = .medium
    var compact: Bool = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy, enabled else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(compact ? .footnote : .body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinSpace.cta - CheinSpace.side : CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .opacity(enabled ? 1 : 0.4)
            .frame(minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
        .buttonStyle(L05PressStyle())
        .disabled(!enabled)
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }
}

/// Coin / medal turn that swaps the visible face mid-rotation (CSS `backface-visibility: hidden`).
struct L05AlbSpin: ViewModifier, Animatable {
    var angle: Double
    var back: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let turn = back ? angle + 180 : angle
        var rest = turn.truncatingRemainder(dividingBy: 360)
        if rest < 0 { rest += 360 }
        let facing = rest < 90 || rest > 270
        return content
            .rotation3DEffect(.degrees(turn), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .opacity(facing ? 1 : 0)
    }
}

/// The silver reverse of a medal / object coin (radial #e8e8e8 → #9a9a9a → #555 at 60% 30%).
struct L05AlbSilver: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.primaryText
                RadialGradient(
                    stops: [
                        .init(color: CheinColor.primaryFill.opacity(0.92), location: 0),
                        .init(color: CheinColor.primaryFill.opacity(0.6), location: 0.5),
                        .init(color: CheinColor.primaryFill.opacity(0.33), location: 1)
                    ],
                    center: UnitPoint(x: 0.6, y: 0.3),
                    startRadius: 0,
                    endRadius: max(geo.size.width, geo.size.height) * 0.75
                )
            }
        }
    }
}

/// Perforated stamp (§perf): white frame 7 pt wide with punched edges, photo inside, drop shadow 0 6 10 / .45.
/// `.§perf`: 7 pt white perforated frame round the stamp's own photo (`object-fit:cover`).
struct L05AlbPerf: View {
    /// Nil: a live stamp without a picture. It shows the kit's picture stand-in, never a sample photo.
    let picture: String?

    var body: some View {
        ZStack {
            CheinColor.primaryFill
            Group {
                if let picture {
                    L05JourneyPicture(path: picture)
                } else {
                    CheinPicturePlaceholder(.noAddress, fill: CheinColor.surface, ink: CheinColor.textSecondary)
                }
            }
            .clipped()
            .padding(CheinRadius.xs - 1)
        }
        // Pictures 27 (p3-stamp-album@live): the Canvas mask with `blendMode = .clear` drew the photos as rays from
        // the centre. The kit's punched edge, filled even-odd, as `CheinPaperStamp` masks its pictures.
        .mask(CheinPerforatedEdge(hole: 3.3, pitch: 10).fill(style: FillStyle(eoFill: true)))
        .shadow(color: CheinColor.primaryText.opacity(0.45), radius: CheinRadius.xs * 0.625, y: CheinRadius.xs * 0.75)
        .accessibilityHidden(true)
    }
}

/// The camera's view before a shot: `.§cam` paints `RJ.covers[3]` (city-camera.jpg) `center/cover`. Live: the plain dark
/// finder of 今日城市签 in the same frame, never a stock photo that looks like the player's own.
struct L05AlbStampArt: View {
    /// Nil: no photo to paint.
    static func picture(samples: Bool) -> String? { samples ? L05Pic.cover(3) : nil }

    var body: some View {
        if let picture = Self.picture(samples: CheinData.samplesAllowed) {
            CheinPicture(picture)
        } else {
            CheinCityStamp.ground
        }
    }
}
