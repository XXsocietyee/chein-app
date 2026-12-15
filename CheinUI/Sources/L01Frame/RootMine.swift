import CheinDesign
import Combine
import SwiftUI

struct L01LinkRow: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var value: CheinCopy? = nil
    let action: () -> Void

    var body: some View {
        CheinRow(title.text(lang), subtitle: subtitle?.text(lang), value: value?.text(lang), action: action)
    }
}


struct L01SwipeDelete<Content: View>: View {
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var offset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(role: .destructive, action: onDelete) {
                Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: CheinSpace.rowHeight)
            .background(CheinColor.destructive)
            content()
                .offset(x: offset)
                .gesture(
                    DragGesture(minimumDistance: CheinSpace.side)
                        .onChanged { value in
                            offset = min(0, value.translation.width)
                        }
                        .onEnded { value in
                            if value.translation.width < -CheinSpace.rowHeight {
                                onDelete()
                                offset = 0
                            } else if value.translation.width < -CheinSpace.hit {
                                withAnimation(CheinMotion.swipeBackFinish) { offset = -CheinSpace.rowHeight }
                            } else {
                                withAnimation(CheinMotion.swipeBackCancel) { offset = 0 }
                            }
                        }
                )
        }
        .clipped()
    }
}


final class L01Deck: ObservableObject {
    struct Card: Identifiable {
        let id = UUID()
        let pop: Bool
        let body: AnyView
    }

    @Published var cards: [Card] = []
    @Published var menu: L01Menu?
    @Published var ask: L01Ask?

    func present<V: View>(_ view: V, pop: Bool = false) {
        cards.append(Card(pop: pop, body: AnyView(view)))
    }

    func closeTop() {
        if menu != nil { menu = nil; return }
        if ask != nil { ask = nil; return }
        if !cards.isEmpty { cards.removeLast() }
    }
}

private struct L01DismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var l01Dismiss: () -> Void {
        get { self[L01DismissKey.self] }
        set { self[L01DismissKey.self] = newValue }
    }
}

struct L01RootMinePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduce || !configuration.isPressed ? 1 : 0.94)
            .animation(reduce ? nil : CheinMotion.press, value: configuration.isPressed)
    }
}

struct L01PressHold<Content: View>: View {
    let tap: () -> Void
    let hold: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var down = false
    @State private var held = false
    @State private var moved = false
    @State private var wait: Task<Void, Never>?

    var body: some View {
        content()
            .scaleEffect(reduce || !down ? 1 : 0.94)
            .animation(reduce ? nil : CheinMotion.press, value: down)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if wait == nil {
                            down = true
                            moved = false
                            held = false
                            wait = Task {
                                try? await Task.sleep(nanoseconds: UInt64(L01Time.pressHold * 1_000_000_000))
                                guard !Task.isCancelled, !moved else { return }
                                held = true
                                down = false
                                hold()
                            }
                        } else if hypot(value.translation.width, value.translation.height) > CheinSpace.cardGap {
                            moved = true
                            wait?.cancel()
                            down = false
                        }
                    }
                    .onEnded { _ in
                        let fireTap = !held && !moved
                        wait?.cancel()
                        wait = nil
                        down = false
                        held = false
                        moved = false
                        if fireTap { tap() }
                    }
            )
    }
}

struct L01DeckHost: View {
    @ObservedObject var deck: L01Deck
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @State private var drag: CGFloat = 0
    @State private var dragging = false

    private var open: Bool { deck.menu != nil || deck.ask != nil || !deck.cards.isEmpty }

