import SwiftUI
import CheinDesign

@MainActor
private func sheetHead(_ title: CheinCopy, close: @escaping () -> Void) -> some View {
    HStack {
        CheinGlassClose(action: close)
        Spacer()
        L06Label(title, style: .title3, weight: .bold)
        Spacer()
        Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
    }
    .l06HeaderDrag()
}

struct L06ChannelViewsPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? 0.12 : 0)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

private struct L06SheetDrag {
    var move: (CGFloat) -> Void
    var end: (CGFloat, CGFloat) -> Void
}

private struct L06SheetDragKey: EnvironmentKey {
    static let defaultValue: L06SheetDrag? = nil
}

extension EnvironmentValues {
    fileprivate var l06SheetDrag: L06SheetDrag? {
        get { self[L06SheetDragKey.self] }
        set { self[L06SheetDragKey.self] = newValue }
    }
}

private struct L06HeaderDrag: ViewModifier {
    @Environment(\.l06SheetDrag) private var drag

    func body(content: Content) -> some View {
        content.gesture(
            DragGesture(minimumDistance: CheinRadius.xs / 2, coordinateSpace: .local)
                .onChanged { value in drag?.move(value.translation.height) }
                .onEnded { value in drag?.end(value.translation.height, value.predictedEndTranslation.height) }
        )
    }
}

extension View {
    @MainActor func l06HeaderDrag() -> some View { modifier(L06HeaderDrag()) }

    @MainActor func l06EdgeBack() -> some View { modifier(L06EdgeBack()) }

    @MainActor func l06Hold(_ perform: @escaping () -> Void) -> some View { modifier(L06HoldModifier(perform: perform)) }
}

private struct L06HeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

@MainActor
struct L06DragSheet<Content: View>: View {
    @Binding var isPresented: Bool
    var recessed = false
    var fitsContent = false
    @ViewBuilder var content: () -> Content
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @State private var visible = false
    @State private var dragY: CGFloat = 0
    @State private var panel: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let cap = max(geo.size.height * 0.92, 1)
            let limit = fitsContent && panel > 1 ? min(panel, cap) : cap
            ZStack(alignment: .bottom) {
                if isPresented || visible {
                    CheinColor.ground
                        .opacity(0.45 * max(0, 1.0 - max(0, dragY) / limit))
                        .ignoresSafeArea()
                        .onTapGesture { finish(true, limit: limit) }
                    VStack(spacing: CheinRadius.s) {
                        Capsule()
                            .fill(CheinColor.textTertiary)
                            .frame(width: CheinRadius.l + CheinRadius.xs, height: CheinRadius.xs / 2)
                            .padding(.top, CheinRadius.s)
                            .frame(maxWidth: .infinity)
                            .l06HeaderDrag()
                            .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Resize").text(lang)))
                        if fitsContent {
                            ViewThatFits(in: .vertical) {
                                content().fixedSize(horizontal: false, vertical: true)
                                ScrollView { content() }
                            }
                        } else {
                            content()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: fitsContent ? nil : cap, alignment: .top)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                    .background {
                        if fitsContent {
                            GeometryReader { bounds in
                                Color.clear.preference(key: L06HeightKey.self, value: bounds.size.height)
                            }
                        }
                    }
                    .onPreferenceChange(L06HeightKey.self) { panel = $0 }
                    .padding(.horizontal, fitsContent ? CheinRadius.xs : 0)
                    .padding(.top, fitsContent ? max(geo.size.height - cap, 0) : 0)
                    .scaleEffect(recessed ? 0.92 : 1)
                    .offset(y: (visible ? 0 : limit) + max(0, dragY) + (recessed ? CheinRadius.xs : 0))
                    .environment(\.l06SheetDrag, L06SheetDrag(move: { y in
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { dragY = max(0, y) }
                    }, end: { y, predicted in
                        finish(predicted > limit * 0.5 || y > limit * 0.5, limit: limit)
                    }))
                }
            }
            .animation(CheinMotion.sheet, value: visible)
            .animation(CheinMotion.sheet, value: recessed)
            .animation(CheinMotion.sheet, value: dragY)
            .animation(CheinMotion.glass, value: visible)
        }
        .allowsHitTesting(isPresented || visible)
        .onAppear { if isPresented { visible = true } }
        .onChange(of: isPresented) { _, on in
            if on {
                dragY = 0
                withAnimation(CheinMotion.sheet) { visible = true }
            } else {
                withAnimation(CheinMotion.sheet) { visible = false; dragY = 0 }
            }
        }
    }

    private func finish(_ dismiss: Bool, limit: CGFloat) {
        if dismiss {
            session.bump(.light)
            withAnimation(CheinMotion.sheet) { dragY = limit; visible = false }
            isPresented = false
        } else {
            withAnimation(CheinMotion.sheet) { dragY = 0 }
        }
    }
}

