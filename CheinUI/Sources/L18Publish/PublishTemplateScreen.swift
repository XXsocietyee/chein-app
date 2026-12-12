import SwiftUI
import CheinDesign

struct PublishTemplateScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var info = false
    @State private var opened: String?
    @State private var drag = false

    private let covers: [CheinCopy] = [
        CheinCopy(zh: "细节观察", en: "Detail Watch"),
        CheinCopy(zh: "秘密问答", en: "Secret Question"),
        CheinCopy(zh: "暗号接头", en: "Code Drop"),
        CheinCopy(zh: "街头拼图", en: "Street Puzzle"),
        CheinCopy(zh: "拍照时刻", en: "Photo Moment")
    ]

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: CheinSpace.cardGap) {
                nav
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                        stage
                        copy
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
                cta
            }
            if info { infoDialog }
        }
        .overlay(alignment: .bottom) { toastView }
        .animation(CheinMotion.sheet, value: info)
        .animation(CheinMotion.pop, value: toast?.zh)
        .onChange(of: state) { _, _ in live = state }
        .accessibilityIdentifier(opened ?? "publish-template")
    }

    private var nav: some View {
        HStack {
            CheinBackButton {
                report(CheinCopy(zh: "已返回", en: "Went back"), route: nil)
            }
            Spacer(minLength: CheinSpace.side)
            L18IconButton(system: "info.circle", label: CheinCopy(zh: "说明", en: "Description")) {
                info = true
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var stage: some View {
        if live == "loading" {
            L18Skeleton(rows: 3)
        } else if live == "error" {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Banner(
                    title: CheinCopy(zh: "精选示例暂未加载", en: "Featured examples haven’t loaded yet"),
                    message: CheinCopy(zh: "精选示例加载失败，请重试", en: "Couldn’t load featured examples. Please try again"),
                    tone: .bad
                )
                CheinButton(L18Copy.retry.text(lang), kind: .secondary) {
                    live = "normal"
                    report(CheinCopy(zh: "正在重新加载精选示例", en: "Featured examples are loading again"), route: nil)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        } else if live == "normal" || live == "failed" {
            orbit
            if live == "failed" {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L18Banner(
                        title: CheinCopy(zh: "创建页面没有打开", en: "Create page didn't open"),
                        message: CheinCopy(zh: "创建页面没有打开，请重试", en: "Couldn't open the create page. Try again."),
                        tone: .bad
                    )
                    CheinButton(L18Copy.retry.text(lang), kind: .secondary, action: openEditor)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
        }
    }

    private var orbit: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(covers.indices, id: \.self) { index in
                    VStack {
                        CheinColor.secondaryFill
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                            .clipShape(Circle())
                        L18Label(copy: covers[index], style: .caption, color: CheinColor.textSecondary, align: .center)
                    }
                    .frame(minWidth: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .gesture(
            DragGesture(minimumDistance: CheinSpace.side)
                .onChanged { _ in drag = true }
                .onEnded { _ in
                    drag = false
                    report(CheinCopy(zh: "封面转过去了", en: "The covers turned"), route: nil)
                }
        )
        .onTapGesture {
            if !drag {
                report(CheinCopy(zh: "上下拖动可以推着转", en: "Drag up or down to spin it"), route: nil)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(lang == .en ? "Featured gameplay covers" : "精选玩法封面"))
    }

    private var copy: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(
                copy: CheinCopy(zh: "把你玩过的一段路", en: "Turn a stretch you've played"),
                style: .title1,
                weight: .bold
            )
            L18Label(
                copy: CheinCopy(zh: "做成别人也能走的玩法", en: "Turn it into a game others can play too"),
                style: .title3,
                color: CheinColor.textSecondary
            )
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var cta: some View {
        CheinButton(CheinCopy(zh: "开始创建", en: "Start creating").text(lang), action: openEditor)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
    }

    private var infoDialog: some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(
                title: CheinCopy(zh: "创建节点玩法", en: "Create node game"),
                message: CheinCopy(
                    zh: "把你玩过的一段路，做成别人也能走的玩法。开始创建后直接进入编辑器，名字在编辑器顶部填写。",
                    en: "Turn a stretch you've played into a game others can walk too. After you start creating, you go straight into the editor, where you enter the name at the top."
                ),
                confirm: L18Copy.gotIt,
                cancel: nil,
                danger: false,
                onConfirm: { info = false },
                onCancel: { info = false }
            )
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            L18Toast(copy: toast)
                .padding(.bottom, CheinSpace.cta)
        }
    }

    private func openEditor() {
        opened = CheinLink.to("template-editor")
        report(CheinCopy(zh: "已进入编辑器", en: "Opened the editor"), route: opened)
    }

    private func report(_ copy: CheinCopy, route: String?) {
        toast = copy
        if let route { opened = route }
    }
}

#Preview("publish-template") {
    PublishTemplateScreen(state: "normal")
}
