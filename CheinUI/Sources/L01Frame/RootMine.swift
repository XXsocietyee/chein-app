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
            .background(CheinColor.swipeDelete)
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
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            L01DeckLevel(deck: deck, depth: 0)
            if let menu = deck.menu {
                CheinActionsHost(
                    menu.title?.text(lang),
                    message: menu.message?.text(lang),
                    actions: menu.items.map { item in
                        CheinPopupAction(item.title.text(lang), role: item.destructive ? .destructive : .standard) {
                            deck.menu = nil
                            item.action()
                        }
                    },
                    cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                    onClose: { deck.menu = nil }
                )
                .id(menu.id)
            }
            if let ask = deck.ask {
                CheinAlertHost(
                    ask.title.text(lang),
                    message: ask.message.text(lang),
                    actions: [CheinPopupAction(ask.confirm.text(lang), role: ask.destructive ? .destructive : .standard) {
                        deck.ask = nil
                        ask.action()
                    }],
                    cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                    onClose: { deck.ask = nil }
                )
                .id(ask.id)
            }
        }
        .environment(\.l01Dismiss, { deck.closeTop() })
    }
}

/// The scroll of an L01 sheet body. A short card (`fits`) is the kit's `cheinSheetBody`, so its medium sheet is as tall
/// as its content and scrolls only when it outgrows the screen; other bodies keep their own scroll.
struct L01SheetScroll<Content: View>: View {
    let fits: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        if fits {
            content()
                .cheinSheetBody()
        } else {
            ScrollView { content() }
        }
    }
}

/// One deck card as a native sheet (C for a pop card, D otherwise), presenting the next card from inside it.
private struct L01DeckLevel: View {
    @ObservedObject var deck: L01Deck
    let depth: Int
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if depth < deck.cards.count {
            let card = deck.cards[depth]
            CheinSheetHost(kind: card.pop ? .medium : .tall, onClose: { if depth == deck.cards.count - 1 { deck.cards.removeLast() } }) {
                L01SheetScroll(fits: card.pop) {
                    card.body
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinHit.minimum + CheinSpace.side)
                        .padding(.bottom, CheinSpace.side)
                }
                .overlay(alignment: .topTrailing) {
                    CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { deck.closeTop() }
                        .padding(CheinSpace.side)
                }
                .background(CheinColor.ground)
                .environment(\.l01Dismiss, { deck.closeTop() })
                .overlay { L01DeckLevel(deck: deck, depth: depth + 1) }
            }
            .id(card.id)
        }
    }
}
