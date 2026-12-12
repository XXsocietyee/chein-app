import SwiftUI
import CheinDesign

/// Map mode. A fresh publish draft has no nodes, so `normal` shows the sample route
/// the editor holds after a template is loaded, and `empty` clears it.
struct PublishMapScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var nodes: [MapStop]
    @State private var selected: Int = 0
    @State private var opened: String?

    struct MapStop: Identifiable, Equatable {
        var id: String
        var name: CheinCopy
        var chapter: CheinCopy
        var place: CheinCopy
        var game: CheinCopy
        var x: CGFloat
        var y: CGFloat
    }

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        _nodes = State(initialValue: state == "empty" ? [] : PublishMapScreen.sample)
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            map
            VStack {
                nav
                Spacer(minLength: CheinSpace.side)
                card
                hint
            }
        }
        .overlay(alignment: .bottom) { toastView }
        .onChange(of: state) { _, next in
            live = next
            nodes = next == "empty" ? [] : PublishMapScreen.sample
            selected = 0
        }
        .accessibilityIdentifier(opened ?? "publish-map")
    }

    private var nav: some View {
        HStack {
            CheinBackButton {
                opened = CheinLink.to("publish-topic")
                report(CheinCopy(zh: "已回到创作", en: "Back to the draft"))
            }
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: CheinCopy(zh: "地图模式", en: "Map mode"), style: .body, weight: .semibold, align: .center)
            Spacer(minLength: CheinSpace.side)
            L18IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索地点", en: "Search places")) {
                report(CheinCopy(zh: "搜索地点（原型）", en: "Search places (prototype)"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var map: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.surface.ignoresSafeArea()
                route(in: geo.size)
                ForEach(Array(nodes.enumerated()), id: \.element.id) { index, stop in
                    Button {
                        selected = index
                        report(CheinCopy(zh: "已选中第 \(index + 1) 个节点", en: "Selected stop \(index + 1)"))
                    } label: {
                        Text("\(index + 1)")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(selected == index ? CheinColor.primaryText : CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(selected == index ? CheinColor.primaryFill : CheinColor.warning, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(stop.name.text(lang)))
                    .position(x: geo.size.width * stop.x, y: geo.size.height * stop.y)
                    .gesture(drag(index: index, in: geo.size))
                }
            }
            .coordinateSpace(name: "l18map")
        }
    }

    private func route(in size: CGSize) -> some View {
        Path { path in
            guard let first = nodes.first else { return }
            path.move(to: CGPoint(x: size.width * first.x, y: size.height * first.y))
            for stop in nodes.dropFirst() {
                path.addLine(to: CGPoint(x: size.width * stop.x, y: size.height * stop.y))
            }
        }
        .stroke(CheinColor.warning)
    }

    private func drag(index: Int, in size: CGSize) -> some Gesture {
        DragGesture(coordinateSpace: .named("l18map"))
            .onChanged { value in
                let x = min(max(value.location.x / size.width, 0.08), 0.92)
                let y = min(max(value.location.y / size.height, 0.12), 0.78)
                nodes[index].x = x
                nodes[index].y = y
            }
            .onEnded { _ in
                report(CheinCopy(zh: "已移动节点位置", en: "Stop moved"))
            }
    }

    private var card: some View {
        L18Card {
            if nodes.isEmpty {
                L18Label(copy: CheinCopy(zh: "还没有节点", en: "No nodes yet"), style: .body, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                L18Label(
                    copy: CheinCopy(zh: "点右下角 ＋ 在地图上放第一个节点", en: "Tap + at the lower right to place the first stop"),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
                .padding(.horizontal, CheinSpace.side)
            } else {
                let stop = nodes[min(selected, nodes.count - 1)]
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    Text("\(selected + 1)")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Circle())
                    VStack(alignment: .leading) {
                        L18Label(copy: stop.name, style: .body, weight: .semibold)
                        L18Label(
                            copy: CheinCopy(zh: "\(stop.chapter.zh) · \(stop.place.zh)", en: "\(stop.chapter.en) · \(stop.place.en)"),
                            style: .footnote,
                            color: CheinColor.textSecondary
                        )
                        L18Label(copy: stop.game, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinSpace.side)
                    CheinButton(CheinCopy(zh: "编辑", en: "Edit").text(lang), kind: .secondary) {
                        opened = CheinLink.to("publish-topic")
                        report(CheinCopy(zh: "已打开节点编辑", en: "Opened the stop editor"))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .overlay(alignment: .topTrailing) { addButton }
    }

    private var addButton: some View {
        Button {
            guard live != "empty" || nodes.isEmpty else { return }
            if nodes.isEmpty && live == "empty" {
                report(CheinCopy(zh: "先创建一个章节", en: "Create a chapter first"))
                return
            }
            let next = nodes.count + 1
            nodes.append(MapStop(
                id: "new-\(next)",
                name: CheinCopy(zh: "新节点", en: "New stop"),
                chapter: CheinCopy(zh: "第一章", en: "Chapter 1"),
                place: CheinCopy(zh: "还没选地点", en: "No place picked yet"),
                game: CheinCopy(zh: "细节观察", en: "Detail Watch"),
                x: 0.5,
                y: 0.42
            ))
            selected = nodes.count - 1
            live = "normal"
            report(CheinCopy(zh: "已添加节点，拖动放到合适的位置", en: "Stop added. Drag it into place"))
        } label: {
            Image(systemName: "plus")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CheinCopy(zh: "添加节点", en: "Add stop").text(lang))
        .cheinHaptic(.medium, trigger: nodes.count)
        .padding(.trailing, CheinSpace.side)
    }

    private var hint: some View {
        L18Label(
            copy: CheinCopy(zh: "拖动编号可移动节点位置", en: "Drag a number to move its stop"),
            style: .footnote,
            color: CheinColor.textSecondary,
            align: .center
        )
        .frame(maxWidth: .infinity)
        .padding(.bottom, CheinSpace.side)
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.sectionTop) }
    }

    private func report(_ copy: CheinCopy) { toast = copy }

    static let sample: [MapStop] = [
        MapStop(id: "n1", name: CheinCopy(zh: "思南公馆", en: "Sinan Mansions"), chapter: CheinCopy(zh: "第一章 · 门牌上的年份", en: "Chapter 1 · The year on the doorplate"), place: CheinCopy(zh: "复兴中路 505 号", en: "505 Fuxing Middle Road"), game: CheinCopy(zh: "细节观察", en: "Detail Watch"), x: 0.30, y: 0.22),
        MapStop(id: "n2", name: CheinCopy(zh: "周公馆", en: "Zhou Residence"), chapter: CheinCopy(zh: "第一章 · 门牌上的年份", en: "Chapter 1 · The year on the doorplate"), place: CheinCopy(zh: "思南路 73 号", en: "73 Sinan Road"), game: CheinCopy(zh: "秘密问答", en: "Secret Question"), x: 0.68, y: 0.34),
        MapStop(id: "n3", name: CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), chapter: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"), place: CheinCopy(zh: "延安东路 523 号", en: "523 Yan'an East Road"), game: CheinCopy(zh: "音乐角落", en: "Music Corner"), x: 0.28, y: 0.48),
        MapStop(id: "n4", name: CheinCopy(zh: "大世界", en: "Great World"), chapter: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"), place: CheinCopy(zh: "西藏南路 1 号", en: "1 Xizang South Road"), game: CheinCopy(zh: "街头拼图", en: "Street Puzzle"), x: 0.70, y: 0.58),
        MapStop(id: "n5", name: CheinCopy(zh: "和平饭店", en: "Peace Hotel"), chapter: CheinCopy(zh: "第三章 · 年轮的终点", en: "Chapter 3 · End of the rings"), place: CheinCopy(zh: "南京东路 20 号", en: "20 East Nanjing Road"), game: CheinCopy(zh: "暗号接头", en: "Code Drop"), x: 0.32, y: 0.70),
        MapStop(id: "n6", name: CheinCopy(zh: "外滩信号塔", en: "The Bund Signal Tower"), chapter: CheinCopy(zh: "第三章 · 年轮的终点", en: "Chapter 3 · End of the rings"), place: CheinCopy(zh: "中山东二路 1 号", en: "1 Zhongshan East 2nd Road"), game: CheinCopy(zh: "拍照时刻", en: "Photo Moment"), x: 0.66, y: 0.78)
    ]
}

#Preview("publish-map") {
    PublishMapScreen(state: "normal")
}
