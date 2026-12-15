import SwiftUI
import CheinDesign
import CheinAssets

// Shared pieces for post-detail and post-compose (prototype: pages/channel/threads.js P.thread + _shared.js CH.viewer).

/// A post picture from the prototype's own fixtures (`CH.postData(id).pics`, threads.js `imgs`, compose `PICS`).
@MainActor
struct L06PostPhoto: View {
    /// post.js `PICS` — the compose picker cycles through these.
    static let picks: [String] = ["fe-night.jpg", "shanghai-slice.jpg", "city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg", "heat-escape.jpg", "midlife-day.jpg", "home-bg.jpg", "club_apply_hero.jpg"]

    let path: String
    var mode: ContentMode = .fill

    init(path: String, mode: ContentMode = .fill) {
        self.path = path
        self.mode = mode
    }

    init(index: Int) {
        self.path = Self.picks[abs(index) % Self.picks.count]
    }

    var body: some View {
        CheinPicture(path, mode: mode)
    }

    /// threads.js `FACES`
    static let faces: [String] = ["member/memoji-1.webp", "member/memoji-2.webp", "member/memoji-3.webp", "avatar.jpg"]

    /// threads.js post `face`: mine → the player's avatar, seeded threads their own face, data posts `FACES[(i + 1) % 4]`.
    static func face(post id: String) -> String {
        switch id {
        case "p1": return "avatar.jpg"
        case "p2": return faces[2]
        case "hub1": return faces[1]
        case "th-b": return faces[1]
        case "th-c": return faces[2]
        case "th-e": return faces[0]
        default: return "member/logo.webp"
        }
    }

    /// threads.js `replyOf`: me → avatar, a person with an avatar → theirs, else `FACES[i % 4]`.
    static func replyFace(_ who: String, index: Int) -> String {
        if let own = L06People.picture(who) { return own }
        return faces[abs(index) % faces.count]
    }

    /// The pictures a post shows: base `img` plus the extra shots (post.js `CH.postData`, threads.js `T.seed`).
    static func pictures(post id: String, phase: String) -> [String] {
        if phase == "no-media" { return [] }
        switch id {
        case "p1": return ["fe-night.jpg"]
        case "p2": return ["shanghai-slice.jpg"]
        case "hub1": return ["channel/route_free_cover.jpg"]
        case "th-b": return ["city-camera.jpg"]
        case "th-e": return ["flavor-tour.jpg", "topic-template/covers/game-signature-dish.jpg", "topic-template/covers/topic-fe-tea.jpg"]
        default: return ["fe-night.jpg", "shanghai-slice.jpg", "topic-template/covers/topic-old-movie.jpg"]
        }
    }
}

/// Round post / reply avatar (threads.js `img.avatar`, 36 pt): the picture, or the person's letter disc.
@MainActor
struct L06PostFace: View {
    let id: String
    let path: String?

    var body: some View {
        if let path {
            CheinPicture(path)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill)
                .clipShape(Circle())
                .accessibilityLabel(Text(L06People.name(id).zh))
        } else {
            L06Avatar(id: id)
        }
    }
}

/// Threads text: `#topic` runs are tinted (threads.js hashify → .tg).
enum L06PostRich {
    static func text(_ raw: String) -> AttributedString {
        var out = AttributedString()
        var plain = ""
        var tag = ""
        var inTag = false
        let stops: Set<Character> = [" ", "\n", "#", "，", "。", "！", "？"]
        func flushPlain() {
            if !plain.isEmpty { out.append(AttributedString(plain)) }
            plain = ""
        }
        func flushTag() {
            if tag.count > 1 {
                var run = AttributedString(tag)
                run.foregroundColor = CheinColor.accent
                out.append(run)
            } else if !tag.isEmpty {
                out.append(AttributedString(tag))
            }
            tag = ""
        }
        for ch in raw {
            if inTag {
                if stops.contains(ch) {
                    flushTag()
                    inTag = false
                    if ch == "#" {
                        inTag = true
                        tag = "#"
                    } else {
                        plain.append(ch)
                    }
                } else {
                    tag.append(ch)
                }
            } else if ch == "#" {
                flushPlain()
                inTag = true
                tag = "#"
            } else {
                plain.append(ch)
            }
        }
        if inTag { flushTag() }
        flushPlain()
        return out
    }
}

/// Like / repost phases (threads.js th2-heart: 1 → .72 → 1.28 → 1).
enum L06PostBurstPhase: CaseIterable {
    case rest, pop, settle, fly