@MainActor
struct L06MotionChrome: View {
    @Binding var menu: L06Menu?
    @Binding var dialog: L06Dialog?
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L06Session

    var body: some View {
        ZStack {
            if menu != nil || dialog != nil {
                CheinColor.ground.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(CheinMotion.pop) {
                            menu = nil
                            dialog = nil
                        }
                    }
            }
            if let menu {
                VStack(alignment: .leading, spacing: 0) {
                    if let title = menu.title {
                        L06Label(title, style: .title3, weight: .bold)
                            .padding(CheinSpace.side)
                    }
                    ForEach(menu.items) { item in
                        Button {
                            let action = item.action
                            withAnimation(CheinMotion.pop) { self.menu = nil }
                            action()
                        } label: {
                            L06Label(item.title, weight: .semibold, color: item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                                .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                    }
                }
                .frame(maxWidth: CheinSpace.rowHeight * 5)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if let dialog {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L06Label(dialog.title, style: .title3, weight: .bold)
                        .frame(maxWidth: .infinity)
                    if let message = dialog.message {
                        L06Label(message, style: .footnote, color: CheinColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                    Button {
                        let action = dialog.action
                        withAnimation(CheinMotion.pop) { self.dialog = nil }
                        action()
                    } label: {
                        L06Label(dialog.confirm, weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    Button {
                        withAnimation(CheinMotion.pop) { self.dialog = nil }
                    } label: {
                        L06Label(CheinCopy(zh: "取消", en: "Cancel"), weight: .semibold, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: CheinSpace.rowHeight * 6)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: menu?.id)
        .animation(CheinMotion.pop, value: dialog?.id)
        .allowsHitTesting(menu != nil || dialog != nil)
    }
}

@MainActor
struct L06ShareSurface: View {
    var close: () -> Void
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang

    private let targets: [(CheinCopy, CheinCopy, String)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"), "bubble.left"),
        (CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments"), "sparkles"),
        (CheinCopy(zh: "复制链接", en: "Copy link"), CheinCopy(zh: "已复制链接", en: "Link copied"), "link"),
        (CheinCopy(zh: "生成海报", en: "Create poster"), CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Press and hold to save."), "photo"),
        (CheinCopy(zh: "保存图片", en: "Save image"), CheinCopy(zh: "已保存到相册", en: "Saved to Photos"), "square.and.arrow.down")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            sheetHead(CheinCopy(zh: "分享", en: "Share"), close: close)
            ForEach(Array(targets.filter { $0.0.zh != "复制链接" || CheinShareLink.isAvailable }.enumerated()), id: \.offset) { _, target in
                Button {
                    if target.0.zh == "复制链接" { session.copyLink() } else { session.toast(target.1) }
                    close()
                } label: {
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: target.2)
                            .font(.chein(.body, weight: .semibold))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L06Label(target.0, weight: .semibold)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
    }
}

@MainActor
private struct L06EdgeBack: ViewModifier {
    @EnvironmentObject private var session: L06Session
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 1

    func body(content: Content) -> some View {
        GeometryReader { geo in
            content
                .offset(x: max(0, offset))
                .preference(key: CheinInnerNavigation.self, value: true)
                .onAppear { width = geo.size.width }
                .onChange(of: geo.size.width) { _, value in width = value }
                .simultaneousGesture(
                DragGesture(minimumDistance: CheinRadius.s, coordinateSpace: .local)
                    .onChanged { value in
                        guard session.stack.count == 1, value.startLocation.x < CheinSpace.side * 2, abs(value.translation.width) > abs(value.translation.height) else { return }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { offset = max(0, value.translation.width) }
                    }
                    .onEnded { value in
                        guard session.stack.count == 1, value.startLocation.x < CheinSpace.side * 2 else { return }
                        let travel = max(width, 1)
                        let go = value.predictedEndTranslation.width > travel * 0.5 || value.translation.width > travel * 0.5
                        if go {
                            withAnimation(CheinMotion.swipeBackFinish) { offset = travel }
                            session.back()
                        } else {
                            withAnimation(CheinMotion.swipeBackCancel) { offset = 0 }
                        }
                    }
            )
        }
    }
}

@MainActor
private struct L06HoldModifier: ViewModifier {
    var perform: () -> Void
    @State private var down = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(down ? 0.985 : 1)
            .animation(CheinMotion.press, value: down)
            .onLongPressGesture(minimumDuration: 0.45, maximumDistance: CheinRadius.s, pressing: { pressing in
                down = pressing
            }, perform: {
                perform()
            })
    }
}