    var body: some View {
        GeometryReader { geo in
            let travel = geo.size.height
            ZStack {
                if open {
                    CheinColor.ground
                        .opacity(0.72 * max(0, 1 - Double(drag) / Double(max(travel * 0.5, 1))))
                        .ignoresSafeArea()
                        .onTapGesture { close() }
                        .animation(reduce ? nil : CheinMotion.sheet, value: drag)
                }
                ForEach(Array(deck.cards.enumerated()), id: \.element.id) { index, card in
                    let top = index == deck.cards.count - 1
                    sheet(card, top: top, travel: travel)
                        .scaleEffect(!top && !card.pop ? 0.92 : 1)
                        .offset(y: !top && !card.pop ? -CheinSpace.side : 0)
                        .zIndex(Double(index))
                }
                if let menu = deck.menu {
                    menuCard(menu)
                        .transition(.scale(scale: 0.6))
                        .zIndex(40)
                }
                if let ask = deck.ask {
                    askCard(ask)
                        .transition(.scale(scale: 0.6))
                        .zIndex(50)
                }
            }
            .animation(reduce ? nil : CheinMotion.sheet, value: deck.cards.map(\.id))
            .animation(reduce ? nil : CheinMotion.pop, value: deck.menu?.id)
            .animation(reduce ? nil : CheinMotion.pop, value: deck.ask?.id)
            .animation(reduce ? nil : CheinMotion.glass, value: open)
        }
        .environment(\.l01Dismiss, { deck.closeTop() })
        .allowsHitTesting(open)
    }

    private func sheet(_ card: L01Deck.Card, top: Bool, travel: CGFloat) -> some View {
        Group {
            if card.pop {
                ViewThatFits(in: .vertical) {
                    card.body.fixedSize(horizontal: false, vertical: true)
                        .padding(CheinSpace.side)
                        .overlay(alignment: .topTrailing) {
                            CheinGlassClose { close() }.padding(CheinRadius.s)
                        }
                        .frame(maxWidth: .infinity)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
                        .padding(.horizontal, CheinSpace.side)
                        // The centered popup fits within 82% of the viewport (proto.css).
                        .padding(.vertical, travel * 0.09)
                    panel(card, top: top, travel: travel)
                }
            } else {
                panel(card, top: top, travel: travel)
            }
        }
        .accessibilityHidden(!top)
        .accessibilityAction(.escape) { close() }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: card.pop ? .center : .bottom)
        .offset(y: top ? max(0, drag) : 0)
        .animation(dragging || reduce ? nil : CheinMotion.sheet, value: drag)
        .transition(card.pop ? .scale(scale: 0.6) : .move(edge: .bottom))
    }

    private func panel(_ card: L01Deck.Card, top: Bool, travel: CGFloat) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: 40, height: 5)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .gesture(dragGesture(travel, enabled: top))
                .accessibilityHidden(true)
                .overlay(alignment: .leading) {
                    if card.pop {
                        CheinGlassClose { close() }.padding(.leading, CheinRadius.s)
                    }
                }
            ScrollView {
                card.body
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
            }
            .overlay(alignment: .topLeading) {
                if !card.pop {
                    CheinGlassClose { close() }
                        .padding(.leading, CheinRadius.s)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: travel, alignment: .top)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(card.pop ? 0 : CheinRadius.xs)
    }

    private func dragGesture(_ travel: CGFloat, enabled: Bool) -> some Gesture {
        DragGesture()
            .onChanged { value in
                guard enabled else { return }
                dragging = true
                drag = max(0, value.translation.height)
            }
            .onEnded { value in
                guard enabled else { return }
                dragging = false
                if value.translation.height > travel * 0.5 {
                    withAnimation(reduce ? nil : CheinMotion.sheet) { drag = travel }
                    deck.closeTop()
                    drag = 0
                } else {
                    withAnimation(reduce ? nil : CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func close() {
        drag = 0
        withAnimation(reduce ? nil : CheinMotion.sheet) { deck.closeTop() }
    }

    private func menuCard(_ menu: L01Menu) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Capsule().fill(CheinColor.textTertiary).frame(width: CheinSpace.cta, height: CheinRadius.xs).frame(maxWidth: .infinity)
            if let title = menu.title {
                L01Text(title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            }
            if let message = menu.message {
                L01Text(message).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(menu.items) { item in
                Button {
                    deck.menu = nil
                    item.action()
                } label: {
                    L01Text(item.title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L01RootMinePressStyle())
            }
            L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) { close() }
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func askCard(_ ask: L01Ask) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(ask.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            L01Text(ask.message).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            L01Button(title: ask.confirm, haptic: ask.destructive ? .warning : .success) {
                deck.ask = nil
                ask.action()
            }
            L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) { close() }
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
