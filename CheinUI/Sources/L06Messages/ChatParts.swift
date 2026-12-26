import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import CheinDesign
import CheinAssets

// proto.css dark chat surfaces and discord.js role colours.
enum L06ChatInk {
    static let raised = CheinColor.raised
    static let secondary = Color(white: 199 / 255)
    static let muted = Color(white: 168 / 255)
    static let mention = Color(red: 156 / 255, green: 200 / 255, blue: 1)
}

/// Shared pieces of the chat engine (proto/pages/channel/_shared.js from l.501 + discord.js chat CSS):
/// typing dots, voice bars, the hold-to-talk recorder card, skeletons, centred state boxes, photo tiles,
/// the full-screen image viewer, the long-press wrapper and mention styling.
enum L06ChatSpace {
    static let name = "l06chat"
}

/// What the long-press lift menu is showing: the bubble id and where it sat on screen.
struct L06ChatLift: Equatable {
    let id: String
    let rect: CGRect
}

/// Three bouncing dots — prototype `channel-dot` keyframes (1.2 s cycle, 0.15 s stagger, 5 pt lift).
struct L06ChatDots: View {
    var tint: Color = CheinColor.textTertiary
    var size: CGFloat = 7
    /// PERF-1224: the bounce pauses while the dots are off screen (chat scrolled away or covered).
    @State private var onScreen = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !onScreen)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: size * 0.6) {
                ForEach(0..<3, id: \.self) { index in
                    let phase = L06ChatDots.lift(time, delay: Double(index) * 0.15)
                    Circle()
                        .fill(tint)
                        .frame(width: size, height: size)
                        .offset(y: -5 * phase)
                        .opacity(0.5 + 0.5 * phase)
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear { onScreen = true }
        .onDisappear { onScreen = false }
    }

    static func lift(_ time: TimeInterval, delay: Double) -> Double {
        let cycle = 1.2
        let shifted = (time - delay).truncatingRemainder(dividingBy: cycle)
        let progress = (shifted < 0 ? shifted + cycle : shifted) / cycle
        if progress < 0.3 { return progress / 0.3 }
        if progress < 0.6 { return 1 - (progress - 0.3) / 0.3 }
        return 0
    }
}

/// Voice-message bars; they bounce while the message plays (prototype `.channel-voice.playing .bars i`).
struct L06ChatBars: View {
    var tint: Color
    var playing: Bool
    static let heights: [CGFloat] = [6, 12, 9, 15, 7, 11, 5]

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !playing)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2) {
                ForEach(Array(L06ChatBars.heights.enumerated()), id: \.offset) { index, height in
                    let wave = playing ? 0.45 + 0.55 * abs(sin(time * 5 + Double(index) * 0.8)) : 1
                    Capsule()
                        .fill(tint)
                        .frame(width: 3, height: max(3, height * CGFloat(wave)))
                }
            }
            .frame(height: 16)
        }
        .accessibilityHidden(true)
    }
}

/// Hold-to-talk recorder card (prototype `.channel-rec`): green wave, running timer, swipe-up-to-cancel hint.
struct L06ChatRecorder: View {
    let start: Date
    let cancel: Bool

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            TimelineView(.animation) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                HStack(spacing: 3) {
                    ForEach(0..<9, id: \.self) { index in
                        let level = 0.3 + 0.7 * abs(sin(time * 6 + Double(index) * 0.7))
                        Capsule()
                            .fill(cancel ? CheinColor.destructive : CheinColor.success)
                            .frame(width: 4, height: 40 * CGFloat(level))
                    }
                }
                .frame(height: 40)
            }
            TimelineView(.periodic(from: start, by: 0.2)) { context in
                let seconds = max(0, Int(context.date.timeIntervalSince(start)))
                Text("\(seconds / 60):" + String(format: "%02d", seconds % 60))
                    .font(.chein(.title2, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
            }
            L06Label(
                cancel ? CheinCopy(zh: "松开手指，取消发送", en: "Lift your finger to cancel sending") : CheinCopy(zh: "上滑取消发送", en: "Swipe up to cancel sending"),
                style: .footnote,
                color: cancel ? CheinColor.destructive : CheinColor.textSecondary,
                alignment: .center
            )
        }
        .padding(CheinSpace.side)
        .frame(width: CheinSpace.rowHeight * 3)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .overlay(CheinRadius.continuous(CheinRadius.l).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
        .animation(CheinMotion.glass, value: cancel)
    }
}

