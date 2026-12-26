import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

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
        if let url = Self.remoteURL(path) {
            // A live post's photo from the server; the frame keeps its size while it loads or when it fails.
            CheinRemotePicture(url: url, mode: mode, fill: CheinPaper.well, ink: CheinPaper.ink2)
        } else {
            CheinPicture(path, mode: mode)
        }
    }

    /// Only an absolute https picture with a host is loaded from the network; every other path is a bundled picture.
    nonisolated static func remoteURL(_ raw: String) -> URL? {
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.lowercased().hasPrefix("https://"), let url = URL(string: text),
              let host = url.host, !host.isEmpty else { return nil }
        return url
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

enum L06PostMetric {
    /// `.th2-post` bottom padding (10 pt) under a reply that has no action line.
    static let replyBottom: CGFloat = CheinRadius.xs + CheinRadius.xs / 4
}

/// Round post / reply avatar (threads.js `img.avatar`, 36 pt): the picture, or the person's letter disc.
@MainActor
struct L06PostFace: View {
    let id: String
    let path: String?
    /// A live person (`u42`) without a picture: the first letter of this name, in the member-id colour of 消息 and
    /// the chat (`L06Lists.personColor`), not the first letter of the id.
    var name: CheinCopy? = nil
    @Environment(\.cheinLang) private var lang

    /// The member id of a live person's id (`u42` → 42).
    static func member(_ id: String) -> Int? {
        guard id.hasPrefix("u"), let value = Int(id.dropFirst()), value > 0 else { return nil }
        return value
    }

    var body: some View {
        if let path {
            CheinPicture(path)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinPaper.card)
                .clipShape(Circle())
                // QA-561: the face is one spoken element, also as the only content of a button.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text((name ?? L06People.name(id)).text(lang)))
        } else if let member = Self.member(id) {
            let shown = name?.text(lang).trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            ZStack {
                Circle().fill(L06Lists.personColor(memberID: member))
                Text(verbatim: shown.isEmpty ? "?" : String(shown.prefix(1)).uppercased())
                    .font(.chein(.body, weight: .bold))
                    // The circle keeps its size, so its letter stops growing before the edge.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(shown))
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

/// Prototype `.state-box`, drawn by the lane's one `L06StateBox` (tile + rings, title, detail, one capsule).
@MainActor
struct L06PostStateBox: View {
    let icon: String?
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?

    var body: some View {
        L06StateBox(icon: icon, title: title, detail: detail, actionTitle: actionTitle, busy: busy, action: action)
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

/// The viewer's zoom arithmetic: the photo is scaled about its own centre, then moved by `pan`. `stage` is the area the
/// pager is shown in (the screen less the viewer's top row and pills).
enum L06ViewerZoom {
    /// The stage's coordinate space: a double tap's point is read in it.
    static let space: String = "l06-viewer-stage"

    /// The photo's size on its page: 3:4, fitted into the stage.
    static func photoSize(stage: CGSize) -> CGSize {
        let w = max(stage.width, 1)
        let h = max(stage.height, 1)
        let fitted = min(w, h * 3 / 4)
        return CGSize(width: fitted, height: fitted * 4 / 3)
    }

    /// The move that keeps the tapped point (in the stage's space; the photo sits in its centre) under the finger at
    /// `zoom`, held within the photo's edges.
    static func pan(toward point: CGPoint, zoom: CGFloat, stage: CGSize) -> CGSize {
        let dx: CGFloat = (stage.width / 2 - point.x) * (zoom - 1)
        let dy: CGFloat = (stage.height / 2 - point.y) * (zoom - 1)
        return clamp(CGSize(width: dx, height: dy), zoom: zoom, stage: stage)
    }

    /// A move at `zoom` stays within the scaled photo: one can pan to its edges, never past them into black.
    static func clamp(_ pan: CGSize, zoom: CGFloat, stage: CGSize) -> CGSize {
        guard zoom > 1 else { return .zero }
        let photo = photoSize(stage: stage)
        let maxX: CGFloat = max(0, (photo.width * zoom - stage.width) / 2)
        let maxY: CGFloat = max(0, (photo.height * zoom - stage.height) / 2)
        return CGSize(width: min(maxX, max(-maxX, pan.width)), height: min(maxY, max(-maxY, pan.height)))
    }
}

/// Full-screen photo viewer (_shared.js CH.viewer): black stage, close · n / N · more, paged swipe,
/// pinch / double-tap zoom, drag down to dismiss, 保存图片 / 转发 pills. A tap on the photo closes it.
@MainActor
struct L06PostViewer: View {
    let count: Int
    @Binding var index: Int
    let close: () -> Void
    /// 转发; nil draws no pill (a live post with nothing to share).
    let forward: (() -> Void)?
    /// The ⋯ items, shown by the viewer on its own cover.
    let more: () -> [L06MenuItem]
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
    /// Where the zoomed photo rests between drags: a new drag moves on from here, not from the centre.
    @State private var panBase: CGSize = .zero
    /// The area the pager is shown in, measured: the zoom's edges and the tapped point follow it.
    @State private var stage: CGSize = .zero
    @State private var menu: L06Menu?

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
                        if more().isEmpty {
                            // One's own photo has nothing to report: the counter keeps its place.
                            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        } else {
                            L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                                menu = L06Menu(title: nil, items: more())
                                session.bump(.medium)
                            }
                            .cheinMenuSource()
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .opacity(fade)
                    pager(width: width, height: height)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .coordinateSpace(.named(L06ViewerZoom.space))
                        .background {
                            GeometryReader { area in
                                Color.clear
                                    .onAppear { stage = area.size }
                                    .onChange(of: area.size) { _, size in stage = size }
                            }
                        }
                    // No pill left (live, nothing to share): no row, no gap.
                    if CheinData.samplesAllowed || forward != nil {
                        HStack(spacing: CheinRadius.s) {
                            // The save pill only toasts; live sessions keep 转发 alone.
                            if CheinData.samplesAllowed {
                                pill("arrow.down.to.line", CheinCopy(zh: "保存图片", en: "Save image")) {
                                    session.toast("已保存到相册", "Saved to Photos")
                                }
                            }
                            if let forward {
                                pill("square.and.arrow.up", CheinCopy(zh: "转发", en: "Repost")) {
                                    dismiss()
                                    forward()
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side)
                        .opacity(fade)
                    }
                }
                .opacity(shown ? 1 : 0)
            }
        }
        .overlay { L06Popups(menu: $menu, dialog: .constant(nil)) }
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
                            pan = L06ViewerZoom.clamp(CGSize(width: panBase.width + value.translation.width,
                                                             height: panBase.height + value.translation.height),
                                                      zoom: zoom, stage: stageSize(width))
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
                    if zoom > 1 {
                        panBase = pan
                        return
                    }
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
                        pan = next == 1 ? .zero : L06ViewerZoom.clamp(pan, zoom: next, stage: stageSize(width))
                        panBase = pan
                    }
                }
        )
        // As in Photos: a double tap zooms in on the point tapped and a second one zooms back out.
        .onTapGesture(count: 2, coordinateSpace: .named(L06ViewerZoom.space)) { location in
            let next: CGFloat = zoom > 1 ? 1 : 2
            let toward: CGPoint = location
            withAnimation(CheinMotion.pop) {
                zoom = next
                pan = next == 1 ? .zero : L06ViewerZoom.pan(toward: toward, zoom: next, stage: stageSize(width))
                panBase = pan
            }
            session.bump(.light)
        }
        .onTapGesture { dismiss() }
    }

    /// The measured stage, or the whole width and height before the first measure.
    private func stageSize(_ width: CGFloat) -> CGSize {
        stage.width > 0 && stage.height > 0 ? stage : CGSize(width: width, height: width * 4 / 3)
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
