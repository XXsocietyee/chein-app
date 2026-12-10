import SwiftUI

/// Object-card heap (`chengyinhub-xcx/subpackageP3/pages/object-cards/index` and `subpackageP3/utils/object-pile.js`).
/// The latest 40 cards rest on a ground line. ✦, shown only when more than one card is here, pulls them into one ball
/// and a second press lets them fall. A drag past 6pt picks a card up and flings it. A tap flies that card to the
/// center; a second tap opens it. A card with no image opens immediately. Reduce Motion shows the enlarged card still.
/// Forces, collision, and the floor gap are the live pile's. Nothing else pushes the cards.
/// Images load only through `BoundedMediaThumbnail`. The host shows its grid under VoiceOver or Reduce Motion.
@MainActor struct ObjectCardPileView: View {
    let cards: [ObjectCard]
    let onSelect: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.objectCardMedia) private var media
    @State private var world = PileWorld()
    @State private var bodies: [PileBody] = []
    @State private var builtKey = ""
    @State private var gathered = false
    @State private var simulating = false
    @State private var quiet = 0
    @State private var stillFrames = 0
    @State private var dragIndex: Int?
    @State private var dragLast = CGPoint.zero
    @State private var dragLastTime = Date()
    /// A recognized drag is not a tap. Cleared on the next turn so a later tap can fly the card.
    @State private var ignoreTap = false
    /// The pile's frame on screen. A tap starts the fly from the body's center inside this frame.
    @State private var anchors = PileAnchors()
    @State private var fly: PileFly?
    /// False parks the enlarged card on the heap; true is the centered, dimmed page.
    @State private var flyOn = false
    @State private var flyCloseTicket = 0
    private let stageHeight: CGFloat = 380
    static let limit = 40

    var body: some View {
        let shown = Array(cards.prefix(Self.limit))
        VStack(alignment: .trailing, spacing: CYSpacing.sm) {
            if shown.count > 1 { gatherButton }
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !simulating || reduceMotion)) { timeline in
                GeometryReader { geo in
                    pile(shown, in: geo.size)
                        .onAppear { ensure(size: geo.size) }
                        .onChange(of: geo.size) { _, _ in ensure(size: geo.size) }
                        .onChange(of: cardKey) { _, _ in ensure(size: geo.size) }
                        .onChange(of: reduceMotion) { _, reduced in
                            guard reduced, world.width > 1, !bodies.isEmpty else { return }
                            var copy = bodies
                            for _ in 0..<600 { PileSim.step(&copy, world: world) }
                            bodies = copy
                            simulating = false
                        }
                        .onChange(of: timeline.date) { _, _ in tick() }
                }
            }
            .frame(height: stageHeight)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("objects.pile")
        }
        .cyFullScreenGlassCover(isPresented: flyPresented) {
            if let item = fly {
                ObjectCardFlyCover(item: item, flown: $flyOn, onOpen: { openFlownCard() }, onClose: { closeFly() })
                    .environment(\.objectCardMedia, media)
            }
        }
    }

    /// Tier-3 glass cover bound to the flown card; a drag-down dismissal clears it like `dismissFly`.
    private var flyPresented: Binding<Bool> {
        Binding(get: { fly != nil }, set: { if !$0 { dismissFly() } })
    }

    private var cardKey: String {
        cards.prefix(Self.limit).map(\.id).joined(separator: "\u{1}")
    }

    private var gatherButton: some View {
        Button {
            gathered.toggle()
            world.ball = gathered
            for index in bodies.indices {
                bodies[index].vx += Double.random(in: -1...1)
                if gathered { bodies[index].vy -= Double.random(in: 2..<5) }
            }
            quiet = 0
            stillFrames = 0
            if reduceMotion {
                var copy = bodies
                for _ in 0..<500 { PileSim.step(&copy, world: world) }
                bodies = copy
                simulating = false
            } else {
                simulating = !bodies.isEmpty
            }
        } label: {
            Image(systemName: "sparkles")
                .font(.body.weight(.semibold))
                .foregroundStyle(gathered ? CYColor.bgPage : CYColor.textPrimary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(gathered ? CYColor.textPrimary : CYColor.bgSurface))
                .animation(reduceMotion ? nil : CYMotion.press, value: gathered)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // MP aria-label: 聚成一团 / 让它们落下来.
        .accessibilityLabel(Text(gathered ? "objects.pile.drop" : "objects.pile.gatherOne"))
        .accessibilityIdentifier("objects.pile.gather")
    }

    private func pile(_ shown: [ObjectCard], in size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            if world.floor > 0 { ground(in: size) }
            ForEach(Array(bodies.enumerated()), id: \.element.index) { position, item in
                if shown.indices.contains(item.index) {
                    pileTile(shown[item.index], item: item)
                        .rotationEffect(.radians(item.rot))
                        .position(x: CGFloat(item.x), y: CGFloat(item.y))
                        .zIndex(dragIndex == item.index ? 1_000 : Double(position))
                        .highPriorityGesture(drag(item.index))
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .accessibilityHidden(true)
                    .preference(key: PileFrameKey.self, value: proxy.frame(in: .global))
            }
        }
        .coordinateSpace(name: "ocPile")
        .clipped()
        .opacity(fly == nil ? 1 : 0)
        .transaction { $0.animation = nil }
        .onPreferenceChange(PileFrameKey.self) { anchors.frame = $0 }
    }

    /// Live canvas ground: an 18pt fog under a 1pt line, inset 18pt from each side.
    private func ground(in size: CGSize) -> some View {
        let width = max(0, size.width - CGFloat(PileSim.groundInset * 2))
        let floor = CGFloat(world.floor)
        return ZStack {
            LinearGradient(colors: [CYColor.borderSubtle, CYColor.borderSubtle.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .frame(width: width, height: CGFloat(PileSim.fog))
                .position(x: size.width / 2, y: floor + CGFloat(PileSim.fog) / 2)
            Rectangle()
                .fill(CYColor.borderStrong)
                .frame(width: width, height: 1)
                .position(x: size.width / 2, y: floor)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pileTile(_ card: ObjectCard, item: PileBody) -> some View {
        let side = CGFloat(item.size)
        return Button {
            openCard(card, at: item)
        } label: {
            BoundedMediaThumbnail(url: card.thumbnail) {
                RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                    .fill(CYColor.bgRaised)
                    .frame(width: side * 0.8, height: side * 0.8)
                    .frame(width: side, height: side)
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: card.cutoutURL.isEmpty ? CYRadius.sm : 0, style: .continuous))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: ObjectCardTitleOverrides.shared.title(for: card)))
        .accessibilityIdentifier("objects.card.\(card.id)")
    }

    private func drag(_ index: Int) -> some Gesture {
        DragGesture(minimumDistance: PileSim.dragSlop, coordinateSpace: .named("ocPile"))
            .onChanged { value in
                let now = Date()
                guard let slot = bodies.firstIndex(where: { $0.index == index }) else { return }
                if dragIndex != index {
                    dragIndex = index
                    ignoreTap = true
                    // One frame back, so the first move (the one that passed the 6pt slop) still has a fling speed.
                    dragLast = value.startLocation
                    dragLastTime = now.addingTimeInterval(-1.0 / 60.0)
                    bodies[slot].held = true
                    bodies[slot].vx = 0
                    bodies[slot].vy = 0
                    stillFrames = 0
                    quiet = 0
                    simulating = true
                }
                let dt = max(now.timeIntervalSince(dragLastTime), 0.001)
                let vx = Double(value.location.x - dragLast.x) / dt * 0.016
                let vy = Double(value.location.y - dragLast.y) / dt * 0.016
                dragLast = value.location
                dragLastTime = now
                bodies[slot].vx = vx
                bodies[slot].vy = vy
                bodies[slot].rot += vx * 0.004
                place(slot, at: value.location)
            }
            .onEnded { _ in
                guard let slot = bodies.firstIndex(where: { $0.index == index }) else { dragIndex = nil; return }
                bodies[slot].held = false
                bodies[slot].vx = min(PileSim.flingLimit, max(-PileSim.flingLimit, bodies[slot].vx))
                bodies[slot].vy = min(PileSim.flingLimit, max(-PileSim.flingLimit, bodies[slot].vy))
                bodies[slot].vr = bodies[slot].vx * 0.01
                let lifted = bodies.remove(at: slot)
                bodies.append(lifted)
                dragIndex = nil
                stillFrames = 0
                quiet = 0
                simulating = true
                DispatchQueue.main.async { ignoreTap = false }
            }
    }

    private func place(_ slot: Int, at point: CGPoint) {
        let body = bodies[slot]
        bodies[slot].x = min(max(Double(point.x), body.r), max(body.r, world.width - body.r))
        bodies[slot].y = min(max(Double(point.y), body.r), max(body.r, world.floor - body.r))
    }

    private func ensure(size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        let shown = Array(cards.prefix(Self.limit))
        let key = shown.map(\.id).joined(separator: "\u{1}")
        let width = size.width
        let floor = size.height - PileSim.floorGap
        let resized = abs(world.width - width) > 0.5 || abs(world.floor - floor) > 0.5
        world.width = width
        world.floor = floor
        world.cx = width / 2
        world.cy = size.height * 0.42
        if key == builtKey {
            if resized, !bodies.isEmpty, !reduceMotion { stillFrames = 0; simulating = true }
            return
        }
        let fromTop = !builtKey.isEmpty
        builtKey = key
        gathered = false
        world.ball = false
        dragIndex = nil
        quiet = 0
        stillFrames = 0
        bodies = PileSim.spawn(shown.count, cutout: { !shown[$0].cutoutURL.isEmpty }, world: world, fromTop: fromTop)
        if bodies.isEmpty { simulating = false; return }
        if !fromTop || reduceMotion {
            var copy = bodies
            for _ in 0..<600 { PileSim.step(&copy, world: world) }
            bodies = copy
        }
        if reduceMotion {
            simulating = false
        } else if !fromTop && rested() {
            simulating = false
        } else {
            simulating = true
        }
    }

    /// True when another half-second of steps would not move a card. Stops the clock the way the live page
    /// stops once `settled` is true, including the case where a card is pinned to the floor with leftover speed.
    private func rested() -> Bool {
        if PileSim.settled(bodies) { return true }
        var copy = bodies
        for _ in 0..<30 {
            let before = copy
            PileSim.step(&copy, world: world)
            let moved = zip(copy, before).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0
            if moved >= 0.05 { return false }
        }
        bodies = copy
        zeroVelocities()
        return true
    }

    private func tick() {
        guard simulating else { return }
        let before = bodies
        var copy = bodies
        PileSim.step(&copy, world: world)
        bodies = copy
        if copy.contains(where: \.held) {
            quiet = 0
            stillFrames = 0
            return
        }
        if world.ball {
            quiet = PileSim.ballResting(copy) ? quiet + 1 : 0
            stillFrames = 0
            if quiet >= 60 { simulating = false }
            return
        }
        quiet = 0
        if PileSim.settled(copy) {
            simulating = false
            stillFrames = 0
            return
        }
        let moved = zip(copy, before).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0
        if moved < 0.05 {
            stillFrames += 1
            if stillFrames >= 30 {
                zeroVelocities()
                simulating = false
                stillFrames = 0
            }
        } else {
            stillFrames = 0
        }
    }

    private func zeroVelocities() {
        for index in bodies.indices {
            bodies[index].vx = 0
            bodies[index].vy = 0
            bodies[index].vr = 0
        }
    }

    /// Live `onTapPile` / `openFly`: a picture flies to the middle. No picture opens the detail at once
    /// (`if (!src) setData({ active: card })`).
    private func openCard(_ card: ObjectCard, at body: PileBody) {
        if ignoreTap { return }
        if card.thumbnail.isEmpty {
            onSelect(body.index)
            return
        }
        guard fly == nil else { return }
        let frame = anchors.frame
        let center: CGPoint? = frame.isEmpty ? nil : CGPoint(x: frame.minX + CGFloat(body.x), y: frame.minY + CGFloat(body.y))
        let item = PileFly(index: body.index, card: card, center: center, side: CGFloat(body.size), rotation: body.rot)
        flyCloseTicket += 1
        let ticket = flyCloseTicket
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            fly = item
            flyOn = reduceMotion
        }
        guard !reduceMotion else { return }
        DispatchQueue.main.async {
            guard ticket == flyCloseTicket else { return }
            flyOn = true
        }
    }

    /// The dimmed page (`closeFly`). Reduce Motion removes the card without moving it.
    private func closeFly() {
        guard fly != nil else { return }
        flyCloseTicket += 1
        let ticket = flyCloseTicket
        if reduceMotion {
            dismissFly()
            return
        }
        flyOn = false
        DispatchQueue.main.asyncAfter(deadline: .now() + CYMotion.Duration.morph) {
            guard ticket == flyCloseTicket else { return }
            dismissFly()
        }
    }

    /// The enlarged card (`onFlyItem`). The detail opens only here.
    private func openFlownCard() {
        guard let item = fly else { return }
        flyCloseTicket += 1
        let index = item.index
        let select = onSelect
        dismissFly()
        DispatchQueue.main.async { select(index) }
    }

    private func dismissFly() {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            fly = nil
            flyOn = false
        }
    }
}