    var scale: CGFloat {
        switch self {
        case .rest: 0.2
        case .pop: 1.15
        case .settle: 0.94
        case .fly: 1.35
        }
    }

    var opacity: Double { self == .pop || self == .settle ? 1 : 0 }
    var lift: CGFloat { self == .fly ? -CheinRadius.card : 0 }
}

/// Double-tap heart that pops over a photo and floats away (threads.js .th2-burst).
@MainActor
struct L06PostHeartBurst: View {
    let trigger: Int

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.chein(.largeTitle))
            .scaleEffect(2.4)
            .foregroundStyle(CheinColor.textPrimary)
            .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinRadius.s, y: CheinRadius.xs / 2)
            .phaseAnimator(L06PostBurstPhase.allCases, trigger: trigger) { content, phase in
                content
                    .scaleEffect(phase.scale)
                    .opacity(phase.opacity)
                    .offset(y: phase.lift)
            } animation: { phase -> Animation? in
                switch phase {
                case .pop: return CheinMotion.pop
                case .settle: return CheinMotion.glass
                case .fly: return CheinMotion.sheet
                case .rest: return nil
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Heart pop on like (scale 1 → .72 → 1.28 → 1).
    @MainActor func l06PostHeartPop(_ trigger: Int) -> some View {
        phaseAnimator([CGFloat(1), 0.72, 1.28], trigger: trigger) { content, scale in
            content.scaleEffect(scale)
        } animation: { _ -> Animation? in CheinMotion.pop }
    }

    /// Repost spin (threads.js th2-spin: rotate(-180deg) scale(.7) → none).
    @MainActor func l06PostSpin(_ trigger: Int) -> some View {
        phaseAnimator([CGFloat(0), 1], trigger: trigger) { content, p in
            content
                .rotationEffect(.degrees(-180 * Double(p)))
                .scaleEffect(1 - 0.3 * p)
        } animation: { p -> Animation? in p > 0 ? CheinMotion.glass : CheinMotion.pop }
    }
}

/// Scroll offset reader for the Threads template (FAB ＋ shows after ~160pt).
struct L06PostOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

@MainActor
struct L06PostOffsetProbe: View {
    let space: String

    var body: some View {
        GeometryReader { geo in
            Color.clear.preference(key: L06PostOffsetKey.self, value: -geo.frame(in: .named(space)).minY)
        }
        .frame(height: 0)
    }
}

/// Floating glass ＋ (threads.js .th2-fab): springs in from scale .4 once the page scrolls.
@MainActor
struct L06PostFab: View {
    let shown: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
                .shadow(color: CheinColor.ground.opacity(0.4), radius: CheinRadius.m, y: CheinRadius.s)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .scaleEffect(shown ? 1 : 0.4)
        .offset(y: shown ? 0 : CheinSpace.sectionTop)
        .opacity(shown ? 1 : 0)
        .animation(CheinMotion.pop, value: shown)
        .allowsHitTesting(shown)
        .accessibilityLabel(Text(CheinCopy(zh: "发帖", en: "Post").text(lang)))
    }
}

