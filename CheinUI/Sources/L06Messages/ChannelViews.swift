import SwiftUI
import CheinDesign
import CheinRoute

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

struct L06DragSheet<Content: View>: View {
    @Binding var isPresented: Bool
    var fitsContent = false
    @ViewBuilder var content: () -> Content
    @EnvironmentObject private var session: L06Session

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .sheet(isPresented: $isPresented) {
                Group {
                    if fitsContent {
                        ScrollView { content() }
                            .scrollBounceBehavior(.basedOnSize)
                    } else {
                        content()
                    }
                }
                .padding(.top, CheinSpace.side)
                .cheinPresentation(fitsContent ? .medium : .tall)
                .environmentObject(session)
            }
    }
}

struct L06MotionChrome: View {
    @Binding var menu: L06Menu?
    @Binding var dialog: L06Dialog?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L06Popups(menu: $menu, dialog: $dialog)
    }
}

/// The lane's menu (B) and dialog (A) as system pop-ups.
struct L06Popups: View {
    @Binding var menu: L06Menu?
    @Binding var dialog: L06Dialog?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let menu {
            CheinActionsHost(
                menu.title?.text(lang),
                actions: menu.items.map { item in
                    CheinPopupAction(item.title.text(lang), role: item.destructive ? .destructive : .standard) {
                        self.menu = nil
                        item.action()
                    }
                },
                cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                onClose: { if self.menu?.id == menu.id { self.menu = nil } }
            )
        }
        if let dialog {
            CheinAlertHost(
                dialog.title.text(lang),
                message: dialog.message?.text(lang),
                actions: [CheinPopupAction(dialog.confirm.text(lang)) {
                    self.dialog = nil
                    dialog.action()
                }],
                cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                onClose: { if self.dialog?.id == dialog.id { self.dialog = nil } }
            )
        }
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

    /// Live sessions keep only 复制链接 (a real link); the WeChat / poster / save targets only toast a sample success.
    private var shown: [(CheinCopy, CheinCopy, String)] {
        targets.filter { $0.0.zh == "复制链接" ? CheinShareLink.isAvailable : CheinData.samplesAllowed }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            sheetHead(CheinCopy(zh: "分享", en: "Share"), close: close)
            if shown.isEmpty {
                L06Status(title: CheinCopy(zh: "暂时不能分享这条内容", en: "You can't share this right now"))
            }
            ForEach(Array(shown.enumerated()), id: \.offset) { _, target in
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
    /// On a system push the system's own swipe goes back: no second gesture, and no `CheinInnerNavigation` report.
    @Environment(\.cheinPushedPage) private var systemPushed
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 1

    @ViewBuilder
    func body(content: Content) -> some View {
        if systemPushed {
            content
        } else {
            laneSwipe(content)
        }
    }

    private func laneSwipe(_ content: Content) -> some View {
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