/// Loading skeleton: alternating bubbles (im-chat) or Discord avatar + two lines (channel-chat), with a soft pulse.
struct L06ChatSkeleton: View {
    var discord = false
    @Environment(\.cheinLang) private var lang
    static let shares: [CGFloat] = [0.7, 0.52, 0.8, 0.44]

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width - CheinSpace.side * 2)
            TimelineView(.animation) { context in
                let pulse = 0.6 + 0.4 * (sin(context.date.timeIntervalSinceReferenceDate * 4.5) + 1) / 2
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ForEach(Array(L06ChatSkeleton.shares.enumerated()), id: \.offset) { index, share in
                        if discord {
                            discordRow(width: width, share: share)
                        } else {
                            bubbleRow(index: index, width: width, share: share)
                        }
                    }
                }
                .opacity(pulse)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
            }
        }
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    private func bubbleRow(index: Int, width: CGFloat, share: CGFloat) -> some View {
        let mine = index % 2 == 1
        return HStack(alignment: .top, spacing: CheinRadius.xs) {
            if mine { Spacer(minLength: 0) }
            if !mine {
                Circle().fill(CheinColor.surface).frame(width: 34, height: 34)
            }
            CheinRadius.continuous(CheinRadius.m)
                .fill(CheinColor.surface)
                .frame(width: width * share, height: index == 2 ? 120 : 40)
            if !mine { Spacer(minLength: 0) }
        }
    }

    private func discordRow(width: CGFloat, share: CGFloat) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Circle().fill(CheinColor.surface).frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Capsule().fill(CheinColor.surface).frame(width: width * 0.3, height: 14)
                Capsule().fill(CheinColor.surface).frame(width: width * share, height: 16)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Centred state box (proto.js `stateBox`): icon in a circle, bold title, grey detail, white pill action.
struct L06ChatStateBox: View {
    let icon: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?

    var body: some View {
        L06StateBox(icon: icon, title: title, detail: detail, actionTitle: actionTitle, busy: busy, action: action)
    }
}

/// The chat's header in the system bar of a pushed page: the title beside the back button, the buttons at the end. They
/// bring their own round glass, so the bar adds none.
struct L06ChatBar<Title: View, Trailing: View>: ViewModifier {
    let on: Bool
    @ViewBuilder let title: () -> Title
    @ViewBuilder let trailing: () -> Trailing

    func body(content: Content) -> some View {
        content
            .l06TitleMode(large: false)
            .toolbar {
                if on {
                    ToolbarItem(placement: .l06Lead) { title() }.l06OwnGlass()
                    ToolbarItem(placement: .l06Trail) { trailing() }.l06OwnGlass()
                }
            }
    }
}

/// A title in the system bar. The bar offers a leading item a narrow width first, and a text that can be cut takes it;
/// this one answers with the title's own width, never more than `limit`, so a long name ends in … before the buttons.
struct L06ChatBarLine: Layout {
    let limit: CGFloat

