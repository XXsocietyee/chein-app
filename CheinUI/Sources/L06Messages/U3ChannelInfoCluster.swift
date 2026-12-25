import SwiftUI
import CheinDesign
import CheinAssets

// The group is these people: the group picture in the middle, up to ten members in fixed slots around it.
// Whoever talked most recently takes the largest slot. Small groups get hand-picked slots.

/// A slot on the drawing's 320 × 262 board: top-left corner and diameter (30 … 66 pt).
struct U3ChannelInfoSlot: Equatable {
    let x: CGFloat
    let y: CGFloat
    let size: CGFloat

    var centre: CGPoint { CGPoint(x: x + size / 2, y: y + size / 2) }

    /// Ordered by size = recency rank (channel-info.html).
    static let all: [U3ChannelInfoSlot] = [
        U3ChannelInfoSlot(x: 236, y: 142, size: 66), U3ChannelInfoSlot(x: 34, y: 52, size: 62),
        U3ChannelInfoSlot(x: 222, y: 40, size: 58), U3ChannelInfoSlot(x: 18, y: 152, size: 54),
        U3ChannelInfoSlot(x: 74, y: 206, size: 46), U3ChannelInfoSlot(x: 92, y: 14, size: 44),
        U3ChannelInfoSlot(x: 190, y: 212, size: 42), U3ChannelInfoSlot(x: 178, y: 8, size: 38),
        U3ChannelInfoSlot(x: 6, y: 112, size: 32), U3ChannelInfoSlot(x: 290, y: 112, size: 30)
    ]

    /// The slots for `count` people (≤ 10). Up to five people get hand-picked slots, so the faces sit around
    /// the photo and never bunch up on one side; six and more fill in rank order.
    static func slots(for count: Int) -> [U3ChannelInfoSlot] {
        let few: [Int: [Int]] = [1: [0], 2: [0, 1], 3: [0, 1, 4], 4: [0, 1, 2, 4], 5: [0, 1, 2, 3, 6]]
        if let picked = few[count] { return picked.map { all[$0] } }
        return Array(all.prefix(max(0, count)))
    }
}

private struct U3ChannelInfoSlotKey: LayoutValueKey {
    static let defaultValue: U3ChannelInfoSlot? = nil
}

/// Places the hub (no slot) at the board's hub centre and each member at its slot, spread horizontally to the width.
struct U3ChannelInfoOrbitLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? U3ChannelInfoMetric.boardWidth, height: U3ChannelInfoMetric.boardHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let spread = Self.spread(bounds.width)
        let hub = U3ChannelInfoMetric.hubCentre
        for view in subviews {
            if let slot = view[U3ChannelInfoSlotKey.self] {
                let c = slot.centre
                let point = CGPoint(x: bounds.midX + (c.x - hub.x) * spread, y: bounds.minY + c.y)
                view.place(at: point, anchor: .center, proposal: ProposedViewSize(width: slot.size, height: slot.size))
            } else {
                let side = U3ChannelInfoMetric.hub + U3ChannelInfoMetric.hubRing * 2
                view.place(at: CGPoint(x: bounds.midX, y: bounds.minY + hub.y), anchor: .center, proposal: ProposedViewSize(width: side, height: side))
            }
        }
    }

    static func spread(_ width: CGFloat) -> CGFloat {
        min(U3ChannelInfoMetric.maxSpread, max(0.9, width / (U3ChannelInfoMetric.boardWidth + 26)))
    }
}

/// A member picture, or a grey circle with a white letter.
struct U3ChannelInfoFace: View {
    let person: U3ChannelInfoPerson
    let size: CGFloat