/// One tapped card, held still while it flies. `center` is nil until the pile has been laid out.
private struct PileFly: Identifiable {
    let id = UUID()
    let index: Int
    let card: ObjectCard
    let center: CGPoint?
    let side: CGFloat
    let rotation: Double
    var cutout: Bool { !card.cutoutURL.isEmpty }
}

private final class PileAnchors {
    var frame: CGRect = .zero
}

private struct PileFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

/// Live `oc-fly`: the card grows into the middle, the page dims, and the name sits under it.
/// Tapping the dimmed page flies it back. Tapping the card again opens the detail.
@MainActor private struct ObjectCardFlyCover: View {
    let item: PileFly
    @Binding var flown: Bool
    let onOpen: () -> Void
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { geo in
            let flySize = max(CGFloat(1), (geo.size.width * 0.7).rounded())
            let frame = geo.frame(in: .global)
            let target = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.42)
            let from = item.center.map { CGPoint(x: $0.x - frame.minX, y: $0.y - frame.minY) }
            let place = flown ? target : (from ?? target)
            let scale: CGFloat = (flown || from == nil) ? 1 : item.side / flySize
            let angle = (flown || from == nil) ? 0 : item.rotation
            ZStack {
                Button(action: onClose) {
                    CYColor.bgOverlay
                        .opacity(flown ? 1 : 0)
                        .animation(reduceMotion ? nil : CYMotion.fade, value: flown)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.close"))
                .accessibilitySortPriority(0)

                Button(action: onOpen) {
                    BoundedMediaThumbnail(url: item.card.thumbnail) {
                        RoundedRectangle(cornerRadius: item.cutout ? 0 : CYRadius.md, style: .continuous)
                            .fill(CYColor.bgRaised)
                            .frame(width: flySize * 0.8, height: flySize * 0.8)
                            .frame(width: flySize, height: flySize)
                    }
                    .frame(width: flySize, height: flySize)
                    .clipShape(RoundedRectangle(cornerRadius: item.cutout ? 0 : CYRadius.md, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .scaleEffect(scale)
                .rotationEffect(.radians(angle))
                .position(place)
                .animation(reduceMotion ? nil : CYMotion.morph, value: flown)
                .accessibilityLabel(Text(verbatim: ChannelCopy.text("查看\(name)的详情", "View details for \(name)", locale: locale)))
                .accessibilityIdentifier("objects.pile.fly")
                .accessibilitySortPriority(1)

                caption(top: geo.size.height * 0.68, width: geo.size.width)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onClose)
    }

    private var name: String {
        let title = ObjectCardTitleOverrides.shared.title(for: item.card).trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? appLocalized("objects.item", locale: locale) : title
    }

    private var meta: String {
        let place = item.card.place.trimmingCharacters(in: .whitespacesAndNewlines)
        if !place.isEmpty { return place }
        return item.card.category.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func caption(top: CGFloat, width: CGFloat) -> some View {
        VStack(spacing: CYSpacing.xs) {
            Text(verbatim: name)
                .cyText(.sectionTitle)
                .foregroundStyle(Theme.Color.textPrimary(in: .player))
                .multilineTextAlignment(.center)
            if !meta.isEmpty {
                Text(verbatim: meta)
                    .cyText(.label)
                    .foregroundStyle(Theme.Color.textPrimary(in: .player).opacity(0.7))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(width: max(0, width - CYSpacing.lg * 2))
        .accessibilityElement(children: .combine)
        .offset(y: flown ? 0 : CYMotion.Distance.base)
        .opacity(flown ? 1 : 0)
        .padding(.top, top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .accessibilitySortPriority(2)
        .animation(reduceMotion ? nil : CYMotion.fade, value: flown)
    }
}

private struct PileWorld {
    var width = 0.0
    var floor = 0.0
    var cx = 0.0
    var cy = 0.0
    var ball = false
}

private struct PileBody {
    var index: Int
    var x, y, vx, vy, rot, vr, size, r: Double
    var held = false
    var contact = false
}

/// Direct port of `subpackageP3/utils/object-pile.js` (gravity 0.5, pull 0.0022, three collision passes).
private enum PileSim {
    static let gravity = 0.5
    static let pull = 0.0022
    static let restSpeed = 0.6
    static let ballRest = 0.12
    static let floorGap = 56.0
    static let fog = 18.0
    static let groundInset = 18.0
    static let inset = 6.0
    static let dragSlop: CGFloat = 6
    static let flingLimit = 28.0
    private static let modulus = 2147483647

    static func spawn(_ count: Int, cutout: (Int) -> Bool, world: PileWorld, fromTop: Bool) -> [PileBody] {
        (0..<count).map { index in
            var rng = RNG(seed: index + 7)
            let size = cutout(index) ? 60.0 : 50.0
            let radius = size * 0.44
            let x = radius + inset + rng.next() * (world.width - 2 * (radius + inset))
            let y = fromTop ? -radius - rng.next() * 520 : world.floor - radius - rng.next() * 200
            let rot = (rng.next() - 0.5) * 1.4
            return PileBody(index: index, x: x, y: y, vx: 0, vy: 0, rot: rot, vr: 0, size: size, r: radius)
        }
    }

    static func step(_ bodies: inout [PileBody], world: PileWorld) {
        for index in bodies.indices {
            bodies[index].contact = false
            if bodies[index].held {
                bodies[index].vr *= 0.8
                continue
            }
            if world.ball {
                bodies[index].vx += (world.cx - bodies[index].x) * pull
                bodies[index].vy += (world.cy - bodies[index].y) * pull
                bodies[index].vx *= 0.9
                bodies[index].vy *= 0.9
                bodies[index].vr *= 0.95
            } else {
                bodies[index].vy += gravity
            }
            bodies[index].x += bodies[index].vx
            bodies[index].y += bodies[index].vy
            bodies[index].rot += bodies[index].vr
            pin(&bodies[index], world: world)
        }
        if bodies.count > 1 {
            for _ in 0..<3 {
                for left in 0..<bodies.count {
                    for right in (left + 1)..<bodies.count {
                        var a = bodies[left]
                        var b = bodies[right]
                        collide(&a, &b)
                        bodies[left] = a
                        bodies[right] = b
                    }
                }
            }
        }
        for index in bodies.indices where !bodies[index].held {
            pin(&bodies[index], world: world)
        }
        if !world.ball {
            for index in bodies.indices where bodies[index].contact && hypot(bodies[index].vx, bodies[index].vy) < restSpeed {
                bodies[index].vx = 0
                bodies[index].vy = 0
                bodies[index].vr = 0
            }
        }
    }

    static func settled(_ bodies: [PileBody]) -> Bool {
        bodies.allSatisfy { !$0.held && $0.vx == 0 && $0.vy == 0 && $0.y > 0 }
    }

    static func ballResting(_ bodies: [PileBody]) -> Bool {
        bodies.allSatisfy { !$0.held && hypot($0.vx, $0.vy) < ballRest }
    }

    private static func pin(_ body: inout PileBody, world: PileWorld) {
        if body.y > world.floor - body.r {
            body.y = world.floor - body.r
            body.vy *= -0.12
            body.vx *= 0.7
            body.vr *= 0.6
            body.contact = true
        }
        if body.x < body.r + inset {
            body.x = body.r + inset
            body.vx *= -0.3
        }
        if body.x > world.width - body.r - inset {
            body.x = world.width - body.r - inset
            body.vx *= -0.3
        }
    }

    private static func collide(_ a: inout PileBody, _ b: inout PileBody) {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let dist = hypot(dx, dy)
        let minDist = a.r + b.r
        if dist <= 0 || dist >= minDist { return }
        let wa = a.held ? 0.0 : 1.0
        let wb = b.held ? 0.0 : 1.0
        if wa == 0 && wb == 0 { return }
        let push = (minDist - dist) / (wa + wb)
        let nx = dx / dist
        let ny = dy / dist
        a.x -= nx * push * wa
        a.y -= ny * push * wa
        b.x += nx * push * wb
        b.y += ny * push * wb
        let closing = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
        if closing < 0 {
            let impulse = -closing * 0.55
            a.vx -= nx * impulse
            a.vy -= ny * impulse
            b.vx += nx * impulse
            b.vy += ny * impulse
        }
        a.vx *= 0.92
        b.vx *= 0.92
        a.contact = true
        b.contact = true
    }

    private struct RNG {
        private var state: Int
        init(seed: Int) { state = PileSim.normalize(seed * 16807) }
        mutating func next() -> Double {
            state = PileSim.normalize(state * 16807)
            return Double(state) / Double(PileSim.modulus)
        }
    }

    private static func normalize(_ value: Int) -> Int {
        let remainder = value % modulus
        return remainder >= 0 ? remainder : remainder + modulus
    }
}