    /// What is left beside the back button and the page's own round buttons (44 pt, 6 pt apart).
    static func limit(page: CGFloat, buttons: Int) -> CGFloat {
        let back: CGFloat = 78, edge: CGFloat = 20, gap: CGFloat = 10
        let round = CGFloat(buttons) * CheinHit.minimum + CGFloat(max(0, buttons - 1)) * 6
        // Before the page is measured: the narrowest iPhone.
        return max(CheinHit.minimum, (page > 0 ? page : 375) - back - round - edge - gap)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let title = subviews.first else { return .zero }
        let own = title.sizeThatFits(.unspecified)
        if own.width <= limit { return own }
        return CGSize(width: limit, height: title.sizeThatFits(ProposedViewSize(width: limit, height: nil)).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

extension ToolbarContent {
    /// iOS 26 would wrap the item in one more glass capsule.
    @ToolbarContentBuilder
    func l06OwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

/// A chat photo — the prototype's own picture for each bubble (`m.src`), route card (`topic.img`) or picker slot.
struct L06ChatPhoto: View {
    /// `CH.acts.sendPhoto` / `chanPhotos` picker order.
    static let picks: [String] = ["fe-night.jpg", "shanghai-slice.jpg", "city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg", "heat-escape.jpg"]
    /// `P.data.topics[].img`
    static let topicCovers: [String: String] = [
        "t1": "flavor-tour.jpg", "t2": "shanghai-slice.jpg", "t3": "heat-escape.jpg",
        "t4": "treasure-hunter.jpg", "t5": "midlife-day.jpg", "t6": "city-camera.jpg"
    ]

    let path: String
    var mode: ContentMode = .fill

    init(path: String, mode: ContentMode = .fill) {
        self.path = path
        self.mode = mode
    }

    init(seed: Int) {
        self.path = Self.picks[abs(seed) % Self.picks.count]
    }

    init(bubble: L06Bubble) {
        self.path = Self.path(for: bubble)
    }

    @ViewBuilder
    var body: some View {
        if U3ChatLive.isLivePath(path) {
            U3ChatLivePhoto(path: path, mode: mode)
        } else {
            CheinPicture(path, mode: mode)
        }
    }

    func thumbnail(width: CGFloat, maxHeight: CGFloat) -> some View {
        var aspect: CGFloat = 8 / 5
        #if canImport(UIKit)
        if let size = CheinAssets.pixelSize(path) {
            aspect = size.width / size.height
        }
        #endif
        let height = min(width / aspect, maxHeight)
        return frame(width: height * aspect, height: height)
    }

    static func path(for bubble: L06Bubble) -> String {
        if let src = bubble.src { return src }
        if bubble.kind == .route, let topic = bubble.topicID, let cover = topicCovers[topic] { return cover }
        return picks[abs(seed(bubble.id)) % picks.count]
    }

    static func cover(topic id: String) -> String {
        topicCovers[id] ?? picks[abs(seed(id)) % picks.count]
    }

    static func seed(_ id: String) -> Int {
        id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
    }
}

/// The cover on a live route card. While it loads, or when it can't be read, the well keeps the card's height, so the
/// conversation does not jump.
struct L06ChatRouteCover: View {
    let url: URL

    var body: some View {
        CheinRemotePicture(url: url) { _ in
            CheinColor.raised.overlay {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

/// Small round avatar at any size (Discord rows use 40 pt, reply lines 16 pt, the roster 38 pt).
struct L06ChatFace: View {
    let id: String
    var size: CGFloat = 40
    /// Someone in a real conversation: the server's picture, or the first letter of the server's name.
    var live = false

    private var tint: Color {
        if live {
            // A member ("u42") has the colour of their id everywhere; others keep the seed of their key.
            if id.hasPrefix("u"), let member = Int(id.dropFirst()), member > 0 { return L06Lists.personColor(memberID: member) }
            return L06Lists.groupColors[L06ChatPhoto.seed(id) % L06Lists.groupColors.count]
        }
        return switch id {
        case "host": L06Lists.groupColors[3]
        case "lin": L06Lists.groupColors[0]
        default: L06People.color(id)
        }
    }

    var body: some View {
        ZStack {
            Circle().fill(tint)
            if live, let url = U3ChatLiveNames.picture(id) {
                CheinRemotePicture(url: url) { _ in letter }
                .frame(width: size, height: size)
                .clipShape(Circle())
            } else if !live, let path = L06People.picture(id) {
                CheinPicture(path).clipShape(Circle())
            } else {
                letter
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var letter: some View {
        Text(live ? String(U3ChatLiveNames.display(id).zh.prefix(1)) : L06People.letter(id))
            .font(.chein(size >= 40 ? .subhead : .footnote, weight: .bold))
            // The circle keeps its size, so its letter stops growing before the edge.
            .dynamicTypeSize(...(size < 24 ? DynamicTypeSize.large : .xxxLarge))
            .foregroundStyle(CheinColor.textPrimary)
    }
}

/// Full-screen black image viewer (prototype `CH.viewer`): swipe between the chat's photos, counter, more menu,
/// 保存图片 / 转发 at the foot, tap the photo or ✕ to close. Fades in, photos settle from 0.9×.
struct L06ChatViewer: View {
    let paths: [String]
    let onClose: () -> Void
    /// nil: the page has no such action, and the viewer shows no button for it.
    let onSave: (() -> Void)?
    let onForward: (() -> Void)?
    let onMore: (() -> Void)?
    @State private var index: Int?
    @State private var shown = false
    @State private var closing = false
    @Environment(\.cheinLang) private var lang

    /// In a `.fullScreenCover` the system moves the viewer in and out: no fade of its own.
    private let cover: Bool

    init(paths: [String], start: Int, cover: Bool = false, onClose: @escaping () -> Void, onSave: (() -> Void)?,
         onForward: (() -> Void)?, onMore: (() -> Void)?) {
        self.paths = paths
        self.cover = cover
        self.onClose = onClose
        self.onSave = onSave
        self.onForward = onForward
        self.onMore = onMore
        _index = State(initialValue: start)
        _shown = State(initialValue: cover)
    }

    var body: some View {
        ZStack {
            CheinColor.settingsGround.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    CheinGlassClose { close(then: nil) }
                    Spacer()
                    Text("\((index ?? 0) + 1) / \(paths.count)")
                        .font(.chein(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                    if let onMore {
                        Button(action: onMore) {
                            Image(systemName: "ellipsis")
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(L06PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
                        .cheinMenuSource()
                    } else {
                        Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 0) {
                        ForEach(Array(paths.enumerated()), id: \.offset) { offset, path in
                            L06ChatPhoto(path: path, mode: .fit)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .padding(.horizontal, CheinSpace.side)
                                .scaleEffect(shown ? 1 : 0.9)
                                .containerRelativeFrame(.horizontal)
                                .id(offset)
                                .onTapGesture { close(then: nil) }
                                .accessibilityLabel(Text(CheinCopy(zh: "图片 \(offset + 1)", en: "Photo \(offset + 1)").text(lang)))
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $index)
                .frame(maxHeight: .infinity)
                HStack(spacing: CheinRadius.s) {
                    if let onSave {
                        footButton(CheinCopy(zh: "保存图片", en: "Save image"), icon: "square.and.arrow.down", action: onSave)
                    }
                    if let onForward {
                        footButton(CheinCopy(zh: "转发", en: "Repost"), icon: "arrowshape.turn.up.right") { close(then: onForward) }
                    }
                }
                .padding(.vertical, CheinSpace.side)
            }
        }
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(CheinMotion.glass) { shown = true } }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
    }

    private func footButton(_ title: CheinCopy, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: icon)
                    .font(.chein(.subhead, weight: .semibold))
                L06Label(title, style: .subhead, weight: .semibold)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L06PressStyle())
    }

    private func close(then follow: (() -> Void)?) {
        guard !closing else { return }
        closing = true
        if cover {
            onClose()
            if let follow {
                // The cover goes first; what follows is presented after it.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(450))
                    follow()
                }
            }
            return
        }
        withAnimation(CheinMotion.glass) { shown = false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            onClose()
            if let follow {
                try? await Task.sleep(for: .milliseconds(20))
                follow()
            }
        }
    }
}

/// In a room text row the name opens a profile; only the message is lifted.
struct L06ChatTextBounds: PreferenceKey {
    enum Part { case heading, body }
    static var defaultValue: [Part: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [Part: Anchor<CGRect>], nextValue: () -> [Part: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

#if canImport(UIKit)
/// Native press recognizers fail when the enclosing scroll view starts panning.
private struct L06ChatTouch: UIViewRepresentable {
    let heading: CGRect?
    @Binding var pressing: Bool
    let onTap: () -> Void
    let onHold: () -> Void

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        let hold = UILongPressGestureRecognizer(target: view, action: #selector(Surface.hold(_:)))
        hold.minimumPressDuration = 0.48
        hold.allowableMovement = CheinRadius.xs
        let tap = UITapGestureRecognizer(target: view, action: #selector(Surface.tap))
        tap.require(toFail: hold)
        view.addGestureRecognizer(hold)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: Surface, context: Context) {
        view.input = self
    }

    final class Surface: UIView {
        var input: L06ChatTouch?

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            bounds.contains(point) && input?.heading?.contains(point) != true
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { input?.pressing = true }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { input?.pressing = false }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { input?.pressing = false }

        @objc func tap() { input?.onTap() }
        @objc func hold(_ gesture: UILongPressGestureRecognizer) {
            if gesture.state == .began { input?.onHold() }
        }
    }
}
#endif

private struct L06ChatHitArea: Shape {
    let heading: CGRect?

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if let heading, rect.intersects(heading) {
            path.addRect(rect.intersection(heading))
        }
        return path
    }
}

/// Bubble press wrapper: shrinks while pressed, taps through, and after 0.48 s reports a long press with the
/// bubble's frame in the chat coordinate space so the lift menu can grow from the bubble itself.
struct L06ChatPress<Content: View>: View {
    var flash = false
    let label: CheinCopy
    let textOnly: Bool
    let roomText: Bool
    let alignment: Alignment
    let onTap: () -> Void
    let onHold: (CGRect) -> Void
    /// A real message: these actions in the system `.contextMenu`, with the message itself as its preview. `nil`
    /// keeps the drawn lift menu (`onHold`).
    var menu: [L06ChatMenuItem]? = nil
    var act: (String) -> Void = { _ in }
    @ViewBuilder var content: () -> Content
    #if canImport(UIKit)
    @State private var pressing = false
    #else
    @GestureState private var pressing = false
    #endif
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let menu {
            systemMenu(menu)
        } else {
            liftPress
        }
    }

    /// The system long press: a tap still opens what the message names (a card, a picture); the hold lifts the message
    /// and lists its actions. The name of a room message stays its own button.
    private func systemMenu(_ items: [L06ChatMenuItem]) -> some View {
        content()
            .brightness(flash ? 0.1 : 0)
            .animation(CheinMotion.pop, value: flash)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: alignment)
            .contentShape(Rectangle())
            // A text has nothing to open: the tap is off and only the buttons inside (the room name) answer.
            // A button inside always wins over this tap, so the name keeps opening the profile.
            .gesture(TapGesture().onEnded { onTap() }, including: textOnly ? .subviews : .all)
            .contextMenu {
                ForEach(items) { item in
                    Button(role: item.destructive ? .destructive : nil) { act(item.id) } label: {
                        Label(item.title.text(lang), systemImage: item.icon)
                    }
                }
            } preview: {
                // Drawn apart from the page: it gets the player's language as the app's other previews do.
                content()
                    .environment(\.cheinLang, lang)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(label.text(lang)))
            .accessibilityAddTraits(textOnly ? [] : .isButton)
            .accessibilityAction { if !textOnly { onTap() } }
            .accessibilityActions {
                ForEach(items) { item in
                    Button(item.title.text(lang)) { act(item.id) }
                }
            }
    }

    private var liftPress: some View {
        content()
            .scaleEffect(pressing || flash ? 0.96 : 1)
            .brightness(flash ? 0.1 : 0)
            .animation(CheinMotion.press, value: pressing)
            .animation(CheinMotion.pop, value: flash)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: alignment)
            .overlayPreferenceValue(L06ChatTextBounds.self) { anchors in
                GeometryReader { proxy in
                    let heading = anchors[.heading].map { proxy[$0] }
                    let lift = {
                        let frame = proxy.frame(in: .named(L06ChatSpace.name))
                        let body = anchors[.body].map { proxy[$0] }
                        onHold(body?.offsetBy(dx: frame.minX, dy: frame.minY) ?? frame)
                    }
                    #if canImport(UIKit)
                    if roomText {
                        // Keep the name tappable and let scrolling cancel the message press.
                        Color.clear
                            .contentShape(L06ChatHitArea(heading: heading), eoFill: true)
                            .onLongPressGesture(
                                minimumDuration: 0.48, maximumDistance: CheinRadius.xs,
                                perform: lift, onPressingChanged: { pressing = $0 }
                            )
                    } else {
                        L06ChatTouch(heading: heading, pressing: $pressing, onTap: onTap, onHold: lift)
                    }
                    #else
                    Color.clear
                        .contentShape(L06ChatHitArea(heading: heading), eoFill: true)
                        .gesture(
                            LongPressGesture(minimumDuration: 0.48, maximumDistance: CheinRadius.xs)
                                .updating($pressing) { down, state, _ in state = down }
                                .exclusively(before: TapGesture())
                                .onEnded { gesture in
                                    switch gesture {
                                    case .first: lift()
                                    case .second: onTap()
                                    }
                                }
                        )
                    #endif
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(label.text(lang)))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                // A plain text tap has no action. VoiceOver activation opens its menu.
                if textOnly { onHold(.zero) } else { onTap() }
            }
            .accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) { onHold(.zero) }
    }
}

/// Send arrow press: springs down to 0.85× (prototype `.channel-sendbtn:active`).
struct L06ChatSendStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

enum L06ChatText {
    /// `@name` runs become tinted mention chips (prototype `fmtMention` / `.mention`).
    static func mentions(_ text: String, ink: Color, mention: Color, fill: Color) -> AttributedString {
        var result = AttributedString()
        var plain = ""
        var tag = ""
        for character in text {
            if !tag.isEmpty {
                if character == "@" || character.isWhitespace {
                    if tag.count > 1 {
                        result += styled(tag, color: mention, fill: fill)
                    } else {
                        plain = tag
                    }
                    tag = ""
                } else {
                    tag.append(character)
                    continue
                }
            }
            if character == "@" {
                if !plain.isEmpty {
                    result += styled(plain, color: ink, fill: nil)
                    plain = ""
                }
                tag = "@"
            } else {
                plain.append(character)
            }
        }
        if tag.count > 1 {
            if !plain.isEmpty {
                result += styled(plain, color: ink, fill: nil)
                plain = ""
            }
            result += styled(tag, color: mention, fill: fill)
        } else {
            plain += tag
        }
        if !plain.isEmpty { result += styled(plain, color: ink, fill: nil) }
        return result
    }

    private static func styled(_ value: String, color: Color, fill: Color?) -> AttributedString {
        var piece = AttributedString(value)
        piece.foregroundColor = color
        if let fill { piece.backgroundColor = fill }
        return piece
    }
}

/// One row of the long-press lift menu.
struct L06ChatMenuItem: Identifiable {
    let id: String
    let title: CheinCopy
    let icon: String
    var destructive = false
}

/// Reaction emoji press: pops up to 1.3× (prototype `.channel-ctx .reacts button:active`).
struct L06ChatReactStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 1.3 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

/// The curved line that links a Discord reply to the message it answers (prototype `.dc-reply::before`).
struct L06ChatReplyHook: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(7, rect.height)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}