    var body: some View {
        Group {
            if let path = person.picture {
                CheinPicture(path)
                    .frame(width: size, height: size)
                    .background(CheinPaper.card)
                    .clipShape(Circle())
            } else {
                Text(person.letter)
                    .font(.chein(size >= CheinHit.minimum ? .title3 : (size >= 36 ? .subhead : .footnote), weight: .semibold))
                    // The circle keeps its size, so its letter stops growing before the edge.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: size, height: size)
                    .background(CheinColor.raised, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }
}

/// The cluster. One accessibility element (成员，23 人) with a custom action per person; at accessibility text sizes
/// it becomes a row of pictures.
struct U3ChannelInfoCluster: View {
    @ObservedObject var store: U3ChannelInfoStore
    let onPerson: (String) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shown: [U3ChannelInfoPerson] { Array(store.people.prefix(U3ChannelInfoSlot.all.count)) }
    private var label: CheinCopy { CheinCopy(zh: "成员，\(store.count) 人", en: "Members, \(store.count)") }
    private var still: Bool { reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: CheinSpace.side) {
                hub
                ScrollView(.horizontal) {
                    HStack(spacing: CheinRadius.s) {
                        ForEach(shown) { person in
                            Button { onPerson(person.id) } label: {
                                U3ChannelInfoFace(person: person, size: U3ChannelInfoMetric.axFace)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(person.name.text(lang)))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .scrollIndicators(.hidden)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(label.text(lang)))
            }
        } else {
            orbit
        }
    }

    private var orbit: some View {
        let slots = U3ChannelInfoSlot.slots(for: shown.count)
        let spread = U3ChannelInfoMetric.maxSpread
        return U3ChannelInfoOrbitLayout {
            hub
            ForEach(Array(zip(shown.indices, shown)), id: \.1.id) { index, person in
                let slot = slots[index]
                let hubCentre = U3ChannelInfoMetric.hubCentre
                U3ChannelInfoFloater(index: index,
                                     fromHub: CGSize(width: (hubCentre.x - slot.centre.x) * spread, height: hubCentre.y - slot.centre.y),
                                     still: still) {
                    Button { onPerson(person.id) } label: {
                        // Small slots keep a 44 pt target; the padding is transparent and the layout centres it.
                        U3ChannelInfoFace(person: person, size: slot.size)
                            .padding(max(0, (CheinHit.minimum - slot.size) / 2))
                    }
                    .buttonStyle(U3ChannelInfoFacePress())
                }
                .layoutValue(key: U3ChannelInfoSlotKey.self, value: slot)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityActions {
            ForEach(shown) { person in
                Button(person.name.text(lang)) { onPerson(person.id) }
            }
        }
    }

    private var hub: some View {
        Group {
            if let path = store.hubPicture {
                CheinPicture(path)
            } else {
                Text(store.hubLetter)
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CheinColor.raised)
            }
        }
        .frame(width: U3ChannelInfoMetric.hub, height: U3ChannelInfoMetric.hub)
        .clipShape(Circle())
        .padding(U3ChannelInfoMetric.hubRing)
        .background(CheinColor.ground, in: Circle())
        .overlay(Circle().strokeBorder(CheinColor.strong, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// Spreads out from the picture on open (.6 s spring, 30 ms apart), then drifts ±6 pt over 6 … 8.5 s, out of phase.
/// Reduce Motion or Low Power Mode: a fade, then still.
private struct U3ChannelInfoFloater<Content: View>: View {
    let index: Int
    let fromHub: CGSize
    let still: Bool
    @ViewBuilder let content: Content
    @State private var shown = false
    @State private var up = false

    var body: some View {
        content
            .offset(y: up ? -U3ChannelInfoMetric.drift : 0)
            .scaleEffect(shown || still ? 1 : 0.3)
            .offset(shown || still ? .zero : fromHub)
            .opacity(shown ? 1 : 0)
            .onAppear(perform: start)
            .onChange(of: still) { _, isStill in
                if isStill {
                    withAnimation(.easeOut(duration: 0.3)) { up = false }
                } else {
                    drift()
                }
            }
    }

    private func start() {
        guard !shown else { return }
        if still {
            withAnimation(.easeOut(duration: 0.3)) { shown = true }
            return
        }
        withAnimation(.spring(duration: 0.6, bounce: 0.25).delay(Double(index) * 0.03)) { shown = true }
        drift()
    }

    private func drift() {
        guard !still else { return }
        // 6, 6.5 … 8.5 s periods; the half period is one leg of the up-and-down.
        let period = 6.0 + Double((index * 7) % 6) * 0.5
        withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true).delay(0.6 + Double(index) * 0.37)) {
            up = true
        }
    }
}

private struct U3ChannelInfoFacePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
            .contentShape(Circle())
    }
}