/// Prototype `.state-box`: icon circle, bold title, grey detail, white primary pill (optional busy spinner), optional grey pill.
@MainActor
struct L06PostStateBox: View {
    let icon: String?
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?
    var secondaryTitle: CheinCopy?
    var secondary: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            if let icon {
                Image(systemName: icon)
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                    .background(CheinColor.surface, in: Circle())
            }
            L06Label(title, style: .title3, weight: .bold, alignment: .center)
            if let detail {
                L06Label(detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    ZStack {
                        if busy {
                            ProgressView().tint(CheinColor.primaryText)
                        } else {
                            Text(actionTitle.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .disabled(busy)
                .padding(.top, CheinRadius.xs)
            }
            if let secondaryTitle, let secondary {
                Button(action: secondary) {
                    Text(secondaryTitle.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
        .padding(.top, CheinSpace.sectionTop)
    }
}

/// Pulsing skeleton block.
@MainActor
struct L06PostShimmer: View {
    var height: CGFloat
    var widthRatio: CGFloat = 1
    var radius: CGFloat = CheinRadius.s

    var body: some View {
        GeometryReader { geo in
            CheinRadius.continuous(radius)
                .fill(CheinColor.surface)
                .frame(width: geo.size.width * widthRatio, height: height)
        }
        .frame(height: height)
        .phaseAnimator([1.0, 0.55]) { content, value in
            content.opacity(value)
        } animation: { _ -> Animation? in CheinMotion.sheet.delay(0.35) }
        .accessibilityHidden(true)
    }
}

/// Wrapping row for topic chips (post.js topic sheet: `.chips{flex-wrap:wrap}`).
struct L06PostFlow: Layout {
    var spacing: CGFloat = CheinRadius.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        var widest: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > limit {
                x = 0
                y += row + spacing
                row = 0
            }
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}

/// Full-screen photo viewer (_shared.js CH.viewer): black stage, close · n / N · more, paged swipe,
/// pinch / double-tap zoom, drag down to dismiss, 保存图片 / 转发 pills. A tap on the photo closes it.
@MainActor
struct L06PostViewer: View {
    let count: Int
    @Binding var index: Int
    let close: () -> Void
    let forward: () -> Void
    let more: () -> Void
    /// The pictures being viewed, in order (falls back to the compose picks).
    var paths: [String] = []
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @State private var shown = false
    @State private var dragX: CGFloat = 0
    @State private var dragY: CGFloat = 0
    @State private var zoom: CGFloat = 1
    @State private var pinch: CGFloat = 1
    @State private var pan: CGSize = .zero

    private var total: Int { max(count, 1) }

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let height = max(geo.size.height, 1)
            let fade = 1 - min(1, abs(dragY) / (height * 0.5))
            ZStack {
                CheinColor.settingsGround
                    .opacity(shown ? fade : 0)
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    HStack {
                        CheinGlassClose { dismiss() }
                        Spacer()
                        Text("\(index + 1) / \(total)")
                            .font(.chein(.footnote))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textSecondary)
                            .contentTransition(.numericText())
                            .animation(CheinMotion.glass, value: index)
                        Spacer()
                        L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { more() }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .opacity(fade)
                    pager(width: width, height: height)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    HStack(spacing: CheinRadius.s) {
                        pill("arrow.down.to.line", CheinCopy(zh: "保存图片", en: "Save image")) {
                            session.toast("已保存到相册", "Saved to Photos")
                        }
                        pill("square.and.arrow.up", CheinCopy(zh: "转发", en: "Repost")) {
                            dismiss()
                            forward()
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                    .opacity(fade)
                }
                .opacity(shown ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(CheinMotion.push) { shown = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
    }

    private func pager(width: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<total, id: \.self) { i in
                Group {
                    if i < paths.count {
                        L06PostPhoto(path: paths[i], mode: .fit)
                    } else {
                        L06PostPhoto(index: i)
                    }
                }
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    .scaleEffect(i == index ? zoom * pinch : 1)
                    .offset(i == index ? pan : .zero)
                    .scaleEffect(shown ? 1 : 0.9)
                    .frame(width: width)
            }
        }
        .frame(width: width, alignment: .leading)
        .offset(x: -CGFloat(index) * width + dragX, y: dragY)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: CheinRadius.xs)
                .onChanged { value in
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        if zoom > 1 {
                            pan = value.translation
                        } else if abs(value.translation.width) > abs(value.translation.height) {
                            dragX = value.translation.width
                            dragY = 0
                        } else {
                            dragY = value.translation.height
                            dragX = 0
                        }
                    }
                }
                .onEnded { value in
                    if zoom > 1 { return }
                    if dragY != 0 {
                        if abs(value.predictedEndTranslation.height) > height * 0.25 {
                            dismiss()
                        } else {
                            withAnimation(CheinMotion.swipeBackCancel) { dragY = 0 }
                        }
                        return
                    }
                    var next = index
                    if value.predictedEndTranslation.width < -width / 2 {
                        next = min(total - 1, index + 1)
                    } else if value.predictedEndTranslation.width > width / 2 {
                        next = max(0, index - 1)
                    }
                    if next != index { session.bump(.selection) }
                    withAnimation(CheinMotion.swipeBackFinish) {
                        index = next
                        dragX = 0
                    }
                }
        )
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in pinch = value.magnification }
                .onEnded { value in
                    let next = min(3, max(1, zoom * value.magnification))
                    withAnimation(CheinMotion.pop) {
                        zoom = next
                        pinch = 1
                        if next == 1 { pan = .zero }
                    }
                }
        )
        .onTapGesture(count: 2) {
            withAnimation(CheinMotion.pop) {
                zoom = zoom > 1 ? 1 : 2
                pan = .zero
            }
            session.bump(.light)
        }
        .onTapGesture { dismiss() }
    }

    private func pill(_ icon: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: icon)
                Text(title.text(lang))
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
    }

    private func dismiss() {
        session.bump(.light)
        withAnimation(CheinMotion.sheet) {
            shown = false
            dragY = 0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            close()
        }
    }
}
